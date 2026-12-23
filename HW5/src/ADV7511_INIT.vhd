library IEEE;
use IEEE.STD_LOGIC_1164.ALL;
use IEEE.NUMERIC_STD.ALL;

-- ADV7511 main-register I2C initializer for EGO-XZ7.
-- I2C is open-drain: the FPGA drives only LOW or releases the line ('Z').
entity ADV7511_INIT is
    generic (
        G_STARTUP_WAIT_CYCLES : positive := 25_000_000; -- 250 ms at 100 MHz
        G_I2C_HALF_PERIOD     : positive := 500         -- 5 us at 100 MHz
    );
    port (
        CLK_100M  : in    std_logic;
        RESET     : in    std_logic;
        HDMI_SCL  : inout std_logic;
        HDMI_SDA  : inout std_logic;
        INIT_DONE : out   std_logic;
        INIT_ERR  : out   std_logic
    );
end entity ADV7511_INIT;

architecture RTL of ADV7511_INIT is
    type reg_pair_t is record
        address : std_logic_vector(7 downto 0);
        data    : std_logic_vector(7 downto 0);
    end record;

    type reg_table_t is array (natural range <>) of reg_pair_t;

    -- HDMI mode, 8-bit YCbCr 4:2:2 input, Style 1, right-justified.
    -- The ADV7511 CSC converts BT.709 limited-range YCbCr to RGB 4:4:4.
    -- 640x480 DE is generated internally by the transmitter.
    constant INIT_TABLE : reg_table_t(0 to 48) := (
         0 => (x"D6", x"C0"), -- HPD override: force HPD high (per selected setup)
         1 => (x"41", x"10"), -- power up
         2 => (x"98", x"03"),
         3 => (x"9A", x"E0"),
         4 => (x"9C", x"30"),
         5 => (x"9D", x"61"),
         6 => (x"A2", x"A4"),
         7 => (x"A3", x"A4"),
         8 => (x"E0", x"D0"),
         9 => (x"F9", x"00"),
        10 => (x"BA", x"60"), -- input clock delay = 0
        11 => (x"15", x"01"), -- YCbCr 4:2:2, separate syncs, 16-bit bus for 8-bit components
        12 => (x"16", x"38"), -- 4:4:4 output, 8-bit input, Style 1
        13 => (x"48", x"08"), -- right-justified Style-1 input mapping
        14 => (x"17", x"61"), -- DE generator enabled; active-low H/V sync
        15 => (x"35", x"24"), -- Hsync-to-DE delay setting for 640x480
        16 => (x"36", x"23"), -- Vsync-to-DE delay setting for 640x480
        17 => (x"37", x"05"), -- DE width[11:7]
        18 => (x"38", x"00"), -- DE width[6:0] => 640 pixels
        19 => (x"39", x"1E"), -- DE height[11:4]
        20 => (x"3A", x"00"), -- DE height[3:0] => 480 lines
        21 => (x"3C", x"01"),
        22 => (x"AF", x"06"), -- HDMI mode (bit 1 = 1; fixed bit 2 = 1)
        23 => (x"1A", x"24"), -- CSC update hold; retain A2[12:8] = 0x04
        24 => (x"18", x"C7"), -- CSC enable, scale x4, A1[12:8] = 0x07
        25 => (x"19", x"34"), -- A1 = 0x0734
        26 => (x"1B", x"AD"), -- A2[7:0], A2 = 0x04AD
        27 => (x"1C", x"00"),
        28 => (x"1D", x"00"), -- A3 = 0x0000
        29 => (x"1E", x"1C"),
        30 => (x"1F", x"1B"), -- A4 = 0x1C1B
        31 => (x"20", x"1D"),
        32 => (x"21", x"DC"), -- B1 = 0x1DDC
        33 => (x"22", x"04"),
        34 => (x"23", x"AD"), -- B2 = 0x04AD
        35 => (x"24", x"1F"),
        36 => (x"25", x"24"), -- B3 = 0x1F24
        37 => (x"26", x"01"),
        38 => (x"27", x"35"), -- B4 = 0x0135
        39 => (x"28", x"00"),
        40 => (x"29", x"00"), -- C1 = 0x0000
        41 => (x"2A", x"04"),
        42 => (x"2B", x"AD"), -- C2 = 0x04AD
        43 => (x"2C", x"08"),
        44 => (x"2D", x"7C"), -- C3 = 0x087C
        45 => (x"2E", x"1B"),
        46 => (x"2F", x"77"), -- C4 = 0x1B77
        47 => (x"1A", x"04"), -- release CSC update; apply at next Vsync
        48 => (x"AF", x"06")  -- ensure HDMI mode remains selected
    );

    type state_t is (
        WAIT_POWER,
        START_IDLE, START_CONDITION, START_CLOCK_LOW,
        BIT_SETUP, BIT_RISE, BIT_FALL,
        ACK_SETUP, ACK_RISE, ACK_SAMPLE,
        STOP_SETUP, STOP_RISE, STOP_RELEASE,
        COMPLETE, FAILED
    );

    signal state          : state_t := WAIT_POWER;
    signal wait_count     : natural range 0 to G_STARTUP_WAIT_CYCLES := 0;
    signal half_count     : natural range 0 to G_I2C_HALF_PERIOD - 1 := 0;
    signal reg_index      : natural range 0 to INIT_TABLE'high := 0;
    signal byte_index     : natural range 0 to 2 := 0;
    signal bit_index      : natural range 0 to 7 := 7;
    signal tx_byte        : std_logic_vector(7 downto 0) := (others => '0');

    signal device_address : std_logic_vector(7 downto 0) := x"72";
    signal tried_alt_addr : std_logic := '0';
    signal retry_address  : std_logic := '0';
    signal stop_with_error: std_logic := '0';

    signal scl_drive_low  : std_logic := '0';
    signal sda_drive_low  : std_logic := '0';
    signal init_done_i    : std_logic := '0';
    signal init_err_i     : std_logic := '0';
