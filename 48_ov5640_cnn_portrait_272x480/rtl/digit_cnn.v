`timescale 1ns/1ps
// Sequential int8 CNN. All tensors use NHWC, filters are output-major.
// One address issued per cycle, one drain cycle per dot product.
module digit_cnn (
    input wire clk, rst_n,
    input wire pixel_we,
    input wire [9:0] pixel_addr,
    input wire [7:0] pixel,
    input wire start,
    output wire busy,
    output reg done,
    output reg [3:0] digit,
    output wire [23:0] margin,
    output wire [9:0] permille,
    output wire [15:0] confidence_bcd
);
    localparam IDLE=0, ISSUE=1, DRAIN=2, FINISH=3;
    reg [1:0] state, layer, sub;
    reg [3:0] ox, oy, co;
    reg [2:0] ci;
    reg [1:0] kx, ky;
    reg [8:0] tap;
    reg [9:0] out_idx;
    reg signed [23:0] acc, best, second;
    reg [7:0] pooled;
    assign busy = state != IDLE;
    assign margin = best - second;

    reg signed [7:0] weights [0:4205];
    reg signed [23:0] bias [0:31];
    initial begin
        $readmemh("weights.hex", weights);
        $readmemh("bias.hex", bias);
    end
    reg [7:0] mem [0:2097];
    wire conv1 = layer==0;
    wire fc = layer==2;
    wire [4:0] ix = 2*ox + sub[0] + kx;
    wire [4:0] iy = 2*oy + sub[1] + ky;
    wire [11:0] addr = fc ? 1798+tap :
                        conv1 ? iy*28+ix : 784+(iy*13+ix)*6+ci;
    wire [12:0] waddr = (fc ? 1206+co*300 :
                         conv1 ? co*9 : 54+co*96) + tap;
    wire [4:0] baddr = (fc ? 18 : conv1 ? 0 : 6)+co;
    reg [7:0] sample;
    reg signed [7:0] weight;
    reg signed [23:0] bias_q;
    reg first;
    always @(posedge clk) begin
        sample <= mem[addr];
        weight <= weights[waddr];
        bias_q <= bias[baddr];
        first <= tap==0;
    end
    wire signed [16:0] product = $signed({1'b0,sample}) * weight;
    wire signed [23:0] sum = (first ? bias_q : acc) + product;
    wire [23:0] rounded = conv1 ? (sum+24'd256)>>9 : (sum+24'd64)>>7;
    wire [7:0] relu = sum[23] ? 8'd0 : rounded>255 ? 8'd255 : rounded[7:0];
    wire [7:0] peak = sub==0 || relu>pooled ? relu : pooled;
    wire store_feature = state==DRAIN && !fc && sub==3;
    wire [11:0] write_addr = store_feature ? (conv1 ? 784 : 1798)+out_idx : pixel_addr;
    always @(posedge clk)
        if (store_feature || (pixel_we && !busy))
            mem[write_addr] <= store_feature ? peak : pixel;

    wire confidence_ready;
    digit_confidence confidence(
        .clk(clk), .rst_n(rst_n), .score_valid(state==DRAIN && fc),
        .class_id(co), .score(sum), .start(state==FINISH && !confidence_ready),
        .best(best), .ready(confidence_ready), .permille(permille), .bcd(confidence_bcd)
    );
    wire last_tap = tap==(fc ? 299 : conv1 ? 8 : 95);
    wire [3:0] last_xy = conv1 ? 12 : 4;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state<=IDLE; done<=0; digit<=0;
            layer<=0; sub<=0; ox<=0; oy<=0; co<=0; ci<=0;
            tap<=0; kx<=0; ky<=0; out_idx<=0;
            best<=0; second<=0; acc<=0; pooled<=0;
        end else begin
            done <= 0;
            case (state)
                IDLE: if (start) begin
                    layer<=0; co<=0; digit<=0;
                    best<=24'sh800000; second<=24'sh800000;
                    state<=ISSUE;
                end
                ISSUE: begin
                    if (tap!=0) acc<=sum;
                    if (last_tap) begin
                        tap<=0; kx<=0; ky<=0; ci<=0;
                        state<=DRAIN;
                    end else begin
                        tap<=tap+1'b1;
                        if (!fc) begin
                            if (conv1 || ci==5) begin
                                ci<=0;
                                if (kx==(conv1 ? 2 : 3)) begin
                                    kx<=0; ky<=ky+1'b1;
                                end else kx<=kx+1'b1;
                            end else ci<=ci+1'b1;
                        end
                    end
                end
                DRAIN: begin
                    state<=ISSUE;
                    if (fc) begin
                        if (sum>best) begin
                            second<=best; best<=sum; digit<=co;
                        end else if (sum>second) second<=sum;
                        if (co==9) state<=FINISH;
                        else co<=co+1'b1;
                    end else begin
                        pooled<=peak;
                        sub<=sub+1'b1;
                        if (sub==3) begin
                            out_idx<=out_idx+1'b1;
                            if (co==(conv1 ? 5 : 11)) begin
                                co<=0;
                                if (ox==last_xy) begin
                                    ox<=0;
                                    if (oy==last_xy) begin
                                        oy<=0; layer<=layer+1'b1; out_idx<=0;
                                    end else oy<=oy+1'b1;
                                end else ox<=ox+1'b1;
                            end else co<=co+1'b1;
                        end
                    end
                end
                FINISH: if (confidence_ready) begin done<=1; state<=IDLE; end
            endcase
        end
    end
endmodule


