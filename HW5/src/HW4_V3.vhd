library ieee;
use ieee.std_logic_1164.all;

package hw4_display_types is
    type game_state_t is (MENU, SERVE, PLAY, POINT, VICTORY);
    type difficulty_t is (EASY, NORMAL, HARD);
    type speed_t is (SLOW, MEDIUM, FAST);
    type player_t is (LEFT_PLAYER, RIGHT_PLAYER);
    subtype position_t is natural range 0 to 7;

    type game_display_t is record
        phase      : game_state_t;
        difficulty : difficulty_t;
        speed      : speed_t;
        ball       : position_t;
        score_l    : natural range 0 to 8;
        score_r    : natural range 0 to 8;
        player     : player_t;
    end record;

    constant MENU_DISPLAY : game_display_t := (MENU, NORMAL, MEDIUM, 0, 0, 0, RIGHT_PLAYER);
end package;

library ieee;
use ieee.std_logic_1164.all;
use work.hw4_display_types.all;

entity HW4_V3 is
    generic (
        CLK_FREQ_HZ       : positive := 100_000_000;
        DEBOUNCE_MS       : positive := 20;
        EASY_STEP_MS      : positive := 500;
        NORMAL_STEP_MS    : positive := 350;
        HARD_STEP_MS      : positive := 200;
        HIT_WINDOW_MS     : positive := 300;
        POINT_SHOW_MS     : positive := 1200;
        WIN_SCORE         : positive := 5;
        ACCEL_STEP_MS     : positive := 25;
        MIN_STEP_MS       : positive := 100;
        LED_ACTIVE_LOW    : boolean  := false
    );
    port (
        clk      : in  std_logic;
        btn_l    : in  std_logic;
        btn_r    : in  std_logic;
        btn_c    : in  std_logic;
        sw_accel : in  std_logic;
        led      : out std_logic_vector(7 downto 0);
        display_status : out game_display_t := MENU_DISPLAY
    );
end entity;

architecture rtl of HW4_V3 is
    type positions_t is array (player_t) of position_t;
    type score_t is array (player_t) of natural range 0 to WIN_SCORE;

    constant PADDLE : positions_t := (LEFT_PLAYER => 7, RIGHT_PLAYER => 0);
    constant MS_TICKS : positive := CLK_FREQ_HZ / 1000;
    constant BLINK_MS : positive := 250;

    function maximum(a, b : integer) return integer is
    begin
        if a > b then return a; end if;
        return b;
    end function;

    function max_step return positive is
        variable base : positive := EASY_STEP_MS;
    begin
        if NORMAL_STEP_MS > base then base := NORMAL_STEP_MS; end if;
        if HARD_STEP_MS > base then base := HARD_STEP_MS; end if;
        return maximum(base + 150, MIN_STEP_MS);
    end function;

    constant MAX_STEP_MS : positive := max_step;

    signal state : game_state_t := MENU;
    signal difficulty : difficulty_t := NORMAL;
    signal speed_sel : speed_t := MEDIUM;
    signal server, receiver : player_t := RIGHT_PLAYER;
    signal point_winner : player_t := RIGHT_PLAYER;
    signal scores : score_t := (others => 0);

    signal press_l, press_r, press_c : std_logic;
    signal accel_meta, accel_sync : std_logic := '0';
    attribute ASYNC_REG : string;
    attribute ASYNC_REG of accel_meta, accel_sync : signal is "TRUE";

    signal tick_count : natural range 0 to MS_TICKS - 1 := 0;
    signal tick_ms : std_logic := '0';
    signal pos : position_t := PADDLE(RIGHT_PLAYER);
    signal step_ms : positive range MIN_STEP_MS to MAX_STEP_MS :=
        maximum(NORMAL_STEP_MS, MIN_STEP_MS);
    signal step_count : natural range 0 to MAX_STEP_MS - 1 := 0;
    signal hit_elapsed : natural range 0 to HIT_WINDOW_MS - 1 := 0;
    signal point_elapsed : natural range 0 to POINT_SHOW_MS - 1 := 0;
    signal blink_elapsed : natural range 0 to BLINK_MS - 1 := 0;
    signal blink_on : std_logic := '1';
    signal led_pattern : std_logic_vector(7 downto 0);

    function opponent(player : player_t) return player_t is
    begin
        if player = LEFT_PLAYER then return RIGHT_PLAYER; end if;
        return LEFT_PLAYER;
    end function;

    function selected_step(d : difficulty_t; s : speed_t) return positive is
        variable delay_ms : integer;
    begin
        case d is
            when EASY   => delay_ms := EASY_STEP_MS;
            when NORMAL => delay_ms := NORMAL_STEP_MS;
            when HARD   => delay_ms := HARD_STEP_MS;
        end case;
        case s is
            when SLOW   => delay_ms := delay_ms + 150;
            when MEDIUM => null;
            when FAST   => delay_ms := delay_ms - 50;
        end case;
        return maximum(delay_ms, MIN_STEP_MS);
    end function;
