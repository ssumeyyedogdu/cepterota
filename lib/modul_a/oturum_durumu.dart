import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ortak/modeller.dart';
import 'bulut_hesap.dart';
import 'kullanici_deposu.dart';

// MODÜL A - Oturum ve tema durumu (Provider ile bütün uygulamaya açılıyor)
//
// Giriş yapan kullanıcının id'si shared_preferences'a yazılıyor; uygulama
// tekrar açılınca kullanıcı otomatik giriş yapmış oluyor. Koyu mod tercihi
// de aynı şekilde hatırlanıyor.
class OturumDurumu extends ChangeNotifier {
  static const _anahtarKullanici = 'oturum_kullanici_id';
  static const _anahtarKoyuMod = 'koyu_mod';

  Kullanici? _kullanici;
  bool _koyuMod = false; // tasarım açık (kum rengi) görünümü kullanıyor
  bool _hazir = false;

  Kullanici? get kullanici => _kullanici;
  bool get girisYapildi => _kullanici != null;
  bool get koyuMod => _koyuMod;
  bool get hazir => _hazir;

  // Uygulama açılırken bir kez çağrılıyor
  Future<void> yukle() async {
    final tercih = await SharedPreferences.getInstance();
    _koyuMod = tercih.getBool(_anahtarKoyuMod) ?? false;
    final id = tercih.getInt(_anahtarKullanici);
    if (id == 0) {
      _kullanici = Kullanici.misafir;
    } else if (id != null) {
      _kullanici = await KullaniciDeposu.idIleBul(id, sadeceDogrulanmis: true);
    }
    _hazir = true;
    notifyListeners();
  }

  Future<void> _oturumuKaydet({bool hatirla = true}) async {
    final tercih = await SharedPreferences.getInstance();
    if (_kullanici == null || !hatirla) {
      await tercih.remove(_anahtarKullanici);
    } else {
      await tercih.setInt(_anahtarKullanici, _kullanici!.id);
    }
  }

  // "Beni hatırla" kapalıysa oturum kaydedilmez; uygulama kapanınca çıkış yapılmış olur.
  //
  // Güvenlik:
  //  - Art arda 5 hatalı denemeden sonra giriş giderek uzayan sürelerle kilitlenir.
  //  - E-postası doğrulanmamış hesapla giriş yapılamaz ([DogrulamaGerekli]).
  //  - Şifre e-postayla sıfırlandıysa yeni şifre Firebase'den doğrulanır ve
  //    yerel kayda yazılır.
  Future<void> girisYap(String eposta, String sifre, {bool hatirla = true}) async {
    final e = eposta.trim().toLowerCase();
    await GirisKilidi.kontrol(e);
    try {
      _kullanici = await _girisiDogrula(e, sifre);
    } on HesapHatasi catch (h) {
      if (h.mesaj == 'E-posta veya şifre hatalı') await GirisKilidi.hatali(e);
      rethrow;
    }
    await GirisKilidi.sifirla(e);
    await _oturumuKaydet(hatirla: hatirla);
    notifyListeners();
  }

  Future<Kullanici> _girisiDogrula(String e, String sifre) async {
    final yerel = await KullaniciDeposu.yereldeDene(e, sifre);
    if (yerel != null && yerel.sifreDogru) {
      if (yerel.dogrulandi) {
        if (BulutHesap.hazir && e != demoEposta) {
          BulutHesap.giris(e, sifre).ignore(); // şifre değiştirme/silme için arka planda
        }
        return yerel.kullanici;
      }
      // Doğrulanmamış hesap: bağlantıya tıklandıysa Firebase onaylar
      var gonderildi = false;
      if (BulutHesap.hazir) {
        try {
          if (await BulutHesap.giris(e, sifre)) {
            await KullaniciDeposu.dogrulandiIsaretle(e);
            return yerel.kullanici;
          }
          gonderildi = true; // Firebase hesabı var, e-posta daha önce gitti
        } on HesapHatasi {
          // Firebase'de hesap yok (eski sürümde açılmış): gönderim kullanıcı onayıyla
        }
      }
      throw DogrulamaGerekli(ad: yerel.kullanici.ad, eposta: e, sifre: sifre, gonderildi: gonderildi);
    }
    // Yerelde yok (başka cihazda açılmış) ya da şifre e-postayla sıfırlanmış
    if (!BulutHesap.hazir || e == demoEposta) throw const HesapHatasi('E-posta veya şifre hatalı');
    final dogrulandi = await BulutHesap.giris(e, sifre);
    if (!dogrulandi) {
      throw DogrulamaGerekli(ad: yerel?.kullanici.ad ?? e.split('@').first, eposta: e, sifre: sifre, gonderildi: true);
    }
    if (yerel == null) {
      return KullaniciDeposu.kayitOl(e.split('@').first, e, sifre, dogrulandi: true);
    }
    await KullaniciDeposu.sifreyiYaz(e, sifre);
    await KullaniciDeposu.dogrulandiIsaretle(e);
    return yerel.kullanici;
  }

