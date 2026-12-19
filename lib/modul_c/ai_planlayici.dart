import 'dart:math';

import '../ortak/katalog.dart';
import '../ortak/modeller.dart';
import 'butce.dart';
import 'ek_mekanlar.dart';
import 'iller.dart';
import 'mesafe_hesapla.dart';

// MODÜL C (Sümeyye Doğdu) - Akıllı gezi planlayıcı (hesaplama motoru)
//
// İnternet ve API anahtarı gerektirmeyen, kural tabanlı bir planlayıcı.
// 81 ilin herhangi biri (istenirse tek bir ilçesi) için çalışır: adaylar
// rehber kataloğu + o ilin OpenStreetMap/Wikidata yerleridir.
// Kullanıcının seçtiği il(ler), tarih, kişi sayısı, bütçe, ilgi
// alanları, ulaşım, tempo ve konaklama tercihinden günlük program çıkarır:
//   1. Aday yerleri puanlar (puan + ilgi alanı + önem [+ ücretsizlik])
//   2. Her gün için en iyi yerden başlayıp en yakın komşuları ekler
//      (coğrafi yakınlık), günlük süre sınırını aşmadan
//   3. Günün durak sırasını 2-opt ile kısaltır (gereksiz geri dönüş yok)
//   4. Öğle yemeğini ve kahve molasını o anki durağa en yakın gerçek
//      lokanta/kafeye koyar (verideki adıyla)
//   5. Her durak için "neden bu yer" açıklaması yazar
//   6. Maliyeti kategori bazında tahmin eder ve bütçeyle karşılaştırır
// Bütün tahminler katalogdaki verilere ve MaliyetVarsayimlari'na dayanır;
// uydurma bilgi üretilmez. Ekranda "tahmini" olarak gösterilir.

enum Tempo { sakin, dengeli, yogun }

enum PlanUlasim { yuruyusToplu, arac }

class PlanIstegi {
  final List<String> sehirler;
  final DateTime baslangic;
  final int gun;
  final int kisi;
  final double? butce;
  final Set<String> ilgiler;
  final PlanUlasim ulasim;
  final Tempo tempo;
  final String konaklama; // Ekonomik / Orta / Konforlu
  final bool erisilebilir;
  final bool cocuklu;
  final Set<String> haric; // kullanıcının plandan çıkardığı yerler
  final int varyasyon; // "Başka öneri" için farklı başlangıç
  final String? ilce; // tek ilde belirli bir ilçe (ör. Küre)

  const PlanIstegi({
    required this.sehirler,
    this.ilce,
    required this.baslangic,
    required this.gun,
    this.kisi = 2,
    this.butce,
    this.ilgiler = const {},
    this.ulasim = PlanUlasim.yuruyusToplu,
    this.tempo = Tempo.dengeli,
    this.konaklama = 'Orta',
    this.erisilebilir = false,
    this.cocuklu = false,
    this.haric = const {},
    this.varyasyon = 0,
  });

  PlanIstegi kopya({Set<String>? haric, int? varyasyon, String? konaklama, PlanUlasim? ulasim}) => PlanIstegi(
        sehirler: sehirler,
        ilce: ilce,
        baslangic: baslangic,
        gun: gun,
        kisi: kisi,
        butce: butce,
        ilgiler: ilgiler,
        ulasim: ulasim ?? this.ulasim,
        tempo: tempo,
        konaklama: konaklama ?? this.konaklama,
        erisilebilir: erisilebilir,
        cocuklu: cocuklu,
        haric: haric ?? this.haric,
        varyasyon: varyasyon ?? this.varyasyon,
      );

  // Bir günde gezmeye ayrılan dakika (ziyaret + yol + mola)
  int get gunlukDakika {
    final d = switch (tempo) { Tempo.sakin => 330, Tempo.dengeli => 450, Tempo.yogun => 570 };
    return cocuklu ? (d * 0.8).round() : d;
  }
}

enum OgeTuru { ziyaret, yol, mola, sehirlerArasi }

class PlanOgesi {
  final OgeTuru tur;
  final int basla; // gün başından dakika (09:30 = 570)
  final int sure; // dakika
  final Mekan? mekan;
  final String baslik;
  final String? not;
  final double km;
  final Mekan? yemek; // mola için önerilen gerçek lokanta/kafe
  final String? neden; // bu durak neden seçildi
  const PlanOgesi({
    required this.tur,
    required this.basla,
    required this.sure,
    required this.baslik,
    this.mekan,
    this.not,
    this.km = 0,
    this.yemek,
    this.neden,
  });
  int get bitis => basla + sure;
}

class PlanGunu {
  final int no; // 1'den başlar
  final DateTime tarih;
  final String sehir;
  final List<PlanOgesi> ogeler;
  const PlanGunu({required this.no, required this.tarih, required this.sehir, required this.ogeler});
  List<Mekan> get mekanlar => [
        for (final o in ogeler)
          if (o.mekan != null) o.mekan!
      ];
  int get ziyaretDakika => ogeler.where((o) => o.tur == OgeTuru.ziyaret).fold(0, (t, o) => t + o.sure);
  int get yolDakika =>
      ogeler.where((o) => o.tur == OgeTuru.yol || o.tur == OgeTuru.sehirlerArasi).fold(0, (t, o) => t + o.sure);
  double get km => ogeler.fold(0.0, (t, o) => t + o.km);
  int get bitisDakika => ogeler.isEmpty ? 570 : ogeler.last.bitis;
}

