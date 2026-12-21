module phone(
    input wire sys_clk,sys_rst_n,
    input wire [3:0] key_n,
    input wire sd_miso,output wire sd_clk,sd_mosi,sd_cs_n,
    output wire ctp_scl,ctp_rst_n,rtc_scl,
    inout wire ctp_sda,ctp_int,rtc_sda,
    output wire [15:0] rgb_tft,
    output wire hsync,vsync,tft_clk,tft_de,tft_bl
);
wire clk,locked;
clk_gen pll(.inclk0(sys_clk),.areset(!sys_rst_n),.c0(clk),.locked(locked));
wire ready=sys_rst_n && locked;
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
        .key_n(key_n[k]),.press(keys[k]));
end endgenerate
wall_clock rtc(.scl(rtc_scl),.sda(rtc_sda),.*);
stopwatch watch(.*);
wire [1:0] mode,level;
// Only device configuration restores the initialized video RAM. Keep
// awake across a pushbutton reset so movie frames never appear as art.
reg awake=0;
reg wake_pending,swallow;
wire standby=!awake;
wire wake_touch=valid && contacts==1 && raw_x<480 && raw_y<272;
always @(posedge clk)
    if(rst_n && frame && wake_pending) awake<=1;
always @(posedge clk or negedge rst_n)
    if(!rst_n) begin wake_pending<=0; swallow<=0; end
    else begin
        if(standby && (wake_touch || keys[3])) wake_pending<=1;
        if(valid && contacts==0) swallow<=0;
        else if(standby && valid) swallow<=1;
    end
navigation nav(.valid(valid && awake && !swallow),.keys(awake ? keys : 4'd0),.*);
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
player movie(.pclk(clk),.active(video_on),.x(pix_x),.y(pix_y),
    .press(video_keys),.color(video_rgb),.*);
// Latch all visible fields after navigation has committed, before active video.
reg snapshot;
always @(posedge clk) snapshot<=frame;
reg [1:0] menu;
reg [23:0] draft;
always @(posedge clk) if(snapshot) begin menu<=page; draft<=pending_value; end
desktop ui(.frame(snapshot),.page(menu),.pending_value(draft),.color(ui_rgb),.*);
scan_probe probe(.app(standby ? 3'd7 : app),.panel_ok(touch_status[194]),.taps(touch_status[7:0]),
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
wire [15:0] pix_data=standby ? clock_rgb : bar[2] ? 16'hdfff : app==2 ? bird_rgb : app==3 ? video_rgb : ui_rgb;
tft_ctrl lcd(.tft_clk_9m(clk),.sys_rst_n(rst_n),.tft_bl(bl),.*);
endmodule
