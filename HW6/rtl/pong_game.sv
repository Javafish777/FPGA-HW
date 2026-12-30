module pong_game (
    input  logic clk, reset, clear, frame_tick, link_up,
    input  logic [1:0] serve, // bit 0: A, bit 1: B
    input  logic fast_mode, fixed_speed, two_balls, blue_enable,
    input  logic left_up, left_down, right_up, right_down,
    output pong_pkg::game_state_t game
);
    import pong_pkg::*;
    localparam int PADDLE_MIN = COURT_TOP + PADDLE_HALF_HEIGHT;
    localparam int PADDLE_MAX = COURT_BOTTOM - PADDLE_HALF_HEIGHT;
    localparam int BALL_MIN = COURT_TOP + BALL_RADIUS;
    localparam int BALL_MAX = COURT_BOTTOM - BALL_RADIUS;
    localparam int LEFT_CONTACT = LEFT_PADDLE_X + PADDLE_HALF_WIDTH + BALL_RADIUS;
    localparam int RIGHT_CONTACT = RIGHT_PADDLE_X - PADDLE_HALF_WIDTH - BALL_RADIUS;

    logic [1:0] serve_previous;
    logic serve_pending, moving_right;
    // Last point winner owns the next serve. Track each button independently.
    wire serve_edge = serve[game.winner_right] && !serve_previous[game.winner_right];
    logic [8:0] next_left, next_right;
    logic extra_right, blue_right;
    logic signed [3:0] vy, extra_vy, blue_vy;
    logic [5:0] delay_frames, blue_delay;
    logic [3:0] bonus;
    wire [3:0] base = fast_mode ? 4'd6 : 4'd4;
    wire [3:0] raw_speed = base + (fixed_speed ? 4'd0 : bonus);
    wire [3:0] step_x = raw_speed > 8 ? 4'd8 : raw_speed;
    wire [9:0] x1, x2, x3;
    wire [8:0] y1, y2, y3;
    wire signed [3:0] dy1, dy2, dy3;
    wire [2:0] hit, miss;
    wire [2:0] selected = {blue_enable, two_balls, 1'b1};
    wire [2:0] active = game.balls & {blue_delay == 0, delay_frames == 0, 1'b1};
    wire [2:0] lost = active & miss;
    wire [2:0] caught = active & hit;
    wire [2:0] remaining = game.balls & ~lost;
    wire [2:0] direction = {blue_right, extra_right, moving_right};
    wire [4:0] added = {1'b0, bonus} + caught[0] + caught[1] + caught[2];

    // Resolve simultaneous misses in launch order. Stop exactly at five.
    logic [3:0] score_a, score_b;
    logic last_right, match_over;
    always_comb begin
        score_a = game.left_score;
        score_b = game.right_score;
        last_right = game.winner_right;
        for (int i = 0; i < 3; i++) begin
            if (lost[i] && score_a < WIN_SCORE && score_b < WIN_SCORE) begin
                last_right = !direction[i];
                if (direction[i]) score_a = score_a + 4'd1;
                else score_b = score_b + 4'd1;
            end
        end
        match_over = score_a == WIN_SCORE || score_b == WIN_SCORE;
    end

    function automatic logic [8:0] move_paddle(
        input logic [8:0] position, input logic up, down
    );
        if (up && !down)
            return position < PADDLE_MIN + 5 ? 9'(PADDLE_MIN) : position - 9'd5;
        if (down && !up)
            return position > PADDLE_MAX - 5 ? 9'(PADDLE_MAX) : position + 9'd5;
        return position;
    endfunction

    always_comb begin
        next_left = move_paddle(game.left_y, left_up, left_down);
        next_right = move_paddle(game.right_y, right_up, right_down);
    end

    pong_step red(game.ball_x, game.ball_y, moving_right, vy, step_x,
                  next_left, next_right, x1, y1, dy1, hit[0], miss[0]);
    pong_step green(game.extra_x, game.extra_y, extra_right, extra_vy, step_x,
                    next_left, next_right, x2, y2, dy2, hit[1], miss[1]);
    pong_step blue(game.blue_x, game.blue_y, blue_right, blue_vy, step_x,
                   next_left, next_right, x3, y3, dy3, hit[2], miss[2]);

    wire dock_right = game.playing ? last_right : game.winner_right;
    wire [9:0] dock_x = dock_right ? 10'(RIGHT_CONTACT) : 10'(LEFT_CONTACT);
    wire [8:0] dock_y = dock_right ? next_right : next_left;

    always_ff @(posedge clk) begin
        if (reset || clear) begin
            game <= INITIAL_STATE;
            moving_right <= 1;
            extra_right <= 1;
            blue_right <= 1;
            blue_delay <= 0;
            blue_vy <= 0;
            vy <= 0;
            extra_vy <= 0;
            delay_frames <= 0;
            bonus <= 0;
            if (!reset && game.winner_right) begin
                game.winner_right <= 1;
                game.ball_x <= 10'(RIGHT_CONTACT);
                game.extra_x <= 10'(RIGHT_CONTACT);
                game.blue_x <= 10'(RIGHT_CONTACT);
            end
            serve_previous <= serve;
            serve_pending <= 0;
        end else begin
            serve_previous <= serve;
            if (!link_up)
                serve_pending <= 0;
            else if (serve_edge && !game.playing)
                serve_pending <= 1;

            if (frame_tick && link_up) begin
                game.left_y <= next_left;
                game.right_y <= next_right;
                if (!game.playing || match_over || remaining == 0) begin
                    bonus <= 0;
                    game.speed <= base;
                    game.balls <= selected;
                    game.ball_x <= dock_x;
                    game.extra_x <= dock_x;
                    game.blue_x <= dock_x;
                    game.ball_y <= dock_y;
                    game.extra_y <= dock_y + 9'd14;
                    game.blue_y <= dock_y - 9'd14;
                end
                if (!game.playing) begin
                    if (serve_pending || serve_edge) begin
                        serve_pending <= 0;
                        if (game.won) begin
                            game.left_score <= 0;
                            game.right_score <= 0;
                            game.won <= 0;
                        end else begin
                            game.playing <= 1;
                            moving_right <= !game.winner_right;
                            extra_right <= !game.winner_right;
                            blue_right <= !game.winner_right;
                            delay_frames <= 24;
                            blue_delay <= two_balls ? 48 : 24;
                            blue_vy <= 4'sd2;
                            vy <= 0;
                            extra_vy <= -4'sd2;
                        end
                    end
                end else begin
                    game.left_score <= score_a;
                    game.right_score <= score_b;
                    game.winner_right <= last_right;
                    game.won <= match_over;
                    if (match_over || remaining == 0) begin
                        game.playing <= 0;
                    end else begin
                        game.balls <= remaining;
                        game.speed <= step_x;
                        if (fixed_speed) bonus <= 0;
                        else bonus <= added > 4 ? 4'd4 : added[3:0];
                        if (remaining[0]) begin
                            game.ball_x <= x1;
                            game.ball_y <= y1;
                            vy <= dy1;
                            if (hit[0]) moving_right <= !moving_right;
                        end
                        if (remaining[1]) begin
                            if (delay_frames != 0) begin
                                delay_frames <= delay_frames - 1'b1;
                                game.extra_y <= (extra_right ? next_left : next_right) + 9'd14;
                            end else begin
                                game.extra_x <= x2;
                                game.extra_y <= y2;
                                extra_vy <= dy2;
                                if (hit[1]) extra_right <= !extra_right;
                            end
                        end
                        if (remaining[2]) begin
                            if (blue_delay != 0) begin
                                blue_delay <= blue_delay - 1'b1;
                                game.blue_y <= (blue_right ? next_left : next_right) - 9'd14;
                            end else begin
                                game.blue_x <= x3;
                                game.blue_y <= y3;
                                blue_vy <= dy3;
                                if (hit[2]) blue_right <= !blue_right;
                            end
                        end
                    end
                end
            end
        end
    end
endmodule

// Combinational step shared by all three ball instances. Clamp overshoot at contact.
module pong_step (
    input logic [9:0] x,
    input logic [8:0] y,
    input logic to_right,
    input logic signed [3:0] vy,
    input logic [3:0] speed,
    input logic [8:0] ly, ry,
    output logic [9:0] nx,
    output logic [8:0] ny,
    output logic signed [3:0] dy,
    output logic hit, miss
);
    import pong_pkg::*;
    localparam int L = LEFT_PADDLE_X + PADDLE_HALF_WIDTH + BALL_RADIUS;
    localparam int R = RIGHT_PADDLE_X - PADDLE_HALF_WIDTH - BALL_RADIUS;
    localparam int TOP = COURT_TOP + BALL_RADIUS;
    localparam int BOT = COURT_BOTTOM - BALL_RADIUS;
    logic signed [10:0] offset;
    logic contact;
    always_comb begin
        nx = to_right ? x + 10'(speed) : x - 10'(speed);
        ny = y + 9'(vy);
        dy = vy;
        if (ny <= TOP) begin
            ny = 9'(TOP);
            dy = -vy;
        end else if (ny >= BOT) begin
            ny = 9'(BOT);
            dy = -vy;
        end
        contact = to_right ? nx >= R : nx <= L;
        offset = $signed({2'b00, ny}) - $signed({2'b00, (to_right ? ry : ly)});
        hit = contact && offset >= -(PADDLE_HALF_HEIGHT + BALL_RADIUS)
                      && offset <= PADDLE_HALF_HEIGHT + BALL_RADIUS;
        miss = contact && !hit;
        if (hit) begin
            nx = to_right ? 10'(R) : 10'(L);
            if (offset < -9) dy = -4'sd3;
            else if (offset > 9) dy = 4'sd3;
            else dy = 0;
        end
    end
endmodule
