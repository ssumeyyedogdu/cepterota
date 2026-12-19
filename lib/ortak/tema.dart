import 'package:flutter/material.dart';
import 'animasyon.dart';

// ORTAK ÇEKİRDEK - Tasarım sistemi
//
// Sade ve ferah, fotoğrafı öne çıkaran bir arayüz:
//   Zemin      sıcak kırık beyaz  #FBFAF8   (koyu modda #121212)
//   Metin      antrasit           #222222   (koyu modda #F2F2F2)
//   Vurgu      mercan             #E8494F   birincil eylem, seçili durum, rota
//   İkincil    açık gri ve nötr tonlar
//   Puan       kehribar           #F5A524
// Yazı tipi: Manrope (geometrik sans-serif, değişken kalınlık).
// Açık / koyu mod: Renk.koyu değiştiğinde uygulama baştan çizilir
// (main.dart), bu yüzden renkler sabit değil, o anki moda göre döner.
//
// Not: Eski ekranlardaki adlar (gece, kobalt, kum...) korunarak yeni
// değerlere bağlandı; böylece bütün ekranlar tek yerden yeniden boyandı.
class Renk {
  static bool koyu = false;
  static Color _s(int acik, int koyuDeger) => Color(koyu ? koyuDeger : acik);

  // Metin ve simgeler
  static Color get gece => _s(0xFF222222, 0xFFF2F2F2); // ana metin
  static Color get etiket => _s(0xFF2B2B2B, 0xFFE6E6E6);
  static Color get govde => _s(0xFF484848, 0xFFC9C9C9);
  static Color get soluk => _s(0xFF717171, 0xFF9B9B9B);

  // Dolgular
  static Color get koyuDolgu => _s(0xFF222222, 0xFF3A3A3C); // koyu düğme, seçili çip (üstünde beyaz yazı)
  static Color get yuzey => _s(0xFFFFFFFF, 0xFF1E1E1E); // kartlar
  static Color get beyaz => yuzey;
  static Color get kum => _s(0xFFFBFAF8, 0xFF121212); // zemin
  static Color get kumKart => _s(0xFFF3F1EE, 0xFF242424);
  static Color get kumCizgi => _s(0xFFE8E4DF, 0xFF333333);
  static Color get kumKoyu => _s(0xFFBDB6AD, 0xFF5C5C5C);
  static Color get kenar => _s(0xFFDDDDDD, 0xFF3D3D3D);
  static Color get gri100 => _s(0xFFEFEFEF, 0xFF2A2A2A);

  // Vurgu (mercan)
  static Color get kobalt => _s(0xFFE8494F, 0xFFFF6267);
  static Color get vurgu => kobalt;
  static Color get kobaltKoyu => _s(0xFFC7343B, 0xFFFF8A8E);
  static Color get acikMavi => _s(0xFFFDEDEC, 0xFF3A2324); // vurgunun açık tonu
  static Color get mavi200 => const Color(0xFFFFB4B6); // koyu bildirim üstünde vurgu yazısı
  static Color get mavi100 => const Color(0xFFFFD6D7); // fotoğraf üstünde vurgu kelimesi

  // Durum renkleri
  static Color get turkuaz => _s(0xFF0E9F8E, 0xFF2BC3B0);
  static Color get turkuazYazi => _s(0xFF0B7F72, 0xFF4FD1C0);
  static Color get turkuazKoyu => _s(0xFF0B6B60, 0xFF7FE0D3);
  static Color get nane => _s(0xFFDDF4F0, 0xFF16332F);
  static Color get kehribar => const Color(0xFFF5A524);
  static Color get kehribarYazi => _s(0xFFA8691A, 0xFFF5B84D);
  static Color get kalp => const Color(0xFFE8494F);
  static Color get hata => _s(0xFFD32F2F, 0xFFFF6B6B);

