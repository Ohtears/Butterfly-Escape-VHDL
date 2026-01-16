library IEEE;
use IEEE.Std_Logic_1164.all;
use IEEE.numeric_std.all;

entity memory is 
    generic(AddrWidth : integer := 8;
            DataWidth : integer := 8
    );

port(
    clk     : in std_logic;
    CS, WrEN, RdEn: in std_logic;
    Addr :in std_logic_vector(AddrWidth -1 downto 0);
    Data : inout std_logic_vector(DataWidth -1 downto 0)
);
end memory;

architecture rtl of memory is
    type mem_t is array (2**AddrWidth -1 downto 0) of std_logic_vector(DataWidth -1 downto 0);
    signal mem : mem_t;
	 
    begin
        process(clk)
        begin
            if rising_edge(clk) then
                if (CS = '1' and WrEn = '1') then
                    mem(to_integer(unsigned(Addr))) <= Data;
                end if;
            end if;
        end process;
        Data <= mem(to_integer(unsigned(Addr))) when (CS = '1' and RdEn = '1') else (others => 'Z');			
 end architecture rtl;
