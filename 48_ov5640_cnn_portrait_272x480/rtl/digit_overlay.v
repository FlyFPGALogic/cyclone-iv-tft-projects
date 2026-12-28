`timescale 1ns/1ps
// The preview reads a separate copy of the CNN input. Never feed
// the overlay back into the capture path.
module digit_overlay #(
    parameter MIN_MARGIN = 1800
)(
    input wire clk, rst_n, de,
    input wire [9:0] x, y,
    input wire [15:0] rgb,
    output reg [15:0] out_rgb
);
    wire we, start, reject, busy, done;
    wire [9:0] addr;
    wire [7:0] pixel;
    wire [3:0] digit;
    wire [23:0] margin;
    wire [9:0] permille;
    wire [15:0] confidence_bcd;
    wire [15:0] camera;
    digit_view preview(clk,rst_n,de,x,y,rgb,camera);
    digit_roi roi(clk,rst_n,de,x,y,rgb,busy,we,addr,pixel,start,reject);
    digit_cnn cnn(clk,rst_n,we,addr,pixel,start,busy,done,digit,margin,permille,confidence_bcd);

    // Hold results across display scans. A changed prediction must
    // survive a second inference before we turn the frame green.
    reg has_input, input_pending;
    reg [15:0] result_bcd, shown_bcd;
    reg [9:0] result_pm, shown_pm;
    reg [3:0] previous, result, shown;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            previous<=10; result<=10; shown<=10; has_input<=0; input_pending<=0;
            result_bcd<=0; shown_bcd<=0; result_pm<=0; shown_pm<=0;
        end else begin
            if (de && x==0 && y==0) begin
                shown<=result; shown_bcd<=result_bcd; shown_pm<=result_pm;
                has_input<=input_pending;
            end
            if (start) input_pending<=1;
            if (reject) begin
                previous<=10; result<=10; input_pending<=0; result_pm<=0; result_bcd<=0;
            end else if (done) begin
                result_bcd<=confidence_bcd; result_pm<=permille;
                previous<=margin>=MIN_MARGIN ? digit : 4'd10;
                result<=margin>=MIN_MARGIN && previous==digit ? digit : 4'd10;
            end
        end
    end

    (* ramstyle="M9K" *) reg [7:0] thumb [0:783];
    reg [7:0] gray;
    // Portrait axes. The physical TFT connector is at the top.
    wire [9:0] u=y, v=479-x;
    wire [9:0] next_v=478-x;
    wire [9:0] next_addr = ((next_v-305)/3)*28+(u-30)/3;
    always @(posedge clk) begin
        if (we) thumb[addr]<=pixel;
        if (u>=30 && u<114 && next_v>=305 && next_v<389)
            gray<=thumb[next_addr];
    end

    // Five columns per row, MSB at top left. 10 is the waiting dash.
    function [34:0] glyph;
        input [3:0] id;
        begin
            case (id)
              0: glyph=35'b01110_10001_10011_10101_11001_10001_01110;
              1: glyph=35'b00100_01100_00100_00100_00100_00100_01110;
              2: glyph=35'b01110_10001_00001_00010_00100_01000_11111;
              3: glyph=35'b11110_00001_00001_01110_00001_00001_11110;
              4: glyph=35'b00010_00110_01010_10010_11111_00010_00010;
              5: glyph=35'b11111_10000_10000_11110_00001_00001_11110;
              6: glyph=35'b01110_10000_10000_11110_10001_10001_01110;
              7: glyph=35'b11111_00001_00010_00100_01000_01000_01000;
              8: glyph=35'b01110_10001_10001_01110_10001_10001_01110;
              9: glyph=35'b01110_10001_10001_01111_00001_00001_01110;
             10: glyph=35'b00000_00000_00000_11111_00000_00000_00000;
             11: glyph=35'b11001_11010_00010_00100_01000_01011_10011;
             12: glyph=35'b00000_00000_00000_00000_00000_00000_00100;
             default: glyph=0;
            endcase
        end
    endfunction

    wire known=shown<10;
    wire [15:0] accent=known ? 16'h47f4 : has_input ? 16'hfe48 : 16'h36bf;
    localparam BASE=16'h0863, PANEL=16'h1106, BORDER=16'h222b, SOFT=16'hb63b;
    // Text rows are fetched one pixel early. The display travels
    // vertically upwards in portrait coordinates.
    reg [17:0] labels [0:511];
    initial $readmemb("labels.mem",labels);
    reg [17:0] bits;
    reg [9:0] du, dv;
    reg [4:0] first_char;
    reg [2:0] length;
    reg [15:0] text_color;
    always @* begin
        first_char=0; length=0; du=0; dv=0; text_color=SOFT;
        if (next_v>=14 && next_v<32) begin
            dv=next_v-14;
            if (u<160) begin
                du=u-16; length=6; text_color=16'hffff;
            end else begin
                du=u-202; length=3; first_char=known ? 23 : has_input ? 20 : 17;
                text_color=accent;
            end
        end else if (next_v>=277 && next_v<295) begin
            dv=next_v-277; length=4;
            if (u<136) begin first_char=6; du=u-36; end
            else begin first_char=10; du=u-164; end
        end else if (next_v>=417 && next_v<435) begin
            dv=next_v-417; length=3; first_char=14; du=u-16;
        end
    end
    wire [8:0] rom_addr=(first_char+du/18)*18+dv;
    reg [4:0] bit_pos;
    reg draw_text;
    reg [15:0] ink_color;
    always @(posedge clk) begin
        bits<=labels[rom_addr]; bit_pos<=17-du%18;
        draw_text<=du<length*18; ink_color<=text_color;
    end

    wire [34:0] number_bits=glyph(shown);
    wire [5:0] bit_index=((v-308)/11)*5+(u-173)/11;
    wire [9:0] dx=u-152;
    wire [2:0] slot=dx/18;
    wire [2:0] small_col=(dx%18)/3;
    wire [5:0] small_index=((v-415)/3)*5+small_col;
    reg [3:0] sym;
    always @* begin
        case (slot)
            0: sym=known && shown_bcd[15:12]!=0 ? 1 : 15;
            1: sym=known ? shown_bcd[11:8] : 10;
            2: sym=known ? shown_bcd[7:4] : 10;
            3: sym=12;
            4: sym=known ? shown_bcd[3:0] : 10;
            5: sym=11;
            default: sym=15;
        endcase
    end
    wire [34:0] small_bits=glyph(sym);
    wire [8:0] bar_len=(shown_pm*240+500)/1000;
    wire guide=u>=78 && u<194 && v>=96 && v<212 &&
               (u<80 || u>=192 || v<98 || v>=210);
    wire corner=(u<92 || u>=180) && (v<110 || v>=198);
    wire [9:0] edge_dist=u<136 ? u : 271-u;
    always @* begin
        out_rgb=BASE;
        // Header and viewfinder.
        if (u>=188 && u<196 && v>=19 && v<27 &&
            ((u>=190 && u<194) || (v>=21 && v<25))) out_rgb=accent;
        if (v>=46 && v<262) begin
            out_rgb=PANEL;
            if (edge_dist>=38 && v>=56 && v<252) out_rgb=BORDER;
            if (edge_dist>=40 && v>=58 && v<250) out_rgb=camera;
            if (edge_dist>=21 && edge_dist<31 && v>=74 && v<=234 &&
                ((v-74)%20==0) && (edge_dist>=26 || (v-74)%80==0)) out_rgb=SOFT;
            if (guide) out_rgb=corner ? 16'hffff : accent;
        end
        // Input raster and stable winner.
        if (v>=270 && v<399 && ((u>=12 && u<132) || (u>=140 && u<260)))
            out_rgb=PANEL;
        if (u>=30 && u<114 && v>=305 && v<389)
            out_rgb=has_input ? {gray[7:3],gray[7:2],gray[7:3]} : BASE;
        if (u>=173 && u<228 && v>=308 && v<385)
            if (number_bits[34-bit_index]) out_rgb=accent;
        // The 240-pixel meter and percentage use the same frame latch.
        if (u>=152 && u<260 && v>=415 && v<436 && small_col<5)
            if (small_bits[34-small_index]) out_rgb=known ? accent : SOFT;
        if (u>=16 && u<256 && v>=449 && v<459)
            out_rgb=(known && u-16<bar_len) ? accent : BORDER;
        if (draw_text && bits[bit_pos]) out_rgb=ink_color;
    end
endmodule


