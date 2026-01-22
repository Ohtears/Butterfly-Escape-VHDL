library ieee;
use ieee.std_logic_1164.all;
use work.board_pkg.all;
use work.game_types_pkg.all;
use ieee.numeric_std.all;


entity ball_shift_fsm is
    generic (
        SPAWN_RATE_MS   : integer := 2000  -- Spawn new ball every 2000ms (also shifts existing balls)
    );
    port (
        clk                 : in std_logic;
        reset_n             : in std_logic;
        board_array         : in spiral_path_t;
        board_gen_is_valid  : in std_logic;
        game_state          : in game_state_t;
        lfsr_state          : in std_logic_vector(31 downto 0);

        new_board_array     : out spiral_path_t;
        lose_condition      : out std_logic
    );
end ball_shift_fsm;

architecture rtl of ball_shift_fsm is

    signal spawn_counter   : integer;
    signal spawn_trigger   : std_logic;
    signal spawn_color     : color_t;  -- Random color for spawned ball
    
    type ball_op_state_t is (IDLE, QUEUE, SPAWNING_AND_SHIFTING, DUMMY);
    signal ball_state : ball_op_state_t;
    signal NEXT_STATE : ball_op_state_t;

    signal shifted_board_array : spiral_path_t;
    signal end_position_filled : std_logic;

begin
    -- end game condition
    end_position_filled <= '1' when shifted_board_array(MAX_PATH_LENGTH - 1).ball.color /= NO_BALL else '0';
    lose_condition      <= end_position_filled when game_state = Game else '0';


    -- Convert LFSR to color (0-4 maps to 5 colors)
    ball_color_rnd: process(lfsr_state)
        variable color_val : integer;
    begin
        color_val := to_integer(unsigned(lfsr_state(31 downto 27))) mod 5;
        case color_val is -- TODO check lfsr validity
            when 0 => spawn_color <= RED;
            when 1 => spawn_color <= BLUE;
            when 2 => spawn_color <= GREEN;
            when 3 => spawn_color <= YELLOW;
            when others => spawn_color <= PURPLE;
        end case;
    end process;
    
    -- Spawn timer: triggers spawn 
    spawn_trig: process(clk, reset_n)
        variable cycles_per_spawn : integer;
    begin
        if reset_n = '1' then
            spawn_counter <= 0;
            spawn_trigger <= '0';
        elsif rising_edge(clk) then
            spawn_trigger <= '0';
            
            if game_state = Game then
                -- Avoid overflow: divide first, then multiply
                cycles_per_spawn := (50_000_000 / 1000) * SPAWN_RATE_MS; -- ?should be 10e8
                
                if spawn_counter >= cycles_per_spawn - 1 then
                    spawn_counter <= 0;
                    spawn_trigger <= '1';
                else
                    spawn_counter <= spawn_counter + 1;
                end if;
            else
                spawn_counter <= 0;
            end if;
        end if;
    end process;

    fsm_change_process: process(ball_state, game_state, spawn_trigger)
    begin
        
        NEXT_STATE <= IDLE;

        if game_state = Game then

            case ball_state is
                
                when IDLE => 
                    NEXT_STATE     <= QUEUE;
                
                when QUEUE => 
                    if spawn_trigger = '1' then
                        NEXT_STATE <= SPAWNING_AND_SHIFTING;
                    else 
                        NEXT_STATE <= QUEUE;
                    end if;
                
                when SPAWNING_AND_SHIFTING => 
                    NEXT_STATE     <= QUEUE;    
                
                when others => 
                    NEXT_STATE     <= IDLE;
            end case;
        end if;
    end process;

    fsm_clk_process: process(clk, reset_n)
        variable temp_ball_pos  : spiral_path_t;
    begin
        temp_ball_pos  := (others => (x => 0, y => 0, ball => (color => NO_BALL)));

        if reset_n = '1' then
            ball_state <= IDLE;

        elsif rising_edge(clk) then
            ball_state <= NEXT_STATE;

            if game_state = Game then -- * a feedback loop is created after the board_array is inserted as an input

                case ball_state is 

                    when SPAWNING_AND_SHIFTING => 
                        temp_ball_pos(0) := (x => 3, y => 4, ball => (color => spawn_color)); -- spawning position (3, 4)
                        
                        for i in MAX_PATH_LENGTH - 1 downto 1 loop

                            temp_ball_pos(i).x  := shifted_board_array(i).x; --first copy the x,y values 
                            temp_ball_pos(i).y  := shifted_board_array(i).y;
                            
                            if shifted_board_array(i-1).ball.color /= NO_BALL then
                                temp_ball_pos(i).ball := shifted_board_array(i-1).ball;
                              
                            end if;
                        end loop;
                        
                        shifted_board_array   <= temp_ball_pos;
                        temp_ball_pos         := (others => (x => 0, y => 0, ball => (color => NO_BALL)));        

                    when others => 
                        shifted_board_array <= shifted_board_array;
                end case; 
                
            elsif board_gen_is_valid = '1' then
                shifted_board_array <= board_array; -- * We get the intial board_array as an input then we register it.
            end if;
        end if;
    end process;

    new_board_array <= shifted_board_array;

end architecture;