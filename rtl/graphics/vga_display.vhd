library ieee;

use ieee.std_logic_1164.all;
use work.game_types_pkg.all;
use work.graphics_pkg.all;
use ieee.numeric_std.all;
use work.board_pkg.all;

entity vga_display is 
    port (
        clk              : in  std_logic;
        reset_n          : in  std_logic;
           
        degree           : in  integer range -90 to 90;
        score            : in  integer range 0 to 99;
        game_state       : in  game_state_t;
        
        board_array      : in  spiral_path_t;
        board_changed    : in  std_logic;
        ram_is_ready     : in  std_logic; -- active high when ram has the latest valid board data
        
        -- RAM inputs/outputs
        ram_read_data    : in  std_logic_vector(31 downto 0);
        ram_read_en      : out std_logic;
        ram_read_addr    : out std_logic_vector(4 downto 0);
        
        -- VGA inputs/outputs
        scanline_x       : in  std_logic_vector(10 downto 0);
        scanline_y       : in  std_logic_vector(10 downto 0);
        player_state     : in  player_state_t;
        player_color     : in color_t;

        -- Cannon Inputs
        proj_pixel_rgb   : in std_logic_vector(11 downto 0);
        proj_pixel_valid : in std_logic; -- active high when player has shot

        color_out        : out std_logic_vector(11 downto 0)

    );
end entity;

architecture rtl of vga_display is
    
    -- Convert scanline coordinates to integers
    signal x_pos : integer range 0 to 2047; -- TODO Reduce size or convert to bits for arithmetic operations to be feasible.
    signal y_pos : integer range 0 to 2047;

    type ram_read_state_t is (IDLE, READING, CACHE_IS_VALID, BUFFER_SWAP, READY_TO_SWAP);
    signal ram_state      : ram_read_state_t;
    signal next_ram_state : ram_read_state_t;
    
    signal ram_read_idx : unsigned(5 downto 0);

    type board_cache_t is array (0 to 31) of std_logic_vector(31 downto 0);
    signal cache_valid : std_logic;
    signal ball_cache_A : board_cache_t;
    signal ball_cache_B : board_cache_t;

    signal display_buffer : std_logic := '0';  -- 0 = Display A, 1 = Display B
    signal update_buffer  : std_logic := '1';  -- Opposite of display_buffer

    signal in_vblank      : std_logic;
    signal raw_vblank : std_logic;

