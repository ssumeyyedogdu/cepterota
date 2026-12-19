import '../ortak/modeller.dart';
import '../ortak/veritabani.dart';

// MODÜL B - Gezi planları (SQLite "geziler" ve "gezi_duraklari" tabloları)
//
// Her gezinin durakları ayrı tabloda "sira" sütunuyla tutuluyor; böylece
// kullanıcı durakların sırasını değiştirdiğinde sadece sıra numaraları
// güncelleniyor.
class GeziDeposu {
  static Future<List<GeziPlani>> kullanicininGezileri(int kullaniciId) async {
    final db = Veritabani.db;
    final satirlar = await db.query(
      'geziler',
      where: 'kullanici_id = ?',
      whereArgs: [kullaniciId],
      orderBy: 'baslangic ASC, id ASC',
    );
    final sonuc = <GeziPlani>[];
    for (final s in satirlar) {
      final duraklar = await db.query(
        'gezi_duraklari',
        where: 'gezi_id = ?',
        whereArgs: [s['id']],
        orderBy: 'sira ASC',
      );
      sonuc.add(GeziPlani(
        id: s['id'] as int,
        baslik: s['baslik'] as String,
        sehir: s['sehir'] as String,
        kategori: s['kategori'] as String,
        baslangic: DateTime.tryParse(s['baslangic'] as String),
        bitis: DateTime.tryParse(s['bitis'] as String),
        notlar: s['notlar'] as String,
        durakIdleri: [for (final d in duraklar) d['mekan_id'] as String],
        kapak: s['kapak'] as String?,
      ));
    }
    return sonuc;
  }

  static Future<int> ekle({
    required int kullaniciId,
    required String baslik,
    required String sehir,
    required String kategori,
    required DateTime? baslangic,
    required DateTime? bitis,
    required String notlar,
    List<String> duraklar = const [],
    String? kapak,
  }) async {
    return Veritabani.db.transaction((t) async {
      final id = await t.insert('geziler', {
        'kullanici_id': kullaniciId,
        'baslik': baslik.trim(),
        'sehir': sehir,
        'kategori': kategori,
        'baslangic': baslangic?.toIso8601String() ?? '',
        'bitis': bitis?.toIso8601String() ?? '',
        'notlar': notlar.trim(),
        'kapak': kapak,
      });
      for (var i = 0; i < duraklar.length; i++) {
        await t.insert('gezi_duraklari', {'gezi_id': id, 'mekan_id': duraklar[i], 'sira': i});
      }
      return id;
    });
  }

  static Future<void> guncelle(GeziPlani g) async {
    await Veritabani.db.update(
      'geziler',
      {
        'baslik': g.baslik.trim(),
        'sehir': g.sehir,
        'kategori': g.kategori,
        'baslangic': g.baslangic?.toIso8601String() ?? '',
        'bitis': g.bitis?.toIso8601String() ?? '',
        'notlar': g.notlar.trim(),
      },
      where: 'id = ?',
      whereArgs: [g.id],
    );
  }

  static Future<void> sil(int geziId) async {
    await Veritabani.db.transaction((t) async {
      await t.delete('gezi_duraklari', where: 'gezi_id = ?', whereArgs: [geziId]);
      await t.delete('geziler', where: 'id = ?', whereArgs: [geziId]);
    });
  }

  // Durakları verilen sırayla baştan yazar (ekleme, çıkarma, sıralama hepsi bunu kullanıyor)
  static Future<void> duraklariKaydet(int geziId, List<String> duraklar) async {
    await Veritabani.db.transaction((t) async {
      await t.delete('gezi_duraklari', where: 'gezi_id = ?', whereArgs: [geziId]);
      for (var i = 0; i < duraklar.length; i++) {
        await t.insert('gezi_duraklari', {'gezi_id': geziId, 'mekan_id': duraklar[i], 'sira': i});
      }
    });
  }
}
