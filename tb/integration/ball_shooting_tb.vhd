-------------------------------------------------------------
-- Integration test: test ball's shifting and spawning mechanism
-- with respect to game's main fsm and board generation. 
-------------------------------------------------------------
library ieee;

use ieee.std_logic_textio.all;
use work.game_types_pkg.all;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.board_pkg.all;
use work.lfsr_pkg.all;
use std.textio.all;
use std.env.all;


entity ball_shooting_tb is
end ball_shooting_tb;

architecture testbench of ball_shooting_tb is
    -- Clock and reset
    signal clk                 : std_logic := '0';
    signal reset_n             : std_logic := '1';
    constant CLK_PERIOD        : time := 20 ns; -- 50MHz

    -- LFSR generator signals
    signal lfsr_out            : std_logic_vector(31 downto 0) := (others => '0');
    signal lfsr_valid          : std_logic := '0';

    -- Board generator signals
    signal random_mode         : std_logic := '0';
    signal board_array         : spiral_path_t := (others => (x => 0, y => 0, ball => (color => NO_BALL)));
    signal board_is_valid      : std_logic := '0';
    signal last_position_index : integer range 2 to 31;
    signal ball_impact_position : ball_position; -- this signal hasn't been used

    -- Main Game FSM signals
    signal start_game          : std_logic;
    signal turn_left           : std_logic; 
    signal turn_right          : std_logic;
    signal shoot_p             : std_logic;
    signal game_state          : game_state_t;
    signal degree              : integer range -90 to 90;
    signal score               : integer range 0 to 99;
    signal time_sec            : integer range 0 to 99;
    signal game_time_sig            : integer range 0 to 99;
    signal shifted_board_array : spiral_path_t;
    signal player_ball_color : color_t;

    -- Ball shift FSM signals
    signal new_board_array : spiral_path_t;
    signal lose_condition  : std_logic;
    signal spawn_trigger   : std_logic;
    
    -- timer signals
    signal timer_500ms : std_logic;
    signal timer_1sec : std_logic;
    signal timer_2sec : std_logic; -- TODO 

    -- Timer for ball spawns
    constant SPAWN_RATE_MS     : integer := 1; -- ? Using a low number for testing

    signal ball_impact_pos : ball_position;
    signal ball_impact     : std_logic;
    signal generated_board_array         : spiral_path_t;

    signal match_found : std_logic;
    signal balls_removed : integer range 0 to 99;
    signal ball_impact_idx : integer range 0 to MAX_PATH_LENGTH - 1;
    signal projectile_color : color_t;
    signal write_board : std_logic;
    signal player_state : player_state_t;
    -- Helper procedures

    procedure print_visual_board is
        variable l : line;
        variable path_idx : integer;
        variable PATH_LOOKUP : path_lookup_t;
        variable grid : string(1 to BOARD_WIDTH);
    begin
        write(l, string'("Visual Grid Representation"));
        writeline(output, l);
        write(l, string'("Legend: R=Red, B=Blue, G=Green, Y=Yellow, P=Purple, *=Path, .=Empty"));
        writeline(output, l);
        writeline(output, l);
        
        PATH_LOOKUP := generate_path_lookup(shifted_board_array);
        
        for row in 0 to BOARD_HEIGHT-1 loop
            for col in 0 to BOARD_WIDTH-1 loop
                path_idx := PATH_LOOKUP(row, col);
                
                if path_idx = PATH_INVALID then
                    grid(col+1) := '.'; 
                elsif shifted_board_array(path_idx).ball.color /= NO_BALL then
                    case shifted_board_array(path_idx).ball.color is
                        when RED       => grid(col+1) := 'R';
                        when BLUE      => grid(col+1) := 'B';
                        when GREEN     => grid(col+1) := 'G';
                        when YELLOW    => grid(col+1) := 'Y';
                        when PURPLE    => grid(col+1) := 'P';
                        when SPECIAL_1 => grid(col+1) := 'S';
                        when SPECIAL_2 => grid(col+1) := 'S';
                        when NO_BALL   => grid(col+1) := '*';
                    end case;
                else
                    grid(col+1) := '*'; 
                end if;
            end loop;
            write(l, grid);
            writeline(output, l);
        end loop;
        writeline(output, l);
    end procedure;

    begin 
        ------------------------------------------------------------------
        -- Game FSM
        ------------------------------------------------------------------
        u_game_fsm: entity work.game_fsm
            port map (
                clk             => clk,
                reset_n         => RESET_N,
                game_state      => game_state,
                balls_removed   => balls_removed,
                -- score           => score_sig,
                timer_1sec      => timer_1sec,
                time_sec        => game_time_sig,
                board_is_valid  => board_is_valid,
                lose_condition  => lose_condition,
                board_changed   => write_board
    
            );
    
        ------------------------------------------------------------------
        -- Board Generator
        ------------------------------------------------------------------
        u_board_generator: entity work.board_gen
            port map (
                clk              => clk,
                reset_n          => RESET_N,
                start_generation => start_game,
                random_mode      => random_mode,
                lfsr_state       => lfsr_out,
                board_array      => generated_board_array,
                game_state       => game_state,
                board_is_valid   => board_is_valid,
                last_position    => last_position_index 
    
            );

        ------------------------------------------------------------------
        -- Ball Shift Finite State Machine
        ------------------------------------------------------------------
        u_ball_shift: entity work.ball_shift_fsm
        generic map (
            SPAWN_RATE_MS => 1
        )
            port map (
                clk                 => clk,
                reset_n             => RESET_N,
                board_array         => generated_board_array,
                board_gen_is_valid  => board_is_valid, 
                game_state          => game_state,
                lfsr_state          => lfsr_out,
                new_board_array     => shifted_board_array,
                lose_condition      => lose_condition,
                ball_impact         => ball_impact,
                ball_impact_idx     => ball_impact_idx,
                ball_impact_color   => projectile_color,
                last_position_index => last_position_index,
                balls_removed_t     => balls_removed,
                match_found         => match_found,
                write_board_to_mem  => write_board,
                spawn_trigger       => spawn_trigger
     
            );
    
        ------------------------------------------------------------------
        -- Linear Feedback Shift Register Generator
        ------------------------------------------------------------------
        u_lfsr: entity work.lfsr_generator
            port map (
                clk         => clk,
                reset_n     => RESET_N,
                enable      => '1',
                seed_load   => '0',
                seed_in     =>  x"00000000",
                rand_out    => lfsr_out
            );

        ------------------------------------------------------------------
        -- Timer
        ------------------------------------------------------------------
        u_timer: entity work.global_timer
            port map (
                clk          => clk,
                reset_n      => RESET_N,
                enable       => '1',
                tick_500ms   => timer_500ms,
                tick_1s      => timer_1sec,
                tick_2s      => timer_2sec
            );

        u_player_fsm: entity work.ball_shooting
        port map (
            clk                 => clk,
            reset_n             => RESET_N,
            lfsr_state          => lfsr_out,
            shoot               => shoot_p,
            turn_left           => turn_left,
            turn_right          => turn_right,
            game_state          => game_state,
            player_state_out    => player_state,
            spawn_color         => player_ball_color,
            timer_1sec          => timer_1sec,
            board_changed       => write_board,
            balls_removed       => balls_removed

        );


    -- Clock 
    clk_process: process
    begin
        clk <= '0';
        wait for CLK_PERIOD/2;
        clk <= '1';
        wait for CLK_PERIOD/2;
    end process;
 
    -- Stimulus process
    stim_proc: process

    begin
        
        -- Reset
        reset_n <= '1';
        wait for CLK_PERIOD * 1;
        reset_n <= '0';
        wait for CLK_PERIOD * 1;
        reset_n <= '1';

        -- Test 1: Spawning & Shifting mechanism
        report "========================================";
        report "Test 1: Spawning & Shifting mechanism in";
        report "      normal mode with firing...         ";
        report  "            Game Number 1              ";
        report "========================================";
        
        random_mode <= '0'; 
        start_game <= '1';
        
        wait for CLK_PERIOD * 1.5;

        start_game <= '0';

        print_visual_board;

        -- projectile_color <= SPECIAL_2;
        -- ball_impact_idx <= 10;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';

        wait for CLK_PERIOD * 35;

        -- ball_impact <= '1';
        -- wait for 20 ns;
        -- ball_impact <= '0';

        print_visual_board;
        
        wait for CLK_PERIOD * 1.5;
        wait for 1 ms;

        projectile_color <= SPECIAL_2;
        ball_impact_idx <= 10;
        ball_impact <= '1';
        wait for 20 ns;
        ball_impact <= '0';

        print_visual_board;

        wait for CLK_PERIOD * 80;

        print_visual_board;
        
        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        projectile_color <= RED;

        ball_impact <= '1';
        wait for 20 ns;
        ball_impact <= '0';
        wait for CLK_PERIOD * 80;
        print_visual_board;


        for i in 1 to 100 loop
            wait until spawn_trigger = '1' or lose_condition = '1';
            print_visual_board;

            if lose_condition = '1' then
                report "========================================";
                report "              Game Lost                 ";
                report "========================================";  
                exit;
            end if;

        end loop;

        wait for CLK_PERIOD * 2;


        -- Test 2: Spawning & Shifting mechanism with firing
        report "========================================";
        report "Test 2: Spawning & Shifting mechanism in";
        report "      random mode with firing...        ";
        report  "            Game Number 2              ";
        report "========================================";
        
        reset_n <= '0';
        wait for CLK_PERIOD * 2;

        reset_n <= '1';
        wait for CLK_PERIOD * 2;

        random_mode <= '1';
        wait for CLK_PERIOD * 3;

        start_game <= '1';
        wait for CLK_PERIOD * 2;

        start_game <= '0';
        wait for CLK_PERIOD * 40;

        print_visual_board;

        -- ball_impact_pos <= (x => 4, y => 1, ball => (color => BLUE));

        print_visual_board;


        wait until spawn_trigger = '1';
        wait for CLK_PERIOD * 2;
        print_visual_board;

        wait until spawn_trigger = '1';

        wait for CLK_PERIOD * 30;
        print_visual_board;

        ball_impact <= '1';

        print_visual_board;

        wait for CLK_PERIOD * 2;

        ball_impact <= '0';

        wait for CLK_PERIOD * 50;

        print_visual_board;

        for i in 1 to 100 loop
            wait until spawn_trigger = '1' or lose_condition = '1';
            print_visual_board;

            if lose_condition = '1' then
                report "========================================";
                report "              Game Lost                 ";
                report "========================================";  
                exit;
            end if;

        end loop;

        wait for CLK_PERIOD * 2;
        std.env.finish;

    end process;
    
end architecture;
