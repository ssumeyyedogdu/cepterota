// Tasarım dosyasıyla karşılaştırmak için ekran görüntüleri üretir (393x852, iPhone 15 Pro).
// Çalıştırma: flutter test screenshot_tool/ekranlar_test.dart --update-goldens
import 'dart:io';

import 'package:cepterota/modul_a/dogrulama_ekrani.dart';
import 'package:cepterota/modul_a/giris_ekrani.dart';
import 'package:cepterota/modul_a/kayit_ekrani.dart';
import 'package:cepterota/modul_a/kullanici_deposu.dart';
import 'package:cepterota/modul_a/oturum_durumu.dart';
import 'package:cepterota/modul_b/mekanlar_ekrani.dart';
import 'package:cepterota/modul_b/yorum_ekle_ekrani.dart';
import 'package:cepterota/modul_c/favoriler_ekrani.dart';
import 'package:cepterota/modul_c/rota_ekrani.dart';
import 'package:cepterota/modul_c/ai_planlayici.dart';
import 'package:cepterota/modul_c/plan_sonuc_ekrani.dart';
import 'package:cepterota/modul_c/sesli_rehber.dart';
import 'package:cepterota/modul_c/butce.dart';
import 'package:cepterota/modul_c/butce_ekrani.dart';
import 'package:cepterota/modul_c/il_ekranlari.dart';
import 'package:cepterota/modul_c/iller.dart';
import 'package:cepterota/modul_a/yeni_gezi_ekrani.dart';
import 'package:cepterota/modul_b/gezi_durumu.dart';
import 'package:cepterota/modul_b/gezi_detay_ekrani.dart';
import 'package:cepterota/modul_b/mekan_detay_ekrani.dart';
import 'package:cepterota/modul_c/favori_durumu.dart';
import 'package:cepterota/modul_c/konum_durumu.dart';
import 'package:cepterota/modul_c/yakinimda_ekrani.dart';
import 'package:cepterota/ortak/acilis_ekrani.dart';
import 'package:cepterota/ortak/ana_iskelet.dart';
import 'package:cepterota/ortak/katalog.dart';
import 'package:cepterota/ortak/modeller.dart';
import 'package:cepterota/ortak/tema.dart';
import 'package:cepterota/ortak/tasarim.dart';
import 'package:cepterota/ortak/veritabani.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<void> _font(String aile, List<String> dosyalar) async {
  final l = FontLoader(aile);
  for (final d in dosyalar) {
    l.addFont(Future.value(ByteData.view(File(d).readAsBytesSync().buffer)));
  }
  await l.load();
}

