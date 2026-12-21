// Independent I2C bus on the LCD connector. 9 MHz clock.
module touch_panel #(parameter integer MS=9000, QUARTER=25)(
    input wire clk,rst_n,
    output wire scl, reset_n,
    inout wire sda, irq,
    output wire [223:0] status,
    output reg event_valid,
    output reg [9:0] raw_x,raw_y,
    output reg [3:0] count
);
localparam [1:0] ID=0, CONFIG=1, POINT=2, CLEAR=3;
reg [1:0] state;
reg [13:0] timer;
reg [7:0] age, delay_ms;
reg [6:0] slave;
reg [63:0] product, config_bytes, point;
reg [47:0] last_contact;
reg [7:0] taps;
reg held;
reg [7:0] failures;
reg ready;
wire [63:0] data;
wire busy,done,error;
wire ms = timer==MS-1;
assign reset_n = age>=20;
assign irq = (age>=2 && age<75) ? 1'b0 : 1'bz;
wire [15:0] addr = state==ID ? 16'h8140 : state==CONFIG ? 16'h8050 : 16'h814e;
wire start = age>=180 && delay_ms==0 && !busy && !done;
touch_bus #(.QUARTER(QUARTER)) bus(.clk(clk),.rst_n(rst_n),.start(start),
    .clear_status(state==CLEAR),.slave(slave),.reg_addr(addr),
    .data(data),.busy(busy),.done(done),.error(error),.scl(scl),.sda(sda));
// Keep the last active contact visible over JTAG even after a short tap.
assign status={8'hca,1'b0,slave,failures,5'd0,ready,state,product,config_bytes,
               last_contact,4'd0,count,taps};
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        timer<=0; age<=0; delay_ms<=0; slave<=7'h14; state<=ID;
        product<=0; config_bytes<=0; point<=0; failures<=0; ready<=0;
        count<=0; raw_x<=0; raw_y<=0; event_valid<=0;
        last_contact<=0; taps<=0; held<=0;
    end else begin
        event_valid<=0;
        if(ms) begin
            timer<=0;
            if(age<200) age<=age+1'b1;
            if(delay_ms!=0) delay_ms<=delay_ms-1'b1;
        end else timer<=timer+1'b1;
        if(done) begin
            if(error) begin
                failures<=failures+1'b1;
                if(state==ID) slave<=slave==7'h14 ? 7'h5d : 7'h14;
                ready<=0; state<=ID; delay_ms<=30;
            end else case(state)
                ID: begin product<=data; state<=CONFIG; end
                CONFIG: begin
                    config_bytes<=data;
                    if (product[63:32]==32'h31313538 && data[55:24]==32'he0011001) begin
                        ready<=1; state<=POINT;
                    end else begin
                        ready<=0; state<=ID; delay_ms<=200;
                    end
                end
                POINT: begin
                    if(data[63]) begin
                        point<=data;
                        state<=CLEAR;
                    end else delay_ms<=6;
                end
                CLEAR: begin
                    raw_x<={point[33:32],point[47:40]};
                    raw_y<={point[17:16],point[31:24]};
                    count<=point[59:56];
                    if (point[59:56]==1) begin
                        last_contact<=point[63:16];
                        if(!held) taps<=taps+1'b1;
                    end
                    held<=point[59:56]!=0;
                    event_valid<=1;
                    state<=POINT; delay_ms<=5;
                end
            endcase
        end
    end
end
endmodule
