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
