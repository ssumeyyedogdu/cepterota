import 'package:cepterota/modul_a/kullanici_deposu.dart';
import 'package:cepterota/modul_b/gezi_deposu.dart';
import 'package:cepterota/modul_b/gezi_durumu.dart';
import 'package:cepterota/modul_b/yorum_deposu.dart';
import 'package:cepterota/modul_c/favori_deposu.dart';
import 'package:cepterota/ortak/modeller.dart';
import 'package:cepterota/ortak/veritabani.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// SQLite depolarının testleri. Bilgisayarda bellekte geçici veritabanı kullanılıyor.
void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() => Veritabani.ac(dosyaYolu: inMemoryDatabasePath));
  tearDown(Veritabani.kapat);

  group('Kullanıcı hesapları (Modül A)', () {
    test('kayıt olup aynı şifreyle giriş yapılabilir', () async {
      final k = await KullaniciDeposu.kayitOl('Ayşe Yılmaz', 'Ayse@Ornek.com', 'Gezi2026');
      final g = await KullaniciDeposu.girisYap('ayse@ornek.com', 'Gezi2026');
      expect(g.id, k.id);
      expect(g.ad, 'Ayşe Yılmaz');
    });

    test('yanlış şifre ve kayıtsız e-posta reddedilir', () async {
      await KullaniciDeposu.kayitOl('Ali', 'ali@ornek.com', 'Gezi2026');
      expect(() => KullaniciDeposu.girisYap('ali@ornek.com', 'yanlis123'), throwsA(isA<HesapHatasi>()));
      expect(() => KullaniciDeposu.girisYap('yok@ornek.com', 'Gezi2026'), throwsA(isA<HesapHatasi>()));
    });

    test('doğrulanmış e-postayla ikinci hesap açılamaz', () async {
      await KullaniciDeposu.kayitOl('Ali', 'ali@ornek.com', 'Gezi2026', dogrulandi: true);
      expect(() => KullaniciDeposu.kayitOl('Veli', 'ALI@ornek.com', 'Gezi2027'), throwsA(isA<HesapHatasi>()));
    });

    test('doğrulanmamış kayıt yeni kayıtla değişir, oturum geri yüklenmez', () async {
      final k = await KullaniciDeposu.kayitOl('Sahte', 'baskasi@ornek.com', 'Sahte2026');
      expect(await KullaniciDeposu.idIleBul(k.id, sadeceDogrulanmis: true), isNull);
      final k2 = await KullaniciDeposu.kayitOl('Gerçek', 'baskasi@ornek.com', 'Gercek2026');
      expect(k2.id, k.id);
      final d = await KullaniciDeposu.yereldeDene('baskasi@ornek.com', 'Gercek2026');
      expect(d!.sifreDogru, isTrue);
      expect(d.dogrulandi, isFalse);
      await KullaniciDeposu.dogrulandiIsaretle('baskasi@ornek.com');
      expect(await KullaniciDeposu.idIleBul(k.id, sadeceDogrulanmis: true), isNotNull);
    });

    test('şifre düz metin saklanmaz ve her kullanıcının tuzu farklıdır', () async {
      await KullaniciDeposu.kayitOl('A', 'a@ornek.com', 'Ayni1234');
      await KullaniciDeposu.kayitOl('B', 'b@ornek.com', 'Ayni1234');
      final satirlar = await Veritabani.db.query('kullanicilar');
      expect(satirlar.every((s) => s['sifre_ozeti'] != 'Ayni1234'), isTrue);
      expect(satirlar[0]['sifre_ozeti'], isNot(satirlar[1]['sifre_ozeti']));
    });

    test('hesap silinince kullanıcının bütün verileri silinir', () async {
      final k = await KullaniciDeposu.kayitOl('Ali', 'ali@ornek.com', 'Gezi2026');
      await FavoriDeposu.ekle(k.id, 'anitkabir');
      await GeziDeposu.ekle(
          kullaniciId: k.id, baslik: 'Ankara', sehir: 'Ankara', kategori: 'Tarihî',
          baslangic: DateTime(2027), bitis: DateTime(2027, 1, 2), notlar: '', duraklar: ['anitkabir']);
      await KullaniciDeposu.hesabiSil(k.id);
      expect(await FavoriDeposu.kullanicininFavorileri(k.id), isEmpty);
      expect(await GeziDeposu.kullanicininGezileri(k.id), isEmpty);
      expect(await Veritabani.db.query('gezi_duraklari'), isEmpty);
    });
  });

  group('Gezi planları (Modül B)', () {
    test('gezi durakları sırasıyla kaydedilir ve yeniden sıralanır', () async {
      final durum = GeziDurumu();
      await durum.kullaniciDegisti(1);
      final id = await durum.ekle(
        baslik: 'İstanbul', sehir: 'İstanbul', kategori: 'Tarihî',
        baslangic: DateTime(2027, 3, 1), bitis: DateTime(2027, 3, 3), notlar: 'not',
        duraklar: ['ayasofya', 'topkapi', 'galata'],
      );
      expect(durum.geziBul(id)!.gunSayisi, 3);
      // ilk durağı sona taşı (ReorderableListView yeni sırayı +1 veriyor)
      await durum.duraklariSirala(id, 0, 3);
      final kayitli = await GeziDeposu.kullanicininGezileri(1);
      expect(kayitli.first.durakIdleri, ['topkapi', 'galata', 'ayasofya']);
    });

    test('aynı durak ikinci kez eklenmez, çıkarılabilir', () async {
      final durum = GeziDurumu();
      await durum.kullaniciDegisti(1);
      final id = await durum.ekle(
        baslik: 'Ege', sehir: 'İzmir', kategori: 'Sahil',
        baslangic: DateTime(2027), bitis: DateTime(2027), notlar: '');
      expect(await durum.durakEkle(id, 'efes'), isTrue);
      expect(await durum.durakEkle(id, 'efes'), isFalse);
      await durum.durakCikar(id, 'efes');
      expect(durum.geziBul(id)!.durakIdleri, isEmpty);
    });
  });

  group('Yorumlar (Modül B)', () {
    test('yorum kaydedilir ve ortalama puan hesaplanır', () async {
      const k = Kullanici(id: 1, ad: 'Ali', eposta: 'ali@ornek.com');
      await YorumDeposu.ekle(kullanici: k, mekanId: 'efes', puan: 5, metin: 'Muhteşem bir antik kent.');
      await YorumDeposu.ekle(kullanici: k, mekanId: 'efes', puan: 3, metin: 'Yazın çok sıcak oluyor.');
      final yorumlar = await YorumDeposu.mekaninYorumlari('efes');
      expect(yorumlar.length, 2);
      // (4.8 * 20 + 5 + 3) / 22
      expect(YorumDeposu.ortalamaPuan(4.8, yorumlar), closeTo(104 / 22, 1e-9));
      expect(YorumDeposu.ortalamaPuan(4.8, []), 4.8);
    });

    test('1-5 dışındaki puan veritabanı tarafından reddedilir', () async {
      const k = Kullanici(id: 1, ad: 'Ali', eposta: '');
      expect(
        () => YorumDeposu.ekle(kullanici: k, mekanId: 'efes', puan: 6, metin: 'Geçersiz puan denemesi'),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  group('Favoriler (Modül C)', () {
    test('favori eklenir, tekrar eklenmez, çıkarılır', () async {
      await FavoriDeposu.ekle(1, 'sumela');
      await FavoriDeposu.ekle(1, 'sumela');
      await FavoriDeposu.ekle(1, 'uzungol');
      await FavoriDeposu.ekle(2, 'efes');
      expect((await FavoriDeposu.kullanicininFavorileri(1)).toSet(), {'sumela', 'uzungol'});
      await FavoriDeposu.cikar(1, 'sumela');
      expect(await FavoriDeposu.kullanicininFavorileri(1), ['uzungol']);
      expect(await FavoriDeposu.kullanicininFavorileri(2), ['efes']);
    });
  });
}