class GeziPlaniSonucu {
  final PlanIstegi istek;
  final List<PlanGunu> gunler;
  final Map<String, double> maliyet; // kategori → tahmini tutar
  final List<String> uyarilar;
  final List<String> oneriler; // bütçe aşımında tasarruf önerileri
  const GeziPlaniSonucu({
    required this.istek,
    required this.gunler,
    required this.maliyet,
    this.uyarilar = const [],
    this.oneriler = const [],
  });

  List<Mekan> get tumMekanlar => [for (final g in gunler) ...g.mekanlar];
  double get toplamMaliyet => maliyet.values.fold(0.0, (a, b) => a + b);
  double get kisiBasi => toplamMaliyet / max(istek.kisi, 1);
  double get km => gunler.fold(0.0, (t, g) => t + g.km);
  bool get butceAsiliyor => istek.butce != null && toplamMaliyet > istek.butce!;

  String get baslik {
    final s = istek.sehirler;
    final yer = s.length == 1
        ? (istek.ilce == null ? s.first : '${s.first} ${istek.ilce}')
        : '${s.take(2).join(' – ')}${s.length > 2 ? ' +${s.length - 2}' : ''}';
    return istek.gun == 1 ? "$yer'da bir gün" : "$yer'da ${istek.gun} gün";
  }
}

// "09:30" biçimi
String saatYaz(int dakika) {
  final s = (dakika ~/ 60) % 24, d = dakika % 60;
  return '${s.toString().padLeft(2, '0')}:${d.toString().padLeft(2, '0')}';
}

class AkilliPlanlayici {
  static const gunBaslangici = 9 * 60 + 30;

  // İki yer arasındaki yolculuk: süre, km ve açıklama
  static ({int dk, double km, String nasil}) yolculuk(Mekan a, Mekan b, PlanUlasim u) {
    final kus = mesafeHesapla(a.enlem, a.boylam, b.enlem, b.boylam);
    final yol = kus * 1.3;
    if (yol <= 1.5) return (dk: max(3, (yol / 4.5 * 60).round()), km: yol, nasil: 'Yürüyüş');
    if (u == PlanUlasim.arac) {
      return (dk: tahminiSureDakika(kus) + 5, km: yol, nasil: 'Araç');
    }
    if (yol > 60) return (dk: (yol / 70 * 60).round() + 30, km: yol, nasil: 'Otobüs');
    return (dk: (yol / 18 * 60).round() + 8, km: yol, nasil: 'Toplu taşıma');
  }

  // ---------------------------------------------------------------- veri

  // il adı → o ilin yerleri (81 il verisi). Planlamadan önce hazirla() doldurur.
  static final veri = <String, List<Yer>>{};

  static Future<void> hazirla(PlanIstegi i) async {
    final iller = await IlVerisi.iller();
    for (final ad in i.sehirler) {
      if (veri.containsKey(ad)) continue;
      final il = iller.where((x) => x.ad == ad).firstOrNull;
      if (il != null) veri[ad] = await IlVerisi.yerler(il.plaka);
    }
  }

  // Türlerin plana uygunluğu (ünlü ve gezmeye değer türler önde)
  static const _turAgirligi = {
    'Müze': 2.5,
    'Sanat müzesi': 2.5,
    'Saray': 3.0,
    'Kale': 2.5,
    'Ören yeri': 2.5,
    'Antik kent': 3.0,
    'Kervansaray': 2.0,
    'Medrese': 1.5,
    'Manastır': 1.5,
    'Şelale': 2.5,
    'Mağara': 2.5,
    'Kanyon': 2.5,
    'Milli park': 2.5,
    'Tabiat parkı': 2.0,
    'Göl': 1.5,
    'Plaj': 1.5,
    'Seyir noktası': 1.5,
    'Gezilecek yer': 1.5,
    'Cami': 0.5,
    'Kilise': 1.0,
    'Türbe': 0.3,
    'Anıt': 0.2,
    'Dağ': -1.0,
    'Kamp alanı': -1.5,
    'Mesire alanı': 0.0,
  };

  // Bir ilin (ve istenirse ilçenin) plan adayları: katalog + 81 il verisi
  static List<Mekan> adaylar(String sehir, PlanIstegi i) {
    final katalog =
        mekanlar.where((m) => m.sehir == sehir && (i.ilce == null || m.konumYazisi.contains(i.ilce!))).toList();
    final l = <Mekan>[...katalog];
    for (final y in veri[sehir] ?? const <Yer>[]) {
      if (y.kategori != 'muze' && y.kategori != 'tarihi' && y.kategori != 'gezilecek') continue;
      if (i.ilce != null && y.ilce != i.ilce && y.ilce != '${i.ilce} Merkez') continue;
      final unlu = y.gorsel.isNotEmpty || y.wikidata.isNotEmpty;
      // Sıradan cami, anıt, dağ ve kamp yerleri ancak bilinen (Wikidata'da kayıtlı) ise
      if (!unlu && const {'Cami', 'Anıt', 'Türbe', 'Dağ', 'Kamp alanı', 'Mesire alanı', 'Kapı'}.contains(y.tur))
        continue;
      if (y.tur == 'Dağ' && !i.ilgiler.contains('Doğa')) continue;
      // Katalogdaki yerin kopyası olmasın (300 m içinde)
      if (katalog.any((m) => mesafeHesapla(m.enlem, m.boylam, y.enlem, y.boylam) < 0.3)) continue;
      l.add(EkMekanlar.yerden(y, sehir));
    }
    return l;
  }

