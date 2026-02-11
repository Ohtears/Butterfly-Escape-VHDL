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
    -- Only define the characters we actually use
    function char_to_7seg(c : character) return std_logic_vector is
    begin
        case c is
            when '0'    => return "1000000";
            when '1'    => return "1111001";
            when '2'    => return "0100100";
            when '3'    => return "0110000";
            when '4'    => return "0011001";
            when '5'    => return "0010010";
            when '6'    => return "0000010";
            when '7'    => return "1111000";
            when '8'    => return "0000000";
            when '9'    => return "0010000";
            when 'A'    => return "0001000";
            when 'B'    => return "0000011";
            when 'C'    => return "1000110";
            when 'E'    => return "0000110";
            when 'L'    => return "1000111";
            when 'O'    => return "1000000";
            when 'S'    => return "0010010";
            when 'd'    => return "0100001";
            when 'r'    => return "1000111";
            when ' '    => return "1111111";
            when others => return "1111111";
        end case;
    end function;

begin
    process(game_state, score, time_passed)
    begin
        case game_state is
            when Init =>
                HEX5 <= char_to_7seg('A');
                HEX4 <= char_to_7seg('6');
                HEX3 <= char_to_7seg('3');
                HEX2 <= char_to_7seg('S');
                HEX1 <= char_to_7seg('1');
                HEX0 <= char_to_7seg('2');
                
            when Game =>
                HEX5 <= char_to_7seg(character'val(score / 10 + 48));
                HEX4 <= char_to_7seg(character'val(score mod 10 + 48));
                HEX3 <= char_to_7seg(' ');
                HEX2 <= char_to_7seg(character'val((time_passed / 100) + 48));
                HEX1 <= char_to_7seg(character'val(((time_passed / 10) mod 10) + 48));
                HEX0 <= char_to_7seg(character'val((time_passed mod 10) + 48));
                
            when Win =>
                HEX5 <= char_to_7seg('B');
                HEX4 <= char_to_7seg('O');
                HEX3 <= char_to_7seg('r');
                HEX2 <= char_to_7seg('d');
                HEX1 <= char_to_7seg(' ');
                HEX0 <= char_to_7seg(' ');
                
            when Lose =>
                HEX5 <= char_to_7seg('L');
                HEX4 <= char_to_7seg('O');
                HEX3 <= char_to_7seg('S');
                HEX2 <= char_to_7seg('E');
                HEX1 <= char_to_7seg(' ');
                HEX0 <= char_to_7seg(' ');
        end case;
    end process;
end rtl;