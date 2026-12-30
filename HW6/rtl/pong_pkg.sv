package pong_pkg;
    localparam int COURT_TOP = 54;
    localparam int COURT_BOTTOM = 346;
    localparam int LEFT_PADDLE_X = 28;
    localparam int RIGHT_PADDLE_X = 612;
    localparam int PADDLE_HALF_WIDTH = 4;
    localparam int PADDLE_HALF_HEIGHT = 27;
    localparam int BALL_RADIUS = 4;
    localparam logic [3:0] WIN_SCORE = 5;
    localparam logic [7:0] STATE_TAG = 8'hd3;
    localparam logic [4:0] INPUT_TAG = 5'b11001;

    typedef struct packed {
        logic [2:0] reserved;
        logic [2:0] balls; // bit 0 red, bit 1 green, bit 2 blue
        logic [9:0] blue_x;
        logic [8:0] blue_y;
        logic [3:0] speed;
        logic [9:0] extra_x;
        logic [8:0] extra_y;
        logic [9:0] ball_x;
        logic [8:0] ball_y, left_y, right_y;
        logic [3:0] left_score, right_score;
        logic playing, won, winner_right;
    } game_state_t;

    localparam int GAME_BYTES = $bits(game_state_t) / 8;
    localparam logic [9:0] BALL_START_X = LEFT_PADDLE_X + PADDLE_HALF_WIDTH + BALL_RADIUS;
    localparam logic [8:0] BALL_START_Y = 200;
    localparam logic [GAME_BYTES*8-1:0] INITIAL_STATE = {
        3'b000, 3'b001, BALL_START_X, 9'd186,
        4'd4, BALL_START_X, 9'd214,
        BALL_START_X, BALL_START_Y, 9'd200, 9'd200, 4'd0, 4'd0, 3'b000
    };
endpackage