  static double _puan(Mekan m, PlanIstegi i, bool ucretsizOncelikli, Random r) {
    final ek = EkMekanlar.yer(m.id)?.$1;
    double p;
    if (ek == null) {
      p = m.puan * 2 + log(max(m.yorumSayisi, 10)) / ln10;
    } else {
      p = 6 + (_turAgirligi[ek.tur] ?? 0.5);
      if (ek.gorsel.isNotEmpty) p += 3;
      if (ek.wikidata.isNotEmpty) p += 1.5;
      if (ek.saatler.isNotEmpty) p += 0.4;
    }
    if (i.ilgiler.contains(m.kategori)) p += 3;
    if (ucretsizOncelikli && m.ucret == 'Ücretsiz') p += 2.5;
    if (i.erisilebilir) {
      if (m.erisim == 'Uygun') p += 1.5;
      if (m.erisim.contains('değil')) p -= 6;
    }
    if (i.cocuklu && ziyaretDakikasi(m.ziyaretSuresi) > 240) p -= 1.5;
    if (i.varyasyon > 0) p += r.nextDouble() * 2.5; // "Başka öneri": sıralamayı karıştır
    return p;
  }

  // "Tarih ilgine uygun · Wikidata'da kayıtlı · Açık: Pzt–Cum 09:00–17:00"
  static String _neden(Mekan m, PlanIstegi i, bool sikisik) {
    final ek = EkMekanlar.yer(m.id)?.$1;
    final l = <String>[
      if (i.ilgiler.contains(m.kategori)) '${m.kategori} ilgine uygun',
      if (ek == null && m.puan > 0) 'Rehberimizde ${m.puan.toStringAsFixed(1).replaceAll('.', ',')} puan',
      if (ek != null && ek.wikidata.isNotEmpty) 'Wikidata\'da kayıtlı önemli bir yer',
      if (ek != null && ek.wikidata.isEmpty) '${ek.tur} (OpenStreetMap)',
      if (sikisik && m.ucretsiz) 'bütçe dostu, ücretsiz',
      if (i.erisilebilir && m.erisim == 'Uygun') 'erişilebilir',
      if (ek != null && ek.saatler.isNotEmpty) 'Açık: ${saatleriYaz(ek.saatler)}',
    ];
    return l.join(' · ');
  }

  // Durağa en yakın gerçek lokanta/restoran (öğle) ya da kafe (kahve)
  static ({Mekan yer, double km})? yemekYeri(Mekan yakin, String sehir, PlanIstegi i, Set<String> kullanilan,
      {bool kafe = false}) {
    ({Yer y, double s, double km})? en;
    for (final y in veri[sehir] ?? const <Yer>[]) {
      if (kullanilan.contains(y.id)) continue;
      if (kafe ? y.kategori != 'kafe' : (y.kategori != 'lokanta' && y.kategori != 'restoran')) continue;
      if (!kafe && y.tur == 'Hızlı yemek') continue;
      final dLat = (y.enlem - yakin.enlem).abs();
      if (dLat > 0.03 || (y.boylam - yakin.boylam).abs() > 0.04) continue; // ~3 km kutu
      final km = mesafeHesapla(yakin.enlem, yakin.boylam, y.enlem, y.boylam);
      if (km > 2.5) continue;
      var s = km;
      if (!kafe && i.konaklama == 'Ekonomik' && y.kategori == 'lokanta') s -= 0.4;
      if (!kafe && i.konaklama == 'Konforlu' && y.kategori == 'restoran') s -= 0.4;
      if (i.ilgiler.contains('Gastronomi') && (y.mutfak.isNotEmpty || y.wikidata.isNotEmpty)) s -= 0.3;
      if (y.saatler.isNotEmpty) s -= 0.1;
      if (en == null || s < en.s) en = (y: y, s: s, km: km);
    }
    if (en == null) return null;
    return (yer: EkMekanlar.yerden(en.y, sehir), km: en.km);
  }

  // Açık uçlu rota için 2-opt: ilk durak sabit, toplam mesafe kısalana kadar
  static List<Mekan> ikiOpt(List<Mekan> l) {
    if (l.length < 3) return l;
    double d(Mekan a, Mekan b) => mesafeHesapla(a.enlem, a.boylam, b.enlem, b.boylam);
    var r = [...l];
    var iyilesti = true;
    var tur = 0;
    while (iyilesti && tur++ < 50) {
      iyilesti = false;
      for (var a = 1; a < r.length - 1; a++) {
        for (var b = a + 1; b < r.length; b++) {
          final sonraki = b + 1 < r.length ? r[b + 1] : null;
          final once = d(r[a - 1], r[a]) + (sonraki == null ? 0 : d(r[b], sonraki));
          final sonra = d(r[a - 1], r[b]) + (sonraki == null ? 0 : d(r[a], sonraki));
          if (sonra < once - 1e-6) {
            r = [...r.sublist(0, a), ...r.sublist(a, b + 1).reversed, ...r.sublist(b + 1)];
            iyilesti = true;
          }
        }
      }
    }
    return r;
  }

