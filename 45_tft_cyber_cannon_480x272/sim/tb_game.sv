`timescale 1ns/1ps
// Functional testbench verifying:
//   - GT1158 capacitive touchscreen direct finger-tracking (portrait u=raw_y, v=479-raw_x)
//   - Dedicated on-screen [RESTART] touch button on Game Over (ignores taps outside button!)
module tb_game;
`include "cyber_defs.svh"

    reg        clk = 0;
    reg        rst_n = 0;
    reg        frame = 0;
    reg [2:0]  key_n   = 3'b111;
    reg        tp_valid = 1'b0;
    reg [3:0]  tp_count = 4'd0;
    reg [9:0]  tp_raw_x = 10'd0;
    reg [9:0]  tp_raw_y = 10'd0;
    always #5 clk = ~clk;

    wire [2:0] mode;
    wire [8:0] player_x;
    wire       move_l, move_r, touch_steer, btn_pressed;
    wire [8:0] touch_x;
    wire       left_act, right_act, start_edge, restart_edge, pause_edge;
    touch_keys #(.DEBOUNCE_BITS(2)) u_keys(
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

    game u_game(.*);

    task automatic step_frame();
        begin
            @(posedge clk); frame <= 1'b1;
            @(posedge clk); frame <= 1'b0;
            repeat(320) @(posedge clk);
        end
    endtask

    // Send a portrait touchscreen event (u: 0..271, v: 0..479)
    task automatic send_touch(input [3:0] cnt, input [8:0] u_pos, input [8:0] v_pos);
        begin
            @(posedge clk);
            tp_count <= cnt;
            tp_raw_y <= {1'b0, u_pos};
            tp_raw_x <= 10'd479 - {1'b0, v_pos};
            tp_valid <= 1'b1;
            @(posedge clk);
            tp_valid <= 1'b0;
        end
    endtask

    reg [8:0] x0;
    initial begin
        #40 rst_n = 1'b1;
        repeat(16) step_frame();
        if (mode !== MODE_TITLE) $fatal(1, "Expected MODE_TITLE");

        // 1. Start game by tapping touchscreen [START] button (u=136, v=278)
        send_touch(4'd1, 9'd136, 9'd278);
        step_frame();
        send_touch(4'd0, 9'd136, 9'd278);
        step_frame();
        if (mode !== MODE_PLAY) $fatal(1, "Touchscreen tap failed to start game! mode=%0d", mode);

        // 2. Test direct touchscreen finger tracking to u=200
        send_touch(4'd1, 9'd200, 9'd380);
        repeat(14) begin
            send_touch(4'd1, 9'd200, 9'd380);
            step_frame();
        end
        if (player_x !== 9'd200) $fatal(1, "Touchscreen failed to track to 200, got %0d", player_x);
        // Lift finger -> immediate stop!
        send_touch(4'd0, 9'd200, 9'd380);
        step_frame();
        if (player_x !== 9'd200) $fatal(1, "Touchscreen drift after release: %0d", player_x);

        // Drag left, release and verify that the cannon stops.
        repeat (24) begin
            send_touch(1, 80, 380);
            step_frame();
        end
        if (player_x !== 80 || !left_act) $fatal(1,"left drag failed");
        send_touch(0, 80, 380);
        step_frame();
        if (player_x !== 80 || left_act || right_act) $fatal(1,"release failed");
        key_n[1] = 0;
        repeat (3) step_frame();
        key_n[1] = 1;
        repeat (20) @(posedge clk);
        if (player_x <= 80) $fatal(1,"backup key failed");
        x0 = player_x;
        step_frame();
        if (player_x !== x0) $fatal(1,"backup release failed");
        send_touch(1, 240, 10);
        step_frame();
        send_touch(0, 240, 10);
        repeat (12) step_frame();
        if (mode !== MODE_PAUSE) $fatal(1,"touch pause failed");
        send_touch(1, 136, 278);
        step_frame();
        send_touch(0, 136, 278);
        repeat (2) step_frame();
        if (mode !== MODE_PLAY) $fatal(1,"touch resume failed");

        // 4. Verify Game Over dedicated [RESTART] touch button!
        u_game.mode = MODE_OVER;
        u_game.lock_cd = 5'd0;
        step_frame();
        // Tap OUTSIDE restart button (e.g., u=136, v=100) -> MUST stay in MODE_OVER!
        send_touch(4'd1, 9'd136, 9'd100);
        step_frame();
        send_touch(4'd0, 9'd136, 9'd100);
        step_frame();
        if (mode !== MODE_OVER) $fatal(1, "Tap outside RESTART button should not restart!");
        // Tap INSIDE [RESTART] button (u=136, v=278) -> MUST restart cleanly to MODE_PLAY!
        send_touch(4'd1, 9'd136, 9'd278);
        step_frame();
        send_touch(4'd0, 9'd136, 9'd278);
        step_frame();
        if (mode !== MODE_PLAY || base_hp !== 3'd5) $fatal(1, "Tap on RESTART button failed! mode=%0d hp=%0d", mode, base_hp);

        $display("PASS tb_game: touchscreen drag, pause/resume, backup key, and Game Over RESTART button verified");
        $finish;
    end
endmodule
