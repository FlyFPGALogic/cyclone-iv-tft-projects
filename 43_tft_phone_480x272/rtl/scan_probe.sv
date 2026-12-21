// IR1 scanout, IR3 application identity, IR2 explicit wake/game shortcut.
// A completed scan is captured at VSYNC, after all 480*272 active pixels.
// CRC-32/ISO-HDLC over little-endian RGB565, initial and final XOR FFFFFFFF.
module scan_probe(
    output wire [1:0] shortcut, input wire clk,rst_n,frame,de,panel_ok,rtc_ok,date_ok,second,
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
    wire tck,udr,cdr,sdr,tdi;
    wire [1:0] ir;
    logic [127:0] shift;
    sld_virtual_jtag #(.sld_auto_instance_index("NO"),.sld_instance_index(0),.sld_ir_width(2)) probe(
        .tck(tck),.tdi(tdi),.tdo(shift[0]),.ir_in(ir),.ir_out(2'b0),
        .virtual_state_udr(udr),.virtual_state_cdr(cdr),.virtual_state_sdr(sdr));
    reg [5:0] length;
    reg [1:0] payload;
    reg toggle=0;
    always @(posedge tck)
        if(cdr) begin
            shift<=ir==3 ? {96'd0,24'h435048,5'd0,app} : snapshot;
            length<=0;
        end else if(sdr) begin
            shift<={tdi,shift[127:1]};
            if(length<33) length<=length+1'b1;
        end else if(udr && ir==2 && length==32 && shift[127:98]==30'h10d41200) begin
            payload<=shift[97:96]; toggle<=~toggle;
        end
    reg [2:0] sync,armed;
    reg [1:0] stable;
    always @(posedge clk or negedge rst_n)
        if(!rst_n) begin sync<=0; armed<=0; stable<=0; end
        else begin
            sync<={sync[1:0],toggle}; armed<={armed[1:0],1'b1}; stable<=payload;
        end
    assign shortcut=armed[2] && (sync[2]^sync[1]) ? stable : 2'd0;
`else
    assign shortcut=0;
`endif
endmodule
