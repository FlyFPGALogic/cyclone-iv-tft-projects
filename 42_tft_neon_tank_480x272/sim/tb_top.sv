`timescale 1ns/1ps
module tb_top;
reg sys_clk=0,sys_rst_n=0;
wire [1:0] key_n=3;
always #10 sys_clk=~sys_clk;
tri1 ctp_scl,ctp_sda,ctp_int;
wire ctp_rst_n,hsync,vsync,tft_clk,tft_de,tft_bl;
wire [15:0] rgb_tft;
neon_tank dut(.*);
integer n=0;
time start_time;
initial begin
    #200 sys_rst_n=1;
    wait(tft_bl===1);
    @(negedge tft_clk);
    start_time=$time;
    repeat(8925) begin
        @(negedge tft_clk);
        if(tft_de) begin
            if(^rgb_tft===1'bx) $fatal(1,"invalid RGB");
            n++;
        end
    end
    if(n!=2400 || $time-start_time<991600 || $time-start_time>991750 || dut.mode!==0)
        $fatal(1,"top timing/initialization");
    $display("PASS PLL, backlight, title mode, five scan lines");
    $finish;
end
initial #2000000 $fatal(1,"timeout");
endmodule
