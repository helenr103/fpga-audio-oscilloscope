-- audio_scope_top.vhd
-- DE1-SoC audio oscilloscope. Input comes from the Wolfson WM8731 24-bit CODEC
-- (line-in by default) instead of the LTC2308.
--
-- Clocking (no PLL): CLOCK_50 -> clk25 (/2, system + VGA pixel clock)
--                              -> AUD_XCK (/4 = 12.5 MHz, CODEC master clock)
-- The WM8731 is the I2S master (it generates BCLK/LRCK); the FPGA configures it
-- over I2C and receives the audio stream. Effective sample rate ~= 48.8 kHz
-- (12.5 MHz / 256). Audio samples are signed; they are recentred to feed the
-- existing unsigned-centred 12-bit acquisition/render datapath.
--
-- Controls (unchanged from the LTC2308 version):
--   SW0 run/hold | SW1 edge (0 rising) | SW7..2 trigger level | SW9..8 gain
--   KEY0 single/re-arm | KEY3 reset
--   LEDR0 run | LEDR1 armed | LEDR2 triggered | LEDR9 codec configured
--   HEX2..0 latest sample | HEX5..3 trigger level
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

library hps_system;

entity audio_scope_top is
  port(
    CLOCK_50      : in    std_logic;
    KEY           : in    std_logic_vector(3 downto 0);   -- active low
    SW            : in    std_logic_vector(9 downto 0);
    LEDR          : out   std_logic_vector(9 downto 0);
    HEX0          : out   std_logic_vector(6 downto 0);
    HEX1          : out   std_logic_vector(6 downto 0);
    HEX2          : out   std_logic_vector(6 downto 0);
    HEX3          : out   std_logic_vector(6 downto 0);
    HEX4          : out   std_logic_vector(6 downto 0);
    HEX5          : out   std_logic_vector(6 downto 0);
    -- VGA (ADV7123)
    VGA_R         : out   std_logic_vector(7 downto 0);
    VGA_G         : out   std_logic_vector(7 downto 0);
    VGA_B         : out   std_logic_vector(7 downto 0);
    VGA_HS        : out   std_logic;
    VGA_VS        : out   std_logic;
    VGA_BLANK_N   : out   std_logic;
    VGA_SYNC_N    : out   std_logic;
    VGA_CLK       : out   std_logic;
    -- Audio CODEC (WM8731)
    AUD_XCK       : out   std_logic;   -- master clock to CODEC (12.5 MHz)
    AUD_BCLK      : in    std_logic;   -- bit clock      (CODEC master)
    AUD_ADCLRCK   : in    std_logic;   -- ADC L/R clock  (CODEC master)
    AUD_ADCDAT    : in    std_logic;   -- ADC serial data
    AUD_DACDAT    : out   std_logic;   -- DAC serial data (line-out echo)
    -- I2C control bus (shared audio/TV; FPGA owns it by default)
    FPGA_I2C_SCLK : out   std_logic;
    FPGA_I2C_SDAT : inout std_logic;
	 -- NEW HPS DDR3 interface
    HPS_DDR_ADDR       : out std_logic_vector(12 downto 0);
    HPS_DDR_BA         : out std_logic_vector(2 downto 0);
    HPS_DDR_CK         : out std_logic;
    HPS_DDR_CK_N       : out std_logic;
    HPS_DDR_CKE        : out std_logic;
    HPS_DDR_CS_N       : out std_logic;
    HPS_DDR_RAS_N      : out std_logic;
    HPS_DDR_CAS_N      : out std_logic;
    HPS_DDR_WE_N       : out std_logic;
    HPS_DDR_RESET_N    : out std_logic;
    HPS_DDR_DQ         : inout std_logic_vector(7 downto 0);
    HPS_DDR_DQS        : inout std_logic;
    HPS_DDR_DQS_N      : inout std_logic;
    HPS_DDR_ODT        : out std_logic;
    HPS_DDR_DM         : out std_logic;
    HPS_DDR_RZQ        : in std_logic
  );
