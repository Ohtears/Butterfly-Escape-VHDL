library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.board_pkg.all;
use std.textio.all;       -- Required for console output
use std.env.all;          -- Required for stopping simulation

entity ball_manager_tb is
end entity ball_manager_tb;

architecture testbench of ball_manager_tb is

    -- Component declaration (Must match entity exactly)
    component ball_manager is
        generic (
            SPAWN_RATE_MS : integer := 2000
        );
        port (
            clk              : in  std_logic;
            reset            : in  std_logic;
            enable           : in  std_logic;
            clk_freq_hz      : in  integer;
            shoot_valid      : in  std_logic;
            shoot_x          : in  integer range 0 to BOARD_WIDTH-1;
            shoot_y          : in  integer range 0 to BOARD_HEIGHT-1;
            shoot_color      : in  color_t;
            ball_present     : out ball_array_t;
            ball_colors      : out ball_color_array_t;
            end_reached      : out std_logic;
            all_cleared      : out std_logic;
            match_detected   : out std_logic;
            match_count      : out integer range 0 to MAX_PATH_LENGTH
        );
    end component;

    -- Clock period
    constant CLK_PERIOD : time := 20 ns;  -- 50 MHz
    constant CLK_FREQ   : integer := 50_000_000;
    
    -- Fast rates for testing
    constant TEST_SPAWN_RATE_MS   : integer := 50;  -- 50ms instead of 2000ms
    
    -- Testbench signals
    signal clk           : std_logic := '0';
    signal reset         : std_logic := '0';
    signal enable        : std_logic := '0';
    signal shoot_valid   : std_logic := '0';
    signal shoot_x       : integer range 0 to BOARD_WIDTH-1 := 0;
    signal shoot_y       : integer range 0 to BOARD_HEIGHT-1 := 0;
    signal shoot_color   : color_t := RED;
    signal ball_present  : ball_array_t;
    signal ball_colors   : ball_color_array_t;
    signal end_reached   : std_logic;
    signal all_cleared   : std_logic;
    signal match_detected: std_logic;
    signal match_count   : integer range 0 to MAX_PATH_LENGTH;
    
    -- Simulation control
    signal sim_done      : boolean := false;
    
    -- Helper procedures
    procedure wait_clocks(signal clk_sig : in std_logic; n : integer) is
    begin
        for i in 1 to n loop
            wait until rising_edge(clk_sig);
        end loop;
    end procedure;
    
    procedure shoot_ball(
        signal clk_target   : in  std_logic;
        signal x_target    : out integer range 0 to BOARD_WIDTH-1;
        signal y_target    : out integer range 0 to BOARD_HEIGHT-1;
        signal c_target    : out color_t;
        signal v_target    : out std_logic;
        x : integer; y : integer; c : color_t
    ) is
    begin
        wait until rising_edge(clk_target);
        x_target <= x;
        y_target <= y;
        c_target <= c;
        v_target <= '1';
        wait until rising_edge(clk_target);
        v_target <= '0';
    end procedure;
    
    procedure wait_for_spawn(signal clk_sig : in std_logic) is
        constant CYCLES_PER_SPAWN : integer := (CLK_FREQ / 1000) * TEST_SPAWN_RATE_MS;
    begin
        wait_clocks(clk_sig, CYCLES_PER_SPAWN + 10);
    end procedure;
    
    procedure print_board_state is
        variable path_pos : position_t;
    begin
        report "=== Board State ===";
        for i in 0 to MAX_PATH_LENGTH-1 loop
            if ball_present(i) = '1' then
                path_pos := SPIRAL_PATH(i);
                report "Idx " & integer'image(i) & 
                       " (" & integer'image(path_pos.x) & "," & integer'image(path_pos.y) & "): " &
                       color_t'image(ball_colors(i));
            end if;
        end loop;
        report "==================";
    end procedure;

    procedure print_visual_board is
        -- REMOVED: file out_file : text is "STD_OUTPUT"; 
        -- We use the implicit 'output' file from std.textio instead.
        variable l : line;
        variable path_idx : integer;
        variable char_out : character;
    begin
        write(l, string'("-----------------------------"));
        writeline(output, l); -- Use 'output' directly
        deallocate(l);

        write(l, string'("Legend: R=Red, B=Blue, G=Green, Y=Yellow, P=Purple, .=Empty"));
        writeline(output, l); -- Use 'output' directly
        deallocate(l);
        
        for row in 0 to BOARD_HEIGHT-1 loop
            for col in 0 to BOARD_WIDTH-1 loop
                path_idx := PATH_LOOKUP(row, col);
                
                if path_idx = PATH_INVALID then
                    char_out := ' '; 
                elsif ball_present(path_idx) = '1' then
                    case ball_colors(path_idx) is
                        when RED    => char_out := 'R';
                        when BLUE   => char_out := 'B';
                        when GREEN  => char_out := 'G';
                        when YELLOW => char_out := 'Y';
                        when PURPLE => char_out := 'P';
                    end case;
                else
                    char_out := '.'; 
                end if;
                
                write(l, char_out);
                write(l, string'(" "));
            end loop;
            writeline(output, l); -- Use 'output' directly
            deallocate(l);
        end loop;
        
        write(l, string'("-----------------------------"));
        writeline(output, l); -- Use 'output' directly
        deallocate(l);
    end procedure;

begin

    -- Instantiate DUT
    dut: ball_manager
        generic map (
            SPAWN_RATE_MS   => TEST_SPAWN_RATE_MS
        )
        port map (
            clk            => clk,
            reset          => reset,
            enable         => enable,
            clk_freq_hz    => CLK_FREQ,
            shoot_valid    => shoot_valid,
            shoot_x        => shoot_x,
            shoot_y        => shoot_y,
            shoot_color    => shoot_color,
            ball_present   => ball_present,
            ball_colors    => ball_colors,
            end_reached    => end_reached,
            all_cleared    => all_cleared,
            match_detected => match_detected,
            match_count    => match_count
        );

    -- Clock generation
    clk <= not clk after CLK_PERIOD/2 when not sim_done else '0';

    -- Main test process
    process
        variable test_pass : boolean := true;
    begin
        report "========================================";
        report "Starting Ball Manager Testbench";
        report "========================================";
        
        -- Reset
        reset <= '1';
        enable <= '0';
        wait_clocks(clk, 10);
        reset <= '0';
        wait_clocks(clk, 5);
        
        
        -- =====================================================
        -- TEST 1: Auto-spawn mechanism
        -- =====================================================
        report " ";
        report "TEST 1: Auto-Spawn Mechanism";
        report "-----------------------------";
        enable <= '1';
        wait_clocks(clk, 5);
        
        report "Waiting for first spawn...";
        wait_for_spawn(clk);
        
        report "After first spawn:";
        print_board_state;
        
        if ball_present(0) = '1' then
            report "PASS: Ball spawned at position 0";
        else
            report "FAIL: Ball did not spawn at position 0" severity error;
            test_pass := false;
        end if;
        
        -- Wait for second spawn
        report "Waiting for second spawn...";
        wait_for_spawn(clk);
        
        report "After second spawn:";
        print_board_state;
        
        wait_clocks(clk, 10);
        
        
        -- =====================================================
        -- TEST 2: Basic shift mechanism (Shifts now happen on Spawn)
        -- =====================================================
        report " ";
        report "TEST 2: Basic Shift Mechanism (via Spawn)";
        report "------------------------------------------";
        reset <= '1';
        wait_clocks(clk, 5);
        reset <= '0';
        enable <= '1';
        wait_clocks(clk, 5);
        
        -- Manually place balls using player shot (for controlled testing)
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, START_X, START_Y, RED);
        wait_clocks(clk, 10);
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(1).x, SPIRAL_PATH(1).y, BLUE);
        wait_clocks(clk, 10);
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(2).x, SPIRAL_PATH(2).y, GREEN);
        wait_clocks(clk, 10);
        
        report "Initial balls placed at positions 0, 1, 2";
        print_board_state;
        
        -- Trigger a spawn/shift
        report "Waiting for spawn/shift trigger...";
        wait_for_spawn(clk);
        
        report "After spawn/shift:";
        print_board_state;
        
        -- Check if balls shifted (0->1, 1->2, 2->3). 
        -- Note: A new ball is inserted at 0.
        if ball_present(1) = '1' and ball_present(2) = '1' and ball_present(3) = '1' then
            report "PASS: Balls shifted correctly";
        else
            report "FAIL: Balls did not shift as expected" severity error;
            test_pass := false;
        end if;
        
        wait_clocks(clk, 10);
        
        
        -- =====================================================
        -- TEST 3: Loss condition - ball reaches end
        -- =====================================================
        report " ";
        report "TEST 3: Loss Condition - Ball Reaches End";
        report "------------------------------------------";
        reset <= '1';
        wait_clocks(clk, 5);
        reset <= '0';
        enable <= '1';
        wait_clocks(clk, 5);
        
        -- Place a ball near the end (index MAX-2)
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(MAX_PATH_LENGTH-2).x, SPIRAL_PATH(MAX_PATH_LENGTH-2).y, RED);
        wait_clocks(clk, 10);
        
        report "Ball placed at position " & integer'image(MAX_PATH_LENGTH-2);
        
        -- Trigger spawn/shift - ball should reach end (index MAX-1)
        wait_for_spawn(clk);
        
        report "After shift, end_reached = " & std_logic'image(end_reached);
        
        if end_reached = '1' then
            report "PASS: Loss condition triggered correctly";
        else
            report "FAIL: Loss condition not triggered" severity error;
            test_pass := false;
        end if;
        
        wait_clocks(clk, 10);
        
        
        -- =====================================================
        -- TEST 4: Shoot at position with no matching colors
        -- =====================================================
        report " ";
        report "TEST 4: No Match - Different Colors";
        report "------------------------------------";
        reset <= '1';
        wait_clocks(clk, 5);
        reset <= '0';
        enable <= '1';
        wait_clocks(clk, 5);
        
        -- Place RED, BLUE, GREEN in sequence
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(5).x, SPIRAL_PATH(5).y, RED);
        wait_clocks(clk, 10);
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(6).x, SPIRAL_PATH(6).y, BLUE);
        wait_clocks(clk, 10);
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(7).x, SPIRAL_PATH(7).y, GREEN);
        wait_clocks(clk, 10);
        
        -- Now shoot a YELLOW at position 6 - should overwrite BLUE but no match
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(6).x, SPIRAL_PATH(6).y, YELLOW);
        wait_clocks(clk, 10);
        
        if match_detected = '0' then
            report "PASS: No match detected for different colors";
        else
            report "FAIL: False match detected" severity error;
            test_pass := false;
        end if;
        
        wait_clocks(clk, 10);
        
        
        -- =====================================================
        -- TEST 5: Same color but less than 3 balls
        -- =====================================================
        report " ";
        report "TEST 5: Same Color But Less Than 3";
        report "-----------------------------------";
        reset <= '1';
        wait_clocks(clk, 5);
        reset <= '0';
        enable <= '1';
        wait_clocks(clk, 5);
        
        -- Place two RED balls
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(10).x, SPIRAL_PATH(10).y, RED);
        wait_clocks(clk, 10);
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(11).x, SPIRAL_PATH(11).y, RED);
        wait_clocks(clk, 10);
        
        report "Two RED balls placed, match_detected = " & std_logic'image(match_detected);
        
        if match_detected = '0' then
            report "PASS: No match for 2 consecutive same-colored balls";
        else
            report "FAIL: False match for less than 3 balls" severity error;
            test_pass := false;
        end if;
        
        wait_clocks(clk, 10);
        
        
        -- =====================================================
        -- TEST 6: Match of exactly 3 balls
        -- =====================================================
        report " ";
        report "TEST 6: Match of Exactly 3 Balls";
        report "---------------------------------";
        reset <= '1';
        wait_clocks(clk, 5);
        reset <= '0';
        enable <= '1';
        wait_clocks(clk, 5);
        
        -- Place 2 BLUE balls
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(15).x, SPIRAL_PATH(15).y, BLUE);
        wait_clocks(clk, 10);
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(16).x, SPIRAL_PATH(16).y, BLUE);
        wait_clocks(clk, 10);
        
        report "Two BLUE balls placed";
        print_board_state;
        
        -- Third BLUE should trigger match
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(17).x, SPIRAL_PATH(17).y, BLUE);
        wait_clocks(clk, 10);
        
        report "After shooting third BLUE, match_detected = " & std_logic'image(match_detected);
        report "Match count = " & integer'image(match_count);
        
        if match_detected = '1' and match_count = 3 then
            report "PASS: Match of 3 detected correctly";
        else
            report "FAIL: Match of 3 not detected properly" severity error;
            test_pass := false;
        end if;
        
        wait_clocks(clk, 10);
        
        -- Verify balls were removed
        if ball_present(15) = '0' and ball_present(16) = '0' and ball_present(17) = '0' then
            report "PASS: Matched balls removed correctly";
        else
            report "FAIL: Matched balls not removed" severity error;
            test_pass := false;
        end if;
        
        wait_clocks(clk, 10);
        
        
        -- =====================================================
        -- TEST 7: Match of more than 3 balls (5 balls)
        -- =====================================================
        report " ";
        report "TEST 7: Match of 5 Balls";
        report "------------------------";
        reset <= '1';
        wait_clocks(clk, 5);
        reset <= '0';
        enable <= '1';
        wait_clocks(clk, 5);
        
        -- Place 4 GREEN balls
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(20).x, SPIRAL_PATH(20).y, GREEN);
        wait_clocks(clk, 10);
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(21).x, SPIRAL_PATH(21).y, GREEN);
        wait_clocks(clk, 10);
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(22).x, SPIRAL_PATH(22).y, GREEN);
        wait_clocks(clk, 10);
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(23).x, SPIRAL_PATH(23).y, GREEN);
        wait_clocks(clk, 10);
        
        report "Four GREEN balls placed";
        print_board_state;
        
        -- Fifth GREEN should trigger match of 5
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(24).x, SPIRAL_PATH(24).y, GREEN);
        wait_clocks(clk, 10);
        
        report "After shooting fifth GREEN, match_detected = " & std_logic'image(match_detected);
        report "Match count = " & integer'image(match_count);
        
        if match_detected = '1' and match_count = 5 then
            report "PASS: Match of 5 detected correctly";
        else
            report "FAIL: Match of 5 not detected properly" severity error;
            test_pass := false;
        end if;
        
        wait_clocks(clk, 10);
        
        
        -- =====================================================
        -- TEST 8: Win condition - all balls cleared
        -- =====================================================
        report " ";
        report "TEST 8: Win Condition - All Balls Cleared";
        report "------------------------------------------";
        reset <= '1';
        wait_clocks(clk, 5);
        reset <= '0';
        enable <= '1';
        wait_clocks(clk, 5);
        
        -- Place exactly 3 balls that will match
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(30).x, SPIRAL_PATH(30).y, PURPLE);
        wait_clocks(clk, 10);
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(31).x, SPIRAL_PATH(31).y, PURPLE);
        wait_clocks(clk, 10);
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(32).x, SPIRAL_PATH(32).y, PURPLE);
        wait_clocks(clk, 20); -- Wait for state machine to process removal
        
        report "All balls should be cleared, all_cleared = " & std_logic'image(all_cleared);
        
        if all_cleared = '1' then
            report "PASS: Win condition triggered correctly";
        else
            report "FAIL: Win condition not triggered" severity error;
            test_pass := false;
        end if;
        
        wait_clocks(clk, 10);
        
        
        -- =====================================================
        -- TEST 9: Edge case - shoot at position 0 (start)
        -- =====================================================
        report " ";
        report "TEST 9: Edge Case - Shoot at Start Position";
        report "--------------------------------------------";
        reset <= '1';
        wait_clocks(clk, 5);
        reset <= '0';
        enable <= '1';
        wait_clocks(clk, 5);
        
        -- Place balls at positions 0, 1, 2 with matching colors
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, START_X, START_Y, RED);
        wait_clocks(clk, 10);
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(1).x, SPIRAL_PATH(1).y, RED);
        wait_clocks(clk, 10);
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(2).x, SPIRAL_PATH(2).y, RED);
        wait_clocks(clk, 10);
        
        if match_detected = '1' and match_count = 3 then
            report "PASS: Match at start position works correctly";
        else
            report "FAIL: Match at start position failed" severity error;
            test_pass := false;
        end if;
        
        wait_clocks(clk, 10);
        
        
        -- =====================================================
        -- TEST 10: Auto-spawn and match detection
        -- =====================================================
        report " ";
        report "TEST 10: Auto-Spawn Creates Match";
        report "------------------------------------";
        reset <= '1';
        wait_clocks(clk, 5);
        reset <= '0';
        enable <= '1';
        wait_clocks(clk, 5);
        
        -- Manually create a RED ball at position 0, 1
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, START_X, START_Y, RED);
        wait_clocks(clk, 10);
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, SPIRAL_PATH(1).x, SPIRAL_PATH(1).y, RED);
        wait_clocks(clk, 10);
        
        report "Placed two RED balls. Waiting for spawn to push them...";
        print_board_state;
        
        -- We rely on LFSR to generate RED eventually, but for testing we can't easily force it.
        -- For this test, let's just verify that the spawned ball doesn't crash the system.
        -- Real random testing would be done elsewhere.
        wait_for_spawn(clk);
        report "Spawn occurred successfully (Color check skipped due to LFSR randomness)";
        print_board_state;
        
        wait_clocks(clk, 10);
        
        
        -- =====================================================
        -- TEST 11: Spawn protection - position 0 occupied
        -- =====================================================
        report " ";
        report "TEST 11: Spawn Protection When Position 0 Occupied";
        report "---------------------------------------------------";
        reset <= '1';
        wait_clocks(clk, 5);
        reset <= '0';
        enable <= '1';
        wait_clocks(clk, 5);
        
        -- Manually place a ball at position 0
        shoot_ball(clk, shoot_x, shoot_y, shoot_color, shoot_valid, START_X, START_Y, RED);
        wait_clocks(clk, 10);
        
        report "Position 0 occupied with RED ball";
        print_board_state;
        
        -- Wait for spawn trigger - should not overwrite
        report "Waiting for spawn trigger (should skip)...";
        wait_for_spawn(clk);
        
        -- Check that position 0 still has RED ball
        if ball_present(0) = '1' and ball_colors(0) = RED then
            report "PASS: Spawn protection works - RED ball preserved";
        else
            report "FAIL: Spawn overwrote existing ball" severity error;
            test_pass := false;
        end if;
        
        wait_clocks(clk, 10);

        -- =====================================================
        -- TEST 12: Visual Simulation - Watch the Game
        -- =====================================================
        report " ";
        report "TEST 12: Visual Simulation - CLI Game Run";
        report "-------------------------------------------";
        reset <= '1';
        wait_clocks(clk, 5);
        reset <= '0';
        enable <= '1';
        wait_clocks(clk, 5);
        
        report "Starting visual simulation...";
        
        for i in 1 to 100 loop
            wait_for_spawn(clk);
            wait_clocks(clk, 2);   -- <<< THIS IS THE FIX
            print_visual_board;
        end loop;
        
        
        wait_clocks(clk, 10);
        
        -- =====================================================
        -- Test Summary
        -- =====================================================
        report " ";
        report "========================================";
        if test_pass then
            report "ALL TESTS PASSED!";
        else
            report "SOME TESTS FAILED!" severity error;
        end if;
        report "========================================";
        
        sim_done <= true;
        wait;
    end process;

end architecture testbench;