import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart' show ConflictAlgorithm;

import '../ortak/veritabani.dart';

// MODÜL C (Sümeyye Doğdu) - 81 il mekân verisi
//
// Kaynak: OpenStreetMap (ODbL). Türkiye'nin OSM kopyasından 81 ilin
// müze, tarihî yer, gezilecek yer, kafe, restoran ve lokantaları
// çıkarılıp uygulamaya gömüldü (assets/iller). Böylece liste internetsiz
// ve anında açılıyor. "Güncelle" ile aynı veri OpenStreetMap'ten canlı
// çekilip telefonda saklanıyor. Fotoğraflar Wikimedia Commons'tan,
// Wikidata bağlantısı olan yerler için internetten yüklenip önbelleğe alınır.

const istemciAdi = 'CepteROTA/3.0 (egitim projesi)';

class Il {
  final String plaka;
  final String ad;
  final double enlem, boylam;
  final String wikidata;
  final String gorsel; // Commons dosya adı (boş olabilir)
  final int sayi;
  final List<String> ilceler;
  const Il({
    this.ilceler = const [],
    required this.plaka,
    required this.ad,
    required this.enlem,
    required this.boylam,
    required this.wikidata,
    required this.gorsel,
    required this.sayi,
  });
}

// Uygulamadaki kategori sırası
const yerKategorileri = <({String id, String ad})>[
  (id: 'one', ad: 'Öne çıkanlar'),
  (id: 'muze', ad: 'Müzeler'),
  (id: 'tarihi', ad: 'Tarih ve kültür'),
  (id: 'gezilecek', ad: 'Gezilecek'),
  (id: 'kafe', ad: 'Kafeler'),
  (id: 'restoran', ad: 'Restoranlar'),
  (id: 'lokanta', ad: 'Lokantalar'),
];

class Yer {
  final String id; // n123 / w456 (OSM)
  final String ad;
  final String kategori; // muze, tarihi, gezilecek, kafe, restoran, lokanta
  final String tur; // "Kale", "Kafe", "Lokanta"...
  final double enlem, boylam;
  final String ilce;
  final String saatler;
  final String telefon;
  final String web;
  final String mutfak;
  final String wikidata;
  final String gorsel; // Commons dosya adı
  final String adres;
  final String plaka;

  const Yer({
    required this.id,
    required this.ad,
    required this.kategori,
    required this.tur,
    required this.enlem,
    required this.boylam,
    required this.ilce,
    required this.saatler,
    required this.telefon,
    required this.web,
    required this.mutfak,
    required this.wikidata,
    required this.gorsel,
    required this.adres,
    required this.plaka,
  });

  factory Yer.diziden(List d, String plaka) => Yer(
        id: d[0] as String,
        ad: d[1] as String,
        kategori: d[2] as String,
        tur: d[3] as String,
        enlem: (d[4] as num).toDouble(),
        boylam: (d[5] as num).toDouble(),
        ilce: d[6] as String,
        saatler: d[7] as String,
        telefon: d[8] as String,
        web: d[9] as String,
        mutfak: d[10] as String,
        wikidata: d[11] as String,
        gorsel: (d[12] as String).replaceFirst(RegExp(r'^(File|Dosya):'), ''),
        adres: d[13] as String,
        plaka: plaka,
      );

  List<Object> dizi() =>
      [id, ad, kategori, tur, enlem, boylam, ilce, saatler, telefon, web, mutfak, wikidata, gorsel, adres];

  bool get oneCikan =>
      (kategori == 'muze' || kategori == 'tarihi' || kategori == 'gezilecek') &&
      (gorsel.isNotEmpty || wikidata.isNotEmpty);
  // Kayıt Wikidata'dan geldiyse (Q…) kaynağı Wikidata
  bool get wikidataKaydi => id.startsWith('Q');
  String get osmAdresi => wikidataKaydi
      ? 'https://www.wikidata.org/wiki/$id'
      : 'https://www.openstreetmap.org/${switch (id[0]) { 'w' => 'way', 'r' => 'relation', _ => 'node' }}/${id.substring(1)}';
}

