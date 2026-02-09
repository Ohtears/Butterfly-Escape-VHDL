library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.game_types_pkg.all;
use work.board_pkg.all;

entity projectile_fsm is
    generic (
        CANNON_X      : integer := 320;  -- Cannon position
        CANNON_Y      : integer := 450;
        SPEED_PX_PER_FRAME : integer := 8  -- Movement speed (pixels per frame)
    );
    port (
        clk            : in  std_logic;
        reset_n        : in  std_logic;
        
        shoot          : in  std_logic;     -- Trigger to launch projectile
        degree         : in  integer range -90 to 90;
        proj_color     : in color_t;
        collision      : in  std_logic;     -- '1' when hit detected
        
        proj_x         : out integer range 0 to 639;
        proj_y         : out integer range 0 to 479;
        proj_airborne  : out std_logic;     -- '1' when projectile is flying
        proj_color_out : out color_t
        
    );
end entity;

architecture rtl of projectile_fsm is
    
    signal proj_state : proj_state_t;
    signal next_proj_state : proj_state_t;

    signal pos_x : integer range 0 to 639;
    signal pos_y : integer range 0 to 479;
    signal vel_x : integer range -20 to 20;  -- Velocity in pixels per frame
    signal vel_y : integer range -20 to 20;
    
    signal ball_color_reg : color_t;
    -- Frame counter for movement timing (assumes ~60Hz VGA refresh)
    signal frame_counter : unsigned(23 downto 0);
    signal move_tick : std_logic;
    
    function angle_to_velocity(angle : integer; speed : integer) return integer is
        variable abs_angle : integer;
        variable ratio : integer;
    begin
        abs_angle := 0;
        ratio := 0;
        abs_angle := abs(angle);
        case abs_angle is
            when 0  => ratio := 0;   -- (sin 0 = 0.000)
            when 5  => ratio := 1;   -- (sin 5 ≈ 0.087)
            when 10 => ratio := 2;   -- (sin 10 ≈ 0.173)
            when 15 => ratio := 3;   -- (sin 15 ≈ 0.258)
            when 20 => ratio := 3;   -- (sin 20 ≈ 0.342)
            when 25 => ratio := 4;   -- (sin 25 ≈ 0.422)
            when 30 => ratio := 5;   -- (sin 30 = 0.500)
            when 35 => ratio := 6;   -- (sin 35 ≈ 0.573)
            when 40 => ratio := 6;   -- (sin 40 ≈ 0.642)
            when 45 => ratio := 7;   -- (sin 45 ≈ 0.707)
            when 50 => ratio := 8;   -- (sin 50 ≈ 0.766)
            when 55 => ratio := 8;   -- (sin 55 ≈ 0.819)
            when 60 => ratio := 9;   -- (sin 60 ≈ 0.866)
            when 65 => ratio := 9;   -- (sin 65 ≈ 0.906)
            when 70 => ratio := 9;   -- (sin 70 ≈ 0.939)
            when 75 => ratio := 10;  -- (sin 75 ≈ 0.965)
            when 80 => ratio := 10;  -- (sin 80 ≈ 0.984)
            when 85 => ratio := 10;  -- (sin 85 ≈ 0.996)
            when 90 => ratio := 10;  -- (sin 90 = 1.000)
            when others => ratio := 0;
        end case;

        return (speed * ratio) / 10;

    end function;

begin

    proj_color_out <= ball_color_reg;

    -- Generate movement tick at ~60Hz (assumes 50MHz clock)
    -- 50MHz / 833333 ≈ 60Hz
    frame_timer: process(clk, reset_n)
    begin
        if reset_n = '0' then
            frame_counter <= (others => '0');
            move_tick <= '0';
        elsif rising_edge(clk) then
            move_tick <= '0';
            
            if frame_counter >= 833333 then  -- ~60Hz -- ! 833333
                frame_counter <= (others => '0');
                move_tick <= '1';
            else
                frame_counter <= frame_counter + 1;
            end if;
        end if;
    end process;

    fsm_transitions: process(proj_state, collision, shoot, pos_x, pos_y)
    begin
        next_proj_state <= proj_state;
        
        case proj_state is

            when IDLE => 
                if shoot = '1' then -- no need to check if we are in the game state because shoot's signal comes from an entitiy that has already handled that.
                    next_proj_state <= FLYING;
                end if;

            when FLYING => 
                if collision = '1' then
                    next_proj_state <= HIT;
                elsif pos_x < 0 or pos_x >= 640 or pos_y < 0 or pos_y >= 480 then -- ball went out of board bounds.
                    next_proj_state <= IDLE;
                end if;

            when HIT =>
                next_proj_state <= IDLE; 

            when others => 
                next_proj_state <= IDLE;

        end case;
    end process;

    -- Main FSM
    fsm_proc: process(clk, reset_n)
        variable next_x, next_y : integer;
    begin
        next_x := 0;
        next_y := 0;

        if reset_n = '0' then
            proj_state <= IDLE;
            pos_x <= CANNON_X;
            pos_y <= CANNON_Y;
            vel_x <= 0;
            vel_y <= 0;
            proj_airborne <= '0';
            ball_color_reg <= NO_BALL;

        elsif rising_edge(clk) then
            proj_state <= next_proj_state;

            case next_proj_state is
                
                when IDLE =>
                    pos_x <= CANNON_X;
                    pos_y <= CANNON_Y;
                    vel_x <= 0;
                    vel_y <= 0;
                    proj_airborne <= '0';
                    ball_color_reg <= proj_color;

                when FLYING =>
                    proj_airborne <= '1';
                    
                    vel_x <= angle_to_velocity(degree, SPEED_PX_PER_FRAME);
                    vel_y <= -angle_to_velocity(90 - abs(degree), SPEED_PX_PER_FRAME); --?i have used negative sign here because we are moving up
                    
                    if degree < 0 then
                        vel_x <= -angle_to_velocity(degree, SPEED_PX_PER_FRAME);
                    end if;

                    if move_tick = '1' then
                        next_x := pos_x + vel_x;
                        next_y := pos_y + vel_y;
                        
                        pos_x <= next_x;
                        pos_y <= next_y;

                    end if;
                
                when HIT =>
                    proj_airborne <= '0';
                    
                when others =>
                    pos_x <= CANNON_X;
                    pos_y <= CANNON_Y;
                    vel_x <= 0;
                    vel_y <= 0;
                    proj_airborne <= '0';
                    ball_color_reg <= NO_BALL;
                    
            end case;
        end if;
    end process;
    
    proj_x <= pos_x;
    proj_y <= pos_y;

end architecture;