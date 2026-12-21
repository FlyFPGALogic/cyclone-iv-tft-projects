// Vblank micro-sequenced vertical sci-fi shooter engine (CYBER CANNON).
// Triggered once per 60 Hz frame pulse; finishes all movement, shooting,
// 16x12 collision checks, gate charging, boss AI, and wave updates in ~280 clocks
// during vertical blanking (zero tearing, minimal LE footprint).
module game(
    input  wire        clk,
    input  wire        rst_n,
    input  wire        frame,
    input  wire        move_l,
    input  wire        move_r,
    input  wire        touch_steer,
    input  wire [8:0]  touch_x,
    input  wire        start_edge,
    input  wire        restart_edge,
    input  wire        pause_edge,

    // Core game state
    output reg  [2:0]  mode,
    output reg  [3:0]  wave,        // 1..5
    output reg  [2:0]  base_hp,     // 0..5
    output reg  [2:0]  power,       // 1..6 squad units / cannon tier
    output reg  [1:0]  rapid_lvl,   // 0..3 fire rate tier
    output reg  [15:0] score_bcd,   // 4-digit BCD score (0000..9999)
    output reg  [5:0]  wave_kills,  // kills in current wave (for progress bar)
    output reg  [5:0]  wave_quota,  // quota before boss spawns
    output reg         boss_active,
    output reg  [7:0]  boss_hp_max,
    output reg  [7:0]  boss_hp_cur,

    // Player & animation counters
    output reg  [8:0]  player_x,
    output reg  [7:0]  scroll_y,
    output reg  [7:0]  anim_tick,
    output reg  [3:0]  dmg_flash,
    output reg  [3:0]  buff_flash,
    output reg  [1:0]  muzzle_fx,

    // Electric Arc Lightning VFX (from player/hit enemy to chained enemy)
    output reg  [2:0]  arc_timer,
    output reg  [8:0]  arc_x0, arc_y0,
    output reg  [8:0]  arc_x1, arc_y1,

    // Active player bullets (16 slots)
    output reg  [15:0] b_act,
    output reg  [15:0] b_hyper,     // 1 = golden-cyan overdrive plasma bolt
    output reg  [15:0][8:0] b_x,
    output reg  [15:0][8:0] b_y,

    // Active enemies (12 slots)
    output reg  [11:0] e_act,
    output reg  [11:0][1:0] e_kind,
    output reg  [11:0][8:0] e_x,
    output reg  [11:0][8:0] e_y,
    output reg  [11:0][7:0] e_hp,
    output reg  [11:0][1:0] e_flash,

    // Active upgrade gates (2 slots: 0=Left, 1=Right)
    output reg  [1:0]  g_act,
    output reg  [1:0][1:0] g_kind,
    output reg  [1:0][8:0] g_x,
    output reg  [1:0][8:0] g_y,
    output reg  signed [1:0][4:0] g_val, // -4..+6 for GK_ADD
    output reg  [1:0][1:0] g_flash,

    // Active explosions (4 slots)
    output reg  [3:0]  fx_act,
    output reg  [3:0][8:0] fx_x,
    output reg  [3:0][8:0] fx_y,
    output reg  [3:0][3:0] fx_age
);
`include "cyber_defs.svh"

    // Vblank sequencer states
    localparam [3:0]
        S_IDLE      = 4'd0,
        S_PLAYER    = 4'd1,
        S_FIRE      = 4'd2,
        S_BULLETS   = 4'd3,
        S_BGATE     = 4'd4,
        S_BENEMY    = 4'd5,
        S_ENEMIES   = 4'd6,
        S_GATES     = 4'd7,
        S_SPAWN     = 4'd8,
        S_CLEANUP   = 4'd9;

    reg [3:0]  st;
    reg [3:0]  bi; // bullet index 0..15
    reg [3:0]  ei; // enemy index 0..11
    reg [1:0]  gi; // gate index 0..1
    reg [2:0]  fi; // volley sub-shot index 0..3
    reg [1:0]  fx_ptr;

    // Timers & PRNG
    reg [15:0] lfsr;
    reg [4:0]  fire_cd;
    reg [6:0]  spawn_cd;
    reg [8:0]  gate_cd;
    reg [4:0]  lock_cd;    // debounce after mode transitions
    reg [11:0] e_dir;      // horizontal wander direction for wasp/boss
    reg [1:0]  g_hits [0:1]; // bullets needed to bump gate value by +1
    reg        demo_dir;

    // Helpers for volley count and x offsets based on power (1..6)
    function automatic [2:0] volley_count(input [2:0] pwr);
        case (pwr)
            3'd1:    volley_count = 3'd1;
            3'd2:    volley_count = 3'd2;
            3'd3, 3'd4: volley_count = 3'd3;
            default: volley_count = 3'd4;
        endcase
    endfunction

    function automatic signed [8:0] volley_dx(input [2:0] pwr, input [1:0] idx);
        case (pwr)
            3'd1: volley_dx = 9'sd0;
            3'd2: volley_dx = (idx == 0) ? -9'sd8 : 9'sd8;
            3'd3: volley_dx = (idx == 0) ? -9'sd14 : (idx == 1) ? 9'sd0 : 9'sd14;
            3'd4: volley_dx = (idx == 0) ? -9'sd16 : (idx == 1) ? 9'sd0 : 9'sd16;
            3'd5: case (idx)
                    2'd0: volley_dx = -9'sd20;
                    2'd1: volley_dx = -9'sd7;
                    2'd2: volley_dx =  9'sd7;
                    default: volley_dx = 9'sd20;
                  endcase
            default: case (idx)
                    2'd0: volley_dx = -9'sd22;
                    2'd1: volley_dx = -9'sd8;
                    2'd2: volley_dx =  9'sd8;
                    default: volley_dx = 9'sd22;
                  endcase
        endcase
    endfunction

    function automatic [7:0] bullet_dmg(input [2:0] pwr);
        case (pwr)
            3'd1, 3'd2, 3'd3: bullet_dmg = 8'd2;
            3'd4, 3'd5:       bullet_dmg = 8'd3;
            default:          bullet_dmg = 8'd4;
        endcase
    endfunction

    function automatic [4:0] fire_period(input [2:0] pwr, input [1:0] rlvl);
        reg [4:0] base_p;
        begin
            base_p = (pwr >= 3'd5) ? 5'd9 : (pwr >= 3'd3) ? 5'd11 : 5'd13;
            if (base_p > ({3'd0, rlvl} + 5'd5))
                fire_period = base_p - {3'd0, rlvl};
            else
                fire_period = 5'd6;
        end
    endfunction

    // BCD adder (+amt, amt in 0..99)
    function automatic [15:0] bcd_add(input [15:0] cur, input [6:0] amt);
        reg [4:0] d0, d1, d2, d3;
        reg [3:0] ones, tens;
        begin
            if (amt >= 7'd50)      begin tens = 4'd5; ones = amt - 7'd50; end
            else if (amt >= 7'd20) begin tens = 4'd2; ones = amt - 7'd20; end
            else if (amt >= 7'd10) begin tens = 4'd1; ones = amt - 7'd10; end
            else                   begin tens = 4'd0; ones = amt[3:0];    end
            d0 = {1'b0, cur[3:0]} + {1'b0, ones};
            d1 = {1'b0, cur[7:4]} + {1'b0, tens};
            d2 = {1'b0, cur[11:8]};
            d3 = {1'b0, cur[15:12]};
            if (d0 >= 5'd10) begin d0 = d0 - 5'd10; d1 = d1 + 5'd1; end
            if (d1 >= 5'd10) begin d1 = d1 - 5'd10; d2 = d2 + 5'd1; end
            if (d2 >= 5'd10) begin d2 = d2 - 5'd10; d3 = d3 + 5'd1; end
            if (d3 >= 5'd10) bcd_add = 16'h9999;
            else bcd_add = {d3[3:0], d2[3:0], d1[3:0], d0[3:0]};
        end
    endfunction

    // Helper: spawn explosion into next ring slot
    task automatic spawn_fx(input [8:0] x_pos, input [8:0] y_pos);
        begin
            fx_act[fx_ptr] <= 1'b1;
            fx_x[fx_ptr]   <= x_pos;
            fx_y[fx_ptr]   <= y_pos;
            fx_age[fx_ptr] <= 4'd12;
            fx_ptr         <= fx_ptr + 2'd1;
        end
    endtask

    // Helper: reset gameplay state for a fresh run
    task automatic start_new_run();
        integer k;
        begin
            mode        <= MODE_PLAY;
            wave        <= 4'd1;
            base_hp     <= 3'd5;
            power       <= 3'd1;
            rapid_lvl   <= 2'd0;
            score_bcd   <= 16'h0000;
            wave_kills  <= 6'd0;
            wave_quota  <= 6'd14;
            boss_active <= 1'b0;
            boss_hp_max <= 8'd60;
            boss_hp_cur <= 8'd0;
            player_x    <= 9'd136;
            dmg_flash   <= 4'd0;
            buff_flash  <= 4'd8;
            muzzle_fx   <= 2'd0;
            arc_timer   <= 3'd0;
            fire_cd     <= 5'd4;
            spawn_cd    <= 7'd24;
            gate_cd     <= 9'd150;
            lock_cd     <= 5'd18;
            b_act       <= 16'd0;
            b_hyper     <= 16'd0;
            e_act       <= 12'd0;
            e_dir       <= 12'd0;
            g_act       <= 2'b00;
            g_hits[0]   <= 2'd0;
            g_hits[1]   <= 2'd0;
            fx_act      <= 4'd0;
            for (k = 0; k < 12; k = k + 1) e_flash[k] <= 2'd0;
            for (k = 0; k < 2;  k = k + 1) g_flash[k] <= 2'd0;
        end
    endtask

    // Temporary combinational helpers for sequencer steps
    reg [3:0] free_b;
    reg       has_free_b;
    reg [3:0] free_e;
    reg       has_free_e;
    reg [3:0] chain_e;
    reg       has_chain_e;
    integer   s;
    always @* begin
        free_b = 4'd0; has_free_b = 1'b0;
        for (s = 15; s >= 0; s = s - 1)
            if (!b_act[s]) begin free_b = s[3:0]; has_free_b = 1'b1; end

        free_e = 4'd0; has_free_e = 1'b0;
        for (s = 11; s >= 0; s = s - 1)
            if (!e_act[s]) begin free_e = s[3:0]; has_free_e = 1'b1; end

        chain_e = 4'd0; has_chain_e = 1'b0;
        for (s = 11; s >= 0; s = s - 1)
            if (e_act[s] && s[3:0] != ei) begin chain_e = s[3:0]; has_chain_e = 1'b1; end
    end

    // Shared collision bounding wires
    wire [8:0] cur_bx = b_x[bi];
    wire [8:0] cur_by = b_y[bi];
    wire [8:0] cur_ex = e_x[ei];
    wire [8:0] cur_ey = e_y[ei];
    wire       cur_boss = (e_kind[ei] == EK_BOSS);
    wire [8:0] hit_hw = cur_boss ? 9'd18 : 9'd10;
    wire [8:0] hit_hh = cur_boss ? 9'd18 : 9'd10;
    wire [8:0] dx_be  = (cur_bx >= cur_ex) ? (cur_bx - cur_ex) : (cur_ex - cur_bx);
    wire [8:0] dy_be  = (cur_by >= cur_ey) ? (cur_by - cur_ey) : (cur_ey - cur_by);
    wire       hit_be = b_act[bi] && e_act[ei] && (dx_be <= hit_hw) && (dy_be <= hit_hh);

    wire [8:0] cur_gx = g_x[gi];
    wire [8:0] cur_gy = g_y[gi];
    wire [8:0] dx_bg  = (cur_bx >= cur_gx) ? (cur_bx - cur_gx) : (cur_gx - cur_bx);
    wire [8:0] dy_bg  = (cur_by >= cur_gy) ? (cur_by - cur_gy) : (cur_gy - cur_by);
    wire       hit_bg = b_act[bi] && g_act[gi] && (g_kind[gi] == GK_ADD) &&
                        (dx_bg <= 9'd44) && (dy_bg <= 9'd12);

    reg [7:0] next_hp;
    reg [8:0] cand_x;
    reg [1:0] spawn_lane;
    reg [1:0] spawn_kind;
    reg [7:0] spawn_hp;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            st          <= S_IDLE;
            mode        <= MODE_TITLE;
            wave        <= 4'd1;
            base_hp     <= 3'd5;
            power       <= 3'd3; // Nice 3-unit demo squad on title screen!
            rapid_lvl   <= 2'd0;
            score_bcd   <= 16'h0000;
            wave_kills  <= 6'd0;
            wave_quota  <= 6'd14;
            boss_active <= 1'b0;
            boss_hp_max <= 8'd60;
            boss_hp_cur <= 8'd0;
            player_x    <= 9'd136;
            scroll_y    <= 8'd0;
            anim_tick   <= 8'd0;
            dmg_flash   <= 4'd0;
            buff_flash  <= 4'd0;
            muzzle_fx   <= 2'd0;
            arc_timer   <= 3'd0;
            arc_x0      <= 9'd136; arc_y0 <= 9'd380;
            arc_x1      <= 9'd136; arc_y1 <= 9'd160;
            b_act       <= 16'd0;
            b_hyper     <= 16'd0;
            e_act       <= 12'd0;
            e_dir       <= 12'd0;
            g_act       <= 2'b00;
            fx_act      <= 4'd0;
            fx_ptr      <= 2'd0;
            lfsr        <= 16'hACE1;
            fire_cd     <= 5'd8;
            spawn_cd    <= 7'd30;
            gate_cd     <= 9'd180;
            lock_cd     <= 5'd12;
            demo_dir    <= 1'b0;
            g_hits[0]   <= 2'd0;
            g_hits[1]   <= 2'd0;
            bi          <= 4'd0;
            ei          <= 4'd0;
            gi          <= 2'd0;
            fi          <= 3'd0;
            for (int k = 0; k < 16; k = k + 1) begin b_x[k] <= 9'd0; b_y[k] <= 9'd0; end
            for (int k = 0; k < 12; k = k + 1) begin
                e_kind[k] <= EK_SWARM; e_x[k] <= 9'd136; e_y[k] <= 9'd60;
                e_hp[k] <= 8'd4; e_flash[k] <= 2'd0;
            end
            for (int k = 0; k < 2; k = k + 1) begin
                g_kind[k] <= GK_ADD; g_x[k] <= 9'd82; g_y[k] <= 9'd60;
                g_val[k] <= 5'sd1; g_flash[k] <= 2'd0;
            end
            for (int k = 0; k < 4; k = k + 1) begin
                fx_x[k] <= 9'd0; fx_y[k] <= 9'd0; fx_age[k] <= 4'd0;
            end
        end else begin
            // Advance Galois LFSR every clock during active sequencer
            if (frame || st != S_IDLE)
                lfsr <= {lfsr[14:0], lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10]};

            case (st)
                S_IDLE: begin
                    if (frame) begin
                        anim_tick <= anim_tick + 8'd1;
                        if (lock_cd != 0) lock_cd <= lock_cd - 5'd1;

                        if (mode == MODE_TITLE) begin
                            scroll_y <= scroll_y + 8'd1;
                            if (start_edge && lock_cd == 0) begin
                                start_new_run();
                                st <= S_IDLE;
                            end else begin
                                // Gentle live background demo patrol & firing on title screen
                                st <= S_PLAYER;
                            end
                        end else if (mode == MODE_OVER || mode == MODE_WIN) begin
                            scroll_y <= scroll_y + 8'd1;
                            // Dedicated RESTART button (on-screen touch button or KEY3)!
                            if (restart_edge && lock_cd == 0) begin
                                start_new_run();
                                st <= S_IDLE;
                            end
                        end else if (mode == MODE_PAUSE) begin
                            if ((pause_edge || start_edge) && lock_cd == 0) begin
                                mode    <= MODE_PLAY;
                                lock_cd <= 5'd10;
                            end
                        end else begin // MODE_PLAY
                            if (pause_edge && lock_cd == 0) begin
                                mode    <= MODE_PAUSE;
                                lock_cd <= 5'd10;
                            end else begin
                                scroll_y <= scroll_y + 8'd2;
                                st       <= S_PLAYER;
                            end
                        end
                    end
                end

                // Step 1: Move player & decay VFX timers
                S_PLAYER: begin
                    if (dmg_flash != 0)  dmg_flash  <= dmg_flash - 4'd1;
                    if (buff_flash != 0) buff_flash <= buff_flash - 4'd1;
                    if (arc_timer != 0)  arc_timer  <= arc_timer - 3'd1;
                    if (muzzle_fx != 0)  muzzle_fx  <= muzzle_fx - 2'd1;

                    if (mode == MODE_TITLE) begin
                        // Auto-patrol demo on title screen
                        if (!demo_dir) begin
                            if (player_x >= 9'd196) demo_dir <= 1'b1;
                            else player_x <= player_x + 9'd1;
                        end else begin
                            if (player_x <= 9'd76) demo_dir <= 1'b0;
                            else player_x <= player_x - 9'd1;
                        end
                    end else begin
                        if (touch_steer) begin
                            // Direct silky-smooth touchscreen finger tracking (up to 6 px/frame!)
                            if (player_x + 9'd6 <= touch_x)      player_x <= player_x + 9'd6;
                            else if (player_x >= touch_x + 9'd6) player_x <= player_x - 9'd6;
                            else                                 player_x <= touch_x;
                        end else if (move_l && !move_r) begin
                            if (player_x > PLAYER_MIN + 9'd3) player_x <= player_x - 9'd3;
                            else player_x <= PLAYER_MIN;
                        end else if (move_r && !move_l) begin
                            if (player_x + 9'd3 < PLAYER_MAX) player_x <= player_x + 9'd3;
                            else player_x <= PLAYER_MAX;
                        end
                    end

                    if (fire_cd > 0) begin
                        fire_cd <= fire_cd - 5'd1;
                        bi      <= 4'd0;
                        st      <= S_BULLETS;
                    end else begin
                        fire_cd   <= (mode == MODE_TITLE) ? 5'd14 : fire_period(power, rapid_lvl);
                        muzzle_fx <= 2'd3;
                        fi        <= 3'd0;
                        st        <= S_FIRE;
                    end
                end

                // Step 2: Spawn volley bullets (1..4 clocks)
                S_FIRE: begin
                    if (fi < volley_count(power)) begin
                        if (has_free_b) begin
                            cand_x = $signed({1'b0, player_x}) + volley_dx(power, fi[1:0]);
                            b_act[free_b]   <= 1'b1;
                            b_hyper[free_b] <= (power >= 3'd5);
                            b_x[free_b]     <= cand_x;
                            b_y[free_b]     <= PLAYER_Y - 9'd18 - ((fi[0]) ? 9'd3 : 9'd0);
                        end
                        fi <= fi + 3'd1;
                    end else begin
                        bi <= 4'd0;
                        st <= S_BULLETS;
                    end
                end

                // Step 3: Advance all 16 bullets upward
                S_BULLETS: begin
                    if (b_act[bi]) begin
                        if (b_y[bi] <= HUD_TOP_H + 9'd10)
                            b_act[bi] <= 1'b0;
                        else
                            b_y[bi] <= b_y[bi] - 9'd7;
                    end
                    if (bi == 4'd15) begin
                        bi <= 4'd0;
                        gi <= 2'd0;
                        st <= (mode == MODE_TITLE) ? S_IDLE : S_BGATE;
                    end else begin
                        bi <= bi + 4'd1;
                    end
                end

                // Step 4: Check bullets vs shootable gates (16 x 2 = 32 clocks)
                S_BGATE: begin
                    if (hit_bg) begin
                        b_act[bi]   <= 1'b0;
                        g_flash[gi] <= 2'd3;
                        if (g_hits[gi] >= 2'd1) begin
                            g_hits[gi] <= 2'd0;
                            if (g_val[gi] == 5'h1F) // -1 -> skip 0, flip straight to +1!
                                g_val[gi] <= 5'd1;
                            else if (g_val[gi][4] || g_val[gi][3:0] < 4'd5)
                                g_val[gi] <= g_val[gi] + 5'd1;
                        end else begin
                            g_hits[gi] <= g_hits[gi] + 2'd1;
                        end
                    end
                    if (gi == 2'd1) begin
                        gi <= 2'd0;
                        if (bi == 4'd15) begin
                            bi <= 4'd0;
                            ei <= 4'd0;
                            st <= S_BENEMY;
                        end else begin
                            bi <= bi + 4'd1;
                        end
                    end else begin
                        gi <= 2'd1;
                    end
                end

                // Step 5: Check bullets vs enemies (16 x 12 = 192 clocks)
                S_BENEMY: begin
                    if (hit_be) begin
                        b_act[bi]   <= 1'b0;
                        e_flash[ei] <= 2'd3;
                        if (e_hp[ei] <= bullet_dmg(power)) begin
                            // Enemy destroyed!
                            e_act[ei] <= 1'b0;
                            spawn_fx(e_x[ei], e_y[ei]);
                            if (e_kind[ei] == EK_BOSS) begin
                                boss_active <= 1'b0;
                                boss_hp_cur <= 8'd0;
                                score_bcd   <= bcd_add(score_bcd, 7'd50);
                                buff_flash  <= 4'd12;
                                if (base_hp < 3'd5) base_hp <= base_hp + 3'd1;
                                if (wave >= 4'd5) begin
                                    mode    <= MODE_WIN;
                                    lock_cd <= 5'd24;
                                end else begin
                                    wave       <= wave + 4'd1;
                                    wave_kills <= 6'd0;
                                    wave_quota <= wave_quota + 6'd6;
                                    spawn_cd   <= 7'd45;
                                    gate_cd    <= 9'd60;
                                end
                            end else begin
                                score_bcd <= bcd_add(score_bcd, (e_kind[ei] == EK_HEAVY) ? 7'd5 : 7'd2);
                                if (wave_kills < wave_quota)
                                    wave_kills <= wave_kills + 6'd1;
                            end
                        end else begin
                            next_hp = e_hp[ei] - bullet_dmg(power);
                            e_hp[ei] <= next_hp;
                            if (e_kind[ei] == EK_BOSS) boss_hp_cur <= next_hp;
                        end

                        // Electric Arc Chain Lightning when power >= 4!
                        if (power >= 3'd4 && arc_timer == 3'd0) begin
                            arc_timer <= 3'd5;
                            arc_x0    <= player_x;
                            arc_y0    <= PLAYER_Y - 9'd10;
                            if (has_chain_e) begin
                                arc_x1 <= e_x[chain_e];
                                arc_y1 <= e_y[chain_e];
                                e_flash[chain_e] <= 2'd3;
                                if (e_hp[chain_e] > 8'd2) begin
                                    e_hp[chain_e] <= e_hp[chain_e] - 8'd2;
                                    if (e_kind[chain_e] == EK_BOSS)
                                        boss_hp_cur <= e_hp[chain_e] - 8'd2;
                                end
                            end else begin
                                arc_x1 <= e_x[ei];
                                arc_y1 <= e_y[ei];
                            end
                        end
                    end

                    if (ei == 4'd11) begin
                        ei <= 4'd0;
                        if (bi == 4'd15) begin
                            bi <= 4'd0;
                            st <= S_ENEMIES;
                        end else begin
                            bi <= bi + 4'd1;
                        end
                    end else begin
                        ei <= ei + 4'd1;
                    end
                end

                // Step 6: Advance all 12 enemies & check defense line / player breach
                S_ENEMIES: begin
                    if (e_flash[ei] != 0) e_flash[ei] <= e_flash[ei] - 2'd1;
                    if (e_act[ei]) begin
                        // Vertical movement speed per enemy kind
                        case (e_kind[ei])
                            EK_SWARM: begin
                                if (anim_tick[0] || wave >= 4'd3)
                                    e_y[ei] <= e_y[ei] + 9'd1;
                            end
                            EK_HEAVY: begin
                                if (anim_tick[1:0] == 2'd0)
                                    e_y[ei] <= e_y[ei] + 9'd1;
                            end
                            EK_WASP: begin
                                e_y[ei] <= e_y[ei] + 9'd1;
                                if (anim_tick[0]) begin
                                    if (!e_dir[ei]) begin
                                        if (e_x[ei] >= 9'd226) e_dir[ei] <= 1'b1;
                                        else e_x[ei] <= e_x[ei] + 9'd2;
                                    end else begin
                                        if (e_x[ei] <= 9'd46) e_dir[ei] <= 1'b0;
                                        else e_x[ei] <= e_x[ei] - 9'd2;
                                    end
                                end
                            end
                            EK_BOSS: begin
                                if (anim_tick[2:0] == 3'd0 && e_y[ei] < DEF_LINE_Y - 9'd40)
                                    e_y[ei] <= e_y[ei] + 9'd1;
                                if (anim_tick[0]) begin
                                    if (!e_dir[ei]) begin
                                        if (e_x[ei] >= 9'd206) e_dir[ei] <= 1'b1;
                                        else e_x[ei] <= e_x[ei] + 9'd1;
                                    end else begin
                                        if (e_x[ei] <= 9'd66) e_dir[ei] <= 1'b0;
                                        else e_x[ei] <= e_x[ei] - 9'd1;
                                    end
                                end
                            end
                        endcase

                        // Breach check: hit defense line or player squad
                        if ((e_kind[ei] != EK_BOSS && e_y[ei] >= DEF_LINE_Y - 9'd10) ||
                            (e_kind[ei] != EK_BOSS && e_y[ei] >= PLAYER_Y - 9'd14 && e_y[ei] <= PLAYER_Y + 9'd14 &&
                             ((e_x[ei] >= player_x ? (e_x[ei] - player_x) : (player_x - e_x[ei])) <= 9'd18))) begin
                            e_act[ei] <= 1'b0;
                            spawn_fx(e_x[ei], e_y[ei]);
                            dmg_flash <= 4'd10;
                            if (base_hp <= 3'd1) begin
                                base_hp <= 3'd0;
                                mode    <= MODE_OVER;
                                lock_cd <= 5'd24;
                            end else begin
                                base_hp <= base_hp - 3'd1;
                            end
                        end else if (e_kind[ei] == EK_BOSS && e_y[ei] >= DEF_LINE_Y - 9'd42) begin
                            // Boss slams defense line, rebounds slightly upward
                            e_y[ei]   <= 9'd110;
                            dmg_flash <= 4'd12;
                            spawn_fx(e_x[ei], DEF_LINE_Y - 9'd16);
                            if (base_hp <= 3'd2) begin
                                base_hp <= 3'd0;
                                mode    <= MODE_OVER;
                                lock_cd <= 5'd24;
                            end else begin
                                base_hp <= base_hp - 3'd2;
                            end
                        end
                    end

                    if (ei == 4'd11) begin
                        ei <= 4'd0;
                        gi <= 2'd0;
                        st <= S_GATES;
                    end else begin
                        ei <= ei + 4'd1;
                    end
                end

                // Step 7: Advance upgrade gates & check player pickup
                S_GATES: begin
                    if (g_flash[gi] != 0) g_flash[gi] <= g_flash[gi] - 2'd1;
                    if (g_act[gi]) begin
                        if (g_y[gi] >= DEF_LINE_Y) begin
                            g_act[gi] <= 1'b0;
                        end else begin
                            g_y[gi] <= g_y[gi] + 9'd1;
                            // Player enters gate?
                            if (g_y[gi] + 9'd10 >= PLAYER_Y - 9'd8 && g_y[gi] <= PLAYER_Y + 9'd12 &&
                                ((player_x >= g_x[gi]) ? (player_x - g_x[gi]) : (g_x[gi] - player_x)) <= 9'd46) begin
                                // Apply gate effect and clear BOTH gates (choose-one-lane mechanic!)
                                g_act <= 2'b00;
                                case (g_kind[gi])
                                    GK_ADD: begin
                                        if (!g_val[gi][4]) begin
                                            buff_flash <= 4'd10;
                                            if ({1'b0, power} + g_val[gi][3:0] >= 4'd6)
                                                power <= 3'd6;
                                            else
                                                power <= power + g_val[gi][2:0];
                                        end else begin
                                            dmg_flash <= 4'd8;
                                            if ({1'b0, power} <= (4'd0 - g_val[gi][3:0]))
                                                power <= 3'd1;
                                            else
                                                power <= power - (3'd0 - g_val[gi][2:0]);
                                        end
                                    end
                                    GK_MUL2: begin
                                        buff_flash <= 4'd12;
                                        power <= (power >= 3'd3) ? 3'd6 : {power[1:0], 1'b0};
                                    end
                                    GK_SPD: begin
                                        buff_flash <= 4'd10;
                                        if (rapid_lvl < 2'd3) rapid_lvl <= rapid_lvl + 2'd1;
                                        else score_bcd <= bcd_add(score_bcd, 7'd10);
                                    end
                                    GK_HP: begin
                                        buff_flash <= 4'd10;
                                        if (base_hp < 3'd5) base_hp <= base_hp + 3'd1;
                                        else score_bcd <= bcd_add(score_bcd, 7'd10);
                                    end
                                endcase
                            end
                        end
                    end
                    if (gi == 2'd1) begin
                        gi <= 2'd0;
                        st <= S_SPAWN;
                    end else begin
                        gi <= 2'd1;
                    end
                end

                // Step 8: Spawn waves, Bosses, and Paired Upgrade Gates
                S_SPAWN: begin
                    // Enemy / Boss spawning
                    if (!boss_active && wave_kills >= wave_quota) begin
                        if (has_free_e) begin
                            boss_active       <= 1'b1;
                            e_act[free_e]     <= 1'b1;
                            e_kind[free_e]    <= EK_BOSS;
                            e_x[free_e]       <= 9'd136;
                            e_y[free_e]       <= 9'd66;
                            e_dir[free_e]     <= lfsr[0];
                            e_flash[free_e]   <= 2'd0;
                            boss_hp_max       <= 8'd40 + ({wave, 4'd0}) + ({1'b0, wave, 3'd0});
                            boss_hp_cur       <= 8'd40 + ({wave, 4'd0}) + ({1'b0, wave, 3'd0});
                            e_hp[free_e]      <= 8'd40 + ({wave, 4'd0}) + ({1'b0, wave, 3'd0});
                            spawn_cd          <= 7'd75;
                        end
                    end else if (spawn_cd > 0) begin
                        spawn_cd <= spawn_cd - 7'd1;
                    end else if (has_free_e) begin
                        // Pick lane (Left=64, Mid=136, Right=208) + jitter
                        spawn_lane = (lfsr[1:0] == 2'd3) ? 2'd1 : lfsr[1:0];
                        if (boss_active) begin
                            spawn_kind = EK_SWARM;
                            spawn_hp   = 8'd4 + {4'd0, wave};
                            spawn_cd   <= 7'd65;
                        end else begin
                            if (lfsr[5:3] == 3'd0 && wave >= 4'd2) begin
                                spawn_kind = EK_WASP;
                                spawn_hp   = 8'd5 + {3'd0, wave, 1'b0};
                            end else if (lfsr[5:3] == 3'd1) begin
                                spawn_kind = EK_HEAVY;
                                spawn_hp   = 8'd10 + {2'd0, wave, 2'd0};
                            end else begin
                                spawn_kind = EK_SWARM;
                                spawn_hp   = 8'd3 + {4'd0, wave};
                            end
                            spawn_cd <= (wave >= 4'd4) ? 7'd24 :
                                        (wave >= 4'd2) ? 7'd30 : 7'd36;
                        end
                        e_act[free_e]   <= 1'b1;
                        e_kind[free_e]  <= spawn_kind;
                        e_x[free_e]     <= (spawn_lane == 2'd0 ? 9'd64 :
                                            spawn_lane == 2'd1 ? 9'd136 : 9'd208)
                                           + {6'd0, lfsr[8:6]} - 9'd4;
                        e_y[free_e]     <= 9'd52;
                        e_hp[free_e]    <= spawn_hp;
                        e_dir[free_e]   <= lfsr[9];
                        e_flash[free_e] <= 2'd0;
                    end

                    // Paired Upgrade Gate spawning (iconic L vs R gate!)
                    if (g_act == 2'b00 && !boss_active) begin
                        if (gate_cd > 0) begin
                            gate_cd <= gate_cd - 9'd1;
                        end else begin
                            gate_cd   <= 9'd260;
                            g_act     <= 2'b11;
                            g_x[0]    <= 9'd82;
                            g_x[1]    <= 9'd190;
                            g_y[0]    <= 9'd52;
                            g_y[1]    <= 9'd52;
                            g_flash[0]<= 2'd0;
                            g_flash[1]<= 2'd0;
                            g_hits[0] <= 2'd0;
                            g_hits[1] <= 2'd0;

                            // Randomize contrasting left & right gates
                            if (lfsr[10]) begin
                                // Left: Shootable Crimson Gate (-2 -> shoot to flip positive!)
                                // Right: Helpful Buff Gate (+1 / SPD / HP / x2)
                                g_kind[0] <= GK_ADD;
                                g_val[0]  <= -5'sd2;
                                case (lfsr[12:11])
                                    2'd0: begin g_kind[1] <= GK_ADD;  g_val[1] <= 5'sd1; end
                                    2'd1: begin g_kind[1] <= GK_SPD;  g_val[1] <= 5'sd1; end
                                    2'd2: begin g_kind[1] <= (base_hp < 3'd5) ? GK_HP : GK_ADD; g_val[1] <= 5'sd1; end
                                    default: begin g_kind[1] <= (power <= 3'd3) ? GK_MUL2 : GK_SPD; g_val[1] <= 5'sd2; end
                                endcase
                            end else begin
                                // Left: Helpful Buff Gate, Right: Shootable Crimson Gate (-1 or -2)
                                case (lfsr[12:11])
                                    2'd0: begin g_kind[0] <= GK_ADD;  g_val[0] <= 5'sd1; end
                                    2'd1: begin g_kind[0] <= GK_SPD;  g_val[0] <= 5'sd1; end
                                    2'd2: begin g_kind[0] <= (base_hp < 3'd5) ? GK_HP : GK_MUL2; g_val[0] <= 5'sd2; end
                                    default: begin g_kind[0] <= GK_ADD; g_val[0] <= 5'sd2; end
                                endcase
                                g_kind[1] <= GK_ADD;
                                g_val[1]  <= -5'sd1;
                            end
                        end
                    end

                    st <= S_CLEANUP;
                end

                // Step 9: Decay explosions
                S_CLEANUP: begin
                    for (int k = 0; k < 4; k = k + 1) begin
                        if (fx_act[k]) begin
                            if (fx_age[k] <= 4'd1) fx_act[k] <= 1'b0;
                            else fx_age[k] <= fx_age[k] - 4'd1;
                        end
                    end
                    st <= S_IDLE;
                end

                default: st <= S_IDLE;
            endcase
        end
    end
endmodule
