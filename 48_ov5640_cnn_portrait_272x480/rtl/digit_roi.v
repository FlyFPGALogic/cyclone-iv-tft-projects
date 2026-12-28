`timescale 1ns/1ps
// Capture the unmodified TFT stream. A single stored 56x56 frame is
// enough because a second capture is skipped while the CNN is reading.
module digit_roi #(
    parameter MIN_CONTRAST = 20,
    parameter FLIP_X = 0,
    parameter FLIP_Y = 0
)(
    input wire clk, rst_n, de,
    input wire [9:0] x,y,
    input wire [15:0] rgb,
    input wire busy,
    output wire pixel_we,
    output wire [9:0] pixel_addr,
    output wire [7:0] pixel,
    output reg start, reject
);
    localparam WAIT_FRAME=0, CAPTURE=1, READ_BOX=2, BOX=3, CHECK=4,
               SAMPLE=5, EMIT=6, LAUNCH=7;
    reg [2:0] state;
    // The 112-square crop matches the inner edge of the guide.
    localparam X0=184, Y0=80;
    wire in_box = de && x>=X0 && x<X0+112 && y>=Y0 && y<Y0+112;
    wire [6:0] u=x-X0, v=y-Y0;
    wire [7:0] gray = {rgb[15:11],1'b0}+{rgb[10:5],1'b0}+{rgb[4:0],1'b0};
    reg [7:0] left_pixel;
    (* ramstyle="M9K" *) reg [8:0] partial [0:55];
    reg [8:0] prev;
    wire [8:0] pair_sum = {1'b0,left_pixel}+gray;
    wire [9:0] total = {1'b0,prev}+pair_sum;
    wire block_end = in_box && state==CAPTURE && u[0] && v[0];
    always @(posedge clk) begin
        if (in_box && !u[0]) begin
            left_pixel <= gray;
            prev <= partial[u[6:1]];
        end
        if (in_box && u[0] && !v[0]) partial[u[6:1]] <= pair_sum;
    end

    reg [7:0] image [0:3135];
    (* ramstyle = "M9K" *) reg mask [0:3135];
    reg [7:0] data;
    reg [2:0] probe;
    reg [7:0] center, minus, hmean;
    reg [7:0] edge_ink;
    reg thicken;
    reg [5:0] bx,by,xmin,xmax,ymin,ymax;
    reg [11:0] ink;
    wire [5:0] width_box = xmax-xmin+1'b1;
    wire [5:0] height_box = ymax-ymin+1'b1;
    wire [5:0] side = width_box>height_box ? width_box : height_box;

    // Estimate local paper brightness from two opposite pairs 12 TFT
    // pixels away. This rejects smooth shading in either direction.
    function [5:0] low_coord;
        input [5:0] a;
        begin low_coord = a<6 ? 0 : a-6; end
    endfunction
    function [5:0] high_coord;
        input [5:0] a;
        begin high_coord = a>49 ? 55 : a+6; end
    endfunction
    wire [5:0] rx = probe==1 ? low_coord(bx) : probe==2 ? high_coord(bx) : bx;
    wire [5:0] ry = probe==3 ? low_coord(by) : probe==4 ? high_coord(by) : by;
    wire [8:0] pair_gray = {1'b0,minus}+data;
    wire [7:0] background = hmean>pair_gray[8:1] ? hmean : pair_gray[8:1];
    wire dark = {1'b0,background} >= {1'b0,center}+MIN_CONTRAST;
    wire [11:0] box_addr=by*56+bx;
    always @(posedge clk) begin
        if (block_end) image[v[6:1]*56+u[6:1]] <= total[9:2];
        data <= image[ry*56+rx];
        if (state==BOX) mask[box_addr] <= dark;
    end

    // Map to 20x20 within 28x28, sampling four subpixels per output.
    reg [4:0] px,py;
    reg [1:0] phase;
    reg signed [13:0] sx,sy,origin_x;
    wire signed [13:0] step = $signed({1'b0,side,1'b0});
    wire signed [13:0] tx = sx + (phase[0] ? step : 14'sd0);
    wire signed [13:0] ty = sy + (phase[1] ? step : 14'sd0);
    wire [5:0] ax = $unsigned(tx)/80;
    wire [5:0] ay = $unsigned(ty)/80;
    wire inside_image = tx>=0 && ty>=0 && tx<4480 && ty<4480;
    // For sparse handwriting, dilate by one mask cell. Read one bit
    // per clock and OR nine taps, padding outside the crop with zeros.
    reg [3:0] tap;
    reg hit_q, valid_q, any_hit;
    wire [6:0] mx = {1'b0,ax} + (tap%3) - 1;
    wire [6:0] my = {1'b0,ay} + (tap/3) - 1;
    wire valid_tap = inside_image && mx<56 && my<56 && (thicken || tap==4);
    always @(posedge clk) begin
        hit_q <= mask[valid_tap ? my*56+mx : 0];
        valid_q <= valid_tap;
    end
    reg [2:0] count;
    wire hit = (valid_q && hit_q) || any_hit;
    wire [2:0] hits = count + hit;
    assign pixel = count==4 ? 8'hff : {count[1:0],6'b0};
    assign pixel_we = state==EMIT;
    assign pixel_addr = (FLIP_Y ? 27-py : py)*28 + (FLIP_X ? 27-px : px);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state<=WAIT_FRAME; start<=0; reject<=0;
            bx<=0; by<=0; phase<=0; px<=0; py<=0;
            sx<=0; sy<=0; origin_x<=0; count<=0; ink<=0;
            xmin<=0; xmax<=0; ymin<=0; ymax<=0; probe<=0; edge_ink<=0;
            tap<=0; thicken<=0; any_hit<=0; center<=0; minus<=0; hmean<=0;
        end else begin
            start<=0; reject<=0;
            case (state)
                WAIT_FRAME: if (!busy && de && x==0 && y==79) begin
                    state<=CAPTURE;
                end
                CAPTURE: if (block_end && u==111 && v==111) begin
                    xmin<=55; ymin<=55; xmax<=0; ymax<=0;
                    ink<=0; edge_ink<=0; bx<=0; by<=0; probe<=0; state<=READ_BOX;
                end
                READ_BOX: begin
                    // Synchronous RAM returns the previous probe.
                    case (probe)
                        1: center<=data;
                        2,4: minus<=data;
                        3: hmean<=pair_gray[8:1];
                    endcase
                    if (probe==4) begin probe<=0; state<=BOX; end
                    else probe<=probe+1'b1;
                end
                BOX: begin
                    if (dark) begin
                        if (bx==0 || bx==55 || by==0 || by==55) edge_ink<=edge_ink+1'b1;
                        if (bx<xmin) xmin<=bx;
                        if (bx>xmax) xmax<=bx;
                        if (by<ymin) ymin<=by;
                        if (by>ymax) ymax<=by;
                        ink<=ink+1'b1;
                    end
                    state<=READ_BOX;
                    if (bx==55) begin
                        bx<=0;
                        if (by==55) state<=CHECK;
                        else by<=by+1'b1;
                    end else bx<=bx+1'b1;
                end
                CHECK: begin
                    // Allow a pen tip at the guide, reject long paper edges.
                    if (ink<16 || ink>1400 || height_box<10 || edge_ink>28) begin
                        reject<=1; state<=WAIT_FRAME;
                    end else begin
                        origin_x<=(xmin+xmax+1)*40-side*55;
                        sx<=(xmin+xmax+1)*40-side*55;
                        sy<=(ymin+ymax+1)*40-side*55;
                        thicken<=ink*6 < side*side;
                        px<=0; py<=0; phase<=0; tap<=0; count<=0; state<=SAMPLE;
                    end
                end
                SAMPLE: begin
                    if (tap==0) any_hit<=0;
                    else any_hit<=hit;
                    if (tap==9) begin
                        count<=hits;
                        phase<=phase+1'b1;
                        tap<=0;
                        if (phase==3) state<=EMIT;
                    end else tap<=tap+1'b1;
                end
                EMIT: begin
                    count<=0; state<=SAMPLE;
                    if (px==27) begin
                        px<=0; sx<=origin_x;
                        if (py==27) state<=LAUNCH;
                        else begin py<=py+1'b1; sy<=sy+step+step; end
                    end else begin px<=px+1'b1; sx<=sx+step+step; end
                end
                LAUNCH: begin start<=1; state<=WAIT_FRAME; end
            endcase
        end
    end
endmodule