begin
    -- Open-drain outputs. Board-level pull-ups are required.
    HDMI_SCL <= '0' when scl_drive_low = '1' else 'Z';
    HDMI_SDA <= '0' when sda_drive_low = '1' else 'Z';

    INIT_DONE <= init_done_i;
    INIT_ERR  <= init_err_i;

    process(CLK_100M)
    begin
        if rising_edge(CLK_100M) then
            if RESET = '1' then
                state           <= WAIT_POWER;
                wait_count      <= 0;
                half_count      <= 0;
                reg_index       <= 0;
                byte_index      <= 0;
                bit_index       <= 7;
                tx_byte         <= (others => '0');
                device_address  <= x"72"; -- 7-bit address 0x39 + write bit
                tried_alt_addr  <= '0';
                retry_address   <= '0';
                stop_with_error <= '0';
                scl_drive_low   <= '0';
                sda_drive_low   <= '0';
                init_done_i     <= '0';
                init_err_i      <= '0';
            elsif state = WAIT_POWER then
                if wait_count < G_STARTUP_WAIT_CYCLES then
                    wait_count <= wait_count + 1;
                else
                    state <= START_IDLE;
                end if;
            elsif state = COMPLETE or state = FAILED then
                null;
            else
                if half_count = G_I2C_HALF_PERIOD - 1 then
                    half_count <= 0;
                    case state is
                        when START_IDLE =>
                            scl_drive_low <= '0';
                            sda_drive_low <= '0';
                            state <= START_CONDITION;

                        when START_CONDITION =>
                            -- SDA falls while SCL is high: I2C START.
                            scl_drive_low <= '0';
                            sda_drive_low <= '1';
                            state <= START_CLOCK_LOW;

                        when START_CLOCK_LOW =>
                            scl_drive_low <= '1';
                            sda_drive_low <= '1';
                            byte_index <= 0;
                            bit_index <= 7;
                            tx_byte <= device_address;
                            state <= BIT_SETUP;

                        when BIT_SETUP =>
                            scl_drive_low <= '1';
                            if tx_byte(bit_index) = '0' then
                                sda_drive_low <= '1';
                            else
                                sda_drive_low <= '0';
                            end if;
                            state <= BIT_RISE;

                        when BIT_RISE =>
                            scl_drive_low <= '0';
                            state <= BIT_FALL;

                        when BIT_FALL =>
                            scl_drive_low <= '1';
                            if bit_index = 0 then
                                sda_drive_low <= '0'; -- release for ACK
                                state <= ACK_SETUP;
                            else
                                bit_index <= bit_index - 1;
                                state <= BIT_SETUP;
                            end if;

                        when ACK_SETUP =>
                            scl_drive_low <= '1';
                            sda_drive_low <= '0';
                            state <= ACK_RISE;

                        when ACK_RISE =>
                            scl_drive_low <= '0';
                            state <= ACK_SAMPLE;

                        when ACK_SAMPLE =>
                            -- Sample the slave while SCL is high.
                            scl_drive_low <= '1';
                            if HDMI_SDA = '0' then
                                if byte_index = 0 then
                                    byte_index <= 1;
                                    bit_index <= 7;
                                    tx_byte <= INIT_TABLE(reg_index).address;
                                    state <= BIT_SETUP;
                                elsif byte_index = 1 then
                                    byte_index <= 2;
                                    bit_index <= 7;
                                    tx_byte <= INIT_TABLE(reg_index).data;
                                    state <= BIT_SETUP;
                                else
                                    state <= STOP_SETUP;
                                end if;
                            else
                                -- The strap pin selects 0x72 or 0x7A.
                                -- Try the alternate address once on the first
                                -- address-byte NACK, then stop on any error.
                                if byte_index = 0 and reg_index = 0 and
                                   tried_alt_addr = '0' then
                                    tried_alt_addr <= '1';
                                    retry_address <= '1';
                                    state <= STOP_SETUP;
                                else
                                    stop_with_error <= '1';
                                    state <= STOP_SETUP;
                                end if;
                            end if;

                        when STOP_SETUP =>
                            scl_drive_low <= '1';
                            sda_drive_low <= '1';
                            state <= STOP_RISE;

                        when STOP_RISE =>
                            scl_drive_low <= '0';
                            sda_drive_low <= '1';
                            state <= STOP_RELEASE;

                        when STOP_RELEASE =>
                            -- SDA rises while SCL is high: I2C STOP.
                            scl_drive_low <= '0';
                            sda_drive_low <= '0';
                            if stop_with_error = '1' then
                                init_err_i <= '1';
                                state <= FAILED;
                            elsif retry_address = '1' then
                                retry_address <= '0';
                                device_address <= x"7A"; -- 7-bit address 0x3D + write bit
                                state <= START_IDLE;
                            elsif reg_index = INIT_TABLE'high then
                                init_done_i <= '1';
                                state <= COMPLETE;
                            else
                                reg_index <= reg_index + 1;
                                state <= START_IDLE;
                            end if;

                        when others =>
                            state <= FAILED;
                            init_err_i <= '1';
                    end case;
                else
                    half_count <= half_count + 1;
                end if;
            end if;
        end if;
    end process;
end architecture RTL;
