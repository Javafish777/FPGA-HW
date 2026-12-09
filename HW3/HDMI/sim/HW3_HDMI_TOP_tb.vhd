library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity HW3_HDMI_TOP_tb is
end entity;

architecture sim of HW3_HDMI_TOP_tb is
    signal clk_100m : std_logic := '0';
    signal btnc     : std_logic := '1';
    signal btnu     : std_logic := '0';
    signal hdmi_d   : std_logic_vector(23 downto 0);
    signal hsync    : std_logic;
    signal vsync    : std_logic;
    signal hdmi_clk : std_logic;
    signal hdmi_scl : std_logic := 'Z';
    signal hdmi_sda : std_logic := 'Z';
    signal hdmi_int : std_logic := '1';
    signal led0     : std_logic;
    signal led1     : std_logic;
begin
    clk_100m <= not clk_100m after 5 ns;
    hdmi_scl <= 'H';
    hdmi_sda <= 'H';

    dut : entity work.HW3_HDMI_TOP
        generic map (
            G_SIMULATION              => true,
            G_I2C_STARTUP_WAIT_CYCLES => 100,
            G_I2C_HALF_PERIOD_CYCLES  => 5
        )
        port map (
            CLK_100M  => clk_100m,
            BTNC      => btnc,
            BTNU      => btnu,
            HDMI_D    => hdmi_d,
            HDMI_HSYNC=> hsync,
            HDMI_VSYNC=> vsync,
            HDMI_CLK  => hdmi_clk,
            HDMI_SCL  => hdmi_scl,
            HDMI_SDA  => hdmi_sda,
            HDMI_INT  => hdmi_int,
            LED0      => led0,
            LED1      => led1
        );

    sync_check : process
        variable sync_start : time;
    begin
        wait until falling_edge(hsync);
        sync_start := now;
        wait until rising_edge(hsync);
        assert now - sync_start = 96 * 40 ns report "Incorrect HSYNC width" severity failure;
        wait until falling_edge(hsync);
        assert now - sync_start = 800 * 40 ns report "Incorrect line period" severity failure;

        wait until falling_edge(vsync);
        sync_start := now;
        wait until rising_edge(vsync);
        assert now - sync_start = 2 * 800 * 40 ns report "Incorrect VSYNC width" severity failure;
        wait until falling_edge(vsync);
        assert now - sync_start = 525 * 800 * 40 ns report "Incorrect frame period" severity failure;
        report "HSYNC and VSYNC checks passed.";
        wait;
    end process;

    stimulus : process
        procedure check_pixel_pair(
            constant expected_even : std_logic_vector(23 downto 0);
            constant expected_odd  : std_logic_vector(23 downto 0);
            constant scenario      : string
        ) is
        begin
            -- HSYNC rises at x=752. The next line begins 48 pixel clocks later.
            -- x=160 lies in red in three-bar mode and orange in six-bar mode.
            loop
                wait until rising_edge(hsync);
                for i in 0 to 48 + 160 loop
                    wait until rising_edge(hdmi_clk);
                end loop;
                exit when hdmi_d /= x"801000"; -- skip vertical blanking
            end loop;
            assert hdmi_d = expected_even report scenario & ": incorrect Cb/Y at x=160" severity failure;
            wait until rising_edge(hdmi_clk);
            assert hdmi_d = expected_odd report scenario & ": incorrect Cr/Y at x=161" severity failure;
        end procedure;

        constant RED_CB_Y    : std_logic_vector(23 downto 0) := x"663F00";
        constant RED_CR_Y    : std_logic_vector(23 downto 0) := x"F03F00";
        constant ORANGE_CB_Y : std_logic_vector(23 downto 0) := x"558D00";
        constant ORANGE_CR_Y : std_logic_vector(23 downto 0) := x"C68D00";
    begin
        wait for 100 ns;
        btnc <= '0';
        check_pixel_pair(RED_CB_Y, RED_CR_Y, "Default three-bar mode");
        assert led0 = '0' and led1 = '1' report "Missing I2C NACK indication" severity failure;

        btnu <= '1';
        wait for 1 ms;
        btnu <= '0';
        check_pixel_pair(RED_CB_Y, RED_CR_Y, "Short pulse ignored");

        btnu <= '1';
        wait for 21 ms;
        check_pixel_pair(ORANGE_CB_Y, ORANGE_CR_Y, "First press selects six bars");
        wait for 21 ms;
        check_pixel_pair(ORANGE_CB_Y, ORANGE_CR_Y, "Held button does not repeat");

        btnu <= '0';
        wait for 21 ms;
        btnu <= '1';
        wait for 21 ms;
        check_pixel_pair(RED_CB_Y, RED_CR_Y, "Second press selects three bars");
        report "Mode, Style 1 pixel data, and I2C NACK checks passed.";
        std.env.finish;
    end process;

    watchdog : process
    begin
        wait for 120 ms;
        assert false report "Testbench timed out" severity failure;
        wait;
    end process;
end architecture;
