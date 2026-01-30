library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;

entity vga_controller_test is
end entity;

architecture sim of vga_controller_test is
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
    
    -- Simple test: output red color always
    color_in <= "111100000000";
    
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
        variable line_count : integer := 0;
        variable last_vs : std_logic := '1';
        variable last_hs : std_logic := '1';
        variable pixel_count : integer := 0;
        variable max_red : integer := 0;
        variable max_x : integer := 0;
        variable max_y : integer := 0;
    begin
        file_open(output_file, "vga_debug.txt", write_mode);
        
        reset <= '1';
        wait for 200 ns;
        reset <= '0';
        wait for 200 ns;
        reset <= '1';
        
        report "VGA controller test starting...";
        
        while frame_count < 3 loop
            wait until rising_edge(clk);
            
            -- Detect new frame
            if vs = '0' and last_vs = '1' then
                frame_count := frame_count + 1;
                report "=== Frame " & integer'image(frame_count) & 
                       " === Max RED seen: " & integer'image(max_red) &
                       " Max X: " & integer'image(max_x) &
                       " Max Y: " & integer'image(max_y);
                line_count := 0;
                pixel_count := 0;
            end if;
            
            -- Detect new line
            if hs = '0' and last_hs = '1' then
                line_count := line_count + 1;
            end if;
            
            last_vs := vs;
            last_hs := hs;
            
            -- Track maximum values seen
            if to_integer(unsigned(red)) > max_red then
                max_red := to_integer(unsigned(red));
            end if;
            if to_integer(unsigned(scanline_x)) > max_x then
                max_x := to_integer(unsigned(scanline_x));
            end if;
            if to_integer(unsigned(scanline_y)) > max_y then
                max_y := to_integer(unsigned(scanline_y));
            end if;
            
            -- Sample some pixels
            if frame_count >= 1 and frame_count <= 2 then
                pixel_count := pixel_count + 1;
                if pixel_count mod 10000 = 0 then
                    write(line_v, string'("Frame ") & integer'image(frame_count) &
                          string'(" Line ") & integer'image(line_count) &
                          string'(" Pixel ") & integer'image(pixel_count) &
                          string'(" X=") & integer'image(to_integer(unsigned(scanline_x))) &
                          string'(" Y=") & integer'image(to_integer(unsigned(scanline_y))) &
                          string'(" R=") & integer'image(to_integer(unsigned(red))) &
                          string'(" HS=") & std_logic'image(hs) &
                          string'(" VS=") & std_logic'image(vs));
                    writeline(output_file, line_v);
                end if;
            end if;
        end loop;
        
        file_close(output_file);
        done <= true;
        report "VGA controller test complete!";
        wait;
    end process;

end architecture;