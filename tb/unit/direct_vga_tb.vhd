library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use ieee.std_logic_textio.all;

entity direct_vga_tb is
end entity;

architecture sim of direct_vga_tb is
    signal clk : std_logic := '0';
    signal reset : std_logic := '1';
    signal vs, hs : std_logic;
    signal red, green, blue : std_logic_vector(3 downto 0);
    signal color_in : std_logic_vector(11 downto 0);
    signal scanline_x, scanline_y : std_logic_vector(10 downto 0);
    signal done : boolean := false;
    signal x_pos, y_pos : integer;
    
    constant CLK_PERIOD : time := 20 ns;
begin

    clk <= not clk after CLK_PERIOD/2 when not done;
    
    x_pos <= to_integer(unsigned(scanline_x));
    y_pos <= to_integer(unsigned(scanline_y));
    
    -- Generate a test pattern: red in top half, blue in bottom half
    process(x_pos, y_pos)
    begin
        if y_pos < 240 then
            color_in <= "111100000000";  -- Red
        else
            color_in <= "000000001111";  -- Blue
        end if;
    end process;
    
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
    begin
        file_open(output_file, "direct_vga_tb.txt", write_mode);
        
        reset <= '1';
        wait for 100 ns;
        reset <= '0';
        
        while frame_count < 3 loop
            wait until rising_edge(clk);
            
            if vs = '0' and last_vs = '1' then
                frame_count := frame_count + 1;
                report "Frame " & integer'image(frame_count);
            end if;
            last_vs := vs;
            
            -- Log every 1000th pixel
            if frame_count >= 1 and frame_count <= 2 then
                if (x_pos mod 100 = 0) and (y_pos mod 50 = 0) then
                    write(line_v, string'("X=") & integer'image(x_pos) & 
                          string'(" Y=") & integer'image(y_pos) &
                          string'(" R=") & integer'image(to_integer(unsigned(red))) &
                          string'(" G=") & integer'image(to_integer(unsigned(green))) &
                          string'(" B=") & integer'image(to_integer(unsigned(blue))));
                    writeline(output_file, line_v);
                end if;
            end if;
        end loop;
        
        file_close(output_file);
        done <= true;
        report "Direct VGA test complete!";
        wait;
    end process;

end architecture;