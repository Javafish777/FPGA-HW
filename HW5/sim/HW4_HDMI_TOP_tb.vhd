library ieee;
use ieee.std_logic_1164.all;

entity HW4_HDMI_TOP_tb is
end entity;

architecture sim of HW4_HDMI_TOP_tb is
    signal clk : std_logic := '0';
    signal btn_l, btn_r, btn_c, btn_u : std_logic := '0';
    signal leds : std_logic_vector(7 downto 0);
    signal data : std_logic_vector(23 downto 0);
    signal pixel_clk, hsync, vsync, scl, sda : std_logic;
begin
    clk <= not clk after 5 ns;
    scl <= 'H';
    sda <= 'H';

    dut : entity work.HW4_HDMI_TOP
        generic map (
            G_SIMULATION => true,
            G_GAME_CLOCK_HZ => 2_000_000,
            G_I2C_STARTUP_WAIT_CYCLES => 32,
            G_I2C_HALF_PERIOD_CYCLES => 4
        )
        port map (
            CLK_100M => clk, BTNL => btn_l, BTNR => btn_r,
            BTNC => btn_c, BTNU => btn_u, SW0 => '0', LED => leds,
            HDMI_D => data, HDMI_HSYNC => hsync, HDMI_VSYNC => vsync,
            HDMI_CLK => pixel_clk, HDMI_SCL => scl, HDMI_SDA => sda
        );

    sync_check : process
        variable first_edge : time;
    begin
        wait until falling_edge(hsync);
        first_edge := now;
        wait until rising_edge(hsync);
        assert now - first_edge = 96 * 40 ns report "Wrong HSYNC width" severity failure;
        wait until falling_edge(hsync);
        assert now - first_edge = 800 * 40 ns report "Wrong total line width" severity failure;

        wait until falling_edge(vsync);
        first_edge := now;
        wait until rising_edge(vsync);
        assert now - first_edge = 2 * 800 * 40 ns report "Wrong VSYNC width" severity failure;
        wait until falling_edge(vsync);
        assert now - first_edge = 525 * 800 * 40 ns report "Wrong total frame height" severity failure;
        wait;
    end process;

    stimulus : process
        procedure tap(signal button : out std_logic) is
        begin
            button <= '1';
            wait for 3 ms;
            button <= '0';
            wait for 3 ms;
        end procedure;

        procedure expect_led(value : std_logic_vector(7 downto 0); timeout : time) is
        begin
            if leds /= value then wait until leds = value for timeout; end if;
            assert leds = value report "Wrong board LED pattern" severity failure;
        end procedure;

        procedure start_frame(variable pixel : out natural) is
        begin
            -- VSYNC rises at the first pixel of line 492, 33 lines before y=0.
            wait until rising_edge(vsync);
            for i in 1 to 33 * 800 loop
                wait until rising_edge(pixel_clk);
            end loop;
            pixel := 0;
        end procedure;

        procedure check_pixel(variable pixel : inout natural; x, y : natural;
                              expected : std_logic_vector(23 downto 0)) is
            constant target : natural := y * 800 + x;
        begin
            assert target >= pixel report "Pixel checkpoints must be in scan order" severity failure;
            for i in pixel to target loop
                wait until rising_edge(pixel_clk);
            end loop;
            pixel := target + 1;
            assert data = expected
                report "Pixel (" & integer'image(x) & "," & integer'image(y) & ") expected " &
                       to_hstring(expected) & ", got " & to_hstring(data)
                severity failure;
        end procedure;

        variable pixel : natural;
    begin
        expect_led(x"42", 10 us);
        start_frame(pixel);
        check_pixel(pixel, 32, 24, x"84E100");
        check_pixel(pixel, 33, 24, x"7CE100");
        check_pixel(pixel, 558, 292, x"873E00");
        check_pixel(pixel, 650, 292, x"801000");
        check_pixel(pixel, 100, 481, x"801000");

        tap(btn_c);
        expect_led(x"01", 1 ms);
        start_frame(pixel);
        check_pixel(pixel, 558, 292, x"6FE200");
        check_pixel(pixel, 559, 292, x"84E200");

        tap(btn_r);
        expect_led(x"02", 35 ms);
        wait for 500 us;
        start_frame(pixel);
        check_pixel(pixel, 490, 292, x"6FE200");
        check_pixel(pixel, 558, 292, x"873E00");

        tap(btn_l);
        expect_led(x"01", 1 ms);
        start_frame(pixel);
        check_pixel(pixel, 422, 30, x"53BC00");
        check_pixel(pixel, 558, 103, x"8A3200");
        check_pixel(pixel, 564, 103, x"53BC00"); -- right score changed from 0 to 1
        check_pixel(pixel, 490, 292, x"873E00");

        wait for 100 ms;
        start_frame(pixel);
        check_pixel(pixel, 558, 292, x"6FE200"); -- scorer serves again
        tap(btn_c);
        expect_led(x"42", 1 ms);
        start_frame(pixel);
        check_pixel(pixel, 558, 292, x"873E00");

        report "HW4 HDMI sync, pixels, scoring and scorer service passed";
        std.env.finish;
    end process;

    watchdog : process
    begin
        wait for 350 ms;
        assert false report "HW4 HDMI simulation timed out" severity failure;
        wait;
    end process;
end architecture;
