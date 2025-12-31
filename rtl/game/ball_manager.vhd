library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.board_pkg.all;

entity ball_manager is
    generic (
        SPAWN_RATE_MS   : integer := 2000  -- Spawn new ball every 2000ms (also shifts existing balls)
    );
    port (
        clk              : in  std_logic;
        reset            : in  std_logic;
        enable           : in  std_logic;  -- Active during GAME state
        
        -- Clock frequency for timing (e.g., 50 MHz)
        clk_freq_hz      : in  integer;
        
        -- Player shooter interface (separate from auto-spawn)
        shoot_valid      : in  std_logic;  -- Pulse when player shoots
        shoot_x          : in  integer range 0 to BOARD_WIDTH-1;
        shoot_y          : in  integer range 0 to BOARD_HEIGHT-1;
        shoot_color      : in  color_t;
        
        -- Ball state outputs
        ball_present     : out ball_array_t;       -- Which positions have balls
        ball_colors      : out ball_color_array_t; -- Color of each ball
        
        -- Game status
        end_reached      : out std_logic;  -- Ball reached position (3,3) - LOSS condition
        all_cleared      : out std_logic;  -- All balls removed - WIN condition
        
        -- Score interface
        match_detected   : out std_logic;  -- Pulse when match found
        match_count      : out integer range 0 to MAX_PATH_LENGTH  -- Number of balls in match
    );
end entity ball_manager;

architecture rtl of ball_manager is
    
    -- Internal ball state
    signal balls         : ball_array_t;
    signal colors        : ball_color_array_t;
    
    -- Spawn timer (creates new ball at start position AND shifts existing balls)
    signal spawn_counter   : integer;
    signal spawn_trigger   : std_logic;
    signal spawn_color     : color_t;  -- Random color for spawned ball
    
    -- State machine for ball operations
    type ball_op_state_t is (IDLE, SPAWNING_AND_SHIFTING, PLAYER_INSERTING, CHECKING_MATCH, REMOVING);
    signal state : ball_op_state_t;
    
    -- Match detection
    signal match_found      : std_logic;
    signal match_start_idx  : integer range 0 to MAX_PATH_LENGTH-1;
    signal match_length     : integer range 0 to MAX_PATH_LENGTH;
    
    -- Insert position tracking (for player shots)
    signal insert_index     : integer range 0 to MAX_PATH_LENGTH-1;
    signal insert_color_reg : color_t;
    
    -- Win/Loss detection
    signal no_balls_present : std_logic;
    signal end_position_filled : std_logic;
    
    -- Simple LFSR for random color generation
    signal lfsr : std_logic_vector(7 downto 0) := "10101010";
    
