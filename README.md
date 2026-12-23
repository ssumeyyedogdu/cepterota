# CepteROTA

**Türkiye’nin 81 ili için akıllı gezi planlama uygulaması** · Flutter

İstanbul 29 Mayıs Üniversitesi · KBU207 Mobil Uygulama Geliştirme · 2026–2027 Güz Dönemi grup projesi

CepteROTA, gezilecek yeri bulma, gezi planı oluşturma, mesafe ve bütçe hesaplama işlerini tek uygulamada toplar. Kullanıcı “3 gün Kapadokya, doğa ağırlıklı” gibi tek bir cümle yazar; uygulama gün gün, saat saat bir plan üretir. 81 ilin verisi uygulamanın içindedir, internet olmadan da çalışır.

<p>
<img src="screenshot_tool/cikti/03g.png" width="180">
<img src="screenshot_tool/cikti/12.png" width="180">
<img src="screenshot_tool/cikti/24.png" width="180">
<img src="screenshot_tool/cikti/05.png" width="180">
</p>

## Teslim dosyaları

| Dosya | Bağlantı |
|---|---|
| Android kurulum dosyası (.apk) | [CepteROTA.apk](https://github.com/ssumeyyedogdu/cepterota/releases/latest/download/CepteROTA.apk) |
| Proje raporu (.docx) | [CepteROTA_Proje_Raporu.docx](rapor/CepteROTA_Proje_Raporu.docx) |
| Proje klasörü (.zip) | [CepteROTA_Proje.zip](https://github.com/ssumeyyedogdu/cepterota/releases/latest/download/CepteROTA_Proje.zip) |

APK’yı kurmak için dosyayı Android telefona indirip açın ve istenirse “bilinmeyen kaynaklardan yükleme” iznini verin.

## Ekip ve modüller

| Klasör | Sorumlu | İçerik |
|---|---|---|
| `lib/modul_a/` | Neşe Şeker ([@neseseker](https://github.com/neseseker)) | Giriş, kayıt, e-posta doğrulama, şifre güvenliği, giriş kilidi, Keşfet, yeni gezi, profil |
| `lib/modul_b/` | Fatma Akyasan ([@FatmaAkysn](https://github.com/FatmaAkysn)) | Mekân listesi ve detayı, yorum ve puanlama, Gezilerim, gezi detayı |
| `lib/modul_c/` | Sümeyye Doğdu ([@ssumeyyedogdu](https://github.com/ssumeyyedogdu)) | 81 il verisi, hata toleranslı arama, AI Rota planlayıcısı, konum ve mesafe, favoriler, sesli rehber, bütçe |
| `lib/ortak/` | Grup | Tema, bileşenler, veritabanı, katalog, doğrulayıcılar |

## Öne çıkan özellikler

- **Güvenlik:** şifreler tuz + SHA-256 (10.000 tekrar) ile özetlenir; 5 hatalı denemeden sonra üstel artan giriş kilidi; şifre kuralları NIST SP 800-63B önerilerine dayanır.
- **Veri:** OpenStreetMap ve Wikidata’dan 81 il, 58.457 yer (uygulama içinde JSON, 6,9 MB); fotoğraflar Wikimedia Commons’tan lisans bilgisiyle. Veri `Isolate.run` ile arka planda yüklenir.
- **Arama:** Türkçe karakter sadeleştirme ve tek harf hatası toleransı (“kastamınu küre” → Kastamonu, Küre).
- **AI Rota:** dış servis kullanmayan kural tabanlı planlayıcı; puanlama, 2-opt rota iyileştirme, tempoya göre zamanlama, tahmini bütçe.
- **Konum:** geolocator ile üç aşamalı konum alma, Haversine mesafe hesabı, Yakınımda radarı.
- **Yerel veri:** SQLite (sqflite) tabloları: kullanıcılar, geziler, durak sıraları, yorumlar, favoriler, bütçeler, harcamalar.
- **Durum yönetimi:** Provider.

## Çalıştırma

```bash
flutter pub get
flutter run
```

Demo hesap: `demo@cepterota.app` / `Cepte123` (giriş ekranında “Örnek hesapla dene” ile otomatik dolar).

**Notlar**
- E-posta doğrulama Firebase Authentication kullanır; `android/app/google-services.json` eklenmeden kayıt devre dışıdır, örnek hesapla giriş yapılır.
- Google Maps anahtarı `lib/ayarlar.dart` içindeki `googleMapsApiKey` alanına yazılır. Boşsa harita çevrimdışı çizilen Türkiye haritasıyla çalışır.

## Testler

```bash
flutter test
```

51 otomatik test (doğrulayıcılar, giriş kilidi, veritabanı, mesafe, 81 il verisi ve arama, AI planlayıcı). `screenshot_tool/` 40 ekranın görüntüsünü otomatik üretir.

## Kaynaklar

- Croes, G. A. (1958). A method for solving traveling-salesman problems. *Operations Research*, 6(6), 791–812.
- Levenshtein, V. I. (1966). Binary codes capable of correcting deletions, insertions, and reversals. *Soviet Physics Doklady*, 10(8), 707–710.
- Sinnott, R. W. (1984). Virtues of the Haversine. *Sky and Telescope*, 68(2), 159.
- © OpenStreetMap katkıcıları, ODbL 1.0 · Wikidata (CC0) · Wikimedia Commons
