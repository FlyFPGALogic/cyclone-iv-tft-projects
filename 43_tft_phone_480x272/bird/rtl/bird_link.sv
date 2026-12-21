// IR1 reads status. IR2 accepts a complete 32-bit F17B000x packet, LSB first.
module bird_link(
    input wire clk,rst_n,frame,
    output wire leave,
    input wire [1:0] mode,
    input wire [8:0] bird_y,
    input wire [9:0] age,
    output reg jump,pause_key,home
);
wire [2:0] cmd;
wire valid;
reg [2:0] received;
`ifdef ALTERA_RESERVED_QIS
wire tck,tdi,cdr,sdr,udr;
wire [1:0] ir;
reg [31:0] shift;
reg [5:0] n;
reg [2:0] payload;
reg toggle=0;
sld_virtual_jtag #(.sld_auto_instance_index("NO"),.sld_instance_index(0),.sld_ir_width(2)) probe(
    .tck(tck),.tdi(tdi),.tdo(shift[0]),.ir_in(ir),.ir_out(2'b00),
    .virtual_state_cdr(cdr),.virtual_state_sdr(sdr),.virtual_state_udr(udr));
always @(posedge tck) begin
    if(cdr) begin
        shift<=ir==3 ? {24'h43B17D,6'd0,mode} : {8'hfb,mode,bird_y,age,received}; n<=0;
    end else if(sdr) begin
        shift<={tdi,shift[31:1]};
        if(n<33) n<=n+1'b1;
    end else if(udr && ir==2 && n==32 && shift[31:3]==29'h1e2f6000 &&
                shift[2:0]>=1 && shift[2:0]<=5) begin
        payload<=shift[2:0]; toggle<=~toggle;
    end
end
// Payload is held between scans. Resynchronise the strobe before using it.
reg [2:0] sync,armed,data;
always @(posedge clk or negedge rst_n)
    if(!rst_n) begin sync<=0; armed<=0; data<=0; end
    else begin
        sync<={sync[1:0],toggle}; armed<={armed[1:0],1'b1}; data<=payload;
    end
assign cmd=data;
assign valid=armed[2] && (sync[2]^sync[1]);
`else
assign valid=0;
assign cmd=0;
`endif
always @(posedge clk or negedge rst_n)
    if(!rst_n) begin jump<=0; pause_key<=0; home<=0; received<=0; end
    else begin
        if(frame) begin jump<=0; pause_key<=0; home<=0; end
        if(valid) begin
            received<=received+1'b1;
            case(cmd)
                1: jump<=1;
                2: if(mode==1 || mode==2) pause_key<=1;
                3: home<=1;
                4: if(mode!=1) jump<=1;
                default: ;
            endcase
        end
    end
assign leave=valid && cmd==5;
endmodule
