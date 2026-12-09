library ieee;
use ieee.std_logic_1164.all;

entity HW4_tb_V3 is
end entity;

architecture sim of HW4_tb_V3 is
    constant CLK_PERIOD : time := 100 us;
    constant HIT_WINDOW : time := 19 ms;
    constant POINT_SHOW : time := 11 ms;
    type patterns_t is array (1 to 5) of std_logic_vector(7 downto 0);
    constant LEFT_SCORE : patterns_t := (x"80", x"C0", x"E0", x"F0", x"F8");
    constant RIGHT_SCORE : patterns_t := (x"01", x"03", x"07", x"0F", x"1F");

    signal clk : std_logic := '0';
    signal btn_l, btn_r, btn_c, sw_accel : std_logic := '0';
    signal led : std_logic_vector(7 downto 0);
begin
    clk <= not clk after CLK_PERIOD / 2;

    dut : entity work.HW4_V3
        generic map (
            CLK_FREQ_HZ => 10_000,
            DEBOUNCE_MS => 1,
            EASY_STEP_MS => 18,
            NORMAL_STEP_MS => 13,
            HARD_STEP_MS => 9,
            HIT_WINDOW_MS => HIT_WINDOW / 1 ms,
            POINT_SHOW_MS => POINT_SHOW / 1 ms,
            WIN_SCORE => 5,
            ACCEL_STEP_MS => 3,
            MIN_STEP_MS => 8
        )
        port map (
            clk => clk, btn_l => btn_l, btn_r => btn_r,
            btn_c => btn_c, sw_accel => sw_accel, led => led
        );

    stimulus : process
        procedure tap(signal button : out std_logic) is
        begin
            button <= '1';
            wait for 2 ms;
            button <= '0';
            wait for 2 ms;
        end procedure;

        procedure expect_led(expected : std_logic_vector(7 downto 0); timeout : time) is
        begin
            if led /= expected then
                wait until led = expected for timeout;
            end if;
            assert led = expected
                report "At " & time'image(now) & " expected LED " &
                       to_hstring(expected) & ", got " & to_hstring(led)
                severity failure;
        end procedure;

        variable first_move, arrival : time;
    begin
        wait for 1 ms;
        assert led = x"42" report "Expected default menu" severity failure;
        tap(btn_l);
        assert led = x"82" report "Expected hard difficulty" severity failure;
        tap(btn_l);
        assert led = x"22" report "Expected easy difficulty" severity failure;
        tap(btn_l);
        tap(btn_r);
        assert led = x"44" report "Expected fast speed" severity failure;
        tap(btn_r);
        assert led = x"41" report "Expected slow speed" severity failure;
        tap(btn_r);
        assert led = x"42" report "Expected default selections" severity failure;

        sw_accel <= '1';
        tap(btn_c);
        assert led = x"01" report "Right player should serve from LD0" severity failure;
        tap(btn_l);
        wait for 16 ms;
        assert led = x"01" report "Wrong player started the serve" severity failure;
        tap(btn_r);
        expect_led(x"02", 15 ms);
        first_move := now;
        expect_led(x"04", 15 ms);
        assert now - first_move = 13 ms report "Wrong base speed" severity failure;
        expect_led(x"80", 70 ms);
        tap(btn_l);
        expect_led(x"40", 12 ms);
        first_move := now;
        expect_led(x"20", 12 ms);
        assert now - first_move = 10 ms report "First return should speed up" severity failure;
        expect_led(x"01", 55 ms);
        tap(btn_r);
        expect_led(x"02", 10 ms);
        first_move := now;
        expect_led(x"04", 10 ms);
        assert now - first_move = 8 ms report "Second return should reach the speed floor" severity failure;
        expect_led(x"80", 45 ms);
        tap(btn_l);
        expect_led(x"40", 10 ms);
        first_move := now;
        expect_led(x"20", 10 ms);
        assert now - first_move = 8 ms report "Speed went below the floor" severity failure;
        expect_led(x"01", 45 ms);
        arrival := now;

        -- Right misses after the full window. Left earns a point and serves again.
        expect_led(LEFT_SCORE(1), HIT_WINDOW + 1 ms);
        assert now - arrival = HIT_WINDOW report "Incorrect hit window" severity failure;
        sw_accel <= '0';
        tap(btn_l);
        wait for POINT_SHOW + 10 ms;
        assert led = x"80" report "Left should wait to serve until after scoring" severity failure;
        tap(btn_r);
        wait for 10 ms;
        assert led = x"80" report "Right tried to serve after losing the point" severity failure;
        tap(btn_l);
        expect_led(x"40", 10 ms);
        expect_led(x"01", 50 ms);
        expect_led(LEFT_SCORE(2), HIT_WINDOW + 1 ms);
        first_move := now;
        expect_led(x"80", POINT_SHOW + 1 ms);
        assert now - first_move = POINT_SHOW report "Incorrect point display duration" severity failure;

        -- Right returns the serve. Left swings early, so right scores and serves.
        tap(btn_l);
        expect_led(x"01", 60 ms);
        tap(btn_r);
        expect_led(x"02", 10 ms);
        tap(btn_l);
        assert led = RIGHT_SCORE(1) report "Right scored while trailing; wrong score bar" severity failure;
        wait for POINT_SHOW + 1 ms;
        tap(btn_l);
        wait for 10 ms;
        assert led = x"01" report "Left tried to serve after losing the point" severity failure;
        tap(btn_r);
        expect_led(x"80", 65 ms);
        tap(btn_l);
        expect_led(x"40", 10 ms);
        tap(btn_r);
        assert led = LEFT_SCORE(3) report "Expected left player's third point" severity failure;
        expect_led(x"80", POINT_SHOW + 1 ms);

        for score in 4 to 5 loop
            tap(btn_l);
            expect_led(x"40", 10 ms);
            tap(btn_r);
            assert led = LEFT_SCORE(score) report "Wrong left score bar" severity failure;
            if score < 5 then
                expect_led(x"80", POINT_SHOW + 1 ms);
            end if;
        end loop;

        expect_led(x"F0", POINT_SHOW + 1 ms);
        expect_led(x"00", 251 ms);
        expect_led(x"F0", 251 ms);
        tap(btn_c);
        assert led = x"42" report "Center should return from left victory" severity failure;
        tap(btn_c);

        -- Right wins consecutive points and keeps serving from LD0.
        tap(btn_r);
        expect_led(x"02", 15 ms);
        first_move := now;
        expect_led(x"04", 15 ms);
        assert now - first_move = 13 ms report "New game did not reset speed" severity failure;
        expect_led(x"80", 70 ms);
        tap(btn_l);
        expect_led(x"01", 92 ms);
        tap(btn_r);
        expect_led(x"02", 15 ms);
        first_move := now;
        expect_led(x"04", 15 ms);
        assert now - first_move = 13 ms report "Acceleration should be disabled" severity failure;
        tap(btn_l);
        assert led = RIGHT_SCORE(1) report "New game did not reset the score" severity failure;
        wait for POINT_SHOW + 1 ms;
        assert led = x"01" report "Right should serve after scoring" severity failure;
        for score in 2 to 5 loop
            tap(btn_r);
            expect_led(x"02", 15 ms);
            tap(btn_l);
            assert led = RIGHT_SCORE(score) report "Wrong right score bar" severity failure;
            if score < 5 then
                expect_led(x"01", POINT_SHOW + 1 ms);
            end if;
        end loop;

        expect_led(x"0F", POINT_SHOW + 1 ms);
        expect_led(x"00", 251 ms);
        expect_led(x"0F", 251 ms);
        tap(btn_c);
        assert led = x"42" report "Center should return from right victory" severity failure;

        tap(btn_c);
        tap(btn_r);
        expect_led(x"02", 15 ms);
        tap(btn_c);
        assert led = x"42" report "Center should return during play" severity failure;

        report "HW4 simulation passed: both scorers serve, returns, scoring, acceleration and both victories"
            severity note;
        std.env.finish;
    end process;
end architecture;
