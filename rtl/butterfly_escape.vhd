library ieee;

use ieee.std_logic_1164.all;
use work.game_types_pkg.all;
use ieee.numeric_std.all;
use work.board_pkg.all;

entity butterfly_escape is
    port (
        
        CLOCK_50   : in std_logic;
        CLOCK2_50  : in std_logic;

        RESET_N    : in  std_logic;

        -- Input buttons
        Key 		: in std_logic_vector(3 downto 0);

        -- Switches
        SW         : in std_logic_vector(9 downto 0);

        -- LED output
        LEDR        : out std_logic_vector(9 downto 0);

        -- Seven segment outputs
        HEX5       : out std_logic_vector(6 downto 0);
        HEX4       : out std_logic_vector(6 downto 0);
        HEX3       : out std_logic_vector(6 downto 0);
        HEX2       : out std_logic_vector(6 downto 0);
        HEX1       : out std_logic_vector(6 downto 0);
        HEX0       : out std_logic_vector(6 downto 0);

        -- VGA outputs
        VGA_R      : out std_logic_vector(3 downto 0);
        VGA_G      : out std_logic_vector(3 downto 0);
        VGA_B      : out std_logic_vector(3 downto 0);
        VGA_HS     : out std_logic;
        VGA_VS     : out std_logic

		-- -- SDRAM outputs
		-- DRAM_ADDR  : out std_logic_vector (12 downto 0);
		-- DRAM_BA	   : out std_logic_vector (1 downto 0); 
		-- DRAM_CAS_N : out std_logic;
		-- DRAM_CK    : out std_logic;
		-- DRAM_CL    : out std_logic;
		-- DRAM_CS_N  : out std_logic;
		-- DRAM_DQ	   : inout std_logic_vector(15 downto 0);
		-- DRAM_LDQM  : out std_logic;
		-- DRAM_RAS_N : out std_logic;
		-- DRAM_UDQM  : out std_logic;
		-- DRAM_WE_N  : out std_logic;

    );
end entity;

architecture rtl of butterfly_escape is

    -- Constants
    constant CLOCK_FREQUENCY   : integer := 50_000_000;
    constant TRAJECTORY_CYCLES : integer := 100_000;
    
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


    -- timer signals
    signal timer_500ms : std_logic;
    signal timer_1sec : std_logic;
    signal timer_2sec : std_logic; -- TODO 

    -- push button signals
    signal start_game : std_logic;
    signal shoot_ball : std_logic;
    signal turn_left  : std_logic;
    signal turn_right : std_logic;


begin

    ------------------------------------------------------------------
    -- Game FSM
    ------------------------------------------------------------------
    u_game_fsm: entity work.game_fsm
        port map (
            clk             => CLOCK_50,
            reset_n         => RESET_N,
            game_state      => game_state_sig,
            balls_removed   => balls_removed,
            score           => score_sig,
            timer_1sec      => timer_1sec,
            time_sec        => game_time_sig,
            board_is_valid  => board_is_valid,
            lose_condition  => lose_condition

        );

    ------------------------------------------------------------------
    -- Board Generator
    ------------------------------------------------------------------
    u_board_generator: entity work.board_gen
        port map (
            clk              => CLOCK_50,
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
            clk                 => CLOCK_50,
            reset_n             => RESET_N,
            board_array         => generated_board_array,
            board_gen_is_valid  => board_is_valid, 
            game_state          => game_state_sig,
            lfsr_state          => random_32bit,
            new_board_array     => shifted_board_array,
            lose_condition      => lose_condition,
            ball_impact_pos     => ball_impact_position,
            ball_impact         => ball_impact,
            last_position_index => last_position_index,
            balls_removed_t     => balls_removed,
            match_found         => match_found,
            write_board_to_mem  => write_board
 
        );
    
    ------------------------------------------------------------------
    -- Player Finite State Machine
    ------------------------------------------------------------------
    u_player_fsm: entity work.ball_shooting
        port map (
            clk                 => CLOCK_50,
            reset_n             => RESET_N,
            lfsr_state          => random_32bit,
            shoot               => shoot_ball,
            turn_left           => turn_left,
            turn_right          => turn_right,
            game_state          => game_state_sig,
            spawn_color         => player_ball_color,
            degree_out          => degree_sig,
            timer_1sec          => timer_1sec

        );
    ------------------------------------------------------------------
    -- Trajectory Calculator
    ------------------------------------------------------------------
    -- u_trajectory: entity work.trajectory_calc
    --     generic map (
    --         Wait_Cycles => TRAJECTORY_CYCLES
    --     )
    --     port map (
    --         clk     => CLOCK_50,
    --         reset_n => reset_n,
    --         degree  => degree_sig,             
    --         curr_x  => traj_curr_x,        
    --         curr_y  => traj_curr_y,          
    --         next_x  => traj_next_x,          
    --         next_y  => traj_next_y           
    --     );

    ------------------------------------------------------------------
    -- Linear Feedback Shift Register Generator
    ------------------------------------------------------------------
    u_lfsr: entity work.lfsr_generator
        port map (
            clk         => CLOCK_50,
            reset_n     => RESET_N,
            enable      => '1',
            seed_load   => '0',
            seed_in     =>  x"00000000",
            rand_out    => random_32bit
        );

    ------------------------------------------------------------------
    -- LED manager
    ------------------------------------------------------------------
    u_led_manager: entity work.led_manager
        generic map (
            LED_COUNT => 10
        )
        port map (
            clk          => CLOCK_50,
            reset_n      => RESET_N,
            game_state   => game_state_sig,
            degree       => degree_sig,
            LEDR         => LEDR,
            match_found  => match_found,
            timer_500ms  => timer_500ms
        );

    ------------------------------------------------------------------
    -- Seven segment display driver
    ------------------------------------------------------------------
    u_seven_seg: entity work.seven_seg_driver
        port map (
            game_state  => game_state_sig,
            score       => score_sig,
            time_passed => game_time_sig,
            HEX5        => HEX5,
            HEX4        => HEX4,
            HEX3        => HEX3,
            HEX2        => HEX2,
            HEX1        => HEX1,
            HEX0        => HEX0
        );

    ------------------------------------------------------------------
    -- Push Button Controls
    ------------------------------------------------------------------
    u_button_cntrl: entity work.button_ctrl
        port map (
            clk         => CLOCK_50,
            reset_n     => RESET_N,
            key_raw     => Key,
            start_g     => start_game,
            shoot_ball  => shoot_ball,
            turn_left   => turn_left,
            turn_right  => turn_right
    );

    
    ------------------------------------------------------------------
    -- Timer
    ------------------------------------------------------------------
    u_timer: entity work.global_timer
        generic map (
            CLK_FREQ_HZ => CLOCK_FREQUENCY
        )
        port map (
            clk          => CLOCK_50,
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
            clk        => CLOCK_50,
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
        clk         => CLOCK_50,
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
            CLK_50MHz => CLOCK2_50,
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
            clk            => CLOCK_50,
            reset_n        => RESET_N,
            game_state     => game_state_sig,
            degree         => degree_sig,
            board_array    => shifted_board_array,
            score          => score_sig,
            scanline_x     => scanline_x,
            scanline_y     => scanline_y,
            color_out      => vga_color_in,
            board_changed  => write_board,
            ram_read_data  => ram_rdata,
            ram_read_en    => ram_re,
            ram_read_addr  => ram_raddr,
            ram_is_ready   => write_done
            
        );

end architecture;
