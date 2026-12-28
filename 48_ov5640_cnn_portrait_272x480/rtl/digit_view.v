`timescale 1ns/1ps
// Two 96x96 RGB333 preview banks. Address them in sensor order when
// writing and portrait order when reading. The CNN bypasses this RAM.
module digit_view (
    input wire clk, rst_n, de,
    input wire [9:0] x,y,
    input wire [15:0] rgb,
    output wire [15:0] color
);

    reg bank, valid, started;
    wire [8:0] q;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin bank<=0; valid<=0; started<=0; end
        else if (de && x==0 && y==0) begin
            bank<=!bank; valid<=started; started<=1;
        end

    // Keep the darker of two adjacent pixels for fine pen strokes.
    reg [8:0] left;
    wire [8:0] now={rgb[15:13],rgb[10:8],rgb[4:2]};
    wire [8:0] pair_color=left[5:3]<now[5:3] ? left : now;
    wire [14:0] wr=(bank ? 9216 : 0) + ((y-40)>>1)*96 + ((x-144)>>1);
    // The panel advances in x, so the next portrait row is 478-x.
    wire [14:0] rd=(bank ? 0 : 9216) + ((478-x-58)>>1)*96 + ((y-40)>>1);
    always @(posedge clk) left<=now;
    wire wr_valid=de && x>=144 && x<336 && y>=40 && y<232 && x[0] && y[0];
    wire rd_valid=de && x>=229 && x<=420 && y>=40 && y<232;
    // Exact 1K slices avoid wasting blocks on the non-power-of-two frame.
    wire [8:0] pixels [0:17];
    reg [4:0] select_q;
    always @(posedge clk) select_q<=rd_valid ? rd[14:10] : 0;
    genvar k;
    generate for (k=0;k<18;k=k+1) begin: tile
        (* ramstyle="M9K" *) reg [8:0] ram [0:1023];
        reg [8:0] read_q;
        always @(posedge clk) begin
            if (wr_valid && wr[14:10]==k) ram[wr[9:0]]<=pair_color;
            read_q<=ram[rd[9:0]];
        end
        assign pixels[k]=read_q;
    end endgenerate
    assign q=pixels[select_q];
    assign color = valid ? {q[8:6],q[8:7],q[5:3],q[5:3],q[2:0],q[2:1]} : 16'h1083;
endmodule


