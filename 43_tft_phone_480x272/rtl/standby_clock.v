// Boot-only view of the original alpine clock. Three cycles to TFT RGB.
module standby_clock(
    input wire clk,frame,rtc_ok,date_ok,
    input wire [9:0] pix_x,pix_y,
    input wire [23:0] hms,ymd,
    input wire [2:0] weekday,
    output wire [14:0] boot_addr,output wire [1:0] tile_pos,
    input wire [8:0] boot_word,input wire [5:0] sky_index,
    output reg [15:0] color
);
localparam [15:0] BG = 16'h08a4, WHITE = 16'hffbe, MINT = 16'h76fb,
                  MUTED = 16'ha5fa, DIM = 16'h2249, GOLD = 16'hfe90;

// Panel (0,0) is the bottom left corner in the photograph.
wire [9:0] x = pix_y;
wire [9:0] y = 10'd479 - pix_x;
reg [23:0] time_bcd, date_bcd;

reg [2:0] dow;
reg valid_date,synced;
always @(posedge clk) if(frame) begin
    time_bcd<=hms; date_bcd<=ymd; dow<=weekday;
    valid_date<=date_ok; synced<=rtc_ok;
end
// Centres of the four lines, in portrait coordinates.
localparam [9:0] YEAR_Y=180, MONTH_Y=232, WEEK_Y=290, TIME_Y=377;
wire year_row = y>=YEAR_Y-14 && y<YEAR_Y+14;
wire month_row = y>=MONTH_Y-22 && y<MONTH_Y+22;
wire week_row = y>=WEEK_Y-20 && y<WEEK_Y+20;
wire time_row = y>=TIME_Y-22 && y<TIME_Y+22;
wire foot = y>=445 && y<463;
wire [15:0] date_color = !valid_date ? GOLD : WHITE;
wire [15:0] active = MINT;
wire [15:0] weekday_color = (dow==0 || dow==6) ? GOLD : MINT;
wire [5:0] seconds = time_bcd[6:4]*6'd10 + {2'd0,time_bcd[3:0]};

reg [5:0] glyph, col, row;
reg [15:0] fg;
reg show;
task letter;
    input [5:0] id;
    input [9:0] left, top, width;
    input [15:0] color;
    reg [9:0] u,v;
    begin
        u = x-left;
        v = y-top;
        if (u<width) begin
            show=1;
            glyph=id;
            col=u[5:0];
            row=v[5:0];
            fg=color;
        end
    end