// Commons küçük resim adresi. Wikimedia standart genişlikleri kullanılır.
String commonsAdresi(String dosya, {int genislik = 960}) =>
    'https://commons.wikimedia.org/wiki/Special:FilePath/${Uri.encodeComponent(dosya.replaceAll(' ', '_'))}?width=$genislik';

class IlVerisi {
  static List<Il>? _iller;
  static final _yerler = <String, List<Yer>>{};
  static final _guncelleme = <String, DateTime>{};

  static Future<List<Il>> iller() async {
    if (_iller != null) return _iller!;
    final m = jsonDecode(await rootBundle.loadString('assets/iller/iller.json')) as Map<String, dynamic>;
    final l = [
      for (final e in m.entries)
        Il(
          plaka: e.key,
          ad: e.value['ad'] as String,
          enlem: (e.value['enlem'] as num).toDouble(),
          boylam: (e.value['boylam'] as num).toDouble(),
          wikidata: e.value['wikidata'] as String? ?? '',
          gorsel: e.value['gorsel'] as String? ?? '',
          sayi: e.value['sayi'] as int,
          ilceler: [for (final x in (e.value['ilceler'] as List? ?? const [])) x as String],
        ),
    ]..sort((a, b) => a.plaka.compareTo(b.plaka));
    return _iller = l;
  }

  // Önce telefonda saklanan canlı veri, yoksa uygulamadaki kopya
  static Future<List<Yer>> yerler(String plaka) async {
    final h = _yerler[plaka];
    if (h != null) return h;
    List raw;
    final kayit = await _onbellektenOku(plaka);
    if (kayit != null) {
      raw = kayit.$1;
      _guncelleme[plaka] = kayit.$2;
    } else {
      raw = jsonDecode(await rootBundle.loadString('assets/iller/$plaka.json')) as List;
    }
    final l = [for (final d in raw) Yer.diziden(d as List, plaka)];
    return _yerler[plaka] = l;
  }

  static DateTime? sonGuncelleme(String plaka) => _guncelleme[plaka];

  // 81 ilin tüm yerleri (Keşfedilecek Yerler araması için). JSON çözme
  // ayrı bir iş parçacığında yapılır; arayüz takılmaz.
  static List<Yer>? _tum;
  static List<String>? _tumMetin;
  static Future<void>? _tumYukleniyor;
  static List<Yer>? get tumYerlerHazir => _tum;

  static Future<List<Yer>> tumYerler() async {
    if (_tum != null) return _tum!;
    await (_tumYukleniyor ??= _tumunuYukle());
    return _tum!;
  }

  static Future<void> _tumunuYukle() async {
    final iller = await IlVerisi.iller();
    var canli = <String>{};
    try {
      final s = await Veritabani.db.query('canli_onbellek', columns: ['anahtar'], where: "anahtar LIKE 'il_%'");
      canli = {for (final r in s) (r['anahtar'] as String).substring(3)};
    } catch (_) {}
    final hazir = <String, List<Yer>>{};
    final ham = <String, String>{};
    for (final il in iller) {
      final h = _yerler[il.plaka];
      if (h != null) {
        hazir[il.plaka] = h;
      } else if (canli.contains(il.plaka)) {
        hazir[il.plaka] = await yerler(il.plaka);
      } else {
        ham[il.plaka] = await rootBundle.loadString('assets/iller/${il.plaka}.json');
      }
    }
    final cozulen = await Isolate.run(() => {
          for (final e in ham.entries) e.key: [for (final d in jsonDecode(e.value) as List) Yer.diziden(d as List, e.key)]
        });
    for (final e in cozulen.entries) {
      _yerler.putIfAbsent(e.key, () => e.value);
    }
    final tum = <Yer>[for (final il in iller) ...?(hazir[il.plaka] ?? _yerler[il.plaka])];
    _tumMetin = [for (final y in tum) aramaMetni('${y.ad} ${y.tur} ${y.mutfak}')];
    _tum = tum;
  }

