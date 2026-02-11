library ieee;

use ieee.std_logic_1164.all;
use work.game_types_pkg.all;
use ieee.numeric_std.all;
use work.board_pkg.all;


entity ball_shooting is

    port (
        clk           : in std_logic;
        reset_n       : in std_logic;
 
        lfsr_state    : in std_logic_vector(31 downto 0);
        game_state    : in game_state_t;
        shoot         : in std_logic;
        turn_left     : in std_logic;
        turn_right    : in std_logic;
        timer_1sec    : in std_logic;
        balls_removed : in integer range 0 to 99;
        board_changed : in std_logic;

        spawn_color  : out color_t;
        player_shot  : out std_logic; -- i added this because if the player shoots when the cannon could be in cooldown mode.
        degree_out   : out integer range -90 to 90;
        player_state_out : out player_state_t

    );
end entity;

architecture rtl of ball_shooting is
    
    signal deg_reg                : integer range -90 to 90 := 0;
     
    signal random_ball_color      : color_t; -- the ball that is randomly generated to shoot
    signal shoot_counter          : integer;
    signal can_shoot              : std_logic;

    signal balls_accumulated  : integer range 0 to 99 := 0;
    
    signal can_get_special        : std_logic; -- if 0 then the player can only achieve special 1, if 1 then player can only obtain special 2
    signal special_ball_2_granted : std_logic;
    signal special_ball_1_granted : std_logic;
    signal special_ball_reg       : color_t;

    -- fsm types
    signal player_state  : player_state_t;
    signal NEXT_STATE    : player_state_t;
        
begin

    player_state_out <= player_state;

    -- special ball 1: delete radius 3, special_ball 2: delete 6 balls before the impact
    -- grant the player special balls when they destroy 10 or 5 balls. -- *(10 balls for special 2 and 5 balls for special 1)
    special_ball: process(clk, reset_n)
    begin

        if reset_n = '0' then
            special_ball_2_granted <= '0';
            special_ball_1_granted <= '0';
            balls_accumulated <= 0;
            can_get_special <= '0';
            special_ball_reg <= NO_BALL;

        elsif rising_edge(clk) then
            
            
            if spawn_color = SPECIAL_1 or spawn_color = SPECIAL_2 then
                special_ball_reg <= NO_BALL;
            elsif special_ball_2_granted = '1' then
                special_ball_reg <= SPECIAL_2;
            elsif special_ball_1_granted = '1' then
                special_ball_reg <= SPECIAL_1;
            end if;

            if board_changed = '1' then
                balls_accumulated <= balls_accumulated + balls_removed;
            end if;

            if balls_accumulated >= 7 and can_get_special = '1' then
                special_ball_2_granted <= '1';
                balls_accumulated <= 0;
                can_get_special <= '0'; -- player now can get special 1

            elsif balls_accumulated >= 3 and can_get_special = '0' then
                special_ball_1_granted <= '1';
                balls_accumulated <= 0;
                can_get_special <= '1'; -- player now can get special 2

            else
                special_ball_2_granted <= '0';
                special_ball_1_granted <= '0';

            end if;
        end if;

    end process;

    -- Convert LFSR to color (0-4 maps to 5 colors)
    ball_color_rnd: process(lfsr_state)
        variable color_val : integer;
    begin
        color_val := to_integer(unsigned(lfsr_state(5 downto 0))) mod 5;
        case color_val is
            when 0 => random_ball_color      <= RED;
            when 1 => random_ball_color      <= BLUE;
            when 2 => random_ball_color      <= GREEN;
            when 3 => random_ball_color      <= YELLOW;
            when others => random_ball_color <= PURPLE;
        end case;
    end process;

    -- cooldown timer for shooting
    spawn_trig: process(timer_1sec, game_state)
    begin
        can_shoot <= '0';
        if game_state = Game then
            if timer_1sec = '1' then
                can_shoot <= '1';
            end if;
        end if;
    end process;

    ------------------------------------------------------------------
    -- Player FSM Transition
    ------------------------------------------------------------------

    fsm_change_process: process(game_state, can_shoot, shoot, player_state)
    begin
        NEXT_STATE <= player_state;

        case player_state is
            
            when IDLE => 
                if game_state = Game then
                    NEXT_STATE <= Waiting;
                else
                    NEXT_STATE <= IDLE;
                end if;
            when Waiting => 
                -- if can_shoot = '1' then
                    NEXT_STATE <= Ready;
                -- else
                    -- NEXT_STATE <= Waiting;
                -- end if;
            when Ready => 
                if shoot = '1' then
                    NEXT_STATE <= Fire; 
                else 
                    NEXT_STATE <= Ready;
                end if;

            when Fire => 
                NEXT_STATE <= Waiting;

            when others => 
                NEXT_STATE <= IDLE;
        end case;
    end process;

    -- clocked process
    fsm_clocked_process: process(clk, reset_n)
    begin
        if reset_n = '0'then
            player_state <= IDLE;
        
        elsif rising_edge(clk) then
            player_state <= NEXT_STATE;

            if NEXT_STATE = Ready and player_state = Waiting then
            
                if special_ball_reg = SPECIAL_1 or special_ball_reg = SPECIAL_2 then
                    spawn_color <= special_ball_reg;
                else
                    spawn_color <= random_ball_color;
                end if;
            end if;

            case NEXT_STATE is 
                when IDLE => 
                    player_shot <= '0';

                when Waiting =>
                    player_shot <= '0';

                when Ready => 
                    player_shot <= '0';

                when Fire => 
                    player_shot <= '1';

                when others => 
                    player_shot <= '0';

            end case;
        end if;
    end process;

    -- degree control process
    degree_chng_process: process(clk, reset_n)
    begin
        if reset_n = '0' then
            deg_reg <= 0;
            
        elsif rising_edge(clk) then
            if turn_left = '1' then
                if deg_reg > -90 then
                    deg_reg <= deg_reg - 5;
                end if;
            elsif turn_right = '1' then
                if deg_reg < 90 then
                    deg_reg <= deg_reg + 5;
                end if;
            end if;
        end if;
    end process;

    degree_out <= deg_reg;

end architecture;