library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library work;
use work.game_types_pkg.all;


entity butterfly_escape_tb is
end entity;

architecture sim of butterfly_escape_tb is

    -- Signals
    signal clk        : std_logic := '0';
    signal reset_n    : std_logic := '0';

    signal start_p    : std_logic := '0';
    signal turn_left  : std_logic := '0';
    signal turn_right : std_logic := '0';
    signal shoot_p    : std_logic := '0';

    signal LEDR        : std_logic_vector(9 downto 0);
    signal HEX5       : std_logic_vector(6 downto 0);
    signal HEX4       : std_logic_vector(6 downto 0);
    signal HEX3       : std_logic_vector(6 downto 0);
    signal HEX2       : std_logic_vector(6 downto 0);
    signal HEX1       : std_logic_vector(6 downto 0);
    signal HEX0       : std_logic_vector(6 downto 0);

begin

    ------------------------------------------------------------------
    -- Instantiate the DUT
    ------------------------------------------------------------------
    DUT: entity work.butterfly_escape
        port map (
            clk        => clk,
            reset_n    => reset_n,
            start_p    => start_p,
            turn_left  => turn_left,
            turn_right => turn_right,
            shoot_p    => shoot_p,
            LEDR        => LEDR,
            HEX5       => HEX5,
            HEX4       => HEX4,
            HEX3       => HEX3,
            HEX2       => HEX2,
            HEX1       => HEX1,
            HEX0       => HEX0
        );

    ------------------------------------------------------------------
    -- Clock generation (50 MHz)
    ------------------------------------------------------------------
    clk_process: process
    begin
        while true loop
            clk <= '0';
            wait for 10 ns;
            clk <= '1';
            wait for 10 ns;
        end loop;
    end process;

    ------------------------------------------------------------------
    -- Test process
    ------------------------------------------------------------------
    test_proc: process
    begin
        -- Reset
        reset_n <= '0';
        wait for 50 ns;
        reset_n <= '1';
        wait for 50 ns;

        -- Wait 100 ns to observe Init state
        wait for 100 ns;

        -- Press Start button
        start_p <= '1';
        wait for 20 ns;
        start_p <= '0';
        wait for 50 ns;

        -- Simulate Game state
        -- Turn degree left and right
        turn_right <= '1';
        wait for 40 ns;
        turn_right <= '0';
        wait for 20 ns;

        turn_left <= '1';
        wait for 40 ns;
        turn_left <= '0';
        wait for 20 ns;

        -- Shoot multiple times to increase score
        for i in 1 to 5 loop
            shoot_p <= '1';
            wait for 20 ns;
            shoot_p <= '0';
            wait for 50 ns;
        end loop;

        -- Wait enough for time to reach 10 (simulate timer)
        wait for 600 ns;

        -- Observe Win/Lose states
        wait for 100 ns;

        -- Finish simulation
        wait;
    end process;

end architecture;
