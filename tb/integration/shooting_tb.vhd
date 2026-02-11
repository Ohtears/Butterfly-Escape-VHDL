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


entity shooting_tb is
end shooting_tb;

architecture testbench of shooting_tb is

    signal clk        : std_logic := '0';
    signal reset_n    : std_logic := '1';
    constant BALL_SPEED        : integer := 20;         -- 20 pixels per second
    
    -- Signals to connect submodules

    signal vga_color_in : std_logic_vector(11 downto 0);
    signal scanline_x   : std_logic_vector(10 downto 0);
    signal scanline_y   : std_logic_vector(10 downto 0);
    signal game_state_sig      : game_state_t;
    signal degree_sig          : integer range -90 to 90;
    signal generated_board_array         : spiral_path_t;
    signal score_sig           : integer range 0 to 99;
    signal game_time_sig            : integer range 0 to 99;
    signal random_32bit          : std_logic_vector(31 downto 0);
    signal shifted_board_array : spiral_path_t;
    signal board_is_valid      : std_logic;
    signal projectile_color : color_t;
    
    signal lose_condition      : std_logic;

    signal last_position_index : integer range 2 to 31;

    signal ball_impact_position : ball_position; -- this signal hasn't been used
    signal ball_impact : std_logic; -- this signal hasn't been used

    signal balls_removed : integer range 0 to 99;
    signal player_ball_color : color_t;

    signal match_found: std_logic;
    
    signal ram_we    : std_logic := '0';
    signal ram_re    : std_logic := '0';
    signal ram_raddr  : std_logic_vector(4 downto 0) := (others => '0');
    signal ram_waddr  : std_logic_vector(4 downto 0) := (others => '0');
    signal ram_rdata : std_logic_vector(31 downto 0) := (others => '0');
    signal ram_wdata : std_logic_vector(31 downto 0) := (others => '0');
    signal write_done: std_logic;
    signal write_board : std_logic;

    signal Key : std_logic_vector(3 downto 0);
    signal SW : std_logic_vector(9 downto 0);

    -- timer signals
    signal timer_500ms : std_logic;
    signal timer_1sec : std_logic;
    signal timer_2sec : std_logic; -- TODO 

    -- push button signals
    signal start_game : std_logic;
    signal shoot_ball : std_logic;
    signal turn_left  : std_logic;
    signal turn_right : std_logic;

    signal spawn_trigger : std_logic;
    signal ball_impact_idx : integer range 0 to MAX_PATH_LENGTH - 1;
    
    -- Trajectory signals
    signal traj_next_x : integer;
    signal traj_next_y : integer;
    signal proj_x_sig : integer range 0 to 639;
    signal proj_y_sig : integer range 0 to 479;
    signal proj_is_air_borne : std_logic;
    signal proj_pixel_color : std_logic_vector(11 downto 0);
    signal proj_pixel_valid : std_logic;
    signal player_has_shot : std_logic;
    
    signal VGA_R  : std_logic_vector(3 downto 0);
    signal VGA_G  : std_logic_vector(3 downto 0);
    signal VGA_B  : std_logic_vector(3 downto 0);
    signal VGA_HS : std_logic;
    signal VGA_VS : std_logic;
    signal name : std_logic;
    signal player_state : player_state_t;

    signal timer_3sec : std_logic;

    constant CLK_PERIOD        : time := 20 ns; -- 50MHz
    signal random_gen_mode : std_logic;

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
                game_state      => game_state_sig,
                balls_removed   => balls_removed,
                score           => score_sig,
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
                random_mode      => SW(0),
                lfsr_state       => random_32bit,
                board_array      => generated_board_array,
                game_state       => game_state_sig,
                board_is_valid   => board_is_valid,
                last_position    => last_position_index 
    
            );
    
        ------------------------------------------------------------------
        -- Ball Shift Finite State Machine
        ------------------------------------------------------------------
        u_ball_shift: entity work.ball_shift_fsm
            port map (
                clk                 => clk,
                reset_n             => RESET_N,
                board_array         => generated_board_array,
                board_gen_is_valid  => board_is_valid, 
                game_state          => game_state_sig,
                lfsr_state          => random_32bit,
                new_board_array     => shifted_board_array,
                lose_condition      => lose_condition,
                ball_impact_idx     => ball_impact_idx,
                ball_impact_color   => projectile_color,
                ball_impact         => ball_impact,
                -- timer_2sec          => timer_2sec,
                last_position_index => last_position_index,
                balls_removed_t     => balls_removed,
                match_found         => match_found,
                write_board_to_mem  => write_board,
                spawn_trigger       => spawn_trigger
     
            );
        
        ------------------------------------------------------------------
        -- Player Finite State Machine
        ------------------------------------------------------------------
        u_player_fsm: entity work.ball_shooting
            port map (
                clk                 => clk,
                reset_n             => RESET_N,
                lfsr_state          => random_32bit,
                shoot               => shoot_ball,
                turn_left           => turn_left,
                turn_right          => turn_right,
                game_state          => game_state_sig,
                player_state_out        => player_state,
                spawn_color         => player_ball_color,
                degree_out          => degree_sig,
                timer_1sec          => timer_1sec,
                player_shot         => player_has_shot,
                balls_removed       => balls_removed,
                board_changed       => write_board
    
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
                rand_out    => random_32bit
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
    
        ------------------------------------------------------------------
        -- Memory
        ------------------------------------------------------------------
        u_ram: entity work.memory
            generic map (
                AddrWidth =>  5,
                DataWidth => 32
            )
            port map (
                clk        => clk,
                WrEN       => ram_we,
                RdEN       => ram_re,
                read_addr  => ram_raddr,
                write_addr => ram_waddr,
                dataout    => ram_rdata,
                datain     => ram_wdata
    
            );
            
        ------------------------------------------------------------------
        -- Board to Ram
        ------------------------------------------------------------------
        u_board_to_ram: entity work.board_to_ram
        port map (
            clk         => clk,
            reset_n     => RESET_N,
            board_array => shifted_board_array,
            write_board => write_board, 
            ram_we      => ram_we,
            ram_addr    => ram_waddr,
            ram_wdata   => ram_wdata,
            write_done  => write_done
        );
    
        ------------------------------------------------------------------
        -- VGA Controller
        ------------------------------------------------------------------
        u_vga_controller: entity work.VGA_controller
            port map (
                CLK_50MHz => clk,
                VS        => VGA_VS,
                HS        => VGA_HS,
                RED       => VGA_R,
                GREEN     => VGA_G,
                BLUE      => VGA_B,
                RESET     => not RESET_N,
                ColorIN   => vga_color_in,
                ScanlineX => scanline_x,
                ScanlineY => scanline_y
            );
    
        ------------------------------------------------------------------
        -- VGA Display Manager
        ------------------------------------------------------------------
        u_vga_display: entity work.vga_display
            port map (
                clk              => clk,
                reset_n          => RESET_N,
                game_state       => game_state_sig,
                degree           => degree_sig,
                board_array      => shifted_board_array,
                score            => score_sig,
                scanline_x       => scanline_x,
                scanline_y       => scanline_y,
                color_out        => vga_color_in,
                player_color     => projectile_color,
                board_changed    => write_board,
                player_state     => player_state,
                ram_read_data    => ram_rdata,
                ram_read_en      => ram_re,
                ram_read_addr    => ram_raddr,
                ram_is_ready     => write_done,
                proj_pixel_rgb   => proj_pixel_color,
                proj_pixel_valid => proj_pixel_valid
            );
    
        ------------------------------------------------------------------
        -- Projectile Finite State Machine
        ------------------------------------------------------------------
        u_projectile_fsm: entity work.projectile_fsm
            generic map (
                CANNON_X           => 320,
                CANNON_Y           => 450,
                SPEED_PX_PER_FRAME => 8
            )
            port map (
                clk             => clk,
                reset_n         => RESET_N,
                shoot           => player_has_shot,
                degree          => degree_sig,
                collision       => ball_impact,
                proj_x          => proj_x_sig,
                proj_y          => proj_y_sig,
                proj_airborne   => proj_is_air_borne,
                proj_color      => player_ball_color,
                proj_color_out  => projectile_color
            );
    
        ------------------------------------------------------------------
        -- Collision Detector
        ------------------------------------------------------------------
        u_collision_detector: entity work.collision_detector
            port map (
                clk             => clk,
                reset_n         => RESET_N,
                proj_x          => proj_x_sig,
                proj_y          => proj_y_sig,
                proj_valid      => proj_is_air_borne,
                board_array     => shifted_board_array,
                impact_occured  => ball_impact,
                ball_impact_idx => ball_impact_idx
            );
        
        ------------------------------------------------------------------
        -- Projectile Ball Renderer
        ------------------------------------------------------------------
        u_projectile_renderer: entity work.projectile_renderer
            port map (
                proj_x        => proj_x_sig,
                proj_y        => proj_y_sig,
                proj_valid    => proj_is_air_borne,
                proj_color    => projectile_color,            
                scanline_x    => scanline_x,
                scanline_y    => scanline_y,
                pixel_color   => proj_pixel_color,
                pixel_valid   => proj_pixel_valid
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
        
        random_gen_mode <= '0'; -- random mode
        start_game <= '0'; -- start game
        
        wait for CLK_PERIOD * 1.5;

        start_game <= '1';

        print_visual_board;

        turn_left <= '1'; -- turn left
        wait for CLK_PERIOD;
        turn_left <= '0';
        wait for CLK_PERIOD;
        turn_left <= '1';
        wait for CLK_PERIOD;
        turn_left <= '0';

        wait for CLK_PERIOD * 31;

        print_visual_board;

        wait until spawn_trigger = '1';
        wait for CLK_PERIOD * 2;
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

        wait for CLK_PERIOD * 5;

        report "HELLO";
        shoot_ball <= '1'; -- shooting
        wait for 30 ns;
        shoot_ball <= '0';

        print_visual_board;

        wait for CLK_PERIOD * 1.5;

        print_visual_board;

        wait for CLK_PERIOD * 1;

        -- ball_impact <= '0';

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
