-- Cok Katli Otopark Kontrol Sistemi | VHDL-2008
-- EDA Playground: VHDL, Compile Options: -2008, Top entity: tb_otopark.
-- DESIGN ve TESTBENCH bolumlerini ilgili panellere kopyalayin.

-- ============================================================================
-- DESIGN BOLUMU
-- ============================================================================

-- Kaynak: otopark_pkg.vhd
package otopark_pkg is
    type kat_sayaclari_t is array (positive range <>) of natural;
end package;

-- Kaynak: sensor_gecis_fsm.vhd
library ieee;
use ieee.std_logic_1164.all;

entity sensor_gecis_fsm is
    generic (
        ZAMAN_ASIMI_CEVRIM : positive := 1000
    );
    port (
        clk          : in  std_logic;
        reset        : in  std_logic;
        sensor_a     : in  std_logic;
        sensor_b     : in  std_logic;
        a_b_gecis    : out std_logic;
        b_a_gecis    : out std_logic;
        gecis_aktif  : out std_logic;
        sensor_alarm : out std_logic
    );
end entity;

architecture rtl of sensor_gecis_fsm is
    type durum_t is (
        BEKLE, A_ILK, IKISI_A_ILK, B_SON,
        B_ILK, IKISI_B_ILK, A_SON, HATA_BEKLE
    );

    signal durum : durum_t;
    signal ab : std_logic_vector(1 downto 0);
    signal gecen_cevrim : natural range 0 to ZAMAN_ASIMI_CEVRIM - 1;
begin
    ab <= sensor_a & sensor_b;
    gecis_aktif <= '0' when durum = BEKLE else '1';
    sensor_alarm <= '1' when durum = HATA_BEKLE else '0';

    process (clk)
    begin
        if rising_edge(clk) then
            -- Tam gecis cikislari birer saat cevrimi boyunca aktiftir.
            a_b_gecis <= '0';
            b_a_gecis <= '0';

            if reset = '1' then
                durum <= BEKLE;
                gecen_cevrim <= 0;
            elsif durum /= BEKLE and durum /= HATA_BEKLE and
                  ab /= "00" and gecen_cevrim = ZAMAN_ASIMI_CEVRIM - 1 then
                durum <= HATA_BEKLE;
            else
                if durum = BEKLE or durum = HATA_BEKLE or ab = "00" then
                    gecen_cevrim <= 0;
                else
                    gecen_cevrim <= gecen_cevrim + 1;
                end if;

                case durum is
                    when BEKLE =>
                        case ab is
                            when "00" => null;
                            when "10" => durum <= A_ILK;
                            when "01" => durum <= B_ILK;
                            when others => durum <= HATA_BEKLE;
                        end case;

                    when A_ILK =>
                        case ab is
                            when "00" => durum <= BEKLE;
                            when "10" => null;
                            when "11" => durum <= IKISI_A_ILK;
                            when others => durum <= HATA_BEKLE;
                        end case;

                    when IKISI_A_ILK =>
                        case ab is
                            when "10" => durum <= A_ILK;
                            when "11" => null;
                            when "01" => durum <= B_SON;
                            when others => durum <= HATA_BEKLE;
                        end case;

                    when B_SON =>
                        case ab is
                            when "00" =>
                                durum <= BEKLE;
                                a_b_gecis <= '1';
                            when "01" => null;
                            when "11" => durum <= IKISI_A_ILK;
                            when others => durum <= HATA_BEKLE;
                        end case;

                    when B_ILK =>
                        case ab is
                            when "00" => durum <= BEKLE;
                            when "01" => null;
                            when "11" => durum <= IKISI_B_ILK;
                            when others => durum <= HATA_BEKLE;
                        end case;

                    when IKISI_B_ILK =>
                        case ab is
                            when "01" => durum <= B_ILK;
                            when "11" => null;
                            when "10" => durum <= A_SON;
                            when others => durum <= HATA_BEKLE;
                        end case;

                    when A_SON =>
                        case ab is
                            when "00" =>
                                durum <= BEKLE;
                                b_a_gecis <= '1';
                            when "10" => null;
                            when "11" => durum <= IKISI_B_ILK;
                            when others => durum <= HATA_BEKLE;
                        end case;

                    when HATA_BEKLE =>
                        -- Yeni bir gecis icin iki sensorun de bosalmasini bekle.
                        if ab = "00" then
                            durum <= BEKLE;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture;

