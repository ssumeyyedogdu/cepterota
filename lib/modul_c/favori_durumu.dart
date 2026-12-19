import 'package:flutter/material.dart';

import '../ortak/katalog.dart';
import '../ortak/modeller.dart';
import 'favori_deposu.dart';

// MODÜL C - Favori durumu (Provider)
//
// Favori mekan id'leri bellekte de tutuluyor ki kalp ikonları her ekranda
// anında güncellensin. Her değişiklik aynı zamanda SQLite'a yazılıyor,
// böylece uygulama kapanıp açılınca favoriler kaybolmuyor.
class FavoriDurumu extends ChangeNotifier {
  int? _kullaniciId;
  List<String> _idler = []; // en son eklenen başta

  List<Mekan> get favoriler => [
        for (final id in _idler)
          if (mekanBul(id) != null) mekanBul(id)!,
      ];

  int get sayi => _idler.length;

  bool favorideMi(String mekanId) => _idler.contains(mekanId);

  Future<void> kullaniciDegisti(int? kullaniciId) async {
    if (_kullaniciId == kullaniciId) return;
    _kullaniciId = kullaniciId;
    _idler = kullaniciId == null ? [] : await FavoriDeposu.kullanicininFavorileri(kullaniciId);
    notifyListeners();
  }

  // Favorideyse çıkarır, değilse ekler. Yeni durumu döndürür.
  Future<bool> degistir(String mekanId) async {
    final k = _kullaniciId;
    if (k == null) return false;
    if (_idler.contains(mekanId)) {
      _idler = _idler.where((i) => i != mekanId).toList();
      notifyListeners();
      await FavoriDeposu.cikar(k, mekanId);
      return false;
    } else {
      _idler = [mekanId, ..._idler];
      notifyListeners();
      await FavoriDeposu.ekle(k, mekanId);
      return true;
    }
  }

  // Favoriden çıkarır; geri almak için gereken bilgiyi (sıra ve eklenme zamanı) döndürür
  Future<({int sira, DateTime? tarih})?> cikar(String mekanId) async {
    final k = _kullaniciId;
    final sira = _idler.indexOf(mekanId);
    if (k == null || sira < 0) return null;
    final tarih = await FavoriDeposu.eklenmeZamani(k, mekanId);
    _idler = [..._idler]..removeAt(sira);
    notifyListeners();
    await FavoriDeposu.cikar(k, mekanId);
    return (sira: sira, tarih: tarih);
  }

  // "Geri al": mekanı eski sırasına ve eski eklenme zamanıyla geri koyar
  Future<void> geriAl(String mekanId, ({int sira, DateTime? tarih}) eski) async {
    final k = _kullaniciId;
    if (k == null || _idler.contains(mekanId)) return;
    _idler = [..._idler]..insert(eski.sira.clamp(0, _idler.length), mekanId);
    notifyListeners();
    await FavoriDeposu.ekle(k, mekanId, tarih: eski.tarih);
  }
}
