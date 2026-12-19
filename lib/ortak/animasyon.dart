import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tasarim.dart' show noktaliSayi;

// Uygulamanın ortak animasyonları
//   SicramaGecisi : sayfa geçişi (yeni sayfa aşağıdan büyüyerek gelir,
//                   eski sayfa geriye çekilip kararır)
//   Belir         : listelerde sırayla beliren öğeler
//   SayiSayaci    : sayarak artan sayı
//   KenBurns      : fotoğrafta yavaş yakınlaşma/kayma
//   Nabiz         : nefes alan (büyüyüp küçülen) vurgu
//   Iskelet       : yüklenirken parıldayan yer tutucu (shimmer)
//
// Bütün animasyonlar aynı süre/eğri ölçeğini (Hareket) kullanır ve telefonda
// "Animasyonları kaldır" (erişilebilirlik) açıksa durağan gösterilir.

class Hareket {
  static const kisa = Duration(milliseconds: 180);
  static const orta = Duration(milliseconds: 320);
  static const uzun = Duration(milliseconds: 560);
  static const sayfa = Duration(milliseconds: 460);
  static const giris = Curves.easeOutCubic; // ekrana gelen
  static const cikis = Curves.easeInCubic; // ekrandan giden
  static const vurgu = Cubic(0.2, 0, 0, 1); // Material 3 "emphasized"
  static const yay = Curves.easeOutBack; // hafif taşan, oyuncak gibi değil

  // Erişilebilirlik: kullanıcı animasyonları kapattıysa true
  static bool azalt(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;
}

class SicramaGecisi extends PageTransitionsBuilder {
  const SicramaGecisi();

  @override
  Widget buildTransitions<T>(
      PageRoute<T> route,
      BuildContext context,
      Animation<double> animation,
      Animation<double> secondaryAnimation,
      Widget child) {
    if (Hareket.azalt(context))
      return FadeTransition(opacity: animation, child: child);
    final gir = CurvedAnimation(
        parent: animation, curve: Hareket.vurgu, reverseCurve: Hareket.cikis);
    final cik =
        CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeOutCubic);
    return AnimatedBuilder(
      animation: Listenable.merge([gir, cik]),
      child: child,
      builder: (context, child) {
        final g = gir.value, c = cik.value;
        return Opacity(
          opacity: Curves.easeOut.transform(g.clamp(0, 1)),
          child: Transform.translate(
            offset: Offset(0, (1 - g) * 70),
            child: Transform.scale(
              scale: (0.92 + 0.08 * g) * (1 - 0.06 * c),
              child: c == 0
                  ? child
                  : ColorFiltered(
                      colorFilter: ColorFilter.mode(
                          Colors.black.withValues(alpha: 0.28 * c),
                          BlendMode.srcATop),
                      child: child,
                    ),
            ),
          ),
        );
      },
    );
  }
}

// Bir kez oynayan giriş animasyonu: saydamdan görünür, aşağıdan yukarı, hafif büyüyerek
class Belir extends StatefulWidget {
  final Widget child;
  final int sira; // sıradaki konumu; gecikme = sira × aralik
  final Duration aralik;
  final Duration sure;
  final double kayma;
  final Axis yon;
  const Belir({
    super.key,
    required this.child,
    this.sira = 0,
    this.aralik = const Duration(milliseconds: 70),
    this.sure = const Duration(milliseconds: 620),
    this.kayma = 36,
    this.yon = Axis.vertical,
  });

  @override
  State<Belir> createState() => _BelirState();
}

class _BelirState extends State<Belir> with SingleTickerProviderStateMixin {
  late final AnimationController _a =
      AnimationController(vsync: this, duration: widget.sure);
  late final Animation<double> _e =
      CurvedAnimation(parent: _a, curve: Curves.easeOutCubic);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (Hareket.azalt(context)) _a.value = 1;
  }

  @override
  void initState() {
    super.initState();
    final gecikme = widget.aralik * math.min(widget.sira, 9);
    if (gecikme == Duration.zero) {
      _a.forward();
    } else {
      Future.delayed(gecikme, () {
        if (mounted) _a.forward();
      });
    }
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _e,
        child: widget.child,
        builder: (_, child) {
          final v = _e.value;
          final k = (1 - v) * widget.kayma;
          return Opacity(
            opacity: v.clamp(0, 1),
            child: Transform.translate(
              offset: widget.yon == Axis.vertical ? Offset(0, k) : Offset(k, 0),
              child: Transform.scale(scale: 0.96 + 0.04 * v, child: child),
            ),
          );
        },
      );
}

// 0'dan hedef sayıya sayarak çıkar ("58.457"). Hedef değişirse oradan devam eder.
class SayiSayaci extends StatelessWidget {
  final int sayi;
  final TextStyle? stil;
  final String son; // sayıdan sonra gelen yazı
  final Duration sure;
  const SayiSayaci(this.sayi,
      {super.key,
      this.stil,
      this.son = '',
      this.sure = const Duration(milliseconds: 1400)});

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: sayi.toDouble()),
        duration: sure,
        curve: Curves.easeOutExpo,
        builder: (_, v, __) =>
            Text('${noktaliSayi(v.round())}$son', style: stil),
      );
}

// Fotoğrafa sinematik yavaş yakınlaşma ve kayma (sürekli, ileri-geri)
class KenBurns extends StatefulWidget {
  final Widget child;
  final Duration sure;
  final double buyume;
  const KenBurns(
      {super.key,
      required this.child,
      this.sure = const Duration(seconds: 14),
      this.buyume = 0.14});

  @override
  State<KenBurns> createState() => _KenBurnsState();
}

