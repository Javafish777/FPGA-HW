library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

library UNISIM;
use UNISIM.VComponents.ALL;

-- HW3 V9: EGO-XZ7 HDMI output using the on-board ADV7511.
-- Video timing and ADV7511 initialization are retained from the known V4 baseline.
-- The active picture has three or six full-height color bars with smooth
-- interpolated transitions at the existing color boundaries.
-- ADV7511 input bus: 8-bit YCbCr 4:2:2 Style 1.
entity HW3_HDMI_TOP is
    generic (
        -- Set TRUE only for the supplied testbench (uses a simple /4 clock).
        -- Keep FALSE for the physical EGO-XZ7 board (uses MMCM).
        G_SIMULATION               : boolean := false;
        G_I2C_STARTUP_WAIT_CYCLES  : positive := 25_000_000;
        G_I2C_HALF_PERIOD_CYCLES   : positive := 500
    );
    port (
        CLK_100M : in  std_logic;
        BTNC     : in  std_logic; -- active-high reset
        BTNU     : in  std_logic; -- active-high display mode toggle

        HDMI_D     : out std_logic_vector(23 downto 0);
        HDMI_HSYNC : out std_logic;
        HDMI_VSYNC : out std_logic;
        HDMI_CLK   : out std_logic;
        HDMI_SCL   : inout std_logic;
        HDMI_SDA   : inout std_logic;
        HDMI_INT   : in  std_logic;

        LED0 : out std_logic; -- ADV7511 initialization complete
        LED1 : out std_logic  -- I2C initialization error
    );
end entity HW3_HDMI_TOP;

architecture RTL of HW3_HDMI_TOP is
    constant H_ACTIVE : integer := 640;
    constant H_FRONT  : integer := 16;
    constant H_SYNC   : integer := 96;
    constant H_BACK   : integer := 48;
    constant H_TOTAL  : integer := H_ACTIVE + H_FRONT + H_SYNC + H_BACK;

    constant V_ACTIVE : integer := 480;
    constant V_FRONT  : integer := 10;
    constant V_SYNC   : integer := 2;
    constant V_BACK   : integer := 33;
    constant V_TOTAL  : integer := V_ACTIVE + V_FRONT + V_SYNC + V_BACK;

    signal pixel_clk      : std_logic := '0';
    signal mmcm_locked    : std_logic := '0';
    signal video_reset    : std_logic;
    signal div_count      : unsigned(1 downto 0) := (others => '0');

    signal h_count : integer range 0 to H_TOTAL - 1 := 0;
    signal v_count : integer range 0 to V_TOTAL - 1 := 0;

    signal init_done : std_logic;
    signal init_err  : std_logic;

    -- BTNU synchronizer, debounce and one-shot toggle (20 ms at 100 MHz).
    signal btnu_meta       : std_logic := '0';
    signal btnu_sync       : std_logic := '0';
    signal btnu_stable     : std_logic := '0';
    signal btnu_mode       : std_logic := '0'; -- '0'=RGB, '1'=six colors
    signal btnu_count      : unsigned(20 downto 0) := (others => '0');

    -- BT.709 limited-range Y/Cb/Cr values for the original solid colors.
    -- The base lookup keeps each bar solid away from its boundary.
    function base_bar_ycbcr(x : integer; six_mode : std_logic) return std_logic_vector is
        variable result_value : std_logic_vector(23 downto 0);
    begin
        if six_mode = '0' then
            -- Three equal vertical bars: RED / GREEN / BLUE.
            case x is
                when 0 to 212   => result_value := x"3F66F0"; -- red
                when 213 to 426 => result_value := x"AD2A1A"; -- green
                when 427 to 639 => result_value := x"20F077"; -- blue
                when others     => result_value := x"108080";
            end case;
        else
            -- Six vertical bars: RED / ORANGE / YELLOW / GREEN / CYAN / BLUE.
            case x is
                when 0 to 105   => result_value := x"3F66F0"; -- red
                when 106 to 212 => result_value := x"8D55C6"; -- orange
                when 213 to 319 => result_value := x"D21092"; -- yellow
                when 320 to 426 => result_value := x"AD2A1A"; -- green
                when 427 to 532 => result_value := x"AAA610"; -- cyan
                when 533 to 639 => result_value := x"20F077"; -- blue
                when others     => result_value := x"108080";
            end case;
        end if;
        return result_value;
    end function;

    -- Integer linear interpolation for one 8-bit Y/Cb/Cr component.
    function blend_component(a : integer; b : integer;
                             step_value : integer; span_value : integer)
                             return integer is
    begin
        return (a * (span_value - step_value) +
                b * step_value + span_value / 2) / span_value;
    end function;

    -- Smooth a 48-pixel window centered on each existing color edge
    -- (24 pixels on either side), three times wider than the V8 window.
    -- Outside these windows, the original fixed RGB bar colors are unchanged.
    -- Interpolating Y/Cb/Cr is equivalent to interpolating RGB before the
    -- linear BT.709 conversion, while avoiding a per-pixel RGB matrix.
    function bar_ycbcr(x : integer; six_mode : std_logic) return std_logic_vector is
        variable result_value : std_logic_vector(23 downto 0);
        variable left_color   : std_logic_vector(23 downto 0);
        variable right_color  : std_logic_vector(23 downto 0);
        variable boundary_x   : integer := 0;
        variable left_x       : integer := 0;
        variable step_value   : integer := 0;
        variable active_edge  : boolean := false;
    begin
        result_value := base_bar_ycbcr(x, six_mode);

        for i in 1 to 5 loop
            active_edge := false;
            if six_mode = '0' then
                case i is
                    when 1 => boundary_x := 213; active_edge := true;
                    when 2 => boundary_x := 427; active_edge := true;
                    when others => null;
                end case;
            else
                case i is
                    when 1 => boundary_x := 106; active_edge := true;
                    when 2 => boundary_x := 213; active_edge := true;
                    when 3 => boundary_x := 320; active_edge := true;
                    when 4 => boundary_x := 427; active_edge := true;
                    when 5 => boundary_x := 533; active_edge := true;
                    when others => null;
                end case;
            end if;

            if active_edge and
               x >= boundary_x - 24 and x <= boundary_x + 24 then
                left_x := boundary_x - 24;
                step_value := x - left_x;
                left_color  := base_bar_ycbcr(boundary_x - 1, six_mode);
                right_color := base_bar_ycbcr(boundary_x, six_mode);

                result_value(23 downto 16) :=
                    std_logic_vector(to_unsigned(
                        blend_component(
                            to_integer(unsigned(left_color(23 downto 16))),
                            to_integer(unsigned(right_color(23 downto 16))),
                            step_value, 48), 8));
                result_value(15 downto 8) :=
                    std_logic_vector(to_unsigned(
                        blend_component(
                            to_integer(unsigned(left_color(15 downto 8))),
                            to_integer(unsigned(right_color(15 downto 8))),
                            step_value, 48), 8));
                result_value(7 downto 0) :=
                    std_logic_vector(to_unsigned(
                        blend_component(
                            to_integer(unsigned(left_color(7 downto 0))),
                            to_integer(unsigned(right_color(7 downto 0))),
                            step_value, 48), 8));
            end if;
        end loop;

        return result_value;
    end function;

