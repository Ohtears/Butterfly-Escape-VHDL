-------------------------------------------------------------
-- Integration test: test ball's shifting and spawning mechanism
-- with respect to game's main fsm and board generation. 
-------------------------------------------------------------
library ieee;

use ieee.std_logic_textio.all;
use work.game_types_pkg.all;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;
use work.board_pkg.all;
use work.lfsr_pkg.all;
use std.textio.all;
use std.env.all;


entity ball_shooting_tb is
end ball_shooting_tb;

architecture testbench of ball_shooting_tb is

    -- Clock and reset
    signal clk                 : std_logic := '0';
    signal reset_n             : std_logic := '1';
    constant CLK_PERIOD        : time := 20 ns; -- 50MHz

    -- LFSR generator signals
    signal lfsr_out            : std_logic_vector(31 downto 0) := (others => '0');
    signal lfsr_valid          : std_logic := '0';

    -- Board generator signals
    signal random_mode         : std_logic := '0';
    signal board_array         : spiral_path_t := (others => (x => 0, y => 0, ball => (color => NO_BALL)));
    signal board_is_valid      : std_logic := '0';
    signal last_position_index : integer range 2 to 31;

    -- Main Game FSM signals
    signal start_game          : std_logic;
    signal turn_left           : std_logic; 
    signal turn_right          : std_logic;
    signal shoot_p             : std_logic;
    signal game_state          : game_state_t;
    signal degree              : integer range -90 to 90;
    signal score               : integer range 0 to 99;
    signal time_sec            : integer range 0 to 99;

    -- Ball shift FSM signals
    signal new_board_array : spiral_path_t;
    signal lose_condition  : std_logic;
    signal spawn_trigger   : std_logic;


    -- Ball shooting signals
    signal ball_impact_pos : ball_position;
    signal ball_impact     : std_logic;

    -- Timer for ball spawns
    constant SPAWN_RATE_MS     : integer := 1; -- ? Using a low number for testing

    signal match_found : std_logic;
    signal balls_removed : integer range 0 to 99;

    signal timer_1sec : std_logic;
    
    signal ram_we : std_logic;
    signal ram_re : std_logic;
    signal ram_addr : std_logic_vector(4 downto 0);
    signal ram_rdata : std_logic_vector(31 downto 0);
    signal ram_wdata : std_logic_vector(31 downto 0);


    -- Helper procedures

    procedure print_visual_board is
        variable l : line;
        variable path_idx : integer;
        variable PATH_LOOKUP : path_lookup_t;
        variable grid : string(1 to BOARD_WIDTH);
    begin
        write(l, string'("Visual Grid Representation"));
        writeline(output, l);
        write(l, string'("Legend: R=Red, B=Blue, G=Green, Y=Yellow, P=Purple, *=Path, .=Empty"));
        writeline(output, l);
        writeline(output, l);
        
        PATH_LOOKUP := generate_path_lookup(new_board_array);
        
        for row in 0 to BOARD_HEIGHT-1 loop
            for col in 0 to BOARD_WIDTH-1 loop
                path_idx := PATH_LOOKUP(row, col);
                
                if path_idx = PATH_INVALID then
                    grid(col+1) := '.'; 
                elsif new_board_array(path_idx).ball.color /= NO_BALL then
                    case new_board_array(path_idx).ball.color is
                        when RED       => grid(col+1) := 'R';
                        when BLUE      => grid(col+1) := 'B';
                        when GREEN     => grid(col+1) := 'G';
                        when YELLOW    => grid(col+1) := 'Y';
                        when PURPLE    => grid(col+1) := 'P';
                        when SPECIAL_1 => grid(col+1) := 'S';
                        when SPECIAL_2 => grid(col+1) := 'S';
                        when NO_BALL   => grid(col+1) := '*';
                    end case;
                else
                    grid(col+1) := '*'; 
                end if;
            end loop;
            write(l, grid);
            writeline(output, l);
        end loop;
        writeline(output, l);
    end procedure;

    -- Component declarations
    component lfsr_generator is
        generic (
            SEED : std_logic_vector(31 downto 0) := LFSR_DEFAULT_SEED
        );
        port (
            clk             : in  std_logic;
            reset_n         : in  std_logic;
            enable          : in  std_logic;
            seed_load       : in  std_logic;
            seed_in         : in  std_logic_vector(31 downto 0);
            rand_out        : out std_logic_vector(31 downto 0);
            rand_valid      : out std_logic
        );
    end component;

    component ball_shift_fsm is
        generic (
            SPAWN_RATE_MS   : integer := SPAWN_RATE_MS
        );
        port(
            lfsr_state          : in std_logic_vector(31 downto 0);
            board_array         : in spiral_path_t;
            board_gen_is_valid  : in std_logic;
            game_state          : in game_state_t;
            new_board_array     : out spiral_path_t;
            clk                 : in std_logic;
            reset_n             : in std_logic;
            lose_condition      : out std_logic;
            spawn_trigger       : out std_logic;
            last_position_index : in integer range 2 to 31;
            
            ball_impact_pos     : in ball_position;
            ball_impact         : std_logic;
            balls_removed_t     : out integer range 0 to 99;
            match_found         : out std_logic;
            write_board_to_mem  : out std_logic

        );

    end component;

    component board_gen is
        port (
            clk              : in std_logic;
            reset_n          : in std_logic;
            start_generation : in std_logic;
            random_mode      : in std_logic;  -- '1' for random, '0' for deterministic
            lfsr_state       : in std_logic_vector(31 downto 0);
            board_array      : out spiral_path_t;
            game_state       : in game_state_t;
            board_is_valid   : out std_logic;
            last_position    : out integer range 2 to 31

        );
    end component;

    component game_fsm is
        port (
            clk              : in  std_logic;
            reset_n          : in  std_logic;
            game_state       : out game_state_t;
            score            : out integer range 0 to 99; 
            time_sec         : out integer range 0 to 99;
            lose_condition   : in std_logic;
            board_is_valid   : in std_logic;
            balls_removed    : in integer range 0 to 99;
            timer_1sec       : in std_logic

        );
    
    end component;

    begin 

    -- Ball Shifter instantiation
    uut_ballshift: ball_shift_fsm
        port map (
            clk                 =>  clk,
            reset_n             => reset_n,
            board_array         => board_array,
            board_gen_is_valid  => board_is_valid,
            game_state          => game_state,
            lfsr_state          => lfsr_out,
            new_board_array     => new_board_array,
            lose_condition      => lose_condition,
            spawn_trigger       => spawn_trigger,
            last_position_index => last_position_index,
            ball_impact_pos     => ball_impact_pos,
            ball_impact         => ball_impact,
            match_found         => match_found,
            balls_removed_t     => balls_removed

        );

    -- LFSR generator instantiation
    uut_lfsr: lfsr_generator
        port map (
            clk                 => clk,
            reset_n             => reset_n,
            enable              => '1',
            seed_load           => '0',
            seed_in             => x"12345678",
            rand_out            => lfsr_out,
            rand_valid          => lfsr_valid
        );

    -- Board generator instantiation
    uut_board_gen: board_gen
        port map (
            clk                 => clk,
            reset_n             => reset_n,
            start_generation    => start_game,
            lfsr_state          => lfsr_out,
            random_mode         => random_mode,
            board_array         => board_array,
            game_state          => game_state,
            board_is_valid      => board_is_valid,
            last_position       => last_position_index

        );
    
    -- Main Game FSM instantiation``
    uut_game_fsm: game_fsm
        port map (
            clk                 => clk,
            reset_n             => reset_n,
            game_state          => game_state,
            score               => score,
            time_sec            => time_sec,
            lose_condition      => lose_condition,
            board_is_valid      => board_is_valid,
            balls_removed       => balls_removed,
            timer_1sec          => timer_1sec
        );

    u_ram: entity work.memory
        generic map (
            AddrWidth =>  5,
            DataWidth => 32
        )
        port map (
            clk       => clk,
            WrEN      => ram_we,
            RdEN      => ram_re,
            Addr      => ram_addr,
            dataout   => ram_rdata,
            datain    => ram_wdata
        );


    -- Clock 
    clk_process: process
    begin
        clk <= '0';
        wait for CLK_PERIOD/2;
        clk <= '1';
        wait for CLK_PERIOD/2;
    end process;
 
    -- Stimulus process
    stim_proc: process

    begin
        
        -- Reset
        reset_n <= '1';
        wait for CLK_PERIOD * 1;
        reset_n <= '0';
        wait for CLK_PERIOD * 1;
        reset_n <= '1';

        -- Test 1: Spawning & Shifting mechanism
        report "========================================";
        report "Test 1: Spawning & Shifting mechanism in";
        report "      normal mode with firing...         ";
        report  "            Game Number 1              ";
        report "========================================";
        
        random_mode <= '0'; 
        start_game <= '1';
        
        wait for CLK_PERIOD * 1.5;

        start_game <= '0';

        print_visual_board;

        wait for CLK_PERIOD * 40;

        ball_impact_pos <= (x => 0, y => 3, ball => (color => YELLOW));

        print_visual_board;

        wait until spawn_trigger = '1';
        wait for CLK_PERIOD * 2;
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';
        print_visual_board;

        wait until spawn_trigger = '1';

        wait for CLK_PERIOD * 5;

        ball_impact <= '1';

        print_visual_board;

        wait for CLK_PERIOD * 1.5;

        print_visual_board;

        wait for CLK_PERIOD * 1;

        ball_impact <= '0';

        wait for CLK_PERIOD * 50;

        print_visual_board;

        for i in 1 to 100 loop
            wait until spawn_trigger = '1' or lose_condition = '1';
            print_visual_board;

            if lose_condition = '1' then
                report "========================================";
                report "              Game Lost                 ";
                report "========================================";  
                exit;
            end if;

        end loop;

        wait for CLK_PERIOD * 2;


        -- Test 2: Spawning & Shifting mechanism with firing
        report "========================================";
        report "Test 2: Spawning & Shifting mechanism in";
        report "      random mode with firing...        ";
        report  "            Game Number 2              ";
        report "========================================";
        
        reset_n <= '0';
        wait for CLK_PERIOD * 2;

        reset_n <= '1';
        wait for CLK_PERIOD * 2;

        random_mode <= '1';
        wait for CLK_PERIOD * 3;

        start_game <= '1';
        wait for CLK_PERIOD * 2;

        start_game <= '0';
        wait for CLK_PERIOD * 40;

        print_visual_board;

        ball_impact_pos <= (x => 4, y => 1, ball => (color => BLUE));

        print_visual_board;


        wait until spawn_trigger = '1';
        wait for CLK_PERIOD * 2;
        print_visual_board;

        wait until spawn_trigger = '1';

        wait for CLK_PERIOD * 30;
        print_visual_board;

        ball_impact <= '1';

        print_visual_board;

        wait for CLK_PERIOD * 2;

        ball_impact <= '0';

        wait for CLK_PERIOD * 50;

        print_visual_board;

        for i in 1 to 100 loop
            wait until spawn_trigger = '1' or lose_condition = '1';
            print_visual_board;

            if lose_condition = '1' then
                report "========================================";
                report "              Game Lost                 ";
                report "========================================";  
                exit;
            end if;

        end loop;

        wait for CLK_PERIOD * 2;
        std.env.finish;

    end process;
    
end architecture;
