library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.game_types_pkg.all;
use work.board_pkg.all;
use work.graphics_pkg.all;

entity vga_display is 
    port (
        clk         : in  std_logic;
        reset_n     : in  std_logic;
        
        game_state  : in  game_state_t;
        degree      : in  integer range -90 to 90;
        board_array : in  spiral_path_t;
        score       : in  integer range 0 to 99;
        time_sec    : in  integer range 0 to 99;
        
        -- VGA inputs from controller
        scanline_x  : in  std_logic_vector(10 downto 0);
        scanline_y  : in  std_logic_vector(10 downto 0);
        
        -- VGA color output
        color_out   : out std_logic_vector(11 downto 0)
    );
end entity;

architecture rtl of vga_display is
    
    -- Convert scanline coordinates to integers
    signal x_pos : integer range 0 to 2047;
    signal y_pos : integer range 0 to 2047;
    
begin

    x_pos <= to_integer(unsigned(scanline_x));
    y_pos <= to_integer(unsigned(scanline_y));
    
    render_process: process(x_pos, y_pos, game_state, degree, board_array, score, time_sec)
        variable temp_color : std_logic_vector(11 downto 0);
        variable v_color_out : std_logic_vector(11 downto 0);
    begin
        v_color_out := COLOR_BLACK;
        temp_color := COLOR_BLACK;

        case game_state is
            when Init =>
                v_color_out := "000000000010";  -- Very dark blue

                -- -- Add coordinate grid for debugging
                -- -- Vertical lines every 100 pixels
                -- if (x_pos mod 100 = 0) then
                --     v_color_out := COLOR_WHITE;
                -- end if;
                
                -- -- Horizontal lines every 100 pixels  
                -- if (y_pos mod 100 = 0) then
                --     v_color_out := COLOR_WHITE;
                -- end if;
                
                -- -- Center crosshair
                -- if (x_pos >= 318 and x_pos <= 322) or (y_pos >= 238 and y_pos <= 242) then
                --     v_color_out := COLOR_RED;
                -- end if;
                
                -- -- Screen border (should be cyan)
                -- -- Screen border (cyan on all 4 edges)
                -- -- Screen border (cyan on all 4 edges)
                -- if (x_pos < 5) or (x_pos >= 635) or (y_pos < 5) or (y_pos >= 475) then
                --     v_color_out := COLOR_CYAN;
                -- end if;
                
                -- -- Title box - let's see where it actually appears
                -- if is_in_title_box(x_pos, y_pos) then
                --     v_color_out := COLOR_YELLOW;  -- Solid yellow to see the box clearly
                -- end if;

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
                
                -- Title box with gradient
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
                    if (x_pos < 123 or x_pos >= 517) or (y_pos < 83 or y_pos >= 127) then
                        v_color_out := COLOR_WHITE;
                    end if;
                end if;
                
                -- Subtitle box
                if is_in_subtitle_box(x_pos, y_pos) then
                    if (x_pos < 143 or x_pos >= 497) or (y_pos < 153 or y_pos >= 177) then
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

                if (x_pos >= 0 and x_pos < 640) and (y_pos >= 0 and y_pos < 480) then
                    v_color_out := "000001110000"; -- Dark Green
                end if;

            when WIN =>
                -- Gradient background
                if y_pos < 120 then
                    v_color_out := "111111110000";
                elsif y_pos < 240 then
                    v_color_out := "101111100000";
                elsif y_pos < 360 then
                    v_color_out := "011011110000";
                else
                    v_color_out := "000011110000";
                end if;
                
                -- Confetti
                if ((x_pos mod 50) < 5 and (y_pos mod 60) < 5) then
                    v_color_out := COLOR_MAGENTA;
                elsif ((x_pos mod 70) < 5 and (y_pos mod 45) < 5) then
                    v_color_out := COLOR_CYAN;
                elsif ((x_pos mod 90) < 5 and (y_pos mod 55) < 5) then
                    v_color_out := COLOR_PINK;
                end if;
                
                -- Main box
                if (x_pos >= 60 and x_pos < 580) and (y_pos >= 120 and y_pos < 320) then
                    if (x_pos < 65 or x_pos >= 575) or (y_pos < 125 or y_pos >= 315) then
                        v_color_out := COLOR_GOLD;
                    else
                        v_color_out := COLOR_WHITE;
                    end if;
                end if;
                
                temp_color := render_win_text(x_pos, y_pos);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                temp_color := render_trophy(x_pos, y_pos, 300, 260);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                temp_color := render_star(x_pos, y_pos, 100, 180, 12);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                temp_color := render_star(x_pos, y_pos, 520, 180, 12);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                temp_color := render_star(x_pos, y_pos, 80, 280, 10);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                temp_color := render_star(x_pos, y_pos, 540, 280, 10);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
            when LOSE =>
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
        
        -- Finally, drive the output
        color_out <= v_color_out;
    end process;

end architecture;
