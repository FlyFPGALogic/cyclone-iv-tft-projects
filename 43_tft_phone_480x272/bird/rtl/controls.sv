// Convert each contact into one action. Retain even a pulse between video frames.
module controls #(parameter integer FILTER=72000)(
    input wire clk,rst_n,frame,valid,
    input wire [3:0] contacts,
    input wire [9:0] raw_x,raw_y,
    input wire [1:0] key_n,
    input wire playing,lost,
    output reg flap, hold_game
);
reg down;
reg [1:0] sync1,sync2,stable;
wire [1:0] press;
genvar i;
generate for(i=0;i<2;i=i+1) begin: debounce
    reg [16:0] ticks;
    assign press[i]=sync2[i] && !stable[i] && ticks==FILTER-1;
    always @(posedge clk or negedge rst_n)
        if(!rst_n) begin stable[i]<=0; ticks<=0; end
        else if(sync2[i]==stable[i]) ticks<=0;
        else if(ticks==FILTER-1) begin stable[i]<=sync2[i]; ticks<=0; end
        else ticks<=ticks+1'b1;
end endgenerate
wire tap=valid && !down && contacts==1 && raw_x<480 && raw_y<272;
// Portrait (x,y) = (raw_y,479-raw_x). Top right pauses in flight.
wire pause_area=playing && raw_y>=222 && raw_x>=428;
// Result screen: y=277..321. Ignore touches outside both buttons.
wire result_row=raw_x>=158 && raw_x<=202;
wire home_area=lost && result_row && raw_y>=38 && raw_y<=132;
wire retry_area=result_row && raw_y>=140 && raw_y<=234;
always @(posedge clk or negedge rst_n)
    if(!rst_n) begin
        sync1<=0; sync2<=0; down<=0; flap<=0; hold_game<=0;
    end else begin
        sync1<=~key_n; sync2<=sync1;
        if(valid) down<=contacts!=0;
        if(frame) begin flap<=0; hold_game<=0; end
        if(press[0] || (tap && !pause_area && (!lost || retry_area))) flap<=1;
        if(press[1] || (tap && (pause_area || home_area))) hold_game<=1;
    end
endmodule
