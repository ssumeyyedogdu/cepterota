import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart' show PointerScrollEvent;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gm;

import '../ayarlar.dart';
import '../ortak/modeller.dart';
import '../ortak/tema.dart';

typedef Nokta = ({double enlem, double boylam});

// MODÜL C (Sümeyye Doğdu) - Atlas harita bileşeni
//
// Uygulamadaki bütün haritalar bu bileşeni kullanıyor (Harita sekmesi, gezi
// rotası, mesafe, mekan konumu).
//  - rota: true ise mekanlar verilen sırayla kiremit renkli bir çizgiyle
//    birleştiriliyor; çizgi kısa bir animasyonla çiziliyor.
//  - Başlangıç (içi boş halka), bitiş (dolu kiremit nokta) ve ara duraklar
//    (numaralı küçük daireler) birbirinden ayırt ediliyor.
//  - Seçili durağın etrafında hale ve adı yazan küçük etiket; o durağa gelen
//    rota bölümü kalınlaşıyor.
//  - Google Maps anahtarı varsa (lib/ayarlar.dart) Google haritası sade bir
//    stil ve aynı işaretlerle; yoksa çevrimdışı atlas çizimi kullanılıyor.
class AtlasHarita extends StatefulWidget {
  final List<Mekan> mekanlar;
  final bool rota;
  final Mekan? secili;
  final ValueChanged<Mekan>? onSec;
  final VoidCallback? onBosTikla;
  final Nokta? konum; // kullanıcının konumu (mavi nokta)
  final List<Nokta> ekNoktalar; // mesafe ekranındaki "Konumum" gibi mekan olmayan uçlar
  final EdgeInsets kenarBosluk; // üstte/altta harita üstüne gelen alanlar
  final bool etkilesimli;
  final bool turkiyeGorunumu; // true ise ilk görünüm bütün Türkiye
  final bool sade; // dekoratif kullanım: yazısız, küçük işaretli

  const AtlasHarita({
    super.key,
    required this.mekanlar,
    this.rota = false,
    this.secili,
    this.onSec,
    this.onBosTikla,
    this.konum,
    this.ekNoktalar = const [],
    this.kenarBosluk = EdgeInsets.zero,
    this.etkilesimli = true,
    this.turkiyeGorunumu = false,
    this.sade = false,
  });

  @override
  State<AtlasHarita> createState() => _AtlasHaritaState();
}

