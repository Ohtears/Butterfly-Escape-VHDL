library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.game_types_pkg.all;
use work.board_pkg;

entity butterfly_escape is
    port (
        clk        : in  std_logic;
        reset_n    : in  std_logic;

        -- Input buttons
        start_p    : in  std_logic;
        turn_left  : in  std_logic;
        turn_right : in  std_logic;
        shoot_p    : in  std_logic;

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
    signal game_state_sig : game_state_t;
    signal degree_sig     : integer range -90 to 90;
    signal score_sig      : integer range 0 to 99;
    signal time_sig       : integer range 0 to 99;

begin

    ------------------------------------------------------------------
    -- Game FSM
    ------------------------------------------------------------------
    u_game_fsm: entity work.game_fsm
        port map (
            clk        => clk,
            reset_n    => reset_n,
            start_p    => start_p,
            turn_left  => turn_left,
            turn_right => turn_right,
            shoot_p    => shoot_p,
            game_state => game_state_sig,
            degree     => degree_sig,
            score      => score_sig,
            time_sec   => time_sig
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