  static List<BoxShadow> get kartGolgesi => koyu
      ? const []
      : const [
          BoxShadow(color: Color(0x14000000), offset: Offset(0, 6), blurRadius: 20, spreadRadius: -4),
          BoxShadow(color: Color(0x0A000000), offset: Offset(0, 1), blurRadius: 3),
        ];
  static List<BoxShadow> get butonGolgesi => koyu
      ? const []
      : const [
          BoxShadow(color: Color(0x1F000000), offset: Offset(0, 6), blurRadius: 18, spreadRadius: -6),
          BoxShadow(color: Color(0x0D000000), offset: Offset(0, 1), blurRadius: 3),
        ];
  // Mercan düğmelerin hafif parıltısı
  static List<BoxShadow> get maviParilti => koyu
      ? const []
      : const [BoxShadow(color: Color(0x66E8494F), offset: Offset(0, 10), blurRadius: 22, spreadRadius: -10)];
}

// Yazı stilleri. CSS'teki satır yüksekliği (px) Flutter'da yazı boyutuna
// bölünerek veriliyor; satır boşluğu üst ve alta eşit dağıtılıyor.
class Yazi {
  static const aile = 'Manrope';
  static const jakarta = aile;
  static const fraunces = aile;

  static FontWeight _agirlik(int w) => FontWeight.values[(w ~/ 100).clamp(1, 9) - 1];

  static TextStyle _stil(double boyut, int w, double? satir, double? aralik, Color? renk) => TextStyle(
        fontFamily: aile,
        fontSize: boyut,
        fontWeight: _agirlik(w),
        fontVariations: [FontVariation('wght', w.clamp(200, 800).toDouble())],
        height: satir == null ? null : satir / boyut,
        leadingDistribution: TextLeadingDistribution.even,
        letterSpacing: aralik,
        color: renk,
      );

  // Başlıklar: güçlü ve sade (Manrope 800). "italik" vurgu kısmı eğik yazı
  // yerine vurgu rengiyle gösterilir (SayfaBasligi).
  static TextStyle baslik(double boyut,
          {bool italik = false, int? agirlik, double? satir, double? aralik, Color? renk}) =>
      _stil(boyut, agirlik ?? (italik ? 700 : 800), satir, aralik ?? -boyut * 0.025, renk);

  static TextStyle metin(double boyut, {int agirlik = 400, double? satir, double? aralik, Color? renk}) =>
      _stil(boyut, agirlik == 400 ? 500 : agirlik, satir, aralik, renk);

  // Büyük harfli üst etiket (ör. "TARİH · CAMİ")
  static TextStyle ust({double boyut = 11, double aralik = 1.0, Color? renk, int agirlik = 800}) =>
      metin(boyut, agirlik: agirlik, aralik: aralik, renk: renk ?? Renk.kobalt);
}

// Türkçe büyük harf (i → İ, ı → I)
String buyukHarf(String s) => s.replaceAll('i', 'İ').replaceAll('ı', 'I').toUpperCase();

// Eski ekranlarla uyumluluk: önceki Tema adları yeni tasarım değerlerine bağlandı.
class Tema {
  static const sans = Yazi.aile;
  static const serif = Yazi.aile;

  static Color get kagit => Renk.kum;
  static Color get kagitAcik => Renk.yuzey;
  static Color get kagitKoyu => Renk.kumKart;
  static Color get murekkep => Renk.gece;
  static Color get solukMurekkep => Renk.soluk;
  static Color get cizgi => Renk.kumCizgi;
  static Color get kiremit => Renk.kobalt;
  static Color get orman => Renk.gece;
  static Color get deniz => Color(Renk.koyu ? 0xFF1B2733 : 0xFFD6E6F2);
  static Color get yildiz => Renk.kehribar;

  static Color get geceZemin => kagit;
  static Color get geceYuzey => kagitAcik;
  static Color get geceGomulu => kagitKoyu;
  static Color get geceMetin => murekkep;
  static Color get geceSoluk => solukMurekkep;
  static Color get geceCizgi => cizgi;
  static Color get geceKiremit => kiremit;
  static Color get geceDeniz => deniz;

