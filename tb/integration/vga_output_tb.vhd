library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use ieee.std_logic_textio.all;

entity vga_output_tb is
end entity;


architecture sim of vga_output_tb is
    
    -- Clock period
    constant CLK_PERIOD : time := 20 ns;  -- 50 MHz
    
    -- Signals
    signal clk        : std_logic := '0';
    signal reset_n    : std_logic := '1';
    signal start_p    : std_logic := '1';
    signal turn_left  : std_logic := '1';
    signal turn_right : std_logic := '1';
    signal shoot_p    : std_logic := '1';
    signal random_board_gen : std_logic := '0';
    signal LEDR       : std_logic_vector(9 downto 0);
    signal HEX5       : std_logic_vector(6 downto 0);
    signal HEX4       : std_logic_vector(6 downto 0);
    signal HEX3       : std_logic_vector(6 downto 0);
    signal HEX2       : std_logic_vector(6 downto 0);
    signal HEX1       : std_logic_vector(6 downto 0);
    signal HEX0       : std_logic_vector(6 downto 0);
    signal VGA_R      : std_logic_vector(3 downto 0);
    signal VGA_G      : std_logic_vector(3 downto 0);
    signal VGA_B      : std_logic_vector(3 downto 0);
    signal VGA_HS     : std_logic;
    signal VGA_VS     : std_logic;
    
    
    signal ram_we    : std_logic := '0';
    signal ram_re    : std_logic := '0';
    signal ram_addr  : std_logic_vector(4 downto 0) := (others => '0');
    signal ram_rdata : std_logic_vector(31 downto 0) := (others => '0');
    signal ram_wdata : std_logic_vector(31 downto 0) := (others => '0');
    signal write_done: std_logic;
    signal write_board : std_logic;

    signal sim_done   : boolean := false;
    
    -- Function to convert RGB to grayscale for easier viewing
    function rgb_to_gray(r, g, b : std_logic_vector(3 downto 0)) return integer is
        variable gray : integer;
    begin
        gray := to_integer(unsigned(r)) * 30 + 
                to_integer(unsigned(g)) * 59 + 
                to_integer(unsigned(b)) * 11;
        return gray / 100;
    end function;
    
    -- Helper function to make std_logic behave like a string for concatenation
    function to_string(slv : std_logic) return string is
    begin
        return std_logic'image(slv);
    end function;