-- Kaynak: kapi_fsm.vhd
library ieee;
use ieee.std_logic_1164.all;

entity kapi_fsm is
    generic (
        ZAMAN_ASIMI_CEVRIM : positive := 1000
    );
    port (
        clk              : in  std_logic;
        reset            : in  std_logic;
        sensor_a         : in  std_logic;
        sensor_b         : in  std_logic;
        gecis_serbest    : in  std_logic;
        acil_durum       : in  std_logic;
        bariyer_acik     : out std_logic;
        gecis_izni       : out std_logic;
        talep_reddedildi : out std_logic;
        ileri_gecis      : out std_logic;
        ters_gecis       : out std_logic;
        gecis_suruyor    : out std_logic;
        alarm            : out std_logic
    );
end entity;

architecture rtl of kapi_fsm is
    type durum_t is (KAPALI, GECIS_BEKLE, RED_BEKLE, ACIL_ACIK);

    signal durum : durum_t;
    signal gecis_aktif, sensor_alarm : std_logic;
    signal ileri, ters : std_logic;
    signal bariyer_acik_i, bolge_bos : std_logic;
    signal gecis_aninda_acik : std_logic;
begin
    algilayici : entity work.sensor_gecis_fsm(rtl)
        generic map (
            ZAMAN_ASIMI_CEVRIM => ZAMAN_ASIMI_CEVRIM
        )
        port map (
            clk          => clk,
            reset        => reset,
            sensor_a     => sensor_a,
            sensor_b     => sensor_b,
            a_b_gecis    => ileri,
            b_a_gecis    => ters,
            gecis_aktif  => gecis_aktif,
            sensor_alarm => sensor_alarm
        );

    bolge_bos <= '1' when sensor_a = '0' and sensor_b = '0' else '0';
    bariyer_acik_i <= '1' when acil_durum = '1' or
                               durum = GECIS_BEKLE or durum = ACIL_ACIK else '0';
    bariyer_acik <= bariyer_acik_i;
    talep_reddedildi <= '1' when durum = RED_BEKLE and acil_durum = '0' else '0';
    ileri_gecis <= ileri;
    ters_gecis <= ters;
    gecis_suruyor <= gecis_aktif;
    alarm <= sensor_alarm or ters or (ileri and not gecis_aninda_acik);

    process (clk)
    begin
        if rising_edge(clk) then
            gecis_izni <= '0';
            -- Son 00 orneginde bariyer kapanabilir. Alarm icin onceki
            -- bariyer komutunu, algilayicinin gecis darbesiyle birlikte sakla.
            gecis_aninda_acik <= bariyer_acik_i;

            if acil_durum = '1' then
                durum <= ACIL_ACIK;
            elsif reset = '1' then
                if bariyer_acik_i = '1' and bolge_bos = '0' then
                    durum <= ACIL_ACIK;
                else
                    durum <= KAPALI;
                end if;
            else
                case durum is
                    when KAPALI =>
                        -- A yaklasma, B ise bariyerin diger tarafindaki sensordur.
                        if sensor_a = '1' and sensor_b = '0' and gecis_aktif = '0' then
                            if gecis_serbest = '1' then
                                durum <= GECIS_BEKLE;
                                gecis_izni <= '1';
                            else
                                durum <= RED_BEKLE;
                            end if;
                        end if;

                    when GECIS_BEKLE | RED_BEKLE | ACIL_ACIK =>
                        if bolge_bos = '1' then
                            durum <= KAPALI;
                        end if;
                end case;
            end if;
        end if;
    end process;
end architecture;

-- Kaynak: otopark.vhd
library ieee;
use ieee.std_logic_1164.all;
use work.otopark_pkg.all;

