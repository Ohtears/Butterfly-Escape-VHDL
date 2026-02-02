library ieee;

use ieee.std_logic_1164.all;
use work.game_types_pkg.all;
use ieee.numeric_std.all;

entity seven_seg_driver is
    Port (
        game_state  : in  game_state_t;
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
            when ' ' => seg := "1111111"; -- All OFF
            when others => seg := "1111111"; -- Default OFF
        end case;
        return seg;
    end function;

begin
    --------------------------------------------------------------
    -- Seven segment display logic
    --------------------------------------------------------------
    process(game_state, score, time_passed)
        variable deg_abs : integer;
    begin
        case game_state is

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
                -- Score 
                HEX5 <= to_7seg_char(character'val(score / 10 + character'pos('0')));
                HEX4 <= to_7seg_char(character'val(score mod 10 + character'pos('0')));
            
                -- ? Left empty so it would be easy to distinguish the score from the time.
                HEX3 <= to_7seg_char(' ');
            
                -- Time 
                HEX2 <= to_7seg_char(character'val(time_passed / 100 + character'pos('0')));
                HEX1 <= to_7seg_char(character'val((time_passed / 10) mod 10 + character'pos('0')));
                HEX0 <= to_7seg_char(character'val(time_passed mod 10 + character'pos('0')));

            --------------------------------------------------
            when Win =>
                -- ? Bord means Win in Persian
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