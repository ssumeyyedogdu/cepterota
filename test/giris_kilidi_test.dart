import 'package:cepterota/modul_a/kullanici_deposu.dart';
import 'package:cepterota/modul_a/oturum_durumu.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('4 hatalı denemeye kadar kilit yok, 5.de kilitlenir, başarılı girişte sıfırlanır', () async {
    const e = 'deneme@ornek.com';
    for (var i = 0; i < 4; i++) {
      await GirisKilidi.hatali(e);
      await GirisKilidi.kontrol(e); // hata fırlatmamalı
    }
    await GirisKilidi.hatali(e);
    expect(() => GirisKilidi.kontrol(e), throwsA(isA<HesapHatasi>()));
    await GirisKilidi.sifirla(e);
    await GirisKilidi.kontrol(e);
  });
}