begin

    -- Clock generation
    clk_process: process
    begin
        while not sim_done loop
            clk <= '0';
            wait for CLK_PERIOD / 2;
            clk <= '1';
            wait for CLK_PERIOD / 2;
        end loop;
        wait;
    end process;
    
    -- DUT instantiation
    dut: entity work.butterfly_escape
        port map (
            CLOCK_50         => clk,
            CLOCK2_50        => clk,
            reset_n          => reset_n,
            Key(3)           => turn_left,
            Key(2)           => start_p,
            Key(1)           => shoot_p,
            Key(0)           => turn_right,
            SW               => (0 => random_board_gen, others => '0'),
            LEDR             => LEDR,
            HEX5             => HEX5,
            HEX4             => HEX4,
            HEX3             => HEX3,
            HEX2             => HEX2,
            HEX1             => HEX1,
            HEX0             => HEX0,
            VGA_R            => VGA_R,
            VGA_G            => VGA_G,
            VGA_B            => VGA_B,
            VGA_HS           => VGA_HS,
            VGA_VS           => VGA_VS
        );
    
    -- Stimulus process
    stim_process: process
    begin

        random_board_gen <= '1';

        -- Reset
        reset_n <= '1';
        wait for CLK_PERIOD * 1;
        reset_n <= '0';
        wait for CLK_PERIOD * 1;
        reset_n <= '1';

        report "Starting VGA test - INIT state";
        
        wait for 1 ms;
        -- Stay in INIT state
        -- This will render the title screen
        
        report "Pressing START button to enter GAME state";
        start_p <= '0';
        wait for 1 ms;
        start_p <= '1';

        wait for 100 ms;

        -- Stay in GAME state
        -- wait for 2 ms;
        
        report "Testing WIN state (simulate win condition)";

        -- wait for 100 ms;
        
        report "Testing LOSE state (simulate lose condition)";
        -- wait for 100 ms;
        
        report "Simulation complete";
        sim_done <= true;
        wait;
    end process;
    vga_capture: process
        file output_file : text;
        variable line_v   : line;
        variable frame_count : integer := 0;
        variable line_idx  : integer := 0;  -- 0 to 479
        variable pixel_idx : integer := 0;  -- 0 to 639
        variable last_vs   : std_logic := '1';
        
        -- Helper to check if we are in visible time (not blanking)
        variable is_visible : boolean;
    begin
        wait until reset_n = '1';

        file_open(output_file, "vga_output.txt", write_mode);
        
        while not sim_done loop
            wait until rising_edge(clk);
            
            wait for CLK_PERIOD * 1.3;
            -- 1. Detect New Frame using VSync
            if last_vs = '1' and VGA_VS = '0' then
                if frame_count > 0 then
                     write(line_v, string'("=== END OF FRAME ") & integer'image(frame_count) & string'(" ==="));
                     writeline(output_file, line_v);
                end if;
                frame_count := frame_count + 1;
                line_idx := 0;
                pixel_idx := 0;
            end if;
            
            last_vs := VGA_VS;
            
            -- 2. Determine if we are in Visible Area
            -- In your controller, colors are ONLY driven during active video.
            -- If color is NOT 0,0,0, we are active. 
            -- (Also check if we aren't in sync pulses just to be safe)
            is_visible := (to_integer(unsigned(VGA_R)) > 0 or 
                            to_integer(unsigned(VGA_G)) > 0 or 
                            to_integer(unsigned(VGA_B)) > 0) 
                            and VGA_HS = '1' and VGA_VS = '1';

            -- 3. Count Logic
            if is_visible then
                -- We are on a valid pixel. Increment index.
                pixel_idx := pixel_idx + 1;
                
                -- Safety clamp (in case sync logic is slightly off)
                if pixel_idx > 639 then
                    pixel_idx := 639; 
                end if;
                
                -- Capture Data for Frames 1 and 2
                if frame_count >= 1 then
                    -- Only capture valid coordinates
                    if line_idx >= 0 and line_idx < 480 then
                        write(line_v, string'("Frame ") & integer'image(frame_count) &
                              string'(" Line ") & integer'image(line_idx) &
                              string'(" Pixel ") & integer'image(pixel_idx) &
                              string'(": R=") & integer'image(to_integer(unsigned(VGA_R))) &
                              string'(" G=") & integer'image(to_integer(unsigned(VGA_G))) &
                              string'(" B=") & integer'image(to_integer(unsigned(VGA_B))));
                        writeline(output_file, line_v);
                    end if;
                end if;
                
            else
                -- We are in Blanking (Black). 
                -- If we were just in a visible line, we must have hit the end of the line.
                if pixel_idx > 0 then
                    -- End of line detected. Move to next line.
                    line_idx := line_idx + 1;
                    pixel_idx := 0;
                    
                    -- Safety clamp
                    if line_idx > 479 then
                        line_idx := 479;
                    end if;
                end if;
            end if;
            
        end loop;
        
        file_close(output_file);
        -- wait;
    end process;
        
    -- Simple monitor to report VGA state changes
    monitor: process
        variable last_hs : std_logic := '1';
        variable last_vs : std_logic := '1';
        variable line_count : integer := 0;
    begin
        wait until reset_n = '1';
        
        while not sim_done loop
            wait until rising_edge(clk);
            
            -- Detect HSYNC (start of new line)
            if VGA_HS = '0' and last_hs = '1' then
                line_count := line_count + 1;
                if line_count mod 100 = 0 then
                    report "Rendering line " & integer'image(line_count);
                end if;
            end if;
            
            -- Detect VSYNC (start of new frame)
            if VGA_VS = '0' and last_vs = '1' then
                report "=== NEW FRAME === (line count: " & integer'image(line_count) & ")";
                line_count := 0;
            end if;
            
            last_hs := VGA_HS;
            last_vs := VGA_VS;
        end loop;
        
        wait;
    end process;

end architecture;