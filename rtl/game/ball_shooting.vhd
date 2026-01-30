library ieee;

use ieee.std_logic_1164.all;
use work.game_types_pkg.all;
use ieee.numeric_std.all;
use work.board_pkg.all;


entity ball_shooting is
    generic (
        SHOOT_COOLDOWN: integer := 1000 -- 1000ms
    );

    port (
        clk          : in std_logic;
        reset_n      : in std_logic;

        lfsr_state   : in std_logic_vector(31 downto 0);
        game_state   : in game_state_t;
        shoot        : in std_logic;
        turn_left    : in std_logic;
        turn_right   : in std_logic;

        spawn_color  : out color_t;
        degree_out   : out integer range -90 to 90

    );
end entity;

architecture rtl of ball_shooting is
    
    signal deg_reg       : integer range -90 to 90 := 0;
    
    signal shoot_counter : integer;
    signal can_shoot     : std_logic;
    
    -- fsm types
    signal player_state  : player_state_t;
    signal NEXT_STATE    : player_state_t;
        
begin

    -- Convert LFSR to color (0-4 maps to 5 colors)
    ball_color_rnd: process(lfsr_state)
        variable color_val : integer;
    begin
        color_val := to_integer(unsigned(lfsr_state(5 downto 0))) mod 5;
        case color_val is -- TODO check lfsr validity
            when 0 => spawn_color <= RED;
            when 1 => spawn_color <= BLUE;
            when 2 => spawn_color <= GREEN;
            when 3 => spawn_color <= YELLOW;
            when others => spawn_color <= PURPLE;
        end case;
    end process;

    -- TODO: Merge with main fsm timer
    -- cooldown timer for shooting
    spawn_trig: process(clk, reset_n)
        variable cycles_per_shoot : integer;
    begin
        if reset_n = '0'then
            shoot_counter   <= 0;
            can_shoot   <= '0';
        elsif rising_edge(clk) then
            can_shoot <= '0';
            
            if game_state = Game then
                -- Avoid overflow: divide first, then multiply
                cycles_per_shoot := (50_000_000 / 1000) * SHOOT_COOLDOWN;
                
                if shoot_counter >= cycles_per_shoot - 1 then
                    shoot_counter   <= 0;
                    can_shoot <= '1';
                else
                    shoot_counter <= shoot_counter + 1;
                end if;
            else
                shoot_counter <= 0;
            end if;
        end if;
    end process;

    ------------------------------------------------------------------
    -- Player FSM Transition
    ------------------------------------------------------------------

    fsm_change_process: process(game_state, can_shoot, shoot, player_state)
    begin
        NEXT_STATE <= player_state;

        case player_state is
            
            when IDLE => 
                if game_state = Game then
                    NEXT_STATE <= Waiting;
                else
                    NEXT_STATE <= IDLE;
                end if;
            when Waiting => 
                if can_shoot = '1' then
                    NEXT_STATE <= Ready;
                else
                    NEXT_STATE <= Waiting;
                end if;
            when Ready => 
                if shoot = '1' then
                    NEXT_STATE <= Fire; 
                else 
                    NEXT_STATE <= Ready;
                end if;

            when Fire => 
                NEXT_STATE <= Waiting;

            when others => 
                NEXT_STATE <= IDLE;
        end case;
    end process;

    -- clocked process
    fsm_clocked_process: process(clk, reset_n)
    begin
        if reset_n = '0'then
            player_state <= IDLE;
        
        elsif rising_edge(clk) then
            player_state <= NEXT_STATE;
            
        end if;
    end process;

    -- degree control process
    degree_chng_process: process(turn_left, turn_right)
    begin

        if turn_left = '1' and deg_reg > -90 then
            deg_reg <= deg_reg - 5;

        elsif turn_right = '1' and deg_reg < 90 then
            deg_reg <= deg_reg + 5;

        end if;
    end process;

    degree_out <= deg_reg;

end architecture;