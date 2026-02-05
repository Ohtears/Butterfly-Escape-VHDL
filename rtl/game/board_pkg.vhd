library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package board_pkg is
    constant BOARD_WIDTH  : integer := 7;
    constant BOARD_HEIGHT : integer := 5;
    
    -- (0, 0) is at top left.

    -- *******
    -- *******
    -- **C****
    -- *******
    -- ***S...

    -- positions (using 0-indexed coordinates)
    constant START_X : integer := 3;  
    constant START_Y : integer := 4;    

    constant MAX_PATH_LENGTH : integer := 32; 
    constant PATH_INVALID    : integer := -1;
    
    -- Ball colors
    type color_t is (RED, BLUE, GREEN, YELLOW, PURPLE, SPECIAL_1, SPECIAL_2, NO_BALL);

    type ball_t is record
        color : color_t;
    
    end record;

    -- Ball object
    type ball_position is record
        x    : integer range -1 to BOARD_WIDTH  - 1;
        y    : integer range -1 to BOARD_HEIGHT - 1;
        ball : ball_t;
    end record;
    
    -- Spiral path array (index 0 = start, index 85 = end)
    type spiral_path_t is array (0 to MAX_PATH_LENGTH-1) of ball_position;
    
    -- Reverse lookup table: given (y, x) position, get path index
    type path_lookup_t is array (PATH_INVALID to BOARD_HEIGHT-1, PATH_INVALID to BOARD_WIDTH-1) of integer 
        range PATH_INVALID to MAX_PATH_LENGTH-1;
    
    -- Spiral generation function
    impure function generate_spiral_path return spiral_path_t;
    impure function generate_path_lookup(path : spiral_path_t) return path_lookup_t;

    -- Helper functions
    function is_valid_position(x, y : integer) return boolean;
    function is_on_path(x, y : integer; pathlookup : path_lookup_t) return boolean;
    function get_path_index(x, y : integer; pathlookup : path_lookup_t) return integer;
    function color_to_rgb(c : color_t) return std_logic_vector;  -- 12-bit RGB
    function color_to_bits(c: color_t) return std_logic_vector; -- 3-bit RGB
    function color_to_int(c: color_t) return integer;

    function spiral_path_length_bylookup(PATH_LOOKUP : path_lookup_t) return integer; -- ! DEPRICATED (we know it in the new board_gen)
    function sort_board_array(board_array : spiral_path_t) return spiral_path_t; -- ! DEPRICATED (extremely inefficent for rnd boards)
    function spiral_path_length(board_array : spiral_path_t) return integer; -- ! DEPRICATED (we know it in the new board_gen)


end package board_pkg;

