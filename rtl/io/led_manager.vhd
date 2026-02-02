library ieee;

use ieee.std_logic_1164.all;
use work.game_types_pkg.all;
use ieee.numeric_std.all;

entity led_manager is
    generic (
        LED_COUNT : integer := 10
    );
    port (
        clk         : in  std_logic;
        reset_n     : in  std_logic;
       
        degree      : in  integer range -90 to 90;
        game_state  : in  game_state_t;
        match_found : in  std_logic;
        timer_500ms : in std_logic;

        LEDR        : out std_logic_vector(LED_COUNT-1 downto 0)
    );
end entity;

architecture rtl of led_manager is

    signal blink_cnt : unsigned(24 downto 0);
    signal blink     : std_logic;

    -- Dance control signals
    signal dance_pos    : integer range 0 to LED_COUNT; 
    signal bounce_idx   : integer range 0 to LED_COUNT/2;
    signal bounce_dir   : std_logic; -- '0' = Expanding (Out), '1' = Contracting (In)

    signal led_next     : std_logic_vector(LED_COUNT-1 downto 0);

begin
    ----------------------------------------------------------------
    -- Blink generator & Counter
    ----------------------------------------------------------------
    process(clk, reset_n)
    begin
        if reset_n = '0' then
            blink     <= '0';
            dance_pos <= 0;
            bounce_idx <= 0;
            bounce_dir <= '0'; 
            
        elsif rising_edge(clk) then
            if timer_500ms = '1' then
                blink <= not blink;
                
                if dance_pos < LED_COUNT - 1 then
                    dance_pos <= dance_pos + 1;
                else
                    dance_pos <= 0;
                end if;

                if bounce_dir = '0' then
                    if bounce_idx < (LED_COUNT / 2) - 1 then
                        bounce_idx <= bounce_idx + 1;
                    else
                        bounce_dir <= '1';
                    end if;
                else
                    if bounce_idx > 0 then
                        bounce_idx <= bounce_idx - 1;
                    else
                        bounce_dir <= '0';
                    end if;
                end if;

            end if;
        end if;
    end process;

    ----------------------------------------------------------------
    -- LED logic
    ----------------------------------------------------------------
    process(game_state, degree, blink, match_found, dance_pos, bounce_idx)
    begin
        led_next <= (others => '0');

        case game_state is

            when Init =>

                -- leds will start from the middle, hit the edges and then go back to the middle
                if bounce_idx >= 0 and bounce_idx < LED_COUNT/2 then
                    led_next((LED_COUNT/2) - 1 - bounce_idx) <= '1';
                    led_next((LED_COUNT/2) + bounce_idx) <= '1';
                end if;

            when Game =>

                -- blink if the player scored
                if match_found = '1' then
                    led_next <= (others => blink);
                else        
                    led_next <= (others => '0');
                end if;


            when Win =>
                -- single LED dance
                if dance_pos < LED_COUNT then
                    led_next(dance_pos) <= '1';
                else
                    led_next <= (others => '0');
                end if;

            when others =>
                led_next <= (others => '0');

        end case;
    end process;

    LEDR <= led_next;

end architecture;