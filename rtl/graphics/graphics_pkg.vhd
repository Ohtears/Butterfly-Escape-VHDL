library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package graphics_pkg is

-- 640x480 

    constant VGA_WIDTH   : integer := 640;
    constant VGA_HEIGHT  : integer := 480;  

    constant GAME_CENTER_X : integer := 320;
    constant GAME_CENTER_Y : integer := 240;
    constant CELL_SIZE     : integer := 20;  -- Size of each board cell in pixels
    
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

    function is_in_title_box(x, y: integer) return boolean;
    function is_in_subtitle_box(x, y: integer) return boolean;
    function is_in_instruction_box(x, y: integer) return boolean;
    function render_subtitle(x, y: integer) return std_logic_vector;
    function render_title_text(x, y: integer) return std_logic_vector;
    function render_instruction(x, y: integer) return std_logic_vector;
    function render_butterfly(x, y, offset_x, offset_y: integer) return std_logic_vector;
    function render_star(x, y, offset_x, offset_y, size: integer) return std_logic_vector;
    function render_win_text(x, y: integer) return std_logic_vector;
    function render_lose_text(x, y: integer) return std_logic_vector;
    function render_trophy(x, y, offset_x, offset_y: integer) return std_logic_vector;
    function render_sad_face(x, y, offset_x, offset_y: integer) return std_logic_vector;


end package graphics_pkg;


package body graphics_pkg is


    function is_in_title_box(x, y: integer) return boolean is
        begin
            return (x >= 120 and x < 520) and (y >= 80 and y < 130);
    end function;
        
    function is_in_subtitle_box(x, y: integer) return boolean is
        begin
            return (x >= 140 and x < 500) and (y >= 150 and y < 180);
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
        char_x := x - 130;
        char_y := y - 85;
        color := COLOR_BLACK;
        
        -- This is a simplified block-letter rendering
        -- Each letter is roughly 24 pixels wide, 35 pixels tall
        
        -- B (0-24)
        if char_x >= 0 and char_x < 20 and char_y >= 0 and char_y < 35 then
            if (char_x < 4) or (char_y < 4) or (char_y >= 16 and char_y < 20) or (char_y >= 31) or (char_x >= 16 and char_y >= 4 and char_y < 16) or (char_x >= 16 and char_y >= 20 and char_y < 31) then
                color := COLOR_ORANGE;
            end if;
        end if;
        
        -- U (28-52)
        if char_x >= 28 and char_x < 52 and char_y >= 0 and char_y < 35 then
            if (char_x < 32 and char_y < 31) or (char_x >= 48 and char_y < 31) or (char_y >= 31) then
                color := COLOR_YELLOW;
            end if;
        end if;
        
        -- T (56-80)
        if char_x >= 56 and char_x < 80 and char_y >= 0 and char_y < 35 then
            if (char_y < 4) or (char_x >= 66 and char_x < 70) then
                color := COLOR_PINK;
            end if;
        end if;
        
        -- T (84-108)
        if char_x >= 84 and char_x < 108 and char_y >= 0 and char_y < 35 then
            if (char_y < 4) or (char_x >= 94 and char_x < 98) then
                color := COLOR_CYAN;
            end if;
        end if;
        
        -- E (112-136)
        if char_x >= 112 and char_x < 136 and char_y >= 0 and char_y < 35 then
            if (char_x < 116) or (char_y < 4) or (char_y >= 16 and char_y < 20) or (char_y >= 31) then
                color := COLOR_LIME;
            end if;
        end if;
        
        -- R (140-164)
        if char_x >= 140 and char_x < 164 and char_y >= 0 and char_y < 35 then
            if (char_x < 144) or (char_y < 4) or (char_y >= 16 and char_y < 20) or (char_x >= 160 and char_y >= 4 and char_y < 20) or (char_x >= 156 and char_y >= 20) then
                color := COLOR_MAGENTA;
            end if;
        end if;
        
        -- F (168-192)
        if char_x >= 168 and char_x < 192 and char_y >= 0 and char_y < 35 then
            if (char_x < 172) or (char_y < 4) or (char_y >= 16 and char_y < 20) then
                color := COLOR_RED;
            end if;
        end if;
        
        -- L (196-220)
        if char_x >= 196 and char_x < 220 and char_y >= 0 and char_y < 35 then
            if (char_x < 200) or (char_y >= 31) then
                color := COLOR_PURPLE;
            end if;
        end if;
        
        -- Y (224-248)
        if char_x >= 224 and char_x < 248 and char_y >= 0 and char_y < 35 then
            if (char_x < 228 and char_y < 18) or (char_x >= 244 and char_y < 18) or (char_x >= 234 and char_x < 238 and char_y >= 18) then
                color := COLOR_ORANGE;
            end if;
        end if;
        
        -- E (280-304) - ESCAPE
        if char_x >= 280 and char_x < 304 and char_y >= 0 and char_y < 35 then
            if (char_x < 284) or (char_y < 4) or (char_y >= 16 and char_y < 20) or (char_y >= 31) then
                color := COLOR_CYAN;
            end if;
        end if;
        
        -- S (308-332)
        if char_x >= 308 and char_x < 332 and char_y >= 0 and char_y < 35 then
            if (char_y < 4) or (char_x < 312 and char_y < 18) or (char_y >= 16 and char_y < 20) or (char_x >= 328 and char_y >= 18) or (char_y >= 31) then
                color := COLOR_PINK;
            end if;
        end if;
        
        -- C (336-360)
        if char_x >= 336 and char_x < 360 and char_y >= 0 and char_y < 35 then
            if (char_x < 340) or (char_y < 4) or (char_y >= 31) then
                color := COLOR_YELLOW;
            end if;
        end if;
        
        -- A (364-388)
        if char_x >= 364 and char_x < 388 and char_y >= 0 and char_y < 35 then
            if (char_y < 4) or (char_x < 368) or (char_x >= 384) or (char_y >= 16 and char_y < 20) then
                color := COLOR_LIME;
            end if;
        end if;
        
        return color;
    end function;
    
    -- Render subtitle "developed by..."
    function render_subtitle(x, y: integer) return std_logic_vector is
        variable char_x : integer;
        variable char_y : integer;
    begin
        char_x := x - 150;
        char_y := y - 155;
        
        -- Simplified small text
        -- "developed by Alireza Sobhdoost, Ashkan Marali"
        
        if char_y >= 0 and char_y < 18 then
            -- "developed by"
            if char_x >= 0 and char_x < 72 then
                return COLOR_LIGHT_GRAY;
            elsif char_x >= 76 and char_x < 100 then
                return COLOR_LIGHT_GRAY;
            -- "Alireza Sobhdoost,"
            elsif char_x >= 110 and char_x < 180 then
                return COLOR_WHITE;
            elsif char_x >= 185 and char_x < 270 then
                return COLOR_WHITE;
            -- "Ashkan Marali"
            elsif char_x >= 280 and char_x < 335 then
                return COLOR_WHITE;
            elsif char_x >= 340 and char_x < 400 then
                return COLOR_WHITE;
            end if;
        end if;
        
        return COLOR_BLACK;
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