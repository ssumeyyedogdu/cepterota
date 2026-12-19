import 'modul_a/bulut_hesap.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

import 'ayarlar.dart';
import 'modul_a/giris_ekrani.dart';
import 'modul_a/kullanici_deposu.dart';
import 'modul_a/oturum_durumu.dart';
import 'modul_b/gezi_durumu.dart';
import 'modul_c/ek_mekanlar.dart';
import 'modul_c/favori_durumu.dart';
import 'modul_c/konum_durumu.dart';
import 'ortak/acilis_ekrani.dart';
import 'ortak/ana_iskelet.dart';
import 'ortak/tema.dart';
import 'ortak/veritabani.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('tr');

  // Web'de SQLite tarayıcının içinde (WebAssembly) çalışıyor
  if (kIsWeb) databaseFactory = databaseFactoryFfiWeb;
  await BulutHesap.baslat(); // e-posta doğrulaması (Firebase ayarlıysa)
  await Veritabani.ac();
  await KullaniciDeposu.demoHesabiniHazirla();
  await EkMekanlar.yukle(); // plana eklenmiş 81 il yerleri

  final oturum = OturumDurumu();
  final geziler = GeziDurumu();
  final favoriler = FavoriDurumu();

  // Giriş/çıkış olunca diğer modüller o kullanıcının verilerini yüklesin
  oturum.addListener(() {
    final id = oturum.kullanici?.id;
    geziler.kullaniciDegisti(id);
    favoriler.kullaniciDegisti(id);
    if (id == null) AnaIskelet.seciliSekme.value = AnaIskelet.kesfet; // çıkışta Keşfet'e dön
  });
  await oturum.yukle();

  runApp(MultiProvider(
    providers: [
      ChangeNotifierProvider.value(value: oturum),
      ChangeNotifierProvider.value(value: geziler),
      ChangeNotifierProvider.value(value: favoriler),
      ChangeNotifierProvider(create: (_) => KonumDurumu()..sonKonumuYukle()),
    ],
    child: const CepteRotaApp(),
  ));
}

class CepteRotaApp extends StatelessWidget {
  const CepteRotaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final oturum = context.watch<OturumDurumu>();
    final koyu = oturum.koyuMod;
    // Renkler o anki moda göre hesaplandığı için mod değişince bütün ağaç
    // yeniden kuruluyor (anahtar değişiyor); açık sekme korunuyor.
    return MaterialApp(
      key: ValueKey(koyu),
      title: uygulamaAdi,
      debugShowCheckedModeBanner: false,
      theme: temaOlustur(koyu ? Brightness.dark : Brightness.light),
      // Tarih seçici, kopyala/yapıştır gibi sistem metinleri Türkçe
      locale: const Locale('tr', 'TR'),
      supportedLocales: const [Locale('tr', 'TR')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // Önce açılış ekranı; sonra oturum açıksa ana ekran, değilse giriş ekranı
      home: Acilis(child: oturum.girisYapildi ? const AnaIskelet() : const GirisEkrani()),
    );
  }
}
