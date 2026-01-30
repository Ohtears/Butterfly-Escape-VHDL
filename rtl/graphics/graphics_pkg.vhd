library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package graphics_pkg is

    -- 640x480@60Hz

    constant VGA_WIDTH   : integer := 640;
    constant VGA_HEIGHT  : integer := 480;  

    constant GAME_CENTER_X : integer := 320;
    constant GAME_CENTER_Y : integer := 240;
    constant CELL_SIZE     : integer := 20;  -- Size of each board cell in pixels
    
    -- Board rendering constants
    constant BALL_RADIUS   : integer := 8;   -- Radius of each ball
    constant PATH_WIDTH    : integer := 3;   -- Width of the path line connecting balls
    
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
    constant COLOR_PATH_LINE   : std_logic_vector(11 downto 0) := "011001100110"; -- Gray path

    -- Helper functions for distance calculation
    function abs_int(x: integer) return integer;
    function square(x: integer) return integer;
    function is_in_circle(px, py, cx, cy, radius: integer) return boolean;
    
    -- Board rendering functions
    function get_ball_color(color_type: integer) return std_logic_vector;
    function render_ball(x, y, ball_x, ball_y, color_type: integer) return std_logic_vector;
    function is_on_path_line(x, y, x1, y1, x2, y2: integer) return boolean;
    
    -- Existing functions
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
    
    -- Helper function: square
    function square(x: integer) return integer is
    begin
        return x * x;
    end function;
    
    -- Check if pixel (px, py) is inside a circle centered at (cx, cy) with given radius
    function is_in_circle(px, py, cx, cy, radius: integer) return boolean is
        variable dx, dy: integer;
        variable dist_sq: integer;
    begin
        dx := px - cx;
        dy := py - cy;
        dist_sq := square(dx) + square(dy);
        return dist_sq <= square(radius);
    end function;
    
    -- Map color_type to actual color
    -- 0=RED, 1=BLUE, 2=GREEN, 3=YELLOW, 4=PURPLE, 5=SPECIAL_1, 6=SPECIAL_2, 7=NO_BALL
    function get_ball_color(color_type: integer) return std_logic_vector is
    begin
        case color_type is
            when 0 => return COLOR_RED;
            when 1 => return COLOR_BLUE;
            when 2 => return COLOR_GREEN;
            when 3 => return COLOR_YELLOW;
            when 4 => return COLOR_PURPLE;
            when 5 => return COLOR_ORANGE;    -- SPECIAL_1
            when 6 => return COLOR_CYAN;      -- SPECIAL_2
            when others => return COLOR_BLACK; -- NO_BALL or invalid
        end case;
    end function;
    
    -- Render a ball at board coordinates (ball_x, ball_y) with given color
    -- Returns the color if pixel (x, y) is inside the ball, otherwise BLACK
    function render_ball(x, y, ball_x, ball_y, color_type: integer) return std_logic_vector is
        variable screen_x, screen_y: integer;
    begin
        -- Convert board coordinates to screen coordinates
        -- Assuming board origin is at top-left of play area
        -- Offset from center and scale by CELL_SIZE
        screen_x := GAME_CENTER_X - 140 + (ball_x * CELL_SIZE) + CELL_SIZE/2;
        screen_y := GAME_CENTER_Y - 140 + (ball_y * CELL_SIZE) + CELL_SIZE/2;
        
        if is_in_circle(x, y, screen_x, screen_y, BALL_RADIUS) then
            return get_ball_color(color_type);
        else
            return COLOR_BLACK;
        end if;
    end function;
    
    -- Check if pixel is on the path line between two points
    function is_on_path_line(x, y, x1, y1, x2, y2: integer) return boolean is
        variable screen_x1, screen_y1, screen_x2, screen_y2: integer;
        variable dx, dy, dist_sq: integer;
        variable cross_product: integer;
        variable dot_product: integer;
        variable length_sq: integer;
    begin
        -- Convert board coordinates to screen coordinates
        screen_x1 := GAME_CENTER_X - 140 + (x1 * CELL_SIZE) + CELL_SIZE/2;
        screen_y1 := GAME_CENTER_Y - 140 + (y1 * CELL_SIZE) + CELL_SIZE/2;
        screen_x2 := GAME_CENTER_X - 140 + (x2 * CELL_SIZE) + CELL_SIZE/2;
        screen_y2 := GAME_CENTER_Y - 140 + (y2 * CELL_SIZE) + CELL_SIZE/2;
        
        dx := screen_x2 - screen_x1;
        dy := screen_y2 - screen_y1;
        length_sq := square(dx) + square(dy);
        
        -- Avoid division by zero
        if length_sq = 0 then
            return false;
        end if;
        
        -- Calculate perpendicular distance using cross product
        cross_product := abs_int((x - screen_x1) * dy - (y - screen_y1) * dx);
        
        -- Distance from point to line
        if (cross_product * cross_product) > (PATH_WIDTH * PATH_WIDTH * length_sq) then
            return false;
        end if;
        
        -- Check if point projection is within the segment
        dot_product := (x - screen_x1) * dx + (y - screen_y1) * dy;
        
        if dot_product < 0 or dot_product > length_sq then
            return false;
        end if;
        
        return true;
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
        
        -- This is a simplified block-letter rendering
        -- Each letter is roughly 20 pixels wide, 35 pixels tall
        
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
        
        -- Space (182-192)
        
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
    
    -- Render subtitle "Developed by Alireza Sobhdoost & Ashkan Marali"
    function render_subtitle(x, y: integer) return std_logic_vector is
        variable char_x : integer;
        variable char_y : integer;
        variable color : std_logic_vector(11 downto 0);
    begin
        char_x := x - 95;
        char_y := y - 155;
        color := COLOR_BLACK;
        
        -- Small text rendering (each letter ~8 pixels wide, 18 pixels tall)
        if char_y >= 0 and char_y < 18 then
            -- "Developed by " (0-100)
            if char_x >= 0 and char_x < 100 then
                -- Simple filled text regions
                if (char_y >= 3 and char_y < 15) then
                    -- D
                    if (char_x >= 0 and char_x < 7) and ((char_x < 2) or (char_y < 5) or (char_y >= 13) or (char_x >= 5 and char_y >= 5 and char_y < 13)) then
                        color := COLOR_LIGHT_GRAY;
                    -- e
                    elsif (char_x >= 8 and char_x < 15) and ((char_y < 5) or (char_x < 10) or (char_y >= 8 and char_y < 10) or (char_y >= 13)) then
                        color := COLOR_LIGHT_GRAY;
                    -- v
                    elsif (char_x >= 16 and char_x < 23) and ((char_x < 18 and char_y < 12) or (char_x >= 21 and char_y < 12) or (char_x >= 19 and char_x < 21 and char_y >= 12)) then
                        color := COLOR_LIGHT_GRAY;
                    -- e
                    elsif (char_x >= 24 and char_x < 31) and ((char_y < 5) or (char_x < 26) or (char_y >= 8 and char_y < 10) or (char_y >= 13)) then
                        color := COLOR_LIGHT_GRAY;
                    -- l
                    elsif (char_x >= 32 and char_x < 35) and (char_x < 34) then
                        color := COLOR_LIGHT_GRAY;
                    -- o
                    elsif (char_x >= 36 and char_x < 43) and ((char_x < 38) or (char_x >= 41) or (char_y < 5) or (char_y >= 13)) then
                        color := COLOR_LIGHT_GRAY;
                    -- p
                    elsif (char_x >= 44 and char_x < 51) and ((char_x < 46) or (char_y < 5) or (char_y >= 8 and char_y < 10) or (char_x >= 49 and char_y >= 5 and char_y < 10)) then
                        color := COLOR_LIGHT_GRAY;
                    -- e
                    elsif (char_x >= 52 and char_x < 59) and ((char_y < 5) or (char_x < 54) or (char_y >= 8 and char_y < 10) or (char_y >= 13)) then
                        color := COLOR_LIGHT_GRAY;
                    -- d
                    elsif (char_x >= 60 and char_x < 67) and ((char_x >= 65) or (char_y < 5) or (char_y >= 13) or (char_x < 62 and char_y >= 5 and char_y < 13)) then
                        color := COLOR_LIGHT_GRAY;
                    -- b
                    elsif (char_x >= 73 and char_x < 80) and ((char_x < 75) or (char_y < 5) or (char_y >= 8 and char_y < 10) or (char_x >= 78 and char_y >= 5 and char_y < 10)) then
                        color := COLOR_LIGHT_GRAY;
                    -- y
                    elsif (char_x >= 81 and char_x < 88) and ((char_x < 83 and char_y < 12) or (char_x >= 86 and char_y < 12) or (char_x >= 84 and char_x < 86 and char_y >= 12)) then
                        color := COLOR_LIGHT_GRAY;
                    end if;
                end if;
            end if;
            
            -- "Alireza Sobhdoost & Ashkan Marali" (105-445)
            if char_x >= 105 and char_x < 445 then
                if (char_y >= 3 and char_y < 15) then
                    -- A
                    if (char_x >= 105 and char_x < 112) and ((char_y < 5) or (char_x < 107) or (char_x >= 110) or (char_y >= 8 and char_y < 10)) then
                        color := COLOR_WHITE;
                    -- l
                    elsif (char_x >= 113 and char_x < 116) and (char_x < 115) then
                        color := COLOR_WHITE;
                    -- i
                    elsif (char_x >= 117 and char_x < 120) and (char_x < 119) then
                        color := COLOR_WHITE;
                    -- r
                    elsif (char_x >= 121 and char_x < 126) and ((char_x < 123) or (char_y < 5)) then
                        color := COLOR_WHITE;
                    -- e
                    elsif (char_x >= 127 and char_x < 134) and ((char_y < 5) or (char_x < 129) or (char_y >= 8 and char_y < 10) or (char_y >= 13)) then
                        color := COLOR_WHITE;
                    -- z
                    elsif (char_x >= 135 and char_x < 142) and ((char_y < 5) or (char_y >= 13) or (char_x >= 137 and char_x < 140 and char_y >= 6 and char_y < 12)) then
                        color := COLOR_WHITE;
                    -- a
                    elsif (char_x >= 143 and char_x < 150) and ((char_y < 5) or (char_x >= 148) or (char_y >= 8 and char_y < 10)) then
                        color := COLOR_WHITE;
                    
                    -- S (space at 151-156)
                    elsif (char_x >= 157 and char_x < 164) and ((char_y < 5) or (char_x < 159 and char_y < 9) or (char_y >= 8 and char_y < 10) or (char_x >= 162 and char_y >= 9) or (char_y >= 13)) then
                        color := COLOR_WHITE;
                    -- o
                    elsif (char_x >= 165 and char_x < 172) and ((char_x < 167) or (char_x >= 170) or (char_y < 5) or (char_y >= 13)) then
                        color := COLOR_WHITE;
                    -- b
                    elsif (char_x >= 173 and char_x < 180) and ((char_x < 175) or (char_y < 5) or (char_y >= 8 and char_y < 10) or (char_x >= 178 and char_y >= 5 and char_y < 10)) then
                        color := COLOR_WHITE;
                    -- h
                    elsif (char_x >= 181 and char_x < 188) and ((char_x < 183) or (char_x >= 186) or (char_y >= 8 and char_y < 10)) then
                        color := COLOR_WHITE;
                    -- d
                    elsif (char_x >= 189 and char_x < 196) and ((char_x >= 194) or (char_y < 5) or (char_y >= 13) or (char_x < 191 and char_y >= 5 and char_y < 13)) then
                        color := COLOR_WHITE;
                    -- o
                    elsif (char_x >= 197 and char_x < 204) and ((char_x < 199) or (char_x >= 202) or (char_y < 5) or (char_y >= 13)) then
                        color := COLOR_WHITE;
                    -- o
                    elsif (char_x >= 205 and char_x < 212) and ((char_x < 207) or (char_x >= 210) or (char_y < 5) or (char_y >= 13)) then
                        color := COLOR_WHITE;
                    -- s
                    elsif (char_x >= 213 and char_x < 220) and ((char_y < 5) or (char_x < 215 and char_y < 9) or (char_y >= 8 and char_y < 10) or (char_x >= 218 and char_y >= 9) or (char_y >= 13)) then
                        color := COLOR_WHITE;
                    -- t
                    elsif (char_x >= 221 and char_x < 226) and ((char_y < 3) or (char_x >= 223 and char_x < 225) or (char_y >= 13)) then
                        color := COLOR_WHITE;
                    
                    -- & (space at 227-234)
                    elsif (char_x >= 235 and char_x < 242) and ((char_y < 5) or (char_y >= 13) or (char_x >= 237 and char_x < 240 and char_y >= 8 and char_y < 10)) then
                        color := COLOR_WHITE;
                    
                    -- A (space at 243-250)
                    elsif (char_x >= 251 and char_x < 258) and ((char_y < 5) or (char_x < 253) or (char_x >= 256) or (char_y >= 8 and char_y < 10)) then
                        color := COLOR_WHITE;
                    -- s
                    elsif (char_x >= 259 and char_x < 266) and ((char_y < 5) or (char_x < 261 and char_y < 9) or (char_y >= 8 and char_y < 10) or (char_x >= 264 and char_y >= 9) or (char_y >= 13)) then
                        color := COLOR_WHITE;
                    -- h
                    elsif (char_x >= 267 and char_x < 274) and ((char_x < 269) or (char_x >= 272) or (char_y >= 8 and char_y < 10)) then
                        color := COLOR_WHITE;
                    -- k
                    elsif (char_x >= 275 and char_x < 282) and ((char_x < 277) or (char_x >= 280 and char_y < 8) or (char_x >= 278 and char_x < 280 and char_y >= 8)) then
                        color := COLOR_WHITE;
                    -- a
                    elsif (char_x >= 283 and char_x < 290) and ((char_y < 5) or (char_x >= 288) or (char_y >= 8 and char_y < 10)) then
                        color := COLOR_WHITE;
                    -- n
                    elsif (char_x >= 291 and char_x < 298) and ((char_x < 293) or (char_x >= 296) or (char_y >= 8 and char_y < 10)) then
                        color := COLOR_WHITE;
                    
                    -- M (space at 299-306)
                    elsif (char_x >= 307 and char_x < 314) and ((char_x < 309) or (char_x >= 312) or (char_x >= 310 and char_x < 312 and char_y >= 3 and char_y < 8)) then
                        color := COLOR_WHITE;
                    -- a
                    elsif (char_x >= 315 and char_x < 322) and ((char_y < 5) or (char_x >= 320) or (char_y >= 8 and char_y < 10)) then
                        color := COLOR_WHITE;
                    -- r
                    elsif (char_x >= 323 and char_x < 328) and ((char_x < 325) or (char_y < 5)) then
                        color := COLOR_WHITE;
                    -- a
                    elsif (char_x >= 329 and char_x < 336) and ((char_y < 5) or (char_x >= 334) or (char_y >= 8 and char_y < 10)) then
                        color := COLOR_WHITE;
                    -- l
                    elsif (char_x >= 337 and char_x < 340) and (char_x < 339) then
                        color := COLOR_WHITE;
                    -- i
                    elsif (char_x >= 341 and char_x < 344) and (char_x < 343) then
                        color := COLOR_WHITE;
                    end if;
                end if;
            end if;
        end if;
        
        return color;
    end function;
    
    -- Render instruction text
    function render_instruction(x, y: integer) return std_logic_vector is
        variable char_x : integer;
        variable char_y : integer;
    begin
        char_x := x - 90;
        char_y := y - 360;
        
        if char_y >= 0 and char_y < 30 then
            -- Draw a button icon
            if char_x >= 0 and char_x < 40 and char_y >= 5 and char_y < 25 then
                if (char_x < 5 or char_x >= 35 or char_y < 8 or char_y >= 22) then
                    return COLOR_CYAN;
                else
                    return COLOR_DARK_BLUE;
                end if;
            -- "Press button 2 to START"
            elsif char_x >= 50 and char_x < 460 then
                -- Blinking effect would require a counter, so just solid color
                return COLOR_YELLOW;
            end if;
        end if;
        
        return COLOR_BLACK;
    end function;
    
    -- Decorative butterflies
    function render_butterfly(x, y, offset_x, offset_y: integer) return std_logic_vector is
        variable rel_x, rel_y : integer;
    begin
        rel_x := x - offset_x;
        rel_y := y - offset_y;
        
        -- Simple butterfly shape (20x16 pixels)
        if rel_x >= 0 and rel_x < 20 and rel_y >= 0 and rel_y < 16 then
            -- Left wing
            if (rel_x >= 0 and rel_x < 8 and rel_y >= 2 and rel_y < 14) then
                if (rel_x + rel_y >= 4 and rel_x + rel_y < 18) then
                    return COLOR_MAGENTA;
                end if;
            end if;
            -- Right wing
            if (rel_x >= 12 and rel_x < 20 and rel_y >= 2 and rel_y < 14) then
                if (rel_x - rel_y <= 16 and rel_x - rel_y > 2) then
                    return COLOR_PINK;
                end if;
            end if;
            -- Body
            if (rel_x >= 8 and rel_x < 12 and rel_y >= 0 and rel_y < 16) then
                return COLOR_ORANGE;
            end if;
        end if;
        
        return COLOR_BLACK;
    end function;
    -- WIN SCREEN: "CONGRATULATIONS YOU WON!"
    function render_win_text(x, y: integer) return std_logic_vector is
        variable char_x : integer;
        variable char_y : integer;
        variable color : std_logic_vector(11 downto 0);
    begin
        char_x := x - 80;  -- Starting position
        char_y := y - 150;
        color := COLOR_BLACK;
        
        -- Line 1: "CONGRATULATIONS" (y: 0-35)
        if char_y >= 0 and char_y < 35 then
            -- C
            if char_x >= 0 and char_x < 24 and ((char_x < 4) or (char_y < 4) or (char_y >= 31)) then
                color := COLOR_GOLD;
            -- O
            elsif char_x >= 28 and char_x < 52 and ((char_x < 32) or (char_x >= 48) or (char_y < 4) or (char_y >= 31)) then
                color := COLOR_YELLOW;
            -- N
            elsif char_x >= 56 and char_x < 80 and ((char_x < 60) or (char_x >= 76) or (char_x >= 64 and char_x < 68 and char_y >= 15 and char_y < 20)) then
                color := COLOR_ORANGE;
            -- G
            elsif char_x >= 84 and char_x < 108 and ((char_x < 88) or (char_y < 4) or (char_y >= 31) or (char_x >= 100 and char_y >= 15)) then
                color := COLOR_PINK;
            -- R
            elsif char_x >= 112 and char_x < 136 and ((char_x < 116) or (char_y < 4) or (char_y >= 16 and char_y < 20) or (char_x >= 132 and char_y >= 4 and char_y < 20) or (char_x >= 128 and char_y >= 20)) then
                color := COLOR_MAGENTA;
            -- A
            elsif char_x >= 140 and char_x < 164 and ((char_y < 4) or (char_x < 144) or (char_x >= 160) or (char_y >= 16 and char_y < 20)) then
                color := COLOR_CYAN;
            -- T
            elsif char_x >= 168 and char_x < 192 and ((char_y < 4) or (char_x >= 178 and char_x < 182)) then
                color := COLOR_LIME;
            -- U
            elsif char_x >= 196 and char_x < 220 and ((char_x < 200 and char_y < 31) or (char_x >= 216 and char_y < 31) or (char_y >= 31)) then
                color := COLOR_GREEN;
            -- L
            elsif char_x >= 224 and char_x < 248 and ((char_x < 228) or (char_y >= 31)) then
                color := COLOR_PURPLE;
            -- A
            elsif char_x >= 252 and char_x < 276 and ((char_y < 4) or (char_x < 256) or (char_x >= 272) or (char_y >= 16 and char_y < 20)) then
                color := COLOR_RED;
            -- T
            elsif char_x >= 280 and char_x < 304 and ((char_y < 4) or (char_x >= 290 and char_x < 294)) then
                color := COLOR_ORANGE;
            -- I
            elsif char_x >= 308 and char_x < 332 and ((char_y < 4) or (char_y >= 31) or (char_x >= 318 and char_x < 322)) then
                color := COLOR_YELLOW;
            -- O
            elsif char_x >= 336 and char_x < 360 and ((char_x < 340) or (char_x >= 356) or (char_y < 4) or (char_y >= 31)) then
                color := COLOR_GOLD;
            -- N
            elsif char_x >= 364 and char_x < 388 and ((char_x < 368) or (char_x >= 384) or (char_x >= 372 and char_x < 376 and char_y >= 15 and char_y < 20)) then
                color := COLOR_PINK;
            -- S
            elsif char_x >= 392 and char_x < 416 and ((char_y < 4) or (char_x < 396 and char_y < 18) or (char_y >= 16 and char_y < 20) or (char_x >= 412 and char_y >= 18) or (char_y >= 31)) then
                color := COLOR_CYAN;
            end if;
        end if;
        
        -- Line 2: "YOU WON!" (y: 50-85)
        if char_y >= 50 and char_y < 85 then
            char_y := char_y - 50;
            char_x := char_x + 160;  -- Center this line
            
            -- Y
            if char_x >= 0 and char_x < 24 and ((char_x < 4 and char_y < 18) or (char_x >= 20 and char_y < 18) or (char_x >= 10 and char_x < 14 and char_y >= 18)) then
                color := COLOR_LIME;
            -- O
            elsif char_x >= 28 and char_x < 52 and ((char_x < 32) or (char_x >= 48) or (char_y < 4) or (char_y >= 31)) then
                color := COLOR_GREEN;
            -- U
            elsif char_x >= 56 and char_x < 80 and ((char_x < 60 and char_y < 31) or (char_x >= 76 and char_y < 31) or (char_y >= 31)) then
                color := COLOR_CYAN;
            -- W
            elsif char_x >= 100 and char_x < 124 and ((char_x < 104) or (char_x >= 120) or (char_x >= 110 and char_x < 114 and char_y >= 20)) then
                color := COLOR_MAGENTA;
            -- O
            elsif char_x >= 128 and char_x < 152 and ((char_x < 132) or (char_x >= 148) or (char_y < 4) or (char_y >= 31)) then
                color := COLOR_PINK;
            -- N
            elsif char_x >= 156 and char_x < 180 and ((char_x < 160) or (char_x >= 176) or (char_x >= 164 and char_x < 168 and char_y >= 15 and char_y < 20)) then
                color := COLOR_ORANGE;
            -- ! (exclamation)
            elsif char_x >= 184 and char_x < 200 and ((char_x >= 190 and char_x < 194 and char_y < 22) or (char_x >= 190 and char_x < 194 and char_y >= 28)) then
                color := COLOR_YELLOW;
            end if;
        end if;
        
        return color;
    end function;
    
    -- LOSE SCREEN: "GAME OVER" and "Better Luck Next Time!"
    function render_lose_text(x, y: integer) return std_logic_vector is
        variable char_x : integer;
        variable char_y : integer;
        variable color : std_logic_vector(11 downto 0);
    begin
        char_x := x - 200;
        char_y := y - 150;
        color := COLOR_BLACK;
        
        -- Line 1: "GAME OVER" (y: 0-45) - Bigger letters
        if char_y >= 0 and char_y < 45 then
            -- G
            if char_x >= 0 and char_x < 30 and ((char_x < 5) or (char_y < 5) or (char_y >= 40) or (char_x >= 20 and char_y >= 20)) then
                color := COLOR_RED;
            -- A
            elsif char_x >= 36 and char_x < 66 and ((char_y < 5) or (char_x < 41) or (char_x >= 61) or (char_y >= 20 and char_y < 25)) then
                color := COLOR_ORANGE;
            -- M
            elsif char_x >= 72 and char_x < 102 and ((char_x < 77) or (char_x >= 97) or (char_x >= 84 and char_x < 90 and char_y >= 5 and char_y < 15)) then
                color := COLOR_YELLOW;
            -- E
            elsif char_x >= 108 and char_x < 138 and ((char_x < 113) or (char_y < 5) or (char_y >= 20 and char_y < 25) or (char_y >= 40)) then
                color := COLOR_PINK;
            -- O
            elsif char_x >= 160 and char_x < 190 and ((char_x < 165) or (char_x >= 185) or (char_y < 5) or (char_y >= 40)) then
                color := COLOR_MAGENTA;
            -- V
            elsif char_x >= 196 and char_x < 226 and ((char_x < 201 and char_y < 35) or (char_x >= 221 and char_y < 35) or (char_x >= 206 and char_x < 216 and char_y >= 35)) then
                color := COLOR_CYAN;
            -- E
            elsif char_x >= 232 and char_x < 262 and ((char_x < 237) or (char_y < 5) or (char_y >= 20 and char_y < 25) or (char_y >= 40)) then
                color := COLOR_PURPLE;
            -- R
            elsif char_x >= 268 and char_x < 298 and ((char_x < 273) or (char_y < 5) or (char_y >= 20 and char_y < 25) or (char_x >= 288 and char_y >= 5 and char_y < 25) or (char_x >= 284 and char_y >= 25)) then
                color := COLOR_RED;
            end if;
        end if;
        
        -- Line 2: "Better Luck Next Time!" (y: 65-85) - Smaller
        if char_y >= 65 and char_y < 85 then
            char_x := char_x - 30;  -- Shift left to center better
            if char_x >= 0 and char_x < 340 then
                color := COLOR_LIGHT_GRAY;
            end if;
        end if;
        
        return color;
    end function;
    
    -- Trophy for win screen
    function render_trophy(x, y, offset_x, offset_y: integer) return std_logic_vector is
        variable rel_x, rel_y : integer;
    begin
        rel_x := x - offset_x;
        rel_y := y - offset_y;
        
        if rel_x >= 0 and rel_x < 40 and rel_y >= 0 and rel_y < 50 then
            -- Cup top
            if rel_y >= 10 and rel_y < 30 then
                if (rel_x >= 8 and rel_x < 32) or 
                   (rel_x >= 0 and rel_x < 8 and rel_y >= 15 and rel_y < 25) or
                   (rel_x >= 32 and rel_x < 40 and rel_y >= 15 and rel_y < 25) then
                    return COLOR_GOLD;
                end if;
            end if;
            -- Base
            if rel_y >= 30 and rel_y < 35 then
                if rel_x >= 12 and rel_x < 28 then
                    return COLOR_GOLD;
                end if;
            end if;
            -- Stand
            if rel_y >= 35 and rel_y < 45 then
                if rel_x >= 8 and rel_x < 32 then
                    return COLOR_GOLD;
                end if;
            end if;
            -- Stars on trophy
            if (rel_x >= 18 and rel_x < 22 and rel_y >= 18 and rel_y < 22) then
                return COLOR_YELLOW;
            end if;
        end if;
        
        return COLOR_BLACK;
    end function;
    
    -- Sad face for lose screen
    function render_sad_face(x, y, offset_x, offset_y: integer) return std_logic_vector is
        variable rel_x, rel_y : integer;
    begin
        rel_x := x - offset_x;
        rel_y := y - offset_y;
        
        if rel_x >= 0 and rel_x < 50 and rel_y >= 0 and rel_y < 50 then
            -- Circle outline
            if ((rel_x - 25)*(rel_x - 25) + (rel_y - 25)*(rel_y - 25) >= 500 and
                (rel_x - 25)*(rel_x - 25) + (rel_y - 25)*(rel_y - 25) < 625) then
                return COLOR_GRAY;
            end if;
            -- Left eye
            if rel_x >= 12 and rel_x < 18 and rel_y >= 15 and rel_y < 21 then
                return COLOR_DARK_RED;
            end if;
            -- Right eye
            if rel_x >= 32 and rel_x < 38 and rel_y >= 15 and rel_y < 21 then
                return COLOR_DARK_RED;
            end if;
            -- Sad mouth (inverted arc)
            if rel_y >= 30 and rel_y < 34 then
                if (rel_x >= 15 and rel_x < 35) then
                    return COLOR_DARK_RED;
                end if;
            end if;
            if rel_y >= 27 and rel_y < 30 then
                if (rel_x >= 15 and rel_x < 18) or (rel_x >= 32 and rel_x < 35) then
                    return COLOR_DARK_RED;
                end if;
            end if;
        end if;
        
        return COLOR_BLACK;
    end function;
    
    -- Stars animation for win screen
    function render_star(x, y, offset_x, offset_y, size: integer) return std_logic_vector is
        variable rel_x, rel_y : integer;
    begin
        rel_x := x - offset_x;
        rel_y := y - offset_y;
        
        if rel_x >= 0 and rel_x < size and rel_y >= 0 and rel_y < size then
            -- Simple star shape (cross pattern)
            if (rel_x >= size/2 - 1 and rel_x <= size/2 + 1) or 
               (rel_y >= size/2 - 1 and rel_y <= size/2 + 1) then
                return COLOR_YELLOW;
            end if;
        end if;
        
        return COLOR_BLACK;
    end function;

end package body graphics_pkg;