  static Future<(List, DateTime)?> _onbellektenOku(String plaka) async {
    try {
      final s = await Veritabani.db.query('canli_onbellek', where: 'anahtar = ?', whereArgs: ['il_$plaka']);
      if (s.isEmpty) return null;
      final eski = await rootBundle.loadString('assets/iller/$plaka.json');
      final canli = jsonDecode(s.first['veri'] as String) as List;
      // Canlı veride fotoğraf bilgisi yok; uygulamadaki kopyadan taşı
      final gorseller = {for (final d in jsonDecode(eski) as List) d[0]: d[12]};
      for (final d in canli) {
        if ((d[12] as String).isEmpty) d[12] = gorseller[d[0]] ?? '';
      }
      return (canli, DateTime.parse(s.first['zaman'] as String));
    } catch (_) {
      return null;
    }
  }

  // OpenStreetMap'ten (Overpass) ilin güncel verisini çeker.
  // Sunucular yoğunsa sırayla diğer sunucular denenir.
  static Future<int> guncelle(String plaka) async {
    final sorgu = '[out:json][timeout:120];'
        'area["ISO3166-2"="TR-$plaka"]["admin_level"="4"]->.a;('
        'nwr(area.a)["tourism"~"^(museum|attraction|viewpoint|theme_park|zoo|aquarium)\$"]["name"];'
        'nwr(area.a)["historic"]["name"];'
        'nwr(area.a)["natural"~"^(beach|waterfall|cave_entrance|hot_spring)\$"]["name"];'
        'nwr(area.a)["leisure"="nature_reserve"]["name"];'
        'nwr(area.a)["amenity"~"^(cafe|restaurant|fast_food)\$"]["name"];'
        'nwr(area.a)["shop"~"^(pastry|confectionery)\$"]["name"];'
        'nwr(area.a)["tourism"~"^(picnic_site|camp_site)\$"]["name"];'
        'nwr(area.a)["boundary"~"^(national_park|protected_area)\$"]["name"];'
        'nwr(area.a)["amenity"="place_of_worship"]["name"]["wikidata"];'
        'nwr(area.a)["amenity"="place_of_worship"]["name"~"[Uu]lu [Cc]ami|[Kk]ülliye|[Tt]arihi"];'
        'nwr(area.a)["natural"~"^(water|peak|volcano)\$"]["name"]["wikidata"];'
        'nwr(area.a)["leisure"="park"]["name"]["wikidata"];'
        ');out center tags;';
    const sunucular = [
      'https://overpass-api.de/api/interpreter',
      'https://overpass.kumi.systems/api/interpreter',
      'https://maps.mail.ru/osm/tools/overpass/api/interpreter',
    ];
    Object? sonHata;
    for (final s in sunucular) {
      try {
        final r = await http.post(Uri.parse(s),
            headers: {'User-Agent': istemciAdi}, body: {'data': sorgu}).timeout(const Duration(seconds: 150));
        if (r.statusCode != 200) {
          sonHata = 'HTTP ${r.statusCode}';
          continue;
        }
        final d = jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
        final eski = {for (final y in await yerler(plaka)) y.id: y};
        final liste = <List<Object>>[];
        for (final e in d['elements'] as List) {
          final t = Map<String, String>.from(e['tags'] as Map);
          final sinif = yerSinifi(t);
          if (sinif == null) continue;
          final lat = (e['lat'] ?? e['center']?['lat']) as num?;
          final lon = (e['lon'] ?? e['center']?['lon']) as num?;
          if (lat == null || lon == null) continue;
          final id = '${switch (e['type']) { 'node' => 'n', 'relation' => 'r', _ => 'w' }}${e['id']}';
          final ad = (t['name:tr'] ?? t['name'])!.trim();
          final o = eski[id];
          liste.add([
            id,
            ad,
            sinif.$1,
            sinif.$2,
            lat.toDouble(),
            lon.toDouble(),
            o?.ilce ?? '',
            t['opening_hours'] ?? '',
            t['phone'] ?? t['contact:phone'] ?? '',
            t['website'] ?? t['contact:website'] ?? '',
            t['cuisine'] ?? '',
            t['wikidata'] ?? '',
            (t['wikimedia_commons'] ?? '').startsWith('File:') ? t['wikimedia_commons']! : (o?.gorsel ?? ''),
            '${t['addr:street'] ?? ''} ${t['addr:housenumber'] ?? ''}'.trim(),
          ]);
        }
        if (liste.isEmpty) {
          sonHata = 'boş yanıt';
          continue;
        }
        // Wikidata'dan eklenen kayıtlar OpenStreetMap'te yok; korunur
        final osmWikidata = {for (final d in liste) d[11]};
        for (final y in eski.values) {
          if (y.wikidataKaydi && !osmWikidata.contains(y.id)) liste.add(y.dizi());
        }
        final simdi = DateTime.now();
        await Veritabani.db.insert(
          'canli_onbellek',
          {'anahtar': 'il_$plaka', 'veri': jsonEncode(liste), 'zaman': simdi.toIso8601String()},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
        _yerler[plaka] = [for (final d in liste) Yer.diziden(d, plaka)];
        _guncelleme[plaka] = simdi;
        return liste.length;
      } catch (e) {
        sonHata = e;
      }
    }
    throw Exception('OpenStreetMap sunucularına ulaşılamadı ($sonHata)');
  }
}

// Uygulamadaki veriyi hazırlayan betikteki sınıflandırmanın aynısı
final _lokantaAdi = RegExp(
    r'lokanta|esnaf|ev yemek|kebap|kebab|pide|köfte|kofte|çorba|corba|ocakbaşı|ocakbasi|döner|doner|tantuni|lahmacun|mantı|manti|kokoreç|iskender|çiğ ?köfte',
    caseSensitive: false);
const _lokantaMutfak = {
  'turkish',
  'kebab',
  'regional',
  'local',
  'pide',
  'kofte',
  'soup',
  'doner',
  'lahmacun',
  'turkish_cuisine'
};
const _tarihi = {
  'castle': 'Kale',
  'fort': 'Kale',
  'castle_wall': 'Sur',
  'city_walls': 'Sur',
  'citywalls': 'Sur',
  'city_gate': 'Kapı',
  'archaeological_site': 'Ören yeri',
  'ruins': 'Kalıntı',
  'monument': 'Anıt',
  'tomb': 'Türbe',
  'mausoleum': 'Türbe',
  'aqueduct': 'Su kemeri',
  'caravanserai': 'Kervansaray',
  'church': 'Tarihî kilise',
  'mosque': 'Tarihî cami',
  'palace': 'Saray',
  'monastery': 'Manastır',
  'bath': 'Tarihî hamam',
  'madrasa': 'Medrese',
  'synagogue': 'Tarihî sinagog',
  'bridge': 'Tarihî köprü',
  'building': 'Tarihî yapı',
  'manor': 'Konak',
  'tower': 'Kule',
};
const _gezi = {
  'attraction': 'Gezilecek yer',
  'viewpoint': 'Seyir noktası',
  'theme_park': 'Tema parkı',
  'zoo': 'Hayvanat bahçesi',
  'aquarium': 'Akvaryum',
};
const _doga = {'beach': 'Plaj', 'waterfall': 'Şelale', 'cave_entrance': 'Mağara', 'hot_spring': 'Kaplıca'};

final _ulu = RegExp(r'ulu ?cami|külliye|kulliye|tarihi', caseSensitive: false);

(String, String)? yerSinifi(Map<String, String> t) {
  final ad = t['name:tr'] ?? t['name'];
  if (ad == null || ad.trim().isEmpty) return null;
  if (t['tourism'] == 'museum') return ('muze', 'Müze');
  final h = t['historic'];
  if (h != null && _tarihi.containsKey(h)) {
    if ((h == 'building' || h == 'tower' || h == 'bridge') && t['wikidata'] == null && t['tourism'] == null)
      return null;
    return ('tarihi', _tarihi[h]!);
  }
  if (_gezi.containsKey(t['tourism'])) return ('gezilecek', _gezi[t['tourism']]!);
  if (_doga.containsKey(t['natural'])) return ('gezilecek', _doga[t['natural']]!);
  if (t['leisure'] == 'nature_reserve') return ('gezilecek', 'Tabiat parkı');
  final b = t['boundary'];
  if (b == 'national_park' || (b == 'protected_area' && t['wikidata'] != null)) {
    return ('gezilecek', b == 'national_park' || ad.toLowerCase().contains('milli park') ? 'Milli park' : 'Koruma alanı');
  }
  if (t['tourism'] == 'picnic_site') return ('gezilecek', 'Mesire alanı');
  if (t['tourism'] == 'camp_site') return ('gezilecek', 'Kamp alanı');
  if (t['wikidata'] != null) {
    if (t['natural'] == 'water') return ('gezilecek', 'Göl');
    if (t['leisure'] == 'park') return ('gezilecek', 'Park');
    if (t['natural'] == 'peak' || t['natural'] == 'volcano') return ('gezilecek', 'Dağ');
  }
  final a = t['amenity'];
  if (a == 'place_of_worship' && (t['wikidata'] != null || t['heritage'] != null || _ulu.hasMatch(ad))) {
    final din = t['religion'];
    return ('tarihi', din == 'christian' ? 'Kilise' : din == 'jewish' ? 'Sinagog' : 'Cami');
  }
  if (a == 'cafe') return ('kafe', 'Kafe');
  if (t['shop'] == 'pastry') return ('kafe', 'Pastane');
  if (t['shop'] == 'confectionery') return ('kafe', 'Şekerci');
  if (a == 'restaurant' || a == 'fast_food') {
    final mutfak = (t['cuisine'] ?? '').toLowerCase().split(RegExp(r'[;,]\s*')).toSet();
    if (_lokantaAdi.hasMatch(ad) || mutfak.intersection(_lokantaMutfak).isNotEmpty) {
      return ('lokanta', a == 'restaurant' ? 'Lokanta' : 'Kebap / döner');
    }
    return ('restoran', a == 'restaurant' ? 'Restoran' : 'Hızlı yemek');
  }
  return null;
}

// "Mo-Fr 09:00-18:00; Sa 10:00-14:00" → "Pzt–Cum 09:00–18:00 · Cmt 10:00–14:00"
String saatleriYaz(String s) {
  if (s.trim() == '24/7') return 'Her gün 24 saat açık';
  const gunler = {
    'Mo': 'Pzt',
    'Tu': 'Sal',
    'We': 'Çar',
    'Th': 'Per',
    'Fr': 'Cum',
    'Sa': 'Cmt',
    'Su': 'Paz',
    'PH': 'Resmî tatil'
  };
  var t = s;
  gunler.forEach((k, v) => t = t.replaceAll(RegExp('\\b$k\\b'), v));
  return t
      .replaceAll(RegExp(r'\boff\b'), 'kapalı')
      .replaceAll(RegExp(r'\bclosed\b'), 'kapalı')
      .replaceAll('-', '–')
      .replaceAll(';', ' ·')
      .replaceAll(',', ', ');
}

const _mutfaklar = {
  'turkish': 'Türk mutfağı',
  'kebab': 'Kebap',
  'pizza': 'Pizza',
  'burger': 'Burger',
  'coffee_shop': 'Kahve',
  'seafood': 'Deniz ürünleri',
  'fish': 'Balık',
  'regional': 'Yöresel',
  'local': 'Yöresel',
  'pide': 'Pide',
  'doner': 'Döner',
  'chicken': 'Tavuk',
  'italian': 'İtalyan',
  'chinese': 'Çin',
  'japanese': 'Japon',
  'sushi': 'Suşi',
  'steak_house': 'Et / steakhouse',
  'breakfast': 'Kahvaltı',
  'cake': 'Pasta',
  'dessert': 'Tatlı',
  'ice_cream': 'Dondurma',
  'sandwich': 'Sandviç',
  'meat': 'Et',
  'kofte': 'Köfte',
  'soup': 'Çorba',
  'lahmacun': 'Lahmacun',
  'international': 'Dünya mutfağı',
  'vegetarian': 'Vejetaryen',
  'vegan': 'Vegan',
  'mexican': 'Meksika',
  'indian': 'Hint',
  'french': 'Fransız',
  'asian': 'Asya',
  'tea': 'Çay',
  'bagel': 'Simit',
  'simit': 'Simit',
  'bakery': 'Fırın',
  'friture': 'Kızartma',
  'grill': 'Izgara',
  'mediterranean': 'Akdeniz',
  'greek': 'Yunan',
  'arab': 'Arap',
  'syrian': 'Suriye',
  'georgian': 'Gürcü',
};

String mutfakYaz(String s) => s
    .split(RegExp(r'[;,]\s*'))
    .where((x) => x.isNotEmpty)
    .map((x) => _mutfaklar[x.toLowerCase()] ?? (x[0].toUpperCase() + x.substring(1).replaceAll('_', ' ')))
    .join(', ');


// ---------------------------------------------------------------- Türkiye geneli arama

// Türkçe büyük/küçük harf ve şapkalı/noktalı harf farkını yok sayar:
// "KASTAMONU Küre" → "kastamonu kure"
String aramaMetni(String s) {
  var x = s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
  const a = 'çğıöşüâîû', b = 'cgiosuaiu';
  for (var i = 0; i < a.length; i++) {
    x = x.replaceAll(a[i], b[i]);
  }
  return x.replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(r' +'), ' ').trim();
}

