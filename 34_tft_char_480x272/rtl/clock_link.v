// Optional USB-Blaster calendar service. Read twice to reject a changing snapshot.
// IR=1 reads 64 status bits. IR=2 accepts exactly 32 bits: DA YY MM DD.
module clock_link (
    input wire clk, rst_n,
    input wire [63:0] status,
    input wire [223:0] touch_status,
    output wire [23:0] host_ymd,
    output wire host_set
);
`ifdef ALTERA_RESERVED_QIS
    wire tck, tdi, cdr, sdr, udr;
    wire [1:0] ir;
    reg [223:0] shift;
    reg [6:0] bits;
    reg [23:0] mailbox;
    reg toggle = 0;
    reg [2:0] sync, armed;
    reg [23:0] payload;
    sld_virtual_jtag #(.sld_auto_instance_index("NO"), .sld_instance_index(0),
                       .sld_ir_width(2)) probe (
        .tck(tck), .tdi(tdi), .tdo(shift[0]), .ir_in(ir), .ir_out(2'b00),
        .virtual_state_cdr(cdr), .virtual_state_sdr(sdr), .virtual_state_udr(udr)
    );
    always @(posedge tck) begin
        if (cdr) begin
            shift <= ir==3 ? touch_status : {160'd0,status};
            bits <= 0;
        end else if (sdr) begin
            shift <= {tdi,shift[223:1]};
            if (bits < 65) bits <= bits + 1'b1;
        end else if (udr && ir == 2 && bits == 32 && shift[223:216] == 8'hDA) begin
            mailbox <= shift[215:192];
            toggle <= ~toggle;
        end
    end
    // The JTAG mailbox remains stable between complete host transactions.
    always @(posedge clk or negedge rst_n)
        if (!rst_n) begin
            sync <= 0;
            armed <= 0;
            payload <= 0;
        end else begin
            sync <= {sync[1:0], toggle};
            armed <= {armed[1:0],1'b1};
            payload <= mailbox;
        end
    assign host_set = armed[2] && (sync[2] ^ sync[1]);
    assign host_ymd = payload;
`else
    assign host_set = 0;
    assign host_ymd = 0;
`endif
endmodule
