// Read the clock image back into the shared frame store after RESET or video.
// Mode 0, MSB first, READ 03h at 0x100000. No erase/write commands.
// The 50 MHz domain owns port A. The SD decoder is reset while inactive.
module clock_restore(
    input wire clk,reset_n,video,
    output wire we, output wire [14:0] addr,output wire [7:0] data,
    output reg done,output wire loaded
);
    reg [1:0] enable;
    wire allow=reset_n && !video;
    always @(posedge clk or negedge allow)
        if(!allow) enable<=0;
        else enable<={enable[0],1'b1};
    reg [2:0] phase;
    reg [17:0] count;
    reg [7:0] shift;
    reg reverse,valid,selected;
    reg [1:0] retries;
    wire sclk=phase[2];
    wire miso;
    // 32 command bits, then exactly 22 x 1024 bytes.
    wire header=count<32;
    wire mosi=(count==6 || count==7 || count==11);
`ifdef ALTERA_RESERVED_QIS
    cycloneive_asmiblock asmi(.dclkin(sclk),.scein(!selected),.oe(1'b0),
                              .sdoin(mosi),.data0out(miso));
`else
    // Floating/erased flash leaves the MIF initialization intact in SOF tests.
    assign miso=1'b1;
`endif
    assign addr=count[17:3]-15'd4;
    assign we=selected && phase==7 && count[2:0]==7 && !header && valid;
    assign data=reverse ? {shift[0],shift[1],shift[2],shift[3],
                            shift[4],shift[5],shift[6],shift[7]} : shift;
    assign loaded=done && valid;
    always @(posedge clk or negedge enable[1])
        if(!enable[1]) begin
            selected<=0; count<=0; phase<=0; shift<=0;
            done<=0; valid<=0; reverse<=0; retries<=0;
        end else if(!done) begin
            // The AS pins can still be transitioning out of configuration.
            // Hold CS high for 1.31 ms before the first transaction or retry.
            if(!selected) begin
                count<=count+1'b1;
                if(count==65535) begin selected<=1; count<=0; end
            end else begin
                phase<=phase+1'b1;
                if(phase==3) shift<={shift[6:0],miso};
                // Quartus HEX bit ordering. The first tile is F9, or 9F
                // if the programmer has reversed the bits in each byte.
                if(count==39 && phase==5) begin
                    valid<=shift==8'hf9 || shift==8'h9f;
                    reverse<=shift==8'h9f;
                end
                if(phase==7) begin
                    count<=count+1'b1;
                    if(count==39 && !valid) begin
                        selected<=0; count<=0;
                        if(retries==3) done<=1;
                        else retries<=retries+1'b1;
                    end else if(count==180255) begin
                        selected<=0; done<=1;
                    end
                end
            end
        end
endmodule
