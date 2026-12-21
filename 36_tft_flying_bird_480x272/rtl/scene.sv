// Three clocks from the controller request to RGB565. Scan lines become columns
// in portrait orientation. No frame buffer and no external memory.
module scene(
    input wire clk,
    input wire [9:0] pix_x,pix_y,age,
    input wire [1:0] mode,level,
    input wire [11:0] score,best,
    input wire [7:0] scroll,
    input wire [8:0] bird_y,trail1,trail2,trail3,trail4,mid_a,mid_b,
    input wire signed [10:0] gate_a,gate_b,
    input wire [6:0] half_a,half_b,
    input wire [4:0] flash,
    input wire record_set,
    output reg [15:0] pix_data
);
localparam READY=2'd0, RUN=2'd1, PAUSE=2'd2, LOST=2'd3;
localparam [15:0] NIGHT=16'h0865, INK=16'h10a9, ICE=16'hdfff, CYAN=16'h1f9f,
    MINT=16'h4ff9, PINK=16'hfa59, GOLD=16'hfe45, WHITE=16'hffff;
wire title=mode==READY;
wire modal=mode==PAUSE || (mode==LOST && flash<=15);
wire [8:0] u=pix_y[8:0], v=9'd479-pix_x[8:0];
reg [7:0] city[0:32639];
reg [15:0] palette[0:255];
reg [3:0] sprite[0:4095];
reg [1:0] font[0:32767];
initial begin
    $readmemh("city.mem",city);
    $readmemh("palette.mem",palette);
    $readmemh("sprite.mem",sprite);
    $readmemb("type.mem",font);
end
wire [14:0] city_addr=v[8:1]*15'd136+{7'b0,u[8:1]};
reg [7:0] index;
reg [15:0] sky;
reg [8:0] x1,y1,x,y;
wire [3:0] bob=age[6] ? ~age[5:2] : age[5:2];
wire [8:0] center=title ? 9'd232+{5'd0,bob} : bird_y;
wire [8:0] sx=title ? u-9'd104 : u-9'd60;
wire [8:0] sy=v+(title ? 9'd32 : 9'd16)-center;
wire [2:0] wing=age[4:2];
wire [1:0] pose=wing[2] ? ~wing[1:0] : wing[1:0];
wire [11:0] bird_addr={pose,(title ? sy[5:1] : sy[4:0]),(title ? sx[5:1] : sx[4:0])};
reg [3:0] feather1,feather;
reg show1,show;
always @(posedge clk) begin
    index<=city[city_addr]; sky<=palette[index];
    x1<=u; y1<=v; x<=x1; y<=y1;
    feather1<=sprite[bird_addr]; feather<=feather1;
    show1<=title ? sx<64 && sy<64 : sx<32 && sy<32;
    show<=show1;
end