end entity;

architecture rtl of audio_scope_top is
  signal clk25 : std_logic := '0';
  signal xck   : std_logic := '0';
  signal rst   : std_logic;

  -- vga
  signal hcount, vcount                   : unsigned(9 downto 0);
  signal h_active, v_active, hsync, vsync : std_logic;

  -- audio
  signal aud_sample : std_logic_vector(23 downto 0);
  signal aud_vld    : std_logic;
  signal sample12   : std_logic_vector(11 downto 0);
  signal codec_done : std_logic;

  -- acquisition <-> ram
  signal wr_en            : std_logic;
  signal wr_addr          : std_logic_vector(9 downto 0);
  signal wr_data          : std_logic_vector(11 downto 0);
  signal disp_start       : std_logic_vector(9 downto 0);
  signal armed, triggered : std_logic;

  -- ram read
  signal rd_addr : std_logic_vector(9 downto 0);
  signal rd_data : std_logic_vector(11 downto 0);
  
  -- HPS sample RAM bridge																	
  signal hps_ram_addr : std_logic_vector(9 downto 0);
  signal hps_ram_data : std_logic_vector(11 downto 0);

  -- controls
  signal sw_s          : std_logic_vector(9 downto 0);
  signal key_s         : std_logic_vector(3 downto 0);
  signal key0_d        : std_logic;
  signal rearm         : std_logic;
  signal trig_rising_s : std_logic;
  signal trig_level    : std_logic_vector(11 downto 0);
  signal latest        : std_logic_vector(11 downto 0);
