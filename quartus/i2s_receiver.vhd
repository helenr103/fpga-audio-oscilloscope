-- i2s_receiver.vhd
-- Oversampled I2S / left-justified receiver for the WM8731 running as I2S
-- MASTER (the CODEC drives BCLK and LRCK; these are FPGA inputs).
--
-- The CODEC's BCLK/LRCK are treated as asynchronous: all three serial inputs
-- are passed through synchronizers and BCLK edges are detected with the (much
-- faster) system clock. Configured for LEFT-JUSTIFIED data, so the MSB is valid
-- on the first BCLK rising edge after each LRCK transition.
--
-- Captures the LEFT channel once per frame (~fs). If your signal turns out to
-- be on the other channel, flip the "lrck_sync(2) = '1'" test below.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity i2s_receiver is
  generic(
    DATA_W : integer := 24
  );
  port(
    clk        : in  std_logic;     -- system clock (25 MHz), oversamples BCLK (~3 MHz)
    rst        : in  std_logic;
    aud_bclk   : in  std_logic;     -- bit clock      (from CODEC)
    aud_lrck   : in  std_logic;     -- ADC L/R clock  (from CODEC)
    aud_adcdat : in  std_logic;     -- ADC serial data(from CODEC)
    sample     : out std_logic_vector(DATA_W-1 downto 0);  -- signed left-channel word
    sample_vld : out std_logic                              -- 1-clk strobe per new sample
  );
end entity;

architecture rtl of i2s_receiver is
  signal bclk_sync : std_logic_vector(2 downto 0) := (others => '0');
  signal lrck_sync : std_logic_vector(2 downto 0) := (others => '0');
  signal dat_sync  : std_logic_vector(1 downto 0) := (others => '0');
  signal bclk_prev : std_logic := '0';
  signal lrck_prev : std_logic := '0';

  signal sr      : std_logic_vector(DATA_W-1 downto 0) := (others => '0');
  signal bitcnt  : integer range 0 to DATA_W := 0;
  signal capture : std_logic := '0';
  signal smp_r   : std_logic_vector(DATA_W-1 downto 0) := (others => '0');
  signal vld_r   : std_logic := '0';
begin
  sample     <= smp_r;
  sample_vld <= vld_r;

  process(clk)
    variable bclk_rise : boolean;
    variable lrck_edge : boolean;
  begin
    if rising_edge(clk) then
      vld_r <= '0';

      -- synchronizers and 1-cycle edge history
      bclk_sync <= bclk_sync(1 downto 0) & aud_bclk;
      lrck_sync <= lrck_sync(1 downto 0) & aud_lrck;
      dat_sync  <= dat_sync(0) & aud_adcdat;
      bclk_prev <= bclk_sync(2);
      lrck_prev <= lrck_sync(2);

      bclk_rise := (bclk_sync(2) = '1') and (bclk_prev = '0');
      lrck_edge := (lrck_sync(2) /= lrck_prev);

      if rst = '1' then
        capture <= '0';
        bitcnt  <= 0;
      else
        if lrck_edge then
          -- new channel slot begins; left-justified -> MSB on next BCLK rise
          if lrck_sync(2) = '1' then          -- left channel
            capture <= '1';
            bitcnt  <= 0;
          else
            capture <= '0';
          end if;
        elsif bclk_rise and (capture = '1') then
          if bitcnt < DATA_W then
            sr     <= sr(DATA_W-2 downto 0) & dat_sync(1);  -- shift in, MSB first
            bitcnt <= bitcnt + 1;
            if bitcnt = DATA_W-1 then
              smp_r   <= sr(DATA_W-2 downto 0) & dat_sync(1);
              vld_r   <= '1';
              capture <= '0';
            end if;
          end if;
        end if;
      end if;
    end if;
  end process;
end architecture;
