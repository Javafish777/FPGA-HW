`timescale 1ns/1ps

module tb_pong;
    import pong_pkg::*;
    logic clk_a = 0, clk_b = 0, clk_video = 0;
    logic fast_mode = 0, fixed_speed = 1, two_balls = 0, blue_enable = 0;
    logic role_a = 1, role_b = 0;
    logic reset_a = 1, reset_b = 1, serve = 0, serve_b = 0, clear = 0;
    logic up_a = 0, down_a = 0, up_b = 0, down_b = 0;
    logic frame_tick = 0, link_a, link_b;
    logic video_reset = 1, video_tick, video_hs, video_vs;
    logic [15:0] video_data;
    game_state_t state_a, state_b;
    tri1 game_rxtx;
    tri1 hdmi_scl, hdmi_sda;
    logic hdmi_ready, display_connected = 0, display_low, display_write;
    logic [15:0] display_packet;
    logic saw_format = 0, saw_de = 0, saw_hdmi = 0;
    int frame_divider = 0;
    logic game_test_passed = 0, hdmi_test_passed = 0, video_test_passed = 0;

    always #500 clk_a = !clk_a;
    always #400 clk_b = !clk_b;
    initial while (!video_test_passed) #5 clk_video = !clk_video;

    always @(posedge clk_a) begin
        frame_tick <= frame_divider == 499;
        frame_divider <= frame_divider == 499 ? 0 : frame_divider + 1;
    end

    pong_node #(.CLK_HZ(1_000_000), .LINK_TIMEOUT_MS(25)) a (
        .clk(clk_a), .reset(reset_a), .controller(role_a), .fast_mode, .fixed_speed, .two_balls, .blue_enable, .clear, .frame_tick, .up(up_a), .down(down_a), .serve,
        .game_rxtx, .view_state(state_a), .link_up(link_a)
    );
    pong_node #(.CLK_HZ(1_250_000), .LINK_TIMEOUT_MS(25)) b (
        .clk(clk_b), .reset(reset_b), .controller(role_b), .fast_mode(1'b0), .fixed_speed(1'b1), .two_balls(1'b0), .blue_enable(1'b0), .clear(1'b0), .frame_tick,
        .up(up_b), .down(down_b), .serve(serve_b), .game_rxtx,
        .view_state(state_b), .link_up(link_b)
    );
    always @(posedge clk_a) begin
        if (a.bus.transmitting && b.bus.transmitting)
            $fatal(1, "UART direction collision");
    end

    pong_video video (
        .clk(clk_video), .reset(video_reset), .view_state(state_b), .link_up(link_b),
        .frame_tick(video_tick), .hsync(video_hs), .vsync(video_vs), .video_data
    );
    adv7511_config #(.CLK_HZ(1_000_000), .POLL_MS(2)) hdmi (
        .clk(clk_a), .reset(reset_a), .hdmi_scl, .hdmi_sda, .configured(hdmi_ready)
    );
    // The mock intentionally uses the alternate strap address.
    i2c_target #(.ADDRESS(7'h3d), .WRITE_BYTES(2)) display_model (
        .clk(clk_b), .reset(reset_a), .scl(hdmi_scl), .sda(hdmi_sda),
        .sda_low(display_low), .response({1'b0, display_connected, 6'd0}),
        .packet(display_packet), .packet_valid(display_write)
    );
    assign hdmi_sda = display_low ? 1'b0 : 1'bz;

    always @(posedge clk_b) if (display_write) begin
        if (display_packet == 16'h16b8) saw_format <= 1;
        if (display_packet == 16'h1703) saw_de <= 1;
        if (display_packet == 16'haf06) saw_hdmi <= 1;
    end

    task automatic press_serve;
        @(negedge clk_a);
        serve = 1;
        repeat (8) @(negedge clk_a);
        serve = 0;
    endtask

    initial begin : game_test
        logic [9:0] saved_x;
        #25_000;
        reset_a = 0;
        reset_b = 0;
        wait (link_a && link_b);
        if (state_a !== INITIAL_STATE || state_b !== INITIAL_STATE)
            $fatal(1, "Initial game snapshot mismatch");

        up_b = 1;
        wait (state_a.right_y < 200);
        wait (state_b.right_y < 200);
        up_b = 0;
        clear = 1;
        #18_000_000;
        clear = 0;
        wait (state_b == INITIAL_STATE);

        // Test A's live speed controls while B keeps its switches unchanged.
        fixed_speed = 0;
        press_serve();
        wait (state_a.playing && state_a.ball_x == 604);
        @(negedge clk_a);
        wait (state_a.ball_x != 604);
        if (state_a.ball_x != 599 || state_a.speed != 5)
            $fatal(1, "First hit did not accelerate");
        wait (state_b.speed == 6);
        wait (state_b.speed == 7);
        wait (state_b.speed == 8);
        wait (state_a.ball_x == 604);
        wait (state_a.ball_x != 604);
        if (state_a.ball_x != 596) $fatal(1, "Speed cap failed");
        fixed_speed = 1;
        wait (state_b.speed == 4);
        fast_mode = 1;
        wait (state_b.speed == 6);
        two_balls = 1;
        #12_000_000;
        if (state_b.balls[1]) $fatal(1, "Second ball added during rally");
        clear = 1;
        #14_000_000;
        clear = 0;
        wait (state_b.balls[1] && !state_b.playing);
        if (state_b.extra_x != 36 || state_b.extra_y != 214)
            $fatal(1, "Missing second ball on paddle");
        press_serve();
        wait (state_a.playing);
        repeat (24) @(posedge frame_tick);
        @(negedge frame_tick);
        @(negedge clk_a);
        if (state_a.ball_x != 180 || state_a.extra_x != 36)
            $fatal(1, "Stagger or fast speed failed");
        wait (state_b.extra_x > 36 && state_b.extra_y < 214);
        wait (state_a.ball_x == 604);
        wait (state_a.ball_x < 604);
        if (state_a.ball_x != 598 || state_a.speed != 6 || !state_a.playing)
            $fatal(1, "Fixed mode accelerated after catching first ball");
        wait (state_b.left_score == 1);
        if (!state_b.playing || state_b.balls != 3'b001 || state_b.right_score)
            $fatal(1, "Green miss must leave red in play");
        up_a = 1;
        wait (state_a.left_y == 81);
        up_a = 0;
        wait (!state_b.playing);
        if (state_b.right_score != 1 || state_b.left_score != 1 ||
            !state_b.winner_right || state_b.ball_x != 604 || state_b.extra_x != 604)
            $fatal(1, "Split point or last scorer failed");
        press_serve();
        #3_000_000;
        if (state_a.playing) $fatal(1, "First scorer stole next round");
        serve_b = 1;
        wait (state_b.playing && state_b.extra_x < 604);
        serve_b = 0;
        reset_a = 1;
        wait (!link_b);
        reset_a = 0;
        two_balls = 0;
        blue_enable = 1;
        wait (link_a && link_b && state_b.balls == 3'b101);
        two_balls = 1;
        wait (state_b.balls == 3'b111);
        if (state_b.blue_y != 186 || state_b.extra_y != 214)
            $fatal(1, "RGB docking failed");
        press_serve();
        wait (state_b.playing && state_b.blue_x > 36 && state_b.blue_y > 186);
        blue_enable = 0;
        two_balls = 0;
        wait (state_a.left_score == 1);
        if (state_a.balls != 3'b101 || !state_a.playing) $fatal(1, "Red and blue must continue");
        wait (state_b.left_score == 2);
        if (state_b.balls != 3'b001 || !state_b.playing) $fatal(1, "Red must continue");
        up_a = 1;
        wait (state_a.left_y == 81);
        up_a = 0;
        wait (!state_b.playing);
        if (state_b.left_score != 2 || state_b.right_score != 1 ||
            !state_b.winner_right || state_b.balls != 3'b001)
            $fatal(1, "RGB round total or next selection incorrect");
        $display("PASS: independent RGB points, last scorer, and switch latching");
        reset_a = 1;
        wait (!link_b);
        reset_a = 0;
        fast_mode = 0;
        wait (link_a && link_b && state_b == INITIAL_STATE);
        $display("PASS: acceleration, cap, fixed speed, multi-ball scoring");
        press_serve();
        wait (state_b.playing);
        wait (state_a.ball_x == 604);
        wait (state_a.ball_x < 600);
        wait (state_a.ball_x == 36);
        wait (state_a.ball_x > 40);
        if (state_a.left_score != 0 || state_a.right_score != 0)
            $fatal(1, "A centered paddle incorrectly missed");

        up_b = 1;
        wait (state_a.right_y == 81);
        up_b = 0;
        wait (state_a.left_score == 1 && !state_a.playing);
        wait (state_b.left_score == 1 && !state_b.playing);

        serve_b = 1;
        #18_000_000;
        if (state_a.playing || state_a.ball_x != 36 || state_a.ball_y != state_a.left_y)
            $fatal(1, "B stole A's serve or ball detached from A");
        serve_b = 0;
        press_serve();
        wait (state_a.playing && state_a.ball_x < 300);
        reset_b = 1;
        wait (!link_a);
        saved_x = state_a.ball_x;
        #10_000_000;
        if (state_a.ball_x !== saved_x || state_a.left_score != 1)
            $fatal(1, "Game did not pause on the lost UART link");
        reset_b = 0;
        wait (link_a && link_b);
        wait (state_b.left_score == 1 && state_b.ball_x != saved_x);

        // Stop A entirely so B must time out without receiving another frame.
        reset_a = 1;
        wait (!link_b);
        reset_a = 0;
        wait (link_a && link_b && state_b == INITIAL_STATE);
        // A serves and then moves away before B's return.
        press_serve();
        wait (state_a.playing);
        up_a = 1;
        wait (state_a.left_y == 81);
        up_a = 0;
        wait (state_b.right_score == 1);
        press_serve();
        down_b = 1;
        wait (state_b.right_y > 230);
        down_b = 0;
        if (state_a.playing || state_b.ball_x != 604 || state_b.ball_y != state_b.right_y)
            $fatal(1, "A stole B's serve or ball detached from B");
        for (int point = 2; point <= 5; point++) begin
            if (state_b.won) $fatal(1, "Premature win");
            if (point == 5) begin
                two_balls = 1;
                blue_enable = 1;
                wait (state_b.balls == 3'b111);
            end
            serve_b = 1;
            wait (state_b.playing && state_b.ball_x < 604);
            wait (state_b.right_score == point);
            #12_000_000;
            if (state_a.playing || state_b.playing) $fatal(1, "Held button re-served");
            serve_b = 0;
            #15_000_000;
        end
        two_balls = 0;
        blue_enable = 0;
        if (state_b.playing || state_b.right_score != 5 || state_b.left_score != 0)
            $fatal(1, "RGB match did not stop on first fifth point");
        if (!state_b.won || !state_b.winner_right) $fatal(1, "B did not win at five");
        press_serve();
        #2_000_000;
        if (!state_a.won) $fatal(1, "Loser restarted match");
        serve_b = 1;
        wait (!state_b.won);
        serve_b = 0;
        #15_000_000;
        if (state_b.right_score || state_b.playing || state_b.ball_x != 604)
            $fatal(1, "New match lost winner's serve");
        serve_b = 1;
        wait (state_b.playing);
        serve_b = 0;
        $display("PASS: five points, paddle serves, exclusive buttons and rematch");
        @(negedge clk_a);
        role_a = 0;
        wait (!link_a && !link_b);
        #30_000_000;
        if (link_a || link_b || a.transmitting || b.transmitting)
            $fatal(1, "Both targets should be idle");
        @(negedge clk_b);
        role_b = 1;
        wait (link_a && link_b);
        down_a = 0;
        up_a = 1;
        wait (state_b.right_y < 200 && state_a.right_y < 200);
        $display("PASS: both targets idle, swapped roles reconnect and exchange inputs");
        game_test_passed = 1;
        $display("PASS: UART input, bidirectional rally, scoring, pause and reconnection");
    end

    initial begin : hdmi_test
        #12_000_000;
        if (hdmi_ready) $fatal(1, "Configured HDMI while HPD was low");
        display_connected = 1;
        wait (hdmi_ready);
        if (!(saw_format && saw_de && saw_hdmi))
            $fatal(1, "Incomplete HDMI configuration transactions");
        display_connected = 0;
        wait (!hdmi_ready);
        display_connected = 1;
        wait (hdmi_ready);
        hdmi_test_passed = 1;
        $display("PASS: HDMI I2C register reads, alternate address and hot-plug recovery");
    end

    initial begin : raster_test
        realtime first_line, sync_start, first_frame;
        #100;
        video_reset = 0;
        @(posedge video_hs);
        first_line = $realtime;
        @(negedge video_hs);
        if ($realtime - first_line != 400) $fatal(1, "Wrong horizontal sync width");
        @(posedge video_hs);
        if ($realtime - first_line != 16500) $fatal(1, "Wrong horizontal period");
        @(posedge video_vs);
        sync_start = $realtime;
        @(negedge video_vs);
        if ($realtime - sync_start != 82500) $fatal(1, "Wrong vertical sync width");
        @(posedge video_tick);
        first_frame = $realtime;
        @(posedge video_tick);
        if ($realtime - first_frame != 12375000) $fatal(1, "Wrong frame period");
        video_test_passed = 1;
        $display("PASS: 720p raster timing");
    end

    initial begin
        wait (game_test_passed && hdmi_test_passed && video_test_passed);
        $display("PONG_TEST_PASS");
        $finish;
    end

    initial begin
        #3_200_000_000;
        $fatal(1, "Timeout (game=%b HDMI=%b video=%b)",
               game_test_passed, hdmi_test_passed, video_test_passed);
    end
endmodule

