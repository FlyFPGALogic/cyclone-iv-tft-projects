// Three-stage portrait compositor. The wallpaper stays still while the two
// rows of icons move through a shared 544-pixel virtual canvas.
module desktop(
    input wire clk,frame,rtc_ok,date_ok,second,running,
    input wire [9:0] pix_x,pix_y,
    input wire [8:0] offset,
    input wire [2:0] app,brightness,weekday,pressed_icon,
    input wire [1:0] page,theme,scenery,
    input wire [23:0] hms,ymd,pending_value,elapsed,
    output reg [15:0] color
);
localparam HOME=0,CLOCK=1,DATE=4,WATCH=5;
localparam [15:0] BG=16'h0023,WHITE=16'hdfff,MUTED=16'h8d5b,PANEL=16'h08ac;
reg [23:0] digits,calendar;
reg [2:0] dow;
always @(posedge clk) if(frame) begin
    digits<=app==WATCH ? elapsed : hms;
    calendar<=ymd; dow<=weekday;
end
wire [15:0] accent=theme==0 ? 16'h27ff : theme==1 ? 16'hfe8e : 16'hc53f;
wire [8:0] x=pix_y[8:0],y=9'd479-pix_x[8:0];
wire [9:0] virtual_x={1'b0,x}+offset;
wire right_page=virtual_x>=272;
wire [8:0] u=virtual_x[8:0]-(right_page ? 9'd272 : 9'd0);
wire [1:0] col=u<92 ? 2'd0 : u<180 ? 2'd1 : 2'd2;
wire [1:0] first_col=u<68 ? 0 : u<136 ? 1 : u<204 ? 2 : 3;
wire [2:0] icon=right_page ? 3'd3+col : first_col==2 ? 3'd6 : first_col==3 ? 3'd2 : {1'b0,first_col};
wire [8:0] ix= !right_page ? u-9'd2-first_col*9'd68 : u-(col==0 ? 9'd16 : col==1 ? 9'd104 : 9'd192);
wire [8:0] iy=y-9'd304;
wire [8:0] sky_y=y-9'd140;
wire [8:0] sky_x=scenery==1 ? 9'd271-x : x;
wire [13:0] address=sky_y[7:1]*14'd136+{6'd0,sky_x[8:1]};
reg [3:0] alps[0:10199],icons[0:7167];
(* romstyle="logic" *) reg [15:0] pal[0:15];
reg [15:0] glyphs[0:1567];
initial begin
    $readmemh("alps.mem",alps);
    $readmemh("alps_pal.mem",pal);
    $readmemh("icons.mem",icons);
    $readmemh("glyphs.mem",glyphs);
end
function automatic [15:0] paint(input [3:0] c,input [1:0] hue);
    case(c)
        1:paint=16'h0848;
        2:paint=hue==0 ? 16'h08eb : hue==1 ? 16'h18cb : 16'h20aa;
        3:paint=hue==0 ? 16'h11f1 : hue==1 ? 16'h29b2 : 16'h3950;
        4:paint=hue==0 ? 16'h0418 : hue==1 ? 16'h533d : 16'ha278;
        5:paint=hue==0 ? 16'h27ff : hue==1 ? 16'ha45f : 16'hfb3b;
        default:paint=16'hffff;
    endcase
