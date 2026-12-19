import 'dart:convert';
import 'dart:math';

import '../ortak/modeller.dart';
import '../ortak/veritabani.dart';

// MODÜL C (Sümeyye Doğdu) - Bütçe ve harcama verisi
//
// Her gezinin bir bütçesi olabilir: toplam tutar, kişi sayısı ve
// kategori bazında tahmini maliyet. Gerçekleşen harcamalar ayrı tabloda.
// Ekranda tahmin ile gerçekleşen yan yana gösteriliyor.

// Harcama kategorileri (sıra ekrandaki sırayla aynı)
const harcamaKategorileri = ['Ulaşım', 'Yemek', 'Konaklama', 'Etkinlik', 'Diğer'];

// Uygulamadaki fiyatlar gerçek zamanlı değil; plan ve bütçe tahminleri
// aşağıdaki varsayımlarla yapılıyor. Ekranda "tahmini" diye açıkça
// belirtiliyor ve "Varsayımlar" sayfasında kullanıcıya gösteriliyor.
class MaliyetVarsayimlari {
  static const guncelleme = 'Aralık 2026 (uygulama içi varsayım, canlı fiyat değil)';

  // Kişi başı günlük yemek
  static const yemek = {'Ekonomik': 600.0, 'Orta': 1100.0, 'Konforlu': 2000.0};
  // Oda başı gecelik konaklama (2 kişilik oda)
  static const konaklama = {'Ekonomik': 1500.0, 'Orta': 3000.0, 'Konforlu': 6000.0};
  // Ücretli mekân girişi (kişi başı ortalama)
  static const ucretliGiris = 350.0;
  // Şehir içi toplu taşıma, kişi başı tek biniş
  static const topluTasimaBinis = 40.0;
  // Araçla yakıt + otopark, km başına (araç başına)
  static const aracKm = 4.5;
  // Şehirlerarası otobüs, kişi başı km başına (en az 300 ₺)
  static const otobusKm = 1.6;
  static const otobusEnAz = 300.0;

  static double girisUcreti(Mekan m) => m.ucret == 'Ücretsiz' ? 0 : ucretliGiris;
}

// 1250 → "1.250 ₺"
String tlYaz(num tutar) {
  final n = tutar.round();
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return '$b ₺';
}

class Butce {
  final int geziId;
  final double toplam;
  final int kisi;
  final Map<String, double> tahmin; // kategori → tahmini tutar
  const Butce({required this.geziId, required this.toplam, required this.kisi, this.tahmin = const {}});

  double get tahminToplami => tahmin.values.fold(0.0, (a, b) => a + b);
}

class Harcama {
  final int id;
  final int geziId;
  final String kategori;
  final double tutar;
  final String aciklama;
  final DateTime tarih;
  const Harcama({
    required this.id,
    required this.geziId,
    required this.kategori,
    required this.tutar,
    required this.aciklama,
    required this.tarih,
  });
}

class ButceDeposu {
  static Future<Butce?> butce(int geziId) async {
    final s = await Veritabani.db.query('butceler', where: 'gezi_id = ?', whereArgs: [geziId]);
    if (s.isEmpty) return null;
    final r = s.first;
    final t = (jsonDecode(r['tahmin'] as String) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, (v as num).toDouble()));
    return Butce(geziId: geziId, toplam: (r['toplam'] as num).toDouble(), kisi: r['kisi'] as int, tahmin: t);
  }

  static Future<void> kaydet(Butce b) async {
    await Veritabani.db.rawInsert(
      'INSERT OR REPLACE INTO butceler (gezi_id, toplam, kisi, tahmin) VALUES (?, ?, ?, ?)',
      [b.geziId, b.toplam, b.kisi, jsonEncode(b.tahmin)],
    );
  }

  static Future<List<Harcama>> harcamalar(int geziId) async {
    final s = await Veritabani.db.query('harcamalar', where: 'gezi_id = ?', whereArgs: [geziId], orderBy: 'tarih DESC, id DESC');
    return [
      for (final r in s)
        Harcama(
          id: r['id'] as int,
          geziId: geziId,
          kategori: r['kategori'] as String,
          tutar: (r['tutar'] as num).toDouble(),
          aciklama: r['aciklama'] as String,
          tarih: DateTime.parse(r['tarih'] as String),
        ),
    ];
  }

  static Future<void> harcamaEkle(int geziId, String kategori, double tutar, String aciklama, DateTime tarih) async {
    await Veritabani.db.insert('harcamalar', {
      'gezi_id': geziId,
      'kategori': kategori,
      'tutar': tutar,
      'aciklama': aciklama.trim(),
      'tarih': tarih.toIso8601String(),
    });
  }

  // Kullanıcı verisini silebilsin: bütçe ve tüm harcamalar
  static Future<void> sil(int geziId) async {
    await Veritabani.db.delete('harcamalar', where: 'gezi_id = ?', whereArgs: [geziId]);
    await Veritabani.db.delete('butceler', where: 'gezi_id = ?', whereArgs: [geziId]);
  }

  static Future<void> harcamaSil(int id) async {
    await Veritabani.db.delete('harcamalar', where: 'id = ?', whereArgs: [id]);
  }
}

// Kaydedilmiş bir gezi için hızlı maliyet tahmini (AI planından gelmeyen
// gezilerde bütçe ekranı bununla açılır).
Map<String, double> geziMaliyetTahmini({
  required List<Mekan> duraklar,
  required int gun,
  required int kisi,
  String konaklama = 'Orta',
  bool arac = true,
}) {
  var km = 0.0;
  for (var i = 1; i < duraklar.length; i++) {
    km += _kusUcusu(duraklar[i - 1], duraklar[i]) * 1.3;
  }
  final gece = max(0, gun - 1);
  final oda = (kisi / 2).ceil();
  return {
    'Ulaşım': arac
        ? km * MaliyetVarsayimlari.aracKm
        : max(duraklar.length - 1, 0) * MaliyetVarsayimlari.topluTasimaBinis * kisi,
    'Yemek': MaliyetVarsayimlari.yemek[konaklama]! * kisi * max(gun, 1),
    'Konaklama': MaliyetVarsayimlari.konaklama[konaklama]! * oda * gece,
    'Etkinlik': duraklar.fold(0.0, (t, m) => t + MaliyetVarsayimlari.girisUcreti(m) * kisi),
    'Diğer': 0,
  };
}

double _kusUcusu(Mekan a, Mekan b) {
  const r = 6371.0;
  double rad(double d) => d * pi / 180;
  final de = rad(b.enlem - a.enlem), db = rad(b.boylam - a.boylam);
  final h = sin(de / 2) * sin(de / 2) + cos(rad(a.enlem)) * cos(rad(b.enlem)) * sin(db / 2) * sin(db / 2);
  return 2 * r * asin(min(1, sqrt(h)));
}
