library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity simple_reg is
	port (
		-- Clock interface
		clock_sink_clk    : in  std_logic;
      
		-- Reset interface
		reset_sink_reset  : in  std_logic; -- previously called reset_n (active low)

		-- Avalon-MM slave interface
      avalon_slave_0_address  : in  std_logic_vector(1 downto 0);
      avalon_slave_0_read     : in  std_logic;
      avalon_slave_0_readdata : out std_logic_vector(31 downto 0)
	);
end entity simple_reg;

architecture rtl of simple_reg is

	-- Constant value returned to the HPS
	constant REG_A : std_logic_vector(31 downto 0) := x"00000041"; -- ASCII 'A'

begin

	process(clock_sink_clk)
   begin
		if rising_edge(clock_sink_clk) then

			if reset_sink_reset = '0' then
				avalon_slave_0_readdata <= (others => '0');

         elsif avalon_slave_0_read = '1' then
				avalon_slave_0_readdata <= REG_A;

         else
				avalon_slave_0_readdata <= (others => '0');
         end if;

		end if;
	end process;

end architecture rtl;