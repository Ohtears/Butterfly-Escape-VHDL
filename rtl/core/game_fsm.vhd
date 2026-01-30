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

        score           : out integer range 0 to 99; 
        time_sec        : out integer range 0 to 99;
        game_state      : out game_state_t

    );
end entity;

architecture rtl of game_fsm is

    signal score_reg           : integer range 0 to 99   := 0;
    signal time_reg            : integer range 0 to 99   := 0;
    
    -- 1 Hz timer (50 MHz)
    signal sec_cnt             : unsigned(25 downto 0) := (others => '0');
    signal sec_tick            : std_logic             := '0';
    
    signal state               : game_state_t;
    signal NEXT_STATE          : game_state_t;

begin
    ------------------------------------------------------------------
    -- 1 second tick
    ------------------------------------------------------------------
    timer_process: process(clk, reset_n)
    begin
        if reset_n = '0'then
            sec_cnt      <= (others => '0');
            sec_tick     <= '0';
        elsif rising_edge(clk) then
            if sec_cnt = 50_000_000 then
                sec_cnt  <= (others => '0');
                sec_tick <= '1';
            else
                sec_cnt  <= sec_cnt + 1;
                sec_tick <= '0';
            end if;
        end if;
    end process;

    ------------------------------------------------------------------
    -- Score Manager
    ------------------------------------------------------------------

    score_mng: process(balls_removed)
    begin 
        score_reg <= balls_removed;
    
    end process;    
    ------------------------------------------------------------------
    -- Main Game Finite State Machine 
    ------------------------------------------------------------------

    clk_process: process(clk, reset_n)
    begin
        if reset_n = '0'then
            state     <= Init;

        elsif rising_edge(clk) then
            state <= NEXT_STATE;
        end if;
    end process;
    
    fsm_process: process(state, lose_condition, board_is_valid)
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
                
                elsif score_reg >= 10 then
                    NEXT_STATE <= Win;
                else 
                    NEXT_STATE <= Game;
                end if;

                -- Time
                if sec_tick = '1' then
                    time_reg <= time_reg + 1;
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
