# Çok Katlı Otopark Kontrol Sistemi

Donanım Tanımlama Dilleri dersi için geliştirilen bu VHDL-2008 projesi, tek girişli ve tek çıkışlı bir otoparkın bariyerlerini, kapasitesini ve kat dağılımını denetler. Varsayılan yapılandırma **3 kat × 10 araç** kapasitelidir. Kat sayısı ve kat kapasitesi generic parametreleridir.

## Sistem nasıl çalışır?

- **Geçiş algılama.** A/B sensörlerinin `00 → 10 → 11 → 01 → 00` sırası A’dan B’ye, ters sıra B’den A’ya geçişi gösterir. Sayaçlar tamamlanmış geçiş darbeleriyle güncellenir. Geçersiz sıra ve zaman aşımı alarm üretir.
- **Kapılar.** Otopark dolduğunda giriş talebi reddedilir. Açık bariyerin kapanması için sensör alanının boşalması beklenir. Acil durum sinyali iki bariyeri de açık tutar.
- **Kat ataması.** Sistem, katlardaki araçları ve o kata yönlendirilmiş araçları hesaba katar. Eşitlikte küçük numaralı katı seçer. Normal girişte sürücünün atanan rampayı kullanacağı varsayılır.
- **Doluluk.** Kapı geçişleri toplam araç sayısını, rampa geçişleri kat sayaçlarını günceller. Yüzde değeri dört seviyede gösterilir: %0–49, %50–79, %80–99 ve %100.

## Kaynaklar ve dokümantasyon

| Dosya | İçerik |
| --- | --- |
| [otopark.vhd](otopark.vhd) | Üst modül, sayaçlar, doluluk ve kat seçimi |
| [otopark_pkg.vhd](otopark_pkg.vhd) | Kat sayacı dizisinin tipi |
| [sensor_gecis_fsm.vhd](sensor_gecis_fsm.vhd) | A/B yön algılama ve hata yönetimi |
| [kapi_fsm.vhd](kapi_fsm.vhd) | Ortak giriş ve çıkış bariyer denetimi |
| [tb_otopark.vhd](tb_otopark.vhd) | Bütün sistem testbench’i |
| [Birim testleri](CALISTIR.md) | Sensör ve kapı testleri ile GHDL komutları |
| [Proje raporu (PDF)](Cok_Katli_Otopark_Raporu.pdf) | Mimari, FSM diyagramları ve simülasyon dalga biçimleri |
| [Tek dosyalık VHDL](Otopark_Tek_Dosya.vhd) | EDA Playground için birleştirilmiş tasarım ve testbench kodu |

## Simülasyon

**GHDL.** Derleme sırası ve test komutları [CALISTIR.md](CALISTIR.md) dosyasında yer alır. Sensör ve kapı birim testleri, 3×10, 2×2 ve 1×1 sistem testleri ve üst modülün sentez kontrolü GHDL’de başarılı oldu.

**EDA Playground / Siemens QuestaSim.** [Birleştirilmiş dosyadaki](Otopark_Tek_Dosya.vhd) `DESIGN BOLUMU` ve `TESTBENCH BOLUMU` başlıkları altındaki kodları ilgili panellere kopyalayın. Dil olarak VHDL, derleme seçeneği olarak `-2008` ve top entity olarak `tb_otopark` seçin. Varsayılan sistem testinin son mesajı `Otopark testlerinin tamami basarili.` olur. QuestaSim çalıştırması ayrıca doğrulanmadı.