class _AtlasHaritaState extends State<AtlasHarita> with SingleTickerProviderStateMixin {
  late final AnimationController cizim =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 900))..forward();

  // Görünüm: merkez ve ölçek (1 derece enlem kaç piksel)
  double? merkezEnlem, merkezBoylam, olcek;
  Size? sonBoyut;
  double? _basOlcek;
  Offset? _basOdak;

  gm.GoogleMapController? google;
  final Map<String, gm.BitmapDescriptor> isaretler = {};

  bool get googleKullan => googleMapsAnahtariVar && !kIsWeb;

  List<Nokta> get tumNoktalar => [
        for (final m in widget.mekanlar) (enlem: m.enlem, boylam: m.boylam),
        ...widget.ekNoktalar,
      ];

  @override
  void didUpdateWidget(AtlasHarita eski) {
    super.didUpdateWidget(eski);
    final degisti = eski.mekanlar.map((m) => m.id).join() != widget.mekanlar.map((m) => m.id).join() ||
        eski.ekNoktalar.toString() != widget.ekNoktalar.toString();
    if (degisti) {
      olcek = null; // görünümü yeni noktalara göre yeniden sığdır
      if (widget.rota) cizim.forward(from: 0);
      if (googleKullan) _googleSigdir();
    } else if (eski.secili != widget.secili && widget.secili != null && googleKullan) {
      google?.animateCamera(gm.CameraUpdate.newLatLng(gm.LatLng(widget.secili!.enlem, widget.secili!.boylam)));
    }
    if (googleKullan) _googleIsaretleriniHazirla();
  }

  @override
  void initState() {
    super.initState();
    if (googleKullan) _googleIsaretleriniHazirla();
  }

  @override
  void dispose() {
    cizim.dispose();
    google?.dispose();
    super.dispose();
  }

  // ---------------------------------------------------------------- görünüm
  void _sigdir(Size boyut) {
    final ic = widget.kenarBosluk.deflateSize(boyut);
    final noktalar = tumNoktalar;
    double minE, maxE, minB, maxB;
    if (widget.turkiyeGorunumu || noktalar.length < 2 && widget.mekanlar.length != 1) {
      (minE, maxE, minB, maxB) = (35.8, 42.2, 25.9, 44.8);
    } else if (noktalar.length == 1) {
      final n = noktalar.first;
      (minE, maxE, minB, maxB) = (n.enlem - 0.03, n.enlem + 0.03, n.boylam - 0.04, n.boylam + 0.04);
    } else {
      minE = noktalar.map((n) => n.enlem).reduce(min);
      maxE = noktalar.map((n) => n.enlem).reduce(max);
      minB = noktalar.map((n) => n.boylam).reduce(min);
      maxB = noktalar.map((n) => n.boylam).reduce(max);
      final payE = max((maxE - minE) * 0.18, 0.004), payB = max((maxB - minB) * 0.18, 0.005);
      (minE, maxE, minB, maxB) = (minE - payE, maxE + payE, minB - payB, maxB + payB);
    }
    merkezEnlem = (minE + maxE) / 2;
    merkezBoylam = (minB + maxB) / 2;
    final kx = cos(merkezEnlem! * pi / 180);
    olcek = min(ic.width / ((maxB - minB) * kx), ic.height / (maxE - minE));
  }

  Offset _ekrana(double enlem, double boylam, Size boyut) {
    final kx = cos(merkezEnlem! * pi / 180);
    final ic = widget.kenarBosluk;
    final cx = ic.left + (boyut.width - ic.horizontal) / 2;
    final cy = ic.top + (boyut.height - ic.vertical) / 2;
    return Offset(cx + (boylam - merkezBoylam!) * kx * olcek!, cy - (enlem - merkezEnlem!) * olcek!);
  }

  void _kaydir(Offset delta) {
    final kx = cos(merkezEnlem! * pi / 180);
    merkezBoylam = merkezBoylam! - delta.dx / (olcek! * kx);
    merkezEnlem = (merkezEnlem! + delta.dy / olcek!).clamp(30.0, 46.0);
  }

  Nokta _cografya(Offset p, Size boyut) {
    final kx = cos(merkezEnlem! * pi / 180);
    final ic = widget.kenarBosluk;
    final cx = ic.left + (boyut.width - ic.horizontal) / 2;
    final cy = ic.top + (boyut.height - ic.vertical) / 2;
    return (enlem: merkezEnlem! - (p.dy - cy) / olcek!, boylam: merkezBoylam! + (p.dx - cx) / (kx * olcek!));
  }

  // Yakınlaştırırken odaktaki nokta (parmak/fare) yerinde kalsın
  void _yakinlastir(double carpan, Offset odak, Size boyut) {
    final once = _cografya(odak, boyut);
    olcek = (olcek! * carpan).clamp(20.0, 60000.0);
    final sonra = _ekrana(once.enlem, once.boylam, boyut);
    _kaydir(odak - sonra);
  }

  Mekan? _dokunulan(Offset p, Size boyut) {
    Mekan? en;
    var enYakin = 30.0;
    for (final m in widget.mekanlar) {
      final d = (_ekrana(m.enlem, m.boylam, boyut) - p).distance;
      if (d < enYakin) {
        enYakin = d;
        en = m;
      }
    }
    return en;
  }

  // ---------------------------------------------------------------- çizim
  @override
  Widget build(BuildContext context) {
    if (googleKullan) return _googleHaritasi(context);
    return LayoutBuilder(builder: (context, olcu) {
      final boyut = olcu.biggest;
      if (olcek == null || sonBoyut != boyut) _sigdir(boyut);
      sonBoyut = boyut;
      final ressam = AnimatedBuilder(
        animation: cizim,
        builder: (context, _) => CustomPaint(
          size: boyut,
          painter: _AtlasRessami(
            koyu: Tema.koyu(context),
            mekanlar: widget.mekanlar,
            ekNoktalar: widget.ekNoktalar,
            rota: widget.rota,
            secili: widget.secili,
            konum: widget.konum,
            ilerleme: Curves.easeOutCubic.transform(cizim.value),
            ekrana: (e, b) => _ekrana(e, b, boyut),
            olcek: olcek!,
            merkezEnlem: merkezEnlem!,
            kenar: widget.kenarBosluk,
            sade: widget.sade,
          ),
        ),
      );
      if (!widget.etkilesimli) return ClipRect(child: ressam);
      return ClipRect(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) {
            final m = _dokunulan(d.localPosition, boyut);
            if (m != null) {
              widget.onSec?.call(m);
            } else {
              widget.onBosTikla?.call();
            }
          },
          onDoubleTapDown: (d) => setState(() => _yakinlastir(2, d.localPosition, boyut)),
          onDoubleTap: () {},
          onScaleStart: (d) {
            _basOlcek = olcek;
            _basOdak = d.localFocalPoint;
          },
          onScaleUpdate: (d) => setState(() {
            _kaydir(d.localFocalPoint - _basOdak!);
            _basOdak = d.localFocalPoint;
            if (d.scale != 1) _yakinlastir(_basOlcek! * d.scale / olcek!, d.localFocalPoint, boyut);
          }),
          child: Listener(
            // fare tekerleği ile yakınlaştırma (web/masaüstü)
            onPointerSignal: (s) {
              if (s is PointerScrollEvent) {
                setState(() => _yakinlastir(s.scrollDelta.dy > 0 ? 0.85 : 1.18, s.localPosition, boyut));
              }
            },
            child: ressam,
          ),
        ),
      );
    });
  }

  // ---------------------------------------------------------------- Google
  static const _haritaStili = '''[
{"elementType":"geometry","stylers":[{"color":"#f6f6f9"}]},
{"elementType":"labels.icon","stylers":[{"visibility":"off"}]},
{"elementType":"labels.text.fill","stylers":[{"color":"#6c6a7a"}]},
{"elementType":"labels.text.stroke","stylers":[{"color":"#ffffff"}]},
{"featureType":"poi","stylers":[{"visibility":"off"}]},
{"featureType":"transit","stylers":[{"visibility":"off"}]},
{"featureType":"road","elementType":"geometry","stylers":[{"color":"#ffffff"}]},
{"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#e2e1ea"}]},
{"featureType":"landscape.natural","elementType":"geometry","stylers":[{"color":"#efeff4"}]},
{"featureType":"water","elementType":"geometry","stylers":[{"color":"#e1e0ea"}]}
]''';

  static const _koyuStil = '''[
{"elementType":"geometry","stylers":[{"color":"#17171e"}]},
{"elementType":"labels.icon","stylers":[{"visibility":"off"}]},
{"elementType":"labels.text.fill","stylers":[{"color":"#9a98a8"}]},
{"elementType":"labels.text.stroke","stylers":[{"color":"#0d0d12"}]},
{"featureType":"poi","stylers":[{"visibility":"off"}]},
{"featureType":"transit","stylers":[{"visibility":"off"}]},
{"featureType":"road","elementType":"geometry","stylers":[{"color":"#26262f"}]},
{"featureType":"road.highway","elementType":"geometry","stylers":[{"color":"#30303b"}]},
{"featureType":"water","elementType":"geometry","stylers":[{"color":"#0a0a0e"}]}
]''';

  Future<void> _googleIsaretleriniHazirla() async {
    final oran = MediaQuery.maybeDevicePixelRatioOf(context) ?? 2;
    final liste = widget.mekanlar;
    for (var i = 0; i < liste.length; i++) {
      final tur = _tur(i, liste.length);
      for (final sec in [false, true]) {
        final anahtar = '$tur-${i + 1}-$sec';
        if (isaretler.containsKey(anahtar)) continue;
        final bayt = await _isaretResmi(tur, i + 1, sec, oran);
        isaretler[anahtar] = gm.BitmapDescriptor.bytes(bayt, imagePixelRatio: oran);
      }
    }
    if (mounted) setState(() {});
  }

  String _tur(int i, int n) {
    if (!widget.rota) return 'nokta';
    if (i == 0) return 'baslangic';
    if (i == n - 1) return 'bitis';
    return 'ara';
  }

  void _googleSigdir() {
    final g = google;
    final n = tumNoktalar;
    if (g == null || n.isEmpty) return;
    if (widget.turkiyeGorunumu) {
      g.animateCamera(gm.CameraUpdate.newLatLngBounds(
          gm.LatLngBounds(southwest: const gm.LatLng(35.8, 25.9), northeast: const gm.LatLng(42.2, 44.8)), 0));
      return;
    }
    if (n.length == 1) {
      g.animateCamera(gm.CameraUpdate.newLatLngZoom(gm.LatLng(n.first.enlem, n.first.boylam), 14));
      return;
    }
    g.animateCamera(gm.CameraUpdate.newLatLngBounds(
      gm.LatLngBounds(
        southwest: gm.LatLng(n.map((e) => e.enlem).reduce(min), n.map((e) => e.boylam).reduce(min)),
        northeast: gm.LatLng(n.map((e) => e.enlem).reduce(max), n.map((e) => e.boylam).reduce(max)),
      ),
      40,
    ));
  }

  Widget _googleHaritasi(BuildContext context) {
    final liste = widget.mekanlar;
    final vurgu = Tema.vurgu(context);
    return AnimatedBuilder(
      animation: cizim,
      builder: (context, _) {
        final t = Curves.easeOutCubic.transform(cizim.value);
        return gm.GoogleMap(
          initialCameraPosition: const gm.CameraPosition(target: gm.LatLng(39.0, 35.0), zoom: 5.2),
          style: Tema.koyu(context) ? _koyuStil : _haritaStili,
          padding: widget.kenarBosluk,
          myLocationEnabled: widget.konum != null,
          myLocationButtonEnabled: false,
          mapToolbarEnabled: false,
          zoomControlsEnabled: false,
          compassEnabled: false,
          rotateGesturesEnabled: false,
          tiltGesturesEnabled: false,
          scrollGesturesEnabled: widget.etkilesimli,
          zoomGesturesEnabled: widget.etkilesimli,
          onTap: (_) => widget.onBosTikla?.call(),
          markers: {
            for (var i = 0; i < liste.length; i++)
              gm.Marker(
                markerId: gm.MarkerId(liste[i].id),
                position: gm.LatLng(liste[i].enlem, liste[i].boylam),
                anchor: const Offset(0.5, 0.5),
                zIndexInt: liste[i] == widget.secili ? 2 : 1,
                icon: isaretler['${_tur(i, liste.length)}-${i + 1}-${liste[i] == widget.secili}'] ??
                    gm.BitmapDescriptor.defaultMarker,
                onTap: () => widget.onSec?.call(liste[i]),
              ),
          },
          polylines: {
            if ((widget.rota && liste.length > 1) || widget.ekNoktalar.isNotEmpty)
              gm.Polyline(
                polylineId: const gm.PolylineId('rota'),
                color: vurgu,
                width: 5,
                jointType: gm.JointType.round,
                startCap: gm.Cap.roundCap,
                endCap: gm.Cap.roundCap,
                points: [for (final p in _kismiCizgi(tumNoktalarSirali(), t)) gm.LatLng(p.enlem, p.boylam)],
              ),
          },
          onMapCreated: (c) {
            google = c;
            _googleSigdir();
          },
        );
      },
    );
  }

  List<Nokta> tumNoktalarSirali() => [
        ...widget.ekNoktalar.take(1),
        for (final m in widget.mekanlar) (enlem: m.enlem, boylam: m.boylam),
        ...widget.ekNoktalar.skip(1),
      ];

  // Rota çizgisinin animasyon sırasında görünen kısmı (t: 0..1)
  static List<Nokta> _kismiCizgi(List<Nokta> n, double t) {
    if (n.length < 2 || t >= 1) return n;
    final parcalar = [for (var i = 1; i < n.length; i++) _uz(n[i - 1], n[i])];
    final toplam = parcalar.fold<double>(0, (a, b) => a + b);
    var kalan = toplam * t;
    final sonuc = <Nokta>[n.first];
    for (var i = 1; i < n.length; i++) {
      if (kalan >= parcalar[i - 1]) {
        sonuc.add(n[i]);
        kalan -= parcalar[i - 1];
      } else {
        final o = parcalar[i - 1] == 0 ? 0 : kalan / parcalar[i - 1];
        sonuc.add((
          enlem: n[i - 1].enlem + (n[i].enlem - n[i - 1].enlem) * o,
          boylam: n[i - 1].boylam + (n[i].boylam - n[i - 1].boylam) * o,
        ));
        break;
      }
    }
    return sonuc;
  }

  static double _uz(Nokta a, Nokta b) => sqrt(pow(a.enlem - b.enlem, 2) + pow(a.boylam - b.boylam, 2));

  // Google haritası için işaret resmi (çevrimdışı çizimle aynı görünüm)
  Future<Uint8List> _isaretResmi(String tur, int no, bool secili, double oran) async {
    const boyut = 44.0;
    final kayit = ui.PictureRecorder();
    final c = Canvas(kayit)..scale(oran);
    _AtlasRessami.isaretCiz(c, const Offset(boyut / 2, boyut / 2), tur, no, secili, false);
    final resim = await kayit.endRecording().toImage((boyut * oran).round(), (boyut * oran).round());
    final veri = await resim.toByteData(format: ui.ImageByteFormat.png);
    return veri!.buffer.asUint8List();
  }
}

