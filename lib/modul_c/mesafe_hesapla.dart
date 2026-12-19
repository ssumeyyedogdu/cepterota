import 'dart:math';

// MODÜL C - Mesafe hesaplama (Haversine formülü)
//
// İki noktanın enlem ve boylamından kuş uçuşu mesafeyi km olarak buluyor.
// Dünya küre olduğu için düz çizgi (Pisagor) yerine bu formül kullanılıyor.
//
//   a = sin²(Δenlem/2) + cos(enlem1) · cos(enlem2) · sin²(Δboylam/2)
//   c = 2 · atan2(√a, √(1−a))
//   mesafe = R · c        (R = 6371 km)

const double dunyaYaricapi = 6371;

double mesafeHesapla(double enlem1, double boylam1, double enlem2, double boylam2) {
  if (!gecerliKoordinat(enlem1, boylam1) || !gecerliKoordinat(enlem2, boylam2)) {
    throw ArgumentError('Geçersiz koordinat');
  }
  final enlemFarki = dereceyiRadyanaCevir(enlem2 - enlem1);
  final boylamFarki = dereceyiRadyanaCevir(boylam2 - boylam1);

  final a = sin(enlemFarki / 2) * sin(enlemFarki / 2) +
      cos(dereceyiRadyanaCevir(enlem1)) *
          cos(dereceyiRadyanaCevir(enlem2)) *
          sin(boylamFarki / 2) *
          sin(boylamFarki / 2);
  final c = 2 * atan2(sqrt(a), sqrt(1 - a));
  return dunyaYaricapi * c;
}

double dereceyiRadyanaCevir(double derece) => derece * pi / 180;

bool gecerliKoordinat(double enlem, double boylam) =>
    enlem.isFinite && boylam.isFinite && enlem.abs() <= 90 && boylam.abs() <= 180;

// Sıralı duraklar arasındaki toplam mesafe: 1→2 + 2→3 + ...
double rotaMesafesi(List<({double enlem, double boylam})> noktalar) {
  var toplam = 0.0;
  for (var i = 1; i < noktalar.length; i++) {
    toplam += mesafeHesapla(
        noktalar[i - 1].enlem, noktalar[i - 1].boylam, noktalar[i].enlem, noktalar[i].boylam);
  }
  return toplam;
}

// Kuş uçuşu mesafeden tahmini yol süresi (dakika).
// Yollar dümdüz olmadığı için mesafe 1,3 ile çarpılıyor.
// Hız verilmezse: 25 km'den kısa yollar şehir içi sayılıp 35 km/sa,
// daha uzunları şehirlerarası sayılıp 80 km/sa kabul ediliyor.
int tahminiSureDakika(double km, {double? hiz}) {
  if (km <= 0) return 0;
  final h = hiz ?? (km < 25 ? 35 : 80);
  return (km * 1.3 / h * 60).round();
}

String mesafeYazisi(double km) {
  if (km < 1) return '${(km * 1000).round()} m';
  if (km < 100) return '${km.toStringAsFixed(1).replaceAll('.', ',')} km';
  return '${km.round()} km';
}

String sureYazisi(int dakika) {
  if (dakika < 60) return '$dakika dk';
  final s = dakika ~/ 60;
  final d = dakika % 60;
  return d == 0 ? '$s sa' : '$s sa $d dk';
}

// Yol mesafesi tahmini: duraklar arası kuş uçuşu toplam × 1,3
// (tahminiSureDakika ile aynı katsayı; kartlardaki "265 km" gibi değerler)
double yolMesafesi(List<({double enlem, double boylam})> noktalar) => rotaMesafesi(noktalar) * 1.3;

// "1 sa 5 dk" yerine kartlarda kullanılan kısa biçim: 90 dk → "1,5 sa"
String kisaSure(int dakika) {
  if (dakika < 60) return '$dakika dk';
  final saat = dakika / 60;
  final yuvarlak = (saat * 2).round() / 2; // yarım saate yuvarla
  return yuvarlak == yuvarlak.roundToDouble()
      ? '${yuvarlak.round()} sa'
      : '${yuvarlak.toStringAsFixed(1).replaceAll('.', ',')} sa';
}

// Katalogdaki ziyaret süresi yazısından dakika: "45 dk", "1,5 saat", "3–4 saat", "Yarım gün"
int ziyaretDakikasi(String sure) {
  final s = sure.toLowerCase();
  if (s.contains('yarım gün')) return 240;
  if (s.contains('tam gün')) return 480;
  final sayilar = RegExp(r'\d+(?:,\d+)?').allMatches(s).map((m) => double.parse(m[0]!.replaceAll(',', '.'))).toList();
  if (sayilar.isEmpty) return 60;
  final ort = sayilar.reduce((a, b) => a + b) / sayilar.length; // "3–4 saat" → 3,5
  return s.contains('dk') && !s.contains('saat') ? ort.round() : (ort * 60).round();
}

// 420 → "7 saat", 375 → "6 sa 15 dk"
String uzunSure(int dakika) => dakika % 60 == 0 && dakika >= 60 ? '${dakika ~/ 60} saat' : sureYazisi(dakika);
