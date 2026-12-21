// All motion and collisions are evaluated once per frame in vertical blanking.
module game(
    input wire clk,rst_n,frame,flap,hold_game,home,
    output reg [1:0] mode,
    output reg [11:0] score,best,
    output reg [9:0] age,
    output reg [7:0] scroll,
    output wire [8:0] bird_y,
    output reg [8:0] trail1,trail2,trail3,trail4,
    output reg signed [10:0] gate_a,gate_b,
    output reg [8:0] mid_a,mid_b,
    output reg [6:0] half_a,half_b,
    output reg [4:0] flash,
    output reg [1:0] level,
    output reg record_set
);
localparam READY=2'd0, RUN=2'd1, PAUSE=2'd2, LOST=2'd3;
localparam signed [15:0] BOOST=-16'sd368, GRAVITY=16'sd22, FALL=16'sd480;
reg signed [15:0] pos,velocity; // six fractional bits
assign bird_y=pos[14:6];
wire signed [15:0] accelerated=velocity+GRAVITY;
wire signed [15:0] speed=flap ? BOOST : (accelerated>FALL ? FALL : accelerated);
wire signed [15:0] next_pos=pos+speed;
wire [8:0] next_y=next_pos[14:6];
reg [1:0] fraction;
wire [3:0] travel={2'd0,fraction}+4'd6+{2'd0,level};
wire signed [10:0] dx=$signed({9'b0,travel[3:2]});
wire signed [10:0] xa=gate_a-dx, xb=gate_b-dx;
wire [6:0] opening=7'd69-{2'd0,level,3'b000}+{4'd0,level,1'b0};
reg [15:0] rng;
wire [8:0] step=9'd29+{3'd0,rng[5:0]};
wire [8:0] last_mid=xa<xb ? mid_b : mid_a;
// Reflect the next opening towards the centre if the step would leave the track.
wire [8:0] new_mid=(last_mid < 9'd132+step ||
                    (rng[7] && last_mid+step<=9'd348)) ? last_mid+step : last_mid-step;
function automatic hits(input signed [10:0] gx,input [8:0] gy,input [6:0] halfgap,input [8:0] by);
    // Centre x=76, body +/-10 by +/-8, gate cap +/-18. Ignore wing tips and exhaust.
    hits=(gx>=48 && gx<=104) && (by-9'd8<gy-halfgap || by+9'd8>gy+halfgap);
endfunction
wire crash=next_y<53 || next_y>435 || hits(xa,mid_a,half_a,next_y) || hits(xb,mid_b,half_b,next_y);
wire passed=(gate_a>=48 && xa<48) || (gate_b>=48 && xb<48);
function automatic [11:0] plus_one(input [11:0] n);
    if(n==12'h999) plus_one=n;
    else if(n[7:0]==8'h99) plus_one={n[11:8]+1'b1,8'h00};
    else if(n[3:0]==9) plus_one={n[11:4]+1'b1,4'h0};
    else plus_one=n+1'b1;
endfunction
wire [11:0] earned=plus_one(score);
always @(posedge clk or negedge rst_n) begin
    if(!rst_n) begin
        mode<=READY; age<=0; scroll<=0; flash<=0; rng<=16'h9b45;
        score<=0; best<=0; level<=0; fraction<=0; record_set<=0;
        pos<=16'sd15360; velocity<=0;
        trail1<=240; trail2<=240; trail3<=240; trail4<=240;
        gate_a<=290; gate_b<=470; mid_a<=224; mid_b<=286; half_a<=69; half_b<=69;
    end else if(frame) begin
        if(mode!=PAUSE) begin
            age<=age+1'b1;
            rng<={rng[14:0],rng[15]^rng[13]^rng[12]^rng[10]};
            if(flash!=0) flash<=flash-1'b1;
        end
        if(home) begin
            mode<=READY; score<=0; record_set<=0; level<=0; age<=0; flash<=0;
        end else case(mode)
            READY,LOST: if(mode==LOST && hold_game && flash==0) begin
                mode<=READY; score<=0; record_set<=0; level<=0; age<=0;
            end else if(flap && (mode==READY || flash==0)) begin
                mode<=RUN; score<=0; level<=0; fraction<=0; record_set<=0;
                trail1<=240; trail2<=240; trail3<=240; trail4<=240;
                pos<=16'sd15360+BOOST; velocity<=BOOST; age<=0; scroll<=0;
                gate_a<=290; gate_b<=470; mid_a<=224;
                mid_b<=rng[6] ? 9'd282 : 9'd166; half_a<=69; half_b<=69;
            end
            PAUSE: if(hold_game || flap) mode<=RUN;
            RUN: if(hold_game) mode<=PAUSE;
            else begin
                pos<=next_pos; velocity<=speed;
                fraction<=travel[1:0]; scroll<=scroll+{6'd0,travel[3:2]};
                trail1<=bird_y; trail2<=trail1; trail3<=trail2; trail4<=trail3;
                gate_a<=xa; gate_b<=xb;
                if(xa < -20) begin gate_a<=xa+11'sd360; mid_a<=new_mid; half_a<=opening; end
                if(xb < -20) begin gate_b<=xb+11'sd360; mid_b<=new_mid; half_b<=opening; end
                if(crash) begin mode<=LOST; flash<=22; end
                else if(passed) begin
                    score<=earned; flash<=14;
                    if(earned>best) begin best<=earned; record_set<=1; end
                    if(earned==12'h005 || earned==12'h012 || earned==12'h025)
                        level<=level+1'b1;
                end
            end
        endcase
    end
end
endmodule

