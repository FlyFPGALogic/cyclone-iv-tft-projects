`timescale 1ns/1ns
module tb_wall_clock;
    reg clk = 0, rst_n = 0;
    reg [3:0] keys=0;
    reg frame=0,failed=0;
    reg [1:0] mode=0;
    wire [2:0] app,pressed_icon;
    wire [3:0] video_keys;
    wire [8:0] offset;
    wire second,ms,flap,hold_game,toggle_watch,clear_watch,running;
    wire [3:0] action;
    wire [23:0] elapsed;
    wire [23:0] ymd;
    wire [2:0] weekday;
    wire [2:0] brightness;
    wire date_ok;
    wire [1:0] page;
    wire [23:0] pending_value;
    reg event_valid=0;
    reg [3:0] contacts=0;
    reg [9:0] raw_x=0,raw_y=0;
    wire [23:0] hms;
    wire rtc_ok;
    tri1 scl, sda;
    reg pull_low = 0;
    assign sda = pull_low ? 1'b0 : 1'bz;
    always #5 clk = ~clk;
    wall_clock #(.MS_CYCLES(100), .I2C_QUARTER(5)) dut (
        .theme(),.scenery(),.*);
    navigation nav(.valid(event_valid),.*);
    stopwatch watch(.*);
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

    task automatic tick;
        @(negedge clk); frame=1;
        @(negedge clk); frame=0;
        repeat(4) @(negedge clk);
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
        touch(50,320); tick();
        if(app!=1) $fatal(1,"clock launch");
        touch(100,365);
        if(page!=2 || pending_value!==24'h235934) $fatal(1,"time menu");
        touch(232,161); touch(232,245);
        if(pending_value!==24'h000034 || writes) $fatal(1,"time adjustment");
        touch(135,470); tick();
        if(app!=0 || page!=0 || writes) $fatal(1,"cancel on home");
        touch(136,65); tick(); touch(130,350); touch(230,320); touch(200,406);
        repeat(4000) @(negedge clk);
        if(writes!=1 || rtc!==24'h235935) $fatal(1,"time save: %h",rtc);
        touch(120,470); tick();
        report(220,330,1);report(201,330,1);tick();
        if(offset!=19) $fatal(1,"drag tracking");
        report(201,330,0);repeat(20) tick();
        if(offset!=0 || app!=0) $fatal(1,"short swipe launched");
        report(230,335,1);report(40,335,1);report(40,335,0);
        repeat(20) tick();
        if(offset!=272 || app!=0) $fatal(1,"left swipe");
        touch(42,338);tick();touch(136,350);touch(228,328);
        if(page!=1 || pending_value!==24'h240229) $fatal(1,"date draft");
        touch(228,164);
        if(pending_value!==24'h250228) $fatal(1,"leap year clamp");
        touch(201,403);
        repeat(4000) @(negedge clk);
        if(writes!=2 || rtc_date!==32'h25020528) $fatal(1,"date save %h",rtc_date);
        report(136,465,1); report(136,382,1); tick(); report(136,381,0);
        touch(130,328);tick();touch(202,354);
        repeat(12000) @(negedge clk);
        if(app!=5 || !running || elapsed!==24'h000012) $fatal(1,"watch %h",elapsed);
        touch(130,465);tick();
        repeat(3000) @(negedge clk);
        if(elapsed!==24'h000015) $fatal(1,"watch in background");
        touch(222,338);tick();
        report(38,325,1);
        repeat(8) begin repeat(9000) @(negedge clk);report(38,325,1);end
        report(38,325,0);
        if(brightness!=3) $fatal(1,"hold repeat %d",brightness);
        touch(50,404);tick();
        if(brightness!=5 || app!=0) $fatal(1,"settings rollback");
        report(32,325,1);report(215,325,1);report(215,325,0);
        repeat(20) tick();
        if(offset!=0 || second) $fatal(1,"right swipe");
        report(220,330,1); report(220,330,2); report(220,330,0);tick();
        if(app!=0) $fatal(1,"multi-touch");
        touch(220,330);tick();
        if(app!=3) $fatal(1,"video launch");
        report(136,230,1);
        @(negedge clk); contacts=0;event_valid=1;
        @(negedge clk); event_valid=0;
        if(video_keys!=1) $fatal(1,"video pause");
        report(236,30,1);
        @(negedge clk); contacts=0;event_valid=1;
        @(negedge clk); event_valid=0;
        if(video_keys!==8) $fatal(1,"rotate tap");
        @(negedge clk); if(video_keys!==0) $fatal(1,"rotation repeated");
        report(120,30,1);
        @(negedge clk); contacts=0;event_valid=1;
        @(negedge clk); event_valid=0;
        if(video_keys!==2) $fatal(1,"palette");
        keys=8;@(negedge clk); keys=0;tick();
        if(app!=0 || writes!=2) $fatal(1,"return");
        $display("PASS RTC I2C, midnight, resync, edit, save, cancel, repeat, both swipes, multitouch, watch, video");
        $finish;
    end
    initial #10000000 $fatal(1,"timeout");
endmodule
