library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity sample_ram_bridge is
	port (
		----------------------------------------------------------------
		-- Clock / Reset
		----------------------------------------------------------------
		clk                       : in  std_logic;
		reset                     : in  std_logic; -- ACTIVE-HIGH

		----------------------------------------------------------------
      -- Avalon-MM slave interface
      ----------------------------------------------------------------
      avalon_slave_0_address    : in  std_logic_vector(1 downto 0);
      avalon_slave_0_read       : in  std_logic;
      avalon_slave_0_readdata   : out std_logic_vector(31 downto 0);

      avalon_slave_0_write      : in  std_logic;
      avalon_slave_0_writedata  : in  std_logic_vector(31 downto 0);

      avalon_slave_0_byteenable : in  std_logic_vector(3 downto 0);
      avalon_slave_0_waitrequest: out std_logic;

      ----------------------------------------------------------------
      -- FPGA-side Connection to sample RAM
      ----------------------------------------------------------------
      ram_rd_addr               : out std_logic_vector(9 downto 0);
      ram_rd_data               : in  std_logic_vector(11 downto 0)
	);
end entity;

architecture rtl of sample_ram_bridge is

	----------------------------------------------------------------
   -- Register holding requested sample address
   ----------------------------------------------------------------
   signal sample_index : std_logic_vector(9 downto 0) := (others => '0');

begin

	----------------------------------------------------------------
   -- Avalon is always ready
   ----------------------------------------------------------------
   avalon_slave_0_waitrequest <= '0';

   ----------------------------------------------------------------
   -- Connect requested address to RAM
   ----------------------------------------------------------------
   ram_rd_addr <= sample_index;

   ----------------------------------------------------------------
   -- Avalon READ logic
   --
   -- Address 0x04 returns RAM sample
   ----------------------------------------------------------------
   avalon_slave_0_readdata <=

		-- sample data register
      (31 downto 12 => '0') & ram_rd_data
			when avalon_slave_0_address = "01"
			and avalon_slave_0_read = '1'

		else

		-- return current sample index
		(31 downto 10 => '0') & sample_index
			when avalon_slave_0_address = "00"
			and avalon_slave_0_read = '1'

		else

			(others => '0');

	----------------------------------------------------------------
   -- Avalon WRITE logic
   --
   -- Address 0x00 sets RAM sample address
   ----------------------------------------------------------------
   process(clk, reset)
   begin
		if reset = '1' then
			sample_index <= (others => '0');
		elsif rising_edge(clk) then
			if avalon_slave_0_write = '1' then
				case avalon_slave_0_address is

					-- Sample index register
               when "00" =>
						sample_index <= avalon_slave_0_writedata(9 downto 0);

					when others =>
						null;
				end case;
			end if;
		end if;
	end process;

end architecture;