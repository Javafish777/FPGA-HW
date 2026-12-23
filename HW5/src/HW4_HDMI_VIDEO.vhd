library ieee;
use ieee.std_logic_1164.all;
use work.hw4_display_types.all;

entity HW4_HDMI_VIDEO is
    port (
        pixel_clk : in std_logic;
        ready     : in std_logic;
        game      : in game_display_t;
        data      : out std_logic_vector(23 downto 0);
        hsync     : out std_logic := '1';
        vsync     : out std_logic := '1'
    );
end entity;

architecture rtl of HW4_HDMI_VIDEO is
    constant H_ACTIVE : natural := 640;
    constant H_FRONT  : natural := 16;
    constant H_SYNC   : natural := 96;
    constant H_TOTAL  : natural := 800;
    constant V_ACTIVE : natural := 480;
    constant V_FRONT  : natural := 10;
    constant V_SYNC   : natural := 2;
    constant V_TOTAL  : natural := 525;

    subtype ycbcr_t is std_logic_vector(23 downto 0);
    subtype glyph_t is std_logic_vector(0 to 34);
    constant BLANK        : ycbcr_t := x"108080";
    constant BACKGROUND   : ycbcr_t := x"24867B";
    constant HEADER       : ycbcr_t := x"2B8979";
    constant CARD         : ycbcr_t := x"328A77";
    constant MUTED        : ycbcr_t := x"B08A78";
    constant WHITE        : ycbcr_t := x"E1847C";
    constant LEFT_COLOR   : ycbcr_t := x"B79C47";
    constant RIGHT_COLOR  : ycbcr_t := x"BC539F";
    constant COURT        : ycbcr_t := x"3E876C";
    constant COURT_EDGE   : ycbcr_t := x"A38469";
    constant COURT_MARK   : ycbcr_t := x"748564";
    constant BALL_COLOR   : ycbcr_t := x"E26F84";

    signal x : natural range 0 to H_TOTAL - 1 := 0;
    signal y : natural range 0 to V_TOTAL - 1 := 0;
    signal frame : game_display_t := MENU_DISPLAY;
    signal y_c_data : std_logic_vector(15 downto 0) := x"8010";

    function glyph(letter : character) return glyph_t is
    begin
        case letter is
            when '0' => return "01110100011001110101110011000101110";
            when '1' => return "00100011000010000100001000010001110";
            when '2' => return "01110100010000100010001000100011111";
            when '3' => return "11110000010000101110000010000111110";
            when '4' => return "00010001100101010010111110001000010";
            when '5' => return "11111100001000011110000010000111110";
            when '6' => return "01110100001000011110100011000101110";
            when '7' => return "11111000010001000100010000100001000";
            when '8' => return "01110100011000101110100011000101110";
            when 'A' => return "01110100011000111111100011000110001";
            when 'B' => return "11110100011000111110100011000111110";
            when 'C' => return "01110100011000010000100001000101110";
            when 'D' => return "11110100011000110001100011000111110";
            when 'E' => return "11111100001000011110100001000011111";
            when 'F' => return "11111100001000011110100001000010000";
            when 'G' => return "01110100011000010111100011000101111";
            when 'H' => return "10001100011000111111100011000110001";
            when 'I' => return "01110001000010000100001000010001110";
            when 'L' => return "10000100001000010000100001000011111";
            when 'M' => return "10001110111010110101100011000110001";
            when 'N' => return "10001110011010110011100011000110001";
            when 'O' => return "01110100011000110001100011000101110";
            when 'P' => return "11110100011000111110100001000010000";
            when 'R' => return "11110100011000111110101001001010001";
            when 'S' => return "01111100001000001110000010000111110";
            when 'T' => return "11111001000010000100001000010000100";
            when 'U' => return "10001100011000110001100011000101110";
            when 'V' => return "10001100011000110001100010101000100";
            when 'W' => return "10001100011000110101101011010101010";
            when 'Y' => return "10001100010101000100001000010000100";
            when others => return (others => '0');
        end case;
    end function;

    function inside_box(x, y, x0, y0, x1, y1 : integer) return boolean is
    begin
        return x >= x0 and x < x1 and y >= y0 and y < y1;
    end function;

    function text_at(x, y, x0, y0 : integer; size : positive;
                     label_text : string) return boolean is
        variable column : natural range 0 to 5;
        variable row : natural range 0 to 6;
        variable index : natural range 0 to 639;
        variable bits : glyph_t;
    begin
        if not inside_box(x, y, x0, y0, x0 + label_text'length * 6 * size, y0 + 7 * size) then
            return false;
        end if;
        index := (x - x0) / size;
        column := index mod 6;
        if column = 5 then return false; end if;
        row := (y - y0) / size;
        bits := glyph(label_text(label_text'low + index / 6));
        return bits(row * 5 + column) = '1';
    end function;

    function difficulty_text(value : difficulty_t) return string is
    begin
        case value is
            when EASY   => return "EASY  ";
            when NORMAL => return "NORMAL";
            when HARD   => return "HARD  ";
        end case;
    end function;

    function speed_text(value : speed_t) return string is
    begin
        case value is
            when SLOW   => return "SLOW  ";
            when MEDIUM => return "MEDIUM";
            when FAST   => return "FAST  ";
        end case;
    end function;

    function status_text(state : game_display_t) return string is
    begin
        case state.phase is
            when MENU => return "READY       ";
            when PLAY => return "RALLY       ";
            when SERVE =>
                if state.player = LEFT_PLAYER then return "LEFT SERVE  "; end if;
                return "RIGHT SERVE ";
            when POINT =>
                if state.player = LEFT_PLAYER then return "LEFT POINT  "; end if;
                return "RIGHT POINT ";
            when VICTORY =>
                if state.player = LEFT_PLAYER then return "LEFT WINS   "; end if;
                return "RIGHT WINS  ";
        end case;
    end function;

    function score_text(score : natural) return string is
    begin
        return (1 => character'val(character'pos('0') + score));
    end function;

    function paint(x, y : natural; state : game_display_t) return ycbcr_t is
        variable ball_x : integer range 82 to 558;
        variable side_color : ycbcr_t;
    begin
        if x >= H_ACTIVE or y >= V_ACTIVE then return BLANK; end if;

        if state.player = LEFT_PLAYER then
            side_color := LEFT_COLOR;
        else
            side_color := RIGHT_COLOR;
        end if;

        if y < 72 then
            if text_at(x, y, 32, 24, 4, "LED PING PONG") then return WHITE; end if;
            if text_at(x, y, 422, 30, 2, status_text(state)) then
                if state.phase = MENU or state.phase = PLAY then return MUTED; end if;
                return side_color;
            end if;
            if y >= 70 then return COURT_MARK; end if;
            return HEADER;
        end if;

        if inside_box(x, y, 32, 88, 304, 160) then
            if x < 38 or text_at(x, y, 58, 110, 4, "LEFT") or
               text_at(x, y, 248, 103, 6, score_text(state.score_l)) then
                return LEFT_COLOR;
            end if;
            return CARD;
        end if;
        if inside_box(x, y, 336, 88, 608, 160) then
            if x >= 602 or text_at(x, y, 362, 110, 4, "RIGHT") or
               text_at(x, y, 552, 103, 6, score_text(state.score_r)) then
                return RIGHT_COLOR;
            end if;
            return CARD;
        end if;

        if inside_box(x, y, 32, 180, 608, 404) then
            if state.phase = SERVE or state.phase = PLAY then
                ball_x := 82 + (7 - state.ball) * 68;
                if inside_box(x, y, ball_x - 10, 286, ball_x + 10, 298) or
                   inside_box(x, y, ball_x - 6, 282, ball_x + 6, 302) then
                    return BALL_COLOR;
                end if;
            end if;
            if inside_box(x, y, 54, 260, 66, 324) then return LEFT_COLOR; end if;
            if inside_box(x, y, 574, 260, 586, 324) then return RIGHT_COLOR; end if;
            if not inside_box(x, y, 36, 184, 604, 400) then return COURT_EDGE; end if;
            if x >= 318 and x < 322 and y mod 16 < 8 then return COURT_MARK; end if;
            return COURT;
        end if;

        if state.phase = MENU then
            if text_at(x, y, 32, 425, 2, "LEVEL") or text_at(x, y, 222, 425, 2, "SPEED") then
                return MUTED;
            end if;
            if text_at(x, y, 104, 425, 2, difficulty_text(state.difficulty)) or
               text_at(x, y, 294, 425, 2, speed_text(state.speed)) or
               text_at(x, y, 476, 425, 2, "BTNC START") then
                return WHITE;
            end if;
            if text_at(x, y, 32, 450, 2, "BTNL LEVEL   BTNR SPEED") then return MUTED; end if;
        else
            if text_at(x, y, 32, 425, 2, "BTNL") then return LEFT_COLOR; end if;
            if text_at(x, y, 560, 425, 2, "BTNR") then return RIGHT_COLOR; end if;
            if text_at(x, y, 266, 425, 2, "BTNC MENU") then return MUTED; end if;
        end if;

        return BACKGROUND;
    end function;
begin
    process(pixel_clk)
        variable color : ycbcr_t;
    begin
        if falling_edge(pixel_clk) then
            if ready = '0' then
                x <= 0;
                y <= 0;
                frame <= MENU_DISPLAY;
                hsync <= '1';
                vsync <= '1';
                y_c_data <= x"8010";
            else
                -- Latch one coherent game snapshot in vertical blanking.
                if x = 0 and y = V_ACTIVE then
                    frame <= game;
                end if;

                color := paint(x, y, frame);
                -- Each horizontal color edge is even-aligned, including
                -- glyphs. Adjacent pixels therefore already share chroma.
                if x mod 2 = 0 then
                    y_c_data <= color(15 downto 8) & color(23 downto 16);
                else
                    y_c_data <= color(7 downto 0) & color(23 downto 16);
                end if;
                hsync <= '0' when x >= H_ACTIVE + H_FRONT and x < H_ACTIVE + H_FRONT + H_SYNC else '1';
                vsync <= '0' when y >= V_ACTIVE + V_FRONT and y < V_ACTIVE + V_FRONT + V_SYNC else '1';

                if x = H_TOTAL - 1 then
                    x <= 0;
                    if y = V_TOTAL - 1 then y <= 0; else y <= y + 1; end if;
                else
                    x <= x + 1;
                end if;
            end if;
        end if;
    end process;

    data <= y_c_data & x"00";
end architecture;