begin

    x_pos <= to_integer(unsigned(scanline_x));
    y_pos <= to_integer(unsigned(scanline_y));

    -- ? we use vertical blanking because thats where we have the most time to update the board until the next frame arrives
    raw_vblank <= '1' when (y_pos = 479) and (x_pos = 639) else '0'; 

    blank_reg: process (reset_n, clk)
    begin
        if reset_n = '0' then
            in_vblank <= '0';

        elsif rising_edge(clk) then
            -- in_vblank becomes high 1 clock later (during the blank period)
            if (raw_vblank = '1') then
                in_vblank <= '1';
            else
                in_vblank <= '0';
            end if;
        end if;
    end process;

    ram_state_transition: process(ram_state, ram_is_ready, ram_read_idx, in_vblank)
    begin
        next_ram_state <= ram_state;

        case ram_state is

            when IDLE => 
                if ram_is_ready = '1' then
                    next_ram_state <= READING;
                end if;
                
            when READING =>                 
                if ram_read_idx = 32 then
                    next_ram_state <= READY_TO_SWAP;
                end if;

            when READY_TO_SWAP => 
                if in_vblank = '1' then
                    next_ram_state <= BUFFER_SWAP;
                end if;

            when BUFFER_SWAP => 
                next_ram_state <= CACHE_IS_VALID;

                -- I have used two buffers to make sure that the screen doesn't flicker when I am changing the cache 
                -- During the cache change, the cache is invalid so I added another cache so they swap to each other when the other one is invalid.
                -- to ensure that during the swap there is no flickering i swap it at when vertical blanking is active high. 


            when CACHE_IS_VALID => 
                if ram_is_ready = '1' then 
                    next_ram_state <= READING;
                end if;

                -- The reason i have done this approach by transiting to READING state directly
                --  is that i want to save the time of when the ram is busy updating itself and
                --  when it comes active high again i start reading from it.

                -- This used to be if board_changed = '1' which made me wait for ram to finish
                --  writing then to start writing my cache and i would waste 32 cycles here waiting for ram to
                --  finish writing which wasn't nessecary because we already have cache.

                -- I also could have elinimated this state and used IDLE instead but i want to seperate the starting state.

            when others => 
                next_ram_state <= IDLE;

        end case;
    end process;

    ram_clk_proc: process(clk, reset_n)
    begin
        if reset_n = '0' then
            ram_read_en <= '0';
            ram_read_addr <= (others => '0');
            ram_read_idx <= (others => '0');
            cache_valid <= '0';
            display_buffer <= '0';  -- Display A
            update_buffer <= '1';   -- Update B
            ball_cache_A <= (others => (others => '0'));
            ball_cache_B <= (others => (others => '0'));
            ram_state <= IDLE;

        elsif rising_edge(clk) then

            ram_state <= next_ram_state;

            case next_ram_state is
            
                when IDLE =>
                    ram_read_en <= '1';
                    ram_read_addr <= (others => '0');
                    ram_read_idx <= (others => '0');
                    cache_valid <= '0';
                    display_buffer <= '0';  -- Display A
                    update_buffer <= '1';   -- Update B
                    ball_cache_A <= (others => (others => '0'));
                    ball_cache_B <= (others => (others => '0'));

                when READING =>
                    ram_read_en <= '1';
                    ram_read_addr <= std_logic_vector(ram_read_idx(4 downto 0));
                    
                    if update_buffer = '0' then
                        ball_cache_A(to_integer(ram_read_idx)) <= ram_read_data;
                    else
                        ball_cache_B(to_integer(ram_read_idx)) <= ram_read_data;
                    end if;
                    
                    if ram_read_idx < 32 then
                        ram_read_idx <= ram_read_idx + 1;
                    end if;
                    
                when READY_TO_SWAP =>
                    ram_read_en <= '0';
                    ram_read_addr <= (others => '0');
                    ram_read_idx <= (others => '0');
                    -- we wait here until in_vblank = '1'
                
                when BUFFER_SWAP =>
                    ram_read_en <= '0';
                    ram_read_addr <= (others => '0');
                    ram_read_idx <= (others => '0');

                    -- Atomic swap during vertical blanking
                    display_buffer <= update_buffer;
                    update_buffer <= display_buffer;
                    cache_valid <= '1';

                when CACHE_IS_VALID => 
                    ram_read_en <= '0';
                    ram_read_addr <= (others => '0');
                    ram_read_idx <= (others => '0');
                    cache_valid <= '1';

                when others => 
                    ram_read_en <= '0';
                    ram_read_addr <= (others => '0');
                    ram_read_idx <= (others => '0');
                    cache_valid <= '0';
                    display_buffer <= '0';  -- Display A
                    update_buffer <= '1';   -- Update B
                    ball_cache_A <= (others => (others => '0'));
                    ball_cache_B <= (others => (others => '0'));

            end case;
        end if;
    end process;

    render_process: process(x_pos, y_pos, game_state, player_color, player_state, degree, cache_valid, display_buffer, ball_cache_A, ball_cache_B, board_array, proj_pixel_valid, proj_pixel_rgb)
    variable temp_color : std_logic_vector(11 downto 0);
    variable v_color_out : std_logic_vector(11 downto 0);
    variable ball_data : std_logic_vector(31 downto 0);
    variable color_int : integer;
    variable screen_x, screen_y: integer;
    variable active_cache : board_cache_t;
    variable screen_x1, screen_y1, screen_x2, screen_y2 : integer;
    variable dx, dy, dist_sq : integer;

    begin
        v_color_out := COLOR_BLACK;
        temp_color := COLOR_BLACK;
        color_int := 0;
        screen_x := 0;
        screen_y := 0;
        screen_x1 := 0;
        screen_y1 := 0;
        screen_x2 := 0;
        screen_y2 := 0;
        ball_data := (others => '0');
        dx := 0;
        dy := 0;
        dist_sq := 0;

        if display_buffer = '0' then
            active_cache := ball_cache_A;
        else
            active_cache := ball_cache_B;
        end if;

        case game_state is
            when Init =>
                v_color_out := "000000000010";  -- Very dark blue

                -- Gradient background (top to bottom)
                if y_pos < 160 then
                    v_color_out := COLOR_DARK_BLUE;
                elsif y_pos < 320 then
                    v_color_out := "000000010100";  -- Dark blue to darker
                else
                    v_color_out := "000000000010";  -- Very dark blue
                end if;
                
                -- Decorative border
                if (x_pos < 5 or x_pos >= 635) or (y_pos < 5 or y_pos >= 475) then
                    v_color_out := COLOR_CYAN;
                end if;
                
                -- Title box with gradient (wider to fit full text)
                if is_in_title_box(x_pos, y_pos) then
                    -- Title background gradient
                    if x_pos < 200 then
                        v_color_out := "001000010001";
                    elsif x_pos < 320 then
                        v_color_out := "001000100010";
                    elsif x_pos < 440 then
                        v_color_out := "010000100010";
                    else
                        v_color_out := "001000010001";
                    end if;
                    
                    -- Border
                    if (x_pos < 73 or x_pos >= 567) or (y_pos < 83 or y_pos >= 127) then
                        v_color_out := COLOR_WHITE;
                    end if;
                end if;
                
                -- Subtitle box (wider to fit full names)
                if is_in_subtitle_box(x_pos, y_pos) then
                    if (x_pos < 93 or x_pos >= 547) or (y_pos < 153 or y_pos >= 177) then
                        v_color_out := COLOR_GRAY;
                    end if;
                end if;
                
                -- Instruction box with pulsing effect
                if is_in_instruction_box(x_pos, y_pos) then
                    -- Background
                    v_color_out := "010000100001";
                    
                    -- Border
                    if (x_pos < 83 or x_pos >= 557) or (y_pos < 353 or y_pos >= 397) then
                        v_color_out := COLOR_YELLOW;
                    end if;
                end if;
                
                -- Render text functions (These return colors)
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
                
                -- Decorative butterflies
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
            
            when Game =>
                -- Dark green background for entire screen
                v_color_out := COLOR_DARK_GREEN;
                
                -- Draw board area background (slightly lighter)
                if (x_pos >= BOARD_ORIGIN_X and x_pos < BOARD_ORIGIN_X + BOARD_RENDER_WIDTH) and
                   (y_pos >= BOARD_ORIGIN_Y and y_pos < BOARD_ORIGIN_Y + BOARD_RENDER_HEIGHT) then
                    v_color_out := "000010100000"; -- Slightly lighter green for board area
                end if;
                
                -- Draw cannon area background
                if y_pos >= BOARD_AREA_HEIGHT + MARGIN_TOP then
                    v_color_out := "000001000000"; -- Darker green for cannon area
                end if;

                -- Draw the spiral path lines connecting the balls
                -- Path lines should be drawn FIRST, so balls appear on top
                -- for i in 0 to MAX_PATH_LENGTH-2 loop
                --     exit when board_array(i).x = PATH_INVALID or board_array(i).y = PATH_INVALID;
                --     exit when board_array(i+1).x = PATH_INVALID or board_array(i+1).y = PATH_INVALID;
                    
                --     -- Lookup screen coordinates
                --     screen_x1 := SCREEN_X_ROM(board_array(i).x, board_array(i).y);
                --     screen_y1 := SCREEN_Y_ROM(board_array(i).x, board_array(i).y);
                --     screen_x2 := SCREEN_X_ROM(board_array(i+1).x, board_array(i+1).y);
                --     screen_y2 := SCREEN_Y_ROM(board_array(i+1).x, board_array(i+1).y);
                    
                --     if is_on_path_line(x_pos, y_pos, screen_x1, screen_y1, screen_x2, screen_y2) then
                --         v_color_out := COLOR_PATH_LINE;
                --         exit;
                --     end if;
                -- end loop;
        
                -- Ball rendering from display buffer
                if cache_valid = '1' then
                    for i in 0 to MAX_PATH_LENGTH - 1 loop
                        ball_data := active_cache(i);  -- Read from stable display buffer
                        
                        -- [31:22] = screen_x (10 bits)
                        -- [21:12] = screen_y (10 bits)
                        -- [11:9] = color (3 bits)
                        -- [8:1]   = unused
                        -- [0]     = valid (1 bit)

                        -- Unpack
                        color_int := to_integer(unsigned(ball_data(11 downto 9)));
                        screen_y  := to_integer(unsigned(ball_data(21 downto 12)));
                        screen_x  := to_integer(unsigned(ball_data(31 downto 22)));
                        
                        -- Render
                        if ball_data(0) = '1' and color_int /= 7 then -- ball_data(0) is the valid bit
                            dx := x_pos - screen_x;
                            dy := y_pos - screen_y;
                            
                            if abs_int(dx) <= BALL_RADIUS and abs_int(dy) <= BALL_RADIUS then
                                dist_sq := dx*dx + dy*dy;
                                if dist_sq <= (BALL_RADIUS * BALL_RADIUS) then
                                    v_color_out := int_to_color(color_int);
                                    exit;
                                end if;
                            end if;
                        end if;
                    end loop;
                end if;

                -- Draw the cannon at the bottom center
                temp_color := render_cannon(x_pos, y_pos, degree);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                -- Draw board border 
                if ((x_pos >= BOARD_ORIGIN_X - 2 and x_pos < BOARD_ORIGIN_X + 2) or 
                    (x_pos >= BOARD_ORIGIN_X + BOARD_RENDER_WIDTH - 2 and x_pos < BOARD_ORIGIN_X + BOARD_RENDER_WIDTH + 2)) and
                   (y_pos >= BOARD_ORIGIN_Y and y_pos < BOARD_ORIGIN_Y + BOARD_RENDER_HEIGHT) then
                    v_color_out := COLOR_GRAY;
                end if;
                
                if (y_pos >= BOARD_ORIGIN_Y - 2 and y_pos < BOARD_ORIGIN_Y + 2) and
                   (x_pos >= BOARD_ORIGIN_X and x_pos < BOARD_ORIGIN_X + BOARD_RENDER_WIDTH) then
                    v_color_out := COLOR_GRAY;
                end if;

                if player_state = Ready then
                    -- Draw player's next ball indicator (small square to the right of cannon)
                    if (x_pos >= 320 + 40 and x_pos < 320 + 60) and
                    (y_pos >= 450 - 10 and y_pos < 450 + 10) then
                        -- Border
                        if (x_pos < 320 + 42 or x_pos >= 320 + 58) or 
                        (y_pos < 450 - 8 or y_pos >= 450 + 8) then
                            v_color_out := COLOR_WHITE;
                        else
                            v_color_out := color_to_rgb(player_color);
                        end if;
                    end if;
                end if;

                -- Draw the projectile ball
                if proj_pixel_valid = '1' then
                    v_color_out := proj_pixel_rgb;
                end if;

            when WIN =>
                v_color_out := "000000000010";  -- Very dark blue

                -- Gradient background
                if y_pos < 120 then
                    v_color_out := "111111110000";
                elsif y_pos < 240 then
                    v_color_out := "101111100000";
                elsif y_pos < 360 then
                    v_color_out := "011011110000";
                else
                    v_color_out := "000011110000";
                end if;
                
                -- Confetti
                if ((x_pos mod 50) < 5 and (y_pos mod 60) < 5) then
                    v_color_out := COLOR_MAGENTA;
                elsif ((x_pos mod 70) < 5 and (y_pos mod 45) < 5) then
                    v_color_out := COLOR_CYAN;
                elsif ((x_pos mod 90) < 5 and (y_pos mod 55) < 5) then
                    v_color_out := COLOR_PINK;
                end if;
                
                -- Main box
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
                
                temp_color := render_star(x_pos, y_pos, 100, 180, 12);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                temp_color := render_star(x_pos, y_pos, 520, 180, 12);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                temp_color := render_star(x_pos, y_pos, 80, 280, 10);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
                temp_color := render_star(x_pos, y_pos, 540, 280, 10);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
            when LOSE =>
                v_color_out := "000000000010";  -- Very dark blue

                -- Dark red gradient background
                if y_pos < 160 then
                    v_color_out := "100000000000";
                elsif y_pos < 320 then
                    v_color_out := "011000000000";
                else
                    v_color_out := "010000000000";
                end if;
                
                -- Main box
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
                
                temp_color := render_sad_face(x_pos, y_pos, 490, 250);
                if temp_color /= COLOR_BLACK then
                    v_color_out := temp_color;
                end if;
                
            when others =>
                v_color_out := COLOR_BLACK;
        end case;
        
        color_out <= v_color_out;
    
    end process;

end architecture;