begin

    -- Output assignments
    ball_present <= balls;
    ball_colors  <= colors;
    
    -- Win condition: no balls on the board
    process(balls)
        variable any_ball : std_logic;
    begin
        any_ball := '0';
        for i in 0 to MAX_PATH_LENGTH-1 loop
            if balls(i) = '1' then
                any_ball := '1';
            end if;
        end loop;
        no_balls_present <= not any_ball;
    end process;
    
    all_cleared <= no_balls_present when enable = '1' else '0';
    
    -- Loss condition: ball at end position (3,3) which is index MAX_PATH_LENGTH-1
    end_position_filled <= balls(MAX_PATH_LENGTH-1);
    end_reached <= end_position_filled when enable = '1' else '0';
    
    
    -- Simple LFSR for random color generation
    process(clk, reset)
    begin
        if reset = '1' then
            lfsr <= "10101010";
        elsif rising_edge(clk) then
            if enable = '1' then
                -- 8-bit LFSR with taps at positions 8, 6, 5, 4
                lfsr <= lfsr(6 downto 0) & (lfsr(7) xor lfsr(5) xor lfsr(4) xor lfsr(3));
            end if;
        end if;
    end process;
    
    -- Convert LFSR to color (0-4 maps to 5 colors)
    process(lfsr)
        variable color_val : integer;
    begin
        color_val := to_integer(unsigned(lfsr(4 downto 0))) mod 5;
        case color_val is
            when 0 => spawn_color <= RED;
            when 1 => spawn_color <= BLUE;
            when 2 => spawn_color <= GREEN;
            when 3 => spawn_color <= YELLOW;
            when others => spawn_color <= PURPLE;
        end case;
    end process;
    
    
    -- Spawn timer: triggers new ball creation AND shift of existing balls
    process(clk, reset)
        variable cycles_per_spawn : integer;
    begin
        if reset = '1' then
            spawn_counter <= 0;
            spawn_trigger <= '0';
        elsif rising_edge(clk) then
            spawn_trigger <= '0';
            
            if enable = '1' then
                -- Avoid overflow: divide first, then multiply
                cycles_per_spawn := (clk_freq_hz / 1000) * SPAWN_RATE_MS;
                
                if spawn_counter >= cycles_per_spawn - 1 then
                    spawn_counter <= 0;
                    spawn_trigger <= '1';
                else
                    spawn_counter <= spawn_counter + 1;
                end if;
            else
                spawn_counter <= 0;
            end if;
        end if;
    end process;
    
    
    -- Main ball management state machine
    process(clk, reset)
        variable temp_balls  : ball_array_t;
        variable temp_colors : ball_color_array_t;
        variable count       : integer;
        variable current_color : color_t;
    begin
        if reset = '1' then
            balls <= (others => '0');
            colors <= (others => RED);
            state <= IDLE;
            match_found <= '0';
            match_start_idx <= 0;
            match_length <= 0;
            match_detected <= '0';
            match_count <= 0;
            insert_index <= 0;
            insert_color_reg <= RED;
            
        elsif rising_edge(clk) then
            match_detected <= '0';  -- Default: pulse signal
            
            if enable = '0' then
                -- Reset when not in GAME state
                balls <= (others => '0');
                colors <= (others => RED);
                state <= IDLE;
                
            else
                case state is
                    
                    when IDLE =>
                        -- Priority 1: Check for player shoot command
                        if shoot_valid = '1' then
                            insert_index <= get_path_index(shoot_x, shoot_y);
                            insert_color_reg <= shoot_color;
                            
                            if is_on_path(shoot_x, shoot_y) then
                                state <= PLAYER_INSERTING;
                            end if;
                        
                        -- Priority 2: Check for spawn trigger (shift + add new ball)
                        elsif spawn_trigger = '1' then
                            -- Only spawn if the entry point (position 0) is free
                            if balls(0) = '0' then
                                state <= SPAWNING_AND_SHIFTING;
                            end if;
                        end if;
                    
                    
                    when SPAWNING_AND_SHIFTING =>
                        -- Shift all balls forward by one position (like a shift register)
                        temp_balls := (others => '0');
                        temp_colors := colors;
                        
                        -- Perform shift: i-1 moves to i
                        for i in MAX_PATH_LENGTH-1 downto 1 loop
                            if balls(i-1) = '1' then
                                temp_balls(i) := '1';
                                temp_colors(i) := colors(i-1);
                            end if;
                        end loop;
                        
                        -- Add new ball at position 0 (serial input)
                        temp_balls(0) := '1';
                        temp_colors(0) := spawn_color;
                        
                        balls <= temp_balls;
                        colors <= temp_colors;
                        
                        state <= CHECKING_MATCH; -- Check for matches after spawning
                    
                    
                    when PLAYER_INSERTING =>
                        -- Insert player's shot ball at collision position
                        balls(insert_index) <= '1';
                        colors(insert_index) <= insert_color_reg;
                        state <= CHECKING_MATCH;
                    
                    
                    when CHECKING_MATCH =>
                        -- Detect matches around insertion point
                        temp_balls := balls;
                        temp_colors := colors;
                        
                        match_found <= '0';
                        match_length <= 0;
                        
                        -- Search for consecutive same-colored balls along the path
                        for start_pos in 0 to MAX_PATH_LENGTH-1 loop
                            if temp_balls(start_pos) = '1' then
                                current_color := temp_colors(start_pos);
                                count := 1;
                                
                                -- Check forward for consecutive colors
                                for offset in 1 to MAX_PATH_LENGTH-1-start_pos loop
                                    if temp_balls(start_pos + offset) = '1' and 
                                       temp_colors(start_pos + offset) = current_color then
                                        count := count + 1;
                                    else
                                        exit;
                                    end if;
                                end loop;
                                
                                -- Check if this match includes the inserted ball and is >=3
                                if count >= 3 and 
                                   insert_index >= start_pos and 
                                   insert_index < start_pos + count then
                                    match_found <= '1';
                                    match_start_idx <= start_pos;
                                    match_length <= count;
                                    exit;
                                end if;
                            end if;
                        end loop;
                        
                        if match_found = '1' then
                            state <= REMOVING;
                        else
                            state <= IDLE;
                        end if;
                    
                    
                    when REMOVING =>
                        -- Remove matched balls
                        temp_balls := balls;
                        
                        for i in 0 to match_length-1 loop
                            if match_start_idx + i < MAX_PATH_LENGTH then
                                temp_balls(match_start_idx + i) := '0';
                            end if;
                        end loop;
                        
                        balls <= temp_balls;
                        
                        -- Output score information
                        match_detected <= '1';
                        match_count <= match_length;
                        
                        state <= IDLE;
                    
                end case;
            end if;
        end if;
    end process;

end architecture rtl;