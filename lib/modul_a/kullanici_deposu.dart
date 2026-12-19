import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:sqflite/sqflite.dart';

import '../ortak/modeller.dart';
import '../ortak/ornek_veri.dart';
import '../ortak/veritabani.dart';

// MODÜL A - Kullanıcı hesapları (SQLite "kullanicilar" tablosu)
//
// Şifreler asla düz metin olarak saklanmıyor. Her kullanıcıya rastgele
// bir "tuz" üretiliyor; şifre + tuz SHA-256 ile 10.000 kez özetleniyor
// ve sadece bu özet kaydediliyor. Giriş yaparken aynı işlem tekrarlanıp
// özetler karşılaştırılıyor.
class KullaniciDeposu {
  static const _tekrar = 10000;

  static String _tuzUret() {
    final r = Random.secure();
    return base64UrlEncode(List<int>.generate(16, (_) => r.nextInt(256)));
  }

  static String sifreOzeti(String sifre, String tuz) {
    List<int> ozet = utf8.encode('$tuz:$sifre');
    for (var i = 0; i < _tekrar; i++) {
      ozet = sha256.convert(ozet).bytes;
    }
    return base64Encode(ozet);
  }

  // Başarılıysa yeni kullanıcıyı döndürür; e-posta kayıtlıysa hata fırlatır.
  // Yeni hesaplar e-postaları doğrulanana kadar kullanılamaz (dogrulandi = 0).
  // Aynı e-postayla doğrulanmamış eski bir kayıt varsa onun yerine geçer.
  static Future<Kullanici> kayitOl(String ad, String eposta, String sifre, {bool dogrulandi = false}) async {
    final e = eposta.trim().toLowerCase();
    final tuz = _tuzUret();
    final alanlar = {
      'ad': ad.trim(),
      'eposta': e,
      'sifre_ozeti': sifreOzeti(sifre, tuz),
      'tuz': tuz,
      'dogrulandi': dogrulandi ? 1 : 0,
    };
    final eski = await _satir(e);
    if (eski != null && eski['dogrulandi'] == 0) {
      await Veritabani.db.update('kullanicilar', alanlar, where: 'id = ?', whereArgs: [eski['id']]);
      return Kullanici(id: eski['id'] as int, ad: ad.trim(), eposta: e);
    }
    try {
      final id = await Veritabani.db.insert('kullanicilar', {...alanlar, 'olusturma': DateTime.now().toIso8601String()});
      return Kullanici(id: id, ad: ad.trim(), eposta: e);
    } on DatabaseException catch (h) {
      if (h.isUniqueConstraintError()) {
        throw const HesapHatasi('Bu e-posta ile zaten bir hesap var');
      }
      rethrow;
    }
  }

  static Future<Map<String, Object?>?> _satir(String eposta) async {
    final l = await Veritabani.db
        .query('kullanicilar', where: 'eposta = ?', whereArgs: [eposta.trim().toLowerCase()]);
    return l.isEmpty ? null : l.first;
  }

  static Kullanici _kullanici(Map<String, Object?> s) =>
      Kullanici(id: s['id'] as int, ad: s['ad'] as String, eposta: s['eposta'] as String);

  // Yerel kayıt: (kullanıcı, şifre doğru mu, e-posta doğrulandı mı); kayıt yoksa null
  static Future<({Kullanici kullanici, bool sifreDogru, bool dogrulandi})?> yereldeDene(
      String eposta, String sifre) async {
    final s = await _satir(eposta);
    if (s == null) return null;
    return (
      kullanici: _kullanici(s),
      sifreDogru: sifreOzeti(sifre, s['tuz'] as String) == s['sifre_ozeti'],
      dogrulandi: s['dogrulandi'] == 1,
    );
  }

  static Future<Kullanici> girisYap(String eposta, String sifre) async {
    final d = await yereldeDene(eposta, sifre);
    if (d == null || !d.sifreDogru) throw const HesapHatasi('E-posta veya şifre hatalı');
    return d.kullanici;
  }

  static Future<Kullanici?> epostaIleBul(String eposta) async {
    final s = await _satir(eposta);
    return s == null ? null : _kullanici(s);
  }

  static Future<void> dogrulandiIsaretle(String eposta) => Veritabani.db.update(
      'kullanicilar', {'dogrulandi': 1}, where: 'eposta = ?', whereArgs: [eposta.trim().toLowerCase()]);

