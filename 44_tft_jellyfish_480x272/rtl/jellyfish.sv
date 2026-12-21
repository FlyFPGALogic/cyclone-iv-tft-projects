module delay_pipe #(parameter W=16, N=1)(input clk,input [W-1:0] din,output [W-1:0] dout);
reg [N*W-1:0] shift;
always @(posedge clk) shift <= (shift << W) | din;
assign dout=shift[N*W-1 -: W];
endmodule

module sine(input clk,input [9:0] phase,output reg signed [13:0] value);
reg [15:0] lut[0:1023];
initial $readmemh("sin.hexdata",lut);
always @(posedge clk) value<=lut[phase][13:0];
endmodule

// One sample every two clocks. Stage numbers track synchronous ROM latency.
module particles(input clk,input [14:0] idx,input [3:0] residue,
 input [31:0] angle,input signed [31:0] height_q26,input [10:0] frame_no,
 input valid, output reg signed [10:0] px,py,output [17:0] color,output hit);
reg [31:0] pairs[0:2047];
reg [15:0] recip[0:1023];
reg [19:0] palette[0:255];
initial begin
 $readmemh("pair.hexdata",pairs);
 $readmemh("inv.hexdata",recip);
 $readmemh("color.hexdata",palette);
end
wire [31:0] small_angle=residue*32'd683565276;
wire [31:0] theta=(idx<5841 ? small_angle : angle)+32'd524288;
reg [28:0] pair1;
reg flip1;
reg signed [15:0] e1;
reg [22:0] hue1;
reg [17:0] col2;
always @(posedge clk) begin
 pair1<=pairs[theta[30:20]][28:0];
 flip1<=theta[31];
 e1<=(height_q26+32'sd32768)>>>16;
 hue1<=idx*419;
 col2<=palette[hue1[22:15]][17:0];
end
wire signed [15:0] k1=flip1 ? -$signed(pair1[28:14]) : $signed(pair1[28:14]);
wire signed [13:0] sk1=flip1 ? -$signed(pair1[13:0]) : $signed(pair1[13:0]);
reg signed [31:0] kk2,ee2,esk2,ep2;
reg [29:0] radius3;
reg [35:0] scaled4;
reg [15:0] d5;
always @(posedge clk) begin
 kk2<=k1*k1; ee2<=e1*e1; esk2<=e1*sk1; ep2<=e1*16'sd10430;
 radius3<=kk2+ee2;
 scaled4<=radius3*46;
 d5<=4506+((scaled4+524288)>>20); // d in Q12
end
wire signed [13:0] se3,se7;
sine es(clk,ep2[25:16],se3);
delay_pipe #(14,4) esd(clk,se3,se7);
wire signed [15:0] k6;
delay_pipe #(16,5) kd(clk,k1,k6);
wire odd7;
delay_pipe #(1,7) od(clk,idx[0],odd7);
reg [31:0] square6,ct6;
reg signed [16:0] inv6;
reg signed [31:0] kd7;
reg signed [17:0] rad7,base7;
reg [31:0] time_phase,rotation;
always @(posedge clk) begin
 time_phase<=frame_no*32'd47721859; // turns / 90
 rotation<=frame_no*32'd3976822;    // turns / 1080
 square6<=d5*d5;
 ct6<=d5*16'd43691;
 inv6<={1'b0,recip[((d5+16)>>5)-128]};
 kd7<=k6*inv6;
 rad7<=square6>>12;
 base7<=ct6>>16;
end
reg signed [31:0] wave8,c8;
reg [9:0] wave9,c9;
always @(posedge clk) begin
 wave8<=(rad7+($signed(se7)>>>1))*16'sd10430;
 c8<=(base7+(odd7 ? 18'sd12288 : 18'sd0))*16'sd10430;
 wave9<=wave8[27:18]-time_phase[31:22];
 c9<=c8[27:18]-rotation[31:22];
end
wire signed [13:0] sw10,sc10,cc10,sc13,cc13;
sine wave(clk,wave9,sw10);
sine sn(clk,c9,sc10);
sine cs(clk,c9+10'd256,cc10);
delay_pipe #(14,3) sd(clk,sc10,sc13);
delay_pipe #(14,3) cd(clk,cc10,cc13);
wire signed [31:0] esk10,kd10;
delay_pipe #(32,8) ed(clk,esk2,esk10);
delay_pipe #(32,3) dd(clk,kd7,kd10);
wire signed [15:0] k_stage10;
reg signed [19:0] base11;
reg signed [29:0] oscillation11;
reg signed [31:0] adjust12;
reg signed [19:0] base12,q13;
reg signed [33:0] x14,y14;
wire signed [15:0] e14;
delay_pipe #(16,13) hd(clk,e1,e14);
reg signed [31:0] x15,y15;
always @(posedge clk) begin
 // q = 70 + 6k/d - e*sin(k) - 4k*sin(wave)/3
 base11<=71680+((kd10>>>14)*6)-(esk10>>>12);
 oscillation11<=k_stage10*sw10;
 adjust12<=(oscillation11>>>10)*16'sd1365;
 base12<=base11;
 q13<=base12-(adjust12>>>12);
 x14<=q13*sc13;
 y14<=q13*cc13;
 x15<=(x14>>>12)*16'sd1184;
 y15<=((y14>>>12)+e14)*16'sd1184;
 px<=136+((x15+524288)>>>20);
 py<=239-((y15+524288)>>>20);
end

delay_pipe #(16,4) kdel(clk,k6,k_stage10);
delay_pipe #(18,14) colors(clk,col2,color);
delay_pipe #(1,16) valids(clk,valid,hit);
endmodule

// Rendering port alternates a read and a blended write. LCD reads the other bank.
module stripe(input clk,pclk,input [12:0] addr,scan,input we,
 input [17:0] data,output reg [17:0] old,pixel);
`ifdef SYNTHESIS
altsyncram #(.operation_mode("BIDIR_DUAL_PORT"),
 .intended_device_family("Cyclone IV E"),
 .width_a(18),.width_b(18),.widthad_a(13),.widthad_b(13),
 .numwords_a(5632),.numwords_b(5632),.width_byteena_a(1),.width_byteena_b(1),
 .address_reg_b("CLOCK1"),.indata_reg_b("CLOCK1"),.wrcontrol_wraddress_reg_b("CLOCK1"),
 .outdata_reg_a("UNREGISTERED"),.outdata_reg_b("UNREGISTERED"),
 .read_during_write_mode_mixed_ports("DONT_CARE")) bufmem(
 .clock0(clk),.clock1(pclk),.address_a(addr),.address_b(scan),
 .data_a(data),.data_b(18'd0),.wren_a(we),.wren_b(1'b0),.q_a(old),.q_b(pixel));
`else
reg [17:0] ram[0:5631];
always @(posedge clk) begin
 if(we) ram[addr]<=data;
 else old<=ram[addr];
end
always @(posedge pclk) pixel<=ram[scan];
`endif
endmodule

module renderer(input sys_clk,clk,rst_n,input [9:0] pix_x,pix_y,output reg [15:0] pix_data);
reg request,display_bank,started;
wire boundary=pix_x==0 && pix_y[3:0]==0;
always @(posedge clk or negedge rst_n)
 if(!rst_n) begin request<=0; display_bank<=0; started<=0; end
 else if(boundary && (started || pix_y==256)) begin
   request<=~request;
   display_bank<=~display_bank;
   started<=1;
 end

reg [2:0] req_sync;
reg [1:0] reset_sync;
always @(posedge sys_clk or negedge rst_n)
 if(!rst_n) begin req_sync<=0; reset_sync<=0; end
 else begin req_sync<={req_sync[1:0],request}; reset_sync<={reset_sync[0],1'b1}; end
wire start=req_sync[2]^req_sync[1];
reg bank;
reg [4:0] band;
reg [10:0] frame_no;
reg [15:0] tick;
reg [14:0] idx;
reg [3:0] residue;
reg [31:0] angle;
reg signed [31:0] height_q26;
wire active=tick>=5632 && tick<45632;
always @(posedge sys_clk)
 if(!reset_sync[1]) begin
   bank<=1; band<=16; frame_no<=0; tick<=65535;
   idx<=1; residue<=1; angle<=32'd2734261102; height_q26<=-1073741824+96838;
 end else if(start) begin
   bank<=~bank;
   band<=band==16 ? 0 : band+1'b1;
   if(band==16) frame_no<=frame_no==1079 ? 0 : frame_no+1'b1;
   tick<=0;
   idx<=1; residue<=1; angle<=32'd2734261102; height_q26<=-1073741824+96838;
 end else begin
   if(tick!=65535) tick<=tick+1'b1;
   if(active && tick[0]) begin
     idx<=idx+1'b1; residue<=residue==8 ? 0 : residue+1'b1;
     angle<=angle+32'd2734261102; height_q26<=height_q26+96838;
   end
 end
wire signed [10:0] px,py;
wire [17:0] color;
wire hit;
particles points(sys_clk,idx,residue,angle,height_q26,frame_no,active && !tick[0],px,py,color,hit);
wire inside_band=hit && px>=0 && px<272 && px[8:4]==band && py>=64 && py<416;
wire [12:0] target=px[3:0]*352+py[8:0]-64;
reg [12:0] previous;
reg write_pixel;
reg [17:0] ink;
always @(posedge sys_clk) begin
 previous<=target; ink<=color;
 write_pixel<=inside_band && tick>=5648 && tick<45648;
end
wire clearing=tick<5632;
wire [12:0] addr=clearing ? tick[12:0] : write_pixel ? previous : inside_band ? target : 13'd0;
wire [17:0] old0,old1,out0,out1;
wire [17:0] background=bank ? old1 : old0;
function automatic [5:0] blend(input [5:0] src,dst);
 begin blend=(src*13+dst*19+16)>>5; end
endfunction
wire [17:0] data=clearing ? 18'd0 :
 {blend(ink[17:12],background[17:12]),blend(ink[11:6],background[11:6]),blend(ink[5:0],background[5:0])};
reg [12:0] scan;
reg v1,v2;
wire visible=pix_x>=64 && pix_x<416 && started;
always @(posedge clk) begin
 scan<=visible ? pix_y[3:0]*352+pix_x-64 : 0;
 v1<=visible; v2<=v1;
 pix_data<=!v2 ? 0 : display_bank ? {out1[17:13],out1[11:6],out1[5:1]} :
                                     {out0[17:13],out0[11:6],out0[5:1]};
end
wire we=clearing || write_pixel;
stripe a(sys_clk,clk,addr,scan,we && !bank,data,old0,out0);
stripe b(sys_clk,clk,addr,scan,we && bank,data,old1,out1);
endmodule

module jellyfish(input sys_clk,sys_rst_n,output [15:0] rgb_tft,
 output hsync,vsync,tft_clk,tft_de,tft_bl);
wire clk,locked;
clk_gen pll(.inclk0(sys_clk),.areset(!sys_rst_n),.c0(clk),.locked(locked));
wire ready=sys_rst_n && locked;
reg [1:0] sync_reset;
always @(posedge clk or negedge ready)
 if(!ready) sync_reset<=0;
 else sync_reset<={sync_reset[0],1'b1};
wire rst_n=sync_reset[1];
wire [9:0] pix_x,pix_y;
wire [15:0] pix_data;
renderer display(.*);
tft_ctrl lcd(.tft_clk_9m(clk),.sys_rst_n(rst_n),.*);
endmodule



