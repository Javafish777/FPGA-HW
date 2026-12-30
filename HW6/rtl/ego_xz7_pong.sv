module ego_xz7_pong (
    input  wire clk_100mhz, sw0, sw1, sw2, sw3, sw4,
    input  wire btn_up, btn_down, btn_center, btn_left,
    inout  wire game_rxtx,
    inout  wire hdmi_scl, hdmi_sda,
    output wire hdmi_clk, hdmi_hsync, hdmi_vsync,
    output wire [15:0] hdmi_data,
    output wire led_link, led_hdmi, led_a, led_b, led_tx, led_rx
);
    localparam int PIXEL_HZ = 74_250_000;
    wire clock_in, feedback, feedback_global, pixel_clock_raw, clk, locked;
    (* ASYNC_REG = "TRUE" *) logic [2:0] reset_sync = '1;
    wire reset = reset_sync[2];
    wire fast_mode, fixed_speed, two_balls, blue_enable;
    wire controller, up, down, serve, clear, frame_tick;
    pong_pkg::game_state_t view_state;
    wire transmitting, receiving;
    assign led_a = controller;
    assign led_b = !controller;
    // Stretch activity so it remains visible between frames.
    localparam int HOLD_TICKS = PIXEL_HZ / 10;
    logic [$clog2(HOLD_TICKS+1)-1:0] tx_hold, rx_hold;
    assign led_tx = tx_hold != 0;
    assign led_rx = rx_hold != 0;
    always_ff @(posedge clk) begin
        if (reset) begin
            tx_hold <= 0;
            rx_hold <= 0;
        end else begin
            if (transmitting)
                tx_hold <= HOLD_TICKS;
            else if (tx_hold != 0)
                tx_hold <= tx_hold - 1'b1;
            if (receiving)
                rx_hold <= HOLD_TICKS;
            else if (rx_hold != 0)
                rx_hold <= rx_hold - 1'b1;
        end
    end

    IBUF clock_input (.I(clk_100mhz), .O(clock_in));
    BUFG feedback_buffer (.I(feedback), .O(feedback_global));
    BUFG pixel_buffer (.I(pixel_clock_raw), .O(clk));

    // 100 MHz / 5 * 37.125 / 10 = 74.25 MHz.
    MMCME2_BASE #(
        .CLKIN1_PERIOD(10.0), .DIVCLK_DIVIDE(5), .CLKFBOUT_MULT_F(37.125),
        .CLKOUT0_DIVIDE_F(10.0), .STARTUP_WAIT("FALSE")
    ) pixel_clock_generator (
        .CLKIN1(clock_in), .CLKFBIN(feedback_global), .CLKFBOUT(feedback),
        .CLKOUT0(pixel_clock_raw), .LOCKED(locked), .PWRDWN(1'b0), .RST(1'b0)
    );

    always_ff @(posedge clk or negedge locked) begin
        if (!locked)
            reset_sync <= '1;
        else
            reset_sync <= {reset_sync[1:0], 1'b0};
    end

    // The ADV7511 samples halfway through the FPGA's video data cycle.
    ODDR #(.DDR_CLK_EDGE("SAME_EDGE")) pixel_clock_forward (
        .C(clk), .CE(1'b1), .D1(1'b0), .D2(1'b1), .Q(hdmi_clk),
        .R(1'b0), .S(1'b0)
    );

    pong_button #(.CLK_HZ(PIXEL_HZ)) up_input (.clk, .reset, .raw(btn_up), .pressed(up));
    pong_button #(.CLK_HZ(PIXEL_HZ)) down_input (.clk, .reset, .raw(btn_down), .pressed(down));
    pong_button #(.CLK_HZ(PIXEL_HZ)) role_input (.clk, .reset, .raw(sw0), .pressed(controller));
    pong_button #(.CLK_HZ(PIXEL_HZ)) serve_input (.clk, .reset, .raw(btn_center), .pressed(serve));
    pong_button #(.CLK_HZ(PIXEL_HZ)) clear_input (.clk, .reset, .raw(btn_left), .pressed(clear));

    pong_button #(.CLK_HZ(PIXEL_HZ)) speed_input (.clk, .reset, .raw(sw1), .pressed(fast_mode));
    pong_button #(.CLK_HZ(PIXEL_HZ)) fixed_input (.clk, .reset, .raw(sw2), .pressed(fixed_speed));
    pong_button #(.CLK_HZ(PIXEL_HZ)) dual_input (.clk, .reset, .raw(sw3), .pressed(two_balls));

    pong_button #(.CLK_HZ(PIXEL_HZ)) blue_input (.clk, .reset, .raw(sw4), .pressed(blue_enable));

    pong_node #(.CLK_HZ(PIXEL_HZ)) player (
        .clk, .reset, .controller, .fast_mode, .fixed_speed, .two_balls, .blue_enable, .clear, .frame_tick, .up, .down, .serve,
        .game_rxtx, .view_state, .link_up(led_link), .transmitting, .receiving
    );
    pong_video display (
        .clk, .reset, .view_state, .link_up(led_link), .frame_tick,
        .hsync(hdmi_hsync), .vsync(hdmi_vsync), .video_data(hdmi_data)
    );
    adv7511_config #(.CLK_HZ(PIXEL_HZ)) transmitter (
        .clk, .reset, .hdmi_scl, .hdmi_sda, .configured(led_hdmi)
    );
endmodule

module pong_button #(
    parameter int CLK_HZ = 74_250_000
) (
    input  logic clk, reset, raw,
    output logic pressed
);
    localparam int DEBOUNCE_TICKS = (CLK_HZ / 1000) * 5;
    (* ASYNC_REG = "TRUE" *) logic [1:0] button_sync;
    logic [$clog2(DEBOUNCE_TICKS + 1)-1:0] timer;

    always_ff @(posedge clk) begin
        button_sync <= {button_sync[0], raw};
        if (reset) begin
            pressed <= 0;
            timer <= 0;
        end else if (button_sync[1] == pressed) begin
            timer <= 0;
        end else if (timer == DEBOUNCE_TICKS - 1) begin
            pressed <= button_sync[1];
            timer <= 0;
        end else begin
            timer <= timer + 1'b1;
        end
    end
endmodule
