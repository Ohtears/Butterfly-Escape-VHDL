library ieee;

use ieee.std_logic_1164.all;
use work.game_types_pkg.all;
use work.graphics_pkg.all;
use ieee.numeric_std.all;
use work.board_pkg.all;

-- TODO synthesize with the ball colors to see if it works. then start optimziing by ram access.

entity vga_display is 
    port (
        clk         : in  std_logic;
        reset_n     : in  std_logic;
        
        degree      : in  integer range -90 to 90;
        score       : in  integer range 0 to 99;
        game_state  : in  game_state_t;
        board_array : in  spiral_path_t;

        board_changed : in std_logic;
        
        -- VGA inputs from controller
        scanline_x  : in  std_logic_vector(10 downto 0);
        scanline_y  : in  std_logic_vector(10 downto 0);
        
        -- VGA color output
        color_out   : out std_logic_vector(11 downto 0)
    );
end entity;

architecture rtl of vga_display is
    
    -- Convert scanline coordinates to integers
    signal x_pos : integer range 0 to 2047; --TODO Reduce size or convert to bits for arithmetic operations to be feasible.
    signal y_pos : integer range 0 to 2047;
    
    -- Helper function to convert color_t enum to integer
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
    
begin

    x_pos <= to_integer(unsigned(scanline_x));
    y_pos <= to_integer(unsigned(scanline_y));
    
    render_process: process(x_pos, y_pos, game_state, degree, board_array, score)
        variable temp_color : std_logic_vector(11 downto 0);
        variable v_color_out : std_logic_vector(11 downto 0);
        variable ball_color : std_logic_vector(11 downto 0);
        variable path_drawn : boolean;
        variable ball_drawn : boolean;
        variable color_int : integer;
        variable path_found : boolean;
        variable screen_x, screen_y: integer;
        variable dist_sq: integer;
        variable inner_radius_sq: integer;
        variable outer_radius_sq: integer;
        variable screen_x1, screen_y1, screen_x2, screen_y2 : integer;
    begin
        v_color_out := COLOR_BLACK;
        temp_color := COLOR_BLACK;
        ball_color := (others => '0');
        path_drawn := false;
        ball_drawn := true;
        color_int := 0;
        path_found := false;
        screen_x := 0;
        screen_y := 0;
        dist_sq := 0;
        inner_radius_sq := 0;
        outer_radius_sq := 0;
        screen_x1 := 0;
        screen_y1 := 0;
        screen_x2 := 0;
        screen_y2 := 0;

        case game_state is
            when Init =>
                v_color_out := "000000000010";  -- Very dark blue

                -- Gradient background (top to bottom)
                if y_pos < 160 then
                    v_color_out := COLOR_DARK_BLUE;
                elsif y_pos < 320 then
                    v_color_out := "000000010100";  -- Dark blue to darker
                else
                    v_color_out := "000000000010";  -- Very dark blue
                end if;
                
                -- Decorative border
                if (x_pos < 5 or x_pos >= 635) or (y_pos < 5 or y_pos >= 475) then
                    v_color_out := COLOR_CYAN;
                end if;
                
                -- Title box with gradient (wider to fit full text)
                if is_in_title_box(x_pos, y_pos) then
                    -- Title background gradient
                    if x_pos < 200 then
                        v_color_out := "001000010001";
                    elsif x_pos < 320 then
                        v_color_out := "001000100010";
                    elsif x_pos < 440 then
                        v_color_out := "010000100010";
                    else
                        v_color_out := "001000010001";
                    end if;
                    
                    -- Border
                    if (x_pos < 73 or x_pos >= 567) or (y_pos < 83 or y_pos >= 127) then
                        v_color_out := COLOR_WHITE;
                    end if;
                end if;
                
                -- Subtitle box (wider to fit full names)
                if is_in_subtitle_box(x_pos, y_pos) then
                    if (x_pos < 93 or x_pos >= 547) or (y_pos < 153 or y_pos >= 177) then
                        v_color_out := COLOR_GRAY;
                    end if;
                end if;
                
                -- Instruction box with pulsing effect
                if is_in_instruction_box(x_pos, y_pos) then
                    -- Background
                    v_color_out := "010000100001";
                    
                    -- Border
                    if (x_pos < 83 or x_pos >= 557) or (y_pos < 353 or y_pos >= 397) then
                        v_color_out := COLOR_YELLOW;
                    end if;
                end if;
                
                -- Render text functions (These return colors)
                temp_color := render_title_text(x_pos, y_pos);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                temp_color := render_subtitle(x_pos, y_pos);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                temp_color := render_instruction(x_pos, y_pos);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                -- Decorative butterflies
                temp_color := render_butterfly(x_pos, y_pos, 30, 30);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                temp_color := render_butterfly(x_pos, y_pos, 590, 30);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                temp_color := render_butterfly(x_pos, y_pos, 30, 434);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                temp_color := render_butterfly(x_pos, y_pos, 590, 434);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
            
            when Game =>
                -- Dark green background for entire screen
                v_color_out := COLOR_DARK_GREEN;
                
                -- Draw board area background (slightly lighter)
                if (x_pos >= BOARD_ORIGIN_X and x_pos < BOARD_ORIGIN_X + BOARD_RENDER_WIDTH) and
                   (y_pos >= BOARD_ORIGIN_Y and y_pos < BOARD_ORIGIN_Y + BOARD_RENDER_HEIGHT) then
                    v_color_out := "000010100000"; -- Slightly lighter green for board area
                end if;
                
                -- Draw cannon area background
                if y_pos >= BOARD_AREA_HEIGHT + MARGIN_TOP then
                    v_color_out := "000001000000"; -- Darker green for cannon area
                end if;
                
                -- Draw the spiral path lines connecting the balls
                -- Path lines should be drawn FIRST, so balls appear on top
                path_found := false;
                for i in 0 to MAX_PATH_LENGTH-2 loop
                    exit when board_array(i).x = PATH_INVALID or board_array(i).y = PATH_INVALID;
                    exit when board_array(i+1).x = PATH_INVALID or board_array(i+1).y = PATH_INVALID;
                    
                    -- Lookup screen coordinates
                    screen_x1 := SCREEN_X_ROM(board_array(i).x, board_array(i).y);
                    screen_y1 := SCREEN_Y_ROM(board_array(i).x, board_array(i).y);
                    screen_x2 := SCREEN_X_ROM(board_array(i+1).x, board_array(i+1).y);
                    screen_y2 := SCREEN_Y_ROM(board_array(i+1).x, board_array(i+1).y);
                    
                    if is_on_path_line(x_pos, y_pos, screen_x1, screen_y1, screen_x2, screen_y2) then
                        v_color_out := COLOR_PATH_LINE;
                        path_found := true;
                        exit;
                    end if;
                end loop;
                
                -- Draw the balls on top of the path lines
                -- Iterate through positions and render balls
                ball_drawn := false;
                for i in 0 to MAX_PATH_LENGTH-1 loop
                    -- Stop if we encounter an invalid position
                    exit when board_array(i).x = PATH_INVALID or board_array(i).y = PATH_INVALID;
                    
                    -- Convert color enum to integer for rendering
                    color_int := color_to_int(board_array(i).ball.color);
                    
                    screen_x := SCREEN_X_ROM(board_array(i).x, board_array(i).y);
                    screen_y := SCREEN_Y_ROM(board_array(i).x, board_array(i).y);

                    -- Render ball if it's not NO_BALL
                    if color_int /= 7 then
                        ball_color := render_ball(x_pos, y_pos, 
                                                 screen_x, 
                                                 screen_y,
                                                 color_int);
                        
                        if ball_color /= COLOR_BLACK then
                            v_color_out := ball_color;
                            ball_drawn := true;
                            exit; -- Found a ball at this pixel, no need to check more
                        end if;                    end if;
                end loop;
                
                -- -- Draw empty circles for positions with NO_BALL (optional visual aid)
                -- if not ball_drawn and not path_found then
                --     for i in 0 to MAX_PATH_LENGTH-1 loop
                --         -- Stop if we encounter an invalid position
                --         exit when board_array(i).x = PATH_INVALID or board_array(i).y = PATH_INVALID;
                        
                --         color_int := color_to_int(board_array(i).ball.color);
                        
                --         -- Draw empty position outline for NO_BALL (just the outline)
                --         if color_int = 7 then
                --             -- Check if on the edge of where a ball would be
                --             -- This is a simple approach - render a thin circle outline
                --                 screen_x := board_to_screen_x(board_array(i).x);
                --                 screen_y := board_to_screen_y(board_array(i).y);
                                
                --                 dist_sq := square(x_pos - screen_x) + square(y_pos - screen_y);
                --                 inner_radius_sq := square(BALL_RADIUS - 2);
                --                 outer_radius_sq := square(BALL_RADIUS);
                                
                --                 if dist_sq >= inner_radius_sq and dist_sq <= outer_radius_sq then
                --                     v_color_out := COLOR_LIGHT_GRAY;
                --                     exit;
                --                 end if;
                --         end if;
                --     end loop;
                -- end if;
                
                -- Draw the cannon at the bottom center
                temp_color := render_cannon(x_pos, y_pos, degree);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                -- Draw board border 
                if ((x_pos >= BOARD_ORIGIN_X - 2 and x_pos < BOARD_ORIGIN_X + 2) or 
                    (x_pos >= BOARD_ORIGIN_X + BOARD_RENDER_WIDTH - 2 and x_pos < BOARD_ORIGIN_X + BOARD_RENDER_WIDTH + 2)) and
                   (y_pos >= BOARD_ORIGIN_Y and y_pos < BOARD_ORIGIN_Y + BOARD_RENDER_HEIGHT) then
                    v_color_out := COLOR_GRAY;
                end if;
                
                if (y_pos >= BOARD_ORIGIN_Y - 2 and y_pos < BOARD_ORIGIN_Y + 2) and
                   (x_pos >= BOARD_ORIGIN_X and x_pos < BOARD_ORIGIN_X + BOARD_RENDER_WIDTH) then
                    v_color_out := COLOR_GRAY;
                end if;

            when WIN =>
                v_color_out := "000000000010";  -- Very dark blue

                -- -- Gradient background
                -- if y_pos < 120 then
                --     v_color_out := "111111110000";
                -- elsif y_pos < 240 then
                --     v_color_out := "101111100000";
                -- elsif y_pos < 360 then
                --     v_color_out := "011011110000";
                -- else
                --     v_color_out := "000011110000";
                -- end if;
                
                -- -- Confetti
                -- if ((x_pos mod 50) < 5 and (y_pos mod 60) < 5) then
                --     v_color_out := COLOR_MAGENTA;
                -- elsif ((x_pos mod 70) < 5 and (y_pos mod 45) < 5) then
                --     v_color_out := COLOR_CYAN;
                -- elsif ((x_pos mod 90) < 5 and (y_pos mod 55) < 5) then
                --     v_color_out := COLOR_PINK;
                -- end if;
                
                -- -- Main box
                -- if (x_pos >= 60 and x_pos < 580) and (y_pos >= 120 and y_pos < 320) then
                --     if (x_pos < 65 or x_pos >= 575) or (y_pos < 125 or y_pos >= 315) then
                --         v_color_out := COLOR_GOLD;
                --     else
                --         v_color_out := COLOR_WHITE;
                --     end if;
                -- end if;
                
                -- temp_color := render_win_text(x_pos, y_pos);
                -- if temp_color /= COLOR_BLACK then
                --     v_color_out := temp_color;
                -- end if;
                
                -- temp_color := render_trophy(x_pos, y_pos, 300, 260);
                -- if temp_color /= COLOR_BLACK then
                --     v_color_out := temp_color;
                -- end if;
                
                -- temp_color := render_star(x_pos, y_pos, 100, 180, 12);
                -- if temp_color /= COLOR_BLACK then
                --     v_color_out := temp_color;
                -- end if;
                
                -- temp_color := render_star(x_pos, y_pos, 520, 180, 12);
                -- if temp_color /= COLOR_BLACK then
                --     v_color_out := temp_color;
                -- end if;
                
                -- temp_color := render_star(x_pos, y_pos, 80, 280, 10);
                -- if temp_color /= COLOR_BLACK then
                --     v_color_out := temp_color;
                -- end if;
                
                -- temp_color := render_star(x_pos, y_pos, 540, 280, 10);
                -- if temp_color /= COLOR_BLACK then
                --     v_color_out := temp_color;
                -- end if;
                
            when LOSE =>
                v_color_out := "000000000010";  -- Very dark blue

                -- Dark red gradient background
                if y_pos < 160 then
                    v_color_out := "100000000000";
                elsif y_pos < 320 then
                    v_color_out := "011000000000";
                else
                    v_color_out := "010000000000";
                end if;
                
                -- Main box
                if (x_pos >= 60 and x_pos < 580) and (y_pos >= 120 and y_pos < 320) then
                    if (x_pos < 65 or x_pos >= 575) or (y_pos < 125 or y_pos >= 315) then
                        v_color_out := COLOR_RED;
                    else
                        v_color_out := "001000010001";
                    end if;
                end if;
                
                temp_color := render_lose_text(x_pos, y_pos);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                temp_color := render_sad_face(x_pos, y_pos, 100, 250);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                temp_color := render_sad_face(x_pos, y_pos, 490, 250);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
            when others =>
                v_color_out := COLOR_BLACK;
        end case;
        
        color_out <= v_color_out;
   
    end process;

end architecture;