begin
  -- ---- clocks (no PLL) ----
  process(CLOCK_50)
  begin
    if rising_edge(CLOCK_50) then
      clk25 <= not clk25;            -- 25 MHz
    end if;
  end process;

  process(clk25)
  begin
    if rising_edge(clk25) then
      xck <= not xck;                -- 12.5 MHz
    end if;
  end process;

  AUD_XCK    <= xck;
  AUD_DACDAT <= AUD_ADCDAT;          -- pass input straight to line-out (monitor)

  -- ---- reset (hold KEY3) ----
  rst <= not KEY(3);

  -- ---- input synchronizers ----
  process(clk25)
  begin
    if rising_edge(clk25) then
      sw_s   <= SW;
      key_s  <= KEY;
      key0_d <= key_s(0);
    end if;
  end process;

  rearm <= '1' when (key0_d = '1' and key_s(0) = '0') else '0';

  trig_level    <= sw_s(7 downto 2) & "000000";
  trig_rising_s <= not sw_s(1);

  -- recentre signed audio to unsigned-centred 12-bit (0 V -> 0x800 = screen centre)
  sample12 <= (not aud_sample(23)) & aud_sample(22 downto 12);

  -- ---- VGA timing ----
  u_vga : entity work.vga_sync
    port map(clk => clk25, rst => rst,
             hcount => hcount, vcount => vcount,
             h_active => h_active, v_active => v_active,
             hsync => hsync, vsync => vsync);

  -- ---- WM8731 I2C configuration (one-shot at start-up) ----
  u_cfg : entity work.wm8731_config
    generic map(CLK_HZ => 25000000, SCL_HZ => 100000)
    port map(clk => clk25, rst => rst,
             i2c_sclk => FPGA_I2C_SCLK, i2c_sdat => FPGA_I2C_SDAT,
             done => codec_done);

  -- ---- I2S receiver (left channel) ----
  u_i2s : entity work.i2s_receiver
    generic map(DATA_W => 24)
    port map(clk => clk25, rst => rst,
             aud_bclk => AUD_BCLK, aud_lrck => AUD_ADCLRCK, aud_adcdat => AUD_ADCDAT,
             sample => aud_sample, sample_vld => aud_vld);

  -- latch most recent sample for the 7-seg display
  process(clk25)
  begin
    if rising_edge(clk25) then
      if aud_vld = '1' then
        latest <= sample12;
      end if;
    end if;
  end process;

  -- ---- acquisition + trigger ----
  u_acq : entity work.acquisition
    port map(clk => clk25, rst => rst,
             sample => sample12, sample_vld => aud_vld,
             trig_level => trig_level, trig_rising => trig_rising_s,
             run => sw_s(0), rearm => rearm,
             wr_en => wr_en, wr_addr => wr_addr, wr_data => wr_data,
             disp_start => disp_start, armed => armed, triggered => triggered);

  -- ---- sample buffer ----
  u_ram : entity work.sample_ram
    generic map(ADDR_W => 10, DATA_W => 12)
    port map(clk => clk25,
             we => wr_en, wr_addr => wr_addr, wr_data => wr_data,
				 
				 -- VGA renderer
             rd_addr => rd_addr, rd_data => rd_data,
				 
				 -- HPS bridge																		
				 hps_rd_addr => hps_ram_addr, hps_rd_data => hps_ram_data);

  -- ---- renderer ----
  u_ren : entity work.renderer
    generic map(ADDR_W => 10)
    port map(clk => clk25,
             hcount => hcount, vcount => vcount,
             h_active => h_active, v_active => v_active,
             hsync => hsync, vsync => vsync,
             vsel => sw_s(9 downto 8),
             disp_start => disp_start, rd_addr => rd_addr, rd_data => rd_data,
             vga_r => VGA_R, vga_g => VGA_G, vga_b => VGA_B,
             vga_hs => VGA_HS, vga_vs => VGA_VS, vga_blank_n => VGA_BLANK_N);

  VGA_SYNC_N <= '0';
  VGA_CLK    <= clk25;

  -- ---- 7-segment ----
  u_h0 : entity work.seg7 port map(val => latest(3 downto 0),     seg => HEX0);
  u_h1 : entity work.seg7 port map(val => latest(7 downto 4),     seg => HEX1);
  u_h2 : entity work.seg7 port map(val => latest(11 downto 8),    seg => HEX2);
  u_h3 : entity work.seg7 port map(val => trig_level(3 downto 0), seg => HEX3);
  u_h4 : entity work.seg7 port map(val => trig_level(7 downto 4), seg => HEX4);
  u_h5 : entity work.seg7 port map(val => trig_level(11 downto 8),seg => HEX5);

  -- ---- status LEDs ----
  LEDR(0)          <= sw_s(0);
  LEDR(1)          <= armed;
  LEDR(2)          <= triggered;
  LEDR(8 downto 3) <= (others => '0');
  LEDR(9)          <= codec_done;
  
  -- ---- HPS system ----
  hps_inst : entity hps_system.hps_system
    port map(
		-- Clock
      clk_clk => CLOCK_50,
      -- DDR3 memory connections
      memory_mem_a       => HPS_DDR_ADDR,
      memory_mem_ba      => HPS_DDR_BA,
      memory_mem_ck      => HPS_DDR_CK,
      memory_mem_ck_n    => HPS_DDR_CK_N,
      memory_mem_cke     => HPS_DDR_CKE,
      memory_mem_cs_n    => HPS_DDR_CS_N,
      memory_mem_ras_n   => HPS_DDR_RAS_N,
      memory_mem_cas_n   => HPS_DDR_CAS_N,
      memory_mem_we_n    => HPS_DDR_WE_N,
      memory_mem_reset_n => HPS_DDR_RESET_N,
      memory_mem_dq      => HPS_DDR_DQ,
      memory_mem_dqs     => HPS_DDR_DQS,
      memory_mem_dqs_n   => HPS_DDR_DQS_N,
      memory_mem_odt     => HPS_DDR_ODT,
      memory_mem_dm      => HPS_DDR_DM,
      memory_oct_rzqin   => HPS_DDR_RZQ,
		
		-- sample RAM bridge interface													
		sample_ram_bridge_0_ram_interface_ram_rd_addr => hps_ram_addr,
		sample_ram_bridge_0_ram_interface_ram_rd_data => hps_ram_data
	);

  
end architecture;
