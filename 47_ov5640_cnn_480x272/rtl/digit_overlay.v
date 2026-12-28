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
    digit_roi roi(clk,rst_n,de,x,y,rgb,busy,we,addr,pixel,start,reject);
    digit_cnn cnn(clk,rst_n,we,addr,pixel,start,busy,done,digit,margin);

    // Hold results across display scans. A changed prediction must
    // survive a second inference before we turn the frame green.
    reg has_input;
    reg [3:0] previous, result, shown;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            previous<=10; result<=10; shown<=10; has_input<=0;
        end else begin
            if (de && x==0 && y==0) shown<=result;
            if (start) has_input<=1;
            if (reject) begin
                previous<=10; result<=10; has_input<=0;
            end else if (done) begin
                previous<=margin>=MIN_MARGIN ? digit : 4'd10;
                result<=margin>=MIN_MARGIN && previous==digit ? digit : 4'd10;
            end
        end
    end

    reg [7:0] thumb [0:783];
    reg [7:0] gray;
    wire [9:0] next_addr = ((y-40)/3)*28+(x+1-374)/3;
    always @(posedge clk) begin
        if (we) thumb[addr]<=pixel;
        if (x>=373 && x<457 && y>=40 && y<124)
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
             11: glyph=35'b11111_00100_00100_00100_00100_00100_11111; // I
             12: glyph=35'b10001_11001_11001_10101_10011_10011_10001; // N
             13: glyph=35'b11110_10001_10001_11110_10000_10000_10000; // P
             14: glyph=35'b10001_10001_10001_10001_10001_10001_01110; // U
             15: glyph=35'b11111_00100_00100_00100_00100_00100_00100; // T
            endcase
        end
    endfunction
    wire [9:0] lx=x-387;
    wire [3:0] index_char=lx/12;
    wire [3:0] col=(lx%12)/2;
    wire title=y>=18 && y<32;
    wire [3:0] row=title ? (y-18)/2 : (y-144)/2;
    wire [34:0] label_bits=title ? glyph(11+index_char) :
        index_char==0 ? 35'b11110_10001_10001_10001_10001_10001_11110 : // D
        index_char==2 ? 35'b01111_10000_10000_10111_10001_10001_01111 : // G
        index_char==4 ? glyph(15) : glyph(11);
    wire [34:0] number_bits=glyph(shown);
    wire [5:0] bit_index=((y-170)/12)*5+(x-386)/12;
    wire [15:0] accent=shown<10 ? 16'h47f4 : has_input ? 16'hfe48 : 16'h36bf;
    wire frame=x>=182 && x<298 && y>=78 && y<194 &&
               (x<184 || x>=296 || y<80 || y>=192);
    wire corner=(x<196 || x>=284) && (y<92 || y>=180);
    always @* begin
        out_rgb=rgb;
        if (frame) out_rgb=corner ? 16'hffff : accent;
        if (x>=360 && x<472 && y>=8 && y<264) begin
            out_rgb=16'h0905;
            if (y<11 || y>=261) out_rgb=accent;
            if (x>=374 && x<458 && y>=40 && y<124)
                out_rgb=has_input ? {gray[7:3],gray[7:2],gray[7:3]} : 16'h0000;
            if (x>=374 && x<458 && y==133) out_rgb=16'h32ad;
            if (x>=387 && x<445 && col<5 && (title || (y>=144 && y<158)))
                if (label_bits[34-(row*5+col)]) out_rgb=16'hdefb;
            if (x>=386 && x<446 && y>=170 && y<254)
                if (number_bits[34-bit_index]) out_rgb=accent;
        end
    end
endmodule
