// Passive scanout telemetry. No writes or controls on the JTAG side.
// A completed scan is captured at VSYNC, after all 480*272 active pixels.
// CRC-32/ISO-HDLC over little-endian RGB565, initial and final XOR FFFFFFFF.
module scan_probe(
    input wire clk,rst_n,frame,de,panel_ok,rtc_ok,date_ok,second,
    input wire [7:0] taps,input wire [2:0] app,
    input wire [23:0] ymd,hms, input wire [15:0] rgb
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
    logic [31:0] crc;
    logic [23:0] scans;
    logic [16:0] pixels;
    logic [127:0] snapshot;
    always_ff @(posedge clk or negedge rst_n)
        if(!rst_n) begin
            crc<='1; scans<=0; pixels<=0; snapshot<=0;
        end else if(frame) begin
            snapshot<={8'h37,app,second,panel_ok,rtc_ok,date_ok,pixels==17'd130560,
                       ymd,hms,taps,scans,~crc};
            crc<='1; scans<=scans+1'b1; pixels<=0;
        end else if(de) begin
            pixels<=pixels+1'b1; crc<=step(crc,rgb);
        end
`ifdef ALTERA_RESERVED_QIS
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