class _AtlasRessami extends CustomPainter {
  final bool koyu;
  final List<Mekan> mekanlar;
  final List<Nokta> ekNoktalar;
  final bool rota;
  final Mekan? secili;
  final Nokta? konum;
  final double ilerleme;
  final Offset Function(double, double) ekrana;
  final double olcek;
  final double merkezEnlem;
  final EdgeInsets kenar;
  final bool sade;

  _AtlasRessami({
    required this.koyu,
    required this.mekanlar,
    required this.ekNoktalar,
    required this.rota,
    required this.secili,
    required this.konum,
    required this.ilerleme,
    required this.ekrana,
    required this.olcek,
    required this.merkezEnlem,
    required this.kenar,
    this.sade = false,
  });

  static const List<List<double>> _turkiye = [
    [41.85, 26.35], [41.95, 27.6], [41.25, 28.9], [41.2, 29.9], [41.1, 31.3], [41.6, 32.4],
    [42.05, 33.6], [42.05, 35.2], [41.6, 36.2], [41.3, 37.2], [40.95, 38.4], [41.0, 39.8],
    [41.5, 41.5], [41.55, 42.6], [41.15, 43.4], [40.6, 43.7], [40.0, 44.6], [39.4, 44.4],
    [38.3, 44.3], [37.6, 44.6], [37.15, 44.2], [37.1, 42.6], [36.9, 41.0], [36.8, 39.5],
    [36.7, 38.0], [36.75, 37.0], [36.2, 36.7], [35.9, 36.15], [36.6, 35.6], [36.8, 34.6],
    [36.15, 33.3], [36.2, 32.3], [36.85, 30.6], [36.3, 30.0], [36.55, 28.6], [37.0, 27.4],
    [38.0, 26.9], [38.4, 26.3], [39.2, 26.7], [39.6, 26.1], [40.1, 26.2], [40.6, 26.05], [41.3, 26.3],
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final deniz = koyu ? Tema.geceDeniz : Tema.deniz;
    final kara = koyu ? Tema.geceYuzey : Tema.kagitAcik;
    final cizgi = koyu ? Tema.geceCizgi : Tema.cizgi;
    final metin = koyu ? Tema.geceSoluk : Tema.solukMurekkep;
    final vurgu = koyu ? Tema.geceKiremit : Tema.kiremit;

    canvas.drawRect(Offset.zero & size, Paint()..color = deniz);

    // Kara
    final kiyi = Path();
    for (var i = 0; i < _turkiye.length; i++) {
      final p = ekrana(_turkiye[i][0], _turkiye[i][1]);
      i == 0 ? kiyi.moveTo(p.dx, p.dy) : kiyi.lineTo(p.dx, p.dy);
    }
    kiyi.close();
    canvas.drawPath(kiyi, Paint()..color = kara);
    canvas.drawPath(kiyi, Paint()..color = cizgi..style = PaintingStyle.stroke..strokeWidth = 1);

    // Küçük önizlemelerde (liste satırı, kapak) ızgara yazıları ve ölçek kalabalık yapar
    final kucuk = sade || size.shortestSide < 130;
    final etiketli = !sade && size.height >= 240 && size.width >= 240;
    _izgara(canvas, size, cizgi, metin, etiketli);
    if (etiketli) _olcekCubugu(canvas, size, metin);

    // Rota çizgisi
    final sirali = <Offset>[
      if (ekNoktalar.isNotEmpty) ekrana(ekNoktalar.first.enlem, ekNoktalar.first.boylam),
      for (final m in mekanlar) ekrana(m.enlem, m.boylam),
      if (ekNoktalar.length > 1) ekrana(ekNoktalar[1].enlem, ekNoktalar[1].boylam),
    ];
    if ((rota || ekNoktalar.isNotEmpty) && sirali.length > 1) {
      final yol = Path()..moveTo(sirali.first.dx, sirali.first.dy);
      for (final p in sirali.skip(1)) {
        yol.lineTo(p.dx, p.dy);
      }
      final kalem = Paint()
        ..color = vurgu
        ..style = PaintingStyle.stroke
        ..strokeWidth = kucuk ? 2.5 : 3.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      // alttaki ince kağıt rengi kontur: çizgi haritadan ayrışsın
      final kontur = Paint()
        ..color = kara
        ..style = PaintingStyle.stroke
        ..strokeWidth = kucuk ? 5 : 7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
      for (final metrik in yol.computeMetrics()) {
        final parca = metrik.extractPath(0, metrik.length * ilerleme);
        canvas.drawPath(parca, kontur);
        canvas.drawPath(parca, kalem);
      }
      // seçili durağa gelen bölüm kalın
      final si = secili == null ? -1 : mekanlar.indexOf(secili!);
      if (rota && si > 0 && ilerleme >= 1) {
        canvas.drawLine(sirali[si - 1], sirali[si], kalem..strokeWidth = 6.5);
      }
    }

    // Konumum
    if (konum != null) {
      final p = ekrana(konum!.enlem, konum!.boylam);
      canvas.drawCircle(p, 14, Paint()..color = const Color(0x332F6FDB));
      canvas.drawCircle(p, 6.5, Paint()..color = Colors.white);
      canvas.drawCircle(p, 4.5, Paint()..color = const Color(0xFF2F6FDB));
    }
    // Mesafe ekranındaki mekan olmayan uç noktalar
    for (final n in ekNoktalar) {
      isaretCiz(canvas, ekrana(n.enlem, n.boylam), 'baslangic', 0, false, koyu);
    }

    _yerlesik.clear();
    // İşaretler (seçili en üstte)
    final sira = [for (var i = 0; i < mekanlar.length; i++) i]..sort((a, b) {
        final sa = mekanlar[a] == secili ? 1 : 0, sb = mekanlar[b] == secili ? 1 : 0;
        return sa - sb;
      });
    for (final i in sira) {
      final m = mekanlar[i];
      final tur = !rota ? 'nokta' : (i == 0 ? 'baslangic' : (i == mekanlar.length - 1 ? 'bitis' : 'ara'));
      final p = ekrana(m.enlem, m.boylam);
      if (p.dx < -20 || p.dy < -20 || p.dx > size.width + 20 || p.dy > size.height + 20) continue;
      if (kucuk) {
        // küçük önizleme: sadece başlangıç ve bitiş belirgin, ara duraklar nokta
        final r = tur == 'ara' || tur == 'nokta' ? 3.0 : 4.5;
        canvas.drawCircle(p, r + 1.5, Paint()..color = kara);
        canvas.drawCircle(p, r, Paint()..color = tur == 'bitis' ? vurgu : (koyu ? Tema.geceMetin : Tema.murekkep));
        continue;
      }
      isaretCiz(canvas, p, tur, i + 1, m == secili, koyu);
      if (m == secili) {
        _etiket(canvas, p, m.ad, size);
      } else if (rota && etiketli) {
        _durakAdi(canvas, p, m.ad, size);
      }
    }
  }