entity otopark is
    generic (
        KAT_SAYISI          : positive := 3;
        KAT_KAPASITESI      : positive := 10;
        ZAMAN_ASIMI_CEVRIM  : positive := 250_000_000
    );
    port (
        clk, reset, acil_durum    : in  std_logic;
        giris_a, giris_b           : in  std_logic;
        cikis_a, cikis_b           : in  std_logic;
        kat_a, kat_b               : in  std_logic_vector(1 to KAT_SAYISI);
        giris_bariyer_acik         : out std_logic;
        cikis_bariyer_acik         : out std_logic;
        giris_reddedildi           : out std_logic;
        toplam_arac                : out natural;
        kat_arac                   : out kat_sayaclari_t(1 to KAT_SAYISI);
        doluluk_yuzde              : out natural range 0 to 100;
        doluluk_seviye             : out std_logic_vector(1 downto 0);
        atanan_kat                 : out natural range 0 to KAT_SAYISI;
        alarm                      : out std_logic
    );
end entity;

architecture rtl of otopark is
    constant TOPLAM_KAPASITE : positive := KAT_SAYISI * KAT_KAPASITESI;
    subtype kat_t is natural range 0 to KAT_SAYISI;
    type kapasite_dizisi_t is array (1 to KAT_SAYISI) of natural range 0 to KAT_KAPASITESI;

    signal giris_meta, giris_ab, cikis_meta, cikis_ab : std_logic_vector(1 downto 0) := (others => '0');
    signal kat_a_meta, kat_a_sync : std_logic_vector(1 to KAT_SAYISI) := (others => '0');
    signal kat_b_meta, kat_b_sync : std_logic_vector(1 to KAT_SAYISI) := (others => '0');
    signal giris_ileri, giris_ters, cikis_ileri, cikis_ters : std_logic;
    signal giris_suruyor, giris_izni, giris_serbest : std_logic;
    signal giris_alarm, cikis_alarm : std_logic;
    signal kata_giris, kattan_cikis, kat_alarm : std_logic_vector(1 to KAT_SAYISI);

    signal toplam, yeni_toplam : natural;
    signal katlar, yeni_katlar, bekleyen, yeni_bekleyen : kapasite_dizisi_t;
    signal aday_kat, orneklenen_aday, aktif_atama : kat_t;
    signal hesap_alarm, sayac_alarm : std_logic;
    signal yuzde : natural range 0 to 100;
