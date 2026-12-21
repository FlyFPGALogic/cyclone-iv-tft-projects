// Factory image selects one of two fixed AS flash slots. An application
// reconfiguration always returns to the factory image. No flash writes.
module switch_image #(parameter FACTORY=0)(
 input wire clk,rst_n,launch,tank
);
`ifdef ALTERA_RESERVED_QIS
wire busy;
reg [3:0] state;
reg select_tank;
wire [23:0] address=select_tank ? 24'h180000 : 24'h080000;
always @(posedge clk or negedge rst_n)
 if(!rst_n) begin state<=0; select_tank<=0; end
 else case(state)
    0: if(launch && !busy) begin select_tank<=tank; state<=FACTORY ? 1 : 5; end
    1: state<=2;
    2: if(busy) state<=3;
    3: if(!busy) state<=4;
    4: state<=5;
    default: state<=5;
 endcase
altremote_update #(.intended_device_family("Cyclone IV E"),
    .operation_mode("active_serial_remote"),.in_data_width(24),.out_data_width(29),
    .check_app_pof("false")) updater(
    .clock(clk),.reset(!rst_n),.reset_timer(1'b0),
    .read_param(1'b0),.read_source(2'b00),.param(3'b100),
    .write_param(state==1),.data_in(address),.busy(busy),.reconfig(state==5));
`endif
endmodule

