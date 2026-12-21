// Top-level module for CYBER CANNON (45_tft_cyber_cannon_480x272)
// Target: EmbedFire Wildfire Zhengtu Pro (Altera Cyclone IV EP4CE10F17C8)
// Display: 480x272 RGB565 TFT mounted CCW 90 deg for 272x480 vertical portrait gameplay
// Controls:
//   - 4.3" TFT GT1158 Capacitive Touchscreen: Direct smooth finger-tracking + on-screen [RESTART] button!
//   - Mechanical Keys: KEY1/KEY2 backup L/R, KEY3 Pause/Restart.
module cyber_cannon #(
    parameter int DEBOUNCE_BITS = 14
)(
    input  wire        sys_clk,    // 50 MHz on-board oscillator (PIN_E1)
    input  wire        sys_rst_n,  // Reset button active-low (PIN_M15)
    input  wire [2:0]  key_n,      // Mechanical keys KEY1..KEY3 (M2, M1, E15)
    output wire        ctp_scl,    // GT1158 Touchscreen I2C SCL (PIN_N1)
    output wire        ctp_rst_n,  // GT1158 Touchscreen Reset   (PIN_P2)
    inout  wire        ctp_sda,    // GT1158 Touchscreen I2C SDA (PIN_N2)
    inout  wire        ctp_int,    // GT1158 Touchscreen INT     (PIN_P1)
    output wire [15:0] rgb_tft,
    output wire        hsync,
    output wire        vsync,
    output wire        tft_clk,
    output wire        tft_de,
    output wire        tft_bl
);
    // 50 MHz -> 9 MHz pixel clock via Altera PLL
    wire clk, locked;
    clk_gen pll(
        .inclk0(sys_clk),
        .areset(!sys_rst_n),
        .c0(clk),
        .locked(locked)
    );

    // Synchronized active-low reset in 9 MHz domain
    wire ready = sys_rst_n && locked;
    reg [1:0] sync_reset;
    always @(posedge clk or negedge ready)
        if (!ready) sync_reset <= 2'b00;
        else        sync_reset <= {sync_reset[0], 1'b1};
    wire rst_n = sync_reset[1];

    // 1-clock frame start pulse on rising edge of vsync (beginning of vblank)
    reg prev_vsync;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) prev_vsync <= 1'b0;
        else        prev_vsync <= vsync;
    wire frame = vsync && !prev_vsync;

    // 4.3" TFT GT1158 Capacitive Touchscreen I2C Controller
    wire       tp_valid;
    wire [9:0] tp_raw_x, tp_raw_y;
    wire [3:0] tp_count;
    touch_panel panel(
        .clk(clk), .rst_n(rst_n),
        .scl(ctp_scl), .reset_n(ctp_rst_n),
        .irq(ctp_int), .sda(ctp_sda),
        .status(),
        .event_valid(tp_valid),
        .raw_x(tp_raw_x), .raw_y(tp_raw_y),
        .count(tp_count)
    );

    // Unified touchscreen + mechanical keys controller
    wire [2:0] mode;
    wire [8:0] player_x;
    wire       move_l, move_r, touch_steer, btn_pressed;
    wire [8:0] touch_x;
    wire       left_act, right_act;
    wire       start_edge, restart_edge, pause_edge;
    touch_keys #(.DEBOUNCE_BITS(DEBOUNCE_BITS)) input_ctrl(
        .clk(clk), .rst_n(rst_n), .frame(frame),
        .key_n(key_n),
        .tp_valid(tp_valid), .tp_count(tp_count),
        .tp_raw_x(tp_raw_x), .tp_raw_y(tp_raw_y),
        .move_l(move_l), .move_r(move_r),
        .touch_steer(touch_steer), .touch_x(touch_x),
        .btn_pressed(btn_pressed),
        .left_act(left_act), .right_act(right_act),
        .start_edge(start_edge), .restart_edge(restart_edge),
        .pause_edge(pause_edge)
    );

    // Game <-> Scene interconnect
    wire [2:0]  base_hp, power, arc_timer;
    wire [3:0]  wave, dmg_flash, buff_flash;
    wire [1:0]  rapid_lvl, muzzle_fx;
    wire [15:0] score_bcd;
    wire [5:0]  wave_kills, wave_quota;
    wire        boss_active;
    wire [7:0]  boss_hp_max, boss_hp_cur, scroll_y, anim_tick;
    wire [8:0]  arc_x0, arc_y0, arc_x1, arc_y1;

    wire [15:0] b_act, b_hyper;
    wire [15:0][8:0] b_x, b_y;

    wire [11:0] e_act;
    wire [11:0][1:0] e_kind, e_flash;
    wire [11:0][8:0] e_x, e_y;
    wire [11:0][7:0] e_hp;

    wire [1:0]  g_act;
    wire [1:0][1:0] g_kind, g_flash;
    wire [1:0][8:0] g_x, g_y;
    wire signed [1:0][4:0] g_val;

    wire [3:0]  fx_act;
    wire [3:0][8:0] fx_x, fx_y;
    wire [3:0][3:0] fx_age;

    game engine(.*);

    wire [9:0]  pix_x, pix_y;
    wire [15:0] pix_data;
    scene display(.*);

    tft_ctrl lcd(
        .tft_clk_9m(clk),
        .sys_rst_n(rst_n),
        .pix_data(pix_data),
        .pix_x(pix_x),
        .pix_y(pix_y),
        .rgb_tft(rgb_tft),
        .hsync(hsync),
        .vsync(vsync),
        .tft_clk(tft_clk),
        .tft_de(tft_de),
        .tft_bl(tft_bl)
    );
endmodule
