module tft_video(
    input wire sys_clk, sys_rst_n, input wire [2:0] key_n,
    input wire sd_miso, output wire sd_clk, sd_mosi, sd_cs_n,
    output wire [15:0] rgb_tft,
    output wire hsync, vsync, tft_clk, tft_de, tft_bl
);
    wire pclk, locked;
    clk_gen pll(.areset(~sys_rst_n),.inclk0(sys_clk),.c0(pclk),.locked(locked));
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
    wire [9:0] x,y;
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
    playback_monitor monitor(.pclk(pclk),.rst_n(pr[1]),.vsync(vsync),.de(tft_de),
        .ack(ack),.byte_mode(byte_mode),.rgb(rgb_tft),.fault(error ? 3'd1 : fault));
    display screen(.clk(sys_clk),.rst_n(rst_n),.pixel_byte(pixel_byte),.data(video_data),
        .publish(publish),.ack(ack),.pclk(pclk),.prst_n(pr[1]),.x(x),.y(y),
        .fault(error ? 3'd1 : fault),.key_n(key_n),
        .restart_toggle(restart_toggle),.rgb(rgb));
    tft_ctrl panel(.tft_clk_9m(pclk),.sys_rst_n(pr[1]),.pix_data(rgb),
        .pix_x(x),.pix_y(y),.rgb_tft(rgb_tft),.hsync(hsync),.vsync(vsync),
        .tft_clk(tft_clk),.tft_de(tft_de),.tft_bl(tft_bl));
endmodule
