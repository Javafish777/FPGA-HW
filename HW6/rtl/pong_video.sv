module pong_video (
    input  logic clk, reset,
    input  pong_pkg::game_state_t view_state,
    input  logic link_up,
    output logic frame_tick,
    output logic hsync, vsync,
    output logic [15:0] video_data // [15:8] Cb/Cr, [7:0] Y
);
    import pong_pkg::*;
    logic [10:0] h;
    logic [9:0] v;
    game_state_t frame_state;
    logic frame_link;
    wire [9:0] x = h[10:1];
    wire [8:0] y = v[9:1];
    assign frame_tick = h == 1649 && v == 719; // start of vertical blanking

    localparam logic [23:0] BLACK  = {8'd16, 8'd128, 8'd128};
    localparam logic [23:0] FIELD  = {8'd30, 8'd139, 8'd121};
    localparam logic [23:0] HEADER = {8'd43, 8'd141, 8'd118};
    localparam logic [23:0] LINE   = {8'd70, 8'd145, 8'd115};
    localparam logic [23:0] WHITE  = {8'd225, 8'd128, 8'd128};
    localparam logic [23:0] CYAN   = {8'd181, 8'd161, 8'd61};
    localparam logic [23:0] ORANGE = {8'd157, 8'd72, 8'd190};
    localparam logic [23:0] GOLD   = {8'd191, 8'd59, 8'd158};

    // HDMI limited-range YCbCr, one color per ball.
    localparam logic [23:0] RED_BALL   = {8'd63, 8'd102, 8'd240};
    localparam logic [23:0] GREEN_BALL = {8'd173, 8'd42, 8'd26};
    localparam logic [23:0] BLUE_BALL  = {8'd60, 8'd225, 8'd100};
    logic [23:0] color;
    logic [55:0] label_text;
    logic [9:0] label_x;
    logic [8:0] label_y;
    logic [9:0] left_score_x, right_score_x;
    logic [8:0] score_y;
    logic [7:0] letter;
    logic [4:0] status_row, left_row, right_row;
    logic [1:0] hsync_pipe, vsync_pipe;
    logic [23:0] color_pipe;
    logic odd_pixel;

    function automatic logic [4:0] glyph_row(input logic [7:0] character, input logic [2:0] row);
        logic [34:0] glyph;
        case (character)
            "0": glyph = 35'b01110_10001_10001_10001_10001_10001_01110;
            "1": glyph = 35'b00100_01100_00100_00100_00100_00100_01110;
            "2": glyph = 35'b01110_10001_00001_00110_01000_10000_11111;
            "3": glyph = 35'b11110_00001_00001_01110_00001_00001_11110;
            "4": glyph = 35'b00010_00110_01010_10010_11111_00010_00010;
            "5": glyph = 35'b11111_10000_10000_11110_00001_00001_11110;
            "6": glyph = 35'b01110_10000_10000_11110_10001_10001_01110;
            "7": glyph = 35'b11111_00001_00010_00100_00100_01000_01000;
            "A": glyph = 35'b01110_10001_10001_11111_10001_10001_10001;
            "B": glyph = 35'b11110_10001_10001_11110_10001_10001_11110;
            "E": glyph = 35'b11111_10000_10000_11110_10000_10000_11111;
            "I": glyph = 35'b01110_00100_00100_00100_00100_00100_01110;
            "K": glyph = 35'b10001_10010_10100_11000_10100_10010_10001;
            "L": glyph = 35'b10000_10000_10000_10000_10000_10000_11111;
            "N": glyph = 35'b10001_11001_10101_10011_10001_10001_10001;
            "O": glyph = 35'b01110_10001_10001_10001_10001_10001_01110;
            "P": glyph = 35'b11110_10001_10001_11110_10000_10000_10000;
            "R": glyph = 35'b11110_10001_10001_11110_10100_10010_10001;
            "S": glyph = 35'b01111_10000_10000_01110_00001_00001_11110;
            "V": glyph = 35'b10001_10001_10001_10001_10001_01010_00100;
            "W": glyph = 35'b10001_10001_10001_10101_10101_11011_10001;
            "Y": glyph = 35'b10001_10001_01010_00100_00100_00100_00100;
            default: glyph = 0;
        endcase
        case (row)
            0: return glyph[34:30];
            1: return glyph[29:25];
            2: return glyph[24:20];
            3: return glyph[19:15];
            4: return glyph[14:10];
            5: return glyph[9:5];
            6: return glyph[4:0];
            default: return 0;
        endcase
    endfunction

    always_comb begin
        if (!frame_link)
            label_text = "NO LINK";
        else if (frame_state.won)
            label_text = frame_state.winner_right ? "B WINS " : "A WINS ";
        else if (frame_state.playing)
            label_text = " PLAY  ";
        else
            label_text = frame_state.winner_right ? "B SERVE" : "A SERVE";

        label_x = x - 10'd264;
        label_y = y - 9'd15;
        left_score_x = x - 10'd208;
        right_score_x = x - 10'd412;
        score_y = y - 9'd8;
        letter = 8'(label_text >> ({3'd0, (3'd6 - label_x[6:4])} << 3));
        status_row = glyph_row(letter, label_y[3:1]);
        left_row = glyph_row(8'h30 + {4'd0, frame_state.left_score}, score_y[4:2]);
        right_row = glyph_row(8'h30 + {4'd0, frame_state.right_score}, score_y[4:2]);

        color = BLACK;
        if (h < 1280 && v < 720) begin
            color = FIELD;
            if (y < 44) begin
                color = HEADER;
                if (left_score_x < 20 && score_y < 28 && left_row[3'd4 - left_score_x[4:2]])
                    color = CYAN;
                if (right_score_x < 20 && score_y < 28 && right_row[3'd4 - right_score_x[4:2]])
                    color = ORANGE;
                if (label_x < 112 && label_x[3:1] < 5 && label_y < 14 &&
                    status_row[3'd4 - label_x[3:1]])
                    color = frame_link ? WHITE : GOLD;
            end else if (y == COURT_TOP || y == COURT_BOTTOM ||
                         (x == 320 && y > COURT_TOP && y < COURT_BOTTOM && y[3])) begin
                color = LINE;
            end else if (frame_link) begin
                if (x >= LEFT_PADDLE_X - PADDLE_HALF_WIDTH &&
                    x < LEFT_PADDLE_X + PADDLE_HALF_WIDTH &&
                    y >= frame_state.left_y - PADDLE_HALF_HEIGHT &&
                    y < frame_state.left_y + PADDLE_HALF_HEIGHT)
                    color = CYAN;
                if (x >= RIGHT_PADDLE_X - PADDLE_HALF_WIDTH &&
                    x < RIGHT_PADDLE_X + PADDLE_HALF_WIDTH &&
                    y >= frame_state.right_y - PADDLE_HALF_HEIGHT &&
                    y < frame_state.right_y + PADDLE_HALF_HEIGHT)
                    color = ORANGE;
                if (frame_state.balls[0] && !frame_state.won && x >= frame_state.ball_x - BALL_RADIUS &&
                    x < frame_state.ball_x + BALL_RADIUS &&
                    y >= frame_state.ball_y - BALL_RADIUS && y < frame_state.ball_y + BALL_RADIUS)
                    color = RED_BALL;
                if (frame_state.balls[1] && !frame_state.won &&
                    x >= frame_state.extra_x - BALL_RADIUS && x < frame_state.extra_x + BALL_RADIUS &&
                    y >= frame_state.extra_y - BALL_RADIUS && y < frame_state.extra_y + BALL_RADIUS)
                    color = GREEN_BALL;
                if (frame_state.balls[2] && !frame_state.won &&
                    x >= frame_state.blue_x - BALL_RADIUS && x < frame_state.blue_x + BALL_RADIUS &&
                    y >= frame_state.blue_y - BALL_RADIUS && y < frame_state.blue_y + BALL_RADIUS)
                    color = BLUE_BALL;
            end
        end
    end

    always_ff @(posedge clk) begin
        if (reset) begin
            h <= 0;
            v <= 0;
            frame_state <= INITIAL_STATE;
            frame_link <= 0;
            hsync_pipe <= 0;
            vsync_pipe <= 0;
            color_pipe <= BLACK;
            odd_pixel <= 0;
            video_data <= {BLACK[15:8], BLACK[23:16]};
        end else begin
            if (h == 1649) begin
                h <= 0;
                v <= v == 749 ? 10'd0 : v + 1'b1;
            end else begin
                h <= h + 1'b1;
            end
            if (h == 1649 && v == 749) begin
                frame_state <= view_state;
                frame_link <= link_up;
            end
            hsync_pipe <= {hsync_pipe[0], h >= 1390 && h < 1430};
            vsync_pipe <= {vsync_pipe[0], v >= 725 && v < 730};
            color_pipe <= color;
            odd_pixel <= h[0];
            video_data <= {odd_pixel ? color_pipe[7:0] : color_pipe[15:8], color_pipe[23:16]};
        end
    end
    assign hsync = hsync_pipe[1];
    assign vsync = vsync_pipe[1];
endmodule
