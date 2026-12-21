`timescale 1ns/1ps
module tb_game;
reg clk=0,rst_n=0,frame=0,flap=0,hold_game=0;
always #5 clk=~clk;
wire [1:0] mode,level;
wire [11:0] score,best;
wire [9:0] age;
wire [7:0] scroll;
wire [8:0] bird_y,trail1,trail2,trail3,trail4,mid_a,mid_b;
wire signed [10:0] gate_a,gate_b;
wire [6:0] half_a,half_b;
wire [4:0] flash;
wire record_set;
reg home=0;
game dut(.*);
task automatic step(input bit tap,input bit pause_key);
    flap=tap; hold_game=pause_key; frame=1;
    @(negedge clk);
    frame=0; flap=0; hold_game=0;
    @(negedge clk);
endtask
integer n,goal,pts,prev,lockout;
reg [8:0] frozen;
reg signed [10:0] old_x;
reg [11:0] old_score;
initial begin
    repeat(3) @(negedge clk); rst_n=1;
    step(0,0);
    if(mode!==0 || best!==0) $fatal(1,"reset");
    step(1,0);
    if(mode!=1 || bird_y>=240) $fatal(1,"start");
    repeat(22) step(0,0);
    if(bird_y<=trail1) $fatal(1,"gravity");
    step(1,0);
    if(bird_y>=trail1) $fatal(1,"flap");
    step(0,1); frozen=bird_y; old_x=gate_a;
    repeat(60) step(0,0);
    if(mode!=2 || bird_y!=frozen || gate_a!=old_x) $fatal(1,"freeze");
    step(1,0);
    if(mode!=1 || bird_y!=frozen) $fatal(1,"resume");
    repeat(80) step(0,0);
    if(mode!=3 || bird_y<=435) $fatal(1,"floor");
    repeat(23) step(0,0);
    step(1,0);
    repeat(36) step(1,0);
    if(mode!=3 || bird_y>=53) $fatal(1,"ceiling");
    step(1,0);
    if(mode!=3) $fatal(1,"restart guard");
    repeat(23) step(0,0);
    step(1,0);
    // Intentionally stay high and hit the upper half of the first gate.
    for(n=0;n<155 && mode==1;n=n+1) step(bird_y>=132,0);
    if(mode!=3 || gate_a>104 || bird_y<=53 || score!=0) $fatal(1,"gate impact");
    repeat(23) step(0,0);
    step(1,0);
    pts=0; lockout=0;
    // Fly by the same input as a player. No forced positions or state writes.
    for(n=0;n<12000 && pts<105;n=n+1) begin
        goal=(gate_a>=48 && (gate_b<48 || gate_a<gate_b)) ? mid_a : mid_b;
        if(bird_y>=goal+23 && lockout==0) begin
            step(1,0); lockout=10;
        end else begin
            step(0,0); if(lockout>0) lockout--;
        end
        if(mode!=1) $fatal(1,"failed at frame %d, score %h, y %d, goal %d",n,score,bird_y,goal);
        if(mid_a<132 || mid_b<132 || mid_a>348 || mid_b>348) $fatal(1,"opening range");
        if((gate_a-gate_b)!=180 && (gate_b-gate_a)!=180) $fatal(1,"gate spacing");
        prev=pts;
        pts=score[11:8]*100+score[7:4]*10+score[3:0];
        if(pts<prev || pts>prev+1 || best!==score) $fatal(1,"scoring");
        if(level!=(pts<5 ? 0 : pts<12 ? 1 : pts<25 ? 2 : 3)) $fatal(1,"level");
    end
    if(pts!=105 || best!==12'h105 || half_a!=51 || half_b!=51) $fatal(1,"long flight");
    repeat(135) step(0,0);
    old_score=score;
    if(mode!=3 || best!=score || !record_set) $fatal(1,"best");
    step(1,0);
    if(mode!=1 || best!=old_score || score!=0 || level!=0 || record_set) $fatal(1,"retry");
    repeat(120) step(0,0);
    if(mode!=3) $fatal(1,"second loss");
    step(0,1);
    repeat(30) step(0,0);
    if(mode!==0 || best!==old_score || score!=0) $fatal(1,"home");
    step(1,0);
    if(mode!==1 || best!==old_score) $fatal(1,"start from home");
    step(0,1); home=1; step(1,0); home=0;
    if(mode!==0 || best!==old_score) $fatal(1,"esc from pause");
    $display("PASS home and start, physics, pause, all collisions, 105 gates, BCD, difficulty, restart, best");
    $finish;
end
endmodule

