module phone(
    input wire sys_clk,sys_rst_n,
    input wire [3:0] key_n,
    input wire sd_miso,output wire sd_clk,sd_mosi,sd_cs_n,
    output wire ctp_scl,ctp_rst_n,rtc_scl,
    inout wire ctp_sda,ctp_int,rtc_sda,
    output wire [15:0] rgb_tft,
    output wire hsync,vsync,tft_clk,tft_de,tft_bl
);
// Temporary SOF only. Generate timed key presses and a 100 ms reset.
reg [22:0] div=0;
reg [9:0] tick=0;
always @(posedge sys_clk)
    if(div==4999999) begin
        div<=0;
        if(tick<800) tick<=tick+1'b1;
    end else div<=div+1'b1;
wire test_reset_n=sys_rst_n && tick!=763;
wire [3:0] test_keys=key_n & ~{tick==60 || tick==720,tick==1023,tick==80 || tick==740,tick==410};
wire clk,locked;
clk_gen pll(.inclk0(sys_clk),.areset(!test_reset_n),.c0(clk),.locked(locked));
wire ready=test_reset_n && locked;
reg [1:0] sync_reset;
always @(posedge clk or negedge ready)
    if(!ready) sync_reset<=0;
    else sync_reset<={sync_reset[0],1'b1};
wire rst_n=sync_reset[1];
reg prev_sync;
always @(posedge clk or negedge rst_n)
    if(!rst_n) prev_sync<=0; else prev_sync<=vsync;
wire frame=vsync && !prev_sync;
wire [9:0] pix_x,pix_y,raw_x,raw_y;
wire [3:0] contacts,keys,action;
wire valid,ms,flap,hold_game,record_set,second,failed,running,toggle_watch,clear_watch;
wire [2:0] pressed_icon,app,brightness,weekday;
wire [3:0] video_keys;
wire [8:0] offset;
wire [1:0] page,theme,scenery;
wire [23:0] ymd,hms,pending_value,elapsed;
wire rtc_ok,date_ok;
wire [223:0] touch_status;
touch_panel panel(.clk(clk),.rst_n(rst_n),.scl(ctp_scl),.reset_n(ctp_rst_n),
    .irq(ctp_int),.sda(ctp_sda),.event_valid(valid),.raw_x(raw_x),.raw_y(raw_y),
    .count(contacts),.status(touch_status));
genvar k;
generate for(k=0;k<4;k=k+1) begin: buttons
    clock_key #(.AUTO_REPEAT(0)) button(.clk(clk),.rst_n(rst_n),.ms(ms),
        .key_n(test_keys[k]),.press(keys[k]));
end endgenerate

stopwatch watch(.*);
wire [1:0] mode,level;
wire awake,swallow,streaming,restore_done,restore_loaded;
wire standby=!awake;
wire wake_touch=valid && contacts==1 && raw_x<480 && raw_y<272;
idle_control idle(.*);
// Leaving an editor discards its draft just like the home gesture.
wall_clock rtc(.scl(rtc_scl),.sda(rtc_sda),.action(standby ? 4'd9 : action),.*);
navigation nav(.rst_n(rst_n && awake),.valid(valid && !swallow),.*);
reg [1:0] image_sync;
reg image_ready;
always @(posedge clk or negedge rst_n)
    if(!rst_n) begin image_sync<=0; image_ready<=0; end
    else begin
        image_sync<={image_sync[0],restore_done};
        if(frame) image_ready<=image_sync[1];
    end
wire [14:0] boot_addr;
wire [1:0] tile_pos;
wire [8:0] boot_word;
wire [5:0] sky_index;
wire [15:0] clock_rgb;
standby_clock face(.color(clock_rgb),.*);

wire [15:0] bird_rgb,video_rgb,ui_rgb;
wire [11:0] score,best;
wire [9:0] age;
wire [7:0] scroll;
wire [8:0] bird_y,trail1,trail2,trail3,trail4,mid_a,mid_b;
wire signed [10:0] gate_a,gate_b;
wire [6:0] half_a,half_b;
wire [4:0] flash;
// Freeze the game while away and present the pause screen on return.
game engine(.frame(frame && (app==2 || mode==1)),.hold_game(hold_game || app!=2),.*);
scene game_view(.pix_data(bird_rgb),.*);
reg video_on;
always @(posedge clk or negedge rst_n)
    if(!rst_n) video_on<=0; else video_on<=app==3;
player movie(.sys_rst_n(test_reset_n),.pclk(clk),.active(video_on),.x(pix_x),.y(pix_y),
    .press(video_keys),.color(video_rgb),.*);
// Latch all visible fields after navigation has committed, before active video.
reg snapshot;
always @(posedge clk) snapshot<=frame;
reg [1:0] menu;
reg [23:0] draft;
always @(posedge clk) if(snapshot) begin menu<=page; draft<=pending_value; end
desktop ui(.frame(snapshot),.page(menu),.pending_value(draft),.color(ui_rgb),.*);
scan_probe probe(.second(standby ? restore_loaded : second),.app(standby ? 3'd7 : app),.panel_ok(touch_status[194]),.taps(touch_status[7:0]),
    .rgb(rgb_tft),.de(tft_de),.*);

wire bl;
reg [13:0] phase;
reg [2:0] duty;
always @(posedge clk or negedge rst_n)
    if(!rst_n) begin phase<=0; duty<=5; end
    else if(phase==8999) begin phase<=0; duty<=brightness; end
    else phase<=phase+1'b1;
assign tft_bl=bl && phase<duty*14'd1800;
reg [2:0] bar;
always @(posedge clk)
    bar<={bar[1:0],pix_x>=8 && pix_x<12 && pix_y>=99 && pix_y<173};
wire [15:0] pix_data=standby ? (image_ready ? clock_rgb : 16'd0) : bar[2] ? 16'hdfff : app==2 ? bird_rgb : app==3 ? video_rgb : ui_rgb;
tft_ctrl lcd(.tft_clk_9m(clk),.sys_rst_n(rst_n),.tft_bl(bl),.*);
endmodule
