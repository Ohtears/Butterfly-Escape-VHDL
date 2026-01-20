library ieee;
use ieee.std_logic_1164.all;
use work.lfsr_pkg.all;
use std.textio.all;       
use std.env.all;          

entity lfsr_tb is
end entity lfsr_tb;

architecture testbench of lfsr_tb is

    -- Clock and reset
    signal clk : std_logic := '0';
    signal reset_n : std_logic := '0';
    constant CLK_PERIOD : time := 20 ns; -- 50MHz

    -- LFSR generator signals

    signal enable     : std_logic := '0';
    signal seed_load  : std_logic := '0';
    signal seed_in    : std_logic_vector(31 downto 0) := (others => '0');
    signal rand_out   : std_logic_vector(31 downto 0) := (others => '0');
    signal rand_valid : std_logic := '0';

    -- Component Declerations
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

    clk_process: process
        begin
            clk <= '0';
            wait for CLK_PERIOD/2;
            clk <= '1';
            wait for CLK_PERIOD/2;
        end process;

    lfsr_tb_process: process
    begin
        -- Reset
        reset_n <= '1';
        wait for CLK_PERIOD;
        reset_n <= '0';
        
        -- Test 1: LSFR with default seed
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
        
        -- Test 2: LSFR with a specified seed
        report "========================================";
        report "Test 2:  LFSR with a specified seed...";
        report "========================================";
        
        wait for CLK_PERIOD * 1;

        seed_load <= '1';
        seed_in <= x"ABECDE91";

        wait for CLK_PERIOD * 1;

        seed_load <= '0';

        wait for CLK_PERIOD * 10;
        
        reset_n <= '1';

        wait for CLK_PERIOD * 1;

        reset_n <= '0';

        wait for CLK_PERIOD * 1;

        report "All LFSR Tests Completed!";

        std.env.finish;
    end process;

end architecture testbench;