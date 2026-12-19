import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ortak/katalog.dart';
import '../ortak/modeller.dart';
import 'iller.dart';
import 'mesafe_hesapla.dart';

// MODÜL C - Kullanıcının GPS konumu (Provider)
//
// Konum kullanıcı istediğinde alınır:
//   1. Hemen: telefonun bildiği son konum (birkaç saniye içinde gösterilir)
//   2. Ardından: GPS'ten yüksek doğruluklu konum (doğruluk metre olarak tutulur)
//   3. Yakınımda ekranı açıkken canlı takip (25 m'de bir güncellenir, yön dahil)
// Bulunduğun il ve ilçe, 81 il verisindeki en yakın yerlerden internetsiz
// bulunur. Son konum telefonda saklanır; uygulama açılınca mesafeler hemen
// görünür. Arka planda takip yapılmaz.
class KonumDurumu extends ChangeNotifier {
  double? enlem;
  double? boylam;
  double? dogruluk; // metre (±)
  double? yon; // derece, hareket yönü (canlı takipte)
  double? hiz; // m/sn
  DateTime? zaman;
  bool yukleniyor = false;
  bool takipte = false;
  String? hata;
  String? il; // bulunduğun il (veriden)
  String? ilce; // bulunduğun ilçe (veriden)
  bool manuel = false; // kullanıcı şehri elle seçti

  StreamSubscription<Position>? _akis;
  static const _anahtar = 'son_konum';

  bool get konumVar => enlem != null && boylam != null;

  String get dogrulukYazisi {
    final d = dogruluk;
    if (d == null || manuel) return manuel ? 'Elle seçildi' : '';
    return d < 1000 ? '±${d.round()} m' : '±${(d / 1000).toStringAsFixed(1)} km';
  }

  String? get bolgeYazisi => il == null ? null : (ilce == null || ilce!.endsWith('Merkez') ? il : '$ilce, $il');

  // Uygulama açılışında son bilinen konum (24 saatten yeniyse)
  Future<void> sonKonumuYukle() async {
    try {
      final t = await SharedPreferences.getInstance();
      final l = t.getStringList(_anahtar);
      if (l == null || l.length < 4) return;
      final z = DateTime.tryParse(l[3]);
      if (z == null || DateTime.now().difference(z).inHours > 24) return;
      enlem = double.parse(l[0]);
      boylam = double.parse(l[1]);
      dogruluk = double.tryParse(l[2]);
      zaman = z;
      notifyListeners();
      unawaited(_bolgeBul());
    } catch (_) {}
  }

  Future<void> _kaydet() async {
    if (!konumVar || manuel) return;
    try {
      final t = await SharedPreferences.getInstance();
      await t.setStringList(_anahtar, ['$enlem', '$boylam', '${dogruluk ?? ''}', (zaman ?? DateTime.now()).toIso8601String()]);
    } catch (_) {}
  }

