library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use std.textio.all;
use ieee.std_logic_textio.all;

library work;
use work.board_pkg.all;

-- ! ----------------------------------------
-- ! Depricated Test (no longer maintained) |
-- ! ----------------------------------------


entity boardpkg_tb is
end entity boardpkg_tb;

architecture test of boardpkg_tb is

    signal test_complete : boolean := false;
    
begin
        
    test_proc : process
        variable l : line;
        variable grid : string(1 to BOARD_WIDTH);
        variable path_at_pos : integer;
        variable dx, dy, dist : integer;
        variable SPIRAL_PATH : spiral_path_t;
        variable PATH_LOOKUP : path_lookup_t;
            
    begin
        SPIRAL_PATH := generate_spiral_path;
        PATH_LOOKUP := generate_path_lookup(SPIRAL_PATH);
        write(l, string'("========================================"));
        writeline(output, l);
        write(l, string'("Board Package Test"));
        writeline(output, l);
        write(l, string'("========================================"));
        writeline(output, l);
        writeline(output, l);
        
        -- Test 1: Verify starting position
        write(l, string'("TEST 1: Starting Position"));
        writeline(output, l);
        write(l, string'("Expected: (3, 4)"));
        writeline(output, l);
        write(l, string'("Actual:   ("));
        write(l, SPIRAL_PATH(0).x);
        write(l, string'(", "));
        write(l, SPIRAL_PATH(0).y);
        write(l, string'(")"));
        writeline(output, l);
        
        if SPIRAL_PATH(0).x = START_X and SPIRAL_PATH(0).y = START_Y then
            write(l, string'("PASS: Starting position correct"));
        else
            write(l, string'("FAIL: Starting position incorrect"));
        end if;
        writeline(output, l);
        writeline(output, l);
        
        -- Test 2: Verify ending position
        write(l, string'("TEST 2: Ending Position"));
        writeline(output, l);
        write(l, string'("Expected: (2, 2)"));
        writeline(output, l);
        write(l, string'("Actual:   ("));
        write(l, SPIRAL_PATH(MAX_PATH_LENGTH-1).x);
        write(l, string'(", "));
        write(l, SPIRAL_PATH(MAX_PATH_LENGTH-1).y);
        write(l, string'(")"));
        writeline(output, l);
        
        if SPIRAL_PATH(MAX_PATH_LENGTH-1).x = END_X and 
           SPIRAL_PATH(MAX_PATH_LENGTH-1).y = END_Y then
            write(l, string'("PASS: Ending position correct"));
        else
            write(l, string'("FAIL: Ending position incorrect"));
        end if;
        writeline(output, l);
        writeline(output, l);
        
        -- Test 3: Print all path coordinates
        write(l, string'("TEST 3: All Path Coordinates"));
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
            write(l, SPIRAL_PATH(i).x);
            write(l, string'(", "));
            write(l, SPIRAL_PATH(i).y);
            write(l, string'(")"));
            writeline(output, l);
        end loop;
        writeline(output, l);
        
        -- Test 4: Visual grid representation
        write(l, string'("TEST 4: Visual Grid Representation"));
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
                elsif path_at_pos = MAX_PATH_LENGTH-1 then
                    grid(col+1) := 'C';  -- Center
                else
                    grid(col+1) := '*';  -- Path
                end if;
            end loop;
            write(l, grid);
            writeline(output, l);
        end loop;
        writeline(output, l);
        
        -- Test 5: Verify path lookup consistency
        write(l, string'("TEST 5: Path Lookup Consistency"));
        writeline(output, l);
        
        for i in 0 to MAX_PATH_LENGTH-1 loop
            path_at_pos := PATH_LOOKUP(SPIRAL_PATH(i).y, SPIRAL_PATH(i).x);
            if path_at_pos /= i then
                write(l, string'("FAIL: Inconsistency at index "));
                write(l, i);
                write(l, string'(" - lookup returned "));
                write(l, path_at_pos);
                writeline(output, l);
            end if;
        end loop;
        write(l, string'("PASS: All path lookups consistent"));
        writeline(output, l);
        writeline(output, l);
        
        -- Test 6: Check for duplicate positions
        write(l, string'("TEST 6: Check for Duplicate Positions"));
        writeline(output, l);
        
        for i in 0 to MAX_PATH_LENGTH-2 loop
            for j in i+1 to MAX_PATH_LENGTH-1 loop
                if SPIRAL_PATH(i).x = SPIRAL_PATH(j).x and 
                   SPIRAL_PATH(i).y = SPIRAL_PATH(j).y then
                    write(l, string'("FAIL: Duplicate position at indices "));
                    write(l, i);
                    write(l, string'(" and "));
                    write(l, j);
                    write(l, string'(": ("));
                    write(l, SPIRAL_PATH(i).x);
                    write(l, string'(", "));
                    write(l, SPIRAL_PATH(i).y);
                    write(l, string'(")"));
                    writeline(output, l);
                end if;
            end loop;
        end loop;
        write(l, string'("PASS: No duplicate positions found"));
        writeline(output, l);
        writeline(output, l);
        
        -- Test 7: Verify adjacent positions are neighbors
        write(l, string'("TEST 7: Verify Path Continuity"));
        writeline(output, l);
        
        for i in 0 to MAX_PATH_LENGTH-2 loop
            dx := abs(SPIRAL_PATH(i+1).x - SPIRAL_PATH(i).x);
            dy := abs(SPIRAL_PATH(i+1).y - SPIRAL_PATH(i).y);
            dist := dx + dy;  -- Manhattan distance
            
            if dist /= 1 then
                write(l, string'("FAIL: Non-adjacent positions at indices "));
                write(l, i);
                write(l, string'(" and "));
                write(l, i+1);
                write(l, string'(": ("));
                write(l, SPIRAL_PATH(i).x);
                write(l, string'(", "));
                write(l, SPIRAL_PATH(i).y);
                write(l, string'(") -> ("));
                write(l, SPIRAL_PATH(i+1).x);
                write(l, string'(", "));
                write(l, SPIRAL_PATH(i+1).y);
                write(l, string'(")"));
                writeline(output, l);
            end if;
        end loop;
        write(l, string'("PASS: All positions are adjacent"));
        writeline(output, l);
        writeline(output, l);
        
        -- Test 8: Test utility functions
        write(l, string'("TEST 8: Utility Functions"));
        writeline(output, l);
        
        -- Test is_valid_position
        if is_valid_position(0, 0)                          and 
           is_valid_position(BOARD_WIDTH-1, BOARD_HEIGHT-1) and
           not is_valid_position(-1, 0)                     and
           not is_valid_position(0, -1)                     and
           not is_valid_position(BOARD_WIDTH, 0)            and
           not is_valid_position(0, BOARD_HEIGHT)           then
            write(l, string'("PASS: is_valid_position works correctly"));
        else
            write(l, string'("FAIL: is_valid_position has errors"));
        end if;
        writeline(output, l);
        
        -- Test is_on_path
        -- Verify that some key positions on the spiral are recognized,
        -- and optionally check a position outside the board.
        if is_on_path(START_X, START_Y, PATH_LOOKUP)   and   -- Start is on the path
           is_on_path(END_X, END_Y, PATH_LOOKUP)       and   -- End is on the path
           is_on_path(0, 0, PATH_LOOKUP)               and   -- 0,0 is actually part of the spiral
           not is_on_path(-1, 0, PATH_LOOKUP)          and   -- Outside left
           not is_on_path(0, -1, PATH_LOOKUP)          and   -- Outside top
           not is_on_path(BOARD_WIDTH, 0, PATH_LOOKUP) and   -- Outside right
           not is_on_path(0, BOARD_HEIGHT, PATH_LOOKUP)      -- Outside bottom
        then
            write(l, string'("PASS: is_on_path works correctly"));
        else
            write(l, string'("FAIL: is_on_path has errors"));
        end if;
        writeline(output, l);
        
        -- Test get_path_index
        if get_path_index(START_X, START_Y, PATH_LOOKUP) = 0 and
           get_path_index(END_X, END_Y, PATH_LOOKUP) = MAX_PATH_LENGTH-1 then
            write(l, string'("PASS: get_path_index works correctly"));
        else
            write(l, string'("FAIL: get_path_index has errors"));
        end if;
        writeline(output, l);
        writeline(output, l);
        
        -- Test 9: Color conversion
        write(l, string'("TEST 9: Color to RGB Conversion"));
        writeline(output, l);
        
        if color_to_rgb(RED) = x"F00"    and
           color_to_rgb(BLUE) = x"00F"   and
           color_to_rgb(GREEN) = x"0F0"  and
           color_to_rgb(YELLOW) = x"FF0" and
           color_to_rgb(PURPLE) = x"F0F" then
            write(l, string'("PASS: color_to_rgb works correctly"));
        else
            write(l, string'("FAIL: color_to_rgb has errors"));
        end if;
        writeline(output, l);
        writeline(output, l);
        
        -- Summary
        write(l, string'("========================================"));
        writeline(output, l);
        write(l, string'("All Tests Complete"));
        writeline(output, l);
        write(l, string'("========================================"));
        writeline(output, l);
        
        test_complete <= true;
        wait;
    end process;

end architecture test;