endtask
task pair;
    input [7:0] digits;
    input [9:0] left, centre;
    input [15:0] color;
    begin
        letter({2'b0,digits[7:4]},left,centre-10'd22,32,color);
        letter({2'b0,digits[3:0]},left+10'd34,centre-10'd22,32,color);
    end
endtask
always @* begin
    glyph=0; col=0; row=0; show=0; fg=WHITE;
    if (year_row) begin
        letter(23,73,YEAR_Y-10'd14,24,MUTED);
        letter(21,97,YEAR_Y-10'd14,24,MUTED);
        letter(6'd21+{2'd0,date_bcd[23:20]},121,YEAR_Y-10'd14,24,MUTED);
        letter(6'd21+{2'd0,date_bcd[19:16]},145,YEAR_Y-10'd14,24,MUTED);
        letter(31,174,YEAR_Y-10'd14,24,MUTED);
        if (!valid_date) fg=GOLD;
    end else if (month_row) begin
        pair(date_bcd[15:8],22,MONTH_Y,date_color);
        pair(date_bcd[7:0],142,MONTH_Y,date_color);
        if (y>=MONTH_Y-18) begin
            letter(19,90,MONTH_Y-10'd18,40,date_color);
            letter(20,210,MONTH_Y-10'd18,40,date_color);
        end
    end else if (week_row) begin
        letter(10,66,WEEK_Y-10'd20,40,weekday_color);
        letter(11,116,WEEK_Y-10'd20,40,weekday_color);
        letter(6'd12+{3'd0,dow},166,WEEK_Y-10'd20,40,weekday_color);
    end else if (time_row) begin
        pair(time_bcd[23:16],19,TIME_Y,WHITE);
        pair(time_bcd[15:8],103,TIME_Y,WHITE);
        pair(time_bcd[7:0],187,TIME_Y,active);
    end else if (foot) begin
        // RTC / FPGA and 24H.
        letter(synced ? 32 : 35,34,445,14,active);
        letter(synced ? 33 : 36,47,445,14,active);
        letter(synced ? 34 : 37,60,445,14,active);
        if (!synced) letter(38,73,445,14,active);
        letter(41,214,445,14,MUTED);
        letter(42,227,445,14,MUTED);
        letter(43,240,445,14,MUTED);
    end
    if (x>=272 || y>=480) show=0;
end

wire [9:0] tx = x-10'd17;
wire [7:0] tick = tx[9:2];
wire scale = tx<240 && !tx[1] && y<431 && (y>=425 || (tick%5==0 && y>=419));
wire flank = y==YEAR_Y && ((x>=23 && x<61) || (x>=211 && x<249));
wire rule = y==332 && x>=20 && x<252;
wire [9:0] dot_x = x<136 ? x-10'd91 : x-10'd175;
wire [9:0] dot_y = y<TIME_Y ? y-(TIME_Y-10'd11) : y-(TIME_Y+10'd6);
wire colon = dot_x<6 && dot_y<6 &&
             ((dot_x!=0 && dot_x!=5) || (dot_y!=0 && dot_y!=5));
wire led = (x>=19 && x<27 && y>=452 && y<456) ||
           (x>=21 && x<25 && y>=450 && y<458) ||
           (x>=20 && x<26 && y>=451 && y<457);


// x,y are portrait coordinates. Font samples occupy addresses 10200..20723.
reg [15:0] glyph_addr;
wire [14:0] r={9'd0,row};
wire [14:0] n={9'd0,glyph};
always @* begin
    if(glyph<10) glyph_addr=(n*15'd44+r)*15'd32;
    else if(glyph<21) glyph_addr=15'd14080+((n-15'd10)*15'd40+r)*15'd40;
    else if(glyph<32) glyph_addr=15'd31680+((n-15'd21)*15'd28+r)*15'd24;
    else glyph_addr=16'd39072+((n-15'd32)*15'd18+r)*15'd14;
end
wire [15:0] font_offset=glyph_addr+{10'd0,col};

wire banner=y<150;
assign boot_addr=banner ? y[7:1]*15'd136+{7'd0,x[8:1]} :
                          15'd10200+{1'b0,font_offset[15:2]};
assign tile_pos={y[0],x[0]};
reg [1:0] lane;
reg pic1,pic2,text1;
reg [15:0] base,letters,sky;
wire [1:0] ink=boot_word[{lane,1'b0}+:2];
always @(posedge clk) begin
    pic1<=banner; pic2<=pic1; text1<=show; lane<=font_offset[1:0];
    if(show) base<=fg;
    else if(flank || rule) base<=DIM;
    else if(colon) base<=MUTED;
    else if(led) base<=active;
    else if(scale) base<=tick<seconds ? active : DIM;
    else base<=BG;
    if(!text1) letters<=base;
    else case(ink)
        0: letters<=BG;
        1: letters<=base==MINT ? 16'h2a6b : base==MUTED ? 16'h4209 : base==GOLD ? 16'h5a88 : 16'h5acb;
        2: letters<=base==MINT ? 16'h4cb3 : base==MUTED ? 16'h73f3 : base==GOLD ? 16'hacca : 16'had75;
        default: letters<=base;
    endcase
    color<=pic2 ? sky : letters;
end
always @* begin
    case (sky_index)
        6'd0: sky=16'h1128;
        6'd1: sky=16'h1149;
        6'd2: sky=16'h118a;
        6'd3: sky=16'h19ab;
        6'd4: sky=16'h19ec;
        6'd5: sky=16'h1a0d;
        6'd6: sky=16'h224e;
        6'd7: sky=16'h226f;
        6'd8: sky=16'h22b0;
        6'd9: sky=16'h2af0;
        6'd10: sky=16'h3331;
        6'd11: sky=16'h3b72;
        6'd12: sky=16'h43b3;
        6'd13: sky=16'h4bf3;
        6'd14: sky=16'h5434;
        6'd15: sky=16'h5c75;
        6'd16: sky=16'h64b5;
        6'd17: sky=16'h7cf5;
        6'd18: sky=16'h9514;
        6'd19: sky=16'had54;
        6'd20: sky=16'hc573;
        6'd21: sky=16'hdd93;
        6'd22: sky=16'hf5d2;
        6'd23: sky=16'hf612;
        6'd24: sky=16'hfe32;
        6'd25: sky=16'hfe73;
        6'd26: sky=16'hfeb3;
        6'd27: sky=16'hfef3;
        6'd28: sky=16'hffb8;
        6'd29: sky=16'hff55;
        6'd30: sky=16'hff17;
        6'd31: sky=16'hbebb;
        6'd32: sky=16'hc471;
        6'd33: sky=16'hac12;
        6'd34: sky=16'h9413;
        6'd35: sky=16'h7bb3;
        6'd36: sky=16'h5331;
        6'd37: sky=16'h5b71;
        6'd38: sky=16'h6c13;
        6'd39: sky=16'h84b4;
        6'd40: sky=16'hfe75;
        6'd41: sky=16'he532;
        6'd42: sky=16'hbc72;
        6'd43: sky=16'h93f2;
        6'd44: sky=16'h2a4d;
        6'd45: sky=16'h32af;
        6'd46: sky=16'h4330;
        6'd47: sky=16'h53b2;
        6'd48: sky=16'h08e6;
        6'd49: sky=16'h1148;
        6'd50: sky=16'h11ca;
        6'd51: sky=16'h224d;
        6'd52: sky=16'h4b71;
        6'd53: sky=16'h53f2;
        6'd54: sky=16'h7494;
        6'd55: sky=16'h9d55;
        6'd56: sky=16'hcd73;
        6'd57: sky=16'hedd3;
        6'd58: sky=16'hfe73;
        6'd59: sky=16'hff76;
        6'd60: sky=16'h08a4;
        6'd61: sky=16'h0906;
        6'd62: sky=16'h1189;
        6'd63: sky=16'h328e;
    endcase
end
endmodule
