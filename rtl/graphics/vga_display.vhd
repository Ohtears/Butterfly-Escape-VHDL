library ieee;

use ieee.std_logic_1164.all;
use work.game_types_pkg.all;
use work.graphics_pkg.all;
use ieee.numeric_std.all;
use work.board_pkg.all;

entity vga_display is 
    port (
        clk         : in  std_logic;
        reset_n     : in  std_logic;
        
        degree      : in  integer range -90 to 90;
        score       : in  integer range 0 to 99;
        game_state  : in  game_state_t;
        board_array : in  spiral_path_t;
        
        -- RAM interface for ball position data
        ram_addr    : out std_logic_vector(4 downto 0);
        ram_rdata   : in  std_logic_vector(31 downto 0);
        ram_re      : out std_logic;
        
        -- VGA inputs from controller
        scanline_x  : in  std_logic_vector(10 downto 0);
        scanline_y  : in  std_logic_vector(10 downto 0);
        
        -- VGA color output
        color_out   : out std_logic_vector(11 downto 0)
    );
end entity;

architecture rtl of vga_display is
    
    -- State machine for RAM reading during Game state
    type ram_state_t is (IDLE, REQUEST_READ, WAIT_DATA, CHECK_PIXEL);
    signal ram_state : ram_state_t;
    signal next_ram_state : ram_state_t;
    
    -- Convert scanline coordinates to integers
    signal x_pos : integer range 0 to 2047;
    signal y_pos : integer range 0 to 2047;
    
    -- Ball checking state
    signal current_ball_idx : unsigned(4 downto 0);
    signal ball_check_done : std_logic;
    
    -- Background color (set in IDLE, used if no ball found)
    signal background_color : std_logic_vector(11 downto 0);
    
    -- RAM data unpacked
    signal ball_screen_x : integer range 0 to 1023;
    signal ball_screen_y : integer range 0 to 511;
    signal ball_color_bits : std_logic_vector(2 downto 0);
    signal ball_valid : std_logic;
    