// En fazla bir harf farkı (eksik, fazla ya da yanlış harf)
bool birHarfFarkli(String a, String b) {
  if (a == b) return true;
  if ((a.length - b.length).abs() > 1) return false;
  var i = 0, j = 0, fark = 0;
  while (i < a.length && j < b.length) {
    if (a[i] == b[j]) {
      i++;
      j++;
      continue;
    }
    if (++fark > 1) return false;
    if (a.length > b.length) {
      i++;
    } else if (b.length > a.length) {
      j++;
    } else {
      i++;
      j++;
    }
  }
  return fark + (a.length - i) + (b.length - j) <= 1;
}

typedef IlceEslesmesi = ({Il il, String ilce});

class TurkiyeAramaSonucu {
  final List<Il> iller; // aramada adı geçen iller
  final List<IlceEslesmesi> ilceler; // aramada adı geçen ilçeler
  // Her arama kelimesi için kabul edilen yazımlar (kastamınu → kastaminu, kastamonu)
  final List<List<String>> kelimeler;
  final List<Yer> yerler;
  const TurkiyeAramaSonucu(this.iller, this.ilceler, this.kelimeler, this.yerler);
  static const bos = TurkiyeAramaSonucu([], [], [], []);

  bool metinUyar(String metin) {
    final m = aramaMetni(metin);
    return kelimeler.every((k) => k.any(m.contains));
  }
}

