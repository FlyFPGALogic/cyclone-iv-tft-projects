module neon_tank(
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
wire valid;
wire [7:0] keys;
wire [2:0] mode;
wire [1:0] wave,hp,difficulty;
wire [3:0] kills,alive,shots,fy,burst;
wire [3:0][4:0] tx;
wire [3:0][3:0] ty;
wire [3:0][1:0] dir;
wire [3:0][8:0] bx;
wire [3:0][7:0] by;
wire [15:0] walls;
wire [5:0] shield;
wire [4:0] fx;
touch_panel panel(.clk(clk),.rst_n(rst_n),.scl(ctp_scl),.reset_n(ctp_rst_n),
    .irq(ctp_int),.sda(ctp_sda),.event_valid(valid),.raw_x(raw_x),.raw_y(raw_y),
    .count(contacts),.status());
wire leave;
tank_link keyboard(.*);
game engine(.*);
wire [15:0] game_rgb;
scene display(.pix_data(game_rgb),.*);
game_shell shell(.activity(|keys),.*);
tft_ctrl lcd(.tft_clk_9m(clk),.sys_rst_n(rst_n),.*);
endmodule
