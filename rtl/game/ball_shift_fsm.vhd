library ieee;

use ieee.std_logic_1164.all;
use work.game_types_pkg.all;
use ieee.numeric_std.all;
use work.board_pkg.all;


entity ball_shift_fsm is
    generic (
        SPAWN_RATE_MS   : integer := 2000  -- Spawn new ball every 2000ms (also shifts existing balls)
    );
    port (
        clk                 : in std_logic;
        reset_n             : in std_logic;
        
        lfsr_state          : in std_logic_vector(31 downto 0);
        last_position_index : in integer range 2 to 31;
        board_array         : in spiral_path_t;
        ball_impact_pos     : in ball_position;
        game_state          : in game_state_t;
        board_gen_is_valid  : in std_logic;
        ball_impact         : in std_logic;
        

        write_board_to_mem  : out std_logic;
        balls_removed_t     : out integer range 0 to 99;
        new_board_array     : out spiral_path_t;
        lose_condition      : out std_logic;
        
        spawn_trigger       : out std_logic; --? added for testing and visual purposes
        match_found         : out std_logic --? added for testing and visual purposes

    );

end ball_shift_fsm;

architecture rtl of ball_shift_fsm is

    signal spawn_counter   : integer;
    signal spawn_trigger_s : std_logic;
    signal spawn_color     : color_t;  -- Random color for spawned ball
    
    signal ball_state : ball_op_state_t;
    signal NEXT_STATE : ball_op_state_t;

    signal shifted_board_array : spiral_path_t;
    signal end_position_filled : std_logic;

    -- ? Using a Group to determine where consecutive colors exist so we could easily explode them when they are hit.

    type group_map_t is array (MAX_PATH_LENGTH - 1 downto 0) of std_logic; -- '1' means this index is part of a group of 3+
    type group_map_by_color_t is array (color_t) of group_map_t; 
    signal group_map_by_color : group_map_by_color_t;
    
    signal balls_removed_reg : integer range 0 to 99;
    
