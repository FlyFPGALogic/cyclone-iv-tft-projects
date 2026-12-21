// Passive scanout telemetry. No writes or controls on the JTAG side.
// A completed scan is captured at VSYNC, after all 480*272 active pixels.
// CRC-32/ISO-HDLC over little-endian RGB565, initial and final XOR FFFFFFFF.
module playback_monitor(
    input wire pclk, rst_n, vsync, de, ack, byte_mode,
    input wire [15:0] rgb, input wire [2:0] fault
);
    function automatic [31:0] step(input [31:0] c, input [15:0] p);
        integer j;
        reg [31:0] v;
        begin
            v=c^{16'b0,p};
            for(j=0;j<16;j=j+1)
                v=(v>>1)^(v[0] ? 32'hedb88320 : 32'b0);
            step=v;
        end
    endfunction
    logic [31:0] crc,scans;
    logic [15:0] flips;
    logic [16:0] pixels;
    logic old_ack,old_vs;
    logic [3:0] states1,states2;
    logic [127:0] snapshot;
    always_ff @(posedge pclk or negedge rst_n)
        if(!rst_n) begin
            crc<='1; scans<=0; flips<=0; old_ack<=0; old_vs<=0;
            states1<=0; states2<=0; pixels<=0; snapshot<=0;
        end else begin
            old_ack<=ack; old_vs<=vsync;
            states1<={byte_mode,fault}; states2<=states1;
            if(ack!=old_ack) flips<=flips+1'b1;
            if(de) begin
                pixels<=pixels+1'b1; crc<=step(crc,rgb);
            end
            if(vsync && !old_vs) begin
                snapshot<={24'h544654,states2,3'b0,pixels==17'd130560,scans,flips,16'h5aa5,~crc};
                crc<='1; scans<=scans+1'b1; pixels<=0;
            end
        end
`ifndef SIMULATION
    wire tck,cdr,sdr,tdi;
    wire [1:0] ir;
    logic [127:0] shift;
    sld_virtual_jtag #(.sld_auto_instance_index("NO"),.sld_instance_index(0),.sld_ir_width(2)) probe(
        .tck(tck),.tdi(tdi),.tdo(shift[0]),.ir_in(ir),.ir_out(2'b0),
        .virtual_state_cdr(cdr),.virtual_state_sdr(sdr));
    always_ff @(posedge tck)
        if(cdr) shift<=snapshot;
        else if(sdr) shift<={1'b0,shift[127:1]};
`endif
endmodule