  static const kose = 16.0;
  static const koseKucuk = 12.0;

  static bool koyu(BuildContext c) => Renk.koyu;
  static Color vurgu(BuildContext c) => Renk.kobalt;
  static Color metin(BuildContext c) => Renk.gece;
  static Color soluk(BuildContext c) => Renk.soluk;
  static Color ayrac(BuildContext c) => Renk.kumCizgi;
  static Color zemin(BuildContext c) => Renk.kum;
  static Color yuzey(BuildContext c) => Renk.yuzey;
  static Color gomulu(BuildContext c) => Renk.kumKart;

  static TextStyle sayi(BuildContext c, {double boyut = 22, FontWeight agirlik = FontWeight.w700, Color? renk}) =>
      Yazi.metin(boyut, agirlik: agirlik.value, renk: renk ?? Renk.gece)
          .copyWith(height: 1.1, fontFeatures: const [FontFeature.tabularFigures()]);

  static TextStyle ustEtiket(BuildContext c, {Color? renk}) => Yazi.ust(renk: renk ?? Renk.soluk);

  static TextStyle baslik(BuildContext c, {double boyut = 30, Color? renk, FontWeight agirlik = FontWeight.w800}) =>
      Yazi.baslik(boyut, agirlik: agirlik.value, satir: boyut * 1.15, renk: renk ?? Renk.gece);

  static TextStyle govde(BuildContext c, {double boyut = 15, Color? renk}) =>
      Yazi.metin(boyut, satir: boyut * 1.5, renk: renk ?? Renk.govde);

  static TextStyle aciklama(BuildContext c, {double boyut = 13}) =>
      Yazi.metin(boyut, satir: boyut * 1.4, renk: Renk.soluk);
}

