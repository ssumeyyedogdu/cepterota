import 'dart:typed_data';

import '../ortak/modeller.dart';
import '../ortak/veritabani.dart';

// MODÜL B - Mekan puanları ve yorumları (SQLite "yorumlar" tablosu)
// Kullanıcının çektiği fotoğraf BLOB (bayt dizisi) olarak saklanıyor.
class YorumDeposu {
  static Future<List<Yorum>> mekaninYorumlari(String mekanId) async {
    final satirlar = await Veritabani.db.query(
      'yorumlar',
      where: 'mekan_id = ?',
      whereArgs: [mekanId],
      orderBy: 'tarih DESC',
    );
    return [
      for (final s in satirlar)
        Yorum(
          id: s['id'] as int,
          kullaniciId: s['kullanici_id'] as int,
          kullaniciAdi: s['kullanici_adi'] as String,
          mekanId: s['mekan_id'] as String,
          puan: s['puan'] as int,
          metin: s['metin'] as String,
          foto: s['foto'] as Uint8List?,
          tarih: DateTime.parse(s['tarih'] as String),
        ),
    ];
  }

  static Future<void> ekle({
    required Kullanici kullanici,
    required String mekanId,
    required int puan,
    required String metin,
    Uint8List? foto,
    DateTime? tarih,
  }) async {
    await Veritabani.db.insert('yorumlar', {
      'kullanici_id': kullanici.id,
      'kullanici_adi': kullanici.ad,
      'mekan_id': mekanId,
      'puan': puan,
      'metin': metin.trim(),
      'foto': foto,
      'tarih': (tarih ?? DateTime.now()).toIso8601String(),
    });
  }

  // Kullanıcının yazdığı yorumlar (gezi kartlarındaki "2 değerlendirme" sayısı için)
  static Future<List<Yorum>> kullanicininYorumlari(int kullaniciId) async {
    final satirlar = await Veritabani.db.query('yorumlar',
        columns: ['id', 'kullanici_id', 'kullanici_adi', 'mekan_id', 'puan', 'metin', 'tarih'],
        where: 'kullanici_id = ?',
        whereArgs: [kullaniciId]);
    return [
      for (final s in satirlar)
        Yorum(
          id: s['id'] as int,
          kullaniciId: s['kullanici_id'] as int,
          kullaniciAdi: s['kullanici_adi'] as String,
          mekanId: s['mekan_id'] as String,
          puan: s['puan'] as int,
          metin: s['metin'] as String,
          foto: null,
          tarih: DateTime.parse(s['tarih'] as String),
        ),
    ];
  }

  static Future<void> sil(int yorumId) async {
    await Veritabani.db.delete('yorumlar', where: 'id = ?', whereArgs: [yorumId]);
  }

  // Katalogdaki puan ile kullanıcı puanlarını birleştirir.
  // Katalog puanı 20 oy gibi sayılıyor, yeni yorumlar ortalamayı yavaşça etkiliyor.
  static double ortalamaPuan(double katalogPuani, List<Yorum> yorumlar) {
    const katalogAgirligi = 20;
    if (yorumlar.isEmpty) return katalogPuani;
    final toplam = katalogPuani * katalogAgirligi + yorumlar.fold<int>(0, (t, y) => t + y.puan);
    return toplam / (katalogAgirligi + yorumlar.length);
  }
}
