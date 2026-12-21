`timescale 1ns/1ps
module tb;
reg clk=0,sys_clk=0,rst_n=1;
always #10 sys_clk=~sys_clk;
always #55.556 clk=~clk;
wire [9:0] pix_x,pix_y;
wire [15:0] pix_data,rgb_tft;
wire hsync,vsync,tft_clk,tft_de,tft_bl;
renderer dut(.*);
tft_ctrl lcd(.tft_clk_9m(clk),.sys_rst_n(rst_n),.*);
integer pts,screen,n=0;
initial begin
 pts=$fopen("points.txt","w"); screen=$fopen("screen.txt","w");
 #1 rst_n=0; #260 rst_n=1;
 #38000000 $fatal(1,"timeout");
end
always @(posedge sys_clk) begin
 if(dut.hit && dut.band==0 && dut.frame_no==1)
  $fdisplay(pts,"%d %d %h",dut.px,dut.py,dut.color);
 if(dut.start && dut.tick<45648) $fatal(1,"late stripe");
end
always @(negedge clk) if(tft_de && (dut.frame_no==1 || n>0) && dut.started && n<130560) begin
 if(n!=0 || (lcd.cnt_v==12 && lcd.cnt_h==43)) begin
  $fdisplay(screen,"%h",rgb_tft);
  n=n+1;
  if(n==130560) $finish;
 end
end
endmodule

