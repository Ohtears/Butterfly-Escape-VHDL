library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.lfsr_pkg.all;
use std.textio.all;       
use std.env.all;          

entity lfsr_tb is
end entity lfsr_tb;

architecture testbench of lfsr_tb is

    -- Clock and reset
    signal clk : std_logic := '0';
    signal reset_n : std_logic := '1';
    constant CLK_PERIOD : time := 20 ns; -- 50MHz

    -- LFSR generator signals
    signal enable     : std_logic := '0';
    signal seed_load  : std_logic := '0';
    signal seed_in    : std_logic_vector(31 downto 0) := (others => '0');
    signal rand_out   : std_logic_vector(31 downto 0) := (others => '0');
    signal rand_valid : std_logic := '0';

    -- Color Generator Signals
    signal color_counts : integer_vector(0 to 4) := (others => 0);
    signal color_counts_temp : integer_vector(0 to 4) := (others => 0);
    signal reset_counts : std_logic := '0';

    type color_type is (RED, BLUE, GREEN, YELLOW, PURPLE);
    signal spawn_color : color_type;
    
    -- Consecutive color tracking signals
    signal prev_color : color_type;
    signal consecutive_count : integer := 0;
    signal max_consecutive : integer := 0;
    signal consecutive_3plus_counts : integer_vector(0 to 4) := (others => 0);
    type length_count is array(3 to 10) of integer;

    -- Component Declarations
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

