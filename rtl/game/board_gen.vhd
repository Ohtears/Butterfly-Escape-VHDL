library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.board_pkg.all;
use work.lfsr_pkg.all;
use work.game_types_pkg.all;

entity board_gen is
    port (
        clk              : in std_logic;
        reset_n          : in std_logic;

        start_generation : in std_logic;
        random_mode      : in std_logic;  -- '1' for random, '0' for deterministic
        lfsr_state       : in std_logic_vector(31 downto 0);
        game_state       : in game_state_t;

        last_position    : out integer range 2 to 31;
        board_array      : out spiral_path_t;
        board_is_valid   : out std_logic

    );
end board_gen;

architecture rtl of board_gen is

    signal read_pointer     : integer range 0 to MAX_PATH_LENGTH;
    signal write_pointer    : integer range 0 to MAX_PATH_LENGTH;
    signal temp_board       : spiral_path_t;

    type board_gen_state_t is (IDLE, GENERATING, SORTING, DONE);
    signal NEXT_STATE       : board_gen_state_t;
    signal generation_state : board_gen_state_t; 
    

begin

    fsm_process: process(start_generation, generation_state, read_pointer, game_state)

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
                if read_pointer = 0 then
                    NEXT_STATE <= SORTING;
                else
                    NEXT_STATE <= GENERATING;
                end if;
            
            when SORTING => 
                if read_pointer = 32 then
                    NEXT_STATE <= DONE;
                else
                    NEXT_STATE <= SORTING;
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
    begin
        RND_SPIRAL_PATH     := (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL))); 
        SPIRAL_PATH := generate_spiral_path;

        if reset_n = '1' then
            read_pointer     <= 31; -- i have decided 32 as the intial value for pointers, since 0 is used for transition between states
            write_pointer    <= 31;
            temp_board       <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL))); 
            board_array      <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL))); 
            board_is_valid   <= '0'; 
            generation_state <= IDLE;
            
        elsif rising_edge(clk) then
            generation_state <= NEXT_STATE;

            case NEXT_STATE is
            
                when GENERATING => 

                    if random_mode = '1' then
                        for i in 0 to (MAX_PATH_LENGTH - 1) loop
                            if lfsr_state(i) = '1' then
                                RND_SPIRAL_PATH(i) := SPIRAL_PATH(i);
                            else
                                RND_SPIRAL_PATH(i) := (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)); 
                            end if;
                        end loop;
                        RND_SPIRAL_PATH(0) := SPIRAL_PATH(0);  -- * Always maintains the start & last position
                        RND_SPIRAL_PATH(MAX_PATH_LENGTH -1) := SPIRAL_PATH(MAX_PATH_LENGTH - 1); -- (3,2 | 2,2)

                        -- ram_we <= '1';
                        -- ram_addr <= to_unsigned(read_pointer, ram_addr'length);
                        -- ram_wdata <= SPIRAL_PATH(read_pointer); 
                        -- TODO could write temp_board to memory

                        temp_board <= RND_SPIRAL_PATH;
                    else
                        temp_board <= SPIRAL_PATH;
                    end if;
                    
                    read_pointer   <=  0;
                    write_pointer  <=  0;
                    board_is_valid <= '0';
                    board_array    <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL))); 

                when SORTING => 
                    if temp_board(read_pointer).x /= PATH_INVALID then
                            
                        board_array(write_pointer) <= temp_board(read_pointer);
                        write_pointer <= write_pointer + 1;
                    
                    end if;
                    read_pointer <= read_pointer + 1;
                    board_is_valid <= '0';

                when DONE => 
                    board_is_valid <= '1';
                    board_array   <= board_array;
                    temp_board    <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL))); 
                    last_position <= write_pointer - 1;
                    read_pointer  <= 31;  

                when others => 
                    board_is_valid <= '0';
                    read_pointer  <= 31;
                    write_pointer <= 31;
                    temp_board    <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL))); 
                    board_array   <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL))); 
            end case;
        end if;
    end process;


end architecture rtl;