  // Şifre e-postayla sıfırlanınca yeni şifre yerel kayda da yazılır
  static Future<void> sifreyiYaz(String eposta, String sifre) async {
    final tuz = _tuzUret();
    await Veritabani.db.update('kullanicilar', {'sifre_ozeti': sifreOzeti(sifre, tuz), 'tuz': tuz},
        where: 'eposta = ?', whereArgs: [eposta.trim().toLowerCase()]);
  }

  // Doğrulanmamış yeni kaydı sil (vazgeçilince)
  static Future<void> dogrulanmamisiSil(String eposta) => Veritabani.db.delete('kullanicilar',
      where: 'eposta = ? AND dogrulandi = 0 AND id NOT IN (SELECT kullanici_id FROM geziler)',
      whereArgs: [eposta.trim().toLowerCase()]);

  // Oturum yalnızca e-postası doğrulanmış hesaplar için geri yüklenir
  static Future<Kullanici?> idIleBul(int id, {bool sadeceDogrulanmis = false}) async {
    final satirlar = await Veritabani.db.query('kullanicilar', where: 'id = ?', whereArgs: [id]);
    if (satirlar.isEmpty) return null;
    final s = satirlar.first;
    if (sadeceDogrulanmis && s['dogrulandi'] != 1) return null;
    return _kullanici(s);
  }

  static Future<void> sifreDegistir(int id, String eskiSifre, String yeniSifre) async {
    final s = (await Veritabani.db.query('kullanicilar', where: 'id = ?', whereArgs: [id])).first;
    if (sifreOzeti(eskiSifre, s['tuz'] as String) != s['sifre_ozeti']) {
      throw const HesapHatasi('Mevcut şifre hatalı');
    }
    final tuz = _tuzUret();
    await Veritabani.db.update(
      'kullanicilar',
      {'sifre_ozeti': sifreOzeti(yeniSifre, tuz), 'tuz': tuz},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  static Future<void> demoHesabiniHazirla() async {
    final var_ = await Veritabani.db.query('kullanicilar', where: 'eposta = ?', whereArgs: [demoEposta]);
    if (var_.isEmpty) {
      final k = await kayitOl(demoAd, demoEposta, demoSifre, dogrulandi: true);
      await ornekVeriyiYukle(k); // tasarımdaki gezi, favori ve yorumlar
    } else {
      await dogrulandiIsaretle(demoEposta); // eski sürümden gelen örnek hesap
    }
  }

  // Hesabı ve kullanıcıya ait bütün verileri siler (Play Store kuralı).
  static Future<void> hesabiSil(int id) async {
    await Veritabani.db.transaction((t) async {
      final geziIdleri = await t.query('geziler', columns: ['id'], where: 'kullanici_id = ?', whereArgs: [id]);
      for (final g in geziIdleri) {
        await t.delete('gezi_duraklari', where: 'gezi_id = ?', whereArgs: [g['id']]);
      }
      await t.delete('geziler', where: 'kullanici_id = ?', whereArgs: [id]);
      await t.delete('favoriler', where: 'kullanici_id = ?', whereArgs: [id]);
      await t.delete('yorumlar', where: 'kullanici_id = ?', whereArgs: [id]);
      await t.delete('kullanicilar', where: 'id = ?', whereArgs: [id]);
    });
  }
}

// Şifre doğru ama e-posta henüz doğrulanmamış: doğrulama ekranı açılmalı
class DogrulamaGerekli implements Exception {
  final String ad;
  final String eposta;
  final String sifre; // yalnızca bellekte; doğrulama e-postasını göndermek için
  final bool gonderildi; // false: eski hesap, gönderim kullanıcı onayıyla yapılır
  const DogrulamaGerekli({required this.ad, required this.eposta, required this.sifre, required this.gonderildi});
}

class HesapHatasi implements Exception {
  final String mesaj;
  const HesapHatasi(this.mesaj);
  @override
  String toString() => mesaj;
}

// Hocanın ve test edenlerin hızlıca girebilmesi için örnek hesap.
// Sadece ilk açılışta, hesap yoksa oluşturuluyor.
// Bilgiler tasarım dosyasındaki giriş ekranıyla aynı.
const demoAd = 'Sümeyye Ay';
const demoEposta = 'sumeyye.ay@ornek.com';
const demoSifre = 'kapadokya24';