begin
    
    -- end game condition
    end_position_filled <= '1' when shifted_board_array(last_position_index).ball.color /= NO_BALL else '0';
    lose_condition      <= end_position_filled when game_state = Game else '0';

    -- Convert LFSR to color (0-4 maps to 5 colors)
    ball_color_rnd: process(lfsr_state)
        variable color_val : integer;
    begin
        color_val := to_integer(unsigned(lfsr_state(31 downto 25))) mod 5;
        case color_val is -- TODO check lfsr validity
            when 0 => spawn_color <= RED;
            when 1 => spawn_color <= BLUE;
            when 2 => spawn_color <= GREEN;
            when 3 => spawn_color <= YELLOW;
            when others => spawn_color <= PURPLE;
        end case;
    end process;
    
    -- TODO: Merge with main fsm timer
    -- Spawn timer: triggers spawn 
    spawn_trig: process(clk, reset_n)
        variable cycles_per_spawn : integer;
    begin
        if reset_n = '0'then
            spawn_counter   <= 0;
            spawn_trigger_s <= '0';
        elsif rising_edge(clk) then
            spawn_trigger_s <= '0';
            
            if game_state = Game then
                -- Avoid overflow: divide first, then multiply
                cycles_per_spawn := (50_000_000 / 1000) * SPAWN_RATE_MS;
                
                if spawn_counter >= cycles_per_spawn - 1 then
                    spawn_counter   <= 0;
                    spawn_trigger_s <= '1';
                else
                    spawn_counter <= spawn_counter + 1;
                end if;
            else
                spawn_counter <= 0;
            end if;
        end if;
    end process;

    -- Find consecutive color positions 
    find_match_groups : process(shifted_board_array)
        variable temp_map : group_map_by_color_t;
    begin
        for c in color_t loop
            temp_map(c) := (others => '0');
        end loop;

        for c in color_t loop
            if c /= NO_BALL then

                -- Slide a window of 3 across the board
                for i in 0 to MAX_PATH_LENGTH-3 loop
                    if  shifted_board_array(i).ball.color = c   and
                        shifted_board_array(i+1).ball.color = c and
                        shifted_board_array(i+2).ball.color = c     then
                        
                        -- Mark all positions in this group
                        temp_map(c)(i)     := '1';
                        temp_map(c)(i+1)   := '1';
                        temp_map(c)(i+2)   := '1';
                    end if;
                end loop;

            end if;
        end loop;

        group_map_by_color <= temp_map;
    end process;


    ------------------------------------------------------------------
    -- Ball FSM Transitions 
    ------------------------------------------------------------------
    fsm_change_process: process(ball_state, board_gen_is_valid, game_state, spawn_trigger_s, ball_impact)
    begin
        
        NEXT_STATE <= ball_state;

        if game_state = Game then

            case ball_state is
                
                when IDLE => 
                    if board_gen_is_valid = '1' then
                        NEXT_STATE <= QUEUE;
                    else 
                        NEXT_STATE <= IDLE;
                    end if;

                when QUEUE => 
                    if spawn_trigger_s = '1' then
                        NEXT_STATE <= SPAWNING_AND_SHIFTING;
                    
                    elsif ball_impact = '1' then
                        NEXT_STATE <= CHECKING;
                    else 
                        NEXT_STATE <= QUEUE;
                    end if;
                
                when CHECKING => 
                    NEXT_STATE <= EXPLODING;

                when EXPLODING => 
                    NEXT_STATE <= QUEUE;

                when SPAWNING_AND_SHIFTING => 
                    NEXT_STATE     <= QUEUE;    
                
                when others => 
                    NEXT_STATE     <= IDLE;
            end case;
        else 
            NEXT_STATE <= IDLE;
        end if;
    end process;

    
    -- Main process
    fsm_clk_process: process(clk, reset_n)
        variable temp_ball_pos  : spiral_path_t;
        variable path_lookup    : path_lookup_t;
        variable impact_index   : integer range -1 to 31;
        variable balls_removed  : integer range 0 to 32;
    begin
        temp_ball_pos  := (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));
        path_lookup    := (others => (others => PATH_INVALID));
        impact_index   := 0;
        balls_removed  := 0;
        
        if reset_n = '0'then
            shifted_board_array <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));
            ball_state          <= IDLE;
            match_found         <= '0';
            balls_removed_reg   <= 0;
            write_board_to_mem  <= '0';

        elsif rising_edge(clk) then
            ball_state <= NEXT_STATE;

            if game_state = Game then -- * a feedback loop is created after the board_array is inserted as an input

                case NEXT_STATE is 

                    when SPAWNING_AND_SHIFTING => 
                        
                        temp_ball_pos(0) := (x => 3, y => 4, ball => (color => spawn_color));
                        -- ? spawning position (3, 4) is always at index 0 at both deterministic & random 

                        for i in MAX_PATH_LENGTH - 1 downto 1 loop
                            
                            temp_ball_pos(i).x  := shifted_board_array(i).x; --first copy the x,y values 
                            temp_ball_pos(i).y  := shifted_board_array(i).y;
                
                            temp_ball_pos(i).ball := shifted_board_array(i-1).ball;
                        end loop;

                        shifted_board_array <= temp_ball_pos;
                        temp_ball_pos  := (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));
                        match_found         <= '0'; 
                        write_board_to_mem  <= '1'; 

                    when QUEUE =>
                        shifted_board_array <= shifted_board_array;
                        match_found         <= '0'; 
                        write_board_to_mem  <= '0'; 


                    when CHECKING => --! edge case: if the ball is shooted at an empty position it will continue to shift without falling back
                        path_lookup  := generate_path_lookup(shifted_board_array);                        
                        impact_index := path_lookup(ball_impact_pos.y, ball_impact_pos.x);

                        if impact_index /= PATH_INVALID then
                            temp_ball_pos := shifted_board_array; 

                            for i in MAX_PATH_LENGTH - 1 downto 1 loop
                                
                                if impact_index <= i then -- shift the positions after the impact and keep the ones behind it
                                    temp_ball_pos(i).ball := shifted_board_array(i-1).ball;
                                end if;
                            end loop;
    
                            temp_ball_pos(impact_index).ball := ball_impact_pos.ball;
                            shifted_board_array   <= temp_ball_pos;
                            write_board_to_mem  <= '1'; 
                        
                        else
                            shifted_board_array <= shifted_board_array;
                            write_board_to_mem  <= '0'; 
                        end if;
                        
                        temp_ball_pos := (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));
                        path_lookup   := (others => (others => PATH_INVALID));
                        match_found         <= '0'; 

                    when EXPLODING => 
                        path_lookup  := generate_path_lookup(shifted_board_array);                        
                        impact_index := path_lookup(ball_impact_pos.y, ball_impact_pos.x);

                        if impact_index /= PATH_INVALID then

                            temp_ball_pos := shifted_board_array;
                            
                            if group_map_by_color(ball_impact_pos.ball.color)(impact_index) = '1' then
                                -- eliminate all positions to the left of and including impact_index
                                for i in 0 to MAX_PATH_LENGTH - 1 loop
                                    if i <= impact_index then
                                        if group_map_by_color(ball_impact_pos.ball.color)(impact_index - i) = '1' then
                                            temp_ball_pos(impact_index - i).ball.color := NO_BALL;
                                            balls_removed := balls_removed + 1;
                                        else
                                            exit;
                                        end if;
                                    end if;
                                end loop;
                                
                                -- eliminate all positions to the left of and including impact_index
                                for i in 1 to MAX_PATH_LENGTH - 1 loop
                                    if impact_index + i < MAX_PATH_LENGTH then
                                        if group_map_by_color(ball_impact_pos.ball.color)(impact_index + i) = '1' then
                                            temp_ball_pos(impact_index + i).ball.color := NO_BALL;
                                            balls_removed := balls_removed + 1;
                                        else
                                            exit;
                                        end if;
                                    end if;
                                end loop;

                                for i in 0 to MAX_PATH_LENGTH - 1 loop
                                    if i < impact_index then
                                        null; -- shift the balls to fill the empty gap
                                    elsif i + balls_removed < MAX_PATH_LENGTH then
                                        temp_ball_pos(i).ball := temp_ball_pos(i + balls_removed).ball;
                                    else
                                        temp_ball_pos(i).ball.color := NO_BALL;
                                    end if;
                                end loop;

                            end if;

                            -- TODO in order to optimize this furtuer the following functionalities need to be implemented in multiple clock cycles rather than one
                            -- TODO : EXPLODING : (making explotion and gap filling happen in multiple clock cyles)
                            -- TODO : SPAWNING_AND_SHIFTING: (making the entire shifting mechanism happen in multiple clock cycles rather than 1)

                            shifted_board_array <= temp_ball_pos;
                            match_found         <= '1'; 
                            write_board_to_mem  <= '1';

                        else
                            shifted_board_array <= shifted_board_array;
                            match_found         <= '0'; 
                            write_board_to_mem  <= '0'; 
                        end if;
                        
                        balls_removed_reg <= balls_removed + balls_removed_reg; 

                        temp_ball_pos := (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));
                        path_lookup   := (others => (others => PATH_INVALID));


                    when others =>
                        shifted_board_array <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));
                        balls_removed_reg   <= 0;
                        match_found         <= '0'; 
                        write_board_to_mem  <= '0'; 

                end case;

            elsif board_gen_is_valid = '1' then 
                shifted_board_array <= board_array; -- * We get the intial board_array as an input then we register it.
                balls_removed_reg <= 0;
                match_found         <= '0'; 
                write_board_to_mem  <= '1'; 


            else
                shifted_board_array <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));
                balls_removed_reg   <= 0;
                match_found         <= '0'; 
                write_board_to_mem  <= '0'; 

            end if;
        end if;
    end process;

    new_board_array <= shifted_board_array;
    spawn_trigger   <= spawn_trigger_s;
    balls_removed_t <= balls_removed_reg;

end architecture;