begin
    assert TOPLAM_KAPASITE <= integer'high / 100
        report "Yuzde hesabi icin toplam kapasite cok buyuk" severity failure;

    -- Sensor ciftlerinin iki biti ayni saat alaninda orneklenir.
    process (clk)
    begin
        if rising_edge(clk) then
            giris_meta <= giris_a & giris_b;
            giris_ab <= giris_meta;
            cikis_meta <= cikis_a & cikis_b;
            cikis_ab <= cikis_meta;
            kat_a_meta <= kat_a;
            kat_a_sync <= kat_a_meta;
            kat_b_meta <= kat_b;
            kat_b_sync <= kat_b_meta;
        end if;
    end process;

    giris : entity work.kapi_fsm(rtl)
        generic map (ZAMAN_ASIMI_CEVRIM => ZAMAN_ASIMI_CEVRIM)
        port map (
            clk => clk, reset => reset, acil_durum => acil_durum,
            sensor_a => giris_ab(1), sensor_b => giris_ab(0), gecis_serbest => giris_serbest,
            bariyer_acik => giris_bariyer_acik, gecis_izni => giris_izni,
            talep_reddedildi => giris_reddedildi, ileri_gecis => giris_ileri,
            ters_gecis => giris_ters, gecis_suruyor => giris_suruyor, alarm => giris_alarm
        );

    cikis : entity work.kapi_fsm(rtl)
        generic map (ZAMAN_ASIMI_CEVRIM => ZAMAN_ASIMI_CEVRIM)
        port map (
            clk => clk, reset => reset, acil_durum => acil_durum,
            sensor_a => cikis_ab(1), sensor_b => cikis_ab(0), gecis_serbest => '1',
            bariyer_acik => cikis_bariyer_acik, gecis_izni => open,
            talep_reddedildi => open, ileri_gecis => cikis_ileri,
            ters_gecis => cikis_ters, gecis_suruyor => open, alarm => cikis_alarm
        );

    kat_gecisleri : for i in 1 to KAT_SAYISI generate
        kat_arac(i) <= katlar(i);

        kat_gecis : entity work.sensor_gecis_fsm(rtl)
            generic map (ZAMAN_ASIMI_CEVRIM => ZAMAN_ASIMI_CEVRIM)
            port map (
                clk => clk, reset => reset,
                sensor_a => kat_a_sync(i), sensor_b => kat_b_sync(i),
                a_b_gecis => kata_giris(i), b_a_gecis => kattan_cikis(i),
                gecis_aktif => open, sensor_alarm => kat_alarm(i)
            );
    end generate;

    process (all)
        variable fark : integer range -2 to 2;
        variable sonuc : natural;
        variable kat_sonucu, bekleyen_sonucu : kapasite_dizisi_t;
        variable aday : kat_t;
        variable en_az, etkin_doluluk : natural;
        variable uyusmazlik : std_logic;
    begin
        fark := 0;
        sonuc := toplam;
        kat_sonucu := katlar;
        bekleyen_sonucu := bekleyen;
        uyusmazlik := '0';

        -- Fiziksel yon, yetkisiz veya acil geciste de sayimi belirler.
        if giris_ileri = '1' then
            fark := fark + 1;
            if aktif_atama /= 0 then
                bekleyen_sonucu(aktif_atama) := bekleyen_sonucu(aktif_atama) + 1;
            end if;
        end if;
        if cikis_ters = '1' then
            fark := fark + 1;
        end if;
        if cikis_ileri = '1' then
            fark := fark - 1;
        end if;
        if giris_ters = '1' then
            fark := fark - 1;
        end if;

        if fark < 0 and toplam < -fark then
            sonuc := 0;
            uyusmazlik := '1';
        elsif fark > 0 and toplam > integer'high - fark then
            sonuc := integer'high;
            uyusmazlik := '1';
        else
            sonuc := toplam + fark;
        end if;

        aday := 0;
        en_az := KAT_KAPASITESI;
        for i in 1 to KAT_SAYISI loop
            if kata_giris(i) = '1' then
                if katlar(i) < KAT_KAPASITESI then
                    kat_sonucu(i) := katlar(i) + 1;
                    if bekleyen_sonucu(i) > 0 then
                        bekleyen_sonucu(i) := bekleyen_sonucu(i) - 1;
                    end if;
                else
                    uyusmazlik := '1';
                end if;
            elsif kattan_cikis(i) = '1' then
                if katlar(i) > 0 then
                    kat_sonucu(i) := katlar(i) - 1;
                else
                    uyusmazlik := '1';
                end if;
            end if;

            etkin_doluluk := kat_sonucu(i) + bekleyen_sonucu(i);
            if etkin_doluluk < en_az then
                en_az := etkin_doluluk;
                aday := i;
            end if;
        end loop;

        yeni_toplam <= sonuc;
        yeni_katlar <= kat_sonucu;
        yeni_bekleyen <= bekleyen_sonucu;
        aday_kat <= aday;
        hesap_alarm <= uyusmazlik;

        -- Kuyruktaki tamamlanmis olaylar, ayni kenardaki yeni talebe yansir.
        giris_serbest <= '0';
        if sonuc < TOPLAM_KAPASITE and aday /= 0 then
            giris_serbest <= '1';
        end if;
    end process;

    process (clk)
    begin
        if rising_edge(clk) then
            if reset = '1' then
                toplam <= 0;
                katlar <= (others => 0);
                bekleyen <= (others => 0);
                orneklenen_aday <= 0;
                aktif_atama <= 0;
                sayac_alarm <= '0';
            else
                toplam <= yeni_toplam;
                katlar <= yeni_katlar;
                bekleyen <= yeni_bekleyen;
                orneklenen_aday <= aday_kat;
                sayac_alarm <= hesap_alarm;

                if giris_izni = '1' then
                    aktif_atama <= orneklenen_aday;
                elsif giris_suruyor = '0' then
                    aktif_atama <= 0;
                end if;
            end if;
        end if;
    end process;

    yuzde <= 100 when toplam >= TOPLAM_KAPASITE else (toplam * 100) / TOPLAM_KAPASITE;
    doluluk_yuzde <= yuzde;
    doluluk_seviye <= "11" when yuzde = 100 else
                      "10" when yuzde >= 80 else
                      "01" when yuzde >= 50 else "00";
    toplam_arac <= toplam;
    atanan_kat <= aktif_atama;
    alarm <= '1' when toplam > TOPLAM_KAPASITE else
             giris_alarm or cikis_alarm or (or kat_alarm) or sayac_alarm;