  static double rotaKm(List<Mekan> l) {
    var t = 0.0;
    for (var k = 1; k < l.length; k++) {
      t += mesafeHesapla(l[k - 1].enlem, l[k - 1].boylam, l[k].enlem, l[k].boylam);
    }
    return t;
  }

  // Sıralı durakları saatlere yerleştirir: yol, ziyaret, öğle (gerçek
  // lokanta), ikindi kahvesi (gerçek kafe)
  static List<PlanOgesi> _zamanla(
      List<Mekan> sira, PlanIstegi i, String sehir, List<PlanOgesi> sabah, Set<String> kullanilanYemek, bool sikisik) {
    final ogeler = <PlanOgesi>[...sabah];
    var saat = sabah.isEmpty ? gunBaslangici : sabah.last.bitis;
    final limit = gunBaslangici + i.gunlukDakika;
    var ogle = false, kahve = false;
    for (var k = 0; k < sira.length; k++) {
      if (k > 0) {
        final y = yolculuk(sira[k - 1], sira[k], i.ulasim);
        ogeler.add(
            PlanOgesi(tur: OgeTuru.yol, basla: saat, sure: y.dk, km: y.km, baslik: y.nasil, not: mesafeYazisi(y.km)));
        saat += y.dk;
      }
      final m = sira[k];
      final z = _ziyaretSuresi(m, i);
      ogeler.add(PlanOgesi(
        tur: OgeTuru.ziyaret,
        basla: saat,
        sure: z,
        mekan: m,
        baslik: m.ad,
        not: m.ucretsiz
            ? 'Ücretsiz'
            : m.ucret == 'Ücret bilgisi yok'
                ? 'Ücret bilgisi yok (bütçede ücretli sayıldı)'
                : 'Giriş ücretli (tahmini)',
        neden: _neden(m, i, sikisik),
      ));
      saat += z;
      if (!ogle && (saat >= 12 * 60 + 30 || k == sira.length - 1)) {
        final y = yemekYeri(m, sehir, i, kullanilanYemek);
        if (y != null) kullanilanYemek.add(y.yer.id);
        ogeler.add(PlanOgesi(
          tur: OgeTuru.mola,
          basla: saat,
          sure: 60,
          baslik: saat >= 12 * 60 + 30 ? 'Öğle yemeği' : 'Yemek molası',
          not: y == null ? 'Yakındaki yerel lokantalar' : '${y.yer.ad} · ${mesafeYazisi(y.km)}',
          yemek: y?.yer,
        ));
        saat += 60;
        ogle = true;
      } else if (ogle && !kahve && saat >= 15 * 60 + 30 && limit - saat > 90 && k < sira.length - 1) {
        final y = yemekYeri(m, sehir, i, kullanilanYemek, kafe: true);
        if (y != null) kullanilanYemek.add(y.yer.id);
        ogeler.add(PlanOgesi(
          tur: OgeTuru.mola,
          basla: saat,
          sure: 20,
          baslik: 'Kahve molası',
          not: y == null ? null : '${y.yer.ad} · ${mesafeYazisi(y.km)}',
          yemek: y?.yer,
        ));
        saat += 20;
        kahve = true;
      }
    }
    return ogeler;
  }

  // Bütçe ile sabit giderleri (yemek + konaklama) karşılaştırıp ücretsiz
  // yerlerin öne alınıp alınmayacağına karar verir.
  static bool _butceSikisik(PlanIstegi i) {
    if (i.butce == null) return false;
    final sabit = MaliyetVarsayimlari.yemek[i.konaklama]! * i.kisi * i.gun +
        MaliyetVarsayimlari.konaklama[i.konaklama]! * (i.kisi / 2).ceil() * max(0, i.gun - 1);
    return i.butce! - sabit < MaliyetVarsayimlari.ucretliGiris * i.kisi * i.gun * 2;
  }

