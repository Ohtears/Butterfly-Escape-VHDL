library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.game_types_pkg.all;
use work.board_pkg.all;
use work.graphics_pkg.all;

-- This module converts board_array to RAM format and writes to RAM

entity board_to_ram is
    port (
        clk         : in  std_logic;
        reset_n     : in  std_logic;
        
        -- Board input
        board_array : in  spiral_path_t;
        write_board : in std_logic;

        -- RAM write interface
        ram_we      : out std_logic;
        ram_addr    : out std_logic_vector(4 downto 0);
        ram_wdata   : out std_logic_vector(31 downto 0);
        
        -- Status
        write_done  : out std_logic
    );
end entity;

architecture rtl of board_to_ram is
    
    type state_t is (IDLE, WRITE_BALL, DONE);
    signal state : state_t;
    signal next_state : state_t;
    
    signal write_idx : unsigned(4 downto 0);

    -- Helper function to convert board coordinates to screen coordinates
    function board_to_screen_x_calc(board_x: integer) return integer is
    begin
        -- CELL_WIDTH = 80 = 64 + 16
        -- Avoid division: board_x * 80 = board_x * 64 + board_x * 16
        --                              = (board_x << 6) + (board_x << 4)
        return BOARD_ORIGIN_X + (board_x * 64 + board_x * 16) + 40;
    end function;
    
    function board_to_screen_y_calc(board_y: integer) return integer is
    begin
        -- CELL_HEIGHT = 76 = 64 + 8 + 4
        -- board_y * 76 = board_y * 64 + board_y * 8 + board_y * 4
        --              = (board_y << 6) + (board_y << 3) + (board_y << 2)
        return BOARD_ORIGIN_Y + (board_y * 64 + board_y * 8 + board_y * 4) + 38;
    end function;
    
    
begin
    state_change: process(write_board, write_idx, state)
    begin
        next_state <= state;

        case state is

            when IDLE => 
                if write_board = '1' then
                    next_state <= WRITE_BALL;
                end if;
                
            when WRITE_BALL => 
                if write_idx = 31 then
                    next_state <= DONE;
                end if;
                
            when DONE => 
                next_state <= IDLE;

            when others => 
                next_state <= IDLE;

        end case;
    end process;

    process(clk, reset_n)
        variable screen_x : integer range 0 to 1023;
        variable screen_y : integer range 0 to 511;
        variable color_bits : std_logic_vector(2 downto 0);
        variable is_valid : std_logic;
    begin
        if reset_n = '0' then
            state <= IDLE;
            write_idx <= (others => '0');
            ram_we <= '0';
            ram_addr <= (others => '0');
            ram_wdata <= (others => '0');
            write_done <= '0';
            
        elsif rising_edge(clk) then
            state <= next_state;

            case next_state is

                when IDLE =>
                    write_done <= '0';
                    ram_we <= '0';
                    write_idx <= (others => '0');
                    
                when WRITE_BALL =>

                    -- Get current ball data
                    if board_array(to_integer(write_idx)).x = -1 or 
                       board_array(to_integer(write_idx)).y = -1 then
                        -- Invalid position, mark as invalid in RAM
                        is_valid := '0';
                        screen_x := 0;
                        screen_y := 0;
                        color_bits := "111";
                    else
                        -- Valid position, convert to screen coordinates
                        is_valid := '1';
                        screen_x := board_to_screen_x_calc(board_array(to_integer(write_idx)).x);
                        screen_y := board_to_screen_y_calc(board_array(to_integer(write_idx)).y);
                        color_bits := color_to_bits(board_array(to_integer(write_idx)).ball.color);
                    end if;
                    
                    -- Pack into RAM format:
                    -- [31:22] = screen_x (10 bits)
                    -- [21:13] = screen_y (9 bits)
                    -- [12:10] = color (3 bits)
                    -- [9:1]   = unused
                    -- [0]     = valid (1 bit)
                    ram_wdata <= std_logic_vector(to_unsigned(screen_x, 10)) &
                                 std_logic_vector(to_unsigned(screen_y, 9)) &
                                 color_bits &
                                 "000000000" &
                                 is_valid;
                    
                    ram_addr <= std_logic_vector(write_idx);
                    ram_we <= '1';

                    write_idx <= write_idx + 1;

                when DONE =>
                    ram_we <= '0';
                    write_done <= '1';
            end case;
        end if;
    end process;

end architecture;