end architecture;

-- ============================================================================
-- TESTBENCH BOLUMU
-- ============================================================================

-- Kaynak: tb_sensor_gecis_fsm.vhd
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

-- Kaynak: tb_kapi_fsm.vhd
library ieee;
use ieee.std_logic_1164.all;
use std.env.finish;

entity tb_kapi_fsm is
end entity;

architecture sim of tb_kapi_fsm is
    constant SAAT_PERIYODU : time := 10 ns;
    constant ZAMAN_ASIMI : positive := 8;

    signal clk : std_logic := '0';
    signal reset : std_logic := '1';
    signal ab : std_logic_vector(1 downto 0) := "00";
    signal gecis_serbest : std_logic := '1';
    signal acil_durum : std_logic := '0';
    signal bariyer_acik, gecis_izni, talep_reddedildi : std_logic;
    signal ileri_gecis, ters_gecis, alarm : std_logic;
begin
    clk <= not clk after SAAT_PERIYODU / 2;

    dut : entity work.kapi_fsm(rtl)
        generic map (
            ZAMAN_ASIMI_CEVRIM => ZAMAN_ASIMI
        )
        port map (
            clk              => clk,
            reset            => reset,
            sensor_a         => ab(1),
            sensor_b         => ab(0),
            gecis_serbest    => gecis_serbest,
            acil_durum       => acil_durum,
            bariyer_acik     => bariyer_acik,
            gecis_izni       => gecis_izni,
            talep_reddedildi => talep_reddedildi,
            ileri_gecis      => ileri_gecis,
            ters_gecis       => ters_gecis,
            gecis_suruyor    => open,
            alarm            => alarm
        );

    process
        procedure adim (
            constant sensorler       : std_logic_vector(1 downto 0);
            constant beklenen_bariyer : std_logic;
            constant beklenen_izin    : std_logic := '0';
            constant beklenen_red     : std_logic := '0';
            constant beklenen_ileri   : std_logic := '0';
            constant beklenen_ters    : std_logic := '0';
            constant beklenen_alarm   : std_logic := '0'
        ) is
        begin
            wait until falling_edge(clk);
            ab <= sensorler;
            wait until rising_edge(clk);
            wait for 1 ns;

            assert bariyer_acik = beklenen_bariyer
                report "bariyer_acik beklenen degerde degil" severity failure;
            assert gecis_izni = beklenen_izin
                report "gecis_izni beklenen degerde degil" severity failure;
            assert talep_reddedildi = beklenen_red
                report "talep_reddedildi beklenen degerde degil" severity failure;
            assert ileri_gecis = beklenen_ileri
                report "ileri_gecis beklenen degerde degil" severity failure;
            assert ters_gecis = beklenen_ters
                report "ters_gecis beklenen degerde degil" severity failure;
            assert alarm = beklenen_alarm
                report "alarm beklenen degerde degil" severity failure;
        end procedure;
    begin
        adim("00", '0');
        reset <= '0';

        -- Yer varken izin bir cevrimdir. Bariyer tamamlanana kadar acik kalir.
        adim("10", '1', beklenen_izin => '1');
        adim("10", '1');
        adim("11", '1');
        adim("01", '1');
        adim("00", '0', beklenen_ileri => '1');

        -- Dolu otoparkta talep reddedilir ve arac geri cekilebilir.
        gecis_serbest <= '0';
        adim("10", '0', beklenen_red => '1');
        gecis_serbest <= '1';
        adim("10", '0', beklenen_red => '1');
        adim("00", '0');

        -- Izinli arac geri cekilirse bariyer kapanir ve gecis darbesi cikmaz.
        adim("10", '1', beklenen_izin => '1');
        adim("00", '0');

        -- B'den baslayan bir gecis bariyeri actirmaz, ters yon alarmi uretir.
        adim("01", '0');
        adim("11", '0');
        adim("10", '0');
        adim("00", '0', beklenen_ters => '1', beklenen_alarm => '1');
        adim("00", '0');

        -- Kapali bariyerden algilanan tam gecis de ust sisteme bildirilir.
        gecis_serbest <= '0';
        adim("10", '0', beklenen_red => '1');
        adim("11", '0', beklenen_red => '1');
        adim("01", '0', beklenen_red => '1');
        adim("00", '0', beklenen_ileri => '1', beklenen_alarm => '1');
        adim("00", '0');

        -- Acil durumda kapasite engeli asilir ve saat kenari beklenmez.
        acil_durum <= '1';
        wait for 1 ns;
        assert bariyer_acik = '1'
            report "acil acma saatin kenarini bekledi" severity failure;
        adim("00", '1');
        adim("10", '1');
        adim("11", '1');
        acil_durum <= '0';
        adim("01", '1');
        adim("00", '0', beklenen_ileri => '1');
        adim("00", '0');

        -- Zaman asimi alarm verir. Bariyer, arac bolgedeyken kapanmaz.
        gecis_serbest <= '1';
        adim("10", '1', beklenen_izin => '1');
        for i in 2 to ZAMAN_ASIMI loop
            adim("10", '1');
        end loop;
        adim("10", '1', beklenen_alarm => '1');
        adim("11", '1', beklenen_alarm => '1');
        adim("00", '0');

        -- Reset acik bariyeri, aktif sensor oldugu surece kapatmaz.
        adim("10", '1', beklenen_izin => '1');
        reset <= '1';
        adim("11", '1');
        adim("00", '0');

        report "Kapi FSM testlerinin tamami basarili." severity note;
        finish;
        wait;
    end process;