  static GeziPlaniSonucu planla(PlanIstegi i) {
    final r = Random(i.varyasyon * 7919 + i.sehirler.join().hashCode);
    final sikisik = _butceSikisik(i);
    final uyarilar = <String>[];

    // Şehirleri gezi sırasına koy (ilk seçilenden en yakına doğru)
    final sehirSirasi = <String>[i.sehirler.first];
    final kalan = [...i.sehirler.skip(1)];
    while (kalan.isNotEmpty) {
      final son = _sehirMerkezi(sehirSirasi.last);
      kalan.sort((a, b) => _uzaklik(son, _sehirMerkezi(a)).compareTo(_uzaklik(son, _sehirMerkezi(b))));
      sehirSirasi.add(kalan.removeAt(0));
    }

    // Günleri şehirlere dağıt (aday sayısıyla orantılı, her şehre en az 1 gün)
    final adayHavuzu = {
      for (final s in sehirSirasi)
        s: adaylar(s, i).where((m) => !i.haric.contains(m.id)).toList()
          ..sort((a, b) => _puan(b, i, sikisik, r).compareTo(_puan(a, i, sikisik, r))),
    };
    for (final s in sehirSirasi) {
      if (adayHavuzu[s]!.isEmpty) {
        uyarilar.add(i.ilce != null
            ? '${i.ilce} ($s) için kayıtlı gezilecek yer bulunamadı; ilçe seçmeden tüm ili planlamayı dene.'
            : '$s için gezilecek yer verisi bulunamadı.');
      }
    }
    final gunDagilimi = <String, int>{for (final s in sehirSirasi) s: 1};
    var dagitilacak = i.gun - sehirSirasi.length;
    if (dagitilacak < 0) {
      uyarilar.add('${i.gun} güne ${sehirSirasi.length} şehir sığmıyor; ilk ${i.gun} şehir plana alındı.');
      for (final s in sehirSirasi.skip(i.gun)) {
        gunDagilimi.remove(s);
      }
      dagitilacak = 0;
    }
    while (dagitilacak > 0) {
      final s = gunDagilimi.keys
          .reduce((a, b) => adayHavuzu[a]!.length / gunDagilimi[a]! >= adayHavuzu[b]!.length / gunDagilimi[b]! ? a : b);
      gunDagilimi[s] = gunDagilimi[s]! + 1;
      dagitilacak--;
    }

    final gunler = <PlanGunu>[];
    final kullanilanYemek = <String>{};
    Mekan? oncekiSon; // bir önceki günün son yeri (şehirlerarası yol için)
    var gunNo = 0;
    for (final sehir in gunDagilimi.keys) {
      final havuz = [...adayHavuzu[sehir]!];
      for (var g = 0; g < gunDagilimi[sehir]!; g++) {
        gunNo++;
        final tarih = i.baslangic.add(Duration(days: gunNo - 1));
        final sabah = <PlanOgesi>[];
        var saat = gunBaslangici;
        final limit = gunBaslangici + i.gunlukDakika;

        // Şehir değiştiyse sabah şehirlerarası yolculuk
        if (oncekiSon != null && oncekiSon.sehir != sehir && havuz.isNotEmpty) {
          final y = yolculuk(oncekiSon, havuz.first, i.ulasim);
          sabah.add(PlanOgesi(
            tur: OgeTuru.sehirlerArasi,
            basla: saat,
            sure: y.dk,
            km: y.km,
            baslik: '${oncekiSon.sehir} → $sehir',
            not: '${y.nasil} · ${mesafeYazisi(y.km)}',
          ));
          saat += y.dk;
        }

        if (havuz.isEmpty) {
          if (adayHavuzu[sehir]!.isNotEmpty) {
            uyarilar.add('$gunNo. gün için $sehir\'da gezilecek yeni yer kalmadı; serbest zaman olarak bırakıldı.');
          }
          gunler.add(PlanGunu(no: gunNo, tarih: tarih, sehir: sehir, ogeler: sabah));
          continue;
        }

        // 1) Durak seçimi: en iyi yerden başla, süreye sığan en yakın iyi adaylar
        final secilen = <Mekan>[havuz.removeAt(0)];
        saat += _ziyaretSuresi(secilen.first, i);
        var molaPayi = 80; // öğle + kahve
        while (true) {
          final simdiki = secilen.last;
          Mekan? sonraki;
          int? sure;
          final yakinlar = havuz.take(10).toList()
            ..sort((a, b) => _uzaklik(_nokta(simdiki), _nokta(a)).compareTo(_uzaklik(_nokta(simdiki), _nokta(b))));
          for (final m in yakinlar) {
            final y = yolculuk(simdiki, m, i.ulasim);
            if (y.km > 120) continue; // aynı gün içinde çok uzak
            final s = y.dk + _ziyaretSuresi(m, i);
            if (saat + s + molaPayi <= limit + 20) {
              sonraki = m;
              sure = s;
              break;
            }
          }
          if (sonraki == null || sure == null) break;
          havuz.remove(sonraki);
          secilen.add(sonraki);
          saat += sure;
          if (molaPayi > 0 && saat > 15 * 60) molaPayi = 0;
        }

        // 2) Sıra: 2-opt ile en kısa yol; 3) saatlere yerleştir (gerçek yemek yerleriyle)
        var sira = ikiOpt(secilen);
        var ogeler = _zamanla(sira, i, sehir, sabah, kullanilanYemek, sikisik);
        while (sira.length > 1 && ogeler.last.bitis > limit + 40) {
          havuz.insert(0, sira.removeLast()); // sığmayan son durak sonraki güne kalsın
          ogeler = _zamanla(sira, i, sehir, sabah, kullanilanYemek, sikisik);
        }
        oncekiSon = sira.last;
        gunler.add(PlanGunu(no: gunNo, tarih: tarih, sehir: sehir, ogeler: ogeler));
      }
    }

    final maliyet = maliyetHesapla(i, gunler);
    final toplam = maliyet.values.fold(0.0, (a, b) => a + b);
    final oneriler = <String>[];
    if (i.butce != null && toplam > i.butce!) {
      final fark = toplam - i.butce!;
      uyarilar.add('Tahmini maliyet bütçeni ${tlYaz(fark)} aşıyor.');
      if (i.konaklama != 'Ekonomik' && i.gun > 1) {
        final ekonomik = maliyetHesapla(i.kopya(konaklama: 'Ekonomik'), gunler);
        final tasarruf = toplam - ekonomik.values.fold(0.0, (a, b) => a + b);
        oneriler.add('Ekonomik konaklama ve yemek seçersen yaklaşık ${tlYaz(tasarruf)} tasarruf edersin.');
      }
      if (i.ulasim == PlanUlasim.arac && (maliyet['Ulaşım'] ?? 0) > 0) {
        oneriler.add('Şehir içinde toplu taşıma kullanmak ulaşım giderini düşürebilir.');
      }
      final ucretli = gunler.expand((g) => g.mekanlar).where((m) => m.ucret != 'Ücretsiz').length;
      if (ucretli > 0) {
        oneriler.add(
            'Plandaki $ucretli ücretli yerin bir kısmını ücretsiz alternatiflerle değiştirebilirsin (durağa dokun → Değiştir).');
      }
    }
    if (i.erisilebilir) {
      final bilinmeyen = gunler.expand((g) => g.mekanlar).where((m) => m.erisim == 'Bilgi yok').length;
      if (bilinmeyen > 0) {
        uyarilar
            .add('$bilinmeyen yer için doğrulanmış erişilebilirlik bilgisi yok; gitmeden önce mekânla iletişime geç.');
      }
    }
    return GeziPlaniSonucu(istek: i, gunler: gunler, maliyet: maliyet, uyarilar: uyarilar, oneriler: oneriler);
  }

