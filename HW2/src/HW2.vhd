library IEEE;
use IEEE.STD_LOGIC_1164.ALL;

entity HW2 is
    generic (
        CLK_FREQ_HZ    : positive := 100_000_000;
        PWM_FREQ_HZ    : positive := 1_000;
        MAX_BRIGHTNESS : positive := 255
    );
    port (
        clk   : in  std_logic;
        reset : in  std_logic;                    -- C, active high
        btn   : in  std_logic_vector(3 downto 0); -- D, L, R, U
        led   : out std_logic
    );
end entity;

architecture Behavioral of HW2 is
    constant PWM_SLOTS        : positive := MAX_BRIGHTNESS + 1;
    constant PWM_PERIOD_TICKS : natural  := CLK_FREQ_HZ / PWM_FREQ_HZ;
    constant PWM_SLOT_TICKS   : natural  := PWM_PERIOD_TICKS / PWM_SLOTS;
    constant PWM_EXTRA_SLOTS  : natural  := PWM_PERIOD_TICKS mod PWM_SLOTS;

    constant SAMPLE_TICKS     : positive := (CLK_FREQ_HZ - 1) / 1_000 + 1;
    constant STABLE_SAMPLES   : positive := 10;

    type effect_type is (BREATHING, BLINKING, FADE_HOLD);
    type speed_type is (SLOW, NORMAL, FAST);
    type debounce_counts is array (btn'range) of natural range 0 to STABLE_SAMPLES - 1;

    signal reset_sync    : std_logic_vector(1 downto 0) := (others => '1');
    signal reset_active  : std_logic;
    signal btn_meta      : std_logic_vector(btn'range) := (others => '0');
    signal btn_sync      : std_logic_vector(btn'range) := (others => '0');
    signal btn_stable    : std_logic_vector(btn'range) := (others => '0');
    signal btn_press     : std_logic_vector(btn'range) := (others => '0');
    signal btn_count     : debounce_counts := (others => 0);
    signal sample_count  : natural range 0 to SAMPLE_TICKS - 1 := 0;

    signal effect        : effect_type := BREATHING;
    signal speed         : speed_type := NORMAL;
    signal paused        : std_logic := '0';
    signal breath_up     : boolean := true;
    signal brightness    : natural range 0 to MAX_BRIGHTNESS := 0;
    signal blink_count   : natural range 0 to MAX_BRIGHTNESS := 0;
    signal step_count    : natural range 0 to CLK_FREQ_HZ / 128 := 0;

    signal pwm_slot      : natural range 0 to MAX_BRIGHTNESS := 0;
    signal pwm_tick      : natural range 0 to PWM_SLOT_TICKS := 0;
    signal pwm_duty      : natural range 0 to MAX_BRIGHTNESS := 0;

    attribute ASYNC_REG : string;
    attribute ASYNC_REG of reset_sync, btn_meta, btn_sync : signal is "TRUE";

    function step_divisor(level : speed_type) return natural is
    begin
        case level is
            when SLOW   => return CLK_FREQ_HZ / 128;
            when NORMAL => return CLK_FREQ_HZ / 256;
            when FAST   => return CLK_FREQ_HZ / 512;
        end case;
    end function;
begin
    assert PWM_SLOT_TICKS > 0
        report "PWM period must provide at least one clock tick per brightness slot"
        severity failure;

    -- Assert reset asynchronously and release it on the system clock.
    reset_input : process(clk, reset)
    begin
        if reset = '1' then
            reset_sync <= (others => '1');
        elsif rising_edge(clk) then
            reset_sync <= reset_sync(0) & '0';
        end if;
    end process;
    reset_active <= reset_sync(1);

    buttons : process(clk, reset_active)
    begin
        if reset_active = '1' then
            btn_meta     <= (others => '0');
            btn_sync     <= (others => '0');
            btn_stable   <= (others => '0');
            btn_press    <= (others => '0');
            btn_count    <= (others => 0);
            sample_count <= 0;
        elsif rising_edge(clk) then
            btn_meta  <= btn;
            btn_sync  <= btn_meta;
            btn_press <= (others => '0');

            -- A shared 1 ms tick feeds an independent stability count for each key.
            if sample_count = SAMPLE_TICKS - 1 then
                sample_count <= 0;
                for key in btn'range loop
                    if btn_sync(key) = btn_stable(key) then
                        btn_count(key) <= 0;
                    elsif btn_count(key) = STABLE_SAMPLES - 1 then
                        btn_count(key)  <= 0;
                        btn_stable(key) <= btn_sync(key);
                        btn_press(key)  <= btn_sync(key);
                    else
                        btn_count(key) <= btn_count(key) + 1;
                    end if;
                end loop;
            else
                sample_count <= sample_count + 1;
            end if;
        end if;
    end process;

    animation : process(clk, reset_active)
    begin
        if reset_active = '1' then
            effect      <= BREATHING;
            speed       <= NORMAL;
            paused      <= '0';
            breath_up   <= true;
            brightness  <= 0;
            step_count  <= 0;
            blink_count <= 0;
        elsif rising_edge(clk) then
            if btn_press(0) = '1' then
                case effect is
                    when BREATHING => effect <= BLINKING;
                    when BLINKING  => effect <= FADE_HOLD;
                    when FADE_HOLD => effect <= BREATHING;
                end case;
                brightness  <= 0;
                breath_up   <= true;
                step_count  <= 0;
                blink_count <= 0;
            elsif btn_press(1) = '1' or btn_press(2) = '1' then
                if btn_press(1) = '1' then
                    if speed /= FAST then
                        speed <= speed_type'succ(speed);
                    end if;
                elsif speed /= SLOW then
                    speed <= speed_type'pred(speed);
                end if;
                step_count  <= 0;
                blink_count <= 0;
            elsif btn_press(3) = '1' then
                paused <= not paused;
            elsif paused = '0' and (effect /= FADE_HOLD or brightness < MAX_BRIGHTNESS) then
                if step_count >= step_divisor(speed) - 1 then
                    step_count <= 0;
                    case effect is
                        when BREATHING =>
                            if brightness = 0 or (breath_up and brightness < MAX_BRIGHTNESS) then
                                brightness <= brightness + 1;
                                breath_up  <= true;
                            else
                                brightness <= brightness - 1;
                                breath_up  <= false;
                            end if;
                        when BLINKING =>
                            if blink_count = MAX_BRIGHTNESS then
                                blink_count <= 0;
                                if brightness = 0 then
                                    brightness <= MAX_BRIGHTNESS;
                                else
                                    brightness <= 0;
                                end if;
                            else
                                blink_count <= blink_count + 1;
                            end if;
                        when FADE_HOLD =>
                            brightness <= brightness + 1;
                    end case;
                else
                    step_count <= step_count + 1;
                end if;
            end if;
        end if;
    end process;

    pwm_output : process(clk, reset_active)
    begin
        if reset_active = '1' then
            pwm_slot <= 0;
            pwm_tick <= 0;
            pwm_duty <= 0;
            led      <= '0';
        elsif rising_edge(clk) then
            -- Distribute the remaining clock ticks across the first slots of each frame.
            if pwm_tick = PWM_SLOT_TICKS or
               (pwm_tick = PWM_SLOT_TICKS - 1 and pwm_slot >= PWM_EXTRA_SLOTS) then
                pwm_tick <= 0;
                if pwm_slot = MAX_BRIGHTNESS then
                    pwm_slot <= 0;
                    pwm_duty <= brightness;
                else
                    pwm_slot <= pwm_slot + 1;
                end if;
            else
                pwm_tick <= pwm_tick + 1;
            end if;

            -- Latch the duty for each frame and make both brightness endpoints exact.
            if pwm_duty = MAX_BRIGHTNESS or pwm_slot < pwm_duty then
                led <= '1';
            else
                led <= '0';
            end if;
        end if;
    end process;
end architecture;
