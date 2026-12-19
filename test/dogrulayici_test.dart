import 'package:cepterota/ortak/dogrulayicilar.dart';
import 'package:flutter_test/flutter_test.dart';

// Form kurallarının birim testleri
void main() {
  test('e-posta', () {
    expect(Dogrulayicilar.eposta(''), isNotNull);
    expect(Dogrulayicilar.eposta('gezgin'), isNotNull);
    expect(Dogrulayicilar.eposta('gezgin@cepterota.app'), isNull);
  });

  test('yeni şifre: 8+ karakter, harf ve rakam', () {
    expect(Dogrulayicilar.yeniSifre('kisa1'), isNotNull);
    expect(Dogrulayicilar.yeniSifre('sadeceharf'), isNotNull);
    expect(Dogrulayicilar.yeniSifre('12345678'), isNotNull);
    expect(Dogrulayicilar.yeniSifre('Cepte123'), isNull);
    expect(Dogrulayicilar.yeniSifre('password1'), isNotNull, reason: 'yaygın şifre');
    expect(Dogrulayicilar.yeniSifre('ayse.kaya99', eposta: 'ayse.kaya@gmail.com'), isNotNull,
        reason: 'e-posta adını içeren şifre');
    expect(Dogrulayicilar.sifrePuani(''), 0);
    expect(Dogrulayicilar.sifrePuani('abc'), 1);
    expect(Dogrulayicilar.sifrePuani('Rota2026!uzun'), 4);
  });

  test('şifre tekrarı eşleşmeli', () {
    expect(Dogrulayicilar.sifreTekrari('abc', 'abd'), isNotNull);
    expect(Dogrulayicilar.sifreTekrari('Cepte123', 'Cepte123'), isNull);
  });

  test('gezi başlığı 3-40 karakter', () {
    expect(Dogrulayicilar.geziBasligi('  '), isNotNull);
    expect(Dogrulayicilar.geziBasligi('ab'), isNotNull);
    expect(Dogrulayicilar.geziBasligi('a' * 41), isNotNull);
    expect(Dogrulayicilar.geziBasligi('Ege Turu'), isNull);
  });

  test('tarih aralığı', () {
    final d1 = DateTime(2026, 12, 10);
    final d2 = DateTime(2026, 12, 12);
    expect(Dogrulayicilar.tarihAraligi(null, d2), isNotNull);
    expect(Dogrulayicilar.tarihAraligi(d2, d1), isNotNull);
    expect(Dogrulayicilar.tarihAraligi(d1, d1.add(const Duration(days: 61))), isNotNull);
    expect(Dogrulayicilar.tarihAraligi(d1, d2), isNull);
  });

  test('yorum ve puan', () {
    expect(Dogrulayicilar.yorum('kısa'), isNotNull);
    expect(Dogrulayicilar.yorum('Harika bir yerdi, mutlaka gidin.'), isNull);
    expect(Dogrulayicilar.puan(0), isNotNull);
    expect(Dogrulayicilar.puan(5), isNull);
  });
}
