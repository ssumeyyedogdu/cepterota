import 'dart:convert';
import 'dart:io';

import 'package:cepterota/modul_c/iller.dart';
import 'package:flutter_test/flutter_test.dart';

// MODÜL C - 81 il verisi testleri
void main() {
  test('81 ilin hepsi var ve her ilin veri dosyası açılıyor', () {
    final iller = jsonDecode(File('assets/iller/iller.json').readAsStringSync()) as Map<String, dynamic>;
    expect(iller.length, 81);
    for (var p = 1; p <= 81; p++) {
      final plaka = p.toString().padLeft(2, '0');
      expect(iller.containsKey(plaka), isTrue, reason: 'eksik il: $plaka');
      final l = jsonDecode(File('assets/iller/$plaka.json').readAsStringSync()) as List;
      expect(l, isNotEmpty, reason: '${iller[plaka]['ad']} boş');
      final y = Yer.diziden(l.first as List, plaka);
      expect(y.ad, isNotEmpty);
    }
  });

  test('OSM etiketleri doğru kategoriye ayrılır', () {
    expect(yerSinifi({'name': 'Etnografya Müzesi', 'tourism': 'museum'}), ('muze', 'Müze'));
    expect(yerSinifi({'name': 'Hacı Usta Lokantası', 'amenity': 'restaurant'})?.$1, 'lokanta');
    expect(yerSinifi({'name': 'Mavi', 'amenity': 'restaurant', 'cuisine': 'kebab'})?.$1, 'lokanta');
    expect(yerSinifi({'name': 'Trattoria', 'amenity': 'restaurant', 'cuisine': 'italian'})?.$1, 'restoran');
    expect(yerSinifi({'name': 'Kahve Durağı', 'amenity': 'cafe'})?.$1, 'kafe');
    expect(yerSinifi({'name': 'Rumeli Hisarı', 'historic': 'castle'}), ('tarihi', 'Kale'));
    expect(yerSinifi({'amenity': 'cafe'}), isNull); // adsız yer alınmaz
    expect(yerSinifi({'name': 'Eski bina', 'historic': 'building'}), isNull);
  });

  test('açılış saatleri ve mutfak Türkçeleşir', () {
    expect(saatleriYaz('Mo-Fr 09:00-18:00; Sa 10:00-14:00'), 'Pzt–Cum 09:00–18:00 · Cmt 10:00–14:00');
    expect(saatleriYaz('24/7'), 'Her gün 24 saat açık');
    expect(mutfakYaz('turkish;kebab'), 'Türk mutfağı, Kebap');
  });

  group('Türkiye geneli arama', () {
    Yer yer(String id, String ad, String kat, String plaka, String ilce, {String tur = 'Gezilecek yer'}) =>
        Yer.diziden([id, ad, kat, tur, 41.0, 33.0, ilce, '', '', '', '', '', '', ''], plaka);
    const kastamonu = Il(
        plaka: '37', ad: 'Kastamonu', enlem: 41.4, boylam: 33.8, wikidata: '', gorsel: '', sayi: 3,
        ilceler: ['Küre', 'Kastamonu Merkez', 'Cide']);
    const denizli = Il(
        plaka: '20', ad: 'Denizli', enlem: 37.8, boylam: 29.1, wikidata: '', gorsel: '', sayi: 2,
        ilceler: ['Kale', 'Pamukkale']);
    final iller = [kastamonu, denizli];
    final yerler = [
      yer('Q1', 'Küre Ulu Camii', 'tarihi', '37', 'Küre', tur: 'Cami'),
      yer('n2', 'Hacı Lokantası', 'lokanta', '37', 'Küre', tur: 'Lokanta'),
      yer('n3', 'Kastamonu Kalesi', 'tarihi', '37', 'Kastamonu Merkez', tur: 'Kale'),
      yer('n4', 'Küre Dağları Milli Parkı', 'gezilecek', '37', 'Cide', tur: 'Milli park'),
      yer('n5', 'Pamukkale Travertenleri', 'gezilecek', '20', 'Pamukkale'),
      yer('n6', 'Kale Köyü Kafe', 'kafe', '20', 'Kale', tur: 'Kafe'),
    ];

    test('Türkçe harfler ve büyük/küçük harf farkı yok sayılır', () {
      expect(aramaMetni('KASTAMONU Küre'), 'kastamonu kure');
      expect(aramaMetni('İSTANBUL Iğdır'), 'istanbul igdir');
    });

    test('"kastamonu küre" önce Küre ilçesindeki yerleri getirir', () {
      final s = turkiyeAra('kastamonu küre', iller, yerler);
      expect(s.iller.single.ad, 'Kastamonu');
      expect(s.ilceler.single.ilce, 'Küre');
      expect(s.yerler.take(2).map((y) => y.id).toSet(), {'Q1', 'n2'});
      // Adında "Küre" geçen milli park da gelir, ama ilçedekilerden sonra
      expect(s.yerler.map((y) => y.id), contains('n4'));
      expect(s.yerler.map((y) => y.id), isNot(contains('n3')));
    });

    test('il adındaki bir harflik yazım hatası düzeltilir', () {
      final s = turkiyeAra('kastamınu', iller, yerler);
      expect(s.iller.single.ad, 'Kastamonu');
      expect(s.yerler.length, 4);
      expect(s.metinUyar('Kastamonu Kalesi Kastamonu'), isTrue);
    });

    test('ilçe adı sıradan kelimeyse adında geçen yerler de gelir', () {
      final s = turkiyeAra('kale', iller, yerler);
      final idler = s.yerler.map((y) => y.id).toSet();
      expect(idler, containsAll(['n6', 'n3', 'n5'])); // Kale ilçesi + adında "kale" geçenler
      expect(idler, isNot(contains('n2')));
    });

    test('il ve kategori kelimesi birlikte', () {
      final s = turkiyeAra('kastamonu lokanta', iller, yerler);
      expect(s.yerler.map((y) => y.id), ['n2']);
    });

    test('gerçek veride Kastamonu Küre boş değil', () {
      final m = jsonDecode(File('assets/iller/iller.json').readAsStringSync()) as Map<String, dynamic>;
      final il = Il(
          plaka: '37', ad: 'Kastamonu', enlem: 0, boylam: 0, wikidata: '', gorsel: '', sayi: 0,
          ilceler: [for (final x in m['37']['ilceler'] as List) x as String]);
      final l = [
        for (final d in jsonDecode(File('assets/iller/37.json').readAsStringSync()) as List) Yer.diziden(d as List, '37')
      ];
      final s = turkiyeAra('kastamonu küre', [il], l);
      expect(s.ilceler.map((e) => e.ilce), contains('Küre'));
      expect(s.yerler.where((y) => y.ilce == 'Küre'), isNotEmpty);
    });
  });

  test('yeni türler: tarihî camiler, milli parklar, mesire alanları', () {
    expect(yerSinifi({'name': 'Küre Ulu Camii', 'amenity': 'place_of_worship', 'religion': 'muslim'}), ('tarihi', 'Cami'));
    expect(yerSinifi({'name': 'Mahalle Camii', 'amenity': 'place_of_worship'}), isNull);
    expect(yerSinifi({'name': 'Küre Dağları Milli Parkı', 'boundary': 'national_park'}), ('gezilecek', 'Milli park'));
    expect(yerSinifi({'name': 'Çam Mesire Alanı', 'tourism': 'picnic_site'}), ('gezilecek', 'Mesire alanı'));
  });
}
