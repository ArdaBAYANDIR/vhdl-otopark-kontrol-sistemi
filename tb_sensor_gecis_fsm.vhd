library ieee;
use ieee.std_logic_1164.all;
use std.env.finish;

entity tb_sensor_gecis_fsm is
end entity;

architecture sim of tb_sensor_gecis_fsm is
    constant SAAT_PERIYODU : time := 10 ns;
    constant ZAMAN_ASIMI : positive := 8;

    signal clk : std_logic := '0';
    signal reset : std_logic := '1';
    signal ab : std_logic_vector(1 downto 0) := "00";
    signal a_b_gecis, b_a_gecis, gecis_aktif, sensor_alarm : std_logic;
begin
    clk <= not clk after SAAT_PERIYODU / 2;

    dut : entity work.sensor_gecis_fsm(rtl)
        generic map (
            ZAMAN_ASIMI_CEVRIM => ZAMAN_ASIMI
        )
        port map (
            clk          => clk,
            reset        => reset,
            sensor_a     => ab(1),
            sensor_b     => ab(0),
            a_b_gecis    => a_b_gecis,
            b_a_gecis    => b_a_gecis,
            gecis_aktif  => gecis_aktif,
            sensor_alarm => sensor_alarm
        );

    process
        procedure adim (
            constant sensorler     : std_logic_vector(1 downto 0);
            constant beklenen_aktif : std_logic;
            constant beklenen_ab    : std_logic := '0';
            constant beklenen_ba    : std_logic := '0';
            constant beklenen_alarm : std_logic := '0'
        ) is
        begin
            wait until falling_edge(clk);
            ab <= sensorler;
            wait until rising_edge(clk);
            wait for 1 ns;

            assert gecis_aktif = beklenen_aktif
                report "gecis_aktif beklenen degerde degil" severity failure;
            assert a_b_gecis = beklenen_ab
                report "A-B gecis darbesi beklenen degerde degil" severity failure;
            assert b_a_gecis = beklenen_ba
                report "B-A gecis darbesi beklenen degerde degil" severity failure;
            assert sensor_alarm = beklenen_alarm
                report "sensor_alarm beklenen degerde degil" severity failure;
        end procedure;
    begin
        adim("00", '0');
        reset <= '0';

        -- Tam A-B gecisi ve gecis darbesinin bitmesi.
        adim("10", '1');
        adim("11", '1');
        adim("01", '1');
        adim("00", '0', beklenen_ab => '1');
        adim("00", '0');

        -- Tam B-A gecisi.
        adim("01", '1');
        adim("11", '1');
        adim("10", '1');
        adim("00", '0', beklenen_ba => '1');
        adim("00", '0');

        -- Yaklastiktan sonra ve gecisin ortasinda geri donus.
        adim("10", '1');
        adim("00", '0');
        adim("10", '1');
        adim("11", '1');
        adim("01", '1');
        adim("11", '1');
        adim("10", '1');
        adim("00", '0');

        -- Iki sensor birden tetiklenirse yon belirsizdir.
        adim("11", '1', beklenen_alarm => '1');
        adim("01", '1', beklenen_alarm => '1');
        adim("00", '0');

        -- Ara durum atlanirsa alarm verilir.
        adim("01", '1');
        adim("10", '1', beklenen_alarm => '1');
        adim("00", '0');

        -- Sensor takili kalirsa gecis sayilmaz ve alarm verilir.
        for i in 1 to ZAMAN_ASIMI loop
            adim("10", '1');
        end loop;
        adim("10", '1', beklenen_alarm => '1');
        adim("11", '1', beklenen_alarm => '1');
        adim("01", '1', beklenen_alarm => '1');
        adim("00", '0');

        -- Hata giderildikten sonraki gecerli gecis tekrar algilanir.
        adim("10", '1');
        adim("11", '1');
        adim("01", '1');
        adim("00", '0', beklenen_ab => '1');
        adim("00", '0');

        report "Sensor gecis testlerinin tamami basarili." severity note;
        finish;
        wait;
    end process;
end architecture;
