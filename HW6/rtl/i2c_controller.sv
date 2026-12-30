module i2c_controller #(
    parameter int CLK_HZ = 74_250_000,
    parameter int BUS_HZ = 50_000,
    parameter int MAX_WRITE = 6
) (
    input  logic clk, reset,
    input  logic start,
    input  logic [6:0] address,
    input  logic [$clog2(MAX_WRITE + 1)-1:0] write_count,
    input  logic [MAX_WRITE*8-1:0] write_data, // MSB byte first
    input  logic read_one,
    output logic [7:0] read_data,
    output logic done, error,
    input  wire scl, sda,
    output logic scl_low, sda_low
);
    localparam int QUARTER = (CLK_HZ + 4*BUS_HZ - 1) / (4*BUS_HZ);
    logic [((QUARTER > 1) ? $clog2(QUARTER) : 1)-1:0] divider;
    (* ASYNC_REG = "TRUE" *) logic [1:0] scl_sync, sda_sync;

    typedef enum logic [3:0] {
        IDLE, START_HOLD, BIT_SETUP, BIT_RISE, BIT_SAMPLE, BIT_FALL,
        RESTART_SETUP, RESTART_RISE, RESTART_START,
        STOP_SETUP, STOP_RISE, STOP_RELEASE, STOP_WAIT
    } phase_t;
    phase_t phase;
    logic [3:0] bit_index;
    logic [7:0] tx;
    logic [MAX_WRITE*8-1:0] remaining_data;
    logic [$clog2(MAX_WRITE + 1)-1:0] remaining_count;
    logic [6:0] target_address;
    logic request_read, read_address, receiving;

    always_ff @(posedge clk) begin
        scl_sync <= {scl_sync[0], scl};
        sda_sync <= {sda_sync[0], sda};
    end

    always_ff @(posedge clk) begin
        if (reset) begin
            phase <= IDLE;
            divider <= '0;
            scl_low <= 0;
            sda_low <= 0;
            done <= 0;
            error <= 0;
            read_data <= 0;
            bit_index <= 0;
            tx <= 0;
            remaining_data <= 0;
            remaining_count <= 0;
            target_address <= 0;
            request_read <= 0;
            read_address <= 0;
            receiving <= 0;
        end else begin
            done <= 0;
            if (phase == IDLE) begin
                divider <= 0;
                if (start) begin
                    error <= !scl_sync[1] || !sda_sync[1];
                    if (!scl_sync[1] || !sda_sync[1]) begin
                        done <= 1;
                    end else begin
                        remaining_count <= write_count;
                        remaining_data <= write_data;
                        request_read <= read_one;
                        target_address <= address;
                        read_address <= read_one && write_count == 0;
                        tx <= {address, (read_one && write_count == 0)};
                        receiving <= 0;
                        bit_index <= 0;
                        read_data <= 0;
                        sda_low <= 1;
                        phase <= START_HOLD;
                    end
                end
            end else if (divider == QUARTER - 1) begin
                divider <= 0;
                case (phase)
                    START_HOLD: begin
                        scl_low <= 1;
                        phase <= BIT_SETUP;
                    end
                    BIT_SETUP: begin
                        sda_low <= !receiving && bit_index != 8 && !tx[7];
                        phase <= BIT_RISE;
                    end
                    BIT_RISE: begin
                        scl_low <= 0;
                        phase <= BIT_SAMPLE;
                    end
                    BIT_SAMPLE: begin
                        if (!scl_sync[1])
                            error <= 1;
                        else if (receiving && bit_index != 8)
                            read_data <= {read_data[6:0], sda_sync[1]};
                        else if (!receiving && bit_index == 8)
                            error <= sda_sync[1];
                        phase <= BIT_FALL;
                    end
                    BIT_FALL: begin
                        scl_low <= 1;
                        if (error) begin
                            phase <= STOP_SETUP;
                        end else if (bit_index != 8) begin
                            bit_index <= bit_index + 1'b1;
                            tx <= {tx[6:0], 1'b0};
                            phase <= BIT_SETUP;
                        end else if (receiving) begin
                            phase <= STOP_SETUP;
                        end else if (read_address) begin
                            receiving <= 1;
                            bit_index <= 0;
                            phase <= BIT_SETUP;
                        end else if (remaining_count != 0) begin
                            tx <= remaining_data[MAX_WRITE*8-1 -: 8];
                            remaining_data <= remaining_data << 8;
                            remaining_count <= remaining_count - 1'b1;
                            bit_index <= 0;
                            phase <= BIT_SETUP;
                        end else if (request_read) begin
                            phase <= RESTART_SETUP;
                        end else begin
                            phase <= STOP_SETUP;
                        end
                    end
                    RESTART_SETUP: begin
                        sda_low <= 0;
                        phase <= RESTART_RISE;
                    end
                    RESTART_RISE: begin
                        scl_low <= 0;
                        phase <= RESTART_START;
                    end
                    RESTART_START: begin
                        if (scl_sync[1] && sda_sync[1]) begin
                            sda_low <= 1;
                            read_address <= 1;
                            bit_index <= 0;
                            tx <= {target_address, 1'b1};
                            phase <= START_HOLD;
                        end else begin
                            error <= 1;
                            scl_low <= 1;
                            phase <= STOP_SETUP;
                        end
                    end
                    STOP_SETUP: begin
                        sda_low <= 1;
                        phase <= STOP_RISE;
                    end
                    STOP_RISE: begin
                        scl_low <= 0;
                        phase <= STOP_RELEASE;
                    end
                    STOP_RELEASE: begin
                        if (!scl_sync[1])
                            error <= 1;
                        sda_low <= 0;
                        phase <= STOP_WAIT;
                    end
                    STOP_WAIT: begin
                        if (!sda_sync[1])
                            error <= 1;
                        done <= 1;
                        phase <= IDLE;
                    end
                    default: phase <= IDLE;
                endcase
            end else begin
                divider <= divider + 1'b1;
            end
        end
    end
endmodule