const _kategoriSirasi = {'muze': 0, 'tarihi': 1, 'gezilecek': 2, 'lokanta': 3, 'restoran': 4, 'kafe': 5};

// "kastamonu küre lokanta" → il: Kastamonu, ilçe: Küre, kalan kelime: lokanta.
// İl/ilçe adlarında bir harflik yazım hatası tolere edilir (kastamınu → Kastamonu).
// İlçe adı aynı zamanda sıradan bir kelime olabilir ("kale"), bu yüzden
// ilçe kelimesi: o ilçedeki yerler VEYA adında o kelime geçen yerler.
TurkiyeAramaSonucu turkiyeAra(String sorgu, List<Il> iller, List<Yer> yerler, [List<String>? metinler]) {
  final kelimeler = aramaMetni(sorgu).split(' ').where((k) => k.isNotEmpty).toList();
  if (kelimeler.isEmpty) return TurkiyeAramaSonucu.bos;
  bool benzer(String kelime, String ad) => kelime == ad || (kelime.length >= 5 && birHarfFarkli(kelime, ad));

  final eslesenIl = <Il>[];
  final yazimlar = <List<String>>[];
  final ilceAdaylari = <String>[];
  for (final k in kelimeler) {
    final il = iller.where((i) => benzer(k, aramaMetni(i.ad))).firstOrNull;
    if (il != null) {
      if (!eslesenIl.contains(il)) eslesenIl.add(il);
      yazimlar.add({k, aramaMetni(il.ad)}.toList());
    } else {
      ilceAdaylari.add(k);
    }
  }
  final ilceHavuzu = eslesenIl.isEmpty ? iller : eslesenIl;
  final ilceler = <IlceEslesmesi>[];
  // kelime → (o kelimeye uyan "plaka|ilçe" kümesi, metin yazımları)
  final kosullar = <(Set<String>, List<String>)>[];
  for (final k in ilceAdaylari) {
    final bulunan = <IlceEslesmesi>[
      for (final il in ilceHavuzu)
        for (final ad in il.ilceler)
          if (benzer(k, aramaMetni(ad)) || aramaMetni(ad) == '$k merkez') (il: il, ilce: ad),
    ];
    ilceler.addAll(bulunan);
    final y = {k, for (final b in bulunan) aramaMetni(b.ilce).replaceAll(' merkez', '')}.toList();
    yazimlar.add(y);
    kosullar.add(({for (final b in bulunan) '${b.il.plaka}|${b.ilce}'}, y));
  }

  final plakalar = {for (final i in eslesenIl) i.plaka};
  final ilceIcinde = <Yer>[];
  final digerleri = <Yer>[];
  for (var i = 0; i < yerler.length; i++) {
    final y = yerler[i];
    if (plakalar.isNotEmpty && !plakalar.contains(y.plaka)) continue;
    var hepsiIlcede = kosullar.isNotEmpty;
    var uydu = true;
    String? m;
    for (final (ilceKumesi, yazim) in kosullar) {
      if (ilceKumesi.contains('${y.plaka}|${y.ilce}')) continue;
      hepsiIlcede = false;
      m ??= metinler?[i] ?? aramaMetni('${y.ad} ${y.tur} ${y.mutfak}');
      if (!yazim.any(m.contains)) {
        uydu = false;
        break;
      }
    }
    if (!uydu) continue;
    (hepsiIlcede ? ilceIcinde : digerleri).add(y);
  }
  int sirala(Yer a, Yer b) {
    final f = (b.gorsel.isNotEmpty ? 1 : 0).compareTo(a.gorsel.isNotEmpty ? 1 : 0);
    if (f != 0) return f;
    return (_kategoriSirasi[a.kategori] ?? 9).compareTo(_kategoriSirasi[b.kategori] ?? 9);
  }

  ilceIcinde.sort(sirala);
  digerleri.sort(sirala);
  return TurkiyeAramaSonucu(eslesenIl, ilceler, yazimlar, [...ilceIcinde, ...digerleri]);
}

// Arama ekranı için kolaylık: tüm yerler yüklendiyse hazır metinlerle arar
TurkiyeAramaSonucu turkiyedeAra(String sorgu, List<Il> iller) {
  final t = IlVerisi._tum;
  if (t == null) return TurkiyeAramaSonucu.bos;
  return turkiyeAra(sorgu, iller, t, IlVerisi._tumMetin);
}
