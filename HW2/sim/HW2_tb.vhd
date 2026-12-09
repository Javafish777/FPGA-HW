library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity HW2_tb is
end entity;

architecture sim of HW2_tb is
    constant CLOCK_PERIOD : time := 10 ns;
    constant PWM_FRAME    : time := 19 * CLOCK_PERIOD;
    constant KEY_SETTLE   : positive := 84;

    signal clk              : std_logic := '0';
    signal reset            : std_logic := '1';
    signal btn              : std_logic_vector(3 downto 0) := (others => '0');
    signal led              : std_logic;
    signal default_reset    : std_logic := '1';
    signal default_led      : std_logic;
    signal default_verified : std_logic := '0';
begin
    clk <= not clk after CLOCK_PERIOD / 2;

    -- 19 ticks per PWM frame: the first three of 16 slots get an extra tick.
    accelerated : entity work.HW2
        generic map (CLK_FREQ_HZ => 6_403, PWM_FREQ_HZ => 330, MAX_BRIGHTNESS => 15)
        port map (clk => clk, reset => reset, btn => btn, led => led);

    board_defaults : entity work.HW2
        port map (clk => clk, reset => default_reset, btn => "0000", led => default_led);

    default_pwm_check : process
        variable first_rise : time;
    begin
        wait for 40 ns;
        default_reset <= '0';
        wait until rising_edge(default_led);
        first_rise := now;
        wait until falling_edge(default_led);
        assert now - first_rise = 391 * CLOCK_PERIOD
            report "Unexpected first nonzero duty at default settings" severity failure;
        wait until rising_edge(default_led);
        assert now - first_rise = 1 ms
            report "Default PWM frequency is not 1 kHz" severity failure;
        default_verified <= '1';
        report "Default 1 kHz PWM period and first duty passed.";
        wait;
    end process;

    stimulus : process
        procedure wait_clocks(count : positive) is
        begin
            for tick in 1 to count loop
                wait until falling_edge(clk);
            end loop;
        end procedure;

        procedure apply_reset is
        begin
            btn   <= (others => '0');
            reset <= '1';
            wait_clocks(4);
            assert led = '0' report "Reset did not turn off the LED" severity failure;
            reset <= '0';
        end procedure;

        procedure press(key : natural) is
        begin
            btn(key) <= '1';
            wait_clocks(KEY_SETTLE);
            btn(key) <= '0';
            wait_clocks(KEY_SETTLE);
        end procedure;

        procedure check_steady(expected : std_logic; clocks : positive) is
        begin
            for tick in 1 to clocks loop
                wait_clocks(1);
                assert led = expected report "LED did not stay at its endpoint" severity failure;
            end loop;
        end procedure;

        procedure measure_pwm(variable on_time : out time) is
            variable start_time : time;
        begin
            wait until rising_edge(led);
            start_time := now;
            wait until falling_edge(led);
            on_time := now - start_time;
            wait until rising_edge(led);
            assert now - start_time = PWM_FRAME
                report "PWM frame length changed or dropped a pulse" severity failure;
        end procedure;

        procedure check_blink(half_period : time) is
            variable start_time : time;
        begin
            wait until rising_edge(led);
            start_time := now;
            wait until falling_edge(led);
            assert abs ((now - start_time) - half_period) < PWM_FRAME
                report "Blink duration or full-on duty is incorrect" severity failure;
        end procedure;

        variable held_duty : time;
        variable new_duty  : time;
    begin
        apply_reset;
        wait_clocks(55);

        -- A short U pulse must not switch the breathing effect to blinking.
        btn(0) <= '1';
        wait_clocks(20);
        btn(0) <= '0';
        wait_clocks(15);

        -- A held D press generates one event. PWM keeps its period and duty.
        btn(3) <= '1';
        wait_clocks(KEY_SETTLE);
        measure_pwm(held_duty);
        for frame in 1 to 8 loop
            measure_pwm(new_duty);
            assert new_duty = held_duty report "Duty changed while paused" severity failure;
        end loop;
        btn(3) <= '0';
        wait_clocks(KEY_SETTLE);
        press(3);
        measure_pwm(new_duty);
        assert new_duty > held_duty report "Breathing did not resume" severity failure;

        apply_reset;
        press(0); -- breathing -> blinking, initially off
        check_steady('0', 190);
        check_blink(16 * 25 * CLOCK_PERIOD);
        press(1);
        check_blink(16 * 12 * CLOCK_PERIOD);
        press(2);
        press(2);
        check_blink(16 * 50 * CLOCK_PERIOD);

        press(0); -- blinking -> fade and hold
        measure_pwm(new_duty);
        assert new_duty > 0 ns and new_duty < PWM_FRAME
            report "Fade mode did not produce an intermediate brightness" severity failure;
        wait_clocks(780);
        check_steady('1', 3 * 19);
        press(0); -- fade and hold -> breathing
        measure_pwm(new_duty);
        assert new_duty > 0 ns and new_duty < PWM_FRAME
            report "Mode button did not return to breathing" severity failure;
        apply_reset;

        report "Buttons, PWM hold, three speeds, mode cycling, and reset passed.";
        if default_verified = '0' then
            wait until default_verified = '1';
        end if;
        std.env.finish;
    end process;

    watchdog : process
    begin
        wait for 9 ms;
        assert false report "HW2 testbench timed out" severity failure;
        wait;
    end process;
end architecture;
