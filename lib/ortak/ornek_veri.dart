import '../modul_b/gezi_deposu.dart';
import '../modul_b/yorum_deposu.dart';
import '../modul_c/favori_deposu.dart';
import 'modeller.dart';

// ORTAK ÇEKİRDEK - Örnek hesabın verileri
//
// Örnek (demo) hesap ilk kez oluşturulurken tasarım dosyasındaki gezi
// planları, favoriler ve değerlendirmeler veritabanına yazılıyor; böylece
// uygulama açıldığında ekranlar tasarımdaki gibi dolu görünüyor.
// Bunlar normal kullanıcı verisi: kullanıcı silebilir, değiştirebilir.
Future<void> ornekVeriyiYukle(Kullanici k) async {
  Future<void> gezi(String baslik, String sehir, String kategori, DateTime? bas, DateTime? bit, List<String> duraklar,
          {String notlar = '', String? kapak}) =>
      GeziDeposu.ekle(
        kullaniciId: k.id,
        baslik: baslik,
        sehir: sehir,
        kategori: kategori,
        baslangic: bas,
        bitis: bit,
        notlar: notlar,
        duraklar: duraklar,
        kapak: kapak,
      );

  // Yaklaşan
  await gezi('Kapadokya Kaçamağı', 'Nevşehir', 'Doğa', DateTime(2026, 12, 14), DateTime(2026, 12, 16),
      ['uchisar', 'goreme', 'balon', 'pasabag', 'avanos', 'derinkuyu']);
  await gezi("Antalya'da Uzun Hafta Sonu", 'Antalya', 'Deniz', DateTime(2027, 5, 1), DateTime(2027, 5, 4),
      ['kaleici', 'hadrian', 'duden', 'konyaalti', 'aspendos']);
  // Kaydedilen (tarihi seçilmemiş) planlar
  await gezi("Ege'de 3 Gün", 'İzmir', 'Tarih', null, null, ['saat_kulesi', 'efes', 'pamukkale'], kapak: 'efes');
  await gezi('Fethiye Koyları', 'Muğla', 'Deniz', null, null, ['oludeniz', 'kelebekler', 'kayakoy', 'saklikent'],
      notlar: 'Yaz 2027');
  await gezi("Bursa'da Bir Gün", 'Bursa', 'Şehir', null, null, ['cumalikizik', 'bursa_ulucami']);
  // Tamamlanan
  await gezi('Sapanca Hafta Sonu', 'Sakarya', 'Doğa', DateTime(2026, 10, 17), DateTime(2026, 10, 18),
      ['sapanca', 'masukiye', 'kartepe', 'sile']);
  await gezi('Tarihi Yarımada yürüyüşü', 'İstanbul', 'Tarih', DateTime(2026, 11, 16), DateTime(2026, 11, 16),
      ['sultanahmet', 'ayasofya', 'yerebatan', 'misir_carsisi', 'galata']);

  // Favoriler: en son eklenen listede başta görünür
  const favoriler = [
    'goreme', 'oludeniz', 'pamukkale', 'kaleici', 'efes', 'saat_kulesi', //
    'sapanca', 'sile', 'ayasofya', 'cumalikizik', 'uchisar', 'galata',
  ];
  final simdi = DateTime(2026, 11, 20);
  for (var i = 0; i < favoriler.length; i++) {
    await FavoriDeposu.ekle(k.id, favoriler[i], tarih: simdi.subtract(Duration(hours: i)));
  }

  // Tamamlanan gezilerden değerlendirmeler
  await YorumDeposu.ekle(
    kullanici: k,
    mekanId: 'sapanca',
    puan: 5,
    metin: 'Göl kenarında sabah yürüyüşü harikaydı, kahvaltı mekanları da çok iyi.',
    tarih: DateTime(2026, 10, 18, 11),
  );
  await YorumDeposu.ekle(
    kullanici: k,
    mekanId: 'sile',
    puan: 4,
    metin: 'Fenerin oradan gün batımı çok güzel; hafta sonu biraz kalabalık oluyor.',
    tarih: DateTime(2026, 10, 18, 19),
  );
}
