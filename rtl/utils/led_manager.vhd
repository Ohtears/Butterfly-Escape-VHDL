library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.game_types_pkg.all;

entity led_manager is
    generic (
        LED_COUNT : integer := 10
    );
    port (
        clk        : in  std_logic;
        reset_n    : in  std_logic;
        game_state : in game_state_t;
        degree     : in  integer range -90 to 90;
        LEDR        : out std_logic_vector(LED_COUNT-1 downto 0)
    );
end entity;

architecture rtl of led_manager is

    signal blink_cnt : unsigned(24 downto 0);
    signal blink     : std_logic;

    signal led_next  : std_logic_vector(LED_COUNT-1 downto 0);

begin

    ----------------------------------------------------------------
    -- Blink generator (~1 Hz @ 50 MHz)
    ----------------------------------------------------------------
    process(clk, reset_n)
    begin
        if reset_n = '0' then
            blink_cnt <= (others => '0');
            blink <= '0';
        elsif rising_edge(clk) then
            blink_cnt <= blink_cnt + 1;
            if blink_cnt = 25_000_000 then
                blink_cnt <= (others => '0');
                blink <= not blink;
            end if;
        end if;
    end process;

    ----------------------------------------------------------------
    -- LED logic
    ----------------------------------------------------------------
    process(game_state, degree, blink)
    begin
        led_next <= (others => '0');

        case game_state is

            -- Init
            when Init =>
                led_next(LED_COUNT-1) <= '1';

            -- Game
            when Game =>
                -- two rightmost LEDs
                led_next(LED_COUNT-1) <= '1';
                led_next(LED_COUNT-2) <= '1';

                -- degree indicator
                if degree < 0 then
                    led_next(0) <= '1'; -- leftmost
                end if;

            -- Win
            when Win =>
                if blink = '1' then
                    led_next <= (others => '1');
                else
                    led_next <= (others => '0');
                end if;

            -- Lose
            when others =>
                led_next <= (others => '0');

        end case;
    end process;

    LEDR <= led_next;

end architecture;
