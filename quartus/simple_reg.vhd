library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity simple_reg is
    port (
        clock_sink_clk            : in  std_logic;
        reset_sink_reset          : in  std_logic; -- active high; not used because this block stores nothing

        avalon_slave_0_address    : in  std_logic_vector(1 downto 0);
        avalon_slave_0_read       : in  std_logic;
        avalon_slave_0_readdata   : out std_logic_vector(31 downto 0);

        avalon_slave_0_write      : in  std_logic;
        avalon_slave_0_writedata  : in  std_logic_vector(31 downto 0);

        avalon_slave_0_byteenable : in  std_logic_vector(3 downto 0);
        avalon_slave_0_waitrequest: out std_logic
    );
end entity simple_reg;

architecture rtl of simple_reg is

    constant REG_A : std_logic_vector(31 downto 0) := x"00000041";

begin

    -- Always ready (no wait states)
    avalon_slave_0_waitrequest <= '0';

    -- Combinational read logic
    avalon_slave_0_readdata <= REG_A when avalon_slave_0_read = '1'
                               else (others => '0');

    -- Read-only test register: writes are ignored, but the Avalon-MM
    -- write ports are still required by the interface.

end architecture rtl;
