module pong_node #(
    parameter int CLK_HZ = 74_250_000,
    parameter int LINK_TIMEOUT_MS = 40
) (
    input  logic clk, reset, controller, clear, frame_tick,
    input  logic up, down, serve, fast_mode, fixed_speed, two_balls, blue_enable,
    inout  wire game_rxtx,
    output pong_pkg::game_state_t view_state,
    output logic link_up,
    output wire transmitting, receiving
);
    import pong_pkg::*;
    localparam int LINK_TICKS = (CLK_HZ / 1000) * LINK_TIMEOUT_MS;
    logic [$clog2(LINK_TICKS + 1)-1:0] timer;
    logic valid;
    logic [2:0] buttons;
    game_state_t snapshot, local_state;
    logic previous_controller;
    always_ff @(posedge clk)
        previous_controller <= controller;
    wire restart = reset || previous_controller != controller;
    assign view_state = controller ? local_state : snapshot;

    uart_link #(.CLK_HZ(CLK_HZ)) bus (
        .clk, .reset(restart), .controller, .game_rxtx, .valid, .transmitting, .receiving,
        .state_out(local_state), .state_in(snapshot),
        .buttons_out({serve, up, down}), .buttons_in(buttons)
    );

    pong_game physics (
        .clk, .reset(restart || !controller), .clear, .frame_tick, .link_up, .serve({buttons[2], serve}),
        .fast_mode, .fixed_speed, .two_balls, .blue_enable,
        .left_up(up), .left_down(down),
        .right_up(buttons[1]), .right_down(buttons[0]),
        .game(local_state)
    );

    always_ff @(posedge clk) begin
        if (restart) begin
            timer <= 0;
            link_up <= 0;
        end else if (valid) begin
            timer <= 0;
            link_up <= 1;
        end else if (link_up) begin
            if (timer == LINK_TICKS - 1)
                link_up <= 0;
            else
                timer <= timer + 1'b1;
        end
    end
endmodule