  // Plan B: bir durağın yerine, aynı şehirde plana alınmamış en yakın ve
  // en uygun alternatifleri döndürür (kullanıcı seçer, otomatik uygulanmaz).
  static List<Mekan> alternatifler(GeziPlaniSonucu plan, Mekan yerine, {bool ucretsiz = false}) {
    final kullanilan = plan.tumMekanlar.map((m) => m.id).toSet();
    final l = adaylar(yerine.sehir, plan.istek)
        .where((m) =>
            !kullanilan.contains(m.id) && !plan.istek.haric.contains(m.id) && (!ucretsiz || m.ucret == 'Ücretsiz'))
        .toList()
      ..sort((a, b) {
        double s(Mekan m) =>
            mesafeHesapla(yerine.enlem, yerine.boylam, m.enlem, m.boylam) -
            (m.puan > 0 ? m.puan * 2 : (EkMekanlar.gorsel(m.id).isNotEmpty ? 8 : 6)) -
            (m.kategori == yerine.kategori ? 3 : 0);
        return s(a).compareTo(s(b));
      });
    return l.take(4).toList();
  }

  // Bir durağı başka bir yerle değiştirip günü yeniden zamanlar
  static GeziPlaniSonucu degistir(GeziPlaniSonucu plan, Mekan eski, Mekan yeni) {
    final gunler = [
      for (final g in plan.gunler)
        g.mekanlar.contains(eski)
            ? _yenidenZamanla(g, [for (final m in g.mekanlar) m == eski ? yeni : m], plan.istek)
            : g,
    ];
    return GeziPlaniSonucu(
      istek: plan.istek,
      gunler: gunler,
      maliyet: maliyetHesapla(plan.istek, gunler),
      uyarilar: plan.uyarilar,
      oneriler: plan.oneriler,
    );
  }

  static PlanGunu _yenidenZamanla(PlanGunu g, List<Mekan> sira, PlanIstegi i) {
    final sabah = g.ogeler.where((o) => o.tur == OgeTuru.sehirlerArasi).toList();
    return PlanGunu(
        no: g.no,
        tarih: g.tarih,
        sehir: g.sehir,
        ogeler: _zamanla(sira, i, g.sehir, sabah, <String>{}, _butceSikisik(i)));
  }

  static Map<String, double> maliyetHesapla(PlanIstegi i, List<PlanGunu> gunler) {
    var ulasim = 0.0, etkinlik = 0.0;
    for (final g in gunler) {
      for (final o in g.ogeler) {
        if (o.tur == OgeTuru.ziyaret && o.mekan != null) {
          etkinlik += MaliyetVarsayimlari.girisUcreti(o.mekan!) * i.kisi;
        } else if (o.tur == OgeTuru.sehirlerArasi) {
          ulasim += i.ulasim == PlanUlasim.arac
              ? o.km * MaliyetVarsayimlari.aracKm
              : max(o.km * MaliyetVarsayimlari.otobusKm, MaliyetVarsayimlari.otobusEnAz) * i.kisi;
        } else if (o.tur == OgeTuru.yol && o.baslik != 'Yürüyüş') {
          ulasim += i.ulasim == PlanUlasim.arac
              ? o.km * MaliyetVarsayimlari.aracKm
              : (o.km > 60
                      ? max(o.km * MaliyetVarsayimlari.otobusKm, MaliyetVarsayimlari.otobusEnAz)
                      : MaliyetVarsayimlari.topluTasimaBinis) *
                  i.kisi;
        }
      }
    }
    return {
      'Ulaşım': ulasim,
      'Yemek': MaliyetVarsayimlari.yemek[i.konaklama]! * i.kisi * i.gun,
      'Konaklama': MaliyetVarsayimlari.konaklama[i.konaklama]! * (i.kisi / 2).ceil() * max(0, i.gun - 1),
      'Etkinlik': etkinlik,
      'Diğer': 0,
    };
  }

