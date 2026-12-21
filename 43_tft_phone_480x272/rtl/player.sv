module player(
    input wire sys_clk,sys_rst_n,pclk,active,
    input wire [9:0] x,y,
    input wire [3:0] press,
    input wire sd_miso, output wire sd_clk,sd_mosi,sd_cs_n,
    output logic [15:0] color,
    input wire standby,input wire [14:0] boot_addr,input wire [1:0] tile_pos,
    output wire [8:0] boot_word,output wire [5:0] sky_index,
    output wire failed,streaming,restore_done,restore_loaded
);
    wire locked=active;
    // KEY3 restarts the full transport after errors, including a stuck SPI host.
    // Keep the retry counter outside the two reset trees it drives.
    logic [5:0] retry_count;
    wire reset_ok=sys_rst_n && locked && !retry_count[5];
    logic [1:0] sr,pr;
    always_ff @(posedge sys_clk or negedge reset_ok)
        if(!reset_ok) sr<=0; else sr<={sr[0],1'b1};
    always_ff @(posedge pclk or negedge reset_ok)
        if(!reset_ok) pr<=0; else pr<={pr[0],1'b1};
    wire rst_n=sr[1];
    wire [31:0] lba;
    wire byte_mode;
    wire [31:0] card_addr=byte_mode ? {lba[22:0],9'b0} : lba;
    wire [7:0] data,video_data;
    wire stall;
    wire ready,start,valid,done,error,publish,ack,pixel_byte,restart_toggle;
    wire [2:0] fault;

    wire [15:0] rgb;
    logic [1:0] ack_sync;
    logic [2:0] restart_sync;
    wire restart=restart_sync[2]^restart_sync[1];
    always_ff @(posedge sys_clk or negedge sys_rst_n)
        if(!sys_rst_n) retry_count<=0;
        else if(retry_count[5]) retry_count<=retry_count+1'b1;
        else if(restart && (error || fault!=0)) retry_count<=6'd32;
    always_ff @(posedge sys_clk or negedge rst_n)
        if(!rst_n) begin ack_sync<=0; restart_sync<=0; end
        else begin
            ack_sync<={ack_sync[0],ack};
            restart_sync<={restart_sync[1:0],restart_toggle};
        end
    sd_spi card(.clk(sys_clk),.rst_n(rst_n),.lba(card_addr),.start(start),.stall(stall),
        .ready(ready),.valid(valid),.done(done),.error(error),.data(data),
        .sd_clk(sd_clk),.sd_cs_n(sd_cs_n),.sd_mosi(sd_mosi),.sd_miso(sd_miso));
    fat_video reader(.clk(sys_clk),.rst_n(rst_n),.ready(ready),.valid(valid),
        .done(done),.data(data),.start(start),.lba(lba),.pixel_byte(pixel_byte),
        .publish(publish),.ack(ack_sync[1]),.fault(fault),
        .restart(restart),.byte_mode(byte_mode),.stall(stall),.video_data(video_data));
    wire restore_we;
    wire [14:0] restore_addr;
    wire [7:0] restore_data;
    clock_restore restore(.clk(sys_clk),.reset_n(sys_rst_n),.video(active),
        .we(restore_we),.addr(restore_addr),.data(restore_data),
        .done(restore_done),.loaded(restore_loaded));
    display screen(.clk(sys_clk),.rst_n(rst_n),.pixel_byte(pixel_byte),.data(video_data),
        .publish(publish),.ack(ack),.pclk(pclk),.prst_n(pr[1]),.x(x),.y(y),
        .streaming(streaming),.restore_we(restore_we),.restore_addr(restore_addr),
        .restore_data(restore_data),.fault(error ? 3'd1 : fault),.press(press),
        .restart_toggle(restart_toggle),.rgb(rgb),.failed(failed),
        .standby(standby),.boot_addr(boot_addr),.tile_pos(tile_pos),
        .boot_word(boot_word),.sky_index(sky_index));
    // The shared TFT requests each pixel three cycles early.
    logic [15:0] delayed;
    always_ff @(posedge pclk) begin delayed<=rgb; color<=delayed; end
endmodule
