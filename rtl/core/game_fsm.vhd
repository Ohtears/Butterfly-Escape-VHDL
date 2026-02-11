library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.game_types_pkg.all;
use work.board_pkg.all;


entity game_fsm is
    port (
        clk             : in  std_logic;
        reset_n         : in  std_logic;

        lose_condition  : in std_logic;
        board_is_valid  : in std_logic;
        balls_removed   : in integer range 0 to 99;
        timer_1sec      : in std_logic;
        board_changed   : in std_logic;

        score           : out integer range 0 to 99; 
        time_sec        : out integer range 0 to 99;
        game_state      : out game_state_t

    );
end entity;

architecture rtl of game_fsm is

    signal score_reg           : integer range 0 to 99   := 0;
    signal time_reg            : integer range 0 to 99   := 0;

    signal state               : game_state_t;
    signal NEXT_STATE          : game_state_t;

begin

    ------------------------------------------------------------------
    -- Score Manager
    ------------------------------------------------------------------

    score_mng: process(clk, reset_n)
    begin 
        if reset_n = '0' then
            score_reg <= 0;

        elsif rising_edge(clk) then
            if board_changed = '1' and state = Game  then
                score_reg <= score_reg + balls_removed;    
            end if;
        end if;
    end process;    
    ------------------------------------------------------------------
    -- Main Game Finite State Machine 
    ------------------------------------------------------------------

    clk_process: process(clk, reset_n)
    begin
        if reset_n = '0'then
            state     <= Init;
            time_reg  <= 0;

        elsif rising_edge(clk) then
            state <= NEXT_STATE;

            if NEXT_STATE = Game then
                -- Time
                if timer_1sec = '1' then
                    time_reg <= time_reg + 1;
                end if;
            else
                time_reg <= 0;
            end if;

        end if;
    end process;
    
    fsm_process: process(state, lose_condition, board_is_valid, score_reg)
    begin
        NEXT_STATE <= state;

        case state is
            when Init => 
        
                if board_is_valid = '1' then
                    NEXT_STATE <= Game;
                else 
                    NEXT_STATE <= Init;
                end if;

            when Game => 
                if lose_condition = '1' then
                    NEXT_STATE <= Lose;
                
                elsif score_reg >= 30 then
                    NEXT_STATE <= Win;
                else 
                    NEXT_STATE <= Game;
                end if;

            when Lose => 
                NEXT_STATE <= Lose;
            
            when Win => 
                NEXT_STATE <= Win;

            when others => 
                NEXT_STATE <= Init;
        end case;
    end process;

    ------------------------------------------------------------------
    -- Outputs
    ------------------------------------------------------------------
    game_state <= state;
    score      <= score_reg;
    time_sec   <= time_reg;

end architecture;
