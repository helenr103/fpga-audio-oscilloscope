-- wm8731_config.vhd
-- One-shot I2C master that programs the WM8731 audio CODEC at start-up, then
-- idles with 'done' high. Open-drain SDA (driven low or released to the board
-- pull-up). ACK from the CODEC is clocked but not checked, which is fine for a
-- fixed init sequence.
--
-- WM8731 control write = device address (0x34) + 2 bytes:
--   byte1 = {7-bit register address, data bit 8}
--   byte2 = data bits 7..0
-- Stored here as 16-bit words: regaddr(15..9) & data(8..0).
--
-- Default config: LINE-IN -> ADC, CODEC as I2S master, left-justified, 24-bit,
-- normal mode 256fs, line-out (DAC) enabled. To use the MICROPHONE instead,
-- change R4 from 0x0812 to 0x0815 (INSEL=1, mic unmuted, mic boost on).
library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity wm8731_config is
  generic(
    CLK_HZ : integer := 25000000;
    SCL_HZ : integer := 100000
  );
  port(
    clk      : in    std_logic;
    rst      : in    std_logic;
    i2c_sclk : out   std_logic;
    i2c_sdat : inout std_logic;
    done     : out   std_logic
  );
end entity;

architecture rtl of wm8731_config is
  constant DEV_ADDR : std_logic_vector(7 downto 0) := x"34";  -- WM8731 write addr (0x1A<<1)
  constant N        : integer := 11;

  type rom_t is array(0 to N-1) of std_logic_vector(15 downto 0);
  constant ROM : rom_t := (
    x"1E00",  -- R15 reset
    x"0017",  -- R0  left line in,  0 dB, unmuted
    x"0217",  -- R1  right line in, 0 dB, unmuted
    x"0479",  -- R2  left headphone out
    x"0679",  -- R3  right headphone out
    x"0812",  -- R4  analog path: line-in -> ADC, mic muted, DAC enabled
    x"0A00",  -- R5  digital path
    x"0C00",  -- R6  power down: everything on
    x"0E49",  -- R7  format: master, left-justified, 24-bit
    x"1000",  -- R8  sampling: normal mode, 256fs
    x"1201"   -- R9  active
  );

  constant QUARTER : integer := CLK_HZ / (4 * SCL_HZ);

  type state_t is (S_IDLE, S_START, S_BYTE, S_ACK, S_NEXTBYTE, S_STOP, S_DONE);
  signal state    : state_t := S_IDLE;
  signal qcnt     : integer range 0 to QUARTER-1 := 0;
  signal phase    : integer range 0 to 3 := 0;
  signal bit_idx  : integer range 0 to 7 := 0;
  signal byte_idx : integer range 0 to 2 := 0;
  signal entry    : integer range 0 to N := 0;
  signal cur_byte : std_logic_vector(7 downto 0) := (others => '0');

  signal scl_r   : std_logic := '1';
  signal sda_low : std_logic := '0';     -- '1' -> drive SDA low, '0' -> release (Z)
  signal done_r  : std_logic := '0';

  function sel_byte(e : integer; b : integer) return std_logic_vector is
  begin
    if    b = 0 then return DEV_ADDR;
    elsif b = 1 then return ROM(e)(15 downto 8);
    else            return ROM(e)(7 downto 0);
    end if;
  end function;
begin
  i2c_sclk <= scl_r;
  i2c_sdat <= '0' when sda_low = '1' else 'Z';
  done     <= done_r;

  process(clk)
    variable q_tick : boolean;
  begin
    if rising_edge(clk) then
      if rst = '1' then
        state    <= S_IDLE;
        qcnt     <= 0;
        phase    <= 0;
        bit_idx  <= 0;
        byte_idx <= 0;
        entry    <= 0;
        scl_r    <= '1';
        sda_low  <= '0';
        done_r   <= '0';
      else
        q_tick := false;
        if qcnt = QUARTER-1 then
          qcnt   <= 0;
          q_tick := true;
        else
          qcnt <= qcnt + 1;
        end if;

        case state is

          when S_IDLE =>
            scl_r   <= '1';
            sda_low <= '0';
            if q_tick then
              cur_byte <= sel_byte(entry, 0);
              byte_idx <= 0;
              phase    <= 0;
              state    <= S_START;
            end if;

          when S_START =>                       -- SDA high->low while SCL high
            if q_tick then
              case phase is
                when 0 => sda_low <= '0'; scl_r <= '1'; phase <= 1;
                when 1 => sda_low <= '1'; scl_r <= '1'; phase <= 2;
                when others =>
                  scl_r   <= '0';
                  bit_idx <= 0;
                  phase   <= 0;
                  state   <= S_BYTE;
              end case;
            end if;

          when S_BYTE =>
            if q_tick then
              case phase is
                when 0 =>                        -- SCL low: present bit (MSB first)
                  scl_r   <= '0';
                  sda_low <= not cur_byte(7 - bit_idx);
                  phase   <= 1;
                when 1 => scl_r <= '1'; phase <= 2;  -- SCL high
                when 2 => scl_r <= '1'; phase <= 3;  -- hold high (slave samples)
                when others =>
                  scl_r <= '0';
                  if bit_idx = 7 then
                    phase <= 0;
                    state <= S_ACK;
                  else
                    bit_idx <= bit_idx + 1;
                    phase   <= 0;
                  end if;
              end case;
            end if;

          when S_ACK =>                          -- release SDA, clock 1 bit (ack ignored)
            if q_tick then
              case phase is
                when 0 => scl_r <= '0'; sda_low <= '0'; phase <= 1;
                when 1 => scl_r <= '1';                 phase <= 2;
                when 2 => scl_r <= '1';                 phase <= 3;
                when others =>
                  scl_r <= '0';
                  phase <= 0;
                  state <= S_NEXTBYTE;
              end case;
            end if;

          when S_NEXTBYTE =>
            if q_tick then
              if byte_idx = 2 then
                phase <= 0;
                state <= S_STOP;
              else
                byte_idx <= byte_idx + 1;
                cur_byte <= sel_byte(entry, byte_idx + 1);
                bit_idx  <= 0;
                phase    <= 0;
                state    <= S_BYTE;
              end if;
            end if;

          when S_STOP =>                         -- SDA low->high while SCL high
            if q_tick then
              case phase is
                when 0 => scl_r <= '0'; sda_low <= '1'; phase <= 1;
                when 1 => scl_r <= '1';                 phase <= 2;
                when 2 => sda_low <= '0';               phase <= 3;
                when others =>
                  phase <= 0;
                  if entry = N-1 then
                    state <= S_DONE;
                  else
                    entry <= entry + 1;
                    state <= S_IDLE;
                  end if;
              end case;
            end if;

          when S_DONE =>
            scl_r   <= '1';
            sda_low <= '0';
            done_r  <= '1';

        end case;
      end if;
    end if;
  end process;
end architecture;
