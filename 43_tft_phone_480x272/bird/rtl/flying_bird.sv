module flying_bird(
    input wire sys_clk,sys_rst_n,key4_n,
    input wire [1:0] key_n,
    output wire ctp_scl,ctp_rst_n,
    inout wire ctp_sda,ctp_int,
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
    if(!rst_n) prev_sync<=0;
    else prev_sync<=vsync;
wire frame=vsync && !prev_sync;
wire [9:0] pix_x,pix_y,raw_x,raw_y;
wire [15:0] pix_data;
wire [3:0] contacts;
wire valid,flap,hold_game,record_set;
wire [1:0] mode,level;
wire [11:0] score,best;
wire [9:0] age;
wire [7:0] scroll;
wire [8:0] bird_y,trail1,trail2,trail3,trail4,mid_a,mid_b;
wire signed [10:0] gate_a,gate_b;
wire [6:0] half_a,half_b;
wire [4:0] flash;
touch_panel panel(.clk(clk),.rst_n(rst_n),.scl(ctp_scl),.reset_n(ctp_rst_n),
    .irq(ctp_int),.sda(ctp_sda),.event_valid(valid),.raw_x(raw_x),.raw_y(raw_y),
    .count(contacts),.status());
controls input_unit(.playing(mode==1),.lost(mode==3),.*);
wire jump,pause_key,home;
wire leave;
bird_link keyboard(.*);
game engine(.flap(flap || jump),.hold_game(hold_game || pause_key),.*);
wire [15:0] game_rgb;
scene display(.pix_data(game_rgb),.*);
game_shell shell(.activity(flap || hold_game || jump || pause_key || home),.*);
tft_ctrl lcd(.tft_clk_9m(clk),.sys_rst_n(rst_n),.*);
endmodule

