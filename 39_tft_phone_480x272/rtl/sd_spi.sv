// Read-only SD v2 SPI host. Block addresses for SDHC/SDXC only.
// One read request per sector. 'valid' strobes 512 times before 'done'.
module sd_spi #(parameter POWER_CYCLES=100000)(
    input wire clk, rst_n, input wire [31:0] lba, input wire start, stall,
    output logic ready, valid, done, error, output logic [7:0] data,
    output logic sd_clk, sd_cs_n, sd_mosi, input wire sd_miso
);
    typedef enum logic [3:0] {POWER, CLOCKS, GAP, SEND_CMD, R1, EXTRA, TOKEN,
        PAYLOAD, CRC, TRAIL, IDLE, FAIL} state_t;
    state_t state;
    logic [26:0] timer;
    logic [5:0] cmd;
    logic [31:0] arg;
    logic [9:0] count;
    logic [7:0] tx, rx;
    logic [6:0] div;
    logic [2:0] bit_no;
    logic busy, byte_done;
    wire active = state!=POWER && state!=IDLE && state!=FAIL;
    always_comb begin
        tx=8'hff;
        if(state==SEND_CMD) case(count)
            0: tx={2'b01,cmd};
            1: tx=arg[31:24];
            2: tx=arg[23:16];
            3: tx=arg[15:8];
            4: tx=arg[7:0];
            default: tx=cmd==0 ? 8'h95 : cmd==8 ? 8'h87 : 8'h01;
        endcase
    end
    // SPI mode 0, 390.625 kHz during init then 12.5 MHz.
    always_ff @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            sd_clk<=0; sd_mosi<=1; busy<=0; byte_done<=0;
            div<=0; bit_no<=0; rx<=0;
        end else begin
            byte_done<=0;
            if(!busy) begin
                sd_clk<=0;
                if(active && !byte_done && !valid && !stall) begin
                    busy<=1; bit_no<=7; sd_mosi<=tx[7]; div<=0;
                end
            end else if(div==(ready ? 7'd1 : 7'd63)) begin
                div<=0; sd_clk<=~sd_clk;
                if(!sd_clk) rx<={rx[6:0],sd_miso};
                else if(bit_no==0) begin
                    busy<=0; byte_done<=1; sd_mosi<=1;
                end else begin
                    bit_no<=bit_no-1'b1; sd_mosi<=tx[bit_no-1'b1];
                end
            end else div<=div+1'b1;
        end
    end
    task automatic command(input logic [5:0] op, input logic [31:0] a);
        begin
            cmd<=op; arg<=a; count<=0; sd_cs_n<=1; state<=GAP;
        end
    endtask
    always_ff @(posedge clk or negedge rst_n) begin
        if(!rst_n) begin
            state<=POWER; timer<=0; count<=0; ready<=0; error<=0;
            sd_cs_n<=1; valid<=0; done<=0; data<=0; cmd<=0; arg<=0;
        end else begin
            valid<=0; done<=0;
            if(state!=IDLE) timer<=timer+1'b1;
            if(state==FAIL || timer>=27'd100000000) begin
                state<=FAIL; sd_cs_n<=1; error<=1; ready<=0;
            end else if(state==POWER) begin
                if(timer>=POWER_CYCLES) state<=CLOCKS;
            end else if(state==IDLE) begin
                timer<=0;
                if(start) command(17,lba);
            end else if(byte_done) case(state)
                CLOCKS: if(count==11) command(0,0); else count<=count+1'b1;
                GAP: begin sd_cs_n<=0; state<=SEND_CMD; end
                SEND_CMD: if(count==5) begin count<=0; state<=R1; end
                          else count<=count+1'b1;
                R1: if(rx[7]) begin
                    if(count==15) begin
                        if(cmd==0) command(0,0); else state<=FAIL;
                    end else count<=count+1'b1;
                end else begin
                    count<=0;
                    case(cmd)
                        0: if(rx==1) command(8,32'h1aa); else command(0,0);
                        8: if(rx==1) state<=EXTRA; else state<=FAIL;
                        55: if(rx<=1) command(41,32'h40000000); else state<=FAIL;
                        41: if(rx==1) command(55,0);
                            else if(rx==0) command(58,0); else state<=FAIL;
                        58: if(rx==0) state<=EXTRA; else state<=FAIL;
                        17: if(rx==0) state<=TOKEN; else state<=FAIL;
                        default: state<=FAIL;
                    endcase
                end
                EXTRA: begin
                    count<=count+1'b1;
                    if(cmd==58 && count==0 && rx[7:6]!=2'b11) state<=FAIL;
                    if(count==3) begin
                        if(cmd==8) begin
                            if(rx==8'haa) command(55,0); else state<=FAIL;
                        end else begin sd_cs_n<=1; state<=TRAIL; end
                    end
                end
                TOKEN: if(rx==8'hfe) state<=PAYLOAD; else if(rx!=8'hff) state<=FAIL;
                PAYLOAD: begin
                    data<=rx; valid<=1;
                    if(count==511) begin count<=0; state<=CRC; end
                    else count<=count+1'b1;
                end
                CRC: if(count==1) begin sd_cs_n<=1; state<=TRAIL; end
                     else count<=1;
                TRAIL: begin
                    state<=IDLE; ready<=1; done<=ready; timer<=0;
                end
                default: state<=FAIL;
            endcase
        end
    end
endmodule
