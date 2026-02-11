library ieee;

use ieee.std_logic_1164.all;
use work.game_types_pkg.all;
use ieee.numeric_std.all;
use work.board_pkg.all;


entity ball_shift_fsm is
    generic (
        SPAWN_RATE_MS   : integer := 4000  -- Spawn new ball every 2000ms (also shifts existing balls)
    );
    port (
        clk                 : in std_logic;
        reset_n             : in std_logic;
        
        lfsr_state          : in std_logic_vector(31 downto 0);
        last_position_index : in integer range 2 to 31;
        board_array         : in spiral_path_t;
        game_state          : in game_state_t;
        board_gen_is_valid  : in std_logic;
        ball_impact         : in std_logic;
        ball_impact_idx     : in integer range 0 to MAX_PATH_LENGTH - 1;
        ball_impact_color   : in color_t;
        -- timer_2sec          : in std_logic;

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
    
    signal temp_ball_pos_reg    : spiral_path_t;
    signal shift_counter        : integer range -1 to MAX_PATH_LENGTH - 1;
    signal explosive_counter_1  : integer range -1 to MAX_PATH_LENGTH - 1;
    signal explosive_counter_2  : integer range -1 to MAX_PATH_LENGTH - 1;
    signal explosive_counter_3  : integer range -1 to MAX_PATH_LENGTH - 1;
    signal left_side_compl : std_logic;
    signal right_side_compl : std_logic;
    signal special_1_compl : std_logic;
    signal special_2_compl : std_logic;
    signal index_impact_group : integer range 0 to MAX_PATH_LENGTH - 1; -- whats the most left '1' in temp_group where the impact happened.

    signal ball_state : ball_op_state_t;
    signal NEXT_STATE : ball_op_state_t;
    signal pending_impact       : std_logic;
    signal pending_impact_idx   : integer range 0 to MAX_PATH_LENGTH - 1;
    signal pending_impact_color : color_t;
    signal most_left_imp_idx_spc: integer range 0 to MAX_PATH_LENGTH - 1 := 0;

    signal shifted_board_array : spiral_path_t;
    signal end_position_filled : std_logic;

    -- ? Using a Group to determine where consecutive colors exist so we could easily explode them when they are hit.

    type group_map_t is array (MAX_PATH_LENGTH - 1 downto 0) of std_logic; -- '1' means this index is part of a group of 3+
    type group_map_by_color_t is array (color_t) of group_map_t; 
    signal group_map_by_color : group_map_by_color_t;
    signal temp_group_reg : group_map_by_color_t;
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
        case color_val is
            when 0 => spawn_color <= RED;
            when 1 => spawn_color <= BLUE;
            when 2 => spawn_color <= GREEN;
            when 3 => spawn_color <= YELLOW;
            when others => spawn_color <= PURPLE;
        end case;
    end process;

    -- TODO: Merge with global timer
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
    fsm_change_process: process(ball_state, board_gen_is_valid, game_state, spawn_trigger_s, pending_impact,
     write_board_to_mem, match_found, left_side_compl, right_side_compl, pending_impact_color, special_1_compl, special_2_compl)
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
                    if pending_impact = '1' then
                        NEXT_STATE <= CHECKING;

                    elsif spawn_trigger_s = '1' then
                        NEXT_STATE <= SPAWNING_AND_SHIFTING;
                    
                    else 
                        NEXT_STATE <= QUEUE;
                    end if;
                
                when CHECKING => -- * in this stage i only add the player ball and shift the balls after it.  

                    if write_board_to_mem = '1' then   
                        if pending_impact_color = SPECIAL_1 then
                            NEXT_STATE <= EXPLODING_SPECIAL_1;

                        elsif pending_impact_color = SPECIAL_2 then
                            NEXT_STATE <= EXPLODING_SPECIAL_2;
                        else 
                            NEXT_STATE <= EXPLODING;
                        end if ;
                    else 
                        NEXT_STATE <= CHECKING;

                    end if;

                when EXPLODING =>
                    if match_found = '1' then
                        NEXT_STATE <= EXPLODING_LEFT;
                    else
                        NEXT_STATE <= QUEUE;
                    end if;

                when EXPLODING_LEFT => 
                    if left_side_compl = '1' then
                        NEXT_STATE <= EXPLODING_RIGHT;
                    else
                        NEXT_STATE <= EXPLODING_LEFT;
                    end if;

                when EXPLODING_RIGHT =>
                    if right_side_compl = '1' then 
                        NEXT_STATE <= EXPLODING_COMPACT;
                    else 
                        NEXT_STATE <= EXPLODING_RIGHT;
                    end if;

                when EXPLODING_COMPACT => 
                    if write_board_to_mem = '1' then    
                        NEXT_STATE <= QUEUE;

                    else
                        NEXT_STATE <= EXPLODING_COMPACT;
                    end if;

                when EXPLODING_SPECIAL_1 => --  remove radius 3
                    if special_1_compl = '1' then
                        NEXT_STATE <= EXPLODING_COMPACT;
                    else 
                        NEXT_STATE <= EXPLODING_SPECIAL_1;
                    end if;
                    
                when EXPLODING_SPECIAL_2 => -- remove 6 balls behind
                    if special_2_compl = '1' then
                        NEXT_STATE <= EXPLODING_COMPACT;
                    else
                        NEXT_STATE <= EXPLODING_SPECIAL_2;
                    end if;

                when SPAWNING_AND_SHIFTING =>
                    if write_board_to_mem = '1' then
                        NEXT_STATE <= QUEUE;
                    else
                        NEXT_STATE <= SPAWNING_AND_SHIFTING;
                    end if; 

                when others => 
                    NEXT_STATE     <= IDLE;
            end case;
        else 
            NEXT_STATE <= IDLE;
        end if;
    end process;

    
    -- Main process
    fsm_clk_process: process(clk, reset_n)
        variable balls_removed  : integer range 0 to 32;
        variable most_left_group_idx : integer range 0 to MAX_PATH_LENGTH - 1;
    begin
        balls_removed  := 0;
        most_left_group_idx := 0;

        if reset_n = '0'then
            shifted_board_array <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));
            temp_ball_pos_reg   <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));
            ball_state          <= IDLE;
            match_found         <= '0';
            balls_removed_reg   <= 0;
            write_board_to_mem  <= '0';
            shift_counter       <= MAX_PATH_LENGTH - 1;
            temp_group_reg <= (others => (others => '0'));
            explosive_counter_3 <= 0;
            explosive_counter_2 <= 0;
            explosive_counter_1 <= 0;
            left_side_compl <= '0';
            right_side_compl <= '0';
            pending_impact <= '0';
            pending_impact_idx <= 0;
            pending_impact_color <= NO_BALL;
            special_1_compl <= '0';
            special_2_compl <= '0';
            index_impact_group <= 0;
            most_left_imp_idx_spc <= 0;
            

        elsif rising_edge(clk) then
            ball_state <= NEXT_STATE;


            if ball_impact = '1' and pending_impact = '0' then --* added this because impact could happen when we are not in the queue state
                pending_impact       <= '1';
                pending_impact_idx   <= ball_impact_idx;
                pending_impact_color <= ball_impact_color;
            end if;

            if game_state = Game then -- * a feedback loop is created after the board_array is inserted as an input

                case NEXT_STATE is 

                    when SPAWNING_AND_SHIFTING => 
                        -- ? spawning position (3, 4) is always at index 0 at both deterministic & random 
                        
                        if shift_counter > 0 then
                            temp_ball_pos_reg(0) <= (x => 3, y => 4, ball => (color => spawn_color));

                            temp_ball_pos_reg(shift_counter).x    <= shifted_board_array(shift_counter).x;
                            temp_ball_pos_reg(shift_counter).y    <= shifted_board_array(shift_counter).y;
                            temp_ball_pos_reg(shift_counter).ball <= shifted_board_array(shift_counter-1).ball;
                            shift_counter <= shift_counter - 1;
                            write_board_to_mem <= '0';

                        else
                            shifted_board_array <= temp_ball_pos_reg;
                            write_board_to_mem  <= '1';

                        end if;
                        match_found         <= '0'; 
                        temp_group_reg <= (others => (others => '0'));
                        explosive_counter_2 <= 0;
                        explosive_counter_3 <= 0;
                        explosive_counter_1 <= 0;
                        left_side_compl <= '0';
                        right_side_compl <= '0';
                        special_1_compl <= '0';
                        special_2_compl <= '0';
                        balls_removed_reg <= 0;
                        index_impact_group <= 0;
                        most_left_imp_idx_spc <= 0;


                    when QUEUE =>
                        shifted_board_array <= shifted_board_array;
                        temp_ball_pos_reg   <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));
                        match_found         <= '0'; 
                        write_board_to_mem  <= '0'; 
                        shift_counter       <= MAX_PATH_LENGTH - 1;
                        temp_group_reg <= (others => (others => '0'));
                        explosive_counter_2 <= 0;
                        explosive_counter_1 <= 0;
                        left_side_compl <= '0';
                        right_side_compl <= '0';
                        explosive_counter_3 <= 0;
                        special_1_compl <= '0';
                        special_2_compl <= '0';
                        balls_removed_reg <= 0;
                        index_impact_group <= 0;
                        most_left_imp_idx_spc <= 0;


                    when CHECKING => --! edge case: if the ball is shooted at an empty position it will continue to shift without falling back
                        -- shift the positions after the impact and keep the ones behind it
                        -- ! edge case: if impact happens when we are in the shifting stages.  todo: we need to hold impact
                        if pending_impact_idx <= shift_counter and shift_counter > 0 then
                            temp_ball_pos_reg(shift_counter).x    <= shifted_board_array(shift_counter).x;
                            temp_ball_pos_reg(shift_counter).y    <= shifted_board_array(shift_counter).y;
                            temp_ball_pos_reg(shift_counter).ball <= shifted_board_array(shift_counter-1).ball;
                            shift_counter <= shift_counter - 1;
                            write_board_to_mem <= '0';

                        elsif shift_counter >= 0 then
                            temp_ball_pos_reg(pending_impact_idx).ball.color <= pending_impact_color;

                            temp_ball_pos_reg(shift_counter).x    <= shifted_board_array(shift_counter).x;
                            temp_ball_pos_reg(shift_counter).y    <= shifted_board_array(shift_counter).y;
                            temp_ball_pos_reg(shift_counter).ball <= shifted_board_array(shift_counter).ball;
                            shift_counter <= shift_counter - 1;

                        else 
                            shifted_board_array <= temp_ball_pos_reg;
                            write_board_to_mem  <= '1';

                        end if;

                        temp_group_reg <= (others => (others => '0'));
                        match_found <= '0'; 
                        explosive_counter_3 <= 0;
                        explosive_counter_2 <= 0;
                        explosive_counter_1 <= 0;
                        left_side_compl <= '0';
                        right_side_compl <= '0';
                        pending_impact <= '0';
                        special_1_compl <= '0';
                        special_2_compl <= '0';
                        balls_removed_reg <= 0;
                        index_impact_group <= 0;
                        most_left_imp_idx_spc <= 0;


                    when EXPLODING => 
                        temp_ball_pos_reg   <= shifted_board_array;
                        write_board_to_mem  <= '0';
                        shifted_board_array <= shifted_board_array;
                        shift_counter       <= MAX_PATH_LENGTH - 1;

                        if group_map_by_color(pending_impact_color)(pending_impact_idx) = '1' then
                            temp_group_reg <= group_map_by_color;
                            match_found <= '1';
                        else
                            match_found <= '0';
                        end if;

                        explosive_counter_3 <= 0;
                        explosive_counter_2 <= 0;
                        explosive_counter_1 <= 0;          
                        left_side_compl <= '0';
                        right_side_compl <= '0';
                        special_1_compl <= '0';
                        special_2_compl <= '0';
                        index_impact_group <= 0;
                        most_left_imp_idx_spc <= 0;


                    when EXPLODING_LEFT => 
                        shift_counter       <= MAX_PATH_LENGTH - 1;
                        write_board_to_mem  <= '0';
                        explosive_counter_3 <= 0;
                        explosive_counter_2 <= 0;
                        shifted_board_array <= shifted_board_array;
                        match_found         <= '0'; 
                        right_side_compl <= '0';
                        special_1_compl <= '0';
                        special_2_compl <= '0';
                        most_left_imp_idx_spc <= 0;


                        -- eliminate all positions to the left of and including ball_impact_idx
                        if explosive_counter_1 <= MAX_PATH_LENGTH - 1 and explosive_counter_1 <= pending_impact_idx and
                            temp_group_reg(pending_impact_color)(pending_impact_idx - explosive_counter_1) = '1' then
                                temp_ball_pos_reg(pending_impact_idx - explosive_counter_1).ball.color <= NO_BALL;

                                balls_removed := balls_removed + 1;
                                explosive_counter_1 <= explosive_counter_1 + 1;
                                most_left_group_idx := most_left_group_idx + 1;
                        else
                            left_side_compl <= '1';
                            index_impact_group <= pending_impact_idx - explosive_counter_1 + 1;

                        end if;

                        balls_removed_reg <= balls_removed + balls_removed_reg; 


                    when EXPLODING_RIGHT => 
                        shift_counter       <= MAX_PATH_LENGTH - 1;
                        explosive_counter_3 <= 0;
                        write_board_to_mem  <= '0';
                        explosive_counter_1 <= 0;
                        shifted_board_array <= shifted_board_array;
                        match_found         <= '0'; 
                        left_side_compl <= '0';
                        special_1_compl <= '0';
                        special_2_compl <= '0';
                        most_left_imp_idx_spc <= 0;
                        
                        -- eliminate all positions to the right of ball_impact_idx

                        if explosive_counter_2 + pending_impact_idx < MAX_PATH_LENGTH - 1 and
                            temp_group_reg(pending_impact_color)(pending_impact_idx + explosive_counter_2 + 1) = '1' then
                                temp_ball_pos_reg(pending_impact_idx + explosive_counter_2 + 1).ball.color <= NO_BALL;

                                balls_removed := balls_removed + 1;
                                explosive_counter_2 <= explosive_counter_2 + 1;
                        else
                            right_side_compl <= '1';
                        end if;

                        balls_removed_reg <= balls_removed + balls_removed_reg; 

                    when EXPLODING_SPECIAL_1 =>
                        shift_counter       <= MAX_PATH_LENGTH - 1;
                        write_board_to_mem  <= '0';
                        explosive_counter_3 <= 0;
                        explosive_counter_2 <= 0;
                        shifted_board_array <= shifted_board_array;
                        match_found         <= '0'; 
                        right_side_compl <= '0';
                        left_side_compl <= '0';
                        special_2_compl <= '0';

                        temp_ball_pos_reg(pending_impact_idx).ball.color <= NO_BALL;

                        -- remove balls to the right (up to 3, check edges)
                        if pending_impact_idx + 1 < MAX_PATH_LENGTH then
                            temp_ball_pos_reg(pending_impact_idx + 1).ball.color <= NO_BALL;
                            balls_removed := balls_removed + 1;
                        end if;
                        if pending_impact_idx + 2 < MAX_PATH_LENGTH then
                            temp_ball_pos_reg(pending_impact_idx + 2).ball.color <= NO_BALL;
                            balls_removed := balls_removed + 1;
                        end if;
                        if pending_impact_idx + 3 < MAX_PATH_LENGTH then
                            temp_ball_pos_reg(pending_impact_idx + 3).ball.color <= NO_BALL;
                            balls_removed := balls_removed + 1;
                        end if;

                        most_left_imp_idx_spc <= pending_impact_idx;
                    
                        -- remove balls to the left (up to 3, check edges)
                        if pending_impact_idx - 1 >= 0 then
                            temp_ball_pos_reg(pending_impact_idx - 1).ball.color <= NO_BALL;
                            balls_removed := balls_removed + 1;
                            most_left_imp_idx_spc <= pending_impact_idx - 1;
                        end if;
                        if pending_impact_idx - 2 >= 0 then
                            temp_ball_pos_reg(pending_impact_idx - 2).ball.color <= NO_BALL;
                            balls_removed := balls_removed + 1;
                            most_left_imp_idx_spc <= pending_impact_idx - 2;
                        end if;
                        if pending_impact_idx - 3 >= 0 then
                            temp_ball_pos_reg(pending_impact_idx - 3).ball.color <= NO_BALL;
                            balls_removed := balls_removed + 1;
                            most_left_imp_idx_spc <= pending_impact_idx - 3;
                        end if;
                    
                        special_1_compl <= '1';
                        balls_removed_reg <= balls_removed;                         


                    when EXPLODING_SPECIAL_2 => 
                        shift_counter       <= MAX_PATH_LENGTH - 1;
                        write_board_to_mem  <= '0';
                        explosive_counter_3 <= 0;
                        explosive_counter_2 <= 0;
                        shifted_board_array <= shifted_board_array;
                        match_found         <= '0'; 
                        right_side_compl <= '0';
                        left_side_compl <= '0';
                        special_1_compl <= '0';
                        most_left_imp_idx_spc <= 0;

                        
                        temp_ball_pos_reg(pending_impact_idx).ball.color <= NO_BALL;

                        -- elinimate the impact index and 6 balls behind it
                        if pending_impact_idx - 1 >= 0 then
                            temp_ball_pos_reg(pending_impact_idx - 1).ball.color <= NO_BALL;
                            balls_removed := balls_removed + 1;
                            -- most_left_imp_idx_spc <= pending_impact_idx - 1;
                        end if;
                        if pending_impact_idx - 2 >= 0 then
                            temp_ball_pos_reg(pending_impact_idx - 2).ball.color <= NO_BALL;
                            balls_removed := balls_removed + 1;
                            -- most_left_imp_idx_spc <= pending_impact_idx - 2;
                        end if;
                        if pending_impact_idx - 3 >= 0 then
                            temp_ball_pos_reg(pending_impact_idx - 3).ball.color <= NO_BALL;
                            balls_removed := balls_removed + 1;
                            -- most_left_imp_idx_spc <= pending_impact_idx - 3;
                        end if;
                        -- remove balls to the left (up to 3, check edges)
                        if pending_impact_idx - 4 >= 0 then
                            temp_ball_pos_reg(pending_impact_idx - 4).ball.color <= NO_BALL;
                            balls_removed := balls_removed + 1;
                            -- most_left_imp_idx_spc <= pending_impact_idx - 4;
                        end if;
                        if pending_impact_idx - 5 >= 0 then
                            temp_ball_pos_reg(pending_impact_idx - 5).ball.color <= NO_BALL;
                            balls_removed := balls_removed + 1;
                            -- most_left_imp_idx_spc <= pending_impact_idx - 5;
                        end if;
                        if pending_impact_idx - 6 >= 0 then
                            temp_ball_pos_reg(pending_impact_idx - 6).ball.color <= NO_BALL;
                            balls_removed := balls_removed + 1;
                            -- most_left_imp_idx_spc <= pending_impact_idx - 6;
                        end if;

                        balls_removed_reg <= explosive_counter_1;  
                        special_2_compl <= '1';                       


                    when EXPLODING_COMPACT => 

                        explosive_counter_1 <= 0;
                        explosive_counter_2 <= 0;
                        match_found         <= '0'; 
                        left_side_compl     <= '0';
                        shift_counter       <= MAX_PATH_LENGTH - 1;
                        right_side_compl    <= '0';
                        special_1_compl <= '0';
                        special_2_compl <= '0';

                        if pending_impact_color = SPECIAL_1 then
                            if explosive_counter_3 >= most_left_imp_idx_spc  then
                                if explosive_counter_3 + balls_removed_reg  < MAX_PATH_LENGTH - 1 then
                                    -- shift left
                                    temp_ball_pos_reg(explosive_counter_3).ball <=
                                        temp_ball_pos_reg(explosive_counter_3 + balls_removed_reg).ball;
                                else
                                    -- fill gap at end
                                    temp_ball_pos_reg(explosive_counter_3).ball.color <= NO_BALL;
                                end if;
                                -- advance counter in exactly one place
                                explosive_counter_3 <= explosive_counter_3 + 1;
                            
                            else
                                -- finished processing entire path
                                shifted_board_array <= temp_ball_pos_reg;
                                write_board_to_mem  <= '1';
                                pending_impact <= '0';
                                pending_impact_idx <= 0;
                                pending_impact_color <= NO_BALL;
                                index_impact_group <= 0;
                                most_left_imp_idx_spc <= 0;

                            end if;

                        elsif pending_impact_color = SPECIAL_2 then

                            if explosive_counter_3 + balls_removed_reg < MAX_PATH_LENGTH - 1 then
                                if explosive_counter_3 >= pending_impact_idx - 6 then
                                    -- shift left
                                    temp_ball_pos_reg(explosive_counter_3).ball <=
                                        temp_ball_pos_reg(explosive_counter_3 + balls_removed_reg).ball;
                                else
                                    -- fill gap at end
                                    temp_ball_pos_reg(explosive_counter_3).ball.color <= NO_BALL;
                                end if;
                                -- advance counter in exactly one place
                                explosive_counter_3 <= explosive_counter_3 + 1;
                            
                            else
                                -- finished processing entire path
                                shifted_board_array <= temp_ball_pos_reg;
                                write_board_to_mem  <= '1';
                                pending_impact <= '0';
                                pending_impact_idx <= 0;
                                pending_impact_color <= NO_BALL;
                                index_impact_group <= 0;
                                most_left_imp_idx_spc <= 0;

                            end if;

                        else
                            if explosive_counter_3 < MAX_PATH_LENGTH - 1 then
                                
                                if explosive_counter_3 >= index_impact_group then
                                    if explosive_counter_3 + balls_removed_reg < MAX_PATH_LENGTH then
                                        -- shift left
                                        temp_ball_pos_reg(explosive_counter_3).ball <=
                                            temp_ball_pos_reg(explosive_counter_3 + balls_removed_reg).ball;
                                    else
                                        -- fill gap at end
                                        temp_ball_pos_reg(explosive_counter_3).ball.color <= NO_BALL;
                                    end if;
                                end if;
                            
                                -- advance counter in exactly one place
                                explosive_counter_3 <= explosive_counter_3 + 1;
                            
                            else
                                -- finished processing entire path
                                shifted_board_array <= temp_ball_pos_reg;
                                write_board_to_mem  <= '1';
                                pending_impact <= '0';
                                pending_impact_idx <= 0;
                                pending_impact_color <= NO_BALL;
                                index_impact_group <= 0;
                                most_left_imp_idx_spc <= 0;

                            end if;
                        end if;


                    when others =>
                        temp_ball_pos_reg   <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));
                        shifted_board_array <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));
                        balls_removed_reg   <= 0;
                        match_found         <= '0'; 
                        write_board_to_mem  <= '0'; 
                        shift_counter       <= MAX_PATH_LENGTH - 1;
                        left_side_compl <= '0';
                        right_side_compl <= '0';    
                        pending_impact <= '0';
                        pending_impact_idx <= 0;
                        pending_impact_color <= NO_BALL;            
                        balls_removed_reg <= 0;
                        index_impact_group <= 0;
                        most_left_imp_idx_spc <= 0;



                end case;

            elsif board_gen_is_valid = '1' then 
                shifted_board_array <= board_array; -- * We get the intial board_array as an input then we register it.
                balls_removed_reg <= 0;
                match_found         <= '0'; 
                write_board_to_mem  <= '1'; 
                shift_counter       <= MAX_PATH_LENGTH - 1;
                temp_ball_pos_reg   <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));
                left_side_compl <= '0';
                right_side_compl <= '0';
                pending_impact <= '0';
                pending_impact_idx <= 0;
                pending_impact_color <= NO_BALL;
                balls_removed_reg <= 0;
                index_impact_group <= 0;

            else
                shifted_board_array <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));
                temp_ball_pos_reg   <= (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));
                balls_removed_reg   <= 0;
                match_found         <= '0'; 
                write_board_to_mem  <= '0';
                shift_counter       <= MAX_PATH_LENGTH - 1; 
                left_side_compl <= '0';
                right_side_compl <= '0';
                pending_impact <= '0';
                pending_impact_idx <= 0;
                pending_impact_color <= NO_BALL;
                balls_removed_reg <= 0;
                index_impact_group <= 0;
                
            end if;
        end if;
    end process;

    new_board_array <= shifted_board_array;
    spawn_trigger   <= spawn_trigger_s;
    balls_removed_t <= balls_removed_reg;

end architecture;