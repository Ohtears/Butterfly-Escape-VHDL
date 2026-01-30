library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity trajectory_calc is
    generic (
        Wait_Cycles : integer -- number of cycles to wait before calculating trajectory
    );
    port (
        clk       : in  std_logic;
        reset_n   : in  std_logic;
        degree    : in  integer range -90 to 90;
        curr_x    : in  integer;
        curr_y    : in  integer;
        next_x    : out integer;
        next_y    : out integer
    );
end entity;

architecture rtl of trajectory_calc is
    ----------------------------------------------------------------
    -- TAN LUT (scaled by 1024)
    ----------------------------------------------------------------
    function tan_lut(deg : integer) return integer is
    begin
        case deg is
            when -85 => return -11459;
            when -80 => return -5728;
            when -75 => return -2681;
            when -70 => return -1443;
            when -65 => return -750;
            when -60 => return -591;
            when -55 => return -700;
            when -50 => return -1190;
            when -45 => return -1024;
            when -40 => return -857;
            when -35 => return -717;
            when -30 => return -591;
            when -25 => return -477;
            when -20 => return -373;
            when -15 => return -274;
            when -10 => return -180;
            when -5  => return -90;
            when 0   => return 0;
            when 5   => return 90;
            when 10  => return 180;
            when 15  => return 274;
            when 20  => return 373;
            when 25  => return 477;
            when 30  => return 591;
            when 35  => return 717;
            when 40  => return 857;
            when 45  => return 1024;
            when 50  => return 1190;
            when 55  => return 1400;
            when 60  => return 1724;
            when 65  => return 2440;
            when 70  => return 2846;
            when 75  => return 3700;
            when 80  => return 5728;
            when 85  => return 11459;
            when 90  => return 32767; -- max
            when others => return 0;
        end case;
    end function;

    -- Internal signal for the wait counter
    signal wait_counter : integer range 0 to Wait_Cycles := 0;

begin

    process(clk, reset_n)
        variable nx : integer;
        variable tan_val : integer;
        variable delta_y : integer; -- Change in y
        variable ny_temp : integer;
        variable scaled_degree : integer;
    begin
        if reset_n = '0' then
            next_x <= 0;
            next_y <= 0;
            wait_counter <= 0;
            
        elsif rising_edge(clk) then
            -- Increment wait counter
            if wait_counter < Wait_Cycles then
                wait_counter <= wait_counter + 1;
            else
                wait_counter <= 0; -- Reset counter after Wait_Cycles
                
                -- Scale degree for LUT (handle out-of-range values)
                if degree > 0 then
                    scaled_degree := 90 - degree;
                else
                    scaled_degree := -90 - degree;
                end if;
                
                -- Get tangent value from LUT
                tan_val := tan_lut(scaled_degree);
                
                -- Calculate next x (always +1)
                nx := curr_x + 1;
                
                -- Calculate next y using fixed-point arithmetic
                if scaled_degree = 0 then
                    -- Vertical motion: y stays the same
                    ny_temp := curr_y;
                elsif scaled_degree = 90 or scaled_degree = -90 then

                    -- Horizontal motion: y increases by 1
                    ny_temp := curr_y + 1;
                else
                    -- CORRECTED: next_y = curr_y + tan(degree)
                    -- Since tan_val is scaled by 1024, divide by 1024 to get actual value
                    -- Rounding: add 512 for positive, subtract 512 for negative
                    if tan_val >= 0 then
                        delta_y := (tan_val + 512) / 1024;
                    else
                        delta_y := (tan_val - 512) / 1024;
                    end if;
                    
                    ny_temp := curr_y + delta_y;
                end if;
                
                -- Assign outputs
                next_x <= nx;
                next_y <= ny_temp;
                
            end if;
        end if;
    end process;

end architecture;