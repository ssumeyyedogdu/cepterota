import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../modul_a/giris_ekrani.dart' show LogoYazisi;
import 'tema.dart';

// Uygulama açılırken görünen ekran: mercan zemin, ortada pusula logosu,
// altında "cepteRota" ve slogan. Android'in kendi açılış ekranı da aynı
// zemin ve aynı boyda pusulayı gösterdiği için geçiş kesintisiz görünür.
// Bir kez gösterilir (koyu moda geçişte ya da girişten sonra tekrar çıkmaz),
// dokununca hemen geçilir.
class Acilis extends StatefulWidget {
  final Widget child;
  const Acilis({super.key, required this.child});

  static bool _gosterildi = false;
  static const zemin = Color(0xFFE8494F);

  @override
  State<Acilis> createState() => _AcilisState();
}

class _AcilisState extends State<Acilis> with SingleTickerProviderStateMixin {
  late final AnimationController _a;
  bool _bitti = Acilis._gosterildi;

  @override
  void initState() {
    super.initState();
    _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
    if (!_bitti) {
      _a.forward().whenComplete(_kapat);
    }
  }

  void _kapat() {
    Acilis._gosterildi = true;
    if (mounted && !_bitti) setState(() => _bitti = true);
  }

  void _gec() {
    if (_a.value < .78) _a.value = .78; // hemen kararmaya başla
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_bitti) return widget.child;
    return Stack(children: [
      Positioned.fill(child: widget.child),
      Positioned.fill(
        child: AnimatedBuilder(
          animation: _a,
          builder: (context, _) {
            final cikis = Interval(.78, 1, curve: Curves.easeIn).transform(_a.value);
            return IgnorePointer(
              ignoring: cikis > .5,
              child: Opacity(
                opacity: 1 - cikis,
                child: GestureDetector(onTap: _gec, child: AcilisGorunumu(ilerleme: _a.value)),
              ),
            );
          },
        ),
      ),
    ]);
  }
}

// Açılış ekranının kendisi (ilerleme 0→1). Ekran görüntüsü testleri de bunu kullanır.
class AcilisGorunumu extends StatelessWidget {
  final double ilerleme;
  const AcilisGorunumu({super.key, this.ilerleme = 1});

  static const _pusula = '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="#fff">'
      '<path fill-rule="evenodd" d="M12 2C6.48 2 2 6.48 2 12s4.48 10 10 10 10-4.48 10-10S17.52 2 12 2zm0 18c-4.41 0-8-3.59-8-8s3.59-8 8-8 8 3.59 8 8-3.59 8-8 8z"/>'
      '<path d="M6.5 17.5l7.51-3.49L17.5 6.5 9.99 9.99 6.5 17.5z"/>'
      '<circle cx="12" cy="12" r="1.1" fill="#E8494F"/></svg>';

  @override
  Widget build(BuildContext context) {
    double aralik(double a, double b, [Curve c = Curves.easeOutCubic]) =>
        Interval(a, b, curve: c).transform(ilerleme.clamp(0, 1).toDouble());
    // Pusula iğnesi gibi hafifçe dönüp yerine oturur
    final donus = (1 - aralik(0, .42, Curves.easeOutBack)) * -0.5;
    final logoKay = aralik(.30, .55); // logo biraz yukarı kayar, yazıya yer açar
    final yazi = aralik(.36, .60);
    final slogan = aralik(.46, .70);
    final h = MediaQuery.sizeOf(context).height;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        type: MaterialType.transparency,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Acilis.zemin, Acilis.zemin, Color(0xFFD63F46)],
              stops: [0, .55, 1],
            ),
          ),
          child: Stack(children: [
            // Arka planda soluk noktalı rota
            Positioned.fill(child: Opacity(opacity: .18 * yazi, child: CustomPaint(painter: _RotaCizgisi()))),
            Center(
              child: Transform.translate(
                offset: Offset(0, -h * .09 * logoKay),
                child: Transform.rotate(
                  angle: donus,
                  child: SvgPicture.string(_pusula, width: 160, height: 160),
                ),
              ),
            ),
            Positioned(
              left: 24,
              right: 24,
              top: h / 2 + 80 - h * .09 * logoKay + 4,
              child: Column(children: [
                Opacity(
                  opacity: yazi,
                  child: Transform.translate(
                    offset: Offset(0, 14 * (1 - yazi)),
                    child: const LogoYazisi(boyut: 44, renk: Colors.white),
                  ),
                ),
                const SizedBox(height: 14),
                Opacity(
                  opacity: slogan,
                  child: Transform.translate(
                    offset: Offset(0, 12 * (1 - slogan)),
                    child: Column(children: [
                      Text('Yeni yollar, yeni hikâyeler.',
                          textAlign: TextAlign.center,
                          style: Yazi.metin(19, agirlik: 700, satir: 24, renk: Colors.white)),
                      const SizedBox(height: 6),
                      Text('81 ilin rotası cebinde',
                          textAlign: TextAlign.center,
                          style: Yazi.metin(14.5, agirlik: 500, renk: Colors.white.withValues(alpha: .82))),
                    ]),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

class _RotaCizgisi extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final yol = Path()
      ..moveTo(-20, s.height * .97)
      ..cubicTo(s.width * .25, s.height * .93, s.width * .32, s.height * .82, s.width * .58, s.height * .85)
      ..cubicTo(s.width * .84, s.height * .88, s.width * .94, s.height * .74, s.width + 20, s.height * .70);
    final boya = Paint()..color = Colors.white;
    for (final m in yol.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 12) {
        canvas.drawCircle(m.getTangentForOffset(d)!.position, 1.6, boya);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
