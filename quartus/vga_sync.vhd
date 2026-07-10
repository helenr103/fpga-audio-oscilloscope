-- vga_sync.vhd
-- 640x480 @ 60 Hz timing generator (industry-standard 800x525 total).
-- Pixel clock is nominally 25.175 MHz; we run it at 25.0 MHz (CLOCK_50/2),
-- which is well within VGA tolerance and locks on every monitor.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity vga_sync is
  port(
    clk      : in  std_logic;             -- 25 MHz pixel clock
    rst      : in  std_logic;             -- synchronous reset, active high
    hcount   : out unsigned(9 downto 0);  -- 0..799
    vcount   : out unsigned(9 downto 0);  -- 0..524
    h_active : out std_logic;             -- '1' inside visible 640 columns
    v_active : out std_logic;             -- '1' inside visible 480 rows
    hsync    : out std_logic;             -- active low
    vsync    : out std_logic              -- active low
  );
end entity;

architecture rtl of vga_sync is
  constant H_VISIBLE : integer := 640;
  constant H_FRONT   : integer := 16;
  constant H_SYNC    : integer := 96;
  constant H_TOTAL   : integer := 800;
  constant V_VISIBLE : integer := 480;
  constant V_FRONT   : integer := 10;
  constant V_SYNC    : integer := 2;
  constant V_TOTAL   : integer := 525;

  signal h : unsigned(9 downto 0) := (others => '0');
  signal v : unsigned(9 downto 0) := (others => '0');
begin
  process(clk)
  begin
    if rising_edge(clk) then
      if rst = '1' then
        h <= (others => '0');
        v <= (others => '0');
      else
        if h = H_TOTAL - 1 then
          h <= (others => '0');
          if v = V_TOTAL - 1 then
            v <= (others => '0');
          else
            v <= v + 1;
          end if;
        else
          h <= h + 1;
        end if;
      end if;
    end if;
  end process;

  hcount   <= h;
  vcount   <= v;
  h_active <= '1' when h < H_VISIBLE else '0';
  v_active <= '1' when v < V_VISIBLE else '0';
  hsync <= '0' when (h >= H_VISIBLE + H_FRONT) and (h < H_VISIBLE + H_FRONT + H_SYNC) else '1';
  vsync <= '0' when (v >= V_VISIBLE + V_FRONT) and (v < V_VISIBLE + V_FRONT + V_SYNC) else '1';
end architecture;