  // Hesap aç: Firebase doğrulama e-postası gönderir, yerel kayıt doğrulanmamış olarak açılır.
  // Doğrulama ekranı [dogrulamaTamamlandi] çağırınca giriş yapılır.
  Future<void> kayitOl(String ad, String eposta, String sifre) async {
    final e = eposta.trim().toLowerCase();
    final var_ = await KullaniciDeposu.yereldeDene(e, sifre);
    if (var_ != null && var_.dogrulandi) throw const HesapHatasi('Bu e-posta ile zaten bir hesap var');
    await BulutHesap.kayit(ad.trim(), e, sifre);
    await KullaniciDeposu.kayitOl(ad, e, sifre);
  }

  Future<void> dogrulamaTamamlandi(String eposta) async {
    await KullaniciDeposu.dogrulandiIsaretle(eposta);
    _kullanici = await KullaniciDeposu.epostaIleBul(eposta);
    await _oturumuKaydet();
    notifyListeners();
  }

  Future<void> misafirGirisi() async {
    _kullanici = Kullanici.misafir;
    await _oturumuKaydet();
    notifyListeners();
  }

  Future<void> cikisYap() async {
    _kullanici = null;
    await BulutHesap.cikis();
    await _oturumuKaydet();
    notifyListeners();
  }

  Future<void> hesabiSil() async {
    final k = _kullanici;
    if (k == null || k.misafirMi) return;
    await KullaniciDeposu.hesabiSil(k.id);
    if (k.eposta != demoEposta) await BulutHesap.hesabiSil();
    await cikisYap();
  }

  Future<void> koyuModuDegistir(bool deger) async {
    _koyuMod = deger;
    notifyListeners();
    final tercih = await SharedPreferences.getInstance();
    await tercih.setBool(_anahtarKoyuMod, deger);
  }
}

// Kaba kuvvet denemelerine karşı: 5 hatalı denemeden sonra 30 sn, sonra her
// hatada süre ikiye katlanır (en fazla 15 dk). Telefonda e-posta başına tutulur.
class GirisKilidi {
  static String _a(String e) => 'giris_kilidi_$e';

  static Future<void> kontrol(String e) async {
    final t = await SharedPreferences.getInstance();
    final l = t.getStringList(_a(e));
    if (l == null) return;
    final bitis = DateTime.tryParse(l[1]);
    if (bitis == null) return;
    final kalan = bitis.difference(DateTime.now());
    if (kalan > Duration.zero) {
      final sn = kalan.inSeconds + 1;
      throw HesapHatasi(sn < 60
          ? 'Çok fazla hatalı deneme. $sn saniye sonra tekrar dene.'
          : 'Çok fazla hatalı deneme. ${(sn / 60).ceil()} dakika sonra tekrar dene.');
    }
  }

  static Future<void> hatali(String e) async {
    final t = await SharedPreferences.getInstance();
    final l = t.getStringList(_a(e));
    final n = (l == null ? 0 : int.tryParse(l[0]) ?? 0) + 1;
    var bitis = '';
    if (n >= 5) {
      final sn = (30 * (1 << (n - 5).clamp(0, 5))).clamp(30, 900);
      bitis = DateTime.now().add(Duration(seconds: sn)).toIso8601String();
    }
    await t.setStringList(_a(e), ['$n', bitis]);
  }

  static Future<void> sifirla(String e) async => (await SharedPreferences.getInstance()).remove(_a(e));
}
