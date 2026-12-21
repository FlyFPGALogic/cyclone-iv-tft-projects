// PCF8563, 7-bit address 0x51. Single master on the board's I2C bus.
// One request transfers registers 02h through 08h in a single burst.
// Open drain on both pins. External pull-ups provide the high level.
module pcf8563_bus #(
    parameter integer QUARTER = 25   // 9 MHz / (4 * 25) = 90 kHz
)(
    input  wire        clk,
    input  wire        rst_n,
    input  wire        start,
    input  wire        write_time,
    input  wire [55:0] time_in,     // YY_MM_weekday_DD_hh_mm_ss
    output reg  [55:0] time_out,    // bit 7 includes VL, checked by caller
    output reg         busy,
    output reg         done,
    output reg         error,
    output wire        scl,
    inout  wire        sda
);

localparam IDLE = 3'd0, START = 3'd1, DATA = 3'd2, ACK = 3'd3,
           RESTART = 3'd4, STOP = 3'd5;
reg [2:0] state;
reg [1:0] phase;
reg [7:0] divider;
reg [3:0] byte_idx;
reg [2:0] bit_idx;
reg [7:0] shift;
reg [55:0] saved_time;
reg writing, scl_low, sda_low, sda_meta, sda_in;

assign scl = scl_low ? 1'b0 : 1'bz;
assign sda = sda_low ? 1'b0 : 1'bz;
wire reading = !writing && (byte_idx >= 3);
wire last_byte = writing ? (byte_idx == 8) : (byte_idx == 9);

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
        time_out <= 0;
        saved_time <= 0;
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
                writing <= write_time;
                saved_time <= time_in;
                byte_idx <= 0;
                bit_idx <= 7;
                shift <= 8'hA2;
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
                    0: sda_low <= reading && !last_byte; // NACK after year
                    1: scl_low <= 0;
                    2: if (!reading && sda_in) error <= 1;
                    3: begin
                        scl_low <= 1;
                        if (reading) begin
                            case (byte_idx)
                                3: time_out[7:0]   <= shift;
                                4: time_out[15:8]  <= shift & 8'h7F;
                                5: time_out[23:16] <= shift & 8'h3F;
                                6: time_out[31:24] <= shift & 8'h3F;
                                7: time_out[39:32] <= shift & 8'h07;
                                8: time_out[47:40] <= shift & 8'h1F;
                                9: time_out[55:48] <= shift;
                            endcase
                        end
                        byte_idx <= byte_idx + 1'b1;
                        if (error || last_byte) state <= STOP;
                        else begin
                            state <= DATA;
                            case (byte_idx)
                                0: shift <= 8'h02; // first register = VL_seconds
                                1: if (writing) shift <= saved_time[7:0];
                                   else begin
                                       shift <= 8'hA3;
                                       state <= RESTART;
                                   end
                                2: shift <= saved_time[15:8];
                                3: shift <= saved_time[23:16];
                                4: shift <= saved_time[31:24];
                                5: shift <= saved_time[39:32];
                                6: shift <= saved_time[47:40];
                                7: shift <= saved_time[55:48];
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