  static int _ziyaretSuresi(Mekan m, PlanIstegi i) {
    final d = ziyaretDakikasi(m.ziyaretSuresi);
    // Sakin tempoda ve çocuklu gezilerde uzun ziyaretler kısaltılmaz ama
    // "Tam gün" yerler en fazla 6 saat sayılır ki başka yerlere de vakit kalsın.
    final s = min(d, 360);
    return i.tempo == Tempo.sakin ? (s * 1.15).round() : s;
  }

  static ({double enlem, double boylam}) _nokta(Mekan m) => (enlem: m.enlem, boylam: m.boylam);

  static ({double enlem, double boylam}) _sehirMerkezi(String ad) {
    final l = mekanlar.where((m) => m.sehir == ad).toList();
    if (l.isEmpty) {
      final v = veri[ad];
      if (v == null || v.isEmpty) return (enlem: 39, boylam: 35);
      return (
        enlem: v.fold(0.0, (t, y) => t + y.enlem) / v.length,
        boylam: v.fold(0.0, (t, y) => t + y.boylam) / v.length,
      );
    }
    return (
      enlem: l.fold(0.0, (t, m) => t + m.enlem) / l.length,
      boylam: l.fold(0.0, (t, m) => t + m.boylam) / l.length,
    );
  }

  static double _uzaklik(({double enlem, double boylam}) a, ({double enlem, double boylam}) b) =>
      mesafeHesapla(a.enlem, a.boylam, b.enlem, b.boylam);
}

// Serbest metinden istek çıkarma: "500 TL ile İstanbul'da bir gün",
// "2 kişi Kapadokya'da 3 gün doğa", "yarın Kastamonu Küre arabayla çocuklu",
// "bu hafta sonu Rize sakin tempo ekonomik" gibi. 81 il ve ilçeleri tanınır
// (bir harflik yazım hatasıyla da). Anlaşılan alanlar formu doldurur;
// kullanıcı formda kontrol edip düzeltir.
typedef MetinAnlami = ({
  List<String> sehirler,
  String? ilce,
  int? gun,
  int? kisi,
  double? butce,
  Set<String> ilgiler,
  Tempo? tempo,
  PlanUlasim? ulasim,
  String? konaklama,
  bool? cocuklu,
  bool? erisilebilir,
  DateTime? baslangic,
});

