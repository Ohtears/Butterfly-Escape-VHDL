-- Linear Feedback Shift Register generator entity

library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.lfsr_pkg.all;

entity lfsr_generator is
    generic (
        SEED : std_logic_vector(31 downto 0) := LFSR_DEFAULT_SEED
    );
    port (
        clk        : in  std_logic;
        reset_n    : in  std_logic;
        enable     : in  std_logic;  -- advances LFSR when '1'
        seed_load  : in  std_logic;  -- load custom seed when '1'
        seed_in    : in  std_logic_vector(31 downto 0);
        
        rand_out   : out std_logic_vector(31 downto 0);
        rand_valid : out std_logic   -- ? '1'  when output is valid: (no longer used)  
    );
end entity lfsr_generator;

architecture rtl of lfsr_generator is
    
    signal lfsr_state : std_logic_vector(31 downto 0) := (others => '0');
    
begin
    
    process(clk)
    begin
        if rising_edge(clk) then
            if reset_n = '0'then
                -- Initialize with generic seed
                lfsr_state <= SEED;
                rand_valid <= '1';
                
            elsif seed_load = '1' then
                -- Load custom seed
                if lfsr_is_valid(seed_in) then
                    lfsr_state <= seed_in;
                else
                    -- If seed is invalid (all zeros), use default
                    lfsr_state <= LFSR_DEFAULT_SEED;
                end if;
                rand_valid <= '1';
                
            elsif enable = '1' then
                -- Advance LFSR
                lfsr_state <= lfsr32(lfsr_state);
                rand_valid <= '1';
                
            else
                rand_valid <= '0';
            end if;
        end if;
    end process;
    
    -- Output current state
    rand_out <= lfsr_state;
    
end architecture rtl;