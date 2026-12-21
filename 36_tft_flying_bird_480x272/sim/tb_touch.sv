`timescale 1ns/1ns
module tb_touch;
    reg clk=0, rst_n=0, pull_low=0;
    always #5 clk=~clk;
    tri1 scl,sda,irq;
    assign sda=pull_low ? 1'b0 : 1'bz;
    wire [223:0] status;
    wire reset_n,event_valid;
    wire [9:0] raw_x,raw_y;
    wire [3:0] count;
    touch_panel #(.MS(40),.QUARTER(5)) panel(.*);
    reg frame=0,playing=0,lost=0;
    reg [1:0] key_n=3;
    wire flap, hold_game;
    controls #(.FILTER(4)) keys(.valid(event_valid),.contacts(count),.*);
    task automatic drain;
        frame=1; @(negedge clk); frame=0;
        if(flap || hold_game) $fatal(1,"pulse not cleared");
    endtask
    // Model the controller at address 0x14. Check the master ACK for each byte.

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
    task automatic prefix(input [15:0] addr);
        @(negedge sda);
        if(!scl) $fatal(1,"Missing START");
        expect_byte(8'h28);
        expect_byte(addr[15:8]);
        expect_byte(addr[7:0]);
    endtask
    task automatic stop_check;
        @(posedge scl); @(posedge sda);
        if(!scl) $fatal(1,"Missing STOP");
    endtask
    task automatic read_block(input [15:0] addr,input [63:0] val);
        integer i;
        prefix(addr);
        @(posedge scl); @(negedge sda);
        if(!scl) $fatal(1,"Missing restart");
        expect_byte(8'h29);
        for(i=7;i>=0;i=i-1) transmit(val[i*8 +: 8],i==0);
        stop_check();
    endtask
    task automatic contact(input [63:0] val,input [3:0] code);
        read_block(16'h814e,val);
        prefix(16'h814e);
        expect_byte(8'h00);
        stop_check();
        @(posedge event_valid);
        @(negedge clk);
        if(count!==val[59:56]) $fatal(1,"Wrong count");
        @(negedge clk);
        if({hold_game,flap}!==code[1:0]) $fatal(1,"action mismatch for %h",val);
        drain();
    endtask
    initial begin
        #50 rst_n=1;
        @(posedge reset_n);
        if(irq!==0) $fatal(1,"Reset sequence");
        read_block(16'h8140,64'h3131353800010101);
        read_block(16'h8050,64'h5be00110010a3514);
        read_block(16'h814e,0);
        contact(64'h8100bf012a000800,1);
        if(raw_x!==447 || raw_y!==42) $fatal(1,"coordinates");
        playing=1;
        contact(64'h8100bf012a000800,0);
        contact(64'h8100bf01f0000800,0); // moving into pause while holding
        contact(64'h8000000000000000,0);
        contact(64'h8100bf01f0000800,2); // (240,32)
        contact(64'h8000000000000000,0);
        contact(64'h8200bf012a000800,0);
        contact(64'h8000000000000000,0);
        contact(64'h8100660085000800,1);
        contact(64'h8000000000000000,0);
        if(status[7:0]!==3 || status[207:200]!==0) $fatal(1,"counters");
        playing=0; lost=1;
        contact(64'h8100b40055000800,2); // home (85,299)
        lost=0;
        contact(64'h8100b40055000800,0); // held on title
        contact(64'h8000000000000000,0);
        lost=1;
        contact(64'h8100b400bb000800,1); // retry (187,299)
        contact(64'h8000000000000000,0);
        contact(64'h8100b40088000800,0); // gap
        contact(64'h8000000000000000,0);
        key_n=2; repeat(2) @(negedge clk); key_n=3;
        repeat(8) @(negedge clk);
        if(flap) $fatal(1,"key bounce");
        key_n=2; repeat(10) @(negedge clk);
        if(!flap) $fatal(1,"KEY1");
        drain();
        repeat(10) @(negedge clk);
        if(flap) $fatal(1,"KEY1 held");
        key_n=1; repeat(10) @(negedge clk);
        if(!hold_game) $fatal(1,"KEY2");
        $display("PASS I2C identity, clear, tap, hold, release, pause, multitouch rejection, home, retry, keys");
        $finish;
    end
    initial #2000000 $fatal(1,"Timeout");
endmodule
