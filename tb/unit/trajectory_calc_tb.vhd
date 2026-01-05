library ieee;
use ieee.std_logic_1164.all;

entity trajectory_calc_tb is
end entity trajectory_calc_tb;

architecture testbench of trajectory_calc_tb is

    component trajectory_calc
        generic (
            Wait_Cycles : integer := 1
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
    end component;

    constant CLK_PERIOD : time := 10 ns;
    
    signal clk     : std_logic := '0';
    signal reset_n : std_logic := '0';
    signal degree  : integer range -90 to 90 := 0;
    signal curr_x  : integer := 0;
    signal curr_y  : integer := 0;
    signal next_x  : integer;
    signal next_y  : integer;
    
begin

    dut: trajectory_calc
        generic map (Wait_Cycles => 1)
        port map (
            clk     => clk,
            reset_n => reset_n,
            degree  => degree,
            curr_x  => curr_x,
            curr_y  => curr_y,
            next_x  => next_x,
            next_y  => next_y
        );

    clk <= not clk after CLK_PERIOD/2;

    process
        variable deg : integer := -90;
    begin
        -- Reset
        reset_n <= '0';
        wait for CLK_PERIOD * 1;
        reset_n <= '1';
        
        -- Loop through all degrees from -90 to 90
        curr_x <= 0;
        curr_y <= 0;
        deg := -90;
        degree <= deg;
        wait for CLK_PERIOD * 10;
        curr_x <= next_x;
        curr_y <= next_y;

        while deg <= 90 loop
            -- Set current degree
            degree <= deg;
            report "Testing degree: " & integer'image(deg);
            report "Current Position: (" & integer'image(curr_x) & ", " & integer'image(curr_y) & ")";
            
            -- Wait for 20 clock cycles (4 calculations since Wait_Cycles = 5)
            wait for CLK_PERIOD * 10;
            curr_x <= next_x;
            curr_y <= next_y;
            wait for CLK_PERIOD * 10;
            curr_x <= next_x;
            curr_y <= next_y;
            
            
            -- Increment degree
            deg := deg + 45;
        end loop;
        
        report "All degrees tested!";
        wait;
    end process;

end architecture testbench;