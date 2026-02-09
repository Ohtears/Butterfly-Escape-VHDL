library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity global_timer is
    generic (
        CLK_FREQ_HZ : integer := 50_000_000 -- 50MHz
    );
    port (
        clk          : in  std_logic;
        reset_n      : in  std_logic;
        enable       : in  std_logic;
        
        tick_1ms     : out std_logic;  -- 1   millisecond tick
        tick_500ms   : out std_logic;  -- 500 millisecond tick 
        tick_1s      : out std_logic;  -- 1 second tick
        tick_2s      : out std_logic;  -- 2 second tick
        tick_3s      : out std_logic;  -- 3 second tick

        ms_count     : out unsigned(9 downto 0);  -- 0-999 ms
        sec_count    : out unsigned(5 downto 0)   -- 0-59 seconds
    );
end entity;

architecture rtl of global_timer is
    
    constant CYCLES_1MS   : integer := CLK_FREQ_HZ / 1000;
    constant CYCLES_500MS : integer := CLK_FREQ_HZ / 2;
    constant CYCLES_1S    : integer := CLK_FREQ_HZ;
    constant CYCLES_2S    : integer := CLK_FREQ_HZ * 2;
    constant CYCLES_3S    : integer := CLK_FREQ_HZ * 3;
    
    signal counter_1ms   : integer range 0 to CYCLES_1MS - 1;
    signal counter_500ms  : integer range 0 to CYCLES_500MS - 1;
    signal counter_1s     : integer range 0 to CYCLES_1S - 1;
    signal counter_2s     : integer range 0 to CYCLES_2S - 1;
    signal counter_3s     : integer range 0 to CYCLES_3S - 1;

    signal ms_count_internal  : unsigned(9 downto 0);
    signal sec_count_internal : unsigned(5 downto 0);
    
begin
    
    ms_count  <= ms_count_internal;
    sec_count <= sec_count_internal;

    -- 1 millisecond tick generator
    process(clk, reset_n)
    begin
        if reset_n = '0' then
            counter_1ms <= 0;
            tick_1ms <= '0';
            ms_count_internal <= (others => '0');
        elsif rising_edge(clk) then
            tick_1ms <= '0';
            if enable = '1' then
                if counter_1ms >= CYCLES_1MS - 1 then
                    counter_1ms <= 0;
                    tick_1ms <= '1';
                    
                    if ms_count_internal >= 999 then
                        ms_count_internal <= (others => '0');
                    else
                        ms_count_internal <= ms_count_internal + 1;
                    end if;
                else
                    counter_1ms <= counter_1ms + 1;
                end if;
            else
                counter_1ms <= 0;
            end if;
        end if;
    end process;


    -- 500 millisecond tick generator
    process(clk, reset_n)
    begin
        if reset_n = '0' then
            counter_500ms <= 0;
            tick_500ms <= '0';
        elsif rising_edge(clk) then
            tick_500ms <= '0';
            if enable = '1' then
                if counter_500ms >= CYCLES_500MS - 1 then
                    counter_500ms <= 0;
                    tick_500ms <= '1';
                else
                    counter_500ms <= counter_500ms + 1;
                end if;
            else
                counter_500ms <= 0;
            end if;
        end if;
    end process;
    
    -- 1 second tick generator
    process(clk, reset_n)
    begin
        if reset_n = '0' then
            counter_1s <= 0;
            tick_1s <= '0';
            sec_count_internal <= (others => '0');
        elsif rising_edge(clk) then
            tick_1s <= '0';
            if enable = '1' then
                if counter_1s >= CYCLES_1S - 1 then
                    counter_1s <= 0;
                    tick_1s <= '1';
                    
                    if sec_count_internal >= 59 then
                        sec_count_internal <= (others => '0');
                    else
                        sec_count_internal <= sec_count_internal + 1;
                    end if;
                else
                    counter_1s <= counter_1s + 1;
                end if;
            else
                counter_1s <= 0;
            end if;
        end if;
    end process;
    
    -- 2 seconds tick generator 
    process(clk, reset_n)
    begin
        if reset_n = '0' then
            counter_2s <= 0;
            tick_2s <= '0';
        elsif rising_edge(clk) then
            tick_2s <= '0';
            if enable = '1' then
                if counter_2s >= CYCLES_2S - 1 then
                    counter_2s <= 0;
                    tick_2s <= '1';
                else
                    counter_2s <= counter_2s + 1;
                end if;
            else
                counter_2s <= 0;
            end if;
        end if;
    end process;

    -- 3 seconds tick generator 
    process(clk, reset_n)
    begin
        if reset_n = '0' then
            counter_3s <= 0;
            tick_3s <= '0';
        elsif rising_edge(clk) then
            tick_3s <= '0';
            if enable = '1' then
                if counter_3s >= CYCLES_3S - 1 then
                    counter_3s <= 0;
                    tick_3s <= '1';
                else
                    counter_3s <= counter_3s + 1;
                end if;
            else
                counter_3s <= 0;
            end if;
        end if;
    end process;


end architecture;