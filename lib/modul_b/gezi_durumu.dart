import 'package:flutter/material.dart';

import '../ortak/modeller.dart';
import 'gezi_deposu.dart';

// MODÜL B - Giriş yapan kullanıcının gezi planları (Provider)
// Ekranlar listeyi buradan okuyor; bir değişiklik olunca veritabanına
// yazılıyor ve notifyListeners ile bütün ekranlar yenileniyor.
class GeziDurumu extends ChangeNotifier {
  int? _kullaniciId;
  List<GeziPlani> _geziler = [];

  List<GeziPlani> get geziler => _geziler;

  GeziPlani? geziBul(int id) {
    for (final g in _geziler) {
      if (g.id == id) return g;
    }
    return null;
  }

  // Oturum değişince (giriş/çıkış) main.dart'tan çağrılıyor
  Future<void> kullaniciDegisti(int? kullaniciId) async {
    if (_kullaniciId == kullaniciId) return;
    _kullaniciId = kullaniciId;
    await yenile();
  }

  Future<void> yenile() async {
    final id = _kullaniciId;
    _geziler = id == null ? [] : await GeziDeposu.kullanicininGezileri(id);
    notifyListeners();
  }

  Future<int> ekle({
    required String baslik,
    required String sehir,
    required String kategori,
    required DateTime? baslangic,
    required DateTime? bitis,
    required String notlar,
    List<String> duraklar = const [],
    String? kapak,
  }) async {
    final id = await GeziDeposu.ekle(
      kullaniciId: _kullaniciId ?? 0,
      baslik: baslik,
      sehir: sehir,
      kategori: kategori,
      baslangic: baslangic,
      bitis: bitis,
      notlar: notlar,
      duraklar: duraklar,
      kapak: kapak,
    );
    await yenile();
    return id;
  }

  Future<void> guncelle(GeziPlani g) async {
    await GeziDeposu.guncelle(g);
    await yenile();
  }

  Future<void> sil(int geziId) async {
    await GeziDeposu.sil(geziId);
    await yenile();
  }

  // Plana durak ekler; zaten varsa false döner
  Future<bool> durakEkle(int geziId, String mekanId) async {
    final g = geziBul(geziId);
    if (g == null || g.durakIdleri.contains(mekanId)) return false;
    await GeziDeposu.duraklariKaydet(geziId, [...g.durakIdleri, mekanId]);
    await yenile();
    return true;
  }

  // Durak listesini verilen sırayla baştan kaydeder (gezi planlama ekranı)
  Future<void> duraklariKaydet(int geziId, List<String> duraklar) async {
    await GeziDeposu.duraklariKaydet(geziId, duraklar);
    await yenile();
  }

  Future<void> durakCikar(int geziId, String mekanId) async {
    final g = geziBul(geziId);
    if (g == null) return;
    await GeziDeposu.duraklariKaydet(geziId, g.durakIdleri.where((d) => d != mekanId).toList());
    await yenile();
  }

  Future<void> duraklariSirala(int geziId, int eskiSira, int yeniSira) async {
    final g = geziBul(geziId);
    if (g == null) return;
    final liste = [...g.durakIdleri];
    // ReorderableListView aşağı taşırken hedefi bir fazla veriyor
    if (yeniSira > eskiSira) yeniSira -= 1;
    liste.insert(yeniSira, liste.removeAt(eskiSira));
    // ekranda gecikme olmasın diye önce bellekte güncelle, sonra kaydet
    _geziler = [
      for (final x in _geziler)
        x.id == geziId ? x.kopya(durakIdleri: liste) : x,
    ];
    notifyListeners();
    await GeziDeposu.duraklariKaydet(geziId, liste);
  }
}
