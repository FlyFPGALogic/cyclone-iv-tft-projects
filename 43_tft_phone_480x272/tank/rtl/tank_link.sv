// IR1 status, IR2 A57C00xx keyboard mask, LSB first.
module tank_link(
    input wire clk,rst_n,frame,
    output wire leave,
    input wire [2:0] mode,
    input wire [1:0] key_n,
    output wire [7:0] keys
);
wire [7:0] cmd;
wire valid;
`ifdef ALTERA_RESERVED_QIS
wire tck,tdi,cdr,sdr,udr;
wire [1:0] ir;
reg [31:0] shift;
reg [5:0] n;
reg [7:0] payload;
reg toggle=0;
sld_virtual_jtag #(.sld_auto_instance_index("NO"),.sld_instance_index(0),.sld_ir_width(2)) probe(
    .tck(tck),.tdi(tdi),.tdo(shift[0]),.ir_in(ir),.ir_out(2'b00),
    .virtual_state_cdr(cdr),.virtual_state_sdr(sdr),.virtual_state_udr(udr));
always @(posedge tck) begin
    if(cdr) begin
        shift<=ir==3 ? {24'h437A4B,5'd0,mode} : {8'ha5,21'd0,mode}; n<=0;
    end else if(sdr) begin
        shift<={tdi,shift[31:1]};
        if(n<33) n<=n+1'b1;
    end else if(udr && ir==2 && n==32 && shift[31:8]==24'ha57c00) begin
        payload<=shift[7:0]; toggle<=~toggle;
    end
end
// Payload is held between scans. Resynchronise the strobe before using it.
reg [2:0] sync,armed; reg [7:0] data;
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
// Latch taps through the next frame. The host refreshes held keys every 64 ms.
reg [7:0] held,pending;
reg [4:0] timeout_count;
reg [1:0] k1,k2,last;
reg [3:0] debounce;
assign keys=pending | (held & 8'h1b) | {3'b0,k2[0],4'b0};
always @(posedge clk or negedge rst_n)
 if(!rst_n) begin
    held<=0; pending<=0; timeout_count<=0;
    k1<=0; k2<=0; last<=0; debounce<=0;
 end else begin
    k1<=~key_n; k2<=k1;
    if(frame) begin
        pending<=0; last<=k2;
        if(debounce!=0) debounce<=debounce-1'b1;
        if(timeout_count!=0) timeout_count<=timeout_count-1'b1;
        else held<=0;
    end
    if(valid) begin
        held<=cmd; timeout_count<=18;
        pending[7:5]<=(frame ? 3'b0 : pending[7:5]) | (cmd[7:5] & ~held[7:5]);
        if(cmd[4]) pending[4]<=1;
        if(cmd[3]) pending[3:0]<=cmd[3:0];
    end
    if(frame && k2[1] && !last[1] && debounce==0) begin
        pending[6]<=1; debounce<=8;
    end
 end
assign leave=valid && cmd[2];
endmodule