void main() {
  testWidgets('ekranlar', (tester) async {
    final kok = Platform.environment['FLUTTER_ROOT']!;
    // fotoğraf önbelleği için geçici klasör (testte eklenti yok)
    final gecici = Directory.systemTemp.createTempSync('cepterota');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/path_provider'), (_) async => gecici.path);
    late OturumDurumu oturum;
    late GeziDurumu geziler;
    late FavoriDurumu favoriler;
    await tester.runAsync(() async {
      await _font('Manrope', ['assets/fonts/Manrope.ttf']);
      await _font('MaterialIcons', ['$kok/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf']);
      await initializeDateFormatting('tr');
      SharedPreferences.setMockInitialValues({});
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      await Veritabani.ac(dosyaYolu: inMemoryDatabasePath);
      await KullaniciDeposu.demoHesabiniHazirla();
      oturum = OturumDurumu();
      geziler = GeziDurumu();
      favoriler = FavoriDurumu();
      await oturum.yukle();
      await oturum.girisYap(demoEposta, demoSifre);
      await geziler.kullaniciDegisti(oturum.kullanici!.id);
      await favoriler.kullaniciDegisti(oturum.kullanici!.id);
    });

    debugDisableShadows = false;
    const dpr = 2.0;
    tester.view.physicalSize = const Size(393 * dpr, 852 * dpr);
    tester.view.devicePixelRatio = dpr;
    tester.view.padding = const FakeViewPadding(top: 54 * dpr, bottom: 34 * dpr);
    tester.view.viewPadding = const FakeViewPadding(top: 54 * dpr, bottom: 34 * dpr);
    addTearDown(tester.view.reset);
    final gezgin = GlobalKey<NavigatorState>();
    final konum = KonumDurumu();
    var koyu = false;

    Widget uygulama(Widget ev) => MultiProvider(
          providers: [
            ChangeNotifierProvider.value(value: oturum),
            ChangeNotifierProvider.value(value: geziler),
            ChangeNotifierProvider.value(value: favoriler),
            ChangeNotifierProvider.value(value: konum),
          ],
          child: MaterialApp(
            key: ValueKey(koyu),
            navigatorKey: gezgin,
            debugShowCheckedModeBanner: false,
            theme: temaOlustur(koyu ? Brightness.dark : Brightness.light),
            locale: const Locale('tr', 'TR'),
            supportedLocales: const [Locale('tr', 'TR')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            home: ev,
          ),
        );

    Future<void> gorselleriYukle() async {
      final c = tester.element(find.byType(Navigator).first);
      await tester.runAsync(() async {
        for (final f in Directory('assets/gorseller').listSync().whereType<File>()) {
          if (f.path.endsWith('.jpg')) await precacheImage(AssetImage(f.path), c);
        }
      });
    }

    Future<void> foto(String ad) async {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 400)));
      for (var i = 0; i < 14; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await expectLater(find.byType(MaterialApp), matchesGoldenFile('cikti/$ad.png'));
    }

    final olcumler = <String, List<String>>{
      '03': ['Merhaba, Sümeyye', 'Nereye gitmek istiyorsun?', 'HAFTANIN ROTASI', 'Doğa', 'Hafta Sonu İçin', 'Popüler Rotalar'],
      '04': ['Keşfedilecek Yerler', 'İl, ilçe veya mekân ara', 'En Popüler', 'Önerilen', 'TARİH · MEYDAN'],
      '05': ['Göreme Milli Parkı', 'Hakkında', 'Galeri', 'Konum', 'Yol Tarifi Al'],
      '06': ['Yeni bir gezi ', 'Gezi adı', 'Başlangıç', 'Destinasyonlar ', 'Toplam mesafe', 'İzmir Saat Kulesi', 'Destinasyon ekle', 'Geziyi Kaydet'],
      '06b': ['Tarihler', 'Haritan henüz boş', 'İlk durağını ekle', 'FAVORİLERİNDEN EKLE'],
      '07': ['Tarihi Yarımada yürüyüşü', 'Yürüyüş', 'Sultanahmet Meydanı', 'Rotayı Başlat'],
      '08': ['Gezilerim', 'Yaklaşan', 'Kapadokya Kaçamağı', "Antalya'da Uzun Hafta Sonu", 'Kaydedilen planlar', 'Tamamlananlar'],
      '09': ['Favorilerim', 'Favorilerinde ara', 'Tümü', 'Göreme Milli Parkı'],
      '10': ['Balat Sokakları', 'Bu mekânı nasıl ', 'Deneyimin, bir sonraki gezgine yol gösterecek.', 'Fotoğraf için ideal', 'Deneyimini anlat', 'Değerlendirmeyi Gönder'],
    };
    Future<void> ekran(String ad, Widget w) async {
      await tester.pumpWidget(uygulama(KeyedSubtree(key: ValueKey(ad), child: w)));
      await gorselleriYukle();
      await foto(ad);
      for (final e in find.byType(AltEylemCubugu).evaluate()) {
        final r = tester.getRect(find.byWidget(e.widget));
        debugPrint('OLC $ad BAR $r');
      }
      for (final t in olcumler[ad] ?? const <String>[]) {
        final f = find.textContaining(t, findRichText: true);
        if (f.evaluate().isEmpty) {
          debugPrint('OLC $ad "$t" YOK');
        } else {
          final r = tester.getRect(f.first);
          debugPrint('OLC $ad "$t" x=${r.left.toStringAsFixed(1)} y=${r.top.toStringAsFixed(1)} h=${r.height.toStringAsFixed(1)} w=${r.width.toStringAsFixed(1)}');
        }
      }
    }

    // Ekranların sahte zamanda başlattığı veritabanı işlerinin bitmesini bekle,
    // sonra işi gerçek zamanda çalıştır (yoksa veritabanı kilidinde takılır)
    Future<void> bekle(Future<void> Function() is_) async {
      for (var i = 0; i < 60; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await tester.runAsync(is_);
    }

    GeziPlani gezi(String baslik) => geziler.geziler.firstWhere((g) => g.baslik == baslik);

    await ekran('01', const GirisEkrani());
    await ekran('02', const KullaniciGirisiEkrani());
    await ekran('02b', const KayitEkrani());
    await ekran(
        '02c',
        const DogrulamaEkrani(
            yeniKayit: true,
            bilgi: DogrulamaGerekli(ad: 'Ayşe Kaya', eposta: 'ayse.kaya@gmail.com', sifre: 'x', gonderildi: true)));
    AnaIskelet.seciliSekme.value = 0;
    await ekran('03', const AnaIskelet());
    await ekran('04', const MekanlarEkrani());
    await ekran('05', MekanDetayEkrani(mekan: mekanBul('goreme')!));
    await tester.runAsync(() async {
      final t = await SharedPreferences.getInstance();
      await t.setString('gezi_taslagi',
          '{"baslik":"Ege\'de 3 Gün","duraklar":["saat_kulesi","efes","pamukkale"],"baslangic":"2027-04-16T00:00:00.000","bitis":"2027-04-18T00:00:00.000"}');
    });
    await ekran('06', const YeniGeziEkrani());
    await tester.runAsync(() async => (await SharedPreferences.getInstance()).remove('gezi_taslagi'));
    await ekran('06b', const YeniGeziEkrani());
    await ekran('07', RotaEkrani.gezi(gezi('Tarihi Yarımada yürüyüşü')));
    await ekran('08', const _Sekme(3));
    await ekran('09', const FavorilerEkrani());
    await ekran('10', YorumEkleEkrani(mekan: mekanBul('balat')!));
    await ekran('11', const _Sekme(2));
    final istek = PlanIstegi(
      sehirler: const ['İstanbul'],
      baslangic: DateTime(2027, 4, 17),
      gun: 2,
      kisi: 2,
      butce: 9000,
      ilgiler: const {'Tarih'},
      ulasim: PlanUlasim.yuruyusToplu,
      tempo: Tempo.dengeli,
      konaklama: 'Orta',
      erisilebilir: false,
      cocuklu: false,
    );
    await bekle(() => AkilliPlanlayici.hazirla(istek));
    await ekran('12', PlanSonucEkrani(istek: istek, hemen: true));
    // "Düşünüyor" ekranı (en az 2,6 sn görünür)
    await tester.pumpWidget(uygulama(KeyedSubtree(key: const ValueKey('12d'), child: PlanSonucEkrani(istek: istek))));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await expectLater(find.byType(MaterialApp), matchesGoldenFile('cikti/12d.png'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(seconds: 3)));
    await tester.pump(const Duration(seconds: 3));
    final kastamonu = PlanIstegi(
      sehirler: const ['Kastamonu'],
      baslangic: DateTime(2027, 4, 17),
      gun: 1,
      kisi: 2,
      butce: 4000,
      ilgiler: const {'Tarih', 'Doğa'},
      ulasim: PlanUlasim.arac,
      tempo: Tempo.dengeli,
      konaklama: 'Orta',
      erisilebilir: false,
      cocuklu: false,
    );
    await bekle(() => AkilliPlanlayici.hazirla(kastamonu));
    await ekran('12e', PlanSonucEkrani(istek: kastamonu, hemen: true));
    await ekran('13', SesliRehberEkrani(mekan: mekanBul('goreme')!));
    final kapadokya = gezi('Kapadokya Kaçamağı');
    final duraklar = [for (final id in kapadokya.durakIdleri) mekanBul(id)!];
    await tester.runAsync(() async {
      await ButceDeposu.kaydet(Butce(
          geziId: kapadokya.id,
          toplam: 15000,
          kisi: 2,
          tahmin: geziMaliyetTahmini(duraklar: duraklar, gun: kapadokya.gunSayisi, kisi: 2)));
      await ButceDeposu.harcamaEkle(kapadokya.id, 'Konaklama', 6000, 'Mağara otel, 2 gece', DateTime(2027, 5, 1));
      await ButceDeposu.harcamaEkle(kapadokya.id, 'Yemek', 1450, 'Testi kebabı', DateTime(2027, 5, 1));
      await ButceDeposu.harcamaEkle(kapadokya.id, 'Etkinlik', 700, 'Göreme Açık Hava Müzesi', DateTime(2027, 5, 2));
    });
    await ekran('14', ButceEkrani(gezi: kapadokya, duraklar: duraklar));
    await ekran('15', const _Sekme(4));
    await ekran('17', const IllerEkrani());
    late List<Il> iller;
    late List<Yer> ist;
    await tester.runAsync(() async {
      iller = await IlVerisi.iller();
      ist = await IlVerisi.yerler('34');
    });
    await ekran('18', IlEkrani(il: iller.firstWhere((i) => i.plaka == '34')));
    await ekran('19', IlEkrani(il: iller.firstWhere((i) => i.plaka == '06'), ilkKategori: 'lokanta'));
    await ekran('20', YerDetayEkrani(yer: ist.firstWhere((y) => y.kategori == 'kafe' && y.saatler.isNotEmpty), ilAdi: 'İstanbul'));
    await tester.runAsync(() => IlVerisi.tumYerler());
    await ekran('21', const MekanlarEkrani());
    for (final (ad, sorgu) in [('22', 'kastamınu küre'), ('22b', 'kastamonu'), ('22c', 'rize kafe')]) {
      await tester.pumpWidget(uygulama(KeyedSubtree(key: ValueKey(ad), child: const MekanlarEkrani())));
      await tester.enterText(find.byType(TextField), sorgu);
      await tester.pump();
      FocusManager.instance.primaryFocus?.unfocus();
      await foto(ad);
    }
    await ekran('23', const AcilisGorunumu());
    await ekran('23a', const AcilisGorunumu(ilerleme: .2));
    // Yakınımda: Sultanahmet ve Kastamonu merkez (GPS yerine sabit konum)
    for (final (ad, e, b, il, ilce) in [
      ('24', 41.0056, 28.9769, 'İstanbul', 'Fatih'),
      ('24b', 41.3766, 33.7760, 'Kastamonu', 'Kastamonu Merkez'),
    ]) {
      konum
        ..enlem = e
        ..boylam = b
        ..dogruluk = 9
        ..zaman = DateTime.now()
        ..il = il
        ..ilce = ilce;
      await ekran(ad, const YakinimdaEkrani(canli: false));
    }
    AnaIskelet.seciliSekme.value = 0;
    await ekran('03g', const _Sekme(0));
    tester.view.physicalSize = const Size(393 * dpr, 2000 * dpr);
    await ekran('12uzun', PlanSonucEkrani(istek: istek, hemen: true));
    await ekran('16uzun', GeziDetayEkrani(geziId: kapadokya.id));
    tester.view.physicalSize = const Size(393 * dpr, 852 * dpr);
    koyu = true;
    await tester.pumpWidget(const SizedBox());
    await ekran('03k', const _Sekme(0));
    await ekran('05k', MekanDetayEkrani(mekan: mekanBul('goreme')!));
    await ekran('11k', const _Sekme(2));
    await ekran('12k', PlanSonucEkrani(istek: istek, hemen: true));
    await ekran('15k', const _Sekme(4));
    debugDisableShadows = true;
  });
}

class _Sekme extends StatefulWidget {
  final int i;
  const _Sekme(this.i);
  @override
  State<_Sekme> createState() => _SekmeState();
}

class _SekmeState extends State<_Sekme> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => AnaIskelet.seciliSekme.value = widget.i);
  }

  @override
  Widget build(BuildContext context) => const AnaIskelet();
}
