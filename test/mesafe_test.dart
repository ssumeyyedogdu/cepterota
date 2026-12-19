import 'package:cepterota/modul_c/mesafe_hesapla.dart';
import 'package:flutter_test/flutter_test.dart';

// MODÜL C - Mesafe hesaplama kurallarının birim testleri
void main() {
  group('mesafeHesapla (Haversine)', () {
    test('aynı noktanın mesafesi 0 olmalı', () {
      expect(mesafeHesapla(41.0086, 28.9802, 41.0086, 28.9802), 0);
    });

    test('Ayasofya - Anıtkabir arası yaklaşık 348 km olmalı', () {
      expect(mesafeHesapla(41.0086, 28.9802, 39.9250, 32.8369), closeTo(348, 5));
    });

    test('ekvatorda 1 derece enlem yaklaşık 111,19 km olmalı', () {
      expect(mesafeHesapla(0, 0, 1, 0), closeTo(111.19, 0.05));
    });

    test('A-B mesafesi B-A mesafesine eşit olmalı', () {
      expect(mesafeHesapla(41.0, 29.0, 39.9, 32.8), closeTo(mesafeHesapla(39.9, 32.8, 41.0, 29.0), 1e-9));
    });

    test('geçersiz koordinatta hata vermeli', () {
      expect(() => mesafeHesapla(95, 0, 0, 0), throwsArgumentError);
      expect(() => mesafeHesapla(0, 0, 0, 200), throwsArgumentError);
      expect(() => mesafeHesapla(double.nan, 0, 0, 0), throwsArgumentError);
    });
  });

  group('rotaMesafesi', () {
    test('boş ve tek duraklı rota 0 km', () {
      expect(rotaMesafesi([]), 0);
      expect(rotaMesafesi([(enlem: 41.0, boylam: 29.0)]), 0);
    });

    test('rota mesafesi ardışık mesafelerin toplamı', () {
      const a = (enlem: 41.0086, boylam: 28.9802);
      const b = (enlem: 39.9250, boylam: 32.8369);
      const c = (enlem: 38.6431, boylam: 34.8289);
      final beklenen = mesafeHesapla(a.enlem, a.boylam, b.enlem, b.boylam) +
          mesafeHesapla(b.enlem, b.boylam, c.enlem, c.boylam);
      expect(rotaMesafesi([a, b, c]), closeTo(beklenen, 1e-9));
    });
  });

  group('süre ve yazı biçimleri', () {
    test('tahmini süre: şehirlerarası 80 km/sa, şehir içi 35 km/sa (1,3 yol katsayısı)', () {
      expect(tahminiSureDakika(80), 78); // 80 * 1,3 / 80 saat
      expect(tahminiSureDakika(10), 22); // 10 * 1,3 / 35 saat
      expect(tahminiSureDakika(10, hiz: 5), 156); // yürüyüş
      expect(tahminiSureDakika(0), 0);
    });

    test('mesafe yazısı', () {
      expect(mesafeYazisi(0.45), '450 m');
      expect(mesafeYazisi(12.34), '12,3 km');
      expect(mesafeYazisi(347.8), '348 km');
    });

    test('süre yazısı', () {
      expect(sureYazisi(45), '45 dk');
      expect(sureYazisi(120), '2 sa');
      expect(sureYazisi(78), '1 sa 18 dk');
    });
  });
}
