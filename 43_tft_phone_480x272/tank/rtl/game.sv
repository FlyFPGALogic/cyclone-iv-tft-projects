module game(
 input wire clk,rst_n,frame,
 input wire [7:0] keys, // home, pause, start, fire, move, reserved, dir[1:0]
 output reg [2:0] mode,
 output reg [1:0] wave,hp,difficulty,
 output reg [3:0] kills,alive,shots,
 output reg [3:0][4:0] tx,
 output reg [3:0][3:0] ty,
 output reg [3:0][1:0] dir,
 output reg [3:0][8:0] bx,
 output reg [3:0][7:0] by,
 output reg [15:0] walls,
 output reg [5:0] shield,
 output reg [4:0] fx,
 output reg [3:0] fy,burst
);
`include "arena.svh"
localparam [2:0] TITLE=0,PLAY=1,PAUSE=2,LOSS=3,WIN=4;
reg [3:0] step;
reg [7:0] command;
reg [3:0][1:0] aim;
reg [3:0][5:0] delay_move,delay_fire;
reg [15:0] rng;
wire [1:0] i=step[1:0];
wire [4:0] x=tx[i];
wire [3:0] y=ty[i];
wire [1:0] facing=dir[i];
// Long axis x runs down the portrait display, short axis y runs right.
// Direction encoding stays clockwise from screen up.
reg [2:0] previous_move;
reg previous_fire;
wire select_edge=keys[3] && previous_move!={1'b1,keys[1:0]};
wire [5:0] move_wait=(difficulty==0 ? 6'd33 : difficulty==1 ? 6'd25 : 6'd17)-{2'b0,wave,2'b00};
wire [5:0] fire_wait=(difficulty==0 ? 6'd59 : difficulty==1 ? 6'd45 : 6'd31)
                    -(wave==1 ? 6'd0 : wave==2 ? 6'd6 : 6'd12);
wire [2:0] speed=i==0 ? 3'd4 : 3'd3+{1'b0,difficulty};
wire [1:0] hunt=(x==tx[0]) ? (y<ty[0]?2'd1:2'd3) :
                (y==ty[0] || rng[2]) ? (x<tx[0]?2'd2:2'd0) :
                (y<ty[0]?2'd1:2'd3);
wire [1:0] heading=i==0 ? (command[3]?command[1:0]:facing) :
                   delay_move[i]!=0 ? facing : rng[4:3]==0 ? rng[1:0] : hunt;
wire [4:0] nx=heading==2 ? x+1'b1 : heading==0 ? x-1'b1 : x;
wire [3:0] ny=heading==1 ? y+1'b1 : heading==3 ? y-1'b1 : y;
wire [4:0] block_id=crate(nx,ny);
wire [8:0] sx=aim[i]==2 ? bx[i]+{6'b0,speed} : aim[i]==0 ? bx[i]-{6'b0,speed} : bx[i];
wire [7:0] sy=aim[i]==1 ? by[i]+{5'b0,speed} : aim[i]==3 ? by[i]-{5'b0,speed} : by[i];
wire [4:0] cx=sx[8:4];
wire [3:0] cy=sy[7:4];
wire [4:0] target=crate(cx,cy);
reg occupied;
reg [3:0] hit;
integer j;
always @* begin
    occupied=0;
    for(j=0;j<4;j=j+1) begin
        if(alive[j] && tx[j]==nx && ty[j]==ny) occupied=1;
        hit[j]=alive[j] && tx[j]==cx && ty[j]==cy && ((i==0)!=(j==0));
    end
end

task automatic deploy;
begin
    tx<={5'd3,5'd4,5'd3,5'd25};
    ty<={4'd13,4'd8,4'd4,4'd8};
    dir<={2'd2,2'd2,2'd2,2'd0};
    alive<=15; shots<=0; walls<=16'hffff; shield<=60;
    delay_move<={6'd23,6'd12,6'd18,6'd0};
    delay_fire<={6'd35,6'd30,6'd25,6'd0};
    burst<=0; step<=0;
end
endtask
always @(posedge clk or negedge rst_n)
 if(!rst_n) begin
    deploy(); mode<=TITLE; hp<=3; wave<=1; kills<=0;
    difficulty<=1; previous_move<=0; previous_fire<=0;
    bx<=0; by<=0; aim<=0; fx<=0; fy<=0; command<=0; rng<=16'hace1;
 end else if(frame) begin
    previous_move<={keys[3],keys[1:0]}; previous_fire<=keys[4];
    if(keys[7]) begin
        deploy(); mode<=TITLE; hp<=3; wave<=1; kills<=0;
    end else if(mode==PLAY) begin
        if(keys[6]) mode<=PAUSE;
        else begin
            command<=keys; step<=4;
            if(shield!=0) shield<=shield-1'b1;
            if(burst!=0) burst<=burst-1'b1;
        end
    end else if(mode==PAUSE) begin
        if(keys[6] || keys[5]) mode<=PLAY;
    end else if(mode==TITLE && (select_edge || keys[6])) begin
        if(keys[6] || keys[1:0]==2 || keys[1:0]==1)
            difficulty<=difficulty==2 ? 2'd0 : difficulty+1'b1;
        else
            difficulty<=difficulty==0 ? 2'd2 : difficulty-1'b1;
    end else if(keys[5] || (keys[4] && !previous_fire)) begin
        deploy(); mode<=PLAY; hp<=3; wave<=1; kills<=0;
    end
 end else if(step!=0) begin
    // Only nine clocks in vertical blanking. Resolve actors then projectiles.
    step<=step+1'b1;
    rng<={rng[14:0],rng[15]^rng[13]^rng[12]^rng[10]};
    if(step<8) begin
        if(alive[i]) begin
            dir[i]<=heading;
            if(delay_move[i]!=0) delay_move[i]<=delay_move[i]-1'b1;
            else if(i!=0 || command[3]) begin
                delay_move[i]<=i==0 ? 6'd6 : move_wait;
                if(nx>=1 && nx<=28 && ny>=2 && !occupied && !steel(nx,ny) &&
                   !(block_id[4] && walls[block_id[3:0]])) begin
                    tx[i]<=nx; ty[i]<=ny;
                end
            end
            if(delay_fire[i]!=0) delay_fire[i]<=delay_fire[i]-1'b1;
            else if(!shots[i] && (i==0 ? command[4] :
                (x==tx[0] || y==ty[0] || rng[3:0]==0))) begin
                shots[i]<=1; aim[i]<=heading;
                bx[i]<={x,4'd8}; by[i]<={y,4'd8};
                delay_fire[i]<=i==0 ? 6'd10 : fire_wait;
            end
        end
    end else if(step<12) begin
        if(shots[i]) begin
            bx[i]<=sx; by[i]<=sy;
            if(cx<1 || cx>28 || cy<2 || steel(cx,cy)) shots[i]<=0;
            else if(target[4] && walls[target[3:0]]) begin
                walls[target[3:0]]<=0; shots[i]<=0;
                fx<=cx; fy<=cy; burst<=7;
            end else if(|hit) begin
                shots[i]<=0;
                if(i==0) begin
                    alive<=alive & ~hit; kills<=kills+1'b1;
                    fx<=cx; fy<=cy; burst<=15;
                end else if(shield==0) begin
                    hp<=hp-1'b1; shield<=60;
                    fx<=cx; fy<=cy; burst<=12;
                end
            end
        end
    end else begin
        step<=0;
        if(hp==0) mode<=LOSS;
        else if(alive[3:1]==0) begin
            if(wave==3) mode<=WIN;
            else begin deploy(); wave<=wave+1'b1; end
        end
    end
 end
endmodule
