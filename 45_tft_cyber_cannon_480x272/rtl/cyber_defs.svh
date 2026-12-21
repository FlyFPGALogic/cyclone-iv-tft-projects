// Shared geometry, state, and entity constants for CYBER CANNON (272x480 portrait)
// Intentionally unguarded so each module can include its own localparams in Quartus & Questa.

localparam [2:0]
    MODE_TITLE = 3'd0,
    MODE_PLAY  = 3'd1,
    MODE_PAUSE = 3'd2,
    MODE_OVER  = 3'd3,
    MODE_WIN   = 3'd4;

localparam [1:0]
    EK_SWARM = 2'd0,
    EK_HEAVY = 2'd1,
    EK_WASP  = 2'd2,
    EK_BOSS  = 2'd3;

localparam [1:0]
    GK_ADD  = 2'd0, // Signed delta (-3..+5), shootable to charge up!
    GK_MUL2 = 2'd1, // x2 firepower (capped at 6)
    GK_SPD  = 2'd2, // Rapid fire rate upgrade
    GK_HP   = 2'd3; // Restore +1 base shield HP

localparam int MAX_BULLETS = 16;
localparam int MAX_ENEMIES = 12;
localparam int MAX_GATES   = 2;
localparam int MAX_FX      = 4;

// Playable bridge coordinates in 272x480 portrait space (u: 0..271, v: 0..479)
localparam [8:0] BRIDGE_L   = 9'd28;
localparam [8:0] BRIDGE_R   = 9'd244;
localparam [8:0] HUD_TOP_H  = 9'd40;
localparam [8:0] HUD_BOT_Y  = 9'd448;
localparam [8:0] DEF_LINE_Y = 9'd428;
localparam [8:0] PLAYER_Y   = 9'd390;
localparam [8:0] PLAYER_MIN = 9'd54;
localparam [8:0] PLAYER_MAX = 9'd218;
