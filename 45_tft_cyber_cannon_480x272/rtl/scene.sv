// Cyberpunk portrait 272x480 display renderer for CYBER CANNON.
// Strictly 3-clock pipeline matching tft_ctrl.v prefetch:
//   Cycle 0 (comb): coordinate map + priority address & procedural geometry
//   Cycle 1 (reg) : M9K ROM reads (sprites, font8, banners) + control pipeline
//   Cycle 2 (reg) : priority composite + 16-color RGB565 palette lookup
//   Cycle 3 (reg) : pix_data output
module scene(
    input  wire        clk,
    input  wire [9:0]  pix_x,
    input  wire [9:0]  pix_y,

    // Game state
    input  wire [2:0]  mode,
    input  wire [3:0]  wave,
    input  wire [2:0]  base_hp,
    input  wire [2:0]  power,
    input  wire [1:0]  rapid_lvl,
    input  wire [15:0] score_bcd,
    input  wire [5:0]  wave_kills,
    input  wire [5:0]  wave_quota,
    input  wire        boss_active,
    input  wire [7:0]  boss_hp_max,
    input  wire [7:0]  boss_hp_cur,
    input  wire [8:0]  player_x,
    input  wire [7:0]  scroll_y,
    input  wire [7:0]  anim_tick,
    input  wire [3:0]  dmg_flash,
    input  wire [3:0]  buff_flash,
    input  wire [1:0]  muzzle_fx,

    // Touch indicator & on-screen button feedback
    input  wire        left_act,
    input  wire        right_act,
    input  wire        touch_steer,
    input  wire [8:0]  touch_x,
    input  wire        btn_pressed,

    // Electric arc VFX
    input  wire [2:0]  arc_timer,
    input  wire [8:0]  arc_x0, arc_y0,
    input  wire [8:0]  arc_x1, arc_y1,

    // Entities
    input  wire [15:0] b_act,
    input  wire [15:0] b_hyper,
    input  wire [15:0][8:0] b_x,
    input  wire [15:0][8:0] b_y,

    input  wire [11:0] e_act,
    input  wire [11:0][1:0] e_kind,
    input  wire [11:0][8:0] e_x,
    input  wire [11:0][8:0] e_y,
    input  wire [11:0][7:0] e_hp,
    input  wire [11:0][1:0] e_flash,

    input  wire [1:0]  g_act,
    input  wire [1:0][1:0] g_kind,
    input  wire [1:0][8:0] g_x,
    input  wire [1:0][8:0] g_y,
    input  wire signed [1:0][4:0] g_val,
    input  wire [1:0][1:0] g_flash,

    input  wire [3:0]  fx_act,
    input  wire [3:0][8:0] fx_x,
    input  wire [3:0][8:0] fx_y,
    input  wire [3:0][3:0] fx_age,

    output reg  [15:0] pix_data
);
`include "cyber_defs.svh"

    // On-chip M9K ROMs
    (* ramstyle = "M9K" *) reg [3:0]  sprites [0:8191];  // 32 tiles x 16x16 x 4b
    (* ramstyle = "M9K" *) reg [7:0]  font8   [0:511];   // 64 glyphs x 8 rows x 8b
    (* ramstyle = "M9K" *) reg [1:0]  banners [0:65535]; // 4 banners x 256x64 x 2b
    reg [15:0] palette [0:15];

    initial begin
        $readmemh("sprites.mem", sprites);
        $readmemh("font8.mem",   font8);
        $readmemb("banners.mem", banners);
        $readmemh("palette.mem", palette);
    end

    // Portrait 272x480 coordinate mapping (CCW 90 deg, matching 34/36/42 projects)
    wire [8:0] u = pix_y[8:0];            // 0..271 left -> right
    wire [8:0] v = 9'd479 - pix_x[8:0];   // 0..479 top  -> bottom

    // Scrolling bridge coordinate
    wire [8:0] sv = v - {1'b0, scroll_y};

    // Wave / Boss progress bar fill width (0..180 px)
    // Computed cleanly via shift-approx (no divider needed!)
    wire [8:0] wk_x6 = {1'b0, wave_kills, 2'd0} + {2'd0, wave_kills, 1'b0};
    wire [7:0] bar_fill = boss_active
        ? ((boss_hp_cur >= boss_hp_max) ? 8'd180 :
           (boss_hp_max > 8'd120) ? (boss_hp_cur) :
           (boss_hp_max > 8'd80)  ? (boss_hp_cur + (boss_hp_cur >> 1)) :
                                    ({boss_hp_cur[6:0], 1'b0} + (boss_hp_cur >> 1)))
        : (wave_kills >= wave_quota) ? 8'd180 :
          (wk_x6 > 9'd180 ? 8'd180 : wk_x6[7:0]);
    wire [7:0] bar_clamped = (bar_fill > 8'd180) ? 8'd180 : bar_fill;

    // ------------------------------------------------------------------------
    // Pre-stage (Cycle 0 Combinational)
    // ------------------------------------------------------------------------
    reg [3:0]  bg_col;
    reg        beam_hit;
    reg [3:0]  beam_col;

    reg        spr_req;
    reg [12:0] spr_addr;
    reg        spr_flash;

    reg        txt_req;
    reg [5:0]  txt_char;
    reg [2:0]  txt_row;
    reg [2:0]  txt_col_x;
    reg [3:0]  txt_color;

    reg        ban_req;
    reg [3:0]  ban_accent;

    // Helper: wingman formation offsets around the 32x32 Commander Turret (indices 1..5)
    function automatic [8:0] wing_x(input [8:0] px, input [2:0] idx);
        case (idx)
            3'd1: wing_x = px - 9'd24;
            3'd2: wing_x = px + 9'd24;
            3'd3: wing_x = px - 9'd36;
            3'd4: wing_x = px + 9'd36;
            default: wing_x = px;
        endcase
    endfunction

    function automatic [8:0] wing_y(input [2:0] idx);
        case (idx)
            3'd1, 3'd2: wing_y = PLAYER_Y + 9'd7;
            3'd3, 3'd4: wing_y = PLAYER_Y + 9'd18;
            default:    wing_y = PLAYER_Y + 9'd22;
        endcase
    endfunction

    // Helper: ASCII uppercase/symbol -> font8 char index (0..47)
    // 0:spc, 1..10:0..9, 11..36:A..Z, 37:+, 38:-, 39:x, 40:/, 41::, 42:<, 43:>, 44:!
    function automatic [5:0] fch(input [7:0] c);
        if (c >= "0" && c <= "9")      fch = 6'd1  + (c - "0");
        else if (c >= "A" && c <= "Z") fch = 6'd11 + (c - "A");
        else case (c)
            "+": fch = 6'd37;
            "-": fch = 6'd38;
            "x": fch = 6'd39;
            "/": fch = 6'd40;
            ":": fch = 6'd41;
            "<": fch = 6'd42;
            ">": fch = 6'd43;
            "!": fch = 6'd44;
            "%": fch = 6'd45;
            "[": fch = 6'd46;
            "]": fch = 6'd47;
            default: fch = 6'd0;
        endcase
    endfunction

    // Decimal tens & ones for Boss HP (0..199)
    wire [3:0] bhp_h = (boss_hp_cur >= 8'd100) ? 4'd1 : 4'd0;
    wire [7:0] bhp_rem = (boss_hp_cur >= 8'd100) ? (boss_hp_cur - 8'd100) : boss_hp_cur;
    wire [3:0] bhp_t = (bhp_rem >= 8'd90) ? 4'd9 :
                       (bhp_rem >= 8'd80) ? 4'd8 :
                       (bhp_rem >= 8'd70) ? 4'd7 :
                       (bhp_rem >= 8'd60) ? 4'd6 :
                       (bhp_rem >= 8'd50) ? 4'd5 :
                       (bhp_rem >= 8'd40) ? 4'd4 :
                       (bhp_rem >= 8'd30) ? 4'd3 :
                       (bhp_rem >= 8'd20) ? 4'd2 :
                       (bhp_rem >= 8'd10) ? 4'd1 : 4'd0;
    wire [7:0] bhp_t10 = {1'b0, bhp_t, 3'd0} + {3'd0, bhp_t, 1'b0};
    wire [3:0] bhp_o = bhp_rem - bhp_t10;

    // Electric arc line check (interpolated midpoint + jagged lightning offset)
    wire [8:0] arc_ymin = (arc_y0 < arc_y1) ? arc_y0 : arc_y1;
    wire [8:0] arc_ymax = (arc_y0 < arc_y1) ? arc_y1 : arc_y0;
    wire [8:0] arc_midx = ({1'b0, arc_x0} + {1'b0, arc_x1}) >> 1;
    wire [8:0] arc_midy = ({1'b0, arc_y0} + {1'b0, arc_y1}) >> 1;
    wire [8:0] arc_q1x  = ({1'b0, arc_x0} + {1'b0, arc_midx}) >> 1;
    wire [8:0] arc_q3x  = ({1'b0, arc_midx} + {1'b0, arc_x1}) >> 1;
    wire [8:0] arc_base_x = (v > arc_midy)
        ? ((v > (({1'b0, arc_midy} + {1'b0, arc_ymax}) >> 1)) ? arc_x0 : arc_q1x)
        : ((v > (({1'b0, arc_ymin} + {1'b0, arc_midy}) >> 1)) ? arc_q3x : arc_x1);
    wire [2:0] arc_jig = (v[4:2] ^ anim_tick[2:0] ^ v[2:0]);
    wire [8:0] arc_cx  = arc_base_x + {6'd0, arc_jig} - 9'd4;
    wire [8:0] arc_dx  = (u >= arc_cx) ? (u - arc_cx) : (arc_cx - u);

    // Combinational pixel solver
    integer k;
    reg [8:0] dx, dy;
    reg [4:0] tile_id;
    reg [3:0] tx, ty;
    reg [3:0] rail_col;
    reg [8:0] side_d;
    reg [7:0] g_lx, g_ly;
    reg [3:0] g_mag;
    reg [4:0] hp_bar_w;
    reg [2:0] hp_cell;
    reg [8:0] cell_x;
    reg [3:0] char_idx;
    reg [8:0] text_rel_x;

    always @* begin
        // Default values
        bg_col    = 4'd1;
        beam_hit  = 1'b0;
        beam_col  = 4'd7;
        spr_req   = 1'b0;
        spr_addr  = 13'd0;
        spr_flash = 1'b0;
        txt_req   = 1'b0;
        txt_char  = 6'd0;
        txt_row   = 3'd0;
        txt_col_x = 3'd0;
        txt_color = 4'd6;
        ban_req   = 1'b0;
        ban_accent= 4'd7;

        rail_col = (dmg_flash > 4'd0)  ? 4'd10 :
                   (buff_flash > 4'd0) ? 4'd9  :
                   boss_active         ? (anim_tick[3] ? 4'd10 : 4'd15) : 4'd7;

        // ====================================================================
        // 1. Background: Top HUD, Bottom Touch Bar, Side Conduits, Cyber Bridge
        // ====================================================================
        if (v < HUD_TOP_H) begin
            bg_col = 4'd1;
            if (v == 9'd0 || v == 9'd38) bg_col = 4'd3;
            else if (v == 9'd39)         bg_col = rail_col;
            else if (v >= 9'd24 && v < 9'd34 && u >= 9'd12 && u < 9'd196) begin
                // Wave progress / Boss HP bar
                if (v == 9'd24 || v == 9'd33 || u == 9'd12 || u == 9'd195)
                    bg_col = boss_active ? 4'd10 : 4'd4;
                else if ((u - 9'd14) < {1'b0, bar_clamped}) begin
                    if (boss_active)
                        bg_col = (u[2] ^ v[1]) ? 4'd10 : 4'd13;
                    else
                        bg_col = (u < 9'd110) ? 4'd7 : 4'd9;
                end else begin
                    bg_col = 4'd0;
                end
            end
        end else if (v >= HUD_BOT_Y) begin
            bg_col = 4'd1;
            if (v == HUD_BOT_Y)          bg_col = rail_col;
            else if (v == HUD_BOT_Y + 1) bg_col = 4'd3;

            // Left direction indicator pill [u: 8..71, v: 454..473]
            if (u >= 9'd8 && u < 9'd72 && v >= 9'd454 && v < 9'd474) begin
                if (u == 9'd8 || u == 9'd71 || v == 9'd454 || v == 9'd473)
                    bg_col = left_act ? 4'd6 : 4'd7;
                else
                    bg_col = left_act ? 4'd7 : 4'd2;
            end
            // Right direction indicator pill [u: 200..263, v: 454..473]
            else if (u >= 9'd200 && u < 9'd264 && v >= 9'd454 && v < 9'd474) begin
                if (u == 9'd200 || u == 9'd263 || v == 9'd454 || v == 9'd473)
                    bg_col = right_act ? 4'd6 : 4'd7;
                else
                    bg_col = right_act ? 4'd7 : 4'd2;
            end
            // Center Base Armor / Shield 5-cell gauge [u: 84..187, v: 456..471]
            else if (u >= 9'd84 && u < 9'd188 && v >= 9'd456 && v < 9'd472) begin
                cell_x = u - 9'd84;
                // 5 cells of width 20 (17px filled + 3px gap)
                if (cell_x < 9'd20)      begin hp_cell = 3'd0; dx = cell_x; end
                else if (cell_x < 9'd40) begin hp_cell = 3'd1; dx = cell_x - 9'd20; end
                else if (cell_x < 9'd60) begin hp_cell = 3'd2; dx = cell_x - 9'd40; end
                else if (cell_x < 9'd80) begin hp_cell = 3'd3; dx = cell_x - 9'd60; end
                else                     begin hp_cell = 3'd4; dx = cell_x - 9'd80; end

                if (dx < 9'd17) begin
                    if (v == 9'd456 || v == 9'd471 || dx == 9'd0 || dx == 9'd16)
                        bg_col = 4'd4;
                    else if ({1'b0, hp_cell} < {1'b0, base_hp})
                        bg_col = (base_hp >= 3'd3) ? 4'd9 :
                                 (base_hp == 3'd2) ? 4'd13 :
                                 (anim_tick[3] ? 4'd10 : 4'd14);
                    else
                        bg_col = 4'd0;
                end
            end
        end else if (u < BRIDGE_L || u >= BRIDGE_R) begin
            // Side sci-fi abyss + scrolling diagonal energy conduits + glowing neon guardrails
            bg_col = 4'd0;
            side_d = (u < BRIDGE_L) ? (BRIDGE_L - u) : (u - BRIDGE_R + 9'd1);
            if (side_d <= 9'd2)
                bg_col = rail_col;
            else if (side_d <= 9'd4)
                bg_col = 4'd3;
            else if (side_d == 9'd12 || side_d == 9'd13)
                bg_col = (sv[4:0] < 5'd12) ? 4'd15 : 4'd2;
            else begin
                // Diagonal scrolling tech chevrons
                if (((sv[4:0] + side_d[4:0]) & 5'd15) < 5'd3)
                    bg_col = (side_d < 9'd12) ? 4'd8 : 4'd2;
            end
        end else begin
            // Main Playable 3-Lane Sci-Fi Bridge Deck
            bg_col = 4'd1;
            // Subtle perspective deck grid ribs
            if (sv[4:0] == 5'd0)
                bg_col = 4'd2;
            // 3-lane vertical dashed dividers (at u = 99..100 and 171..172)
            if ((u == 9'd99 || u == 9'd100 || u == 9'd171 || u == 9'd172) && sv[4:0] < 5'd16)
                bg_col = 4'd3;
            // Outer bridge highlight strip
            if (u == BRIDGE_L || u == BRIDGE_R - 9'd1)
                bg_col = 4'd8;
            // Scrolling center-lane forward chevron markers
            if (u >= 9'd128 && u <= 9'd144) begin
                dx = (u >= 9'd136) ? (u - 9'd136) : (9'd136 - u);
                if (((sv[5:0] + {3'd0, dx[2:0]}) & 6'd63) == 6'd8)
                    bg_col = 4'd2;
            end
            // Defense perimeter laser line near bottom (v = 427..428)
            if (v == DEF_LINE_Y || v == DEF_LINE_Y + 9'd1) begin
                bg_col = ((u[3:0] < 4'd10) ^ anim_tick[3]) ? 4'd10 : 4'd12;
            end
            // Live cyan finger-target marker sliding along defense rail while dragging on touchscreen!
            if (mode == MODE_PLAY && touch_steer && v >= DEF_LINE_Y - 9'd3 && v <= DEF_LINE_Y + 9'd4) begin
                dx = (u >= touch_x) ? (u - touch_x) : (touch_x - u);
                if (dx <= 9'd5)
                    bg_col = (dx <= 9'd2) ? 4'd6 : 4'd7;
            end
        end

        // ====================================================================
        // 1b. Dedicated On-Screen Action Button ([ START ] / [ RESUME ] / [ RESTART ])
        //     Centered below modal banner: u = 62..209 (148px), v = 256..299 (44px)
        // ====================================================================
        if (mode != MODE_PLAY && u >= 9'd62 && u < 9'd210 && v >= 9'd256 && v < 9'd300) begin
            dx = u - 9'd62;
            dy = v - 9'd256;
            // Chamfered cyber button corners (6px diagonal cut at TL and BR)
            if (!((dx + dy) < 9'd6 || ((9'd147 - dx) + (9'd43 - dy)) < 9'd6)) begin
                if (dx < 9'd3 || dx >= 9'd145 || dy < 9'd3 || dy >= 9'd41 ||
                    (dx + dy) < 9'd9 || ((9'd147 - dx) + (9'd43 - dy)) < 9'd9)
                    bg_col = btn_pressed ? 4'd6 :
                             (mode == MODE_OVER) ? 4'd9 :
                             (mode == MODE_WIN)  ? 4'd13 : 4'd7;
                else
                    bg_col = btn_pressed ? ((mode == MODE_OVER) ? 4'd9 : 4'd7) : 4'd2;
            end
        end

        // ====================================================================
        // 2. Upgrade Gates Holographic Barriers (2 slots)
        // ====================================================================
        for (k = 0; k < MAX_GATES; k = k + 1) begin
            if (g_act[k] && v >= HUD_TOP_H && v < HUD_BOT_Y) begin
                dx = u + 9'd44 - g_x[k];
                dy = v + 9'd12 - g_y[k];
                if (dx < 9'd88 && dy < 9'd24) begin
                    if (g_flash[k] != 2'd0) begin
                        bg_col = (dx < 9'd3 || dx >= 9'd85 || dy < 9'd3 || dy >= 9'd21) ? 4'd6 : 4'd7;
                    end else if (g_kind[k] == GK_ADD && g_val[k][4]) begin
                        // Crimson negative shootable gate
                        if (dx < 9'd2 || dx >= 9'd86 || dy < 9'd2 || dy >= 9'd22)
                            bg_col = 4'd10;
                        else if (dy == 9'd2 || dy == 9'd21)
                            bg_col = 4'd11;
                        else if (v[0] ^ u[1])
                            bg_col = 4'd12;
                    end else if (g_kind[k] == GK_MUL2 || g_kind[k] == GK_SPD) begin
                        // Cyber Gold / Cyan premium gate
                        if (dx < 9'd2 || dx >= 9'd86 || dy < 9'd2 || dy >= 9'd22)
                            bg_col = 4'd13;
                        else if (dy == 9'd2 || dy == 9'd21)
                            bg_col = 4'd6;
                        else if (v[0])
                            bg_col = 4'd3;
                    end else begin
                        // Neon Emerald positive gate (+1..+5 or HP+)
                        if (dx < 9'd2 || dx >= 9'd86 || dy < 9'd2 || dy >= 9'd22)
                            bg_col = 4'd9;
                        else if (dy == 9'd2 || dy == 9'd21)
                            bg_col = 4'd6;
                        else if (v[0])
                            bg_col = 4'd8;
                    end
                end
            end
        end

        // Heavy enemy & Boss mini health bars right above their sprites
        for (k = 0; k < MAX_ENEMIES; k = k + 1) begin
            if (e_act[k] && e_kind[k] == EK_HEAVY) begin
                dx = u + 9'd8 - e_x[k];
                dy = v + 9'd12 - e_y[k];
                if (dx < 9'd16 && dy < 9'd3) begin
                    hp_bar_w = (e_hp[k] >= 8'd24) ? 5'd16 : e_hp[k][4:0];
                    bg_col = (dx < {4'd0, hp_bar_w}) ? 4'd14 : 4'd12;
                end
            end
        end

        // ====================================================================
        // 3. Player Tapered Plasma Lances (16 slots) + Electric Arc Lightning
        // ====================================================================
        for (k = 0; k < MAX_BULLETS; k = k + 1) begin
            if (b_act[k] && v >= HUD_TOP_H && v < HUD_BOT_Y) begin
                dx = u + 9'd2 - b_x[k];
                dy = v + 9'd6 - b_y[k];
                if (dx < 9'd4 && dy < 9'd12) begin
                    // Tapered laser lance silhouette: sharp tip & glowing plasma tail
                    if ((dy < 9'd2 && dx >= 9'd1 && dx <= 9'd2) ||
                        (dy >= 9'd2 && dy < 9'd9) ||
                        (dy >= 9'd9 && dx >= 9'd1 && dx <= 9'd2)) begin
                        beam_hit = 1'b1;
                        if (dx >= 9'd1 && dx <= 9'd2 && dy >= 9'd1 && dy <= 9'd8)
                            beam_col = 4'd6; // White-hot plasma core
                        else
                            beam_col = b_hyper[k] ? 4'd13 : 4'd7; // Gold-hyper or Cyan aura
                    end
                end
            end
        end

        // Jagged Electric Arc Lightning Streak!
        if (arc_timer > 3'd0 && v >= arc_ymin && v <= arc_ymax && v >= HUD_TOP_H && v < HUD_BOT_Y) begin
            if (arc_dx <= 9'd1) begin
                beam_hit = 1'b1;
                beam_col = 4'd6; // Pure white lightning core
            end else if (arc_dx <= 9'd3) begin
                beam_hit = 1'b1;
                beam_col = 4'd7; // Electric cyan aura
            end
        end

        // ====================================================================
        // 4. Single-Port Sprite ROM Priority Selector (Lowest -> Highest wins)
        // ====================================================================
        // 4a. Top-left HUD Icon (Lightning=27 or Boss Skull=29 at u=6..21, v=4..19)
        if (u >= 9'd6 && u < 9'd22 && v >= 9'd4 && v < 9'd20) begin
            spr_req   = 1'b1;
            tile_id   = boss_active ? 5'd29 : 5'd27;
            tx        = u[3:0] - 4'd6;
            ty        = v[3:0] - 4'd4;
            spr_addr  = {tile_id, ty, tx};
            spr_flash = 1'b0;
        end

        // 4b. Active Enemies (12 slots, including 2-frame animated 32x32 Boss!)
        for (k = 0; k < MAX_ENEMIES; k = k + 1) begin
            if (e_act[k] && v >= HUD_TOP_H && v < HUD_BOT_Y) begin
                if (e_kind[k] == EK_BOSS) begin
                    dx = u + 9'd16 - e_x[k];
                    dy = v + 9'd16 - e_y[k];
                    if (dx < 9'd32 && dy < 9'd32) begin
                        spr_req   = 1'b1;
                        tile_id   = (anim_tick[3] ? 5'd20 : 5'd16) + {3'd0, dy[4], dx[4]};
                        spr_addr  = {tile_id, dy[3:0], dx[3:0]};
                        spr_flash = (e_flash[k] != 2'd0);
                    end
                end else begin
                    dx = u + 9'd8 - e_x[k];
                    dy = v + 9'd8 - e_y[k];
                    if (dx < 9'd16 && dy < 9'd16) begin
                        spr_req   = 1'b1;
                        case (e_kind[k])
                            EK_SWARM: tile_id = anim_tick[3] ? 5'd11 : 5'd10;
                            EK_HEAVY: tile_id = anim_tick[3] ? 5'd13 : 5'd12;
                            default:  tile_id = anim_tick[2] ? 5'd15 : 5'd14;
                        endcase
                        spr_addr  = {tile_id, dy[3:0], dx[3:0]};
                        spr_flash = (e_flash[k] != 2'd0);
                    end
                end
            end
        end

        // 4c. Player Wingman Drones (16x16 tiles 8..9, flanking formation behind Commander)
        for (k = 5; k >= 1; k = k - 1) begin
            if ({1'b0, k[2:0]} < {1'b0, power}) begin
                dx = u + 9'd8 - wing_x(player_x, k[2:0]);
                dy = v + 9'd8 - wing_y(k[2:0]);
                if (dx < 9'd16 && dy < 9'd16) begin
                    spr_req   = 1'b1;
                    tile_id   = anim_tick[2] ? 5'd9 : 5'd8;
                    spr_addr  = {tile_id, dy[3:0], dx[3:0]};
                    spr_flash = (dmg_flash[1:0] == 2'd3);
                end
            end
        end

        // 4d. Player 32x32 Heavy Cyber Railgun Turret (2-frame animated tiles 0..3 / 4..7!)
        begin
            dx = u + 9'd16 - player_x;
            dy = v + 9'd16 - PLAYER_Y;
            if (dx < 9'd32 && dy < 9'd32) begin
                spr_req   = 1'b1;
                tile_id   = (anim_tick[2] ? 5'd4 : 5'd0) + {3'd0, dy[4], dx[4]};
                spr_addr  = {tile_id, dy[3:0], dx[3:0]};
                spr_flash = (dmg_flash[1:0] == 2'd3);
            end
        end

        // 4e. Twin Railgun Muzzle Flash Flares (Tile 31 cleanly above barrel tips!)
        if (muzzle_fx > 2'd0) begin
            dy = v + 9'd6 - (PLAYER_Y - 9'd21);
            if (dy >= 9'd1 && dy < 9'd10) begin
                dx = u + 9'd8 - (player_x - 9'd6);
                if (dx >= 9'd3 && dx < 9'd12) begin
                    spr_req   = 1'b1;
                    spr_addr  = {5'd31, dy[3:0], dx[3:0]};
                    spr_flash = (power >= 3'd5);
                end
                dx = u + 9'd8 - (player_x + 9'd6);
                if (dx >= 9'd3 && dx < 9'd12) begin
                    spr_req   = 1'b1;
                    spr_addr  = {5'd31, dy[3:0], dx[3:0]};
                    spr_flash = (power >= 3'd5);
                end
            end
        end

        // 4f. Plasma Explosions (Tiles 24..26, topmost sprite layer!)
        for (k = 0; k < MAX_FX; k = k + 1) begin
            if (fx_act[k]) begin
                dx = u + 9'd8 - fx_x[k];
                dy = v + 9'd8 - fx_y[k];
                if (dx < 9'd16 && dy < 9'd16) begin
                    spr_req   = 1'b1;
                    tile_id   = (fx_age[k] > 4'd8) ? 5'd24 :
                                (fx_age[k] > 4'd4) ? 5'd25 : 5'd26;
                    spr_addr  = {tile_id, dy[3:0], dx[3:0]};
                    spr_flash = 1'b0;
                end
            end
        end

        // Modal action button sits above background, sprites, and beams!
        if (mode != MODE_PLAY && u >= 9'd62 && u < 9'd210 && v >= 9'd256 && v < 9'd300) begin
            dx = u - 9'd62;
            dy = v - 9'd256;
            if (!((dx + dy) < 9'd6 || ((9'd147 - dx) + (9'd43 - dy)) < 9'd6)) begin
                beam_hit = 1'b0;
                spr_req  = 1'b0;
            end
        end

        // ====================================================================
        // 5. Single-Port 8x8 Font ROM (Mutually Exclusive Vertical Bands)
        // ====================================================================
        // Band A: Top HUD Header Text (v = 8..15)
        if (v >= 9'd8 && v < 9'd16) begin
            txt_row = v[2:0];
            if (u >= 9'd26 && u < 9'd90) begin
                // "WAVE 1" (8 chars)
                text_rel_x = u - 9'd26;
                char_idx   = text_rel_x[6:3];
                txt_col_x  = text_rel_x[2:0];
                txt_req    = 1'b1;
                txt_color  = boss_active ? 4'd10 : 4'd7;
                case (char_idx)
                    4'd0: txt_char = fch("W");
                    4'd1: txt_char = fch("A");
                    4'd2: txt_char = fch("V");
                    4'd3: txt_char = fch("E");
                    4'd4: txt_char = 6'd0;
                    4'd5: txt_char = 6'd1 + {2'd0, wave};
                    default: txt_char = 6'd0;
                endcase
            end else if (u >= 9'd96 && u < 9'd168) begin
                // Weapon Mode Tag: "PLASMA" / "TWIN  " / "TRIPLE" / "ARC-IV" / "ARC-V " / "HYPER!"
                text_rel_x = u - 9'd96;
                char_idx   = text_rel_x[6:3];
                txt_col_x  = text_rel_x[2:0];
                txt_req    = 1'b1;
                txt_color  = (power >= 3'd5) ? 4'd13 : (power >= 3'd4) ? 4'd9 : 4'd5;
                case (power)
                    3'd1: case (char_idx)
                            4'd0: txt_char = fch("P"); 4'd1: txt_char = fch("L");
                            4'd2: txt_char = fch("A"); 4'd3: txt_char = fch("S");
                            4'd4: txt_char = fch("M"); 4'd5: txt_char = fch("A");
                            default: txt_char = 6'd0;
                          endcase
                    3'd2: case (char_idx)
                            4'd0: txt_char = fch("T"); 4'd1: txt_char = fch("W");
                            4'd2: txt_char = fch("I"); 4'd3: txt_char = fch("N");
                            4'd4: txt_char = fch("x"); 4'd5: txt_char = fch("2");
                            default: txt_char = 6'd0;
                          endcase
                    3'd3: case (char_idx)
                            4'd0: txt_char = fch("T"); 4'd1: txt_char = fch("R");
                            4'd2: txt_char = fch("I"); 4'd3: txt_char = fch("P");
                            4'd4: txt_char = fch("L"); 4'd5: txt_char = fch("E");
                            default: txt_char = 6'd0;
                          endcase
                    3'd4: case (char_idx)
                            4'd0: txt_char = fch("A"); 4'd1: txt_char = fch("R");
                            4'd2: txt_char = fch("C"); 4'd3: txt_char = fch("-");
                            4'd4: txt_char = fch("4");
                            default: txt_char = 6'd0;
                          endcase
                    3'd5: case (char_idx)
                            4'd0: txt_char = fch("A"); 4'd1: txt_char = fch("R");
                            4'd2: txt_char = fch("C"); 4'd3: txt_char = fch("-");
                            4'd4: txt_char = fch("5");
                            default: txt_char = 6'd0;
                          endcase
                    default: case (char_idx)
                            4'd0: txt_char = fch("H"); 4'd1: txt_char = fch("Y");
                            4'd2: txt_char = fch("P"); 4'd3: txt_char = fch("E");
                            4'd4: txt_char = fch("R"); 4'd5: txt_char = fch("!");
                            default: txt_char = 6'd0;
                          endcase
                endcase
            end else if (u >= 9'd194 && u < 9'd266) begin
                // Score: "SC:0000"
                text_rel_x = u - 9'd194;
                char_idx   = text_rel_x[6:3];
                txt_col_x  = text_rel_x[2:0];
                txt_req    = 1'b1;
                txt_color  = 4'd13;
                case (char_idx)
                    4'd0: txt_char = fch("S");
                    4'd1: txt_char = fch("C");
                    4'd2: txt_char = fch(":");
                    4'd3: txt_char = 6'd1 + {2'd0, score_bcd[15:12]};
                    4'd4: txt_char = 6'd1 + {2'd0, score_bcd[11:8]};
                    4'd5: txt_char = 6'd1 + {2'd0, score_bcd[7:4]};
                    4'd6: txt_char = 6'd1 + {2'd0, score_bcd[3:0]};
                    default: txt_char = 6'd0;
                endcase
            end
        end
        // Band B: Top HUD Right Tag next to Progress Bar (v = 25..32)
        else if (v >= 9'd25 && v < 9'd33 && u >= 9'd202 && u < 9'd266) begin
            text_rel_x = u - 9'd202;
            char_idx   = text_rel_x[6:3];
            txt_col_x  = text_rel_x[2:0];
            txt_row    = v - 9'd25;
            txt_req    = 1'b1;
            if (boss_active) begin
                txt_color = 4'd10;
                case (char_idx)
                    4'd0: txt_char = fch("H");
                    4'd1: txt_char = fch("P");
                    4'd2: txt_char = fch(":");
                    4'd3: txt_char = (bhp_h != 0) ? (6'd1 + {2'd0, bhp_h}) : 6'd0;
                    4'd4: txt_char = 6'd1 + {2'd0, bhp_t};
                    4'd5: txt_char = 6'd1 + {2'd0, bhp_o};
                    default: txt_char = 6'd0;
                endcase
            end else begin
                txt_color = 4'd5;
                case (char_idx)
                    4'd0: txt_char = fch("S");
                    4'd1: txt_char = fch("Q");
                    4'd2: txt_char = fch(":");
                    4'd3: txt_char = fch("x");
                    4'd4: txt_char = 6'd1 + {3'd0, power};
                    default: txt_char = 6'd0;
                endcase
            end
        end
        // Band C: Modal Button Label (2x bold START / RESUME / RESTART) OR Upgrade Gate Text
        else if (mode != MODE_PLAY && u >= 9'd80 && u < 9'd192 && v >= 9'd270 && v < 9'd286) begin
            // 7 chars x 16px = 112px centered in u=62..209 (start u=80)
            text_rel_x = u - 9'd80;
            char_idx   = {1'b0, text_rel_x[6:4]};
            txt_col_x  = text_rel_x[3:1];
            txt_row    = (v - 9'd270) >> 1;
            txt_req    = 1'b1;
            txt_color  = btn_pressed ? 4'd0 : 4'd6;
            if (mode == MODE_TITLE) begin
                case (char_idx)
                    4'd1: txt_char = fch("S");
                    4'd2: txt_char = fch("T");
                    4'd3: txt_char = fch("A");
                    4'd4: txt_char = fch("R");
                    4'd5: txt_char = fch("T");
                    default: txt_char = 6'd0;
                endcase
            end else if (mode == MODE_PAUSE) begin
                case (char_idx)
                    4'd0: txt_char = fch("R");
                    4'd1: txt_char = fch("E");
                    4'd2: txt_char = fch("S");
                    4'd3: txt_char = fch("U");
                    4'd4: txt_char = fch("M");
                    4'd5: txt_char = fch("E");
                    default: txt_char = 6'd0;
                endcase
            end else begin // MODE_OVER / MODE_WIN -> RESTART!
                case (char_idx)
                    4'd0: txt_char = fch("R");
                    4'd1: txt_char = fch("E");
                    4'd2: txt_char = fch("S");
                    4'd3: txt_char = fch("T");
                    4'd4: txt_char = fch("A");
                    4'd5: txt_char = fch("R");
                    4'd6: txt_char = fch("T");
                    default: txt_char = 6'd0;
                endcase
            end
        end
        else if (v >= HUD_TOP_H && v < HUD_BOT_Y) begin
            for (k = 0; k < MAX_GATES; k = k + 1) begin
                if (g_act[k]) begin
                    dx = u + 9'd32 - g_x[k]; // 64px centered text box
                    dy = v + 9'd8  - g_y[k]; // 16px tall (2x scaled 8x8!)
                    if (dx < 9'd64 && dy < 9'd16) begin
                        txt_req   = 1'b1;
                        txt_row   = dy[3:1];
                        txt_col_x = dx[3:1];
                        txt_color = 4'd6;
                        char_idx  = {2'd0, dx[5:4]};
                        case (g_kind[k])
                            GK_ADD: begin
                                g_mag = g_val[k][4] ? (4'd0 - g_val[k][3:0]) : g_val[k][3:0];
                                case (char_idx)
                                    4'd1: txt_char = g_val[k][4] ? fch("-") : fch("+");
                                    4'd2: txt_char = 6'd1 + {2'd0, g_mag};
                                    default: txt_char = 6'd0;
                                endcase
                            end
                            GK_MUL2: begin
                                case (char_idx)
                                    4'd1: txt_char = fch("x");
                                    4'd2: txt_char = fch("2");
                                    default: txt_char = 6'd0;
                                endcase
                            end
                            GK_SPD: begin
                                case (char_idx)
                                    4'd0: txt_char = fch("S");
                                    4'd1: txt_char = fch("P");
                                    4'd2: txt_char = fch("D");
                                    4'd3: txt_char = fch("+");
                                    default: txt_char = 6'd0;
                                endcase
                            end
                            default: begin // GK_HP
                                case (char_idx)
                                    4'd0: txt_char = fch("H");
                                    4'd1: txt_char = fch("P");
                                    4'd2: txt_char = fch("+");
                                    default: txt_char = 6'd0;
                                endcase
                            end
                        endcase
                    end
                end
            end
        end
        // Band D: Bottom Direction Labels (v = 460..467)
        else if (v >= 9'd460 && v < 9'd468) begin
            txt_row = v - 9'd460;
            if (u >= 9'd16 && u < 9'd64) begin
                // "< LEFT"
                text_rel_x = u - 9'd16;
                char_idx   = text_rel_x[6:3];
                txt_col_x  = text_rel_x[2:0];
                txt_req    = 1'b1;
                txt_color  = left_act ? 4'd0 : 4'd6;
                case (char_idx)
                    4'd0: txt_char = fch("<");
                    4'd1: txt_char = 6'd0;
                    4'd2: txt_char = fch("L");
                    4'd3: txt_char = fch("E");
                    4'd4: txt_char = fch("F");
                    4'd5: txt_char = fch("T");
                    default: txt_char = 6'd0;
                endcase
            end else if (u >= 9'd206 && u < 9'd262) begin
                // "RIGHT >"
                text_rel_x = u - 9'd206;
                char_idx   = text_rel_x[6:3];
                txt_col_x  = text_rel_x[2:0];
                txt_req    = 1'b1;
                txt_color  = right_act ? 4'd0 : 4'd6;
                case (char_idx)
                    4'd0: txt_char = fch("R");
                    4'd1: txt_char = fch("I");
                    4'd2: txt_char = fch("G");
                    4'd3: txt_char = fch("H");
                    4'd4: txt_char = fch("T");
                    4'd5: txt_char = 6'd0;
                    4'd6: txt_char = fch(">");
                    default: txt_char = 6'd0;
                endcase
            end
        end

        // ====================================================================
        // 6. Modal Cyberpunk Banner Overlay (256x64 centered at u=8..263, v=168..231)
        // ====================================================================
        if (mode != MODE_PLAY && u >= 9'd8 && u < 9'd264 && v >= 9'd168 && v < 9'd232) begin
            ban_req = 1'b1;
            case (mode)
                MODE_TITLE: ban_accent = 4'd7;
                MODE_PAUSE: ban_accent = 4'd7;
                MODE_OVER:  ban_accent = 4'd10;
                default:    ban_accent = 4'd13;
            endcase
        end
    end

    // Explicit banner local y (v - 168 is 0..63 cleanly!)
    wire [5:0] ban_ly = v - 9'd168;
    wire [7:0] ban_lx = u - 9'd8;
    wire [1:0] ban_pg = (mode == MODE_TITLE) ? 2'd0 :
                        (mode == MODE_PAUSE) ? 2'd1 :
                        (mode == MODE_OVER)  ? 2'd2 : 2'd3;
    wire [15:0] ban_rom_addr = {ban_pg, ban_ly, ban_lx};
    wire [8:0]  font_rom_addr = {txt_char, txt_row};

    // ------------------------------------------------------------------------
    // Pipeline Stage 1: Synchronous M9K ROM Reads + Pipeline Control Regs
    // ------------------------------------------------------------------------
    reg [3:0] spr_px1;
    reg [7:0] font_row1;
    reg [1:0] ban_px1;

    reg [3:0] bg_col1;
    reg       beam_hit1;
    reg [3:0] beam_col1;
    reg       spr_req1, spr_flash1;
    reg       txt_req1;
    reg [2:0] txt_col_x1;
    reg [3:0] txt_color1;
    reg       ban_req1;
    reg [3:0] ban_accent1;

    always @(posedge clk) begin
        spr_px1     <= sprites[spr_addr];
        font_row1   <= font8[font_rom_addr];
        ban_px1     <= banners[ban_rom_addr];

        bg_col1     <= bg_col;
        beam_hit1   <= beam_hit;
        beam_col1   <= beam_col;
        spr_req1    <= spr_req;
        spr_flash1  <= spr_flash;
        txt_req1    <= txt_req;
        txt_col_x1  <= txt_col_x;
        txt_color1  <= txt_color;
        ban_req1    <= ban_req;
        ban_accent1 <= ban_accent;
    end

    // ------------------------------------------------------------------------
    // Pipeline Stage 2: Priority Composite & RGB565 Palette Lookup
    // ------------------------------------------------------------------------
    reg [3:0] final_idx;
    always @* begin
        final_idx = bg_col1;
        if (spr_req1 && spr_px1 != 4'd0)
            final_idx = spr_flash1 ? 4'd6 : spr_px1;
        if (beam_hit1)
            final_idx = beam_col1;
        if (txt_req1 && font_row1[3'd7 - txt_col_x1])
            final_idx = txt_color1;
        if (ban_req1 && ban_px1 != 2'd0) begin
            case (ban_px1)
                2'd1: final_idx = 4'd1;
                2'd2: final_idx = ban_accent1;
                default: final_idx = 4'd6;
            endcase
        end
    end

    reg [15:0] rgb2;
    always @(posedge clk) begin
        rgb2 <= palette[final_idx];
        // Pipeline Stage 3: Output register aligned with tft_ctrl rgb_valid
        pix_data <= rgb2;
    end
endmodule