MetinAnlami metniCoz(String metin, {List<Il> iller = const [], DateTime? bugun}) {
  final m = metin.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase().replaceAll('i̇', 'i');
  final duz = aramaMetni(metin); // şapkasız, noktalamasız
  final kelimeler = duz.split(' ').where((k) => k.isNotEmpty).toList();
  final gunBasi = _gunBasi(bugun ?? DateTime.now());

  final bulunan = <String>[];
  const takmaAdlar = {
    'kapadokya': 'Nevşehir',
    'goreme': 'Nevşehir',
    'safranbolu': 'Karabük',
    'fethiye': 'Muğla',
    'bodrum': 'Muğla',
    'marmaris': 'Muğla',
    'pamukkale': 'Denizli',
    'efes': 'İzmir',
    'sapanca': 'Sakarya',
    'uzungol': 'Trabzon',
    'ayder': 'Rize',
    'amasra': 'Bartın',
    'hasankeyf': 'Batman',
    'nemrut': 'Adıyaman',
    'ani': 'Kars',
    'abant': 'Bolu',
  };
  final adlar = <String, String>{
    for (final s in sehirler) aramaMetni(s.ad): s.ad,
    for (final il in iller) aramaMetni(il.ad): il.ad,
  };
  // Kelime kelime: il adı (ekli hâli de: "istanbul'da" → "istanbul da"), takma ad, yazım hatası
  final kullanilan = <int>{};
  for (var k = 0; k < kelimeler.length; k++) {
    final w = kelimeler[k];
    String? ad = adlar[w] ?? takmaAdlar[w];
    if (ad == null && w.length >= 5) {
      for (final e in adlar.entries) {
        if (birHarfFarkli(w, e.key)) {
          ad = e.value;
          break;
        }
      }
    }
    if (ad != null) {
      kullanilan.add(k);
      if (!bulunan.contains(ad)) bulunan.add(ad);
    }
  }

  // İlçe: seçilen tek ilin ilçeleri arasında
  String? ilce;
  if (bulunan.length == 1) {
    final il = iller.where((x) => x.ad == bulunan.first).firstOrNull;
    if (il != null) {
      for (var k = 0; k < kelimeler.length && ilce == null; k++) {
        if (kullanilan.contains(k)) continue;
        for (final ad in il.ilceler) {
          final n = aramaMetni(ad).replaceAll(' merkez', '');
          if (n == kelimeler[k] || (kelimeler[k].length >= 5 && birHarfFarkli(kelimeler[k], n))) {
            if (!ad.endsWith('Merkez')) ilce = ad;
            break;
          }
        }
      }
    }
  }

  int? sayi(String kelime) {
    const yazili = {'bir': 1, 'iki': 2, 'üç': 3, 'dört': 4, 'beş': 5, 'altı': 6, 'yedi': 7};
    final r = RegExp(r'(\d+|bir|iki|üç|dört|beş|altı|yedi)\s*' + kelime).firstMatch(m);
    if (r == null) return null;
    return int.tryParse(r.group(1)!) ?? yazili[r.group(1)!];
  }

  var gun = sayi('gün');
  if (gun == null && m.contains('hafta sonu')) gun = 2;
  if (gun == null && RegExp(r'\bbir hafta\b|\b1 hafta\b').hasMatch(m)) gun = 7;
  var kisi = sayi('kişi');
  if (kisi == null && RegExp(r'\b(tek başıma|yalnız|solo)\b').hasMatch(m)) kisi = 1;
  if (kisi == null && RegExp(r'\b(sevgilimle|eşimle|ikimiz)\b').hasMatch(m)) kisi = 2;
  if (kisi == null && m.contains('ailece')) kisi = 4;

  double? butce;
  final b = RegExp(r'(\d[\d\.]*)\s*(bin\s*)?(tl|₺|lira|bin)').firstMatch(m);
  if (b != null) {
    butce = double.tryParse(b.group(1)!.replaceAll('.', ''));
    if (butce != null && (b.group(2) != null || b.group(3) == 'bin')) butce *= 1000;
  }

  // Ne zaman
  DateTime? baslangic;
  const gunAdlari = {'pazartesi': 1, 'salı': 2, 'çarşamba': 3, 'perşembe': 4, 'cuma': 5, 'cumartesi': 6, 'pazar': 7};
  if (m.contains('yarın')) {
    baslangic = gunBasi.add(const Duration(days: 1));
  } else if (m.contains('bugün')) {
    baslangic = gunBasi;
  } else if (m.contains('hafta sonu')) {
    baslangic = gunBasi.add(Duration(days: (DateTime.saturday - gunBasi.weekday + 7) % 7));
  } else {
    for (final e in gunAdlari.entries) {
      if (RegExp('\\b${e.key}\\b').hasMatch(m) && !(e.key == 'pazar' && m.contains('pazartesi'))) {
        baslangic = gunBasi.add(Duration(days: (e.value - gunBasi.weekday + 7) % 7));
        break;
      }
    }
  }

  const anahtar = {
    'Doğa': ['doğa', 'yayla', 'göl', 'şelale', 'kanyon', 'yürüyüş', 'orman', 'dağ', 'mağara', 'kamp'],
    'Tarih': ['tarih', 'müze', 'antik', 'kale', 'cami', 'saray', 'ören', 'kültür'],
    'Deniz': ['deniz', 'plaj', 'koy', 'sahil', 'yüzme', 'kumsal'],
    'Şehir': ['şehir', 'çarşı', 'semt', 'alışveriş', 'gece', 'park'],
    'Gastronomi': ['yemek', 'lezzet', 'gastronomi', 'kahvaltı', 'mutfak', 'lokanta', 'kebap', 'kafe'],
  };
  final ilgiler = <String>{};
  anahtar.forEach((k, l) {
    if (l.any(m.contains)) ilgiler.add(k);
  });

  final tempo = RegExp(r'sakin|yavaş|rahat|dinlen').hasMatch(m)
      ? Tempo.sakin
      : RegExp(r'yoğun|dolu dolu|hızlı|çok yer').hasMatch(m)
          ? Tempo.yogun
          : null;
  final ulasim = RegExp(r'araba|araçla|arac ile|araç ile|otomobil|kiralık').hasMatch(m)
      ? PlanUlasim.arac
      : RegExp(r'toplu taşıma|otobüs|metro|yürüye').hasMatch(m)
          ? PlanUlasim.yuruyusToplu
          : null;
  final konaklama = RegExp(r'ucuz|ekonomik|öğrenci|az para|uygun fiyat').hasMatch(m)
      ? 'Ekonomik'
      : RegExp(r'lüks|konforlu|rahat otel|5 yıldız').hasMatch(m)
          ? 'Konforlu'
          : null;
  final cocuklu = RegExp(r'çocuk|bebek|ailece').hasMatch(m) ? true : null;
  final erisilebilir = RegExp(r'tekerlekli|engelli|erişilebilir|yaşlı').hasMatch(m) ? true : null;

  return (
    sehirler: bulunan,
    ilce: ilce,
    gun: gun,
    kisi: kisi,
    butce: butce,
    ilgiler: ilgiler,
    tempo: tempo,
    ulasim: ulasim,
    konaklama: konaklama,
    cocuklu: cocuklu,
    erisilebilir: erisilebilir,
    baslangic: baslangic,
  );
}

DateTime _gunBasi(DateTime t) => DateTime(t.year, t.month, t.day);
