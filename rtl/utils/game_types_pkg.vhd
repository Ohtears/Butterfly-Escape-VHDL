library ieee;

use ieee.std_logic_1164.all;

package game_types_pkg is

    type game_state_t is (
        Init,
        Game,
        Win,
        Lose
    );

    type player_state_t is (
        IDLE,
        Waiting,
        Ready,
        Fire
    );

    type ball_op_state_t is (
        IDLE,
        QUEUE,
        SPAWNING_AND_SHIFTING,
        CHECKING,
        EXPLODING,
        EXPLODING_LEFT,
        EXPLODING_RIGHT,
        EXPLODING_COMPACT,
        EXPLODING_SPECIAL_1,
        EXPLODING_SPECIAL_2

    );

    type board_gen_state_t is (
        IDLE,
        GENERATING,
        SORTING,
        DONE
    );

    type proj_state_t is ( 
        IDLE,
        FLYING,
        HIT
    );

end package;
