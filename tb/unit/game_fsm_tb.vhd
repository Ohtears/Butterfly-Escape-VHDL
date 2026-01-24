library ieee;

use ieee.std_logic_textio.all;
use work.game_types_pkg.all;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.board_pkg.all;
use std.textio.all;
use std.env.all;

entity game_fsm_tb is
end entity;

architecture rtl of game_fsm_tb is

    -- Clock and reset
    signal clk : std_logic := '0';
    signal reset_n : std_logic := '0';
    constant CLK_PERIOD : time := 20 ns; -- 50MHz

    -- Main Game FSM signals
    signal start_game          : std_logic;
    signal turn_left           : std_logic; 
    signal turn_right          : std_logic;
    signal shoot_p             : std_logic;
    signal game_state          : game_state_t;
    signal degree              : integer range -90 to 90;
    signal score               : integer range 0 to 99;
    signal time_sec            : integer range 0 to 99;
    signal lose_condition      : std_logic;
    signal board_is_valid      : std_logic;

    component game_fsm is
        port (
            clk              : in  std_logic;
            reset_n          : in  std_logic;
            start_p          : in  std_logic;
            turn_left        : in  std_logic;
            turn_right       : in  std_logic;
            shoot_p          : in  std_logic;
            game_state       : out game_state_t;
            degree           : out integer range -90 to 90;
            score            : out integer range 0 to 99; 
            time_sec         : out integer range 0 to 99;
            lose_condition   : in std_logic;
            board_is_valid   : in std_logic

        );
    
    end component;

begin

    -- Main Game FSM instantiation``
    uut_game_fsm: game_fsm
        port map (
            clk                 => clk,
            reset_n             => reset_n,
            start_p             => start_game,
            turn_left           => turn_left,
            turn_right          => turn_right,
            shoot_p             => shoot_p,
            game_state          => game_state,
            degree              => degree,
            score               => score,
            time_sec            => time_sec,
            lose_condition      => lose_condition,
            board_is_valid      => board_is_valid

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
        reset_n <= '0';
        wait for CLK_PERIOD;
        reset_n <= '1';
        wait for CLK_PERIOD * 2;

        reset_n <= '0';

        wait for CLK_PERIOD * 5;

        board_is_valid <= '1';
        wait for CLK_PERIOD * 2;

        wait for 20 ms;

        lose_condition <= '1';

        wait for CLK_PERIOD * 10;

        std.env.finish;

    end process;


end architecture;
