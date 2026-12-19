import 'package:cepterota/modul_c/mesafe_hesapla.dart';
import 'package:cepterota/ortak/katalog.dart';
import 'package:flutter_test/flutter_test.dart';

// Katalog verisinin tutarlılık testleri (yanlış girilen veri yakalansın)
void main() {
  test('mekan id\'leri benzersiz', () {
    final idler = mekanlar.map((m) => m.id).toList();
    expect(idler.toSet().length, idler.length);
  });

  test('her mekanın şehri ve kategorisi tanımlı', () {
    final sehirAdlari = sehirler.map((s) => s.ad).toSet();
    for (final m in mekanlar) {
      expect(sehirAdlari, contains(m.sehir), reason: m.ad);
      expect(kategoriler, contains(m.kategori), reason: m.ad);
      expect(m.puan, inInclusiveRange(1, 5), reason: m.ad);
    }
  });

  test('her mekan kendi şehrine 160 km\'den yakın (koordinat hatası kontrolü)', () {
    for (final m in mekanlar) {
      final s = sehirler.firstWhere((s) => s.ad == m.sehir);
      expect(mesafeHesapla(m.enlem, m.boylam, s.enlem, s.boylam), lessThan(160), reason: m.ad);
    }
  });
}
