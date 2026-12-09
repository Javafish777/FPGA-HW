library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity button_debounce is
    generic (
        CLK_FREQ_HZ : positive := 100_000_000;
        DEBOUNCE_MS : positive := 20
    );
    port (
        clk      : in  std_logic;
        reset    : in  std_logic;
        button_i : in  std_logic;
        press_o  : out std_logic
    );
end entity;

architecture rtl of button_debounce is
    constant LIMIT : positive := (CLK_FREQ_HZ / 1000) * DEBOUNCE_MS;
    signal sync_a, sync_b : std_logic := '0';
    attribute ASYNC_REG : string;
    attribute ASYNC_REG of sync_a, sync_b : signal is "TRUE";
    signal stable         : std_logic := '0';
    signal count          : natural range 0 to LIMIT := 0;
    signal press_reg      : std_logic := '0';
begin
    process(clk)
    begin
        if rising_edge(clk) then
            sync_a <= button_i;
            sync_b <= sync_a;
            press_reg <= '0';

            if reset = '1' then
                sync_a <= '0';
                sync_b <= '0';
                stable <= '0';
                count <= 0;
                press_reg <= '0';
            elsif sync_b = stable then
                count <= 0;
            elsif count = LIMIT - 1 then
                stable <= sync_b;
                count <= 0;
                if sync_b = '1' then
                    press_reg <= '1';
                end if;
            else
                count <= count + 1;
            end if;
        end if;
    end process;
    press_o <= press_reg;
end architecture;
