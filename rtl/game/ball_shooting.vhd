library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.game_types_pkg.all;


entity ball_shooting is
    generic (
        SHOOT_COOLDOWN: integer := 1000 -- 1000ms
    );

    port (
        clk      : in std_logic;
        reset_n  : in std_logic;
        
        game_state : in game_state_t

    );
end entity;

architecture rtl of ball_shooting is
    
    signal player_state   : player_state_t;
    signal NEXT_STATE     : player_state_t;
    
    signal shoot_trigger : std_logic;
    signal shoot_counter : integer;
    
    signal shoot : std_logic;
    signal impact : std_logic;

begin

    spawn_trig: process(clk, reset_n)
        variable cycles_per_shoot : integer;
    begin
        if reset_n = '1' then
            shoot_counter   <= 0;
            shoot_trigger <= '0';
        elsif rising_edge(clk) then
            shoot_trigger <= '0';
            
            if game_state = Game then
                -- Avoid overflow: divide first, then multiply
                cycles_per_shoot := (50_000_000 / 1000) * SHOOT_COOLDOWN;
                
                if shoot_counter >= cycles_per_shoot - 1 then
                    shoot_counter   <= 0;
                    shoot_trigger <= '1';
                else
                    shoot_counter <= shoot_counter + 1;
                end if;
            else
                shoot_counter <= 0;
            end if;
        end if;
    end process;

    fsm_change_process: process(game_state, shoot_trigger, shoot, impact, player_state)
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
                if shoot_trigger = '1' then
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
                if impact = '1' then
                    NEXT_STATE <= Waiting;
                else 
                    NEXT_STATE <= Fire;
                end if;
            when others => 
                NEXT_STATE <= IDLE;
        end case;
    end process;

    fsm_clocked_process: process(clk, reset_n)
    begin
        if reset_n = '1' then
            player_state <= IDLE;
        
        elsif rising_edge(clk) then
            player_state <= NEXT_STATE;

        end if;
    end process;
         
end architecture;