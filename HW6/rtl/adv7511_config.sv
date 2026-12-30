module adv7511_config #(
    parameter int CLK_HZ = 74_250_000,
    parameter int POLL_MS = 50
) (
    input  logic clk, reset,
    inout  wire hdmi_scl, hdmi_sda,
    output logic configured
);
    localparam int POLL_TICKS = (CLK_HZ / 1000) * POLL_MS;
    localparam logic [4:0] LAST_REGISTER = 23;
    typedef enum logic [2:0] {PAUSE, CHECK_HPD, WAIT_HPD, WRITE_REG, WAIT_WRITE} phase_t;
    phase_t phase;
    logic [$clog2(POLL_TICKS + 1)-1:0] timer;
    logic [4:0] index;
    logic alternate_address;
    logic [7:0] result;
    logic scl_low, sda_low, done, error;
    wire check_hpd = phase == CHECK_HPD;
    wire launch_request = phase == CHECK_HPD || phase == WRITE_REG;
    wire [15:0] command = check_hpd ? 16'h4200 : setup_register(index);

    assign hdmi_scl = scl_low ? 1'b0 : 1'bz;
    assign hdmi_sda = sda_low ? 1'b0 : 1'bz;

    function automatic logic [15:0] setup_register(input logic [4:0] step);
        case (step)
            0:  return 16'h4110; // power up, use external HS/VS unchanged
            1:  return 16'h9803; // vendor fixed registers
            2:  return 16'h9ae0;
            3:  return 16'h9c30;
            4:  return 16'h9d61;
            5:  return 16'ha2a4;
            6:  return 16'ha3a4;
            7:  return 16'he0d0;
            8:  return 16'hf900;
            9:  return 16'h1501; // ID 1, separate syncs and SDR 4:2:2
            10: return 16'h16b8; // 4:2:2 output, 8-bit channels, style 1
            11: return 16'h4808; // right-justified, Cb/Cr D[23:16], Y D[15:8]
            12: return 16'h1800; // keep YCbCr through the datapath
            13: return 16'h3540; // internal DE timing for 720p, guide Table 33
            14: return 16'h36d9;
            15: return 16'h370a;
            16: return 16'h3800;
            17: return 16'h392d;
            18: return 16'h3a00;
            19: return 16'h1703; // 16:9, enable internal DE
            20: return 16'h5520; // AVI InfoFrame: YCbCr 4:2:2
            21: return 16'h56a0; // BT.709, 16:9
            22: return 16'h4410; // enable AVI, disable audio InfoFrame
            23: return 16'haf06; // HDMI mode
            default: return 16'h4110;
        endcase
    endfunction

    i2c_controller #(.CLK_HZ(CLK_HZ), .MAX_WRITE(2)) bus (
        .clk, .reset, .start(launch_request),
        .address(alternate_address ? 7'h3d : 7'h39),
        .write_count(check_hpd ? 2'd1 : 2'd2), .write_data(command),
        .read_one(check_hpd), .read_data(result), .done, .error,
        .scl(hdmi_scl), .sda(hdmi_sda), .scl_low, .sda_low
    );

    always_ff @(posedge clk) begin
        if (reset) begin
            phase <= PAUSE;
            index <= 0;
            timer <= 0;
            configured <= 0;
            alternate_address <= 0;
        end else begin
            case (phase)
                PAUSE: if (timer == POLL_TICKS - 1) begin
                    timer <= 0;
                    phase <= CHECK_HPD;
                end else begin
                    timer <= timer + 1'b1;
                end
                CHECK_HPD: phase <= WAIT_HPD;
                WAIT_HPD: if (done) begin
                    phase <= PAUSE;
                    if (error || !result[6]) begin
                        configured <= 0;
                        if (error)
                            alternate_address <= !alternate_address;
                    end else if (!configured) begin
                        index <= 0;
                        phase <= WRITE_REG;
                    end
                end
                WRITE_REG: phase <= WAIT_WRITE;
                WAIT_WRITE: if (done) begin
                    if (error || index == LAST_REGISTER) begin
                        configured <= !error;
                        phase <= PAUSE;
                    end else begin
                        index <= index + 1'b1;
                        phase <= WRITE_REG;
                    end
                end
                default: phase <= PAUSE;
            endcase
        end
    end
endmodule
