// One wire, 8N1, least significant bit first within each byte.
// Frames begin after a quiet interval. A sends tag + state + XOR,
// B replies with tagged buttons + XOR after a turnaround guard.
module uart_link #(
    parameter int CLK_HZ = 74_250_000
) (
    input logic clk, reset, controller,
    input logic [95:0] state_out,
    input logic [2:0] buttons_out,
    output logic [95:0] state_in,
    output logic [2:0] buttons_in,
    output logic valid,
    output wire transmitting, receiving,
    inout wire game_rxtx
);
    import pong_pkg::*;
    localparam int BIT_TICKS = (CLK_HZ + 9_600) / 19_200;
    localparam int QUIET = 12 * BIT_TICKS;
    localparam int GUARD = 16 * BIT_TICKS;
    // Leave room for the turnaround and the entire two-byte response.
    localparam int PERIOD = 48 * BIT_TICKS;
    wire [3:0] tx_last = controller ? 4'd13 : 4'd1;
    wire [3:0] rx_last = controller ? 4'd1 : 4'd13;
    localparam int WIDTH = $clog2(PERIOD + 1);
    (* ASYNC_REG = "TRUE" *) logic [1:0] line_sync = '1;
    logic [WIDTH-1:0] ticks, idle_ticks;
    logic [3:0] bit_index;
    logic [3:0] byte_index;
    logic [111:0] tx_frame, rx_frame;
    logic [7:0] rx_byte;
    logic armed;
    typedef enum logic [1:0] {LISTEN, RECEIVE, TURNAROUND, TRANSMIT} phase_t;
    phase_t phase;
    assign transmitting = phase == TRANSMIT;
    assign receiving = phase == RECEIVE && bit_index == 1;
    wire [9:0] serial_byte = {1'b1, tx_frame[111:104], 1'b0};
    // Release both logic one and idle. The XDC enables weak pull-ups.
    // Register the output enable so bit counter changes cannot glitch the wire.
    logic drive_low = 0;
    always_ff @(posedge clk)
        drive_low <= !reset && transmitting && !serial_byte[bit_index];
    assign game_rxtx = drive_low ? 1'b0 : 1'bz;
    wire [7:0] keys = {INPUT_TAG, buttons_out};
    wire [111:0] received = {rx_frame[103:0], rx_byte};

    function automatic logic [7:0] state_check(input logic [95:0] snapshot);
        return STATE_TAG ^ snapshot[95:88] ^ snapshot[87:80] ^ snapshot[79:72] ^
               snapshot[71:64] ^ snapshot[63:56] ^ snapshot[55:48] ^
                snapshot[47:40] ^ snapshot[39:32] ^ snapshot[31:24] ^
               snapshot[23:16] ^ snapshot[15:8] ^ snapshot[7:0];
    endfunction

    always_ff @(posedge clk) begin
        line_sync <= {line_sync[0], game_rxtx};
        valid <= 0;
        if (reset) begin
            phase <= LISTEN;
            ticks <= 0;
            idle_ticks <= 0;
            bit_index <= 0;
            byte_index <= 0;
            armed <= 0;
            state_in <= INITIAL_STATE;
            buttons_in <= 0;
            rx_frame <= 0;
            rx_byte <= 0;
            tx_frame <= 0;
        end else begin
            case (phase)
                LISTEN: begin
                    if (line_sync[1]) begin
                        if (idle_ticks < PERIOD)
                            idle_ticks <= idle_ticks + 1'b1;
                        if (idle_ticks == QUIET - 1) begin
                            armed <= 1;
                            byte_index <= 0;
                        end
                        if (controller && idle_ticks == PERIOD - 1) begin
                            tx_frame <= {STATE_TAG, state_out, state_check(state_out)};
                            phase <= TRANSMIT;
                            idle_ticks <= 0;
                            ticks <= BIT_TICKS - 1;
                            bit_index <= 0;
                            byte_index <= 0;
                            armed <= 0;
                        end
                    end else begin
                        idle_ticks <= 0;
                        if (armed) begin
                            phase <= RECEIVE;
                            ticks <= BIT_TICKS / 2 - 1;
                            bit_index <= 0;
                        end
                    end
                end
                RECEIVE: if (ticks != 0) begin
                    ticks <= ticks - 1'b1;
                end else begin
                    ticks <= BIT_TICKS - 1;
                    bit_index <= bit_index + 1'b1;
                    if (bit_index == 0) begin
                        if (line_sync[1])
                            phase <= LISTEN;
                    end else if (bit_index < 9) begin
                        rx_byte <= {line_sync[1], rx_byte[7:1]};
                    end else begin
                        phase <= LISTEN;
                        rx_frame <= received;
                        if (!line_sync[1]) begin
                            armed <= 0;
                        end else if (byte_index != rx_last) begin
                            byte_index <= byte_index + 1'b1;
                        end else begin
                            armed <= 0;
                            if (controller) begin
                                if (received[15:11] == INPUT_TAG && received[15:8] == ~rx_byte) begin
                                    buttons_in <= received[10:8];
                                    valid <= 1;
                                end
                            end else if (received[111:104] == STATE_TAG &&
                                         state_check(received[103:8]) == rx_byte) begin
                                state_in <= received[103:8];
                                valid <= 1;
                                phase <= TURNAROUND;
                                ticks <= GUARD - 1;
                            end
                        end
                    end
                end
                TURNAROUND: if (!line_sync[1]) begin
                    phase <= LISTEN;
                end else if (ticks != 0) begin
                    ticks <= ticks - 1'b1;
                end else begin
                    tx_frame <= {keys, ~keys, 96'd0};
                    ticks <= BIT_TICKS - 1;
                    bit_index <= 0;
                    byte_index <= 0;
                    phase <= TRANSMIT;
                end
                TRANSMIT: if (ticks != 0) begin
                    ticks <= ticks - 1'b1;
                end else begin
                    ticks <= BIT_TICKS - 1;
                    if (bit_index == 9) begin
                        bit_index <= 0;
                        byte_index <= byte_index + 1'b1;
                        tx_frame <= tx_frame << 8;
                        if (byte_index == tx_last)
                            phase <= LISTEN;
                    end else begin
                        bit_index <= bit_index + 1'b1;
                    end
                end
            endcase
        end
    end
endmodule
