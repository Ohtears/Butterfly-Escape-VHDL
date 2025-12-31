library ieee;
use ieee.std_logic_1164.all;

package game_types_pkg is

    type game_state_t is (
        Init,
        Game,
        Win,
        Lose
    );

end package;
