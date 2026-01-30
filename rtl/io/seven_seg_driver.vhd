library ieee;

use ieee.std_logic_1164.all;
use work.game_types_pkg.all;
use ieee.numeric_std.all;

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

    function to_7seg_char(c : character) return std_logic_vector is
        variable seg : std_logic_vector(6 downto 0);
    begin
        case c is
            when '0' => seg := "0111111"; -- Inverted 1000000
            when '1' => seg := "0000110"; -- Inverted 1111001
            when '2' => seg := "1011011"; -- Inverted 0100100
            when '3' => seg := "1001111"; -- Inverted 0110000
            when '4' => seg := "1100110"; -- Inverted 0011001
            when '5' => seg := "1101101"; -- Inverted 0010010
            when '6' => seg := "1111101"; -- Inverted 0000010
            when '7' => seg := "0000111"; -- Inverted 1111000
            when '8' => seg := "1111111"; -- Inverted 0000000
            when '9' => seg := "1101111"; -- Inverted 0010000
            when 'A' => seg := "1110111"; -- Inverted 0001000
            when 'B' => seg := "1111100"; -- Inverted 0000011
            when 'C' => seg := "0111001"; -- Inverted 1000110
            when 'D' => seg := "1011110"; -- Inverted 0100001
            when 'E' => seg := "1111001"; -- Inverted 0000110
            when 'F' => seg := "1110001"; -- Inverted 0001110
            when 'L' => seg := "0111000"; -- Inverted 1000111
            when 'O' => seg := "0111111"; -- Inverted 1000000
            when 'S' => seg := "1101101"; -- Inverted 0010010
            when 'r' => seg := "1010000"; -- Inverted 0101111
            when 'd' => seg := "1011110"; -- Inverted 0100001
            when ' ' => seg := "1111111"; -- All OFF (Active High 0 -> Active Low 1)
            when others => seg := "1111111";
        end case;
        return seg;
    end function;

begin
    --------------------------------------------------------------
    -- Seven segment display logic
    --------------------------------------------------------------
    process(game_state, degree, score, time_passed)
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