begin
    ------------------------------------------------------------------------
    -- Pixel clock generation.
    -- Hardware mode: MMCM makes 100 MHz * 10.125 / 40.25 = 25.1553 MHz,
    -- close to the 25.175 MHz 640x480 nominal pixel clock.
    -- Simulation mode: simple divide-by-4 behavioural clock.
    ------------------------------------------------------------------------
    gen_sim_clock : if G_SIMULATION generate
        process(CLK_100M)
        begin
            if rising_edge(CLK_100M) then
                if BTNC = '1' then
                    div_count <= (others => '0');
                    pixel_clk <= '0';
                else
                    if div_count = "01" then
                        div_count <= (others => '0');
                        pixel_clk <= not pixel_clk;
                    else
                        div_count <= div_count + 1;
                    end if;
                end if;
            end if;
        end process;
        mmcm_locked <= '1';
    end generate;

    gen_hw_clock : if not G_SIMULATION generate
        signal mmcm_clkout : std_logic;
        signal mmcm_fb     : std_logic;
        signal mmcm_fb_buf : std_logic;
    begin
        u_mmcm : MMCME2_BASE
            generic map (
                BANDWIDTH          => "OPTIMIZED",
                CLKFBOUT_MULT_F    => 10.125,
                CLKFBOUT_PHASE     => 0.0,
                CLKIN1_PERIOD      => 10.000,
                CLKOUT0_DIVIDE_F   => 40.250,
                CLKOUT0_DUTY_CYCLE => 0.500,
                CLKOUT0_PHASE      => 0.000,
                DIVCLK_DIVIDE      => 1,
                STARTUP_WAIT       => false
            )
            port map (
                CLKIN1    => CLK_100M,
                CLKFBIN   => mmcm_fb_buf,
                CLKFBOUT  => mmcm_fb,
                CLKFBOUTB => open,
                CLKOUT0   => mmcm_clkout,
                CLKOUT0B  => open,
                CLKOUT1   => open,
                CLKOUT2   => open,
                CLKOUT3   => open,
                CLKOUT4   => open,
                CLKOUT5   => open,
                CLKOUT6   => open,
                LOCKED    => mmcm_locked,
                PWRDWN    => '0',
                RST       => BTNC
            );

        u_fb_buf : BUFG
            port map (I => mmcm_fb, O => mmcm_fb_buf);

        u_pixel_buf : BUFG
            port map (I => mmcm_clkout, O => pixel_clk);
    end generate;

    video_reset <= BTNC or not mmcm_locked;
    HDMI_CLK <= pixel_clk;

    ------------------------------------------------------------------------
    -- BTNU: synchronized active-high press, 20 ms debounce, toggle mode
    -- exactly once per press. A second press returns to the original RGB bars.
    ------------------------------------------------------------------------
    process(CLK_100M)
    begin
        if rising_edge(CLK_100M) then
            if BTNC = '1' then
                btnu_meta   <= '0';
                btnu_sync   <= '0';
                btnu_stable <= '0';
                btnu_count  <= (others => '0');
                btnu_mode   <= '0';
            else
                btnu_meta <= BTNU;
                btnu_sync <= btnu_meta;
                if btnu_sync = btnu_stable then
                    btnu_count <= (others => '0');
                elsif btnu_count = to_unsigned(1_999_999, btnu_count'length) then
                    btnu_stable <= btnu_sync;
                    btnu_count  <= (others => '0');
                    if btnu_sync = '1' then
                        btnu_mode <= not btnu_mode;
                    end if;
                else
                    btnu_count <= btnu_count + 1;
                end if;
            end if;
        end if;
    end process;

    ------------------------------------------------------------------------
    -- Raster counters. Update on falling edge so the data and sync outputs
    -- settle before the ADV7511 samples them on the rising edge of HDMI_CLK.
    ------------------------------------------------------------------------
    process(pixel_clk)
    begin
        if falling_edge(pixel_clk) then
            if video_reset = '1' then
                h_count <= 0;
                v_count <= 0;
            else
                if h_count = H_TOTAL - 1 then
                    h_count <= 0;
                    if v_count = V_TOTAL - 1 then
                        v_count <= 0;
                    else
                        v_count <= v_count + 1;
                    end if;
                else
                    h_count <= h_count + 1;
                end if;
            end if;
        end if;
    end process;

    -- Active-low 640x480 separate syncs.
    HDMI_HSYNC <= '0' when
        (h_count >= H_ACTIVE + H_FRONT and
         h_count < H_ACTIVE + H_FRONT + H_SYNC) else '1';

    HDMI_VSYNC <= '0' when
        (v_count >= V_ACTIVE + V_FRONT and
         v_count < V_ACTIVE + V_FRONT + V_SYNC) else '1';

    ------------------------------------------------------------------------
    -- Three or six vertical bars cover the 640x480 active area.
    -- Style-1 4:2:2: even pixels carry averaged Cb; odd pixels carry
    -- averaged Cr. Luma is selected per pixel, including edge interpolation.
    -- Boundary interpolation covers +/-24 pixels around each color edge.
    -- The 4:2:2 chroma pair average remains unchanged.
    ------------------------------------------------------------------------
    process(h_count, v_count, btnu_mode)
        variable ycc_now  : std_logic_vector(23 downto 0);
        variable ycc_pair : std_logic_vector(23 downto 0);
        variable luma     : unsigned(7 downto 0);
        variable chroma   : unsigned(7 downto 0);
        variable pair_x   : integer;
        variable sum_value: integer;
    begin
        luma   := to_unsigned(16, 8);
        chroma := to_unsigned(128, 8);

        if h_count < H_ACTIVE and v_count < V_ACTIVE then
            ycc_now := bar_ycbcr(h_count, btnu_mode);
            luma := unsigned(ycc_now(23 downto 16));

            if (h_count mod 2) = 0 then
                pair_x := h_count + 1;
                if pair_x < H_ACTIVE then
                    ycc_pair := bar_ycbcr(pair_x, btnu_mode);
                    sum_value := to_integer(unsigned(ycc_now(15 downto 8))) +
                                 to_integer(unsigned(ycc_pair(15 downto 8)));
                    chroma := to_unsigned(sum_value / 2, 8);
                else
                    chroma := unsigned(ycc_now(15 downto 8));
                end if;
            else
                pair_x := h_count - 1;
                ycc_pair := bar_ycbcr(pair_x, btnu_mode);
                sum_value := to_integer(unsigned(ycc_pair(7 downto 0))) +
                             to_integer(unsigned(ycc_now(7 downto 0)));
                chroma := to_unsigned(sum_value / 2, 8);
            end if;
        end if;

        HDMI_D(23 downto 16) <= std_logic_vector(chroma);
        HDMI_D(15 downto 8)  <= std_logic_vector(luma);
        HDMI_D(7 downto 0)   <= (others => '0');
    end process;

    ------------------------------------------------------------------------
    -- Initialize the on-board ADV7511 through its I2C control port.
    ------------------------------------------------------------------------
    u_adv7511_init : entity work.ADV7511_INIT
        generic map (
            G_STARTUP_WAIT_CYCLES => G_I2C_STARTUP_WAIT_CYCLES,
            G_I2C_HALF_PERIOD     => G_I2C_HALF_PERIOD_CYCLES
        )
        port map (
            CLK_100M  => CLK_100M,
            RESET     => BTNC,
            HDMI_SCL  => HDMI_SCL,
            HDMI_SDA  => HDMI_SDA,
            INIT_DONE => init_done,
            INIT_ERR  => init_err
        );

    LED0 <= init_done;
    LED1 <= init_err;

    -- HDMI_INT is provided by the board but not required in this
    -- simple fixed-mode initialization sequence.
end architecture RTL;
