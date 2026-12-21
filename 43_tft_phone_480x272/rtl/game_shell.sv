module game_shell(input wire sys_clk,clk,rst_n,frame,sys_rst_n,valid,
 input wire [3:0] contacts,input wire [9:0] raw_x,raw_y,pix_x,pix_y,
 input wire [15:0] game_rgb, input wire key4_n,activity,leave,
 output wire [15:0] pix_data);
reg [10:0] idle;
reg [2:0] bar;
reg [1:0] back;
reg exit_now;
always @(posedge clk or negedge rst_n)
 if(!rst_n) begin idle<=0; bar<=0; back<=0; exit_now<=0; end
 else begin
    back<={back[0],!key4_n};
    bar<={bar[1:0],pix_x>=4 && pix_x<8 && pix_y>=99 && pix_y<173};
    if(activity || (valid && contacts!=0)) idle<=0;
    else if(frame && idle<1800) idle<=idle+1'b1;
    if(leave || idle==1800 || &back ||
        (valid && contacts==1 && raw_x<24 && raw_y>=75 && raw_y<197)) exit_now<=1;
 end
// Reset button requests the factory image once the PLL has relocked.
reg reset_request=0;
always @(posedge sys_clk) if(!sys_rst_n) reset_request<=1;
reg [1:0] reset_sync;
always @(posedge clk or negedge rst_n)
 if(!rst_n) reset_sync<=0;
 else reset_sync<={reset_sync[0],reset_request};
switch_image to_phone(.clk(clk),.rst_n(rst_n),.launch(exit_now || reset_sync[1]),.tank(1'b0));
assign pix_data=bar[2] ? 16'hdfff : game_rgb;
endmodule
