import '../ortak/veritabani.dart';

// MODÜL C - Favoriler (SQLite "favoriler" tablosu)
// Her satır bir kullanıcının bir mekanı favoriye eklediğini gösteriyor.
// (kullanici_id, mekan_id) birlikte birincil anahtar: aynı mekan iki kez eklenemez.
class FavoriDeposu {
  static Future<List<String>> kullanicininFavorileri(int kullaniciId) async {
    final satirlar = await Veritabani.db.query(
      'favoriler',
      where: 'kullanici_id = ?',
      whereArgs: [kullaniciId],
      orderBy: 'eklenme DESC',
    );
    return [for (final s in satirlar) s['mekan_id'] as String];
  }

  static Future<void> ekle(int kullaniciId, String mekanId, {DateTime? tarih}) async {
    await Veritabani.db.rawInsert(
      'INSERT OR IGNORE INTO favoriler (kullanici_id, mekan_id, eklenme) VALUES (?, ?, ?)',
      [kullaniciId, mekanId, (tarih ?? DateTime.now()).toIso8601String()],
    );
  }

  static Future<void> cikar(int kullaniciId, String mekanId) async {
    await Veritabani.db.delete(
      'favoriler',
      where: 'kullanici_id = ? AND mekan_id = ?',
      whereArgs: [kullaniciId, mekanId],
    );
  }

  // "Geri al" için: favorinin eklenme zamanı (aynı sıraya geri koymak için)
  static Future<DateTime?> eklenmeZamani(int kullaniciId, String mekanId) async {
    final s = await Veritabani.db.query('favoriler',
        columns: ['eklenme'], where: 'kullanici_id = ? AND mekan_id = ?', whereArgs: [kullaniciId, mekanId]);
    return s.isEmpty ? null : DateTime.tryParse(s.first['eklenme'] as String);
  }
}
