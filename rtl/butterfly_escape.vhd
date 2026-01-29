library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.game_types_pkg.all;
use work.board_pkg.all;

entity butterfly_escape is
    port (
        
        CLOCK_50   : in std_logic;

        RESET_N    : in  std_logic;

        -- Input buttons
        Key 		: in std_logic_vector(3 downto 0);

        -- start_p         => Key(0),
        -- turn_left       => Key(1),
        -- turn_right      => Key(2),
        -- shoot_p         => Key(3),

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

    );
end entity;

architecture rtl of butterfly_escape is

    -- Signals to connect submodules
    signal degree_sig          : integer range -90 to 90;
    signal score_sig           : integer range 0 to 99;
    signal time_sig            : integer range 0 to 99;
    signal game_state_sig      : game_state_t;

    signal random_32bit        : std_logic_vector(31 downto 0);
    signal board_array         : spiral_path_t;
    signal shifted_board_array : spiral_path_t;
    signal random_is_valid     : std_logic; -- this signal hasn't been used 
    signal board_is_valid      : std_logic;
    
    signal lose_condition      : std_logic;
    signal spawn_trigger       : std_logic; -- this signal hasn't been used 

    signal last_position_index : integer range 2 to 31;

    signal ball_impact_position : ball_position; -- this signal hasn't been used
    signal ball_impact : std_logic; -- this signal hasn't been used

    -- signal ram_we : std_logic;
    -- signal ram_re : std_logic;
    -- signal ram_addr : std_logic_vector(4 downto 0);
    -- signal ram_rdata : std_logic_vector(31 downto 0);
    -- signal ram_wdata : std_logic_vector(31 downto 0);

    signal vga_color_in : std_logic_vector(11 downto 0);
    signal scanline_x   : std_logic_vector(10 downto 0);
    signal scanline_y   : std_logic_vector(10 downto 0);

begin

    u_vga_controller: entity work.VGA_controller
        port map (
            CLK_50MHz => CLOCK_50,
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

    u_vga_display: entity work.vga_display
        port map (
            clk         => CLOCK_50,
            reset_n     => RESET_N,
            game_state  => game_state_sig,
            degree      => degree_sig,
            board_array => shifted_board_array,
            score       => score_sig,
            time_sec    => time_sig,
            scanline_x  => scanline_x,
            scanline_y  => scanline_y,
            color_out   => vga_color_in
        );

    ------------------------------------------------------------------
    -- Memory
    ------------------------------------------------------------------
    -- u_ram: entity work.memory
    --     generic map (
    --         AddrWidth =>  5,
    --         DataWidth => 32
    --     )
    --     port map (
    --         clk       => CLOCK_50,
    --         WrEN      => ram_we,
    --         RdEN      => ram_re,
    --         Addr      => ram_addr,
    --         dataout   => ram_rdata,
    --         datain    => ram_wdata
    --     );

    ------------------------------------------------------------------
    -- Game FSM
    ------------------------------------------------------------------
    u_game_fsm: entity work.game_fsm
        port map (
            clk             => CLOCK_50,
            reset_n         => RESET_N,
            start_p         => Key(0),
            turn_left       => Key(1),
            turn_right      => Key(2),
            shoot_p         => Key(3),
            game_state      => game_state_sig,
            degree          => degree_sig,
            score           => score_sig,
            time_sec        => time_sig,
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
            start_generation => Key(0),
            random_mode      => SW(0),
            lfsr_state       => random_32bit,
            board_array      => board_array,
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
            board_array         => board_array,
            board_gen_is_valid  => board_is_valid, 
            game_state          => game_state_sig,
            lfsr_state          => random_32bit,
            new_board_array     => shifted_board_array,
            lose_condition      => lose_condition,
            ball_impact_pos     => ball_impact_position,
            ball_impact         => ball_impact,
            spawn_trigger       => spawn_trigger,
            last_position_index => last_position_index
        );
    
    ------------------------------------------------------------------
    -- Player Finite State Machine
    ------------------------------------------------------------------
    u_player_fsm: entity work.ball_shooting
        port map (
            clk                 => CLOCK_50,
            reset_n             => RESET_N,
            game_state          => game_state_sig

        );
        
    --------------------------------------------------
    -- Linear Feedback Shift Register Generator
    ------------------------------------------------------------------
    u_lfsr: entity work.lfsr_generator
        port map (
            clk         => CLOCK_50,
            reset_n     => RESET_N,
            enable      => '1',
            seed_load   => '0',
            seed_in     =>  x"00000000",
            rand_out    => random_32bit,
            rand_valid  => random_is_valid

        );

    ------------------------------------------------------------------
    -- LED manager
    ------------------------------------------------------------------
    u_led_manager: entity work.led_manager
        generic map (
            LED_COUNT => 10
        )
        port map (
            clk        => CLOCK_50,
            reset_n    => RESET_N,
            game_state => game_state_sig,
            degree     => degree_sig,
            LEDR        => LEDR
        );

    ------------------------------------------------------------------
    -- Seven segment display driver
    ------------------------------------------------------------------
    u_seven_seg: entity work.seven_seg_driver
        port map (
            clk         => CLOCK_50,
            reset_n     => RESET_N,
            game_state  => game_state_sig,
            degree      => degree_sig,
            score       => score_sig,
            time_passed => time_sig,
            HEX5        => HEX5,
            HEX4        => HEX4,
            HEX3        => HEX3,
            HEX2        => HEX2,
            HEX1        => HEX1,
            HEX0        => HEX0
        );

end architecture;
