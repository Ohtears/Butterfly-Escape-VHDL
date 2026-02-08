library ieee;
use work.graphics_pkg.all;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.board_pkg.all;
use work.game_types_pkg.all;

entity collision_detector is
    port (
        clk             : in  std_logic;
        reset_n         : in  std_logic;
          
        proj_x          : in  integer range 0 to 639;
        proj_y          : in  integer range 0 to 479;
        proj_valid      : in  std_logic;  -- active high when projectile is active
        proj_color      : in  color_t;
          
        board_array     : in  spiral_path_t;
        
        impact_occured  : out std_logic;
        ball_impact_pos : out ball_position
        
    );
end entity;

architecture rtl of collision_detector is
    
    constant COLLISION_RADIUS_SQ : integer := (2 * BALL_RADIUS) * (2 * BALL_RADIUS);
    
    -- pipeling registers for better timing
    signal collision_found : std_logic;
    signal found_grid_x    : integer range -1 to BOARD_WIDTH  - 1;
    signal found_grid_y    : integer range -1 to BOARD_HEIGHT - 1;
    
begin

    collision_check: process(proj_x, proj_y, proj_valid, board_array)
        variable screen_x, screen_y : integer;
        variable dx, dy : integer;
        variable dist_sq : integer;
        variable grid_x_var : integer range -1 to BOARD_WIDTH - 1;
        variable grid_y_var : integer range -1 to BOARD_HEIGHT - 1;
    begin
        grid_x_var := 0;
        grid_y_var := 0;
        screen_x := 0;
        screen_y := 0;
        dist_sq := 0;
        dy := 0;
        dx := 0;
        collision_found <= '0';
        found_grid_x    <= PATH_INVALID;
        found_grid_y    <= PATH_INVALID;
        
        -- Only check if projectile is active
        if proj_valid = '1' then
            
            -- Check all possible ball positions in spiral path order
            for i in 0 to MAX_PATH_LENGTH - 1 loop
                
                grid_x_var := board_array(i).x;
                grid_y_var := board_array(i).y;
                
                if grid_x_var /= PATH_INVALID then
                    
                    -- Look up screen coordinates from ROM
                    screen_x := SCREEN_X_ROM(grid_x_var, grid_y_var);
                    screen_y := SCREEN_Y_ROM(grid_x_var, grid_y_var);
                    
                    -- Calculate distance components
                    dx := proj_x - screen_x;
                    dy := proj_y - screen_y;

                    if abs(dx) <= (2 * BALL_RADIUS) and abs(dy) <= (2 * BALL_RADIUS) then
                        
                        -- distance calculation
                        dist_sq := dx*dx + dy*dy;
                        
                        if dist_sq <= COLLISION_RADIUS_SQ then
                            collision_found <= '1';
                            found_grid_x <= grid_x_var;
                            found_grid_y <= grid_y_var;
                            exit;
                        end if;
                    end if;
                end if;
                
            end loop;
            
        end if;
    end process;
    
    output_reg: process(clk, reset_n)
    begin
        if reset_n = '0' then
            impact_occured  <= '0';
            ball_impact_pos <= (x => PATH_INVALID, y => PATH_INVALID, ball => (color => NO_BALL)); 
            
        elsif rising_edge(clk) then
            impact_occured  <= collision_found;
            ball_impact_pos <= (x => found_grid_x, y => found_grid_y, ball => (color => proj_color));
        end if;
    end process;

end architecture;