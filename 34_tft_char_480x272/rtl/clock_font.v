// One cycle, 2-bit coverage. See sim/build_font.py for the atlas layout.
module clock_font (
    input  wire clk,
    input  wire [5:0] glyph, col, row,
    output reg  [1:0] ink
);
reg [1:0] atlas [0:53615];
initial $readmemb("clock_type.mem", atlas);

reg [15:0] addr;
wire [15:0] n = {10'd0,glyph};
wire [15:0] y = {10'd0,row};
wire [15:0] x = {10'd0,col};
always @* begin
    if (glyph<10)      addr = (n*16'd44+y)*16'd32+x;
    else if (glyph<21) addr = 16'd14080 + ((n-16'd10)*16'd40+y)*16'd40+x;
    else if (glyph<32) addr = 16'd31680 + ((n-16'd21)*16'd28+y)*16'd24+x;
    else if (glyph<44) addr = 16'd39072 + ((n-16'd32)*16'd18+y)*16'd14+x;
    else               addr = 16'd42096 + ((n-16'd44)*16'd24+y)*16'd24+x;
end
always @(posedge clk) ink <= atlas[addr];
endmodule