begin

    x_pos <= to_integer(unsigned(scanline_x));
    y_pos <= to_integer(unsigned(scanline_y));
    
    -- Unpack RAM data format:
    -- ram_rdata[31:22] = screen_x (10 bits)
    -- ram_rdata[21:13] = screen_y (9 bits) 
    -- ram_rdata[12:10] = color (3 bits)
    -- ram_rdata[0]     = valid (1 bit)
    ball_screen_x <= to_integer(unsigned(ram_rdata(31 downto 22)));
    ball_screen_y <= to_integer(unsigned(ram_rdata(21 downto 13)));
    ball_color_bits <= ram_rdata(12 downto 10);
    ball_valid <= ram_rdata(0);
    
    ------------------------------------------------------------------
    -- State Transition Logic
    ------------------------------------------------------------------
    state_transition: process(ram_state, current_ball_idx, ball_check_done, game_state)
    begin
        next_ram_state <= ram_state;
        
        if game_state = Game then

            case ram_state is
                when IDLE =>
                    -- Start checking balls
                    next_ram_state <= REQUEST_READ;
                    
                when REQUEST_READ =>
                    -- Move to wait for RAM data
                    next_ram_state <= WAIT_DATA;
                    
                when WAIT_DATA =>
                    -- RAM data ready, check pixel
                    next_ram_state <= CHECK_PIXEL;
                    
                when CHECK_PIXEL =>
                    if ball_check_done = '1' then
                        next_ram_state <= IDLE;
                    elsif current_ball_idx >= 31 then
                        -- Checked all balls, no match
                        next_ram_state <= IDLE;
                    else
                        -- Check next ball
                        next_ram_state <= REQUEST_READ;
                    end if;
                    
                when others =>
                    next_ram_state <= IDLE;
            end case;
        else
            next_ram_state <= IDLE;
        end if;
    end process;
    
    ------------------------------------------------------------------
    -- State Outputs (Clocked)
    ------------------------------------------------------------------
    state_outputs: process(clk, reset_n)
        variable temp_color : std_logic_vector(11 downto 0);
        variable v_color_out : std_logic_vector(11 downto 0);
        variable dx, dy : integer;
        variable dx_abs, dy_abs : integer;
        variable lut_x, lut_y : integer;
    begin
        if reset_n = '0' then
            color_out <= COLOR_BLACK;
            ram_state <= IDLE;
            current_ball_idx <= (others => '0');
            ball_check_done <= '0';
            ram_re <= '0';
            ram_addr <= (others => '0');
            background_color <= COLOR_BLACK;
            
        elsif rising_edge(clk) then
            -- Update state
            ram_state <= next_ram_state;
            
            v_color_out := COLOR_BLACK;
            temp_color := COLOR_BLACK;
            
            case game_state is
                
                ----------------------------------------------------------
                -- INIT STATE: Title Screen
                ----------------------------------------------------------
                when Init =>
                    ram_re <= '0';  -- Don't access RAM
                    ram_addr <= (others => '0');
                    current_ball_idx <= (others => '0');
                    ball_check_done <= '0';
                    
                    -- Render title screen
                    v_color_out := "000000000010";  -- Very dark blue

                    if y_pos < 160 then
                        v_color_out := COLOR_DARK_BLUE;
                    elsif y_pos < 320 then
                        v_color_out := "000000010100";
                    else
                        v_color_out := "000000000010";
                    end if;
                    
                    if (x_pos < 5 or x_pos >= 635) or (y_pos < 5 or y_pos >= 475) then
                        v_color_out := COLOR_CYAN;
                    end if;
                    
                    if is_in_title_box(x_pos, y_pos) then
                        if x_pos < 200 then
                            v_color_out := "001000010001";
                        elsif x_pos < 320 then
                            v_color_out := "001000100010";
                        elsif x_pos < 440 then
                            v_color_out := "010000100010";
                        else
                            v_color_out := "001000010001";
                        end if;
                        
                        if (x_pos < 73 or x_pos >= 567) or (y_pos < 83 or y_pos >= 127) then
                            v_color_out := COLOR_WHITE;
                        end if;
                    end if;
                    
                    if is_in_subtitle_box(x_pos, y_pos) then
                        if (x_pos < 93 or x_pos >= 547) or (y_pos < 153 or y_pos >= 177) then
                            v_color_out := COLOR_GRAY;
                        end if;
                    end if;
                    
                    if is_in_instruction_box(x_pos, y_pos) then
                        v_color_out := "010000100001";
                        if (x_pos < 83 or x_pos >= 557) or (y_pos < 353 or y_pos >= 397) then
                            v_color_out := COLOR_YELLOW;
                        end if;
                    end if;
                    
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
                    
                    color_out <= v_color_out;
                
                ----------------------------------------------------------
                -- GAME STATE: Play Area with Balls
                ----------------------------------------------------------
                when Game =>
                    
                    case next_ram_state is
                        
                        -- IDLE: Set background, prepare to check balls
                        when IDLE =>
                            -- Reset for next pixel
                            current_ball_idx <= (others => '0');
                            ball_check_done <= '0';
                            ram_re <= '0';
                            ram_addr <= (others => '0');

                            -- Render background layers
                            v_color_out := COLOR_DARK_GREEN;
                            
                            -- Board area (slightly lighter)
                            if (x_pos >= BOARD_ORIGIN_X and x_pos < BOARD_ORIGIN_X + BOARD_RENDER_WIDTH) and
                               (y_pos >= BOARD_ORIGIN_Y and y_pos < BOARD_ORIGIN_Y + BOARD_RENDER_HEIGHT) then
                                v_color_out := "000010100000";
                            end if;
                            
                            -- Cannon area (darker)
                            if y_pos >= BOARD_AREA_HEIGHT + MARGIN_TOP then
                                v_color_out := "000001000000";
                            end if;
                            
                            -- Draw cannon
                            temp_color := render_cannon_simple(x_pos, y_pos, degree);
                            if temp_color /= COLOR_BLACK then
                                v_color_out := temp_color;
                            end if;
                            
                            -- Save background color (used if no ball found)
                            background_color <= v_color_out;
                            color_out <= v_color_out;
                            
                        -- REQUEST_READ: Issue RAM read for current ball
                        when REQUEST_READ =>
                            ram_addr <= std_logic_vector(current_ball_idx);
                            ram_re <= '1';
                            -- Keep previous pixel color
                            
                        -- WAIT_DATA: Wait for RAM to return data
                        when WAIT_DATA =>
                            ram_re <= '0';  -- Deassert read enable
                            -- Keep previous pixel color
                            -- RAM data will be valid next cycle
                            
                        -- CHECK_PIXEL: Check if current pixel is inside this ball
                        when CHECK_PIXEL =>
                            ram_re <= '0';
                            
                            if ball_valid = '1' and ball_check_done = '0' then
                                -- Compute offset from ball center
                                dx := x_pos - ball_screen_x;
                                dy := y_pos - ball_screen_y;
                                dx_abs := abs(dx);
                                dy_abs := abs(dy);
                                
                                -- Fast bounding box check
                                if dx_abs <= BALL_RADIUS and dy_abs <= BALL_RADIUS then
                                    -- Inside bounding box, check circle LUT
                                    lut_x := dx + BALL_RADIUS;
                                    lut_y := dy + BALL_RADIUS;
                                    
                                    if lut_x >= 0 and lut_x <= 50 and lut_y >= 0 and lut_y <= 50 then
                                        if CIRCLE_LUT(lut_x, lut_y) = '1' then
                                            -- Inside circle! Draw ball
                                            color_out <= get_ball_color(ball_color_bits);
                                            ball_check_done <= '1';
                                        end if;
                                    end if;
                                end if;
                            end if;
                            
                            -- If no ball found yet, move to next ball
                            if ball_check_done = '0' then
                                current_ball_idx <= current_ball_idx + 1;
                            end if;
                            
                            -- If checked all balls and no match, use background
                            if ball_check_done = '0' and current_ball_idx >= 31 then
                                color_out <= background_color;
                            end if;
                            
                        when others =>
                            ram_re <= '0';
                            color_out <= background_color;
                    end case;

                ----------------------------------------------------------
                -- WIN STATE: Victory Screen
                ----------------------------------------------------------
                when WIN =>
                    ram_re <= '0';
                    ram_addr <= (others => '0');
                    current_ball_idx <= (others => '0');
                    ball_check_done <= '0';
                    
                    if y_pos < 120 then
                        v_color_out := "111111110000";
                    elsif y_pos < 240 then
                        v_color_out := "101111100000";
                    elsif y_pos < 360 then
                        v_color_out := "011011110000";
                    else
                        v_color_out := "000011110000";
                    end if;
                    
                    if ((x_pos mod 50) < 5 and (y_pos mod 60) < 5) then
                        v_color_out := COLOR_MAGENTA;
                    elsif ((x_pos mod 70) < 5 and (y_pos mod 45) < 5) then
                        v_color_out := COLOR_CYAN;
                    elsif ((x_pos mod 90) < 5 and (y_pos mod 55) < 5) then
                        v_color_out := COLOR_PINK;
                    end if;
                    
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
                    
                    color_out <= v_color_out;
                    
                ----------------------------------------------------------
                -- LOSE STATE: Game Over Screen
                ----------------------------------------------------------
                when LOSE =>
                    ram_re <= '0';
                    ram_addr <= (others => '0');
                    current_ball_idx <= (others => '0');
                    ball_check_done <= '0';
                    
                    if y_pos < 160 then
                        v_color_out := "100000000000";
                    elsif y_pos < 320 then
                        v_color_out := "011000000000";
                    else
                        v_color_out := "010000000000";
                    end if;
                    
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
                    
                    color_out <= v_color_out;
                    
                when others =>
                    ram_re <= '0';
                    color_out <= COLOR_BLACK;
                    
            end case;
        end if;
    end process;

end architecture;