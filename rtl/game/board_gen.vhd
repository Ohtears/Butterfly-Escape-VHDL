library ieee;

use work.game_types_pkg.all;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.board_pkg.all;
use work.lfsr_pkg.all;

entity board_gen is
    port (
        clk              : in std_logic;
        reset_n          : in std_logic;

        lfsr_state       : in std_logic_vector(31 downto 0);
        game_state       : in game_state_t;
        random_mode      : in std_logic;  -- '1' for random, '0' for deterministic
        start_generation : in std_logic;

        last_position    : out integer range 2 to 31; --index
        board_array      : out spiral_path_t;
        board_is_valid   : out std_logic

    );
end board_gen;

architecture rtl of board_gen is

    signal NEXT_STATE       : board_gen_state_t;
    signal generation_state : board_gen_state_t; 
    
begin

    ------------------------------------------------------------------
    -- Board Generation FSM Transition
    ------------------------------------------------------------------

    fsm_process: process(start_generation, generation_state, game_state)

    begin

        NEXT_STATE <= generation_state;

        case generation_state is
            
            when IDLE => 
                if start_generation = '1' then
                    NEXT_STATE <= GENERATING;
                else 
                    NEXT_STATE <= IDLE;
                end if;
            
            when GENERATING => 
                if last_position /= 2  then
                    NEXT_STATE <= DONE;
                else
                    NEXT_STATE <= GENERATING;
                end if;
            
            when DONE => 
                if game_state = LOSE or game_state = Win then
                    NEXT_STATE <= IDLE;
                else
                    NEXT_STATE <= DONE;
                end if;

            when others => 
                NEXT_STATE <= IDLE;
    
        end case;

    end process;

    clk_process: process(clk, reset_n)
        variable SPIRAL_PATH       : spiral_path_t;
        variable RND_SPIRAL_PATH   : spiral_path_t;        
        variable write_pointer     : integer range 0 to 33;
    begin
        RND_SPIRAL_PATH     := (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL))); 
        SPIRAL_PATH := generate_spiral_path; -- TODO: probably should make this invalid and call the funciton inside the fsm
        write_pointer := 0;

        if reset_n = '0'then
            generation_state <= IDLE;
            board_is_valid   <= '0'; 
            last_position    <= 2;
            board_array      <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL))); 
            
        elsif rising_edge(clk) then
            generation_state <= NEXT_STATE;

            case NEXT_STATE is
            
                when GENERATING => 

                    if random_mode = '1' then

                        for i in 0 to (MAX_PATH_LENGTH - 1) loop

                            if lfsr_state(i) = '1' then
                                RND_SPIRAL_PATH(write_pointer) := SPIRAL_PATH(i);
                                write_pointer := write_pointer + 1;
                            end if;

                        end loop;

                        RND_SPIRAL_PATH(0) := SPIRAL_PATH(0);  -- * Always maintains the start & last position
                        RND_SPIRAL_PATH(write_pointer - 1) := SPIRAL_PATH(MAX_PATH_LENGTH - 1); -- (3,2 | 2,2)
                        
                        board_array <= RND_SPIRAL_PATH;
            
                    else
                        board_array <= SPIRAL_PATH;
                        write_pointer := 32;
                    end if;
                    
                    last_position <= write_pointer - 1;
                    board_is_valid <= '0';
                    RND_SPIRAL_PATH := (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL))); 

                when DONE => 
                    board_is_valid <= '1';
                    board_array   <= board_array;
                    last_position <= last_position;

                when others => 
                    board_is_valid <= '0';
                    last_position  <= 2;
                    board_array   <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL))); 
            end case;
        end if;
    end process;

end architecture rtl;