package body board_pkg is

    impure function generate_spiral_path return spiral_path_t is
        variable path : spiral_path_t;
        variable x, y : integer;
        variable ball : ball_t;
        variable color: color_t;
        variable left, right, top, bottom : integer;
        variable idx : integer := 0;
    begin
        x     := START_X;
        y     := START_Y;
        color := NO_BALL;
        ball  := (color => color);

        top := 0;
        left := 0;
        right := BOARD_WIDTH - 1;
        bottom := BOARD_HEIGHT - 1;
        
        path(idx) := (x => x, y => y, ball => ball);
        idx := idx + 1;
        
        while idx < MAX_PATH_LENGTH loop
            -- Move LEFT along bottom
            while x > left and idx < MAX_PATH_LENGTH loop
                x := x - 1;
                path(idx) := (x => x, y => y, ball => ball);
                idx := idx + 1;
            end loop;
            
            -- Move UP along left
            while y > top and idx < MAX_PATH_LENGTH loop
                y := y - 1;
                path(idx) := (x => x, y => y, ball => ball);
                idx := idx + 1;
            end loop;
            
            -- Move RIGHT along top
            while x < right and idx < MAX_PATH_LENGTH loop
                x := x + 1;
                path(idx) := (x => x, y => y, ball => ball);
                idx := idx + 1;
            end loop;
            
            -- Move DOWN along right (stop before bottom row)
            while y < bottom - 1 and idx < MAX_PATH_LENGTH loop
                y := y + 1;
                path(idx) := (x => x, y => y, ball => ball);
                idx := idx + 1;
            end loop;
            
            -- Shrink the layer
            top := top + 1;
            left := left + 1;
            right := right - 1;
            bottom := bottom - 1;
 
        end loop;
        
        return path;
    end function;

    impure function generate_path_lookup(path : spiral_path_t) return path_lookup_t is
        variable lookup : path_lookup_t;
    begin
        -- Initialize all positions to invalid
        for row in 0 to BOARD_HEIGHT-1 loop
            for col in 0 to BOARD_WIDTH-1 loop
                lookup(row, col) := PATH_INVALID;
            end loop;
        end loop;
        
        -- Fill in valid path positions
        for i in 0 to MAX_PATH_LENGTH-1 loop
            lookup(path(i).y, path(i).x) := i;
        end loop;
        
        return lookup;
    end function;

    function sort_board_array(board_array : spiral_path_t) return spiral_path_t is -- ! Depricated

    -- ! Due to how the synthesis tool builds a massive network of 32x32 multiplexers, i have decided to depricate this func

        variable counter : integer range 0 to 32;
        variable temp_board_array : spiral_path_t;
    begin
        counter := 0;
        temp_board_array := (others => (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)));     
        for i in 0 to MAX_PATH_LENGTH - 1 loop
            if board_array(i).x /= PATH_INVALID then
                temp_board_array(counter) := board_array(i);
                counter := counter + 1; 
            end if;
        end loop;
        return temp_board_array;

    end function;

    function spiral_path_length_bylookup(PATH_LOOKUP: path_lookup_t) return integer is
        variable length: integer range 0 to 33;
        variable path_at_pos : integer;
    begin
        length := 0;
        for row in 0 to BOARD_HEIGHT-1 loop
            for col in 0 to BOARD_WIDTH-1 loop
                path_at_pos := PATH_LOOKUP(row, col);                
                if path_at_pos /= PATH_INVALID then
                    length := length + 1;
                end if;
            end loop;
        end loop;
        return length;
        
    end function;

    function spiral_path_length(board_array : spiral_path_t) return integer is
        variable length: integer range 0 to 33;
    begin
        length := 0;
        for i in 0 to MAX_PATH_LENGTH -1 loop
            if board_array(i).x /= PATH_INVALID then
                length := length + 1;
            end if;
        end loop;

        return length;
        
    end function;

    function is_valid_position(x, y : integer) return boolean is
    begin
        return (x >= 0 and x < BOARD_WIDTH and y >= 0 and y < BOARD_HEIGHT);
    end function;
    
    function is_on_path(x, y : integer; pathlookup : path_lookup_t) return boolean is
    begin
        if not is_valid_position(x, y) then
            return false;
        end if;
        return pathlookup(y, x) /= PATH_INVALID;
    end function;
    
    function get_path_index(x, y : integer; pathlookup : path_lookup_t) return integer is
    begin
        if not is_valid_position(x, y) then
            return PATH_INVALID;
        end if;
        return pathlookup(y, x);
    end function;
    
    function color_to_rgb(c : color_t) return std_logic_vector is
        variable rgb : std_logic_vector(11 downto 0);
    begin
        case c is
            when RED       => rgb := x"F00";
            when BLUE      => rgb := x"00F";
            when GREEN     => rgb := x"0F0";
            when YELLOW    => rgb := x"FF0";
            when PURPLE    => rgb := x"F0F";
            when SPECIAL_1 => rgb := x"0FF";  -- Cyan
            when SPECIAL_2 => rgb := x"F80";  -- Orange
            when NO_BALL   => rgb := x"000"; -- ? Probably should be the color of the background 
        end case;
        return rgb;
    end function;

    function color_to_bits(c: color_t) return std_logic_vector is
        begin
            case c is
                when RED       => return "000";
                when BLUE      => return "001";
                when GREEN     => return "010";
                when YELLOW    => return "011";
                when PURPLE    => return "100";
                when SPECIAL_1 => return "101";
                when SPECIAL_2 => return "110";
                when others    => return "111";  -- NO_BALL
            end case;
        end function;

    function color_to_int(c: color_t) return integer is
        begin
            case c is
                when RED       => return 0;
                when BLUE      => return 1;
                when GREEN     => return 2;
                when YELLOW    => return 3;
                when PURPLE    => return 4;
                when SPECIAL_1 => return 5;
                when SPECIAL_2 => return 6;
                when NO_BALL   => return 7;
                when others    => return 7;
            end case;
        end function;
        

end package body board_pkg;