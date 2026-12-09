# Çok Katlı Otopark Kontrol Sistemi

VHDL-2008 üst modülü `otopark`. Varsayılan yapılandırma 3 kat ve kat başına 10 araçtır. Kat ve kapasite değerleri generic ile değiştirilir. `atanan_kat = 0`, ekranda gösterilecek aktif bir atama bulunmadığı anlamına gelir.

## Kaynaklar

| Dosya | Görev |
| --- | --- |
| `otopark_pkg.vhd` | Kat sayacı dizisinin port tipi |
| `sensor_gecis_fsm.vhd` | A/B yön algılama ve zaman aşımı |
| `kapi_fsm.vhd` | Giriş ve çıkışta ortak bariyer denetimi |
| `otopark.vhd` | Sensör eşzamanlama, sayaçlar, rezervasyon, kat ataması ve doluluk |
| `tb_sensor_gecis_fsm.vhd` | Sensör FSM birim testi |
| `tb_kapi_fsm.vhd` | Kapı FSM birim testi |
| `tb_otopark.vhd` | Bütün sistem ve generic yapılandırma testleri |

## GHDL ile çalıştırma

Arşivi açtıktan sonra kaynak dosyaların bulunduğu dizinde aşağıdaki komutları çalıştır.

```sh
mkdir -p build
ghdl -a --std=08 --workdir=build otopark_pkg.vhd sensor_gecis_fsm.vhd kapi_fsm.vhd otopark.vhd tb_sensor_gecis_fsm.vhd tb_kapi_fsm.vhd tb_otopark.vhd
ghdl -r --std=08 --workdir=build tb_sensor_gecis_fsm --assert-level=error
ghdl -r --std=08 --workdir=build tb_kapi_fsm --assert-level=error
ghdl -r --std=08 --workdir=build tb_otopark --assert-level=error --wave=build/otopark.ghw
ghdl -r --std=08 --workdir=build tb_otopark -gKAT_SAYISI=2 -gKAT_KAPASITESI=2 --assert-level=error
ghdl -r --std=08 --workdir=build tb_otopark -gKAT_SAYISI=1 -gKAT_KAPASITESI=1 --assert-level=error
ghdl --synth --std=08 --workdir=build otopark > build/otopark_sentez.vhd
```

`build/otopark.ghw` dosyasını bir dalga biçimi görüntüleyicisinde açabilirsin. GHDL'de VCD çıktısı için aynı testte `--vcd=build/otopark.vcd` kullanabilirsin.

## Sensörlerin yönü

- Ana girişte A dışarıda, B içeride. Ana çıkışta A içeride, B dışarıda. İki kapıda da A → B normal yöndür.
- Rampada A koridora, B kata yakındır. A → B kata giriştir.
- Aktif sensör `1` verir. Bir araç sensör alanını geçerken iki sensörün aktif olduğu `11` örneği görülür.
- Sistem boş otoparkta başlatılır. Normal girişten sonra sürücü çıkıştan önce kendisine atanan katın rampasından geçer. Kat rezervasyonu bu geçişle kapanır.
