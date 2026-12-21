`timescale 1ns/1ps
module tb_game;
reg clk=0,rst_n=0,frame=0;
always #5 clk=~clk;
reg [7:0] keys;
game dut(.clk(clk),.rst_n(rst_n),.frame(frame),.keys(keys),
    .mode(),.wave(),.hp(),.difficulty(),.kills(),.alive(),.shots(),
    .tx(),.ty(),.dir(),.bx(),.by(),.walls(),.shield(),.fx(),.fy(),.burst());
wire [7:0] mask;
tank_link link(.clk(clk),.rst_n(rst_n),.frame(frame),.mode(dut.mode),.keys(mask),.key_n(2'b11));
task tick(input [7:0] cmd);
begin
    keys=cmd; frame=1; @(negedge clk); frame=0; repeat(12) @(negedge clk);
end
endtask
task packet(input [7:0] cmd);
begin
    force link.valid=1; force link.cmd=cmd;
    @(negedge clk); release link.valid; release link.cmd;
end
endtask
initial begin
    repeat(3) @(negedge clk); rst_n=1;
    if(dut.difficulty!==1) $fatal(1,"default difficulty");
    repeat(5) tick(8);
    if(dut.difficulty!==0) $fatal(1,"held up should step once");
    tick(0); tick(8);
    if(dut.difficulty!==2) $fatal(1,"wrap up");
    tick(10);
    for(integer level=0;level<3;level++) begin
        if(dut.difficulty!==level) $fatal(1,"menu");
        tick(32);
        // Isolate a clear lane and force an enemy to fire straight down.
        dut.ty[0]=7; dut.tx[1]=7; dut.ty[1]=7; dut.delay_move[1]=0;
        dut.delay_fire[1]=0; dut.rng=16'hace8;
        tick(0);
        if(dut.tx[1]!==8 || dut.delay_move[1]!==29-8*level ||
           dut.delay_fire[1]!==59-14*level || dut.bx[1]!==123+level)
            $fatal(1,"enemy settings %d",level);
        dut.wave=3;
        if(dut.difficulty!==level) $fatal(1,"level changed in play");
        tick(0);
        if(dut.move_wait!==21-8*level || dut.fire_wait!==47-14*level)
            $fatal(1,"wave scaling");
        tick(128);
        if(dut.difficulty!==level) $fatal(1,"lost selection");
        tick(10);
    end
    tick(0); tick(10); tick(0);
    packet(8'h19); packet(0);
    if(mask!==8'h19) $fatal(1,"short press");
    tick(32);
    if(mask!==0 || dut.mode!==1) $fatal(1,"start");
    packet(8'h49); tick(mask);
    if(dut.mode!==2 || mask!==9) $fatal(1,"pause edge");
    repeat(20) tick(mask);
    if(mask!==0 || dut.tx[0]!==25 || dut.shield!==60) $fatal(1,"timeout");
    tick(64); tick(8'h19);
    if(dut.ty[0]!==9 || !dut.shots[0] || dut.dir[0]!==1) $fatal(1,"move/fire");
    tick(128); tick(32);
    dut.tx[0]=14; dut.ty[0]=14; tick(8); tick(27); repeat(7) tick(11);
    if(dut.walls[3]!==0 || dut.ty[0]!==13) $fatal(1,"crate");
    dut.tx[0]=5; dut.ty[0]=14; dut.delay_move[0]=0; dut.shots=0; dut.delay_fire[0]=0;
    tick(27); tick(27); tick(27);
    if(dut.ty[0]!==14 || dut.shots[0]!==0) $fatal(1,"steel");
    repeat(3) begin
        dut.shield=0; dut.shots=2; dut.bx[1]=88; dut.by[1]=220; dut.aim[1]=1;
        tick(0);
    end
    if(dut.mode!==3 || dut.hp!==0) $fatal(1,"loss");
    tick(32);
    repeat(3) begin
        for(integer k=1;k<4;k++) begin
            dut.shots=1; dut.bx[0]={dut.tx[k],4'd8}; dut.by[0]={dut.ty[k],4'd8}; dut.aim[0]=0;
            tick(0);
        end
    end
    if(dut.mode!==4 || dut.kills!==9 || dut.wave!==3) $fatal(1,"win");
    tick(128);
    if(dut.mode!==0 || dut.kills!==0) $fatal(1,"home");
    $display("PASS difficulty, portrait controls, pause, watchdog, movement, fire, walls, damage, win, reset");
    $finish;
end
endmodule
