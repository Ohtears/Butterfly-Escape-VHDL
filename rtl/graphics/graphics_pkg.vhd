library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package graphics_pkg is

    -- 640x480@60Hz VGA Resolution
    constant VGA_WIDTH   : integer := 640;
    constant VGA_HEIGHT  : integer := 480;  

    -- Board dimensions (from board_pkg)
    constant BOARD_WIDTH   : integer := 7;   -- 7 columns
    constant BOARD_HEIGHT  : integer := 5;   -- 5 rows
    
    -- Screen layout constants
    constant MARGIN_SIDE   : integer := 40;  -- Left and right margins
    constant MARGIN_TOP    : integer := 20;  -- Top margin
    constant BOARD_AREA_HEIGHT : integer := 400;  -- Height dedicated to board
    constant CANNON_AREA_HEIGHT : integer := 60;  -- Height for cannon (bottom area)
    
    -- Calculate board rendering area
    constant BOARD_RENDER_WIDTH  : integer := VGA_WIDTH - (2 * MARGIN_SIDE);  -- 560 pixels
    constant BOARD_RENDER_HEIGHT : integer := BOARD_AREA_HEIGHT - MARGIN_TOP;  -- 380 pixels
    
    -- Board cell sizing (fit 7x5 grid into render area)
    -- Using bit shifts for efficiency: 80 = 64 + 16 = 2^6 + 2^4
    constant CELL_WIDTH    : integer := 80;   -- 80 pixels per cell
    constant CELL_HEIGHT   : integer := 76;   -- 76 pixels per cell
    
    -- Board rendering constants
    constant BALL_RADIUS   : integer := 25;  -- Radius of each ball
    constant BALL_RADIUS_SQ : integer := 625; -- Pre-computed radius squared
    constant PATH_WIDTH    : integer := 16;  -- Width of path (power of 2 for shifts)
    constant PATH_HALF_WIDTH : integer := 8;  -- Half width
    
    -- Board origin (top-left corner of board area)
    constant BOARD_ORIGIN_X : integer := MARGIN_SIDE;
    constant BOARD_ORIGIN_Y : integer := MARGIN_TOP;
    
    -- Cannon position (centered at bottom)
    constant CANNON_CENTER_X : integer := VGA_WIDTH / 2;  -- 320
    constant CANNON_CENTER_Y : integer := BOARD_AREA_HEIGHT + MARGIN_TOP + (CANNON_AREA_HEIGHT / 2);
    constant CANNON_WIDTH    : integer := 40;
    constant CANNON_HEIGHT   : integer := 50;
    constant CANNON_BARREL_LENGTH : integer := 30;
    constant CANNON_BARREL_WIDTH  : integer := 8;
    
    -- Colors (12-bit: RRRRGGGGBBBB)
    constant COLOR_BLACK       : std_logic_vector(11 downto 0) := "000000000000";
    constant COLOR_WHITE       : std_logic_vector(11 downto 0) := "111111111111";
    constant COLOR_RED         : std_logic_vector(11 downto 0) := "111100000000";
    constant COLOR_GREEN       : std_logic_vector(11 downto 0) := "000011110000";
    constant COLOR_BLUE        : std_logic_vector(11 downto 0) := "000000001111";
    constant COLOR_YELLOW      : std_logic_vector(11 downto 0) := "111111110000";
    constant COLOR_CYAN        : std_logic_vector(11 downto 0) := "000011111111";
    constant COLOR_MAGENTA     : std_logic_vector(11 downto 0) := "111100001111";
    constant COLOR_GRAY        : std_logic_vector(11 downto 0) := "100010001000";
    constant COLOR_ORANGE      : std_logic_vector(11 downto 0) := "111100110000";
    constant COLOR_PINK        : std_logic_vector(11 downto 0) := "111100101111";
    constant COLOR_LIME        : std_logic_vector(11 downto 0) := "101011110000";
    constant COLOR_PURPLE      : std_logic_vector(11 downto 0) := "111100001111";
    constant COLOR_LIGHT_GRAY  : std_logic_vector(11 downto 0) := "110011001100";
    constant COLOR_DARK_BLUE   : std_logic_vector(11 downto 0) := "000000101111";
    constant COLOR_GOLD        : std_logic_vector(11 downto 0) := "111110101000";
    constant COLOR_DARK_RED    : std_logic_vector(11 downto 0) := "101000000000";
    constant COLOR_BROWN       : std_logic_vector(11 downto 0) := "100001000000";
    constant COLOR_PATH_LINE   : std_logic_vector(11 downto 0) := "011001100110";
    constant COLOR_DARK_GREEN  : std_logic_vector(11 downto 0) := "000001110000";
    constant COLOR_CANNON      : std_logic_vector(11 downto 0) := "100010001000";

    -- RAM data format for ball positions:
    -- ram_data[31:22] = screen_x (10 bits, 0-639)
    -- ram_data[21:13] = screen_y (9 bits, 0-479)
    -- ram_data[12:10] = color (3 bits, 0-7)
    -- ram_data[9:0]   = next_screen_x (10 bits) for path drawing
    -- NOTE: This assumes you'll use 2 RAM locations per ball:
    --   Address N:   {screen_x, screen_y, color, valid}
    --   Address N+1: {next_x, next_y, unused, unused}
    
    -- Helper functions - SIMPLIFIED for FPGA efficiency
    function abs_int(x: integer) return integer;
    function min_int(a, b: integer) return integer;
    function max_int(a, b: integer) return integer;
    
    -- Fast color lookup (no multiplication!)
    function get_ball_color(color_type: std_logic_vector(2 downto 0)) return std_logic_vector;
    
    -- Circle check using lookup table (ROM)
    type circle_lut_t is array(0 to 50, 0 to 50) of std_logic;
    function generate_circle_lut return circle_lut_t;
    constant CIRCLE_LUT : circle_lut_t := generate_circle_lut;
    
    -- Title screen functions (kept as-is)
    function is_in_title_box(x, y: integer) return boolean;
    function is_in_subtitle_box(x, y: integer) return boolean;
    function is_in_instruction_box(x, y: integer) return boolean;
    function render_subtitle(x, y: integer) return std_logic_vector;
    function render_win_text(x, y: integer) return std_logic_vector;
    function render_lose_text(x, y: integer) return std_logic_vector;
    function render_title_text(x, y: integer) return std_logic_vector;
    function render_instruction(x, y: integer) return std_logic_vector;
    function render_trophy(x, y, offset_x, offset_y: integer) return std_logic_vector;
    function render_sad_face(x, y, offset_x, offset_y: integer) return std_logic_vector;
    function render_butterfly(x, y, offset_x, offset_y: integer) return std_logic_vector;
    function render_star(x, y, offset_x, offset_y, size: integer) return std_logic_vector;
    
    -- Simple cannon rendering (no complex rotation math)
    function render_cannon_simple(x, y, degree: integer) return std_logic_vector;

