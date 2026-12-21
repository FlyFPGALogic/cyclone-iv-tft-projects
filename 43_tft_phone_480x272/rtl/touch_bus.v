// Goodix 16-bit register pointer, repeated START and eight bytes, MSB first.
// The only write operation permitted by this engine is clearing register 814E.
module touch_bus #(parameter integer QUARTER=25)(
    input wire clk,rst_n,start,clear_status,
    input wire [6:0] slave,
    input wire [15:0] reg_addr,
    output reg [63:0] data,
    output reg busy,done,error,
    output wire scl,
    inout wire sda
);
localparam IDLE = 3'd0, START = 3'd1, DATA = 3'd2, ACK = 3'd3,
           RESTART = 3'd4, STOP = 3'd5;
reg [2:0] state;
reg [1:0] phase;
reg [7:0] divider;
reg [3:0] byte_idx;
reg [2:0] bit_idx;
reg [7:0] shift;
reg [15:0] address;
reg writing, scl_low, sda_low, sda_meta, sda_in;

assign scl = scl_low ? 1'b0 : 1'bz;
assign sda = sda_low ? 1'b0 : 1'bz;
wire reading = !writing && (byte_idx >= 4);
wire last_byte = writing ? (byte_idx == 3) : (byte_idx == 11);

always @(posedge clk or negedge rst_n)
    if (!rst_n) begin
        sda_meta <= 1;
        sda_in <= 1;
    end else begin
        sda_meta <= sda;
        sda_in <= sda_meta;
    end

// Each data bit has four phases: set SDA, release SCL, sample, lower SCL.
always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
        state <= IDLE;
        busy <= 0;
        done <= 0;
        error <= 0;
        scl_low <= 0;
        sda_low <= 0;
        data <= 0;
        address <= 0;
        writing <= 0;
        divider <= 0;
        phase <= 0;
        byte_idx <= 0;
        bit_idx <= 7;
        shift <= 0;
    end else begin
        done <= 0;
        if (state == IDLE) begin
            if (start) begin
                busy <= 1;
                error <= 0;
                writing <= clear_status;
                address <= clear_status ? 16'h814e : reg_addr;
                byte_idx <= 0;
                bit_idx <= 7;
                shift <= {slave,1'b0};
                state <= START;
                phase <= 0;
                divider <= 0;
            end
        end else if (divider == QUARTER - 1) begin
            divider <= 0;
            phase <= phase + 1'b1;
            case (state)
                START, RESTART: case (phase)
                    0: sda_low <= 0;
                    1: scl_low <= 0;
                    2: begin
                        sda_low <= 1;
                        if (!sda_in) error <= 1;
                    end
                    3: begin
                        scl_low <= 1;
                        state <= error ? STOP : DATA;
                    end
                endcase

                DATA: case (phase)
                    0: sda_low <= !reading && !shift[bit_idx];
                    1: scl_low <= 0;
                    2: if (reading) shift[bit_idx] <= sda_in;
                    3: begin
                        scl_low <= 1;
                        bit_idx <= bit_idx - 1'b1;
                        if (bit_idx == 0) state <= ACK;
                    end
                endcase

                ACK: case (phase)
                    0: sda_low <= reading && !last_byte; // NACK on final byte
                    1: scl_low <= 0;
                    2: if (!reading && sda_in) error <= 1;
                    3: begin
                        scl_low <= 1;
                        if (reading) data <= {data[55:0],shift};
                        byte_idx <= byte_idx + 1'b1;
                        if (error || last_byte) state <= STOP;
                        else begin
                            state <= DATA;
                            case (byte_idx)
                                0: shift <= address[15:8];
                                1: shift <= address[7:0];
                                2: if (writing) shift <= 0;
                                   else begin
                                       shift <= {slave,1'b1};
                                       state <= RESTART;
                                   end
                            endcase
                        end
                    end
                endcase
                STOP: case (phase)
                    0: sda_low <= 1;
                    1: scl_low <= 0;
                    2: sda_low <= 0;
                    3: begin
                        state <= IDLE;
                        busy <= 0;
                        done <= 1;
                    end
                endcase
                default: state <= IDLE;
            endcase
        end else divider <= divider + 1'b1;
    end
end
endmodule

