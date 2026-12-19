import 'package:cepterota/modul_a/kullanici_deposu.dart';
import 'package:cepterota/modul_b/gezi_deposu.dart';
import 'package:cepterota/modul_c/ai_planlayici.dart';
import 'package:cepterota/modul_c/butce.dart';
import 'package:cepterota/modul_c/sesli_rehber.dart';
import 'package:cepterota/ortak/katalog.dart';
import 'package:cepterota/ortak/veritabani.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

// MODÜL C - AI planlayıcı, sesli rehber metni ve bütçe testleri
PlanIstegi istek({List<String> sehirler = const ['İstanbul'], int gun = 2, double? butce, Tempo tempo = Tempo.dengeli}) =>
    PlanIstegi(
      sehirler: sehirler,
      baslangic: DateTime(2027, 4, 17),
      gun: gun,
      kisi: 2,
      butce: butce,
      ilgiler: const {'Tarih'},
      ulasim: PlanUlasim.yuruyusToplu,
      tempo: tempo,
      konaklama: 'Orta',
      erisilebilir: false,
      cocuklu: false,
    );

void main() {
  group('Serbest metin', () {
    test('şehir, gün, kişi ve bütçe anlaşılır', () {
      final c = metniCoz("500 TL ile İstanbul'da bir gün, 2 kişi müze");
      expect(c.sehirler, ['İstanbul']);
      expect(c.gun, 1);
      expect(c.kisi, 2);
      expect(c.butce, 500);
      expect(c.ilgiler, contains('Tarih'));
    });

    test('takma adlar ve "bin" çözülür', () {
      final c = metniCoz('Kapadokya hafta sonu 10 bin lira');
      expect(c.sehirler, ['Nevşehir']);
      expect(c.gun, 2);
      expect(c.butce, 10000);
    });
  });

  group('Planlayıcı', () {
    test('her gün için program çıkar, yerler tekrar etmez', () {
      final p = AkilliPlanlayici.planla(istek());
      expect(p.gunler.length, 2);
      final idler = p.tumMekanlar.map((m) => m.id).toList();
      expect(idler.toSet().length, idler.length);
      expect(p.tumMekanlar.every((m) => m.sehir == 'İstanbul'), isTrue);
    });

    test('gün süresi tempo sınırını aşmaz ve saatler sıralı', () {
      final i = istek(tempo: Tempo.sakin);
      for (final g in AkilliPlanlayici.planla(i).gunler) {
        for (var k = 1; k < g.ogeler.length; k++) {
          expect(g.ogeler[k].basla, greaterThanOrEqualTo(g.ogeler[k - 1].basla));
        }
        expect(g.bitisDakika - AkilliPlanlayici.gunBaslangici, lessThanOrEqualTo(i.gunlukDakika + 60));
      }
    });

    test('düşük bütçede aşım uyarısı ve tasarruf önerisi verilir', () {
      final p = AkilliPlanlayici.planla(istek(butce: 500));
      expect(p.butceAsiliyor, isTrue);
      expect(p.oneriler, isNotEmpty);
    });

    test('Plan B alternatifleri plandaki yerleri önermez, değiştirme uygulanır', () {
      final p = AkilliPlanlayici.planla(istek());
      final eski = p.gunler.first.mekanlar.first;
      final alt = AkilliPlanlayici.alternatifler(p, eski);
      expect(alt, isNotEmpty);
      expect(alt.any((m) => p.tumMekanlar.contains(m)), isFalse);
      final yeni = AkilliPlanlayici.degistir(p, eski, alt.first);
      expect(yeni.tumMekanlar, contains(alt.first));
      expect(yeni.tumMekanlar, isNot(contains(eski)));
    });

    test('çıkarılan yer yeniden planlamada yer almaz', () {
      final p = AkilliPlanlayici.planla(istek());
      final cikan = p.tumMekanlar.first;
      final yeni = AkilliPlanlayici.planla(p.istek.kopya(haric: {cikan.id}));
      expect(yeni.tumMekanlar, isNot(contains(cikan)));
    });
  });

  test('sesli rehber yalnızca katalog bilgisini okur', () {
    final m = mekanBul('goreme')!;
    for (final mod in RehberModu.values) {
      final metin = rehberMetni(m, mod).map((b) => b.metin).join(' ');
      expect(metin, contains(m.ad));
    }
    final detay = rehberMetni(m, RehberModu.detayli).map((b) => b.metin).join(' ');
    expect(detay, contains(m.aciklama));
  });

  test('para biçimi', () {
    expect(tlYaz(1250), '1.250 ₺');
    expect(tlYaz(1000000), '1.000.000 ₺');
    expect(tlYaz(0), '0 ₺');
  });

  group('Bütçe deposu', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    });
    setUp(() => Veritabani.ac(dosyaYolu: inMemoryDatabasePath));
    tearDown(Veritabani.kapat);

    test('bütçe ve harcamalar kaydedilir, silinir; gezi silinince gider', () async {
      final k = await KullaniciDeposu.kayitOl('Ayşe', 'ayse@ornek.com', 'Gezi2026');
      final id = await GeziDeposu.ekle(
          kullaniciId: k.id, baslik: 'Test', sehir: 'İstanbul', kategori: 'Tarih', baslangic: null, bitis: null, notlar: '');
      await ButceDeposu.kaydet(Butce(geziId: id, toplam: 5000, kisi: 2, tahmin: const {'Yemek': 2000}));
      await ButceDeposu.harcamaEkle(id, 'Yemek', 450, 'Öğle', DateTime(2027, 1, 1));
      await ButceDeposu.harcamaEkle(id, 'Ulaşım', 80, '', DateTime(2027, 1, 1));
      final b = await ButceDeposu.butce(id);
      expect(b!.toplam, 5000);
      expect(b.tahmin['Yemek'], 2000);
      final h = await ButceDeposu.harcamalar(id);
      expect(h.length, 2);
      await ButceDeposu.harcamaSil(h.first.id);
      expect((await ButceDeposu.harcamalar(id)).length, 1);
      await GeziDeposu.sil(id);
      expect(await ButceDeposu.butce(id), isNull);
      expect(await ButceDeposu.harcamalar(id), isEmpty);
    });
  });
}