end package graphics_pkg;

package body graphics_pkg is

    -- Helper function: absolute value
    function abs_int(x: integer) return integer is
    begin
        if x < 0 then
            return -x;
        else
            return x;
        end if;
    end function;
    
    -- Helper function: minimum
    function min_int(a, b: integer) return integer is
    begin
        if a < b then
            return a;
        else
            return b;
        end if;
    end function;
    
    -- Helper function: maximum
    function max_int(a, b: integer) return integer is
    begin
        if a > b then
            return a;
        else
            return b;
        end if;
    end function;
    
    -- Generate circle lookup table (done at synthesis time, stored in ROM)
    function generate_circle_lut return circle_lut_t is
        variable lut : circle_lut_t;
        variable dx, dy, dist_sq : integer;
    begin
        for y in 0 to 50 loop
            for x in 0 to 50 loop
                dx := x - 25;
                dy := y - 25;
                dist_sq := dx*dx + dy*dy;
                if dist_sq <= BALL_RADIUS_SQ then
                    lut(x, y) := '1';
                else
                    lut(x, y) := '0';
                end if;
            end loop;
        end loop;
        return lut;
    end function;
    
    -- Fast ball color lookup (uses case statement, synthesizes to LUTs/mux)
    function get_ball_color(color_type: std_logic_vector(2 downto 0)) return std_logic_vector is
    begin
        case color_type is
            when "000" => return COLOR_RED;
            when "001" => return COLOR_BLUE;
            when "010" => return COLOR_GREEN;
            when "011" => return COLOR_YELLOW;
            when "100" => return COLOR_PURPLE;
            when "101" => return COLOR_ORANGE;
            when "110" => return COLOR_CYAN;
            when others => return COLOR_BLACK;
        end case;
    end function;
    
    -- Simplified cannon rendering (no complex rotation)
    function render_cannon_simple(x, y, degree: integer) return std_logic_vector is
        variable rel_x, rel_y: integer;
        variable barrel_tip_x: integer;
    begin
        rel_x := x - CANNON_CENTER_X;
        rel_y := y - CANNON_CENTER_Y;
        
        -- Cannon body (simple rectangle)
        if abs_int(rel_x) <= CANNON_WIDTH/2 and abs_int(rel_y) <= CANNON_HEIGHT/2 then
            return COLOR_CANNON;
        end if;
        
        -- Barrel (simplified - just vertical with slight offset based on degree)
        -- Approximate: shift barrel horizontally by degree/3
        barrel_tip_x := degree / 3;
        
        if rel_y >= -CANNON_HEIGHT/2 - CANNON_BARREL_LENGTH and 
           rel_y <= -CANNON_HEIGHT/2 then
            -- Linear interpolation for barrel position based on height
            if abs_int(rel_x - (barrel_tip_x * (-rel_y - CANNON_HEIGHT/2) / CANNON_BARREL_LENGTH)) <= CANNON_BARREL_WIDTH/2 then
                return COLOR_DARK_RED;
            end if;
        end if;
        
        return COLOR_BLACK;
    end function;

    function is_in_title_box(x, y: integer) return boolean is
    begin
        return (x >= 70 and x < 570) and (y >= 80 and y < 130);
    end function;
        
    function is_in_subtitle_box(x, y: integer) return boolean is
    begin
        return (x >= 90 and x < 550) and (y >= 150 and y < 180);
    end function;
        
    function is_in_instruction_box(x, y: integer) return boolean is
    begin
        return (x >= 80 and x < 560) and (y >= 350 and y < 400);
    end function;

    function render_title_text(x, y: integer) return std_logic_vector is
        variable char_x : integer;
        variable char_y : integer;
        variable color : std_logic_vector(11 downto 0);
    begin
        char_x := x - 80;
        char_y := y - 85;
        color := COLOR_BLACK;
        
        -- B (0-20)
        if char_x >= 0 and char_x < 18 and char_y >= 0 and char_y < 35 then
            if (char_x < 4) or (char_y < 4) or (char_y >= 16 and char_y < 20) or (char_y >= 31) or (char_x >= 14 and char_y >= 4 and char_y < 16) or (char_x >= 14 and char_y >= 20 and char_y < 31) then
                color := COLOR_ORANGE;
            end if;
        end if;
        
        -- U (22-40)
        if char_x >= 22 and char_x < 40 and char_y >= 0 and char_y < 35 then
            if (char_x < 26 and char_y < 31) or (char_x >= 36 and char_y < 31) or (char_y >= 31) then
                color := COLOR_YELLOW;
            end if;
        end if;
        
        -- T (42-60)
        if char_x >= 42 and char_x < 60 and char_y >= 0 and char_y < 35 then
            if (char_y < 4) or (char_x >= 49 and char_x < 53) then
                color := COLOR_PINK;
            end if;
        end if;
        
        -- T (62-80)
        if char_x >= 62 and char_x < 80 and char_y >= 0 and char_y < 35 then
            if (char_y < 4) or (char_x >= 69 and char_x < 73) then
                color := COLOR_CYAN;
            end if;
        end if;
        
        -- E (82-100)
        if char_x >= 82 and char_x < 100 and char_y >= 0 and char_y < 35 then
            if (char_x < 86) or (char_y < 4) or (char_y >= 16 and char_y < 20) or (char_y >= 31) then
                color := COLOR_LIME;
            end if;
        end if;
        
        -- R (102-120)
        if char_x >= 102 and char_x < 120 and char_y >= 0 and char_y < 35 then
            if (char_x < 106) or (char_y < 4) or (char_y >= 16 and char_y < 20) or (char_x >= 116 and char_y >= 4 and char_y < 20) or (char_x >= 112 and char_y >= 20) then
                color := COLOR_MAGENTA;
            end if;
        end if;
        
        -- F (122-140)
        if char_x >= 122 and char_x < 140 and char_y >= 0 and char_y < 35 then
            if (char_x < 126) or (char_y < 4) or (char_y >= 16 and char_y < 20) then
                color := COLOR_RED;
            end if;
        end if;
        
        -- L (142-160)
        if char_x >= 142 and char_x < 160 and char_y >= 0 and char_y < 35 then
            if (char_x < 146) or (char_y >= 31) then
                color := COLOR_PURPLE;
            end if;
        end if;
        
        -- Y (162-180)
        if char_x >= 162 and char_x < 180 and char_y >= 0 and char_y < 35 then
            if (char_x < 166 and char_y < 18) or (char_x >= 176 and char_y < 18) or (char_x >= 169 and char_x < 173 and char_y >= 18) then
                color := COLOR_ORANGE;
            end if;
        end if;
        
        -- E (194-212) - ESCAPE
        if char_x >= 194 and char_x < 212 and char_y >= 0 and char_y < 35 then
            if (char_x < 198) or (char_y < 4) or (char_y >= 16 and char_y < 20) or (char_y >= 31) then
                color := COLOR_CYAN;
            end if;
        end if;
        
        -- S (214-232)
        if char_x >= 214 and char_x < 232 and char_y >= 0 and char_y < 35 then
            if (char_y < 4) or (char_x < 218 and char_y < 18) or (char_y >= 16 and char_y < 20) or (char_x >= 228 and char_y >= 18) or (char_y >= 31) then
                color := COLOR_PINK;
            end if;
        end if;
        
        -- C (234-252)
        if char_x >= 234 and char_x < 252 and char_y >= 0 and char_y < 35 then
            if (char_x < 238) or (char_y < 4) or (char_y >= 31) then
                color := COLOR_YELLOW;
            end if;
        end if;
        
        -- A (254-272)
        if char_x >= 254 and char_x < 272 and char_y >= 0 and char_y < 35 then
            if (char_y < 4) or (char_x < 258) or (char_x >= 268) or (char_y >= 16 and char_y < 20) then
                color := COLOR_LIME;
            end if;
        end if;
        
        -- P (274-292)
        if char_x >= 274 and char_x < 292 and char_y >= 0 and char_y < 35 then
            if (char_x < 278) or (char_y < 4) or (char_y >= 16 and char_y < 20) or (char_x >= 288 and char_y >= 4 and char_y < 20) then
                color := COLOR_MAGENTA;
            end if;
        end if;
        
        -- E (294-312)
        if char_x >= 294 and char_x < 312 and char_y >= 0 and char_y < 35 then
            if (char_x < 298) or (char_y < 4) or (char_y >= 16 and char_y < 20) or (char_y >= 31) then
                color := COLOR_ORANGE;
            end if;
        end if;
        
        return color;
    end function;
    
    function render_subtitle(x, y: integer) return std_logic_vector is
        variable char_x : integer;
        variable char_y : integer;
        variable color : std_logic_vector(11 downto 0);
    begin
        char_x := x - 95;
        char_y := y - 155;
        color := COLOR_BLACK;
        
        if char_y >= 0 and char_y < 18 then
            if char_x >= 0 and char_x < 100 then
                if (char_y >= 3 and char_y < 15) then
                    if (char_x >= 0 and char_x < 7) and ((char_x < 2) or (char_y < 5) or (char_y >= 13) or (char_x >= 5 and char_y >= 5 and char_y < 13)) then
                        color := COLOR_LIGHT_GRAY;
                    elsif (char_x >= 8 and char_x < 15) and ((char_y < 5) or (char_x < 10) or (char_y >= 8 and char_y < 10) or (char_y >= 13)) then
                        color := COLOR_LIGHT_GRAY;
                    elsif (char_x >= 16 and char_x < 23) and ((char_x < 18 and char_y < 12) or (char_x >= 21 and char_y < 12) or (char_x >= 19 and char_x < 21 and char_y >= 12)) then
                        color := COLOR_LIGHT_GRAY;
                    elsif (char_x >= 24 and char_x < 31) and ((char_y < 5) or (char_x < 26) or (char_y >= 8 and char_y < 10) or (char_y >= 13)) then
                        color := COLOR_LIGHT_GRAY;
                    elsif (char_x >= 32 and char_x < 35) and (char_x < 34) then
                        color := COLOR_LIGHT_GRAY;
                    elsif (char_x >= 36 and char_x < 43) and ((char_x < 38) or (char_x >= 41) or (char_y < 5) or (char_y >= 13)) then
                        color := COLOR_LIGHT_GRAY;
                    elsif (char_x >= 44 and char_x < 51) and ((char_x < 46) or (char_y < 5) or (char_y >= 8 and char_y < 10) or (char_x >= 49 and char_y >= 5 and char_y < 10)) then
                        color := COLOR_LIGHT_GRAY;
                    elsif (char_x >= 52 and char_x < 59) and ((char_y < 5) or (char_x < 54) or (char_y >= 8 and char_y < 10) or (char_y >= 13)) then
                        color := COLOR_LIGHT_GRAY;
                    elsif (char_x >= 60 and char_x < 67) and ((char_x >= 65) or (char_y < 5) or (char_y >= 13) or (char_x < 62 and char_y >= 5 and char_y < 13)) then
                        color := COLOR_LIGHT_GRAY;
                    elsif (char_x >= 73 and char_x < 80) and ((char_x < 75) or (char_y < 5) or (char_y >= 8 and char_y < 10) or (char_x >= 78 and char_y >= 5 and char_y < 10)) then
                        color := COLOR_LIGHT_GRAY;
                    elsif (char_x >= 81 and char_x < 88) and ((char_x < 83 and char_y < 12) or (char_x >= 86 and char_y < 12) or (char_x >= 84 and char_x < 86 and char_y >= 12)) then
                        color := COLOR_LIGHT_GRAY;
                    end if;
                end if;
            end if;
            
            if char_x >= 105 and char_x < 445 then
                if (char_y >= 3 and char_y < 15) then
                    if (char_x >= 105 and char_x < 445) then
                        color := COLOR_WHITE;
                    end if;
                end if;
            end if;
        end if;
        
        return color;
    end function;
    
    function render_instruction(x, y: integer) return std_logic_vector is
        variable char_x : integer;
        variable char_y : integer;
    begin
        char_x := x - 90;
        char_y := y - 360;
        
        if char_y >= 0 and char_y < 30 then
            if char_x >= 0 and char_x < 40 and char_y >= 5 and char_y < 25 then
                if (char_x < 5 or char_x >= 35 or char_y < 8 or char_y >= 22) then
                    return COLOR_CYAN;
                else
                    return COLOR_DARK_BLUE;
                end if;
            elsif char_x >= 50 and char_x < 460 then
                return COLOR_YELLOW;
            end if;
        end if;
        
        return COLOR_BLACK;
    end function;
    
    function render_butterfly(x, y, offset_x, offset_y: integer) return std_logic_vector is
        variable rel_x, rel_y : integer;
    begin
        rel_x := x - offset_x;
        rel_y := y - offset_y;
        
        if rel_x >= 0 and rel_x < 20 and rel_y >= 0 and rel_y < 16 then
            if (rel_x >= 0 and rel_x < 8 and rel_y >= 2 and rel_y < 14) then
                if (rel_x + rel_y >= 4 and rel_x + rel_y < 18) then
                    return COLOR_MAGENTA;
                end if;
            end if;
            if (rel_x >= 12 and rel_x < 20 and rel_y >= 2 and rel_y < 14) then
                if (rel_x - rel_y <= 16 and rel_x - rel_y > 2) then
                    return COLOR_PINK;
                end if;
            end if;
            if (rel_x >= 8 and rel_x < 12 and rel_y >= 0 and rel_y < 16) then
                return COLOR_ORANGE;
            end if;
        end if;
        
        return COLOR_BLACK;
    end function;
    
    function render_win_text(x, y: integer) return std_logic_vector is
        variable char_x : integer;
        variable char_y : integer;
        variable color : std_logic_vector(11 downto 0);
    begin
        char_x := x - 80;
        char_y := y - 150;
        color := COLOR_BLACK;
        
        if char_y >= 0 and char_y < 35 then
            if char_x >= 0 and char_x < 24 and ((char_x < 4) or (char_y < 4) or (char_y >= 31)) then
                color := COLOR_GOLD;
            elsif char_x >= 28 and char_x < 52 and ((char_x < 32) or (char_x >= 48) or (char_y < 4) or (char_y >= 31)) then
                color := COLOR_YELLOW;
            end if;
        end if;
        
        return color;
    end function;
    
    function render_lose_text(x, y: integer) return std_logic_vector is
        variable char_x : integer;
        variable char_y : integer;
        variable color : std_logic_vector(11 downto 0);
    begin
        char_x := x - 200;
        char_y := y - 150;
        color := COLOR_BLACK;
        
        if char_y >= 0 and char_y < 45 then
            if char_x >= 0 and char_x < 30 and ((char_x < 5) or (char_y < 5) or (char_y >= 40) or (char_x >= 20 and char_y >= 20)) then
                color := COLOR_RED;
            end if;
        end if;
        
        return color;
    end function;
    
    function render_trophy(x, y, offset_x, offset_y: integer) return std_logic_vector is
        variable rel_x, rel_y : integer;
    begin
        rel_x := x - offset_x;
        rel_y := y - offset_y;
        
        if rel_x >= 0 and rel_x < 40 and rel_y >= 0 and rel_y < 50 then
            if rel_y >= 10 and rel_y < 30 then
                if (rel_x >= 8 and rel_x < 32) or 
                   (rel_x >= 0 and rel_x < 8 and rel_y >= 15 and rel_y < 25) or
                   (rel_x >= 32 and rel_x < 40 and rel_y >= 15 and rel_y < 25) then
                    return COLOR_GOLD;
                end if;
            end if;
        end if;
        
        return COLOR_BLACK;
    end function;
    
    function render_sad_face(x, y, offset_x, offset_y: integer) return std_logic_vector is
        variable rel_x, rel_y : integer;
    begin
        rel_x := x - offset_x;
        rel_y := y - offset_y;
        
        if rel_x >= 0 and rel_x < 50 and rel_y >= 0 and rel_y < 50 then
            if rel_x >= 12 and rel_x < 18 and rel_y >= 15 and rel_y < 21 then
                return COLOR_DARK_RED;
            end if;
            if rel_x >= 32 and rel_x < 38 and rel_y >= 15 and rel_y < 21 then
                return COLOR_DARK_RED;
            end if;
        end if;
        
        return COLOR_BLACK;
    end function;
    
    function render_star(x, y, offset_x, offset_y, size: integer) return std_logic_vector is
        variable rel_x, rel_y : integer;
    begin
        rel_x := x - offset_x;
        rel_y := y - offset_y;
        
        if rel_x >= 0 and rel_x < size and rel_y >= 0 and rel_y < size then
            if (rel_x >= size/2 - 1 and rel_x <= size/2 + 1) or 
               (rel_y >= size/2 - 1 and rel_y <= size/2 + 1) then
                return COLOR_YELLOW;
            end if;
        end if;
        
        return COLOR_BLACK;
    end function;

end package body graphics_pkg;