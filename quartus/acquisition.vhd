-- acquisition.vhd
-- Trigger detection + acquisition into a circular sample buffer.
--
-- Continuously writes incoming samples into a 1024-deep ring. On a qualifying
-- edge (after enough pre-trigger samples), it records the trigger address,
-- captures POST more samples, then holds. An auto-trigger timeout guarantees
-- the display still refreshes when there is no clean edge.
--
-- The renderer reads a 640-sample window starting at (trig_addr - PRE), so the
-- trigger point lands at screen column PRE (= 320, the centre).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity acquisition is
  generic(
    ADDR_W : integer := 10;    -- 1024-sample buffer
    PRE    : integer := 320;   -- pre-trigger samples (trigger at column 320)
    POST   : integer := 512;   -- post-trigger samples to capture
    AUTO   : integer := 4096   -- auto-trigger timeout in samples
  );
  port(
    clk         : in  std_logic;
    rst         : in  std_logic;
    sample      : in  std_logic_vector(11 downto 0);
    sample_vld  : in  std_logic;
    trig_level  : in  std_logic_vector(11 downto 0);
    trig_rising : in  std_logic;   -- '1' = rising edge, '0' = falling edge
    run         : in  std_logic;   -- '1' = free-running, '0' = single-shot
    rearm       : in  std_logic;   -- 1-clk pulse: arm one capture in single-shot mode
    -- RAM write port
    wr_en       : out std_logic;
    wr_addr     : out std_logic_vector(ADDR_W-1 downto 0);
    wr_data     : out std_logic_vector(11 downto 0);
    -- display window start, for the renderer
    disp_start  : out std_logic_vector(ADDR_W-1 downto 0);
    -- status
    armed       : out std_logic;
    triggered   : out std_logic
  );
end entity;

architecture rtl of acquisition is
  type state_t is (S_FILL, S_POST, S_HOLD);
  signal state    : state_t := S_FILL;
  signal waddr    : unsigned(ADDR_W-1 downto 0) := (others => '0');
  signal prev     : unsigned(11 downto 0) := (others => '0');
  signal prefill  : integer range 0 to AUTO := 0;
  signal postcnt  : integer range 0 to POST := 0;
  signal trigaddr : unsigned(ADDR_W-1 downto 0) := (others => '0');
  signal single   : std_logic := '0';
  signal we_r     : std_logic := '0';
begin
  wr_en      <= we_r;
  wr_addr    <= std_logic_vector(waddr);
  wr_data    <= sample;
  disp_start <= std_logic_vector(trigaddr - to_unsigned(PRE, ADDR_W));
  armed      <= '1' when state = S_FILL else '0';
  triggered  <= '1' when state = S_POST else '0';

  process(clk)
    variable curr       : unsigned(11 downto 0);
    variable edge       : boolean;
    variable allow_trig : boolean;
  begin
    if rising_edge(clk) then
      we_r <= '0';                       -- default: no write this cycle

      if rst = '1' then
        state   <= S_FILL;
        waddr   <= (others => '0');
        prefill <= 0;
        postcnt <= 0;
        single  <= '0';
      else
        if rearm = '1' then
          single <= '1';                 -- latch a single-shot request
        end if;

        curr := unsigned(sample);
        if trig_rising = '1' then
          edge := (prev <  unsigned(trig_level)) and (curr >= unsigned(trig_level));
        else
          edge := (prev >= unsigned(trig_level)) and (curr <  unsigned(trig_level));
        end if;
        allow_trig := (run = '1') or (single = '1');

        case state is

          when S_FILL =>
            if sample_vld = '1' then
              we_r  <= '1';                -- write sample into the ring
              waddr <= waddr + 1;
              prev  <= curr;
              if prefill < AUTO then
                prefill <= prefill + 1;
              end if;
              -- fire once enough pre-trigger samples exist, on an edge or auto-timeout
              if (prefill >= PRE) and allow_trig and
                 (edge or (prefill >= AUTO - 1)) then
                trigaddr <= waddr;         -- address of the triggering sample
                postcnt  <= 0;
                state    <= S_POST;
              end if;
            end if;

          when S_POST =>
            if sample_vld = '1' then
              we_r  <= '1';
              waddr <= waddr + 1;
              prev  <= curr;
              if postcnt = POST - 1 then
                state <= S_HOLD;
              else
                postcnt <= postcnt + 1;
              end if;
            end if;

          when S_HOLD =>
            -- frame frozen and on display
            if run = '1' then
              prefill <= 0;
              state   <= S_FILL;           -- free-running: capture again
            else
              single <= '0';               -- single shot consumed
              if rearm = '1' then
                single  <= '1';
                prefill <= 0;
                state   <= S_FILL;
              end if;
            end if;

        end case;
      end if;
    end if;
  end process;
end architecture;
