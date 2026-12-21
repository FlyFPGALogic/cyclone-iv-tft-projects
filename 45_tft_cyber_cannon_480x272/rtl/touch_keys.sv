// Unified input controller:
//   1. 4.3" TFT GT1158 Capacitive Touchscreen:
//      - Direct finger X tracking in portrait (u = raw_y, v = 479 - raw_x) -> zero lag, zero inertia!
//      - Dedicated on-screen [ RESTART ] button hitbox on Game Over / Victory screens.
//      - Tap anywhere on Title/Pause to start/resume; tap top-right HUD during play to pause.
//   2. Mechanical backup keys KEY1..KEY3.
module touch_keys #(
    parameter int DEBOUNCE_BITS = 14 // Press debounce (~1.8 ms at 9 MHz)
)(
    input  wire       clk,
    input  wire       rst_n,
    input  wire       frame,
    input  wire [2:0] key_n, // Active low
    // GT1158 capacitive touchscreen stream (from touch_panel)
    input  wire       tp_valid,
    input  wire [3:0] tp_count,
    input  wire [9:0] tp_raw_x,
    input  wire [9:0] tp_raw_y,
    // Outputs to game & scene
    output wire       move_l,
    output wire       move_r,
    output wire       touch_steer, // 1 while finger is dragging on play area
    output wire [8:0] touch_x,     // Clamped target portrait X [54..218]
    output wire       btn_pressed, // 1 while finger presses the on-screen START/RESTART button
    output wire       left_act,
    output wire       right_act,
    output reg        start_edge,  // Starts from TITLE or resumes from PAUSE
    output reg        restart_edge,// Restarts from OVER / WIN (on-screen RESTART button or KEY3)
    output reg        pause_edge
);
`include "cyber_defs.svh"

    // ========================================================================
    // 1. Synchronize and debounce the three mechanical keys.
    reg [2:0] sync_k1, sync_k2, db_k;
    reg [DEBOUNCE_BITS-1:0] count [0:2];
    integer i;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sync_k1 <= '1;
            sync_k2 <= '1;
            db_k <= '0;
            for (i = 0; i < 3; i = i + 1) count[i] <= '0;
        end else begin
            sync_k1 <= key_n;
            sync_k2 <= sync_k1;
            for (i = 0; i < 3; i = i + 1) begin
                if (!sync_k2[i] == db_k[i]) count[i] <= '0;
                else if (&count[i]) begin
                    db_k[i] <= !sync_k2[i];
                    count[i] <= '0;
                end else count[i] <= count[i] + 1'b1;
            end
        end
    end

    assign move_l = db_k[0];
    assign move_r = !db_k[0] && db_k[1];
    wire cur_any_key = move_l || move_r;

    // 2. 4.3" TFT GT1158 Capacitive Touchscreen Processing (272x480 portrait)
    //    Portrait mapping verified on this board: u = raw_y, v = 479 - raw_x
    // ========================================================================
    reg       tp_down;
    reg [8:0] tp_u, tp_v;
    reg [4:0] tp_watchdog;
    reg       tp_tap_latched;
    reg       tp_btn_latched;
    reg       tp_pause_latched;

    wire [8:0] map_u = (tp_raw_y < 10'd272) ? tp_raw_y[8:0] : 9'd271;
    wire [8:0] map_v = (tp_raw_x < 10'd480) ? (9'd479 - tp_raw_x[8:0]) : 9'd0;
    wire       in_action_btn = (map_u >= 9'd50 && map_u <= 9'd222) &&
                               (map_v >= 9'd246 && map_v <= 9'd312);
    wire       in_pause_zone = (map_v < HUD_TOP_H) && (map_u >= 9'd196);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tp_down          <= 1'b0;
            tp_u             <= 9'd136;
            tp_v             <= 9'd390;
            tp_watchdog      <= 5'd0;
            tp_tap_latched   <= 1'b0;
            tp_btn_latched   <= 1'b0;
            tp_pause_latched <= 1'b0;
        end else begin
            if (frame) begin
                tp_tap_latched   <= 1'b0;
                tp_btn_latched   <= 1'b0;
                tp_pause_latched <= 1'b0;
                if (tp_down) begin
                    if (tp_watchdog >= 5'd18) tp_down <= 1'b0;
                    else tp_watchdog <= tp_watchdog + 5'd1;
                end
            end

            if (tp_valid) begin
                tp_watchdog <= 5'd0;
                if (tp_count != 4'd0 && tp_raw_x < 10'd480 && tp_raw_y < 10'd272) begin
                    tp_u <= map_u;
                    tp_v <= map_v;
                    if (!tp_down) begin
                        tp_tap_latched   <= 1'b1;
                        tp_btn_latched   <= in_action_btn;
                        tp_pause_latched <= in_pause_zone;
                    end
                    tp_down <= 1'b1;
                end else begin
                    tp_down <= 1'b0;
                end
            end
        end
    end

    assign touch_steer = tp_down && (tp_v >= HUD_TOP_H);
    assign touch_x     = (tp_u < PLAYER_MIN) ? PLAYER_MIN :
                         (tp_u > PLAYER_MAX) ? PLAYER_MAX : tp_u;
    assign btn_pressed = tp_down &&
                         (tp_u >= 9'd50 && tp_u <= 9'd222) &&
                         (tp_v >= 9'd246 && tp_v <= 9'd312);

    // Bottom bar L/R indicator lights up for mechanical keys OR touchscreen left/right halves
    assign left_act = move_l || (touch_steer && tp_u < 9'd120);
    assign right_act = move_r || (touch_steer && tp_u > 9'd152);

    // ========================================================================
    // 3. Frame-Aligned Control Pulses
    reg prev_any_key, prev_k2;
    // ========================================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            start_edge   <= 1'b0;
            restart_edge <= 1'b0;
            pause_edge   <= 1'b0;
            prev_any_key <= 1'b0;
            prev_k2      <= 1'b0;
        end else if (frame) begin
            // Title/Pause start: tap screen OR KEY1/2/3
            start_edge   <= tp_tap_latched || (cur_any_key && !prev_any_key) || (db_k[2] && !prev_k2);
            // Game Over / Win restart: tap on-screen [RESTART] button OR press KEY3!
            restart_edge <= tp_btn_latched || (db_k[2] && !prev_k2);
            // Play pause: press KEY3 OR tap top-right HUD corner
            pause_edge   <= tp_pause_latched || (db_k[2] && !prev_k2);
            prev_any_key <= cur_any_key;
            prev_k2      <= db_k[2];
        end
    end
endmodule
