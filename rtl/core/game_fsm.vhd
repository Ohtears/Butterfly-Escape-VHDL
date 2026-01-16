library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

use work.game_types_pkg.all;
use work.board_pkg.all;

entity game_fsm is
    port (
        clk        : in  std_logic;
        reset_n    : in  std_logic;

        start_p    : in  std_logic;
        turn_left  : in  std_logic;
        turn_right : in  std_logic;
        shoot_p    : in  std_logic;

        -- spiral_path_s : out spiral_path_t;
        -- path_lookup_s : out path_lookup_t;

        game_state : out game_state_t;
        degree     : out integer range -90 to 90;
        score      : out integer range 0 to 99;
        time_sec   : out integer range 0 to 99
    );
end entity;

architecture rtl of game_fsm is

    signal state      : game_state_t := Init;
    signal deg_reg    : integer range -90 to 90 := 0;
    signal score_reg  : integer range 0 to 99 := 0;
    signal time_reg   : integer range 0 to 99 := 0;

    -- 1 Hz timer (50 MHz)
    signal sec_cnt    : unsigned(25 downto 0) := (others => '0');
    signal sec_tick   : std_logic := '0';

    signal write_enable_memory : std_logic;
    signal read_enable_memory  : std_logic;
    signal address_memory      : std_logic_vector(7 downto 0);
    signal data_bus_memory     : std_logic_vector(7 downto 0);


    memory: entity work.data_mem
        port map (
            clk  => clk,
            CS   => '1',
            WrEN   => write_enable_memory,
            RdEn => read_enable_memory,         
            Addr  => address_memory,                        
            Data => data_bus_memory
        );

begin
    ------------------------------------------------------------------
    -- 1 second tick
    ------------------------------------------------------------------
    process(clk, reset_n)
    begin
        if reset_n = '0' then
            sec_cnt  <= (others => '0');
            sec_tick <= '0';
        elsif rising_edge(clk) then
            if sec_cnt = 49_999_999 then
                sec_cnt  <= (others => '0');
                sec_tick <= '1';
            else
                sec_cnt  <= sec_cnt + 1;
                sec_tick <= '0';
            end if;
        end if;
    end process;

    ------------------------------------------------------------------
    -- FSM + game logic
    ------------------------------------------------------------------
    process(clk, reset_n)
    variable SPIRAL_PATH : spiral_path_t;
    variable PATH_LOOKUP : path_lookup_t;
    begin
        if reset_n = '0' then
            state     <= Init;
            deg_reg   <= 0;
            score_reg <= 0;
            time_reg  <= 0;

        elsif rising_edge(clk) then

            case state is

                ------------------------------------------------------
                when Init =>
                    deg_reg   <= 0;
                    score_reg <= 0;
                    time_reg  <= 0;
                  
                    if start_p = '1' then
                        state <= Game;
                        SPIRAL_PATH := generate_spiral_path;
                        PATH_LOOKUP := generate_path_lookup(SPIRAL_PATH);
                        
                    end if;
                    
                    ------------------------------------------------------
                when Game =>
                    -- Degree control
                    if turn_left = '1' and deg_reg > -90 then
                        deg_reg <= deg_reg - 5;
                    elsif turn_right = '1' and deg_reg < 90 then
                        deg_reg <= deg_reg + 5;
                    end if;

                    -- Score
                    if shoot_p = '1' then
                        score_reg <= score_reg + 2;
                    end if;

                    -- Time
                    if sec_tick = '1' then
                        time_reg <= time_reg + 1;
                    end if;

                    -- Transitions
                    if score_reg >= 10 then
                        state <= Win;
                    elsif time_reg >= 10 then
                        state <= Lose;
                    end if;

                ------------------------------------------------------
                when Win =>
                    state <= Win;

                ------------------------------------------------------
                when Lose =>
                    state <= Lose;

            end case;
        end if;
        -- spiral_path_s <= SPIRAL_PATH;
        -- path_lookup_s <= PATH_LOOKUP;
    end process;

    ------------------------------------------------------------------
    -- Outputs
    ------------------------------------------------------------------
    game_state <= state;
    degree     <= deg_reg;
    score      <= score_reg;
    time_sec   <= time_reg;

end architecture;
