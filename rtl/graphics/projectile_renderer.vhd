library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.game_types_pkg.all;
use work.graphics_pkg.all;
use work.board_pkg.all;

entity projectile_renderer is

    port (
        proj_x        : in  integer range 0 to 639;
        proj_y        : in  integer range 0 to 479;
        proj_valid    : in  std_logic; -- player has triggered the shoot button
        proj_color    : in  color_t;

        -- VGA scanline position
        scanline_x    : in  std_logic_vector(10 downto 0);
        scanline_y    : in  std_logic_vector(10 downto 0);
        
        pixel_color   : out std_logic_vector(11 downto 0);
        pixel_valid   : out std_logic  -- active high if this pixel is part of the projectile
    );
end entity;

architecture rtl of projectile_renderer is

    -- Convert scanline coordinates to integers
    signal x_pos : integer range 0 to 2047; -- TODO Reduce size or convert to bits for arithmetic operations to be feasible.
    signal y_pos : integer range 0 to 2047;

begin

    x_pos <= to_integer(unsigned(scanline_x));
    y_pos <= to_integer(unsigned(scanline_y));

    render_proc: process(proj_x, proj_y, proj_valid, proj_color, x_pos, y_pos)
        variable dx, dy : integer;
        variable dist_sq : integer;
    begin
        dx := 0;
        dy := 0;
        dist_sq := 0;
        pixel_color <= COLOR_BLACK;
        pixel_valid <= '0';
        
        if proj_valid = '1' then
            
            -- Calculate distance from current pixel to projectile center
            dx := x_pos - proj_x;
            dy := y_pos - proj_y;
            
            -- Quick bounding box check (avoids expensive multiplication)
            if abs_int(dx) <= BALL_RADIUS and abs_int(dy) <= BALL_RADIUS then
                
                -- Circle test using distance squared
                dist_sq := dx*dx + dy*dy; --todo since we are calculating this once we could use it to calculalte collision as well
                
                if dist_sq <= (BALL_RADIUS * BALL_RADIUS) then
                    -- This pixel is inside the projectile ball
                    pixel_color <= color_to_rgb(proj_color);
                    pixel_valid <= '1';
                    
                   -- highlight/shine effect for 3D appearance
                    -- Top-left quadrant gets brighter
                    if (dx < -BALL_RADIUS/3) and (dy < -BALL_RADIUS/3) then
                        -- white highlight
                        pixel_color <= std_logic_vector(
                            unsigned(color_to_rgb(proj_color)) or x"222"
                        );
                    end if;
                end if;
            end if;
        end if;
    end process;

end architecture;