begin

    uut_lfsr: lfsr_generator
        port map (
            clk        => clk,
            reset_n    => reset_n,
            enable     => enable,
            seed_load  => seed_load,
            seed_in    => seed_in,
            rand_out   => rand_out,
            rand_valid => rand_valid
        );

    ball_color_rnd: process(rand_out)
        variable color_val : integer;
    begin
        color_val := to_integer(unsigned(rand_out(31 downto 25))) mod 5;
        case color_val is
            when 0 => spawn_color <= RED;
            when 1 => spawn_color <= BLUE;
            when 2 => spawn_color <= GREEN;
            when 3 => spawn_color <= YELLOW;
            when others => spawn_color <= PURPLE;
        end case;
    end process;
        
    -- Consecutive color tracker
    consecutive_tracker: process(clk)
    begin
        if rising_edge(clk) then
            if reset_counts = '1' then
                prev_color <= spawn_color; 
                consecutive_count <= 1;
                max_consecutive <= 0;
                consecutive_3plus_counts <= (others => 0);
            else
                if spawn_color = prev_color then
                    consecutive_count <= consecutive_count + 1;
                    
                    if consecutive_count = 3 then
                        case prev_color is
                            when RED    => consecutive_3plus_counts(0) <= consecutive_3plus_counts(0) + 1;
                            when BLUE   => consecutive_3plus_counts(1) <= consecutive_3plus_counts(1) + 1;
                            when GREEN  => consecutive_3plus_counts(2) <= consecutive_3plus_counts(2) + 1;
                            when YELLOW => consecutive_3plus_counts(3) <= consecutive_3plus_counts(3) + 1;
                            when PURPLE => consecutive_3plus_counts(4) <= consecutive_3plus_counts(4) + 1;
                        end case;
                    end if;
                    
                    if consecutive_count > max_consecutive then
                        max_consecutive <= consecutive_count;
                    end if;
                else
                    prev_color <= spawn_color;
                    consecutive_count <= 1;
                end if;
            end if;
        end if;
    end process;

    color_counter: process(clk)
    begin
        if rising_edge(clk) then
            if reset_counts = '1' then
                color_counts_temp <= (others => 0);
                color_counts <= (others => 0);
            else
                case spawn_color is
                    when RED    => color_counts_temp(0) <= color_counts_temp(0) + 1;
                    when BLUE   => color_counts_temp(1) <= color_counts_temp(1) + 1;
                    when GREEN  => color_counts_temp(2) <= color_counts_temp(2) + 1;
                    when YELLOW => color_counts_temp(3) <= color_counts_temp(3) + 1;
                    when PURPLE => color_counts_temp(4) <= color_counts_temp(4) + 1;
                end case;
                color_counts <= color_counts_temp;
            end if;
        end if;
    end process;

    clk_process: process
    begin
        clk <= '0';
        wait for CLK_PERIOD/2;
        clk <= '1';
        wait for CLK_PERIOD/2;
    end process;

    lfsr_tb_process: process
        variable total_counts : integer := 0;
        variable total_3plus : integer := 0;
        variable run_length_counts : length_count;
        variable current_run_length : integer := 1;
        variable current_run_color : color_type;
        variable run_started : boolean := false;
    begin
        for i in 3 to 10 loop
            run_length_counts(i) := 0;
        end loop;
        
        -- Reset
        reset_n <= '1';
        wait for CLK_PERIOD * 1;
        reset_n <= '0';
        wait for CLK_PERIOD * 1;
        reset_n <= '1';
        
        -- Test 1: LFSR with default seed
        report "========================================";
        report "Test 1:  LFSR with default seed...";
        report "========================================";
        
        enable <= '1';
        seed_load <= '0';
        seed_in <= (others => '0');

        wait for CLK_PERIOD * 10;
        
        reset_n <= '1';
        wait for CLK_PERIOD * 1;
        reset_n <= '0';
        wait for CLK_PERIOD * 1;
        
        -- Test 2: LFSR with a specified seed
        report "========================================";
        report "Test 2:  LFSR with a specified seed...";
        report "========================================";
        
        wait for CLK_PERIOD * 1;

        seed_load <= '1';
        seed_in <= x"ABECDE91";

        wait for CLK_PERIOD * 1;

        seed_load <= '0';

        wait for CLK_PERIOD * 10;
        
        reset_n <= '0';
        wait for CLK_PERIOD * 1;
        reset_n <= '1';

        -- Test 3: LFSR for colors with consecutive tracking
        report "========================================";
        report "Test 3:  Testing Random Color Generation";
        report "========================================";
        report "Tracking consecutive colors (3+ in a row)";
        
        reset_counts <= '1';
        wait until rising_edge(clk);
        reset_counts <= '0';
        
        seed_load <= '1';
        seed_in <= x"DACA2AFB";  
        -- seed_in <= x"ACE1BEEF";  
        wait for CLK_PERIOD * 2;
        seed_load <= '0';
        
        -- Initialize for software tracking
        wait until rising_edge(clk);
        current_run_color := spawn_color;
        current_run_length := 1;
        run_started := true;
        
        for i in 1 to 10000 loop
            wait until rising_edge(clk);
            
            if spawn_color = current_run_color then
                current_run_length := current_run_length + 1;
            else

                if current_run_length >= 3 then
                    if current_run_length <= 10 then
                        run_length_counts(current_run_length) := run_length_counts(current_run_length) + 1;
                    else
                        run_length_counts(10) := run_length_counts(10) + 1;  -- Count 10+ as 10
                    end if;
                end if;
                current_run_color := spawn_color;
                current_run_length := 1;
            end if;
        end loop;
        
        if current_run_length >= 3 then
            if current_run_length <= 10 then
                run_length_counts(current_run_length) := run_length_counts(current_run_length) + 1;
            else
                run_length_counts(10) := run_length_counts(10) + 1;
            end if;
        end if;
        
        wait until rising_edge(clk);
                
        total_counts := 0;
        for i in 0 to 4 loop
            total_counts := total_counts + color_counts(i);
        end loop;
        
        total_3plus := 0;
        for i in 0 to 4 loop
            total_3plus := total_3plus + consecutive_3plus_counts(i);
        end loop;
        
        -- Report basic distribution
        report "Color Distribution Results:";
        report "Total samples: " & integer'image(total_counts);
        report "========================================";
        report "RED:     " & integer'image(color_counts(0)) & " (" & 
                integer'image(color_counts(0) * 100 / total_counts) & "%)";
        report "BLUE:    " & integer'image(color_counts(1)) & " (" & 
                integer'image(color_counts(1) * 100 / total_counts) & "%)";
        report "GREEN:   " & integer'image(color_counts(2)) & " (" & 
                integer'image(color_counts(2) * 100 / total_counts) & "%)";
        report "YELLOW:  " & integer'image(color_counts(3)) & " (" & 
                integer'image(color_counts(3) * 100 / total_counts) & "%)";
        report "PURPLE:  " & integer'image(color_counts(4)) & " (" & 
                integer'image(color_counts(4) * 100 / total_counts) & "%)";
        
        -- Report consecutive color statistics
        report "========================================";
        report "CONSECUTIVE COLOR ANALYSIS:";
        report "========================================";
        report "Maximum consecutive same color: " & integer'image(max_consecutive);
        report "Total runs of 3+ consecutive colors: " & integer'image(total_3plus);
        
        report "Color-specific 3+ consecutive runs:";
        report "  RED:    " & integer'image(consecutive_3plus_counts(0));
        report "  BLUE:   " & integer'image(consecutive_3plus_counts(1));
        report "  GREEN:  " & integer'image(consecutive_3plus_counts(2));
        report "  YELLOW: " & integer'image(consecutive_3plus_counts(3));
        report "  PURPLE: " & integer'image(consecutive_3plus_counts(4));
        
        report "========================================";
        report "DETAILED RUN LENGTH DISTRIBUTION:";
        report "========================================";
        for i in 3 to 10 loop   
            if i = 10 then
                report "  Length " & integer'image(i) & "+: " & integer'image(run_length_counts(i));
            else
                report "  Length " & integer'image(i) & ": " & integer'image(run_length_counts(i));
            end if;
        end loop;
        
        -- Probability of getting 3 of same color in a row: (1/5)^2 = 0.04
        -- Expected in 10000 trials: (10000-2) * 0.04 ≈ 400
        report "========================================";
        report "EXPECTED VALUES (for true random):";
        report "  Expected 3+ consecutive runs: ~400";
        report "  Actual observed: " & integer'image(total_3plus);
        
        if total_3plus > 500 or total_3plus < 300 then
            report "WARNING: Consecutive runs significantly different from expected!";
            report "         This suggests bias in the LFSR color selection.";
        end if;
        
        report "========================================";
        
        wait for CLK_PERIOD * 5;

        report "All LFSR Tests Completed!";

        std.env.finish;
    end process;

end architecture testbench;