  Future<bool> _izinVarMi() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw 'Konum servisi kapalı. Ayarlardan açabilirsiniz.';
    }
    var izin = await Geolocator.checkPermission();
    if (izin == LocationPermission.denied) {
      izin = await Geolocator.requestPermission();
    }
    if (izin == LocationPermission.denied) {
      throw 'Konum izni verilmedi.';
    }
    if (izin == LocationPermission.deniedForever) {
      throw 'Konum izni kalıcı olarak reddedildi. Uygulama ayarlarından izin verin.';
    }
    return true;
  }

  void _uygula(Position p) {
    enlem = p.latitude;
    boylam = p.longitude;
    dogruluk = p.accuracy;
    if (p.heading >= 0 && p.speed > 0.6) yon = p.heading; // dururken yön güvenilmez
    hiz = p.speed >= 0 ? p.speed : null;
    zaman = p.timestamp;
    manuel = false;
    hata = null;
  }

  Future<void> konumAl() async {
    yukleniyor = true;
    hata = null;
    notifyListeners();
    try {
      await _izinVarMi();
      // 1) Hızlı ilk konum: telefonun bildiği son konum (10 dakikadan yeniyse)
      final son = await Geolocator.getLastKnownPosition();
      if (son != null && DateTime.now().difference(son.timestamp).inMinutes < 10) {
        _uygula(son);
        notifyListeners();
      }
      // 2) Doğru konum: GPS (en iyi doğruluk), olmazsa orta doğruluk
      Position p;
      try {
        p = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, timeLimit: Duration(seconds: 20)),
        );
      } on TimeoutException {
        p = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(accuracy: LocationAccuracy.medium, timeLimit: Duration(seconds: 10)),
        );
      }
      _uygula(p);
      unawaited(_kaydet());
      unawaited(_bolgeBul());
    } catch (h) {
      if (!konumVar) hata = h is String ? h : 'Konum alınamadı. Açık alanda tekrar dene.';
    }
    yukleniyor = false;
    notifyListeners();
  }

  // Canlı takip (Yakınımda ekranı açıkken). 25 m'de bir güncellenir.
  Future<void> takibiBaslat() async {
    if (_akis != null) return;
    try {
      await _izinVarMi();
    } catch (h) {
      hata = h is String ? h : 'Konum alınamadı.';
      notifyListeners();
      return;
    }
    takipte = true;
    notifyListeners();
    String? sonIl;
    _akis = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.best, distanceFilter: 25),
    ).listen((p) {
      _uygula(p);
      notifyListeners();
      if (sonIl == null || il != sonIl) unawaited(_bolgeBul());
      sonIl = il;
    }, onError: (_) {
      takipte = false;
      notifyListeners();
    });
  }

  Future<void> takibiDurdur() async {
    await _akis?.cancel();
    _akis = null;
    takipte = false;
    unawaited(_kaydet());
  }

  // Bulunduğun il/ilçe: 81 il verisindeki en yakın kayıtlı yerin il ve ilçesi
  Future<void> _bolgeBul() async {
    if (!konumVar) return;
    try {
      final iller = await IlVerisi.iller();
      // Önce en yakın il merkezleri (kaba), sonra o illerin yerleri (ince)
      final adaylar = [...iller]..sort((a, b) => mesafeHesapla(enlem!, boylam!, a.enlem, a.boylam)
          .compareTo(mesafeHesapla(enlem!, boylam!, b.enlem, b.boylam)));
      Yer? enYakin;
      var enKisa = double.infinity;
      for (final a in adaylar.take(4)) {
        for (final y in await IlVerisi.yerler(a.plaka)) {
          if ((y.enlem - enlem!).abs() > 0.2 || (y.boylam - boylam!).abs() > 0.25) continue;
          final km = mesafeHesapla(enlem!, boylam!, y.enlem, y.boylam);
          if (km < enKisa) {
            enKisa = km;
            enYakin = y;
          }
        }
      }
      if (enYakin == null || enKisa > 25) {
        il = enKisa > 25 && adaylar.isNotEmpty ? adaylar.first.ad : null;
        ilce = null;
      } else {
        il = iller.firstWhere((i) => i.plaka == enYakin!.plaka).ad;
        ilce = enYakin.ilce.isEmpty ? null : enYakin.ilce;
      }
      notifyListeners();
    } catch (_) {}
  }

  // Konum alınamadığında kullanıcının şehir seçerek konum belirlemesi
  void manuelKonum(Sehir sehir) {
    enlem = sehir.enlem;
    boylam = sehir.boylam;
    dogruluk = null;
    manuel = true;
    hata = null;
    il = sehir.ad;
    ilce = null;
    notifyListeners();
  }

  double? uzaklik(double hedefEnlem, double hedefBoylam) {
    if (!konumVar) return null;
    return mesafeHesapla(enlem!, boylam!, hedefEnlem, hedefBoylam);
  }

  String? uzaklikYazisi(double hedefEnlem, double hedefBoylam) {
    final km = uzaklik(hedefEnlem, hedefBoylam);
    return km == null ? null : '${mesafeYazisi(km)} uzakta';
  }

  Sehir? enYakinSehir() {
    if (!konumVar) return null;
    Sehir? enYakin;
    var enKisa = double.infinity;
    for (final s in sehirler) {
      final km = uzaklik(s.enlem, s.boylam)!;
      if (km < enKisa) {
        enKisa = km;
        enYakin = s;
      }
    }
    return enYakin;
  }

  @override
  void dispose() {
    _akis?.cancel();
    super.dispose();
  }
}

// İki nokta arasındaki pusula yönü (0 = kuzey, derece)
double yonAcisi(double e1, double b1, double e2, double b2) {
  const r = math.pi / 180;
  final y = math.sin((b2 - b1) * r) * math.cos(e2 * r);
  final x = math.cos(e1 * r) * math.sin(e2 * r) - math.sin(e1 * r) * math.cos(e2 * r) * math.cos((b2 - b1) * r);
  return (math.atan2(y, x) / r + 360) % 360;
}
