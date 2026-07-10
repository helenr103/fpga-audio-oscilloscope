-- renderer.vhd
-- Reads one sample per screen column from the sample buffer and draws a
-- connected (line-filled) waveform plus a graticule.
--
-- Pipeline: the address is issued combinationally from hcount; the M10K read
-- has 1 cycle latency; the VGA outputs are registered one more stage. All sync
-- signals (HS/VS/BLANK) are delayed by the same 2 cycles so the picture stays
-- aligned.
--
-- Vertical mapping: sample (0..4095) is right-shifted by (3 + vsel), recentred
-- on mid-scale (2048), and placed about screen-centre row 240, then clamped to
-- the visible 0..479 range. Larger vsel -> smaller trace (more "volts/div").
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity renderer is
  generic(
    ADDR_W : integer := 10
  );
  port(
    clk         : in  std_logic;             -- 25 MHz pixel clock
    -- from vga_sync (undelayed)
    hcount      : in  unsigned(9 downto 0);
    vcount      : in  unsigned(9 downto 0);
    h_active    : in  std_logic;
    v_active    : in  std_logic;
    hsync       : in  std_logic;
    vsync       : in  std_logic;
    -- vertical scale select: 0..3 -> shift 3..6
    vsel        : in  std_logic_vector(1 downto 0);
    -- sample RAM read port
    disp_start  : in  std_logic_vector(ADDR_W-1 downto 0);
    rd_addr     : out std_logic_vector(ADDR_W-1 downto 0);
    rd_data     : in  std_logic_vector(11 downto 0);
    -- VGA outputs (registered, 2-cycle pipeline)
    vga_r       : out std_logic_vector(7 downto 0);
    vga_g       : out std_logic_vector(7 downto 0);
    vga_b       : out std_logic_vector(7 downto 0);
    vga_hs      : out std_logic;
    vga_vs      : out std_logic;
    vga_blank_n : out std_logic
  );
end entity;

architecture rtl of renderer is
  constant CENTER_Y : integer := 240;

  -- stage A (1-cycle delayed) copies of the sync signals
  signal hc_a, vc_a : unsigned(9 downto 0) := (others => '0');
  signal ha_a, va_a : std_logic := '0';
  signal hs_a, vs_a : std_logic := '1';

  signal y_prev : integer range 0 to 511 := CENTER_Y;
begin
  -- issue the RAM read for the current column (combinational address)
  rd_addr <= std_logic_vector(unsigned(disp_start) + hcount(ADDR_W-1 downto 0));

  process(clk)
    variable shift     : integer range 0 to 31;
    variable scaled    : integer range 0 to 4095;
    variable mid       : integer range 0 to 4095;
    variable centered  : integer range -4096 to 4095;
    variable y_raw     : integer range -4096 to 4095;
    variable y_cur     : integer range 0 to 511;
    variable lo, hi    : integer range 0 to 511;
    variable on_trace  : boolean;
    variable on_grid   : boolean;
    variable on_center : boolean;
  begin
    if rising_edge(clk) then
      -- stage A: register sync signals to align with the RAM data
      hc_a <= hcount;   vc_a <= vcount;
      ha_a <= h_active; va_a <= v_active;
      hs_a <= hsync;    vs_a <= vsync;

      -- map the sample (valid this cycle, for column hc_a) to a screen Y
      shift    := 3 + to_integer(unsigned(vsel));
      scaled   := to_integer(shift_right(unsigned(rd_data), shift));
      mid      := to_integer(shift_right(to_unsigned(2048, 12), shift));
      centered := scaled - mid;
      y_raw    := CENTER_Y - centered;
      if    y_raw < 0   then y_cur := 0;
      elsif y_raw > 479 then y_cur := 479;
      else  y_cur := y_raw; end if;

      -- connected trace: fill between previous column's Y and this column's Y
      if hc_a = 0 then
        lo := y_cur; hi := y_cur;          -- suppress wrap line at the left edge
      elsif y_prev <= y_cur then
        lo := y_prev; hi := y_cur;
      else
        lo := y_cur;  hi := y_prev;
      end if;

      on_trace  := (to_integer(vc_a) >= lo) and (to_integer(vc_a) <= hi);
      on_grid   := (hc_a(5 downto 0) = "000000") or (vc_a(5 downto 0) = "000000");
      on_center := (hc_a = 320) or (vc_a = 240);

      -- stage B: registered VGA outputs
      if (ha_a = '1') and (va_a = '1') then
        if on_trace then
          vga_r <= x"00"; vga_g <= x"FF"; vga_b <= x"00";   -- green trace
        elsif on_center then
          vga_r <= x"40"; vga_g <= x"40"; vga_b <= x"40";   -- centre cross
        elsif on_grid then
          vga_r <= x"20"; vga_g <= x"20"; vga_b <= x"20";   -- dim graticule
        else
          vga_r <= x"00"; vga_g <= x"00"; vga_b <= x"00";   -- background
        end if;
      else
        vga_r <= x"00"; vga_g <= x"00"; vga_b <= x"00";
      end if;

      vga_hs      <= hs_a;
      vga_vs      <= vs_a;
      vga_blank_n <= ha_a and va_a;

      -- remember this column's Y for the next column (visible region only)
      if ha_a = '1' then
        y_prev <= y_cur;
      end if;
    end if;
  end process;
end architecture;
