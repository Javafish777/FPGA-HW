module i2c_target #(
    parameter logic [6:0] ADDRESS = 7'h42,
    parameter int WRITE_BYTES = 6
) (
    input  logic clk, reset,
    input  wire scl, sda,
    output logic sda_low,
    input  logic [7:0] response,
    output logic [WRITE_BYTES*8-1:0] packet,
    output logic packet_valid
);
    (* ASYNC_REG = "TRUE" *) logic [1:0] scl_sync = '1, sda_sync = '1;
    logic scl_previous = 1, sda_previous = 1;
    wire rising_scl = !scl_previous && scl_sync[1];
    wire falling_scl = scl_previous && !scl_sync[1];
    wire start_seen = scl_sync[1] && scl_previous && sda_previous && !sda_sync[1];
    wire stop_seen = scl_sync[1] && scl_previous && !sda_previous && sda_sync[1];

    typedef enum logic [2:0] {IDLE, RECEIVE, ACK_SETUP, ACK_CLOCK, SEND, IGNORE} phase_t;
    phase_t phase, after_ack;
    logic [2:0] bit_index;
    logic address_byte, full_packet;
    logic [$clog2(WRITE_BYTES + 1)-1:0] byte_index;
    logic [7:0] shift_in, shift_out;
    logic [WRITE_BYTES*8-1:0] pending_packet;
    wire [7:0] received_byte = {shift_in[6:0], sda_sync[1]};

    always_ff @(posedge clk) begin
        scl_sync <= {scl_sync[0], scl};
        sda_sync <= {sda_sync[0], sda};
        scl_previous <= scl_sync[1];
        sda_previous <= sda_sync[1];
    end

    always_ff @(posedge clk) begin
        packet_valid <= 0;
        if (reset) begin
            phase <= IDLE;
            after_ack <= IDLE;
            sda_low <= 0;
            address_byte <= 1;
            full_packet <= 0;
            byte_index <= 0;
            bit_index <= 0;
            shift_in <= 0;
            shift_out <= 0;
            pending_packet <= 0;
            packet <= 0;
        end else if (start_seen) begin
            phase <= RECEIVE;
            address_byte <= 1;
            full_packet <= 0;
            byte_index <= 0;
            bit_index <= 0;
            sda_low <= 0;
        end else if (stop_seen) begin
            if (full_packet) begin
                packet <= pending_packet;
                packet_valid <= 1;
            end
            full_packet <= 0;
            phase <= IDLE;
            sda_low <= 0;
        end else begin
            case (phase)
                RECEIVE: if (rising_scl) begin
                    shift_in <= received_byte;
                    bit_index <= bit_index + 1'b1;
                    if (bit_index == 7) begin
                        phase <= ACK_SETUP;
                        after_ack <= RECEIVE;
                        if (address_byte) begin
                            address_byte <= 0;
                            if (received_byte[7:1] != ADDRESS)
                                phase <= IGNORE;
                            else if (received_byte[0]) begin
                                shift_out <= response;
                                after_ack <= SEND;
                            end
                        end else begin
                            pending_packet <= (pending_packet << 8) | received_byte;
                            if (byte_index == WRITE_BYTES - 1) begin
                                full_packet <= 1;
                                after_ack <= IGNORE;
                            end else begin
                                byte_index <= byte_index + 1'b1;
                            end
                        end
                    end
                end
                ACK_SETUP: if (falling_scl) begin
                    sda_low <= 1;
                    phase <= ACK_CLOCK;
                end
                ACK_CLOCK: if (falling_scl) begin
                    phase <= after_ack;
                    sda_low <= after_ack == SEND && !shift_out[7];
                    bit_index <= 7;
                    if (after_ack != SEND)
                        bit_index <= 0;
                end
                SEND: if (falling_scl) begin
                    if (bit_index == 0) begin
                        sda_low <= 0; // The controller terminates the single-byte read.
                        phase <= IGNORE;
                    end else begin
                        bit_index <= bit_index - 1'b1;
                        sda_low <= !shift_out[bit_index - 1'b1];
                    end
                end
                default: ;
            endcase
        end
    end
endmodule
