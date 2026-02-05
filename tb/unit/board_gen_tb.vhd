library ieee;
use ieee.std_logic_textio.all;
use ieee.std_logic_1164.all;
use work.game_types_pkg.all;
use work.graphics_pkg.all;
use ieee.numeric_std.all;
use work.board_pkg.all;
use work.lfsr_pkg.all;
use std.textio.all;
use std.env.all;

entity board_gen_tb is
end entity board_gen_tb;

architecture sim of board_gen_tb is
    
    -- Clock and reset
    signal clk : std_logic := '0';
    signal reset_n : std_logic := '1';
    constant CLK_PERIOD : time := 20 ns; -- 50MHz

    -- LFSR generator signals
    signal lfsr_enable : std_logic := '1';
    signal lfsr_out : std_logic_vector(31 downto 0) := (others => '0');
    signal lfsr_valid : std_logic := '0';

    -- Board generator signals
    signal random_mode      : std_logic := '0';
    signal board_array      : spiral_path_t := (others => (x => 0, y => 0, ball => (color => NO_BALL)));
    signal start_generation : std_logic := '0';
    signal board_is_valid   : std_logic := '0';
    signal lose_condition      : std_logic;
    signal last_position       : integer range 2 to 31;

    -- Main Game FSM signals
    signal start_game          : std_logic;
    signal turn_left           : std_logic; 
    signal turn_right          : std_logic;
    signal shoot_p             : std_logic;
    signal game_state          : game_state_t;
    signal degree              : integer range -90 to 90;
    signal score               : integer range 0 to 99;
    signal time_sec            : integer range 0 to 99;
    signal timer_1sec : std_logic;

    signal balls_removed       : integer range 0 to 99;

    -- Helper Procedures
    procedure print_visual_board is
        variable l : line;
        variable path_at_pos : integer;
        variable PATH_LOOKUP : path_lookup_t;
        variable grid : string(1 to BOARD_WIDTH);
    begin
        PATH_LOOKUP := generate_path_lookup(board_array);

        -- Visual Representation
        write(l, string'("Visual Grid Representation"));
        writeline(output, l);
        write(l, string'("Legend: S=Start, C=Center, *=Path, .=Empty"));
        writeline(output, l);
        writeline(output, l);
        
        for row in 0 to BOARD_HEIGHT-1 loop
            for col in 0 to BOARD_WIDTH-1 loop
                path_at_pos := PATH_LOOKUP(row, col);
                
                if path_at_pos = PATH_INVALID then
                    grid(col+1) := '.';
                elsif path_at_pos = 0 then
                    grid(col+1) := 'S';  -- Start
                elsif path_at_pos = last_position then
                    grid(col+1) := 'C';  -- Center
                else
                    grid(col+1) := '*';  -- Path
                end if;
            end loop;
            write(l, grid);
            writeline(output, l);
        end loop;
        writeline(output, l);
    end procedure;

    procedure print_path_coords is
        variable l : line;
    begin
        write(l, string'("All Path Coordinates"));
        writeline(output, l);
        write(l, string'("Index | (X, Y)"));
        writeline(output, l);
        write(l, string'("------|-------"));
        writeline(output, l);
        
        for i in 0 to MAX_PATH_LENGTH-1 loop

            write(l, i);
            if i < 10 then
                write(l, string'("     | ("));
            elsif i < 100 then
                write(l, string'("    | ("));
            else
                write(l, string'("   | ("));
            end if;
            write(l, board_array(i).x);
            write(l, string'(", "));
            write(l, board_array(i).y);
            write(l, string'(")"));
            writeline(output, l);
        end loop;
        writeline(output, l);
    end procedure;

    procedure print_screen_coords is
        variable l : line;
    begin
        write(l, string'("All Path Screen Coordinates"));
        writeline(output, l);
        write(l, string'("Index | (screenX, screenY)"));
        writeline(output, l);
        write(l, string'("------|-------"));
        writeline(output, l);

        for i in 0 to MAX_PATH_LENGTH-1 loop

            write(l, i);
            if i < 10 then
                write(l, string'("     | ("));
            elsif i < 100 then
                write(l, string'("    | ("));
            else
                write(l, string'("   | ("));
            end if;
            write(l, board_to_screen_x(board_array(i).x));
            write(l, string'(", "));
            write(l, board_to_screen_y(board_array(i).y));
            write(l, string'(")"));
            writeline(output, l);
        end loop;
        writeline(output, l);

    end procedure;


    -- Component declarations
    component lfsr_generator is
        generic (
            SEED : std_logic_vector(31 downto 0) := LFSR_DEFAULT_SEED
        );
        port (
            clk              : in  std_logic;
            reset_n          : in  std_logic;
            enable           : in  std_logic;
            seed_load        : in  std_logic;
            seed_in          : in  std_logic_vector(31 downto 0);
            rand_out         : out std_logic_vector(31 downto 0);
            rand_valid       : out std_logic
        );
    end component;
    
    component board_gen is
        port (
            clk              : in std_logic;
            reset_n          : in std_logic;
            start_generation : in std_logic;
            random_mode      : in std_logic;  -- '1' for random, '0' for deterministic
            lfsr_state       : in std_logic_vector(31 downto 0);
            game_state       : in game_state_t;
            board_array      : out spiral_path_t;
            board_is_valid   : out std_logic;
            last_position    : out integer range 2 to 31

        );
    end component;
    
    component game_fsm is
        port (
            clk              : in  std_logic;
            reset_n          : in  std_logic;
            game_state       : out game_state_t;
            score            : out integer range 0 to 99; 
            time_sec         : out integer range 0 to 99;
            lose_condition   : in std_logic;
            board_is_valid   : in std_logic;
            balls_removed    : in integer range 0 to 99;
            timer_1sec       : in std_logic

        );
    
    end component;

begin

    -- Main Game FSM instantiation
    uut_game_fsm: game_fsm
    port map (
        clk                 => clk,
        reset_n             => reset_n,
        game_state          => game_state,
        score               => score,
        time_sec            => time_sec,
        lose_condition      => lose_condition,
        board_is_valid      => board_is_valid,
        balls_removed       => balls_removed,
        timer_1sec          => timer_1sec

    );

    -- LFSR generator instantiation
    uut_lfsr: lfsr_generator
        port map (
            clk        => clk,
            reset_n    => reset_n,
            enable     => lfsr_enable,
            seed_load  => '0',
            seed_in    => x"12345678",
            rand_out   => lfsr_out,
            rand_valid => lfsr_valid
        );
    
    -- Board generator instantiation
    uut_gen: board_gen
        port map (
            clk              =>  clk,
            reset_n          => reset_n,
            start_generation => start_generation,
            lfsr_state       => lfsr_out,
            random_mode      => random_mode,
            board_array      => board_array,
            board_is_valid   => board_is_valid,
            game_state       => game_state,
            last_position    => last_position

        );

    -- Clock 
    clk_process: process
    begin
        clk <= '0';
        wait for CLK_PERIOD/2;
        clk <= '1';
        wait for CLK_PERIOD/2;
    end process;


    -- Stimulus process
    stim_proc: process
        variable PATH_LOOKUP : path_lookup_t;
        variable l : line;
        variable grid : string(1 to BOARD_WIDTH);
        variable path_at_pos : integer;
    begin


        -- Reset
        reset_n <= '1';
        lfsr_enable <= '1';
        wait for CLK_PERIOD * 1;
        reset_n <= '0';
        wait for CLK_PERIOD * 1;
        reset_n <= '1';

        -- Test 1: Generate normal spiral
        report "========================================";
        report "Test 1: Generating normal spiral...";
        report "========================================";
        random_mode <= '0';
        start_generation <= '1';
        -- wait for 1 ns;        
        -- start_generation <= '0';

        wait until board_is_valid = '1';

        start_generation <= '0';
        -- Wait for generation to complete
        
        PATH_LOOKUP := generate_path_lookup(board_array);
        
        report "Spiral generated with length: " & integer'image(last_position + 1);
        report "First position: (" & integer'image(board_array(0).x) & 
                              ", " & integer'image(board_array(0).y) &
        ")";
        report "Last position: (" & integer'image(board_array(last_position).x) & 
               ", " & integer'image(board_array(last_position).y) & ")";
                
        -- Visual Representation
        print_visual_board;
        print_path_coords;
        print_screen_coords;
       
        wait for CLK_PERIOD * 2;

        reset_n <= '0';
        wait for CLK_PERIOD;
        reset_n <= '1';

        -- Test 2: Generate random spiral
        report "========================================";
        report "Test 2: Generating random spiral...";
        report "========================================";

        report "LFSR output: " & to_hstring(lfsr_out); -- should be ACEBAD01. 
        random_mode <= '1';

        wait for CLK_PERIOD * 3;
        start_generation <= '1';
        
        wait until board_is_valid;

        start_generation <= '0';

        PATH_LOOKUP := generate_path_lookup(board_array);

        report "Random spiral generated with length: " & integer'image(last_position + 1);
        report "(Should be shorter than deterministic due to random gaps)";
        report "First position: (" & integer'image(board_array(0).x) & 
                              ", " & integer'image(board_array(0).y) &
        ")";
        report "Last position: (" & integer'image(board_array(last_position).x) & 
               ", " & integer'image(board_array(last_position).y) & ")";
                
        -- Visual Representation
        print_visual_board;
        print_path_coords;       
        print_screen_coords;

        -- Test 3: Generate random spiral
        report "========================================";
        report "Test 3: Generating random spiral...";
        report "========================================";

        reset_n <= '0';
        wait for CLK_PERIOD * 1;
        reset_n <= '1';

        wait for CLK_PERIOD * 10;

        report "LFSR output: " & to_hstring(lfsr_out); 
        
        start_generation <= '1';
        
        wait until board_is_valid = '1';
        start_generation <= '0';

        PATH_LOOKUP := generate_path_lookup(board_array);

        report "Random spiral generated with length: " & integer'image(last_position + 1);
        report "(Should be shorter than deterministic due to random gaps)";
        report "First position: (" & integer'image(board_array(0).x) &
                              ", " & integer'image(board_array(0).y) &
        ")";
        report "Last position: (" & integer'image(board_array(last_position).x) &
               ", " & integer'image(board_array(last_position).y) & ")";
                
        -- Visual Representation
        print_visual_board;
        print_path_coords; 
        print_screen_coords;      

        wait for CLK_PERIOD * 4;
        std.env.finish;
        
    end process;
    
end architecture sim;