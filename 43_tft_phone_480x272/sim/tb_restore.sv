`timescale 1ns/1ps
module tb_restore;
    reg clk=0, reset_n=0, video=0;
    wire we,done,loaded;
    wire [14:0] addr;
    wire [7:0] data;
    clock_restore dut(.*);
    always #10 clk=~clk;
    reg [7:0] epcs[0:22527];
    reg din=1;
    integer bits=0,writes=0,attempt=0;
    reg [31:0] command;
    always @(posedge dut.selected) begin
        bits=0; attempt++; writes=0;
    end
    always @(posedge dut.sclk) if(dut.selected) begin
        if(bits<32) command={command[30:0],dut.mosi};
        bits++;
        if(bits==32 && command!==32'h03100000) $fatal(1,"READ %h",command);
    end
    always @(negedge dut.sclk)
        if(bits>=32 && bits<180256)
            din=(attempt==1) ? 1'b1 : epcs[(bits-32)/8][bits%8];
    always @(posedge clk) if(we) begin
        if(addr!==writes || data!==epcs[writes] || video) $fatal(1,"write %d",writes);
        writes++;
    end
    initial begin
        $readmemh("clock.mem",epcs);
        force dut.miso=din;
        #120 reset_n=1;
        wait(writes==200);
        if(attempt!=2) $fatal(1,"cold retry");
        video=1; #1000 video=0;
        wait(attempt==3 && writes==175);
        reset_n=0; #120 reset_n=1;
        wait(loaded);
        if(writes!=22528 || attempt!=4) $fatal(1,"truncated");
        $display("PASS cold retry, video and RESET interruption, all 22528 reversed-order bytes");
        $finish;
    end
    initial #60000000 $fatal(1,"timeout");
endmodule
