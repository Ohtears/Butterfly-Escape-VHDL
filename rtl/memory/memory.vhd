library IEEE;
use IEEE.Std_Logic_1164.all;
use IEEE.numeric_std.all;

entity memory is 
    generic(
        AddrWidth : integer := 5;
        DataWidth : integer := 32
    );

port(
    clk             : in std_logic;
    
    WrEN            : in std_logic;
    write_addr   : in std_logic_vector(AddrWidth - 1 downto 0);
    
    RdEn            : in std_logic;
    read_addr    : in std_logic_vector(AddrWidth - 1 downto 0);
    
    datain          : in std_logic_vector(DataWidth - 1 downto 0);
    dataout         : out std_logic_vector(DataWidth - 1 downto 0)
);
end memory;

architecture rtl of memory is
    type mem_t is array (2**AddrWidth - 1 downto 0) of std_logic_vector(DataWidth - 1 downto 0);
    signal mem : mem_t;
    -- signal ram_conflict : std_logic;
     
begin
    process(clk)
    begin
        if rising_edge(clk) then
            if WrEN = '1' then
                mem(to_integer(unsigned(write_addr))) <= datain;
            end if;

            if RdEn = '1' then
                dataout <= mem(to_integer(unsigned(read_addr)));
            end if;                
        end if;
    end process;
    
    -- ram_conflict <= '1' when (WrEn = '1' and RdEn = '1') else '0'; -- for debugging purposes

end architecture rtl;