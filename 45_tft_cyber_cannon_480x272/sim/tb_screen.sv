`timescale 1ns/1ps
// Full-frame TFT screen capture testbench (480x272 -> 272x480 portrait previews).
// Captures 3 complete RGB565 frames in ~25 TFT frames (~15 seconds wall time):
//   1. title.hex : Live cyberpunk title screen with demo squad & plasma bolts
//   2. play.hex  : Active combat with 3 enemy types, dual upgrade gates, squad=4 & arc!
//   3. boss.hex  : Wave 3 Boss battle with 32x32 dreadnought, full 6-unit HYPER squad!
module tb_screen;
`include "cyber_defs.svh"

    reg        clk = 0;
    reg        rst_n = 0;
    reg [2:0]  key_n   = 3'b111;
    always #5 clk = ~clk;

    wire hsync, vsync, tft_clk, tft_de, tft_bl;
    wire [15:0] rgb_tft;
    reg prev_vsync;
    always @(posedge clk or negedge rst_n)
        if (!rst_n) prev_vsync <= 1'b0;
        else        prev_vsync <= vsync;
    wire frame = vsync && !prev_vsync;

    reg        tp_valid = 1'b0;
    reg [3:0]  tp_count = 4'd0;
    reg [9:0]  tp_raw_x = 10'd0;
    reg [9:0]  tp_raw_y = 10'd0;

    wire [2:0] mode;
    wire [8:0] player_x;
    wire       move_l, move_r, touch_steer, btn_pressed;
    wire [8:0] touch_x;
    wire       left_act, right_act, start_edge, restart_edge, pause_edge;
    touch_keys #(.DEBOUNCE_BITS(2)) input_ctrl(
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
        .tft_clk_9m(clk), .sys_rst_n(rst_n), .pix_data(pix_data),
        .pix_x(pix_x), .pix_y(pix_y), .rgb_tft(rgb_tft),
        .hsync(hsync), .vsync(vsync), .tft_clk(tft_clk),
        .tft_de(tft_de), .tft_bl(tft_bl)
    );

    integer fd, n;
    task automatic capture(input string filename);
        begin
            fd = $fopen(filename, "w");
            n = 0;
            @(posedge vsync);
            @(negedge vsync);
            while (!vsync) begin
                @(negedge tft_clk);
                if (tft_de) begin
                    if (^rgb_tft === 1'bx) $fatal(1, "Undefined RGB pixel in %s at n=%0d", filename, n);
                    $fdisplay(fd, "%04x", rgb_tft);
                    n = n + 1;
                end
            end
            $fclose(fd);
            if (n != 480 * 272) $fatal(1, "Bad pixel count %0d in %s", n, filename);
        end
    endtask

    initial begin
        #100 rst_n = 1'b1;
        wait (tft_bl === 1'b1);
        // 1. Capture live cyberpunk Title screen (let calibration complete + demo fire bolts)
        repeat(14) @(posedge vsync);
        capture("title.hex");

        // Start via touchscreen and drag left.
        @(negedge clk);
        tp_valid = 1; tp_count = 1; tp_raw_x = 201; tp_raw_y = 136;
        @(negedge clk); tp_valid = 0;
        repeat(3) @(posedge vsync);
        repeat(4) @(posedge clk);
        if (mode !== MODE_PLAY) $fatal(1, "Touch start failed");
        @(negedge clk); tp_valid = 1; tp_raw_x = 99; tp_raw_y = 110;
        @(negedge clk); tp_valid = 0;

        // Populate rich mid-wave combat showcase frame (real engine + entities)
        engine.wave       = 4'd2;
        engine.power      = 3'd4;
        engine.base_hp    = 3'd4;
        engine.score_bcd  = 16'h0186;
        engine.wave_kills = 6'd11;
        engine.wave_quota = 6'd20;
        // Dual Upgrade Gates: Left crimson shootable (-2), Right neon emerald (+2)
        engine.g_act     = 2'b11;
        engine.g_kind[0] = GK_ADD;  engine.g_x[0] = 9'd82;  engine.g_y[0] = 9'd244; engine.g_val[0] = -5'sd2;
        engine.g_kind[1] = GK_ADD;  engine.g_x[1] = 9'd190; engine.g_y[1] = 9'd244; engine.g_val[1] =  5'sd2;
        // Enemies marching down the 3 lanes (Swarm squad + Heavy Mech + Cyber Wasp)
        engine.e_act = 12'b0000_0111_1111;
        engine.e_kind[0] = EK_SWARM; engine.e_x[0] = 9'd62;  engine.e_y[0] = 9'd112; engine.e_hp[0] = 8'd4;
        engine.e_kind[1] = EK_SWARM; engine.e_x[1] = 9'd82;  engine.e_y[1] = 9'd126; engine.e_hp[1] = 8'd4;
        engine.e_kind[2] = EK_SWARM; engine.e_x[2] = 9'd126; engine.e_y[2] = 9'd96;  engine.e_hp[2] = 8'd4;
        engine.e_kind[3] = EK_SWARM; engine.e_x[3] = 9'd148; engine.e_y[3] = 9'd110; engine.e_hp[3] = 8'd4;
        engine.e_kind[4] = EK_HEAVY; engine.e_x[4] = 9'd136; engine.e_y[4] = 9'd148; engine.e_hp[4] = 8'd14;
        engine.e_kind[5] = EK_WASP;  engine.e_x[5] = 9'd206; engine.e_y[5] = 9'd134; engine.e_hp[5] = 8'd8;
        engine.e_kind[6] = EK_SWARM; engine.e_x[6] = 9'd196; engine.e_y[6] = 9'd84;  engine.e_hp[6] = 8'd4;
        // Let 6 frames run so engine fires plasma volleys, moves left, and updates naturally
        engine.fire_cd     = 5'd1;
        repeat(8) @(posedge vsync);
        engine.arc_timer = 3'd4;
        engine.muzzle_fx = 2'd3;
        engine.arc_x0 = engine.player_x; engine.arc_y0 = PLAYER_Y - 9'd16;
        engine.arc_x1 = 9'd136;          engine.arc_y1 = 9'd148;
        engine.fx_act[0] = 1'b1; engine.fx_x[0] = 9'd88; engine.fx_y[0] = 9'd132; engine.fx_age[0] = 4'd7;
        capture("play.hex");

        // 3. Boss Wave Showcase (Wave 3 Dreadnought Boss + 6-unit HYPER Squad + Lightning Arc!)
        @(negedge clk); tp_valid = 1; tp_raw_y = 165;
        @(negedge clk); tp_valid = 0;
        engine.wave        = 4'd3;
        engine.power       = 3'd6;
        engine.base_hp     = 3'd5;
        engine.score_bcd   = 16'h0542;
        engine.g_act       = 2'b00;
        engine.e_act       = 12'b0000_0000_1111;
        engine.boss_active = 1'b1;
        engine.boss_hp_max = 8'd112;
        engine.boss_hp_cur = 8'd78;
        engine.e_kind[0] = EK_BOSS;  engine.e_x[0] = 9'd136; engine.e_y[0] = 9'd104; engine.e_hp[0] = 8'd78;
        engine.e_kind[1] = EK_SWARM; engine.e_x[1] = 9'd64;  engine.e_y[1] = 9'd156; engine.e_hp[1] = 8'd6;
        engine.e_kind[2] = EK_WASP;  engine.e_x[2] = 9'd210; engine.e_y[2] = 9'd168; engine.e_hp[2] = 8'd8;
        engine.e_kind[3] = EK_HEAVY; engine.e_x[3] = 9'd96;  engine.e_y[3] = 9'd210; engine.e_hp[3] = 8'd12;
        engine.fire_cd     = 5'd1;
        repeat(8) @(posedge vsync);
        engine.arc_timer = 3'd5;
        engine.muzzle_fx = 2'd3;
        engine.arc_x0 = engine.player_x; engine.arc_y0 = PLAYER_Y - 9'd16;
        engine.arc_x1 = 9'd136;          engine.arc_y1 = 9'd104;
        engine.fx_act[1] = 1'b1; engine.fx_x[1] = 9'd154; engine.fx_y[1] = 9'd114; engine.fx_age[1] = 4'd10;
        capture("boss.hex");
        @(negedge clk); tp_valid = 1; tp_count = 0;
        @(negedge clk); tp_valid = 0;

        // 4. Game Over screen with prominent [RESTART] touch button!
        engine.mode    = MODE_OVER;
        engine.base_hp = 3'd0;
        repeat(2) @(posedge vsync);
        capture("over.hex");

        $display("PASS tb_screen: captured title.hex, play.hex, boss.hex, over.hex (480x272 each, zero X)");
        $finish;
    end

    initial #250000000 $fatal(1, "tb_screen timeout");
endmodule