  // İşaret çizimi (Google haritasındaki resimler de bununla üretiliyor)
  static void isaretCiz(Canvas c, Offset p, String tur, int no, bool secili, bool koyu) {
    final vurgu = koyu ? Tema.geceKiremit : Tema.kiremit;
    final murekkep = koyu ? Tema.geceMetin : Tema.murekkep;
    final kagit = koyu ? Tema.geceYuzey : Tema.kagitAcik;
    if (secili) c.drawCircle(p, 19, Paint()..color = vurgu.withAlpha(46));
    switch (tur) {
      case 'baslangic':
        c.drawCircle(p, 9, Paint()..color = kagit);
        c.drawCircle(p, 7.5, Paint()..color = secili ? vurgu : murekkep..style = PaintingStyle.stroke..strokeWidth = 3);
        c.drawCircle(p, 2.5, Paint()..color = secili ? vurgu : murekkep);
      case 'bitis':
        c.drawCircle(p, 10, Paint()..color = kagit);
        c.drawCircle(p, 8, Paint()..color = vurgu);
        c.drawCircle(p, 3, Paint()..color = kagit);
      case 'ara':
        c.drawCircle(p, 11, Paint()..color = secili ? vurgu : kagit);
        c.drawCircle(p, 11, Paint()..color = secili ? vurgu : murekkep..style = PaintingStyle.stroke..strokeWidth = 1.6);
        final tp = TextPainter(
          text: TextSpan(
            text: '$no',
            style: TextStyle(
              fontFamily: Tema.sans,
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: secili ? Colors.white : murekkep,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(c, p - Offset(tp.width / 2, tp.height / 2));
      default: // rota dışı noktalar
        c.drawCircle(p, secili ? 9 : 6.5, Paint()..color = kagit);
        c.drawCircle(p, secili ? 7 : 4.5, Paint()..color = secili ? vurgu : murekkep);
    }
  }

  void _etiket(Canvas c, Offset p, String ad, Size size) {
    final tp = TextPainter(
      text: TextSpan(
        text: ad,
        style: TextStyle(
          fontFamily: Tema.sans,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          color: koyu ? Tema.geceMetin : Tema.murekkep,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: 180);
    final w = tp.width + 16, h = tp.height + 8;
    var x = p.dx - w / 2;
    x = x.clamp(6.0, size.width - w - 6);
    final y = p.dy - 22 - h;
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), const Radius.circular(4));
    c.drawRRect(r, Paint()..color = koyu ? Tema.geceYuzey : Tema.kagitAcik);
    c.drawRRect(r, Paint()..color = koyu ? Tema.geceCizgi : Tema.cizgi..style = PaintingStyle.stroke);
    tp.paint(c, Offset(x + 8, y + 4));
  }

  // Yazılmış durak adlarının kapladığı alanlar (üst üste binmesin diye)
  final List<Rect> _yerlesik = [];

  // Rota duraklarının adı: önce sağa, sığmazsa sola; ikisi de doluysa yazılmaz
  void _durakAdi(Canvas c, Offset p, String ad, Size size) {
    final tp = TextPainter(
      text: TextSpan(
        text: ad,
        style: TextStyle(
          fontFamily: Tema.sans,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
          color: koyu ? Tema.geceMetin : Tema.murekkep,
          shadows: [Shadow(color: koyu ? Tema.geceDeniz : Tema.kagitAcik, blurRadius: 3)],
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: 130);
    // isaret çevresi de dolu sayılır
    final isaretler = [for (final m in mekanlar) Rect.fromCircle(center: ekrana(m.enlem, m.boylam), radius: 11)];
    for (final dx in [15.0, -15.0 - tp.width]) {
      final r = Rect.fromLTWH(p.dx + dx, p.dy - tp.height / 2, tp.width, tp.height);
      final tasiyor = r.left < 4 || r.right > size.width - 4;
      final cakisiyor = _yerlesik.any((y) => y.overlaps(r)) ||
          isaretler.any((y) => y.overlaps(r) && !y.contains(p));
      if (!tasiyor && !cakisiyor) {
        tp.paint(c, r.topLeft);
        _yerlesik.add(r.inflate(2));
        return;
      }
    }
  }

  // Enlem-boylam ızgarası: atlas hissi ve konum referansı
  void _izgara(Canvas c, Size size, Color cizgi, Color metin, bool etiketli) {
    final adimlar = [10.0, 5.0, 2.0, 1.0, 0.5, 0.2, 0.1, 0.05, 0.02, 0.01, 0.005];
    final derecePx = olcek; // 1 derece enlem
    final adim = adimlar.firstWhere((a) => a * derecePx < 150, orElse: () => 0.005);
    final kalem = Paint()
      ..color = cizgi.withAlpha(150)
      ..strokeWidth = 0.7;
    final ust = kenar.top + 4;
    // enlem çizgileri
    final ustEnlem = merkezEnlem + (size.height / 2) / derecePx + adim;
    final altEnlem = merkezEnlem - (size.height / 2) / derecePx - adim;
    for (var e = (altEnlem / adim).floorToDouble() * adim; e <= ustEnlem; e += adim) {
      final y = ekrana(e, 30).dy;
      c.drawLine(Offset(0, y), Offset(size.width, y), kalem);
      if (etiketli && y > kenar.top + 18 && y < size.height - kenar.bottom - 6) {
        _kucukYazi(c, '${_derece(e)}K', Offset(size.width - 40, y - 13), metin);
      }
    }
    // boylam çizgileri
    final sol = _boylamAt(0, size), sag = _boylamAt(size.width, size);
    for (var b = (sol / adim).floorToDouble() * adim; b <= sag + adim; b += adim) {
      final x = ekrana(merkezEnlem, b).dx;
      c.drawLine(Offset(x, 0), Offset(x, size.height), kalem);
      if (etiketli && x > 8 && x < size.width - 60) _kucukYazi(c, '${_derece(b)}D', Offset(x + 4, ust), metin);
    }
  }

  double _boylamAt(double x, Size size) {
    final a = ekrana(merkezEnlem, 30).dx, b = ekrana(merkezEnlem, 31).dx;
    return 30 + (x - a) / (b - a);
  }

  String _derece(double d) {
    final s = d.abs() >= 1 && d == d.roundToDouble() ? d.toStringAsFixed(0) : d.toStringAsFixed(2);
    return '${s.replaceAll('.', ',')}°';
  }

  void _kucukYazi(Canvas c, String y, Offset o, Color renk) {
    TextPainter(
      text: TextSpan(
        text: y,
        style: TextStyle(fontFamily: Tema.sans, fontSize: 9.5, color: renk, fontFeatures: const [FontFeature.tabularFigures()]),
      ),
      textDirection: TextDirection.ltr,
    )
      ..layout()
      ..paint(c, o);
  }

  // Ölçek çubuğu (sol altta): ekrandaki uzunluğun km karşılığı
  void _olcekCubugu(Canvas c, Size size, Color renk) {
    final kmPx = olcek / 111.32; // 1 km kaç piksel (enlem yönünde)
    final adaylar = [0.1, 0.2, 0.5, 1.0, 2.0, 5.0, 10.0, 20.0, 50.0, 100.0, 200.0, 500.0];
    final km = adaylar.lastWhere((k) => k * kmPx <= 90, orElse: () => 0.1);
    final w = km * kmPx;
    final y = size.height - kenar.bottom - 14;
    const x = 14.0;
    final k = Paint()
      ..color = renk
      ..strokeWidth = 1.2;
    c.drawLine(Offset(x, y), Offset(x + w, y), k);
    c.drawLine(Offset(x, y - 4), Offset(x, y + 1), k);
    c.drawLine(Offset(x + w, y - 4), Offset(x + w, y + 1), k);
    _kucukYazi(c, km < 1 ? '${(km * 1000).round()} m' : '${km.toStringAsFixed(0)} km', Offset(x + w + 6, y - 7), renk);
  }

  @override
  bool shouldRepaint(covariant _AtlasRessami e) => true;
}

// Listelerde haritadaki işaretin aynısını göstermek için (başlangıç / ara / bitiş)
class DurakIsareti extends StatelessWidget {
  final String tur; // 'baslangic', 'ara', 'bitis', 'nokta'
  final int no;
  final bool secili;
  const DurakIsareti({super.key, required this.tur, required this.no, this.secili = false});

  static String turu(int i, int n) => i == 0 ? 'baslangic' : (i == n - 1 ? 'bitis' : 'ara');

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 26,
        height: 26,
        child: CustomPaint(
          painter: _IsaretRessami(tur, no, secili, Tema.koyu(context)),
        ),
      );
}

class _IsaretRessami extends CustomPainter {
  final String tur;
  final int no;
  final bool secili, koyu;
  _IsaretRessami(this.tur, this.no, this.secili, this.koyu);

  @override
  void paint(Canvas canvas, Size size) =>
      _AtlasRessami.isaretCiz(canvas, size.center(Offset.zero), tur, no, false, koyu);

  @override
  bool shouldRepaint(covariant _IsaretRessami e) => e.tur != tur || e.no != no || e.koyu != koyu;
}
