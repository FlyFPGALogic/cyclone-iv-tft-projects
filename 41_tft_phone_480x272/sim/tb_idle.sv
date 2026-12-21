`timescale 1ns/1ps
module tb_idle;
reg clk=0,rst_n=0,ms=1,frame=1,valid=0,streaming=0;
reg [3:0] contacts=0,keys=0;
wire wake_touch=valid && contacts==1;
wire awake,swallow;
idle_control uut(.*);
always #5 clk=~clk;
task automatic tick(input integer n);
    repeat(n) @(negedge clk);
endtask
initial begin
    tick(2);rst_n=1;tick(31000);
    if(awake!==0) $fatal(1,"cold boot");
    valid=1;contacts=1;tick(2);valid=0;tick(31000);
    if(!awake || !swallow) $fatal(1,"held wake");
    valid=1;contacts=0;tick(1);valid=0;tick(29999);
    if(!awake || swallow || uut.idle_ms!=29999) $fatal(1,"release");
    valid=1;contacts=1;tick(1);contacts=0;tick(1);valid=0;
    tick(29999);
    if(!awake || uut.idle_ms!=29999) $fatal(1,"touch restarts timer");
    streaming=1;tick(61000);
    if(!awake || uut.idle_ms!=0) $fatal(1,"playing");
    streaming=0;tick(30000);
    if(!awake || uut.idle_ms!=30000) $fatal(1,"pause");
    frame=0;tick(15);if(!awake) $fatal(1,"torn frame");
    frame=1;tick(1);if(awake) $fatal(1,"timeout");
    keys=8;tick(1);keys=0;tick(1);if(!awake) $fatal(1,"KEY4");
    rst_n=0;#1;if(awake!==0) $fatal(1,"reset");
    $display("PASS power/reset, held wake, touch at 29999, continuous video, 30000 ms paused, frame boundary, KEY4");
    $finish;
end
endmodule
