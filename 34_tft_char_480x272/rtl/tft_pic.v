// Portrait in the mounted panel orientation. Preserve the native 480x272 scan.
module tft_pic (
    input  wire        tft_clk_9m, sys_rst_n,
    input  wire [9:0]  pix_x, pix_y,
    input  wire [23:0] hms, ymd,
    input wire [1:0] theme,scenery,
    input wire [2:0] brightness,
    input wire level_hint,
    input  wire [1:0]  page,
    input  wire [23:0] pending_value,
    input  wire [3:0]  held,
    input  wire [2:0]  weekday,
    input  wire [1:0]  field,
    input  wire        editing, rtc_ok, date_ok,
    output reg  [15:0] pix_data
);
localparam [15:0] BG = 16'h08a4, WHITE = 16'hffbe, MINT = 16'h76fb,
                  MUTED = 16'ha5fa, DIM = 16'h2249, GOLD = 16'hfe90;

// Panel (0,0) is the bottom left corner in the photograph.
wire [9:0] x = pix_y;
wire [9:0] y = 10'd479 - pix_x;
reg [23:0] time_bcd, date_bcd;
reg [1:0] menu,style,view;
reg [2:0] level;
reg hint;
reg [23:0] draft;
reg [3:0] pushed;
reg [2:0] dow;
reg [1:0] part;
reg setting, synced, valid_date;
always @(posedge tft_clk_9m or negedge sys_rst_n)
    if (!sys_rst_n) begin
        time_bcd <= 0;
        style<=0; view<=0; level<=5; hint<=0;
        menu<=0; draft<=0; pushed<=0;
        date_bcd <= 0;
        dow <= 0;
        part <= 0;
        setting <= 0;
        synced <= 0;
        valid_date <= 0;
    end else if (pix_x == 0 && pix_y == 0) begin
        time_bcd <= hms;
        style<=theme; view<=scenery; level<=brightness; hint<=level_hint;
        menu<=page; draft<=pending_value; pushed<=held;
        date_bcd <= ymd;
        dow <= weekday;
        part <= field;
        setting <= editing || (field != 0);
        synced <= rtc_ok;
        valid_date <= date_ok;
    end


