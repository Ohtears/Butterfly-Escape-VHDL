library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.game_types_pkg.all;
use work.board_pkg.all;

entity butterfly_escape is
    port (
        clk        : in  std_logic;
        reset_n    : in  std_logic;

        -- Input buttons
        start_p    : in  std_logic;
        turn_left  : in  std_logic;
        turn_right : in  std_logic;
        shoot_p    : in  std_logic;

        -- Switches

        random_board_gen : in std_logic;

        -- LED output
        LEDR        : out std_logic_vector(9 downto 0);

        -- Seven segment outputs
        HEX5       : out std_logic_vector(6 downto 0);
        HEX4       : out std_logic_vector(6 downto 0);
        HEX3       : out std_logic_vector(6 downto 0);
        HEX2       : out std_logic_vector(6 downto 0);
        HEX1       : out std_logic_vector(6 downto 0);
        HEX0       : out std_logic_vector(6 downto 0)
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
    signal random_is_valid     : std_logic;
    signal start_generation    : std_logic;
    signal board_is_valid      : std_logic;
    
    signal lose_condition      : std_logic;
    signal spawn_trigger       : std_logic;

begin

    ------------------------------------------------------------------
    -- Game FSM
    ------------------------------------------------------------------
    u_game_fsm: entity work.game_fsm
        port map (
            clk             => clk,
            reset_n         => reset_n,
            start_p         => start_p,
            turn_left       => turn_left,
            turn_right      => turn_right,
            shoot_p         => shoot_p,
            game_state      => game_state_sig,
            degree          => degree_sig,
            score           => score_sig,
            time_sec        => time_sig,
            lose_condition  => lose_condition

        );

    ------------------------------------------------------------------
    -- Board Generator
    ------------------------------------------------------------------
    u_board_generator: entity work.board_gen
        port map (
            clk              => clk,
            reset_n          => reset_n,
            start_generation => start_generation,
            random_mode      => random_board_gen,
            lfsr_state       => random_32bit,
            board_array      => board_array,
            board_is_valid   => board_is_valid
        );

    ------------------------------------------------------------------
    -- Ball Shift Finite State Machine
    ------------------------------------------------------------------
    u_ball_shift: entity work.ball_shift_fsm
        port map (
            clk                 => clk,
            reset_n             => reset_n,
            board_array         => board_array,
            board_gen_is_valid  => board_is_valid, 
            game_state          => game_state_sig,
            lfsr_state          => random_32bit,
            new_board_array     => shifted_board_array,
            lose_condition      => lose_condition,
            spawn_trigger       => spawn_trigger
        );
    
    ----------------
    --------------------------------------------------
    -- Linear Feedback Shift Register Generator
    ------------------------------------------------------------------
    u_lfsr: entity work.lfsr_generator
        port map (
            clk         => clk,
            reset_n     => reset_n,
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
            clk        => clk,
            reset_n    => reset_n,
            game_state => game_state_sig,
            degree     => degree_sig,
            LEDR        => LEDR
        );

    ------------------------------------------------------------------
    -- Seven segment display driver
    ------------------------------------------------------------------
    u_seven_seg: entity work.seven_seg_driver
        port map (
            clk         => clk,
            reset_n     => reset_n,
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