ThemeData temaOlustur([Brightness parlaklik = Brightness.light]) {
  Renk.koyu = parlaklik == Brightness.dark;
  final renkler = ColorScheme(
    brightness: parlaklik,
    primary: Renk.kobalt,
    onPrimary: Colors.white,
    secondary: Renk.koyuDolgu,
    onSecondary: Colors.white,
    tertiary: Renk.turkuaz,
    error: Renk.hata,
    onError: Colors.white,
    surface: Renk.yuzey,
    onSurface: Renk.gece,
    onSurfaceVariant: Renk.soluk,
    surfaceContainerLowest: Renk.kum,
    surfaceContainerLow: Renk.kumKart,
    surfaceContainer: Renk.yuzey,
    surfaceContainerHigh: Renk.yuzey,
    surfaceContainerHighest: Renk.kumKart,
    outline: Renk.kumCizgi,
    outlineVariant: Renk.kumCizgi,
    inverseSurface: Renk.koyuDolgu,
    onInverseSurface: Colors.white,
  );

  final temel = ThemeData(useMaterial3: true, colorScheme: renkler, fontFamily: Yazi.aile);
  OutlineInputBorder kenar(Color r, [double k = 1]) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide(color: r, width: k));

  return temel.copyWith(
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: SicramaGecisi(),
      TargetPlatform.iOS: SicramaGecisi(),
      TargetPlatform.macOS: SicramaGecisi(),
      TargetPlatform.windows: SicramaGecisi(),
      TargetPlatform.linux: SicramaGecisi(),
    }),
    scaffoldBackgroundColor: Renk.kum,
    splashFactory: InkRipple.splashFactory,
    textTheme: temel.textTheme.apply(bodyColor: Renk.gece, displayColor: Renk.gece, fontFamily: Yazi.aile).copyWith(
          titleLarge: Yazi.baslik(24, satir: 28, renk: Renk.gece),
          titleMedium: Yazi.metin(16, agirlik: 700, renk: Renk.gece),
          titleSmall: Yazi.metin(14, agirlik: 700, renk: Renk.gece),
          bodyLarge: Yazi.metin(16, satir: 24, renk: Renk.gece),
          bodyMedium: Yazi.metin(14, satir: 21, renk: Renk.gece),
          bodySmall: Yazi.metin(12, satir: 17, renk: Renk.soluk),
          labelLarge: Yazi.metin(15, agirlik: 700),
        ),
    appBarTheme: AppBarTheme(
      backgroundColor: Renk.kum,
      foregroundColor: Renk.gece,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: Yazi.metin(17, agirlik: 800, renk: Renk.gece),
    ),
    dividerTheme: DividerThemeData(color: Renk.kumCizgi, thickness: 1, space: 1),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Renk.yuzey,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 17),
      labelStyle: Yazi.metin(15, renk: Renk.soluk),
      hintStyle: Yazi.metin(15, agirlik: 500, renk: Renk.soluk),
      border: kenar(Renk.kumCizgi),
      enabledBorder: kenar(Renk.kumCizgi),
      focusedBorder: kenar(Renk.gece, 1.5),
      errorBorder: kenar(Renk.hata),
      focusedErrorBorder: kenar(Renk.hata, 1.5),
      prefixIconColor: Renk.soluk,
      suffixIconColor: Renk.soluk,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Renk.kobalt,
        foregroundColor: Colors.white,
        disabledBackgroundColor: Renk.gri100,
        disabledForegroundColor: Renk.soluk,
        minimumSize: const Size(0, 52),
        textStyle: Yazi.metin(16, agirlik: 700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Renk.gece,
        backgroundColor: Renk.yuzey,
        minimumSize: const Size(0, 52),
        side: BorderSide(color: Renk.gece),
        textStyle: Yazi.metin(15, agirlik: 700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(foregroundColor: Renk.gece, textStyle: Yazi.metin(14, agirlik: 700)),
    ),
    iconButtonTheme: IconButtonThemeData(style: IconButton.styleFrom(foregroundColor: Renk.gece)),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: Renk.yuzey,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: Renk.kenar,
      dragHandleSize: const Size(38, 5),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: Renk.yuzey,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      titleTextStyle: Yazi.baslik(22, satir: 26, renk: Renk.gece),
      contentTextStyle: Yazi.metin(14, satir: 21, renk: Renk.govde),
    ),
    datePickerTheme: DatePickerThemeData(
      backgroundColor: Renk.yuzey,
      surfaceTintColor: Colors.transparent,
      rangeSelectionBackgroundColor: Renk.acikMavi,
      headerHeadlineStyle: Yazi.baslik(26, renk: Renk.gece),
      dayStyle: Yazi.metin(14, agirlik: 600),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: Renk.koyuDolgu,
      elevation: 0,
      contentTextStyle: Yazi.metin(13, agirlik: 600, satir: 18, renk: Colors.white),
      actionTextColor: Renk.mavi200,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((d) => d.contains(WidgetState.selected) ? Renk.kobalt : Renk.kenar),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((d) => d.contains(WidgetState.selected) ? Renk.koyuDolgu : Renk.yuzey),
      side: BorderSide(color: Renk.kenar, width: 1.4),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: Renk.kobalt,
      inactiveTrackColor: Renk.gri100,
      thumbColor: Renk.kobalt,
      overlayColor: Renk.acikMavi,
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: Renk.kobalt, linearTrackColor: Renk.gri100),
    popupMenuTheme: PopupMenuThemeData(
      color: Renk.yuzey,
      surfaceTintColor: Colors.transparent,
      textStyle: Yazi.metin(14, agirlik: 600, renk: Renk.gece),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16), side: BorderSide(color: Renk.kumKart)),
      elevation: 6,
      shadowColor: const Color(0x33000000),
    ),
    listTileTheme: ListTileThemeData(
      contentPadding: EdgeInsets.zero,
      iconColor: Renk.soluk,
      titleTextStyle: Yazi.metin(15, agirlik: 600, renk: Renk.gece),
      subtitleTextStyle: Yazi.metin(13, renk: Renk.soluk),
    ),
  );
}