end architecture;

-- Kaynak: tb_otopark.vhd
library ieee;
use ieee.std_logic_1164.all;
use std.env.finish;
use work.otopark_pkg.all;

entity tb_otopark is
    generic (
        KAT_SAYISI : positive := 3;
        KAT_KAPASITESI : positive := 10
    );
end entity;

architecture sim of tb_otopark is
    constant SAAT_PERIYODU : time := 10 ns;
    constant ZAMAN_ASIMI : positive := 24;
    constant KAPASITE : positive := KAT_SAYISI * KAT_KAPASITESI;

    signal clk : std_logic := '0';
    signal reset : std_logic := '1';
    signal acil : std_logic := '0';
    signal giris_ab, cikis_ab : std_logic_vector(1 downto 0) := "00";
    signal kat_a, kat_b : std_logic_vector(1 to KAT_SAYISI) := (others => '0');
    signal giris_acik, cikis_acik, red, alarm : std_logic;
    signal toplam, atama, yuzde : natural;
    signal katlar : kat_sayaclari_t(1 to KAT_SAYISI);
    signal seviye : std_logic_vector(1 downto 0);
    signal alarm_cevrimi : natural := 0;
begin
    clk <= not clk after SAAT_PERIYODU / 2;

    dut : entity work.otopark(rtl)
        generic map (
            KAT_SAYISI => KAT_SAYISI, KAT_KAPASITESI => KAT_KAPASITESI,
            ZAMAN_ASIMI_CEVRIM => ZAMAN_ASIMI
        )
        port map (
            clk => clk, reset => reset, acil_durum => acil,
            giris_a => giris_ab(1), giris_b => giris_ab(0),
            cikis_a => cikis_ab(1), cikis_b => cikis_ab(0),
            kat_a => kat_a, kat_b => kat_b,
            giris_bariyer_acik => giris_acik, cikis_bariyer_acik => cikis_acik,
            giris_reddedildi => red, toplam_arac => toplam, kat_arac => katlar,
            doluluk_yuzde => yuzde, doluluk_seviye => seviye,
            atanan_kat => atama, alarm => alarm
        );

    process (clk)
    begin
        if rising_edge(clk) and alarm = '1' then
            alarm_cevrimi <= alarm_cevrimi + 1;
        end if;
    end process;

    process
        procedure adim (
            constant g, c : std_logic_vector(1 downto 0) := "00";
            constant kat : positive := 1;
            constant k : std_logic_vector(1 downto 0) := "00";
            constant cevrim : positive := 5
        ) is
            variable yeni_a, yeni_b : std_logic_vector(1 to KAT_SAYISI);
        begin
            wait until falling_edge(clk);
            giris_ab <= g;
            cikis_ab <= c;
            yeni_a := (others => '0');
            yeni_b := (others => '0');
            yeni_a(kat) := k(1);
            yeni_b(kat) := k(0);
            kat_a <= yeni_a;
            kat_b <= yeni_b;
            wait for cevrim * SAAT_PERIYODU;
        end procedure;

        procedure toplam_kontrol (constant beklenen : natural) is
            variable beklenen_yuzde : natural;
            variable beklenen_seviye : std_logic_vector(1 downto 0);
        begin
            assert toplam = beklenen
                report "Toplam beklenen degerde degil: " & natural'image(beklenen) severity failure;
            if beklenen >= KAPASITE then
                beklenen_yuzde := 100;
                beklenen_seviye := "11";
            else
                beklenen_yuzde := beklenen * 100 / KAPASITE;
                if beklenen_yuzde >= 80 then
                    beklenen_seviye := "10";
                elsif beklenen_yuzde >= 50 then
                    beklenen_seviye := "01";
                else
                    beklenen_seviye := "00";
                end if;
            end if;
            assert yuzde = beklenen_yuzde and seviye = beklenen_seviye
                report "Doluluk yuzdesi veya seviyesi hatali" severity failure;
        end procedure;

        procedure giris_yap (
            constant beklenen_kat : positive;
            constant onceki_toplam : natural;
            constant son_yer : boolean := false
        ) is
        begin
            adim(g => "10");
            assert giris_acik = '1' and atama = beklenen_kat and red = '0'
                report "Giris izin veya atama hatasi: kat " & positive'image(beklenen_kat)
                severity failure;
            toplam_kontrol(onceki_toplam);
            adim(g => "11");
            assert giris_acik = '1' and atama = beklenen_kat severity failure;
            adim(g => "01");
            assert giris_acik = '1' severity failure;
            if son_yer then
                -- Son yer dolarken yeni arac bir bos ornek arayla gelir.
                adim(cevrim => 1);
                adim(g => "10");
                toplam_kontrol(onceki_toplam + 1);
                assert giris_acik = '0' and red = '1' and atama = 0
                    report "Son yer dolduktan hemen sonra girise izin verildi" severity failure;
            end if;
            adim;
            toplam_kontrol(onceki_toplam + 1);
            assert giris_acik = '0' and atama = 0 severity failure;
        end procedure;

        procedure rampadan_gec (constant kat : positive; constant yukari : boolean) is
        begin
            if yukari then
                adim(kat => kat, k => "10");
                adim(kat => kat, k => "11");
                adim(kat => kat, k => "01");
            else
                adim(kat => kat, k => "01");
                adim(kat => kat, k => "11");
                adim(kat => kat, k => "10");
            end if;
            adim;
        end procedure;

        procedure cikis_yap is
        begin
            adim(c => "10");
            assert cikis_acik = '1' report "Cikis bariyeri acilmadi" severity failure;
            adim(c => "11");
            assert cikis_acik = '1' severity failure;
            adim(c => "01");
            assert cikis_acik = '1' severity failure;
            adim;
            assert cikis_acik = '0' severity failure;
        end procedure;

        variable kat_no : positive;
        variable onceki_alarm : natural;
    begin
        adim;
        reset <= '0';
        toplam_kontrol(0);

        if KAT_SAYISI = 1 then
            for arac in 1 to KAPASITE loop
                giris_yap(1, arac - 1, son_yer => arac = KAPASITE);
                rampadan_gec(1, true);
                assert katlar(1) = arac severity failure;
            end loop;
            for arac in KAPASITE downto 1 loop
                rampadan_gec(1, false);
                cikis_yap;
                toplam_kontrol(arac - 1);
                assert katlar(1) = arac - 1 severity failure;
            end loop;
            assert alarm_cevrimi = 0 severity failure;
            report "Tek kat testi basarili.";
            finish;
            wait;
        end if;

        report "Baslangic: vazgecme, esik ve kat rezervasyonu testleri";
        adim(g => "10");
        assert atama = 1 and giris_acik = '1' severity failure;
        adim;
        toplam_kontrol(0);
        assert atama = 0 and giris_acik = '0' severity failure;

        giris_yap(1, 0);
        assert katlar(1) = 0 report "Rampaya gelmeyen arac kat sayacina yazildi" severity failure;
        giris_yap(2, 1);
        rampadan_gec(1, true);
        rampadan_gec(2, true);
        assert katlar(1) = 1 and katlar(2) = 1 severity failure;
        toplam_kontrol(2);

        for arac in 3 to KAPASITE loop
            kat_no := (arac - 1) mod KAT_SAYISI + 1;
            giris_yap(kat_no, arac - 1, son_yer => arac = KAPASITE);
            rampadan_gec(kat_no, true);
            assert katlar(kat_no) = (arac - 1) / KAT_SAYISI + 1
                report "Dolum esnasinda kat sayaci yanlis" severity failure;
            toplam_kontrol(arac);
        end loop;
        for i in katlar'range loop
            assert katlar(i) = KAT_KAPASITESI severity failure;
        end loop;
        assert alarm_cevrimi = 0 report "Normal islemlerde alarm olustu" severity failure;

        report "Baslangic: dolu otopark, ret ve acil durum testleri";
        adim(g => "10");
        assert red = '1' and giris_acik = '0' and atama = 0 severity failure;
        toplam_kontrol(KAPASITE);
        acil <= '1';
        adim(g => "11");
        assert giris_acik = '1' and cikis_acik = '1' and red = '0' severity failure;
        acil <= '0';
        adim(g => "01");
        assert giris_acik = '1' and cikis_acik = '0' severity failure;
        adim;
        toplam_kontrol(KAPASITE + 1);
        assert giris_acik = '0' and alarm = '1' severity failure;
        cikis_yap;
        toplam_kontrol(KAPASITE);
        assert alarm = '0' severity failure;

        report "Baslangic: kat cikisi ve eszamanli kapi gecisleri";
        rampadan_gec(1, false);
        rampadan_gec(2, false);
        assert katlar(1) = KAT_KAPASITESI - 1 and katlar(2) = KAT_KAPASITESI - 1
            severity failure;
        toplam_kontrol(KAPASITE);
        cikis_yap;
        toplam_kontrol(KAPASITE - 1);
        onceki_alarm := alarm_cevrimi;
        adim(g => "10", c => "10");
        assert atama = 1 and giris_acik = '1' and cikis_acik = '1' severity failure;
        adim(g => "11", c => "11");
        adim(g => "01", c => "01");
        adim;
        toplam_kontrol(KAPASITE - 1);
        assert giris_acik = '0' and cikis_acik = '0' and alarm_cevrimi = onceki_alarm
            severity failure;
        rampadan_gec(1, true);
        assert katlar(1) = KAT_KAPASITESI severity failure;

        report "Baslangic: rampa zaman asimi, ters yon ve alt sinir";
        adim(k => "10");
        wait for (ZAMAN_ASIMI + 3) * SAAT_PERIYODU;
        assert alarm = '1' and katlar(1) = KAT_KAPASITESI severity failure;
        adim;
        assert alarm = '0' severity failure;
        onceki_alarm := alarm_cevrimi;
        adim(g => "01");
        adim(g => "11");
        adim(g => "10");
        adim;
        toplam_kontrol(KAPASITE - 2);
        assert alarm_cevrimi > onceki_alarm severity failure;

        reset <= '1';
        adim;
        reset <= '0';
        onceki_alarm := alarm_cevrimi;
        cikis_yap;
        toplam_kontrol(0);
        assert alarm_cevrimi > onceki_alarm severity failure;

        report "Otopark testlerinin tamami basarili.";
        finish;
        wait;
    end process;
end architecture;