begin
    assert CLK_FREQ_HZ mod 1000 = 0
        report "CLK_FREQ_HZ must be a multiple of 1000" severity failure;
    assert WIN_SCORE <= 8
        report "WIN_SCORE must be <= 8 for the LED score bar" severity failure;

    u_btn_l : entity work.button_debounce
        generic map (CLK_FREQ_HZ => CLK_FREQ_HZ, DEBOUNCE_MS => DEBOUNCE_MS)
        port map (clk => clk, reset => '0', button_i => btn_l, press_o => press_l);
    u_btn_r : entity work.button_debounce
        generic map (CLK_FREQ_HZ => CLK_FREQ_HZ, DEBOUNCE_MS => DEBOUNCE_MS)
        port map (clk => clk, reset => '0', button_i => btn_r, press_o => press_r);
    u_btn_c : entity work.button_debounce
        generic map (CLK_FREQ_HZ => CLK_FREQ_HZ, DEBOUNCE_MS => DEBOUNCE_MS)
        port map (clk => clk, reset => '0', button_i => btn_c, press_o => press_c);

    -- Clock enable and SW0 synchronizer. All game logic uses clk.
    process(clk)
    begin
        if rising_edge(clk) then
            accel_meta <= sw_accel;
            accel_sync <= accel_meta;
            tick_ms <= '0';
            if tick_count = MS_TICKS - 1 then
                tick_count <= 0;
                tick_ms <= '1';
            else
                tick_count <= tick_count + 1;
            end if;
        end if;
    end process;

    process(clk)
        variable early_swing, missed_hit : boolean;
        variable receiver_pressed : boolean;
    begin
        if rising_edge(clk) then
            if (state = POINT or state = VICTORY) and tick_ms = '1' then
                if blink_elapsed = BLINK_MS - 1 then
                    blink_elapsed <= 0;
                    blink_on <= not blink_on;
                else
                    blink_elapsed <= blink_elapsed + 1;
                end if;
            end if;

            if press_c = '1' and state /= MENU then
                state <= MENU;
            else
                case state is
                    when MENU =>
                        if press_c = '1' then
                            scores <= (others => 0);
                            step_ms <= selected_step(difficulty, speed_sel);
                            server <= RIGHT_PLAYER;
                            state <= SERVE;
                        else
                            if press_l = '1' then
                                case difficulty is
                                    when EASY   => difficulty <= NORMAL;
                                    when NORMAL => difficulty <= HARD;
                                    when HARD   => difficulty <= EASY;
                                end case;
                            end if;
                            if press_r = '1' then
                                case speed_sel is
                                    when SLOW   => speed_sel <= MEDIUM;
                                    when MEDIUM => speed_sel <= FAST;
                                    when FAST   => speed_sel <= SLOW;
                                end case;
                            end if;
                        end if;

                    when SERVE =>
                        if (server = LEFT_PLAYER and press_l = '1') or
                           (server = RIGHT_PLAYER and press_r = '1') then
                            pos <= PADDLE(server);
                            receiver <= opponent(server);
                            step_count <= 0;
                            hit_elapsed <= 0;
                            state <= PLAY;
                        end if;

                    when PLAY =>
                        receiver_pressed := (receiver = LEFT_PLAYER and press_l = '1') or
                                            (receiver = RIGHT_PLAYER and press_r = '1');
                        early_swing := receiver_pressed and pos /= PADDLE(receiver);
                        missed_hit := tick_ms = '1' and pos = PADDLE(receiver) and
                                      hit_elapsed = HIT_WINDOW_MS - 1;

                        if receiver_pressed and not early_swing then
                            receiver <= opponent(receiver);
                            step_count <= 0;
                            hit_elapsed <= 0;
                            if accel_sync = '1' then
                                step_ms <= maximum(step_ms - ACCEL_STEP_MS, MIN_STEP_MS);
                            end if;
                        elsif early_swing or missed_hit then
                            scores(opponent(receiver)) <= scores(opponent(receiver)) + 1;
                            point_winner <= opponent(receiver);
                            point_elapsed <= 0;
                            blink_elapsed <= 0;
                            blink_on <= '1';
                            state <= POINT;
                        elsif tick_ms = '1' then
                            if pos = PADDLE(receiver) then
                                hit_elapsed <= hit_elapsed + 1;
                            elsif step_count = step_ms - 1 then
                                step_count <= 0;
                                if receiver = LEFT_PLAYER then
                                    pos <= pos + 1;
                                else
                                    pos <= pos - 1;
                                end if;
                            else
                                step_count <= step_count + 1;
                            end if;
                        end if;

                    when POINT =>
                        if tick_ms = '1' then
                            if point_elapsed = POINT_SHOW_MS - 1 then
                                if scores(point_winner) = WIN_SCORE then
                                    blink_elapsed <= 0;
                                    blink_on <= '1';
                                    state <= VICTORY;
                                else
                                    server <= point_winner;
                                    state <= SERVE;
                                end if;
                            else
                                point_elapsed <= point_elapsed + 1;
                            end if;
                        end if;

                    when VICTORY =>
                        null;
                end case;
            end if;
        end if;
    end process;

    process(all)
        variable pattern : std_logic_vector(7 downto 0);
    begin
        pattern := (others => '0');
        case state is
            when MENU =>
                case difficulty is
                    when EASY   => pattern(7 downto 5) := "001";
                    when NORMAL => pattern(7 downto 5) := "010";
                    when HARD   => pattern(7 downto 5) := "100";
                end case;
                case speed_sel is
                    when SLOW   => pattern(2 downto 0) := "001";
                    when MEDIUM => pattern(2 downto 0) := "010";
                    when FAST   => pattern(2 downto 0) := "100";
                end case;
            when SERVE =>
                pattern(PADDLE(server)) := '1';
            when PLAY =>
                pattern(pos) := '1';
            when POINT =>
                if blink_on = '1' then
                    for i in 0 to 7 loop
                        if i < scores(point_winner) then
                            if point_winner = LEFT_PLAYER then
                                pattern(7 - i) := '1';
                            else
                                pattern(i) := '1';
                            end if;
                        end if;
                    end loop;
                end if;
            when VICTORY =>
                if blink_on = '1' then
                    if point_winner = LEFT_PLAYER then pattern := x"F0";
                    else pattern := x"0F"; end if;
                end if;
        end case;
        led_pattern <= pattern;
    end process;

    led <= not led_pattern when LED_ACTIVE_LOW else led_pattern;

    display_status.phase <= state;
    display_status.difficulty <= difficulty;
    display_status.speed <= speed_sel;
    display_status.ball <= PADDLE(server) when state = SERVE else pos;
    display_status.score_l <= 0 when state = MENU else scores(LEFT_PLAYER);
    display_status.score_r <= 0 when state = MENU else scores(RIGHT_PLAYER);
    with state select display_status.player <=
        server when SERVE,
        receiver when PLAY,
        point_winner when POINT | VICTORY,
        RIGHT_PLAYER when MENU;
end architecture;
