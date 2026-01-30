-- Linear Feedback Shift Register utilities package

library ieee;

use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

package lfsr_pkg is
    
    -- Maximal length 32-bit XNOR LFSR
    -- Period: 2^32 - 1
    -- Taps: 0, 1, 21, 31 (maximal length polynomial)
    function lfsr32(x : std_logic_vector(31 downto 0)) return std_logic_vector;
    
    -- Extract N-bit random value from LFSR state
    -- Returns bits [31 downto 32-N]
    function lfsr_to_uint(x : std_logic_vector(31 downto 0); n : positive) return unsigned;
    
    -- Check if LFSR state is valid (not all zeros)
    function lfsr_is_valid(x : std_logic_vector(31 downto 0)) return boolean;
    
    -- Default seed (non-zero)
    constant LFSR_DEFAULT_SEED : std_logic_vector(31 downto 0) := x"DACA2AFB";
    
end package lfsr_pkg;

package body lfsr_pkg is
    
    -- Maximal length 32-bit XNOR LFSR implementation
    function lfsr32(x : std_logic_vector(31 downto 0)) return std_logic_vector is
    begin
        return x(30 downto 0) & (x(0) xnor x(1) xnor x(21) xnor x(31));
    end function;
    
    -- Extract N bits as unsigned integer
    function lfsr_to_uint(x : std_logic_vector(31 downto 0); n : positive) return unsigned is
    begin
        if n > 32 then
            return unsigned(x);
        else
            return unsigned(x(31 downto 32-n));
        end if;
    end function;
    
    -- Validate LFSR state (must not be all zeros)
    function lfsr_is_valid(x : std_logic_vector(31 downto 0)) return boolean is
    begin
        return x /= x"00000000";
    end function;
    
end package body lfsr_pkg;