library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity reg_block is
	port (
		clk                       : in  std_logic;
		reset                     : in  std_logic; -- ACTIVE-HIGH

		avalon_slave_0_address    : in  std_logic_vector(1 downto 0);
      avalon_slave_0_read       : in  std_logic;
      avalon_slave_0_readdata   : out std_logic_vector(31 downto 0);

      avalon_slave_0_write      : in  std_logic;
      avalon_slave_0_writedata  : in  std_logic_vector(31 downto 0);

      avalon_slave_0_byteenable : in  std_logic_vector(3 downto 0);
      avalon_slave_0_waitrequest: out std_logic
	);
end entity reg_block;

architecture rtl of reg_block is

	--------------------------------------------------------------------
   -- Register 0: ID (read-only)
   -- "OSCO" = 0x4F53434F
   --------------------------------------------------------------------
   constant REG_ID        : std_logic_vector(31 downto 0) := x"4F53434F";

   --------------------------------------------------------------------
   -- Register 1: Control (read/write)
   -- bit0 = Start Acquisition
   -- bit1 = Single Capture
   -- bit2 = Reset Trigger
   --------------------------------------------------------------------
   signal REG_CTRL      : std_logic_vector(31 downto 0) := (others => '0');

   --------------------------------------------------------------------
   -- Register 2: Status (read-only)
   -- bit0 = Busy
   -- bit1 = Triggered
   -- bit2 = Acquisition Finished
   --------------------------------------------------------------------
   signal REG_STATUS    : std_logic_vector(31 downto 0) := (others => '0');

   --------------------------------------------------------------------
   -- Register 3: Trigger Level (read/write)
   --------------------------------------------------------------------
   signal REG_TRIGGERLV : std_logic_vector(31 downto 0) := (others => '0');

begin

	--------------------------------------------------------------------
   -- Always ready (no wait states)
   --------------------------------------------------------------------
   avalon_slave_0_waitrequest <= '0';

   --------------------------------------------------------------------
   -- READ LOGIC
   --------------------------------------------------------------------
   avalon_slave_0_readdata <=
		REG_ID        when avalon_slave_0_address = "00" and avalon_slave_0_read = '1' else
      REG_CTRL      when avalon_slave_0_address = "01" and avalon_slave_0_read = '1' else
      REG_STATUS    when avalon_slave_0_address = "10" and avalon_slave_0_read = '1' else
      REG_TRIGGERLV when avalon_slave_0_address = "11" and avalon_slave_0_read = '1' else
		(others => '0');

	--------------------------------------------------------------------
   -- WRITE LOGIC
   --------------------------------------------------------------------
   process(clk, reset)
   begin
		if reset = '1' then
			REG_CTRL      <= (others => '0');
			REG_TRIGGERLV <= (others => '0');
		elsif rising_edge(clk) then
			if avalon_slave_0_write = '1' then
				case avalon_slave_0_address is

					-- Control register @ 0x04
					when "01" =>
						REG_CTRL <= avalon_slave_0_writedata;

					-- Trigger Level register @ 0x0C
					when "11" =>
						REG_TRIGGERLV <= avalon_slave_0_writedata;

               when others =>
						null;
				end case;
			end if;
		end if;
	end process;

end architecture rtl;
