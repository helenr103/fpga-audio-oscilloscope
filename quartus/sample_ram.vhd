-- sample_ram.vhd
-- Simple dual-read-port RAM, single clock:
-- one write port (acquisition),
-- one read port for VGA renderer,	
-- one read port for HPS bridge.															
-- Quartus infers an M10K block from this.
-- Read latency is 1 clock for both read ports.
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sample_ram is
  generic(
    ADDR_W : integer := 10;
    DATA_W : integer := 12
  );
  port(
    clk     : in  std_logic;
    we      : in  std_logic;
    wr_addr : in  std_logic_vector(ADDR_W-1 downto 0);
    wr_data : in  std_logic_vector(DATA_W-1 downto 0);
	 -- VGA renderer read port
    rd_addr : in  std_logic_vector(ADDR_W-1 downto 0);
    rd_data : out std_logic_vector(DATA_W-1 downto 0);
	 -- HPS bridge read port																
	 hps_rd_addr : in  std_logic_vector(ADDR_W-1 downto 0);
    hps_rd_data : out std_logic_vector(DATA_W-1 downto 0)
  );
end entity;

architecture rtl of sample_ram is
  type mem_t is array(0 to 2**ADDR_W - 1) of std_logic_vector(DATA_W-1 downto 0);
  signal mem : mem_t;
begin
  process(clk)
  begin
    if rising_edge(clk) then
      if we = '1' then
        mem(to_integer(unsigned(wr_addr))) <= wr_data;
      end if;
		
		-- VGA renderer read
      rd_data <= mem(to_integer(unsigned(rd_addr)));  -- 1-cycle registered read
		
		-- HPS bridge read																	
		hps_rd_data <= mem(to_integer(unsigned(hps_rd_addr)));
		
    end if;
  end process;
end architecture;
