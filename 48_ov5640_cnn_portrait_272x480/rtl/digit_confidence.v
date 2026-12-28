`timescale 1ns/1ps
// Top softmax in tenths of a percent. Logits use 1530 integer units per
// natural log unit. Always subtract the maximum before the exponential.
module digit_confidence (
    input wire clk, rst_n, score_valid,
    input wire [3:0] class_id,
    input wire signed [23:0] score,
    input wire start,
    input wire signed [23:0] best,
    output reg ready,
    output reg [9:0] permille,
    output reg [15:0] bcd
);
    reg signed [23:0] logits [0:9];
    reg [15:0] exp_rom [0:1023];
    initial $readmemh("exp.hex",exp_rom);
    reg [3:0] index;
    reg [15:0] term;
    reg zero;
    reg [18:0] denom;
    reg [25:0] remainder;
    wire [23:0] gap = best-logits[index];
    wire [24:0] rounded_gap = {1'b0,gap}+25'd8;
    wire [18:0] total = denom + (zero ? 16'd0 : term);
    always @(posedge clk) begin
        if (score_valid) logits[class_id]<=score;
        term <= exp_rom[rounded_gap[13:4]];
        zero <= |rounded_gap[24:14];
    end

    localparam IDLE=0, FETCH=1, ADD=2, DIVIDE=3;
    reg [1:0] state;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state<=IDLE; ready<=0; index<=0; denom<=0;
            permille<=0; bcd<=0; remainder<=0;
        end else begin
            ready<=0;
            case (state)
                IDLE: if (start) begin
                    state<=FETCH; denom<=0; index<=0;
                    bcd<=0; permille<=0;
                end
                FETCH: state<=ADD;
                ADD: begin
                    denom<=total;
                    if (index==9) begin
                        remainder<=26'd32768000+(total>>1);
                        state<=DIVIDE;
                    end else begin index<=index+1'b1; state<=FETCH; end
                end
                // Bounded long division by subtraction. At most 1000 clocks.
                DIVIDE: if (remainder>=denom && permille<1000) begin
                    remainder<=remainder-denom;
                    permille<=permille+1'b1;
                    if (bcd[3:0]!=9) bcd<=bcd+16'h0001;
                    else if (bcd[7:4]!=9) bcd<=bcd+16'h0007;
                    else if (bcd[11:8]!=9) bcd<=bcd+16'h0067;
                    else bcd<=16'h1000;
                end else begin ready<=1; state<=IDLE; end
            endcase
        end
    end
endmodule