class _KenBurnsState extends State<KenBurns>
    with SingleTickerProviderStateMixin {
  late final AnimationController _a =
      AnimationController(vsync: this, duration: widget.sure)
        ..repeat(reverse: true);

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Hareket.azalt(context)
      ? ClipRect(child: widget.child)
      : ClipRect(
          child: AnimatedBuilder(
            animation: _a,
            child: widget.child,
            builder: (_, child) {
              final v = Curves.easeInOutSine.transform(_a.value);
              return Transform.scale(
                scale: 1 + widget.buyume * v,
                alignment: Alignment(-0.6 + 1.2 * v, -0.3 + 0.4 * v),
                child: child,
              );
            },
          ),
        );
}

// Hafifçe büyüyüp küçülen vurgu (canlı nokta, konum işareti...)
class Nabiz extends StatefulWidget {
  final Widget child;
  final double genlik;
  final Duration sure;
  const Nabiz(
      {super.key,
      required this.child,
      this.genlik = 0.08,
      this.sure = const Duration(milliseconds: 1400)});

  @override
  State<Nabiz> createState() => _NabizState();
}

class _NabizState extends State<Nabiz> with SingleTickerProviderStateMixin {
  late final AnimationController _a =
      AnimationController(vsync: this, duration: widget.sure)
        ..repeat(reverse: true);

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Hareket.azalt(context)
      ? widget.child
      : ScaleTransition(
          scale: Tween(begin: 1.0, end: 1 + widget.genlik)
              .animate(CurvedAnimation(parent: _a, curve: Curves.easeInOut)),
          child: widget.child,
        );
}

// Konumun çevresinde yayılan halkalar (radar)
class RadarHalkasi extends StatefulWidget {
  final Color renk;
  final double boyut;
  const RadarHalkasi({super.key, required this.renk, this.boyut = 120});

  @override
  State<RadarHalkasi> createState() => _RadarHalkasiState();
}

class _RadarHalkasiState extends State<RadarHalkasi>
    with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 2400))
    ..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: widget.boyut,
        child: AnimatedBuilder(
          animation: _a,
          builder: (_, __) => CustomPaint(
              painter:
                  _Halka(Hareket.azalt(context) ? .45 : _a.value, widget.renk)),
        ),
      );
}

class _Halka extends CustomPainter {
  final double t;
  final Color renk;
  _Halka(this.t, this.renk);

  @override
  void paint(Canvas canvas, Size s) {
    final m = s.center(Offset.zero);
    for (var i = 0; i < 3; i++) {
      final v = (t + i / 3) % 1;
      canvas.drawCircle(
        m,
        s.width / 2 * v,
        Paint()
          ..color = renk.withValues(alpha: (1 - v) * 0.35)
          ..style = PaintingStyle.fill,
      );
    }
  }

  @override
  bool shouldRepaint(_Halka old) => old.t != t;
}

// Yüklenirken içeriğin yerini tutan, soldan sağa parıltı geçen kutular.
// Örnek: Iskelet(child: Column(children: [IskeletKutu(yukseklik: 60), ...]))
class Iskelet extends StatefulWidget {
  final Widget child;
  const Iskelet({super.key, required this.child});

  @override
  State<Iskelet> createState() => _IskeletState();
}

class _IskeletState extends State<Iskelet> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1300))
    ..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final koyu = Theme.of(context).brightness == Brightness.dark;
    final zemin = koyu ? const Color(0xFF242424) : const Color(0xFFEFECE8);
    final parilti = koyu ? const Color(0xFF333333) : const Color(0xFFFAF8F5);
    if (Hareket.azalt(context)) {
      return ColorFiltered(
          colorFilter: ColorFilter.mode(zemin, BlendMode.srcIn),
          child: widget.child);
    }
    return AnimatedBuilder(
      animation: _a,
      child: widget.child,
      builder: (_, child) => ShaderMask(
        blendMode: BlendMode.srcIn,
        shaderCallback: (r) => LinearGradient(
          colors: [zemin, parilti, zemin],
          stops: const [.35, .5, .65],
          begin: const Alignment(-1.6, -.3),
          end: const Alignment(1.6, .3),
          transform: _Kaydir(_a.value),
        ).createShader(r),
        child: child,
      ),
    );
  }
}

class _Kaydir extends GradientTransform {
  final double t;
  const _Kaydir(this.t);
  @override
  Matrix4 transform(Rect r, {TextDirection? textDirection}) =>
      Matrix4.translationValues(r.width * (t * 2.4 - 1.2), 0, 0);
}

class IskeletKutu extends StatelessWidget {
  final double? genislik;
  final double yukseklik;
  final double yaricap;
  const IskeletKutu(
      {super.key, this.genislik, required this.yukseklik, this.yaricap = 12});

  @override
  Widget build(BuildContext context) => Container(
        width: genislik,
        height: yukseklik,
        decoration: BoxDecoration(
            color: Colors.white, borderRadius: BorderRadius.circular(yaricap)),
      );
}

// Liste satırı biçiminde hazır iskelet (fotoğraf + iki satır yazı)
class IskeletListe extends StatelessWidget {
  final int adet;
  const IskeletListe({super.key, this.adet = 6});

  @override
  Widget build(BuildContext context) => Iskelet(
        child: Column(children: [
          for (var i = 0; i < adet; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(children: [
                const IskeletKutu(genislik: 60, yukseklik: 60, yaricap: 14),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FractionallySizedBox(
                            widthFactor: .55 + (i % 3) * .12,
                            child:
                                const IskeletKutu(yukseklik: 14, yaricap: 6)),
                        const SizedBox(height: 8),
                        FractionallySizedBox(
                            widthFactor: .38 + (i % 2) * .1,
                            child:
                                const IskeletKutu(yukseklik: 11, yaricap: 6)),
                      ]),
                ),
              ]),
            ),
        ]),
      );
}
