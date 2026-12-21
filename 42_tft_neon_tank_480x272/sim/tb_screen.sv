`timescale 1ns/1ps
module tb_screen;
reg clk=0,rst_n=0;
always #5 clk=~clk;
reg [1:0] key_n=3;
wire hsync,vsync,tft_clk,tft_de,tft_bl;
wire [15:0] rgb_tft;
reg prev_sync;
always @(posedge clk or negedge rst_n)
    if(!rst_n) prev_sync<=0;
    else prev_sync<=vsync;
wire frame=vsync && !prev_sync;
wire [9:0] pix_x,pix_y,raw_x,raw_y;
wire [15:0] pix_data;
wire [3:0] contacts;
wire valid;
wire [7:0] keys;
wire [2:0] mode;
wire [1:0] wave,hp,difficulty;
wire [3:0] kills,alive,shots,fy,burst;
wire [3:0][4:0] tx;
wire [3:0][3:0] ty;
wire [3:0][1:0] dir;
wire [3:0][8:0] bx;
wire [3:0][7:0] by;
wire [15:0] walls;
wire [5:0] shield;
wire [4:0] fx;
tank_link keyboard(.*);
game engine(.*);
scene display(.*);
tft_ctrl lcd(.tft_clk_9m(clk),.sys_rst_n(rst_n),.*);
integer file_out,n;
task capture(input string filename);
begin
    file_out=$fopen(filename,"w"); n=0;
    @(posedge vsync);
    @(negedge vsync);
    while(!vsync) begin
        @(negedge tft_clk);
        if(tft_de) begin
            if(^rgb_tft===1'bx) $fatal(1,"invalid RGB");
            $fdisplay(file_out,"%04x",rgb_tft); n++;
        end
    end
    $fclose(file_out);
    if(n!=480*272) $fatal(1,"bad frame");
end
endtask
initial begin
    #200 rst_n=1;
    wait(tft_bl===1);
    capture("title.hex");
    // Exercise the board selector.
    key_n=1; repeat(2) @(posedge vsync);
    capture("hard.hex");
    if(difficulty!==2) $fatal(1,"hard select");
    key_n=3;
    repeat(9) @(posedge vsync);
    key_n=1; repeat(2) @(posedge vsync);
    capture("easy.hex");
    if(difficulty!==0) $fatal(1,"easy select");
    key_n=3;
    repeat(9) @(posedge vsync);
    key_n=1; repeat(2) @(posedge vsync);
    capture("normal.hex");
    if(difficulty!==1) $fatal(1,"normal select");
    key_n=2;
    capture("play.hex");
    if(mode!==1) $fatal(1,"board key");
    $display("PASS TFT, board start, three levels, five RGB frames");
    $finish;
end
initial #150000000 $fatal(1,"timeout");
endmodule

