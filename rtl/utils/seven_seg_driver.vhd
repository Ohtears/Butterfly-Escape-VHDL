library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.game_types_pkg.all;

entity seven_seg_driver is
    Port (
        clk         : in  std_logic;
        reset_n     : in  std_logic;
        game_state  : in  game_state_t;  -- 2-bit state
        degree      : in  integer range -90 to 90;
        score       : in  integer range 0 to 99;
        time_passed : in  integer range 0 to 99;
        HEX5        : out std_logic_vector(6 downto 0);
        HEX4        : out std_logic_vector(6 downto 0);
        HEX3        : out std_logic_vector(6 downto 0);
        HEX2        : out std_logic_vector(6 downto 0);
        HEX1        : out std_logic_vector(6 downto 0);
        HEX0        : out std_logic_vector(6 downto 0)
    );
end seven_seg_driver;

architecture rtl of seven_seg_driver is

    -- Define states for readability
    type state_type is (Init, Game, Win, Lose);
    signal current_state : state_type;

    -- Helper function: convert character to 7-segment encoding
    function to_7seg_char(c : character) return std_logic_vector is
        variable seg : std_logic_vector(6 downto 0);
    begin
        case c is
            when '0' => seg := "1000000";
            when '1' => seg := "1111001";
            when '2' => seg := "0100100";
            when '3' => seg := "0110000";
            when '4' => seg := "0011001";
            when '5' => seg := "0010010";
            when '6' => seg := "0000010";
            when '7' => seg := "1111000";
            when '8' => seg := "0000000";
            when '9' => seg := "0010000";
            when 'A' => seg := "0001000";
            when 'B' => seg := "0000011";
            when 'C' => seg := "1000110";
            when 'D' => seg := "0100001";
            when 'E' => seg := "0000110";
            when 'F' => seg := "0001110";
            when 'L' => seg := "1000111";
            when 'O' => seg := "1000000";
            when 'S' => seg := "0010010";
            when 'r' => seg := "0101111";
            when 'd' => seg := "0100001";
            when ' ' => seg := "1111111"; -- blank
            when others => seg := "1111111";
        end case;
        return seg;
    end function;

begin
    --------------------------------------------------------------
    -- Seven segment display logic
    --------------------------------------------------------------
    process(current_state, degree, score, time_passed)
        variable deg_abs : integer;
    begin
        case current_state is

            --------------------------------------------------
            when Init =>
                HEX5 <= to_7seg_char('A');
                HEX4 <= to_7seg_char('6');
                HEX3 <= to_7seg_char('3');
                HEX2 <= to_7seg_char('S');
                HEX1 <= to_7seg_char('1');
                HEX0 <= to_7seg_char('2');

            --------------------------------------------------
            when Game =>
                -- Degree (leftmost digits)
                deg_abs := abs(degree);
                HEX5 <= to_7seg_char(character'val(deg_abs / 10 + character'pos('0')));
                HEX4 <= to_7seg_char(character'val(deg_abs mod 10 + character'pos('0')));

                -- Time
                HEX3 <= to_7seg_char(character'val(time_passed / 10 + character'pos('0')));
                HEX2 <= to_7seg_char(character'val(time_passed mod 10 + character'pos('0')));

                -- Score
                HEX1 <= to_7seg_char(character'val(score / 10 + character'pos('0')));
                HEX0 <= to_7seg_char(character'val(score mod 10 + character'pos('0')));

            --------------------------------------------------
            when Win =>
                HEX5 <= to_7seg_char('B');
                HEX4 <= to_7seg_char('O');
                HEX3 <= to_7seg_char('r');
                HEX2 <= to_7seg_char('d');
                HEX1 <= to_7seg_char(' ');
                HEX0 <= to_7seg_char(' ');

            --------------------------------------------------
            when Lose =>
                HEX5 <= to_7seg_char('L');
                HEX4 <= to_7seg_char('O');
                HEX3 <= to_7seg_char('S');
                HEX2 <= to_7seg_char('E');
                HEX1 <= to_7seg_char(' ');
                HEX0 <= to_7seg_char(' ');

        end case;
    end process;

end rtl;
