library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.board_pkg.all;
use work.lfsr_pkg.all;

entity board_gen is
    port (
        clk              : in std_logic;
        reset_n          : in std_logic;

        start_generation : in std_logic;
        random_mode      : in std_logic;  -- '1' for random, '0' for deterministic
        lfsr_state       : in std_logic_vector(31 downto 0);

        board_array      : out spiral_path_t;
        board_is_valid   : out std_logic

    );
end board_gen;

architecture rtl of board_gen is

begin

    process(clk, reset_n)
        variable SPIRAL_PATH       : spiral_path_t;
        variable RND_SPIRAL_PATH   : spiral_path_t;        

    begin
        SPIRAL_PATH       := generate_spiral_path;
        RND_SPIRAL_PATH   := (others => (x => 0, y => 0, ball => (color => NO_BALL))); 

        if reset_n = '1' then
            SPIRAL_PATH       := (others => (x => 0, y => 0, ball => (color => NO_BALL))); 
            RND_SPIRAL_PATH   := (others => (x => 0, y => 0, ball => (color => NO_BALL))); 
            board_array       <= (others => (x => 0, y => 0, ball => (color => NO_BALL)));
            board_is_valid    <= '0';
            
        elsif rising_edge(clk) then

            if start_generation = '1' then

                if random_mode = '1' then
                    for i in 0 to (MAX_PATH_LENGTH - 1) loop
                        if lfsr_state(i) = '1' then
                            RND_SPIRAL_PATH(i) := SPIRAL_PATH(i);
                        else
                            RND_SPIRAL_PATH(i) := (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)); 
                        end if;
                    end loop;
                    board_array    <= RND_SPIRAL_PATH;
                    board_is_valid <= '1';

                else
                    board_array <= SPIRAL_PATH;
                    board_is_valid <= '1';

                end if;
            else
                board_is_valid <= '0';
                board_array    <= (others => (x => 0, y => 0, ball => (color => NO_BALL)));

            end if;
        end if;
    end process;
end architecture rtl;