// Single-port type atlas. Its regions are mutually exclusive on each screen.
localparam NONE=3'd0, LOGO=3'd1, LABEL=3'd2, WHITE_TEXT=3'd3, DARK_TEXT=3'd4, VALUE=3'd5, RECORD=3'd6;
reg [2:0] kind,kind1,kind2;
reg [7:0] tx;
reg [6:0] ty;
reg [1:0] mask1,mask;
wire [8:0] button_y=title ? 9'd354 : 9'd277;
wire [8:0] bx=u-(mode==LOST ? (u<136 ? 9'd49 : 9'd151) : 9'd64), by=v-button_y-9'd11;
wire [8:0] lx=u-9'd24, ly=v-9'd56;
wire [8:0] label_x=title ? 9'd82 : (modal ? 9'd65 : 9'd10);
wire [8:0] value_x=title ? 9'd141 : (modal ? 9'd155 : 9'd63);
wire [8:0] line_y=title ? 9'd420 : (modal ? 9'd196 : 9'd10);
wire best_line=title || (modal && v>=229);
wire [8:0] row=v-line_y-((modal && best_line) ? 9'd33 : 9'd0);
wire [8:0] digit_x=u-value_x;
wire [11:0] number=best_line ? best : score;
wire [3:0] digit=digit_x[5] ? number[3:0] : (digit_x[4] ? number[7:4] : number[11:8]);
always @* begin
    tx=0; ty=0; kind=NONE;
    if(title && lx<224 && ly<108) begin
        tx=lx[8:1]; ty=ly[7:1]; kind=LOGO;
    end else if(title && u>=80 && u<192 && v>=22 && v<40) begin
        tx=u[7:0]-8'd80; ty=v[6:0]+7'd34; kind=LABEL;
    end else if(modal && u>=80 && u<192 && v>=148 && v<176) begin
        tx=u[7:0]-8'd80+(mode==PAUSE ? 8'd112 : 8'd0);
        ty=v[6:0]+7'd54; kind=WHITE_TEXT;
    end else if((title || modal) && bx<(mode==LOST ? 72 : 144) && by<22) begin
        tx=(mode==LOST && u>=136 ? 8'd184 : 8'd112)+bx[7:0]; ty=by[6:0]+(title ? 7'd0 : (mode==LOST ? 7'd22 : 7'd44));
        kind=(mode==LOST && u<136) ? WHITE_TEXT : DARK_TEXT;
    end else if(row<24) begin
        ty=7'd104+row[6:0];
        if(u>=label_x && u<label_x+48) begin
            tx=(best_line ? 8'd208 : 8'd160)+u[7:0]-label_x[7:0];
            kind=(best_line && record_set) ? RECORD : LABEL;
        end else if(digit_x<48) begin
            tx={digit,digit_x[3:0]};
            kind=(best_line && record_set) ? RECORD : VALUE;
        end
    end
end
always @(posedge clk) begin
    mask1<=font[{ty,tx}]; mask<=mask1;
    kind1<=kind; kind2<=kind1;
end

// Each gate is a luminous core inside a panelled metal sheath. Both the top
// and bottom are drawn from the same distance to the edge of the opening.
wire signed [10:0] da=$signed({2'b0,x1})-gate_a, db=$signed({2'b0,x1})-gate_b;
wire near_a=da>=-22 && da<=22;
wire signed [10:0] delta=near_a ? da : db;
wire [10:0] radius=delta<0 ? $unsigned(-delta) : $unsigned(delta);
wire [8:0] mid=near_a ? mid_a : mid_b;
wire [6:0] halfgap=near_a ? half_a : half_b;
wire [8:0] dist_y=y1>=mid ? y1-mid : mid-y1;
wire [8:0] depth=dist_y-{2'd0,halfgap};
wire [5:0] pulse=depth[5:0]+age[5:0];
wire [3:0] chevron=depth[3:0]+radius[3:0];
reg gate_visible,gate_ink;
reg [15:0] material,gate_color;
always @* begin
    gate_visible=0; material=NIGHT;
    if(!title && radius<=18 && dist_y>{2'd0,halfgap}) begin
        gate_visible=1;
        if(depth<=19) begin
            if(radius+depth<21 && depth<=3) material=WHITE;
            else if(depth<=5) material=MINT;
            else if(radius>=17 || depth>=18) material=NIGHT;
            else if(radius==16 || depth==6 || depth==16) material=16'h1e5c;
            else if(radius>=12) material=16'h1a93;
            else if(radius==10 && depth>=10 && depth<=12) material=GOLD;
            else if(radius<7 && depth>=9 && depth<=13) material=CYAN;
            else material=16'h08ee;
        end else if(radius>14) gate_visible=0;
        else if(radius==14) material=NIGHT;
        else if(radius==13) material=CYAN;
        else if(radius>=10) material=(depth[4:0]<3) ? 16'h198e : 16'h2538;
        else if(radius>=7) material=(radius==9) ? 16'h1314 : NIGHT;
        else if(chevron<3) material=pulse<26 ? MINT : 16'h1d1a;
        else material=pulse<8 ? 16'h1476 : 16'h114d;
    end
end
always @(posedge clk) begin gate_ink<=gate_visible; gate_color<=material; end

function automatic [15:0] enamel(input [3:0] c);
    case(c)
        1: enamel=16'h0805;
        2: enamel=16'hffff;
        3: enamel=16'hffb0;
        4: enamel=16'hfe62;
        5: enamel=16'hfbc2;
        6: enamel=16'hf982;
        7: enamel=16'h19f5;
        8: enamel=16'h069f;
        default: enamel=16'ha7ff;
    endcase
endfunction
function automatic [15:0] dim(input [15:0] c);
    dim={1'b0,c[15:12],1'b0,c[10:6],1'b0,c[4:1]};
endfunction
function automatic [15:0] ink(input [1:0] a,input [15:0] fg,input [15:0] bg);
    case(a)
        1: ink=dim(dim(fg))+dim(bg)+dim(dim(bg));
        2: ink=dim(fg)+dim(dim(fg))+dim(dim(bg));
        3: ink=fg;
        default: ink=bg;
    endcase
endfunction
wire [8:0] ax=x>136 ? x-9'd136 : 9'd136-x;
wire [8:0] ay=y>233 ? y-9'd233 : 9'd233-y;
wire [8:0] dy=y-button_y;
wire [8:0] by_abs=dy>22 ? dy-9'd22 : 9'd22-dy;
wire [8:0] result_dx=ax>51 ? ax-9'd51 : 9'd51-ax;
wire [8:0] bevel=ax+by_abs;
wire [7:0] drift=x[7:0]+scroll;
wire [7:0] dust=x[7:0]+age[7:0];
wire [7:0] speck=(y[7:0]*8'd53)^8'hc7;
wire [7:0] dash=drift+y[7:0];
wire [8:0] tail_y=x>=56 ? trail1 : x>=48 ? trail2 : x>=40 ? trail3 : trail4;
wire [8:0] tail_delta=y-tail_y;
wire [8:0] idle_tail=y-center;
wire [5:0] jet=x[5:0]+age[4:0]*6'd3;
wire [15:0] accent=mode==LOST ? PINK : CYAN;
wire [8:0] sweep=x+{2'b0,y[8:2]}-{age[6:0],2'b0};
wire [8:0] shuttle=x-age[9:1];
wire [8:0] shuttle2=x+age[8:0]+9'd84;
wire [8:0] bonus_y=y+9'd47-bird_y-{4'd0,flash};
function automatic bonus(input [8:0] px,input [8:0] py);
    bonus=(px>=66 && px<=74 && py>=5 && py<=7) ||
          (px>=69 && px<=71 && py>=2 && py<=10) ||
          (px>=81 && px<=83 && py<=12) ||
          (px>=78 && px<=86 && py>=10 && py<=12) ||
          (px>=78 && px<=80 && py>=2 && py<=4);
endfunction
reg [15:0] color,fg;
always @* begin
    color=sky; fg=WHITE;
    if(y<300 && y[3:0]==5 && dust==speck) color=ICE;
    if(y>270 && y<388 && y[2:0]==2 && x[5:0]==y[8:3] && age[5]^x[4])
        color=PINK;
    // Two streams of distant traffic pass behind the course at different speeds.
    if(shuttle<19 && y==319) color=shuttle>=15 ? ICE : 16'h3c5f;
    if(shuttle>=13 && shuttle<=16 && y==318) color=CYAN;
    if(shuttle2<13 && y==287) color=shuttle2<4 ? WHITE : 16'hfbd5;
    if(shuttle2>=2 && shuttle2<=4 && y==286) color=GOLD;
    if(!title) begin
        if(gate_ink) color=gate_color;
        if(x>=32 && x<69 && tail_delta<5 && (x>50 || jet[2]))
            color=x>=56 ? ICE : x>=48 ? CYAN : 16'h343a;
        if(x>=39 && x<62 && tail_delta==8 && jet[3]) color=GOLD;
        // Flight limits and status bar.
        if(y<45) begin
            color=NIGHT;
            if(y==43) color=16'h2356;
            if(y==44) color=(flash!=0 && mode==RUN) ? WHITE : CYAN;
            if(x>=136 && x<168 && y>=18 && y<=25 && x[2:0]<5)
                color=x[4:3]<=level ? MINT : 16'h2a52;
            if(x>=219 && x<=220 && y>=12 && y<=31) color=16'h21f0;
            if(y>=14 && y<=29 && ((x>=238 && x<=242)||(x>=248 && x<=252))) color=ICE;
        end
        if(y>=444) begin
            color=NIGHT;
            if(y<=446) color=y==444 ? WHITE : PINK;
            if(y>=451 && y<461 && dash[4:0]<15) color=16'h922f;
            if(y==466 || y==476) color=16'h304e;
            if(y==470 && drift[4:0]<14) color=16'hc9f4;
        end
    end else begin
        if(y==31 && ax>=59 && ax<95) color=16'h4579;
        if(y>=29 && y<=33 && ax>=96 && ax<=100) color=CYAN;
        if(x>51 && x<119 && idle_tail<6 && (jet>13 || x>=90))
            color=x>85 ? ICE : CYAN;
        if(x>60 && x<104 && (idle_tail==11 || idle_tail==12) && jet[3]) color=GOLD;
        if(x>71 && x<108 && (idle_tail==504 || idle_tail==505)) color=WHITE;
        if(y>=416 && y<=448 && ax<=62) color=INK;
        if((y==416 || y==448) && ax<61) color=16'h3994;
    end
    if(show && feather!=0) color=enamel(feather);
    if(mode==RUN && flash!=0 && y>45) begin
        if(bonus(x-9'd1,bonus_y-9'd2)) color=NIGHT;
        if(bonus(x,bonus_y)) color=GOLD;
    end
    if(mode==LOST && flash>19) color=dim(color)+dim(16'hffd9);
    if(modal) begin
        color=dim(color);
        if(ax<=108 && ay<=105 && ax+ay<=200) begin
            color=NIGHT;
            if(ax>=107 || ay>=104 || ax+ay>=199) color=accent;
            else if(ay>=101 && ax<36) color=accent;
            else if(y==185 && ax<80) color=16'h32b1;
            else if(y>=223 && y<258 && ax<81) color=INK;
        end
    end
    if(modal && mode==LOST) begin
        if(dy<=44 && result_dx<=47 && result_dx+by_abs<=62) begin
            color=x<136 ? INK : MINT;
            if(result_dx>=46 || by_abs>=21 || result_dx+by_abs>=61)
                color=x<136 ? CYAN : ICE;
        end
    end else if((title || modal) && dy<=44 && ax<=83 && bevel<=96) begin
        color=NIGHT;
        if(ax>=82 || by_abs>=21 || bevel>=95) color=ICE;
        else if(ax<=79 && by_abs<=18 && bevel<=91) begin
            color=(dy<8 || (age[5] && dy<12)) ? 16'h9fff : MINT;
            if(ax>=60 && ax<=67 && ax+{6'b0,by_abs[3:1]}==67 && by_abs<=8) color=NIGHT;
        end
    end
    if(kind2==LOGO) begin
        if(mask==1) color=NIGHT;
        if(mask==2) color=16'h914f;
        if(mask==3) begin
            if(y<102) color=y<73 ? WHITE : y<82 ? ICE : y<90 ? 16'h5fff : CYAN;
            else color=y<119 ? 16'hfff3 : y<128 ? GOLD : y<140 ? 16'hfc85 : 16'hfb0c;
            if(sweep<10) color=dim(color)+dim(WHITE);
        end
    end else if(kind2!=NONE) begin
        case(kind2)
            LABEL: fg=CYAN;
            DARK_TEXT: fg=NIGHT;
            WHITE_TEXT: fg=WHITE;
            RECORD: fg=GOLD;
            default: fg=(mode==RUN && flash!=0) ? GOLD : WHITE;
        endcase
        color=ink(mask,fg,color);
    end
end
always @(posedge clk) pix_data<=color;
endmodule

