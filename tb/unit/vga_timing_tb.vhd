library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity vga_timing_tb is
end entity;

architecture sim of vga_timing_tb is
    signal clk : std_logic := '0';
    signal reset : std_logic := '1';
    signal vs, hs : std_logic;
    signal red, green, blue : std_logic_vector(3 downto 0);
    signal color_in : std_logic_vector(11 downto 0);
    signal scanline_x, scanline_y : std_logic_vector(10 downto 0);
    signal done : boolean := false;
    
    constant CLK_PERIOD : time := 20 ns;
begin

    clk <= not clk after CLK_PERIOD/2 when not done;
    
    -- Output white everywhere
    color_in <= "111111111111";
    
    dut: entity work.VGA_controller
        port map (
            CLK_50MHz => clk,
            VS => vs,
            HS => hs,
            RED => red,
            GREEN => green,
            BLUE => blue,
            RESET => reset,
            ColorIN => color_in,
            ScanlineX => scanline_x,
            ScanlineY => scanline_y
        );
    
    process
        file output_file : text;
        variable line_v : line;
        variable frame_count : integer := 0;
        variable last_vs : std_logic := '1';
        variable sample_count : integer := 0;
    begin
        file_open(output_file, "vga_timing.txt", write_mode);
        
        -- Reset
        reset_n <= '1';
        wait for CLK_PERIOD * 1;
        reset_n <= '0';
        wait for CLK_PERIOD * 1;
        reset_n <= '1';
        
        -- Capture one complete frame to understand timing
        while frame_count < 2 loop
            wait until rising_edge(clk);
            
            if vs = '0' and last_vs = '1' then
                frame_count := frame_count + 1;
                report "Frame " & integer'image(frame_count) & " started";
            end if;
            last_vs := vs;
            
            -- Sample every 100th clock to see pattern
            if frame_count = 1 then
                sample_count := sample_count + 1;
                if sample_count mod 100 = 0 then
                    write(line_v, 
                        string'("ScanX=") & integer'image(to_integer(unsigned(scanline_x))) &
                        string'(" ScanY=") & integer'image(to_integer(unsigned(scanline_y))) &
                        string'(" R=") & integer'image(to_integer(unsigned(red))) &
                        string'(" G=") & integer'image(to_integer(unsigned(green))) &
                        string'(" B=") & integer'image(to_integer(unsigned(blue))) &
                        string'(" HS=") & std_logic'image(hs) &
                        string'(" VS=") & std_logic'image(vs));
                    writeline(output_file, line_v);
                end if;
            end if;
        end loop;
        
        file_close(output_file);
        done <= true;
        wait;
    end process;

end architecture;