// The landscape and font ROMs have the same one-clock latency as tft_ctrl.
wire in_menu = menu!=0;
wire is_date = menu==1;
wire [9:0] scene_y = in_menu ? y+10'd70 : y;
wire banner = scene_y<150 && x<272;
wire [15:0] scene_addr = banner ? ({6'd0,scene_y} * 16'd272 + {6'd0,x}) : 16'd0;
wire [15:0] scene,alternate;
vistas extra(.clk(tft_clk_9m),.x(x),.y(scene_y),.mode(view),.rgb(alternate));
landscape picture(.clk(tft_clk_9m),.addr(scene_addr),.rgb(scene));

// Centres of the four lines, in portrait coordinates.
localparam [9:0] YEAR_Y=180, MONTH_Y=232, WEEK_Y=290, TIME_Y=377;
wire year_row = y>=YEAR_Y-14 && y<YEAR_Y+14;
wire month_row = y>=MONTH_Y-22 && y<MONTH_Y+22;
wire week_row = y>=WEEK_Y-20 && y<WEEK_Y+20;
wire time_row = y>=TIME_Y-22 && y<TIME_Y+22;
wire foot = y>=445 && y<463;
wire [15:0] date_color = !valid_date && !setting ? GOLD : WHITE;
wire [15:0] active = setting ? GOLD : MINT;
wire [15:0] weekday_color = (dow==0 || dow==6) ? GOLD : MINT;
wire year_select = part==1;
wire month_select = part==2;
wire day_select = part==3;
wire [5:0] seconds = time_bcd[6:4]*6'd10 + {2'd0,time_bcd[3:0]};

// Three identical rows, minus on the left, plus on the right.
wire [1:0] line_no = y<219 ? 2'd0 : y<302 ? 2'd1 : 2'd2;
wire [9:0] row_y = line_no==0 ? 10'd139 : line_no==1 ? 10'd222 : 10'd305;
wire [9:0] ry = y-row_y;
wire [7:0] value = line_no==0 ? draft[23:16] : line_no==1 ? draft[15:8] : draft[7:0];
wire [5:0] unit_id = is_date ? (line_no==0 ? 6'd50 : line_no==1 ? 6'd51 : 6'd48)
                              : (line_no==0 ? 6'd46 : line_no==1 ? 6'd52 : 6'd53);
wire right = x>=136;
wire [9:0] bx = right ? x-10'd192 : x-10'd16;
wire [9:0] by = ry-10'd6;
wire [9:0] ax = right ? x-10'd143 : x-10'd15;
wire [9:0] ay = y-10'd401;
function rounded;
    input [9:0] u,v,w;
    reg [9:0] a,b;
    begin
        a=u<w/2 ? u : w-1'b1-u;
        b=v<32 ? v : 10'd63-v;
        rounded=u<w && v<64 && a+b>=6 && (a>=1 || b>=9) && (b>=1 || a>=9);
    end
endfunction
wire step_box = rounded(bx,by,64);
wire end_box = rounded(ax,ay,114);
wire step_mark = (bx>=19 && bx<45 && by>=30 && by<34) ||
                 (right && bx>=30 && bx<34 && by>=19 && by<45);
wire [3:0] step_id = (right ? 4'd4 : 4'd3) + {1'd0,line_no,1'b0};
wire [15:0] button_fill = right ? (pushed==10 ? WHITE : MINT) :
                                  (pushed==9 ? 16'h3b31 : 16'h1948);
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
    if (in_menu) begin
        if(menu==3 && y>=94 && y<118) begin
            letter(44,109,94,24,WHITE);
            letter(45,139,94,24,MINT);
        end else if(menu==3 && ry<24) begin
            letter(58+line_no*2,109,row_y,24,WHITE);
            letter(59+line_no*2,139,row_y,24,WHITE);
        end else if(menu==3 && ry>=24 && ry<76) show=0;
        else if (y>=94 && y<118) begin
            letter(44,82,94,24,WHITE);
            letter(45,110,94,24,WHITE);
            letter(is_date ? 48 : 46,138,94,24,MINT);
            letter(is_date ? 49 : 47,166,94,24,MINT);
        end else if (ry<24)
            letter(unit_id,124,row_y,24,MUTED);
        else if (is_date && line_no==0 && ry>=34 && ry<62) begin
            letter(23,88,row_y+10'd34,24,WHITE);
            letter(21,112,row_y+10'd34,24,WHITE);
            letter(6'd21+{2'b0,value[7:4]},136,row_y+10'd34,24,WHITE);
            letter(6'd21+{2'b0,value[3:0]},160,row_y+10'd34,24,WHITE);
        end else if (ry>=26 && ry<70 && !(is_date && line_no==0))
            pair(value,103,row_y+10'd48,WHITE);
        else if (y>=421 && y<445) begin
            letter(54,45,421,24,WHITE);
            letter(55,75,421,24,WHITE);
            letter(56,173,421,24,BG);
            letter(57,203,421,24,BG);
        end
    end else if (year_row) begin
        letter(23,73,YEAR_Y-10'd14,24,MUTED);
        letter(21,97,YEAR_Y-10'd14,24,MUTED);
        letter(6'd21+{2'd0,date_bcd[23:20]},121,YEAR_Y-10'd14,24,MUTED);
        letter(6'd21+{2'd0,date_bcd[19:16]},145,YEAR_Y-10'd14,24,MUTED);
        letter(31,174,YEAR_Y-10'd14,24,MUTED);
        if (year_select || (!valid_date && !setting)) fg=GOLD;
    end else if (month_row) begin
        pair(date_bcd[15:8],22,MONTH_Y,month_select ? GOLD : date_color);
        pair(date_bcd[7:0],142,MONTH_Y,day_select ? GOLD : date_color);
        if (y>=MONTH_Y-18) begin
            letter(19,90,MONTH_Y-10'd18,40,month_select ? GOLD : date_color);
            letter(20,210,MONTH_Y-10'd18,40,day_select ? GOLD : date_color);
        end
    end else if (week_row) begin
        letter(10,66,WEEK_Y-10'd20,40,weekday_color);
        letter(11,116,WEEK_Y-10'd20,40,weekday_color);
        letter(6'd12+{3'd0,dow},166,WEEK_Y-10'd20,40,weekday_color);
    end else if (time_row) begin
        pair(time_bcd[23:16],19,TIME_Y,setting && part==0 ? GOLD : WHITE);
        pair(time_bcd[15:8],103,TIME_Y,setting && part==0 ? GOLD : WHITE);
        pair(time_bcd[7:0],187,TIME_Y,active);
    end else if (foot) begin
        // RTC / FPGA / SET and 24H.
        letter(setting ? 39 : synced ? 32 : 35,34,445,14,active);
        letter(setting ? 40 : synced ? 33 : 36,47,445,14,active);
        letter(setting ? 33 : synced ? 34 : 37,60,445,14,active);
        if (!setting && !synced) letter(38,73,445,14,active);
        letter(41,214,445,14,MUTED);
        letter(42,227,445,14,MUTED);
        letter(43,240,445,14,MUTED);
    end
    if (x>=272 || y>=480) show=0;
end

wire [2:0] gauge=line_no==0 ? {1'b0,style}+1'b1 : line_no==1 ? {1'b0,view}+1'b1 : level;
wire [9:0] gx=x-(line_no==2 ? 10'd98 : 10'd114);
wire gauge_pixel=menu==3 && ry>=42 && ry<54 && gx<(line_no==2 ? 80 : 48) && gx[3:0]<12;
wire [9:0] hx=x-10'd98;
wire [1:0] ink;
clock_font font(.clk(tft_clk_9m),.glyph(glyph),.col(col),.row(row),.ink(ink));
wire [9:0] tx = x-10'd17;
wire [7:0] tick = tx[9:2];
wire scale = tx<240 && !tx[1] && y<431 && (y>=425 || (tick%5==0 && y>=419));
wire underline = (year_select && y>=YEAR_Y+17 && y<YEAR_Y+20 && x>=77 && x<195) ||
                 (month_select && y>=MONTH_Y+24 && y<MONTH_Y+27 && x>=22 && x<130) ||
                 (day_select && y>=MONTH_Y+24 && y<MONTH_Y+27 && x>=142 && x<250);
wire flank = y==YEAR_Y && ((x>=23 && x<61) || (x>=211 && x<249));
wire rule = y==332 && x>=20 && x<252;
wire [9:0] dot_x = x<136 ? x-10'd91 : x-10'd175;
wire [9:0] dot_y = y<TIME_Y ? y-(TIME_Y-10'd11) : y-(TIME_Y+10'd6);
wire colon = dot_x<6 && dot_y<6 &&
             ((dot_x!=0 && dot_x!=5) || (dot_y!=0 && dot_y!=5));
wire led = (x>=19 && x<27 && y>=452 && y<456) ||
           (x>=21 && x<25 && y>=450 && y<458) ||
           (x>=20 && x<26 && y>=451 && y<457);

// Register non-ROM graphics alongside the ROM address, not one clock later.
reg is_scene, is_text;
reg [15:0] color, paper;
always @(posedge tft_clk_9m or negedge sys_rst_n)
    if (!sys_rst_n) begin
        is_scene <= 0;
        paper <= BG;
        is_text <= 0;
        color <= 0;
    end else begin
        is_scene <= banner;
        is_text <= show;
        paper <= in_menu && end_box ? button_fill : BG;
        if (show) color <= fg;
        else if (in_menu) begin
            if(gauge_pixel) color<=gx[6:4]<gauge ? MINT : DIM;
            else if (step_box && step_mark) color <= pushed==step_id ? BG : MINT;
            else if (step_box) color <= pushed==step_id ? MINT : 16'h1948;
            else if (end_box) color <= button_fill;
            else if (y==130 && x>=16 && x<256) color <= DIM;
            else color <= BG;
        end
        else if(hint && y>=450 && y<459 && hx<80 && hx[3:0]<12) color<=hx[6:4]<level ? GOLD : DIM;
        else if (underline) color <= GOLD;
        else if (flank || rule) color <= DIM;
        else if (colon) color <= MUTED;
        else if (led) color <= active;
        else if (scale) color <= tick<seconds ? active : DIM;
        else color <= BG;
    end

// Four levels of RGB565 coverage, including transparent and solid.
always @* begin
    pix_data = color;
    if (is_scene) pix_data = view==0 ? scene : alternate;
    else if (is_text) begin
        case (ink)
            0: pix_data = paper;
            1: pix_data = color==BG ? 16'h4cb3 : color==MINT ? 16'h2a6b : color==MUTED ? 16'h4209 :
                          color==GOLD ? 16'h5a88 : 16'h5acb;
            2: pix_data = color==BG ? 16'h2a6b : color==MINT ? 16'h4cb3 : color==MUTED ? 16'h73f3 :
                          color==GOLD ? 16'hacca : 16'had75;
            default: pix_data = color;
        endcase
    end
    if(!is_scene) begin
        case(pix_data)
            BG: if(style!=0) pix_data=style==1 ? 16'h1806 : 16'h1821;
            WHITE: if(style!=0) pix_data=style==1 ? 16'hf73f : 16'hff99;
            MINT: if(style!=0) pix_data=style==1 ? 16'hccbf : 16'hfd48;
            GOLD: if(style!=0) pix_data=style==1 ? 16'h6fdf : 16'haf14;
            MUTED: if(style!=0) pix_data=style==1 ? 16'hc53d : 16'hd58e;
            DIM: if(style!=0) pix_data=style==1 ? 16'h51d0 : 16'h6225;
            16'h1948: if(style!=0) pix_data=style==1 ? 16'h310b : 16'h39a4;
            default: ;
        endcase
    end
end
endmodule
