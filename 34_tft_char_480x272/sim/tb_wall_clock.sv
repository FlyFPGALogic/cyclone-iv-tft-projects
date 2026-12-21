`timescale 1ns/1ns
module tb_wall_clock;
    reg clk = 0, rst_n = 0;
    reg [3:0] keys = 15;
    reg host_set = 0;
    wire [23:0] ymd;
    wire [2:0] weekday;
    wire [1:0] field;
    wire date_ok;
    wire [1:0] page;
    wire [23:0] pending_value;
    reg event_valid=0;
    reg [3:0] contacts=0;
    reg [9:0] raw_x=0,raw_y=0;
    wire [23:0] hms;
    wire editing, rtc_ok;
    tri1 scl, sda;
    reg pull_low = 0;
    assign sda = pull_low ? 1'b0 : 1'bz;
    always #5 clk = ~clk;
    wall_clock #(.MS_CYCLES(100), .I2C_QUARTER(5)) dut (
        .clk(clk), .rst_n(rst_n), .key_n(keys), .hms(hms),
        .event_valid(event_valid),.contacts(contacts),.raw_x(raw_x),.raw_y(raw_y),
        .theme(),.scenery(),.brightness(),.level_hint(),.page(page),.pending_value(pending_value),.held(),
        .host_set(host_set),.host_ymd(24'h261216),.ymd(ymd),
        .date_ok(date_ok),.weekday(weekday),.field(field),
        .editing(editing), .rtc_ok(rtc_ok), .scl(scl), .sda(sda)
    );

    // Behavioral PCF8563. Check addresses, byte order and final NACK on the pins.
    reg [23:0] rtc = 24'h235959;
    reg [31:0] rtc_date = 32'h24_02_00_28;
    integer writes = 0;
    reg saved_once=0;
    task automatic receive(output reg [7:0] data);
        integer b;
        begin
            for (b=7; b>=0; b=b-1) begin
                @(posedge scl);
                data[b] = sda;
            end
            @(negedge scl); pull_low = 1;
            @(negedge scl); pull_low = 0;
        end
    endtask
    task automatic transmit(input [7:0] data, input last);
        integer b;
        begin
            for (b=7; b>=0; b=b-1) begin
                pull_low = !data[b];
                @(negedge scl);
            end
            pull_low = 0;
            @(posedge scl);
            if (sda !== last) $fatal(1,"Wrong controller ACK");
            @(negedge scl);
        end
    endtask
    task automatic expect_byte(input [7:0] value);
        reg [7:0] data;
        begin
            receive(data);
            if (data !== value) $fatal(1,"Expected %h got %h",value,data);
        end
    endtask
    reg [55:0] received;
    initial forever begin
        @(negedge sda);
        if (scl) begin
            expect_byte(8'hA2);
            expect_byte(8'h02);
            // Repeated START (SDA falls with SCL high) or write byte.
            @(posedge scl);
            if (sda) begin
                @(negedge sda);
                if (!scl) $fatal(1,"Missing restart");
                expect_byte(8'hA3);
                transmit(rtc[7:0],0);
                transmit(rtc[15:8],0);
                transmit(rtc[23:16],0);
                transmit(rtc_date[7:0],0);
                transmit(rtc_date[15:8],0);
                transmit(rtc_date[23:16],0);
                transmit(rtc_date[31:24],1);
            end else begin
                received[7] = sda;
                repeat(7) begin
                    @(posedge scl);
                    received[7:0] = {received[7],received[5:0],sda};
                end
                @(negedge scl); pull_low = 1;
                @(negedge scl); pull_low = 0;
                receive(received[15:8]);
                receive(received[23:16]);
                receive(received[31:24]);
                receive(received[39:32]);
                receive(received[47:40]);
                receive(received[55:48]);
                writes = writes + 1;
                {rtc_date,rtc} = received;
            end
            // Slave releases ACK while SCL is still low. STOP follows SCL rising.
            @(posedge scl);
            @(posedge sda);
            if (!scl) $fatal(1,"Missing STOP");
        end
    end

    task automatic tap(input integer key);
        begin
            keys[key]=0;
            repeat (2500) @(negedge clk);
            keys[key]=1;
            repeat (2500) @(negedge clk);
        end
    endtask
    task automatic report(input integer x,y,fingers);
        begin
            @(negedge clk);
            raw_x=479-y; raw_y=x; contacts=fingers; event_valid=1;
            @(negedge clk);
            event_valid=0;
            repeat(5) @(negedge clk);
        end
    endtask
    task automatic touch(input integer x,y);
        begin report(x,y,1); report(x,y,0); end
    endtask
    initial begin
        repeat(5) @(negedge clk);
        rst_n = 1;
        repeat(3000) @(negedge clk);
        if (!date_ok || ymd!==24'h240228 || weekday!==3) $fatal(1,"RTC date/weekday");
        if (hms !== 24'h235959 || !rtc_ok || writes) $fatal(1,"RTC startup %h", hms);
        repeat(100000) @(negedge clk);
        if (hms !== 0) $fatal(1,"Midnight %h",hms);
        if (ymd !== 24'h240229 || weekday!==4) $fatal(1,"Leap day");
        repeat(24000) @(negedge clk);
        if (rtc_ok) $fatal(1,"Frozen RTC");
        rtc = 24'h12_34_85;
        repeat(12000) @(negedge clk);
        if (hms !== 0 || rtc_ok) $fatal(1,"VL accepted");
        rtc = 24'h12_6A_15;
        repeat(12000) @(negedge clk);
        if (hms !== 0 || rtc_ok) $fatal(1,"Bad BCD");
        rtc = 24'h09_59_59;
        repeat(12000) @(negedge clk);
        if (hms !== rtc || !rtc_ok) $fatal(1,"Resync");
        repeat(100000) @(negedge clk);
        if (hms !== 24'h100000) $fatal(1,"Hour carry");
        rtc = 24'h23_59_34;
        repeat(12000) @(negedge clk);
        keys[0] = 0;
        repeat(500) @(negedge clk);
        keys[0] = 1;
        repeat(2500) @(negedge clk);
        if (editing) $fatal(1,"Bounce");
        tap(0);
        if (!editing || hms !== 24'h005900) $fatal(1,"Set hour %h",hms);
        tap(1);
        if (hms !== 0) $fatal(1,"Set minute");
        tap(1);
        tap(0);
        if (writes != 0) $fatal(1,"Unexpected write");
        tap(2);
        if (editing || writes != 1 || rtc !== 24'h010100) $fatal(1,"Save %h",rtc);
        rtc = 24'h010101;
        repeat(13000) @(negedge clk);
        if (!rtc_ok || hms !== rtc) $fatal(1,"Read after save");
        rtc_date = 32'h26_02_01_29;
        rtc=24'h010102;
        repeat(14000) @(negedge clk);
        if (date_ok || hms!==rtc || ymd!==24'h240228) $fatal(1,"Invalid date damaged time");
        rtc_date=32'h24_02_04_29;
        repeat(14000) @(negedge clk);
        tap(3);
        tap(0);
        if (ymd!==24'h250228 || field!=1) $fatal(1,"Date clamp %h",ymd);
        tap(3);
        tap(0);
        tap(3);
        tap(1);
        if (ymd!==24'h250327 || weekday!=4 || writes!=1) $fatal(1,"Date entry");
        tap(2);
        if (rtc_date!==32'h25_03_04_27 || rtc!==24'h010102 || writes!=2) $fatal(1,"Date save");
        repeat(13000) @(negedge clk);
        host_set=1;
        @(negedge clk);
        host_set=0;
        repeat(14000) @(negedge clk);
        if (rtc_date!==32'h26_12_03_16 || hms!==24'h010102 || writes!=3) $fatal(1,"Host date");
        $display("PASS RTC 7-byte burst, VL, frozen RTC, leap day, weekday, keys, date save, resync");
        touch(133,377);
        if (page!==2 || pending_value!==24'h010102) $fatal(1,"Open time");
        touch(222,176); touch(45,255); touch(224,340);
        if (pending_value!==24'h020003) $fatal(1,"Time edit %h",pending_value);
        report(191,432,1); report(100,432,1); report(100,432,0);
        if (page!=2 || writes!=3) $fatal(1,"Slide cancellation");
        touch(64,430);
        if (page!==0 || hms!==24'h010102 || writes!=3) $fatal(1,"Cancel");
        touch(136,365);
        touch(222,176); touch(45,255); touch(224,340);
        touch(195,430);
        repeat(12800) @(negedge clk);
        if (page!==0 || rtc!==24'h020003 || writes!=4 || rtc_date!==32'h26120316)
            $fatal(1,"Time commit %h",rtc);
        rtc_date=32'h24020429;
        repeat(13000) @(negedge clk);
        touch(65,226); touch(228,177);
        if (page!==1 || pending_value!==24'h250228) $fatal(1,"Leap day clamp");
        touch(228,258); touch(45,342);
        touch(200,438);
        repeat(12800) @(negedge clk);
        if (page!==0 || writes!=5 || rtc!==24'h020003 || rtc_date!==32'h25030427)
            $fatal(1,"Date commit %h",rtc_date);
        report(200,380,2); report(200,380,1); report(200,380,0);
        if (page!==0) $fatal(1,"Multitouch");
        touch(140,391);
        report(228,340,1);
        repeat(7) begin repeat(8000) @(negedge clk); report(228,340,1); end
        report(228,340,0);
        if (pending_value!==24'h020005) $fatal(1,"Repeat %h",pending_value);
        @(negedge clk); dut.idle_ms=59999;
        repeat (110) @(negedge clk);
        if (page!==0 || writes!=5) $fatal(1,"Timeout cancel");
        $display("PASS touch plus/minus, cancel, slide-off, time/date RTC save, leap clamp, multi, repeat, timeout");
        touch(110,70);
        report(225,375,1); report(150,380,1); report(55,380,1); report(55,380,0);
        if(page!=0 || dut.theme!=1 || dut.scenery!=1) $fatal(1,"Left / banner");
        report(55,200,1); report(210,201,1); report(210,201,0);
        if(page!=0 || dut.theme!=0) $fatal(1,"Right");
        repeat(6) begin report(90,80,1); report(95,240,1); report(95,240,0); end
        if(dut.brightness!=1 || !dut.level_hint || dut.scenery!=1) $fatal(1,"Minimum");
        repeat(6) begin report(90,380,1); report(95,240,1); report(95,240,0); end
        if(dut.brightness!=5 || page!=0) $fatal(1,"Maximum");
        repeat(2) begin
            report(130,250,1);
            repeat(8) begin repeat(10000) @(negedge clk); report(132,248,1); end
            report(132,248,0);
            if(page!==3) $fatal(1,"Long press");
            touch(225,175); touch(225,260); touch(45,340);
            if(dut.theme!=1 || dut.scenery!=2 || dut.brightness!=4) $fatal(1,"Menu");
            if(!saved_once) begin
                touch(50,430); saved_once=1;
                if(dut.theme!=0 || dut.scenery!=1 || dut.brightness!=5) $fatal(1,"Revert");
            end else touch(210,430);
        end
        repeat(15000) @(negedge clk);
        if(page!=0 || writes!=5 || dut.brightness!=4) $fatal(1,"Menu save isolation");
        $display("PASS theme, scenery, swipe limits, long press, restore and save without RTC writes");
        $finish;
    end
    initial #12000000 $fatal(1,"Timeout");
endmodule

