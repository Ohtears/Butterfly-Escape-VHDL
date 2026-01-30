library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity button_ctrl is
    port (
        clk        : in  std_logic;
        reset_n    : in  std_logic;               -- dedicated reset button
        key_raw    : in  std_logic_vector(3 downto 0);

        start_p    : out std_logic;
        turn_left  : out std_logic;
        turn_right : out std_logic;
        shoot_p    : out std_logic
    );
end entity;

architecture rtl of button_ctrl is

    signal key_sync  : std_logic_vector(3 downto 0);
    signal key_prev  : std_logic_vector(3 downto 0);

begin

    ----------------------------------------------------------------
    -- Synchronize & invert keys (KEYs are active LOW)
    ----------------------------------------------------------------
    process(clk, reset_n)
    begin
        if reset_n = '0' then
            key_sync <= (others => '0');
            key_prev <= (others => '0');
        elsif rising_edge(clk) then
            key_sync <= not key_raw;
            key_prev <= key_sync;
        end if;
    end process;

    ----------------------------------------------------------------
    -- Rising-edge pulse generation
    ----------------------------------------------------------------
    start_p    <= key_sync(3) and not key_prev(3);
    turn_left <= key_sync(0) and not key_prev(0);
    turn_right<= key_sync(1) and not key_prev(1);
    shoot_p   <= key_sync(2) and not key_prev(2);

end architecture;