endfunction
wire [8:0] px=x-9'd8,py=y-9'd36;
wire [8:0] date_x=x-9'd24;
wire [8:0] bx=x<136 ? x-9'd56 : x-9'd184;
wire [8:0] by=y-(page!=0 ? 9'd384 : 9'd328);
wire [1:0] row=y<208 ? 2'd0 : y<288 ? 2'd1 : 2'd2;
wire [8:0] ry=y-(row==0 ? 9'd136 : row==1 ? 9'd216 : 9'd296);
wire [7:0] val=page==3 ? (row==0 ? {6'b0,theme}+8'd1 :
                          row==1 ? {6'b0,scenery}+8'd1 : {5'd0,brightness}) :
               row==0 ? pending_value[23:16] : row==1 ? pending_value[15:8] : pending_value[7:0];
wire [8:0] edit_x=x-9'd120;
wire [8:0] sign_x=x<136 ? x-9'd32 : x-9'd208;
wire [8:0] lx=x-9'd104;
wire [8:0] label_x=x-9'd120;
wire [8:0] abs_x=x<136 ? 9'd136-x : x-9'd136;

wire [8:0] dot_x=x<(second ? 148 : 124) ? (second ? 9'd148 : 9'd124)-x : x-(second ? 9'd148 : 9'd124);
reg [6:0] glyph;
reg [3:0] gx,gy;
reg [15:0] bg,fg;
reg backdrop,show_icon;
reg [3:0] digit;
always @* begin
    case(px[7:5])
        0:digit=digits[23:20]; 1:digit=digits[19:16];
        3:digit=digits[15:12]; 4:digit=digits[11:8];
        6:digit=digits[7:4]; 7:digit=digits[3:0];
        default:digit=10;
    endcase
    bg=BG; fg=WHITE; glyph=15; gx=x[3:0]; gy=y[3:0];
    backdrop=0; show_icon=0;
    // Common status line. The dot shows whether both date and time are valid.
    if(y>=8 && y<24) begin
        gy=y[3:0]-4'd8;
        if(x>=16 && x<64) begin
            glyph=rtc_ok ? 7'd90+{5'd0,x[5:4]} : x<48 ? 7'd93+{5'd0,x[5:4]} : 7'd15;
            fg=MUTED;
        end
        if(x>=68 && x<74 && y>=13 && y<19) bg=rtc_ok && date_ok ? accent : 16'hfcaa;
        if(x>=216 && x<256 && x[2:0]<5 && y>=17-{6'd0,x[5:3]} && y<21)
            bg=({1'b0,x[5:3]}-4'd3)<brightness ? accent : PANEL;
    end
    if(y==30 && abs_x<120) bg=abs_x>104 ? accent : 16'h11af;
    if(y>=12 && y<20 && abs_x<22 && (x[2:0]+y[2:0])%8<3) bg=16'h32b5;
    if(y>=44 && y<94 && abs_x>128 && y[2:0]==3) bg=16'h2292;
    if(page==0 && py<64 && px<256) begin
        if(py>=8 && py<=57) bg=16'h0045;
        if(py>=12 && py<=53) bg=16'h0066;
    end
    if(page==0) begin
        if(px<256 && py<64) begin
            glyph=7'd16+{2'd0,digit,py[5]};
            gx=px[4:1]; gy=py[4:1];
            if(px>=160) fg=accent;
            if(px[7:5]==2 || px[7:5]==5) fg=digits[0] ? 16'h3439 : accent;
            if(app==WATCH && px[7:5]==5) begin
                glyph=15;
                if(px[4:0]>=13 && px[4:0]<19 && py>=46 && py<52) bg=accent;
            end
        end
        if(y>=108 && y<124 && date_x<224) begin
            gx=date_x[3:0]; gy=y[3:0]-4'd12; fg=MUTED;
            case(date_x[7:4])
                0:glyph=2; 1:glyph=0;
                2:glyph={3'd0,calendar[23:20]}; 3:glyph={3'd0,calendar[19:16]};
                4:glyph=76; 5:glyph={3'd0,calendar[15:12]}; 6:glyph={3'd0,calendar[11:8]};
                7:glyph=77; 8:glyph={3'd0,calendar[7:4]}; 9:glyph={3'd0,calendar[3:0]};
                10:glyph=78; 11:glyph=82; 12:glyph=83; 13:glyph=7'd84+dow;
                default:glyph=15;
            endcase
        end
        if(sky_y<150) backdrop=1;
        if(app==HOME) begin
            if(ix<64 && iy<64) show_icon=1;
            if(y>=378 && y<394 && ix>=16 && ix<48) begin
                gx=ix[3:0]; gy=y[3:0]-4'd10;
                glyph=icon==6 ? 7'd96+ix[5] : 7'd38+{3'd0,icon,ix[5]};
            end
            if(y==426 && abs_x>32 && abs_x<120) bg=abs_x>=108 ? 16'h2357 : 16'h10ee;
            if(y>=424 && y<429) begin
                if((x>=121 && x<127) || (x>=145 && x<151)) bg=16'h42af;
                if(dot_x<9) bg=accent;
            end
        end else begin
            if(y>=294 && y<310 && label_x<32) begin
                glyph=7'd36+{3'd0,app,label_x[4]};
                gx=label_x[3:0]; gy=y[3:0]-4'd6; fg=accent;
            end
            if(by<64) begin
                if(app==WATCH) begin
                    if(abs_x>=8 && abs_x<120) begin
                        bg=x<136 ? PANEL : 16'h1152;
                        if(by==0 || by==(page!=0 ? 47 : 63) || abs_x==8 || abs_x==119)
                            bg=x<136 ? 16'h2253 : accent;
                    end
                    if(bx<32 && by>=24 && by<40) begin
                        glyph=(x<136 ? 7'd58 : running ? 7'd62 : 7'd60)+bx[4];
                        gx=bx[3:0]; gy=by[3:0]-4'd8; fg=x<136 ? WHITE : accent;
                    end
                end else begin
                    if(abs_x<100) bg=(by==0 || by==63 || abs_x==99) ? accent : 16'h1152;
                    if(lx<64 && by>=24 && by<40) begin
                        glyph=(app==DATE ? 7'd54 : 7'd50)+lx[5:4];
                        gx=lx[3:0]; gy=by[3:0]-4'd8; fg=accent;
                    end
                end
            end
        end
    end else begin
        if(y>=56 && y<88 && lx<64) begin
            glyph=(page==1 ? 7'd44 : page==2 ? 7'd38 : 7'd48)+lx[5];
            gx=lx[4:1]; gy=(y[4:1]-4'd12); fg=accent;
        end
        if(ry<64) begin
            if(abs_x<120 && (abs_x<113 || (ry>=7 && ry<57))) begin
                bg=abs_x>72 ? 16'h1110 : PANEL;
                if(ry==0 || ry==63 || abs_x==119) bg=16'h2253;
                if(abs_x==119 && ry>=20 && ry<44) bg=accent;
            end
            if(sign_x<32 && ry>=16 && ry<48) begin
                glyph=x<136 ? 7'd12 : 7'd13; gx=sign_x[4:1]; gy=ry[4:1]-4'd8; fg=accent;
            end else if(ry>=8 && ry<24 && label_x<32) begin
                glyph=page==3 ? 7'd70+{4'd0,row,label_x[4]} :
                      (page==1 ? 7'd76 : 7'd79)+row;
                gx=page==3 ? label_x[3:0] : label_x[3:0]-4'd8;
                if(page!=3 && (label_x<8 || label_x>=24)) glyph=15;
                gy=ry[3:0]-4'd8; fg=MUTED;
            end else if(ry>=32 && ry<48 && edit_x<32) begin
                glyph={3'd0,edit_x[4] ? val[3:0] : val[7:4]};
                gx=edit_x[3:0]; gy=ry[3:0];
            end
        end
        if(by<48) begin
            if(abs_x>=8 && abs_x<120) begin
                        bg=x<136 ? PANEL : 16'h1152;
                        if(by==0 || by==(page!=0 ? 47 : 63) || abs_x==8 || abs_x==119)
                            bg=x<136 ? 16'h2253 : accent;
                    end
            if(bx<32 && by>=16 && by<32) begin
                glyph=(x<136 ? 7'd66 : 7'd68)+bx[4];
                gx=bx[3:0]; gy=by[3:0]; fg=x<136 ? WHITE : accent;
            end
        end
    end
end
reg [3:0] index,icon_q,gx_q;
reg [15:0] line,fg1,bg1,sky,front;
reg pic1,icon1,pic2,pressed;
reg [1:0] hue;
wire [15:0] ink=paint(icon_q,hue);
always @(posedge clk) begin
    index<=alps[address];
    icon_q<=icons[{icon,iy[5:1],ix[5:1]}];
    line<=glyphs[{glyph,gy}]; gx_q<=gx;
    fg1<=fg; bg1<=bg; pic1<=backdrop; icon1<=show_icon;
    hue<=right_page ? col : icon==6 ? 2'd2 : icon==2 ? 2'd0 : first_col;
    pressed<=pressed_icon==icon+1'b1;
    sky<=pal[index]; pic2<=pic1;
    front<=icon1 && icon_q!=0 ?
        (pressed ? {1'b0,ink[15:12],1'b0,ink[10:6],1'b0,ink[4:1]} : ink) :
        line[~gx_q] ? fg1 : bg1;
    color<=pic2 ? (scenery==2 ? {sky[4:0],sky[10:5],sky[15:11]} : sky) : front;
end
endmodule

