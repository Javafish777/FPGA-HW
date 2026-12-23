library ieee;
use ieee.std_logic_1164.all;
use work.hw4_display_types.all;

library unisim;
use unisim.vcomponents.all;

entity HW4_HDMI_TOP is
    generic (
        G_SIMULATION              : boolean := false;
        G_GAME_CLOCK_HZ           : positive := 25_155_000;
        G_I2C_STARTUP_WAIT_CYCLES : positive := 25_000_000;
        G_I2C_HALF_PERIOD_CYCLES  : positive := 500
    );
    port (
        CLK_100M : in std_logic;
        BTNL     : in std_logic;
        BTNR     : in std_logic;
        BTNC     : in std_logic;
        BTNU     : in std_logic;
        SW0      : in std_logic;
        LED      : out std_logic_vector(7 downto 0);

        HDMI_D     : out std_logic_vector(23 downto 0);
        HDMI_HSYNC : out std_logic;
        HDMI_VSYNC : out std_logic;
        HDMI_CLK   : out std_logic;
        HDMI_SCL   : inout std_logic;
        HDMI_SDA   : inout std_logic
    );
end entity;

architecture rtl of HW4_HDMI_TOP is
    signal pixel_clk, locked : std_logic := '0';
    signal lock_meta, video_ready : std_logic := '0';
    signal hdmi_reset_meta, hdmi_reset : std_logic := '0';
    attribute ASYNC_REG : string;
    attribute ASYNC_REG of lock_meta, video_ready, hdmi_reset_meta, hdmi_reset : signal is "TRUE";
    signal game_display : game_display_t;
begin
    gen_sim_clock : if G_SIMULATION generate
        signal divide : std_logic := '0';
    begin
        process(CLK_100M)
        begin
            if rising_edge(CLK_100M) then
                divide <= not divide;
                if divide = '1' then
                    pixel_clk <= not pixel_clk;
                end if;
            end if;
        end process;
        locked <= '1';
        HDMI_CLK <= pixel_clk;
    end generate;

    gen_board_clock : if not G_SIMULATION generate
        signal clock_raw, feedback, feedback_buf : std_logic;
    begin
        -- Same 25.155 MHz 640x480 clock as the HW3 HDMI design.
        mmcm : MMCME2_BASE
            generic map (
                CLKIN1_PERIOD => 10.0, CLKFBOUT_MULT_F => 10.125,
                CLKOUT0_DIVIDE_F => 40.250, DIVCLK_DIVIDE => 1
            )
            port map (
                CLKIN1 => CLK_100M, CLKFBIN => feedback_buf,
                CLKFBOUT => feedback, CLKFBOUTB => open,
                CLKOUT0 => clock_raw, CLKOUT0B => open,
                CLKOUT1 => open, CLKOUT1B => open,
                CLKOUT2 => open, CLKOUT2B => open,
                CLKOUT3 => open, CLKOUT3B => open,
                CLKOUT4 => open, CLKOUT5 => open, CLKOUT6 => open,
                LOCKED => locked, PWRDWN => '0', RST => '0'
            );
        feedback_buffer : BUFG port map (I => feedback, O => feedback_buf);
        pixel_buffer : BUFG port map (I => clock_raw, O => pixel_clk);

        -- The ADV7511 samples the data and sync pins on the rising edge.
        forward_clock : ODDR
            generic map (DDR_CLK_EDGE => "SAME_EDGE")
            port map (Q => HDMI_CLK, C => pixel_clk, CE => '1',
                      D1 => '1', D2 => '0', R => '0', S => '0');
    end generate;

    process(pixel_clk)
    begin
        if rising_edge(pixel_clk) then
            lock_meta <= locked;
            video_ready <= lock_meta;
        end if;
    end process;

    process(CLK_100M)
    begin
        if rising_edge(CLK_100M) then
            hdmi_reset_meta <= BTNU;
            hdmi_reset <= hdmi_reset_meta;
        end if;
    end process;

    -- Playing and rendering share a pixel clock, so the displayed score
    -- can be sampled once per frame with no asynchronous data crossing.
    game : entity work.HW4_V3
        generic map (CLK_FREQ_HZ => G_GAME_CLOCK_HZ)
        port map (
            clk => pixel_clk, btn_l => BTNL, btn_r => BTNR,
            btn_c => BTNC, sw_accel => SW0, led => LED,
            display_status => game_display
        );

    video : entity work.HW4_HDMI_VIDEO
        port map (
            pixel_clk => pixel_clk, ready => video_ready, game => game_display,
            data => HDMI_D, hsync => HDMI_HSYNC, vsync => HDMI_VSYNC
        );

    transmitter : entity work.ADV7511_INIT
        generic map (
            G_STARTUP_WAIT_CYCLES => G_I2C_STARTUP_WAIT_CYCLES,
            G_I2C_HALF_PERIOD => G_I2C_HALF_PERIOD_CYCLES
        )
        port map (
            CLK_100M => CLK_100M, RESET => hdmi_reset,
            HDMI_SCL => HDMI_SCL, HDMI_SDA => HDMI_SDA,
            INIT_DONE => open, INIT_ERR => open
        );
end architecture;
