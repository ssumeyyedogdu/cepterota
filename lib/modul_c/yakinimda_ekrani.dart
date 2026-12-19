import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ortak/animasyon.dart';
import '../ortak/ikonlar.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'ag_gorsel.dart';
import 'il_ekranlari.dart';
import 'iller.dart';
import 'konum_durumu.dart';
import 'mesafe_hesapla.dart';

// MODÜL C (Sümeyye Doğdu) - Yakınımda
//
// GPS konumunun çevresindeki gerçek yerler (81 il verisi, OpenStreetMap /
// Wikidata): üstte dönen radar, yerler radarda yönlerine ve uzaklıklarına
// göre nokta olarak görünür. Ekran açıkken konum canlı takip edilir;
// yürüdükçe mesafeler ve sıralama kendiliğinden güncellenir.
// Mesafeler kuş uçuşudur; yürüme süresi 4,5 km/sa ile tahmindir.
class YakinimdaEkrani extends StatefulWidget {
  final bool canli; // false: GPS istenmez (ekran görüntüsü testleri)
  const YakinimdaEkrani({super.key, this.canli = true});

  @override
  State<YakinimdaEkrani> createState() => _YakinimdaEkraniState();
}

typedef _Yakin = ({Yer yer, double km, double yon});

class _YakinimdaEkraniState extends State<YakinimdaEkrani> {
  late final KonumDurumu _konum = context.read<KonumDurumu>();
  List<Yer>? _tum;
  Map<String, String> _ilAdi = {};
  String _kategori = 'tumu';
  double? _yaricap; // km
  String _anahtar = '';
  List<_Yakin> _sonuc = const [];
  int _toplam = 0; // yarıçap içindeki tüm yerler (listede en yakın 80'i)

  static const _kategoriler = [
    ('tumu', 'Tümü'),
    ('tarihi', 'Tarihî'),
    ('muze', 'Müze'),
    ('gezilecek', 'Gezilecek'),
    ('kafe', 'Kafe'),
    ('yemek', 'Yemek'),
  ];
  static const _yaricaplar = [0.5, 1.0, 3.0, 10.0, 25.0];

  @override
  void initState() {
    super.initState();
    _yukle();
    if (widget.canli) {
      final eski = _konum.zaman == null || DateTime.now().difference(_konum.zaman!).inMinutes > 2;
      if (!_konum.konumVar || eski || _konum.manuel) _konum.konumAl();
      _konum.takibiBaslat();
    }
  }

  Future<void> _yukle() async {
    final iller = await IlVerisi.iller();
    final tum = await IlVerisi.tumYerler();
    if (!mounted) return;
    setState(() {
      _ilAdi = {for (final i in iller) i.plaka: i.ad};
      _tum = tum;
    });
  }

  @override
  void dispose() {
    if (widget.canli) _konum.takibiDurdur();
    super.dispose();
  }

  bool _uyar(Yer y) => switch (_kategori) {
        'tumu' => true,
        'yemek' => y.kategori == 'restoran' || y.kategori == 'lokanta',
        _ => y.kategori == _kategori,
      };

  // Konum ~20 m değişmedikçe yeniden hesaplanmaz
  void _hesapla(KonumDurumu k) {
    final tum = _tum;
    if (tum == null || !k.konumVar) return;
    final e = k.enlem!, b = k.boylam!;
    final anahtar = '${(e * 5000).round()}_${(b * 5000).round()}_${_kategori}_$_yaricap';
    if (anahtar == _anahtar) return;
    _anahtar = anahtar;
    final hepsi = <_Yakin>[];
    for (final y in tum) {
      if ((y.enlem - e).abs() > 0.24 || (y.boylam - b).abs() > 0.32) continue; // ~25 km kutu
      if (!_uyar(y)) continue;
      final km = mesafeHesapla(e, b, y.enlem, y.boylam);
      if (km <= 25) hepsi.add((yer: y, km: km, yon: yonAcisi(e, b, y.enlem, y.boylam)));
    }
    hepsi.sort((a, c) => a.km.compareTo(c.km));
    // İlk açılışta en az 8 yer gösteren en küçük yarıçap seçilir
    _yaricap ??= _yaricaplar.firstWhere((r) => hepsi.where((h) => h.km <= r).length >= 8, orElse: () => 25);
    final icinde = hepsi.where((h) => h.km <= _yaricap!).toList();
    _toplam = icinde.length;
    _sonuc = icinde.take(80).toList();
  }

  void _ac(Yer y) => Navigator.of(context)
      .push(MaterialPageRoute(builder: (_) => YerDetayEkrani(yer: y, ilAdi: _ilAdi[y.plaka] ?? '')));

  @override
  Widget build(BuildContext context) {
    final k = context.watch<KonumDurumu>();
    _hesapla(k);
    final ust = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: Renk.kum,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(child: _Baslik(konum: k, yakinlar: _sonuc, toplam: _toplam, yaricap: _yaricap ?? 3, ust: ust)),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 54,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                children: [
                  for (final (i, (id, ad)) in _kategoriler.indexed)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Belir(
                        sira: i,
                        yon: Axis.horizontal,
                        child: Cip(ad,
                            secili: _kategori == id,
                            yukseklik: 36,
                            yaziBoyutu: 13.5,
                            on: id == 'tumu'
                                ? null
                                : Ikon(kategoriGorunumu(id == 'yemek' ? 'lokanta' : id).ikon,
                                    boyut: 15, renk: _kategori == id ? Colors.white : Renk.soluk),
                            onTap: () => setState(() {
                                  _kategori = id;
                                  _anahtar = '';
                                })),
                      ),
                    ),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 6),
              child: Row(children: [
                Text('Yarıçap', style: Yazi.metin(13, agirlik: 700, renk: Renk.soluk)),
                const SizedBox(width: 10),
                Expanded(
                  child: SegmentedButtonYerine(
                    secenekler: [for (final r in _yaricaplar) _yaricapYazisi(r)],
                    secili: _yaricaplar.indexOf(_yaricap ?? 3),
                    onSec: (i) => setState(() {
                      _yaricap = _yaricaplar[i];
                      _anahtar = '';
                    }),
                  ),
                ),
              ]),
            ),
          ),
          ..._govde(k),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }

  List<Widget> _govde(KonumDurumu k) {
    Widget bilgi(String ikon, String baslik, String metin, {Widget? eylem}) => SliverToBoxAdapter(
          child: Belir(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 40, 32, 0),
              child: Column(children: [
                Ikon(ikon, boyut: 34, renk: Renk.kobalt),
                const SizedBox(height: 12),
                Text(baslik, textAlign: TextAlign.center, style: Yazi.baslik(19, renk: Renk.gece)),
                const SizedBox(height: 6),
                Text(metin, textAlign: TextAlign.center, style: Yazi.metin(14, satir: 20, renk: Renk.soluk)),
                if (eylem != null) ...[const SizedBox(height: 16), eylem],
              ]),
            ),
          ),
        );

    if (!k.konumVar) {
      if (k.hata != null) {
        return [
          bilgi(Ikonlar.uyari, 'Konum alınamadı', k.hata!,
              eylem: AnaButon('Tekrar dene', onTap: k.konumAl)),
        ];
      }
      return [bilgi(Ikonlar.hedef, 'Konumun bulunuyor…', 'GPS sinyali açık alanda daha hızlı alınır.')];
    }
    if (_tum == null) {
      return [const SliverPadding(padding: EdgeInsets.fromLTRB(20, 10, 20, 0), sliver: SliverToBoxAdapter(child: IskeletListe()))];
    }
    if (_sonuc.isEmpty) {
      final r = _yaricap ?? 3;
      final sonraki = _yaricaplar.where((x) => x > r).firstOrNull;
      return [
        bilgi(Ikonlar.pusula, '${_yaricapYazisi(r)} içinde yer yok',
            'Bu kategoride kayıtlı yer bulunamadı. Yarıçapı genişletebilir ya da başka kategori seçebilirsin.',
            eylem: sonraki == null
                ? null
                : IkincilButon('${_yaricapYazisi(sonraki)} çapına genişlet',
                    onTap: () => setState(() {
                          _yaricap = sonraki;
                          _anahtar = '';
                        }))),
      ];
    }
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
        sliver: SliverList.builder(
          itemCount: _sonuc.length,
          itemBuilder: (_, i) => Belir(
            key: ValueKey('${_sonuc[i].yer.id}$_kategori$_yaricap'),
            sira: i,
            aralik: const Duration(milliseconds: 55),
            child: _YakinSatiri(
              y: _sonuc[i],
              hareketYonu: k.yon,
              ilAdi: _ilAdi[_sonuc[i].yer.plaka],
              onTap: () => _ac(_sonuc[i].yer),
            ),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
          child: Text(
            'Mesafeler kuş uçuşudur; yürüme süreleri 4,5 km/sa ile tahmindir. '
            'Yer bilgileri: © OpenStreetMap katkıcıları · Wikidata',
            textAlign: TextAlign.center,
            style: Yazi.metin(11.5, satir: 16, renk: Renk.soluk),
          ),
        ),
      ),
    ];
  }
}

String _yaricapYazisi(double km) => km < 1 ? '${(km * 1000).round()} m' : '${km.round()} km';

// Küçük, kendi yazdığımız bölümlü seçici (1 / 3 / 10 / 25 km); seçili parça kayarak gider
class SegmentedButtonYerine extends StatelessWidget {
  final List<String> secenekler;
  final int secili;
  final ValueChanged<int> onSec;
  const SegmentedButtonYerine({super.key, required this.secenekler, required this.secili, required this.onSec});

  @override
  Widget build(BuildContext context) => Container(
        height: 36,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: Renk.kumKart, borderRadius: BorderRadius.circular(12)),
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth / secenekler.length;
          return Stack(children: [
            AnimatedPositioned(
              duration: const Duration(milliseconds: 420),
              curve: Curves.easeOutBack,
              left: w * math.max(secili, 0),
              top: 0,
              bottom: 0,
              width: w,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Renk.yuzey,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: const [BoxShadow(color: Color(0x22000000), blurRadius: 8, offset: Offset(0, 2))],
                ),
              ),
            ),
            Row(children: [
              for (final (i, s) in secenekler.indexed)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onSec(i),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 250),
                        style: Yazi.metin(13, agirlik: i == secili ? 800 : 600, renk: i == secili ? Renk.gece : Renk.soluk),
                        child: Text(s),
                      ),
                    ),
                  ),
                ),
            ]),
          ]);
        }),
      );
}

// ------------------------------------------------------------- Radar başlığı

class _Baslik extends StatelessWidget {
  final KonumDurumu konum;
  final List<_Yakin> yakinlar;
  final int toplam;
  final double yaricap;
  final double ust;
  const _Baslik(
      {required this.konum, required this.yakinlar, required this.toplam, required this.yaricap, required this.ust});

  static const _zemin1 = Color(0xFF14161C);
  static const _zemin2 = Color(0xFF2B1518);
  static const _vurgu = Color(0xFFFF6267);

  @override
  Widget build(BuildContext context) {
    final k = konum;
    final bolge = k.bolgeYazisi;
    final alt = [
      if (k.dogrulukYazisi.isNotEmpty) k.dogrulukYazisi,
      if (k.zaman != null && !k.manuel) _ne(k.zaman!),
    ].join(' · ');
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [_zemin1, _zemin2]),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
      ),
      padding: EdgeInsets.fromLTRB(16, ust + 6, 16, 20),
      child: Column(children: [
        Row(children: [
          CamButon(Ikonlar.geri, etiket: 'Geri', onTap: () => Navigator.of(context).maybePop()),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Yakınımda', style: Yazi.baslik(24, renk: Colors.white)),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 400),
                child: Text(
                  k.yukleniyor && !k.konumVar ? 'Konum alınıyor…' : (bolge ?? (k.konumVar ? 'Konumun bulundu' : '')),
                  key: ValueKey(bolge),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Yazi.metin(14, agirlik: 600, renk: Colors.white.withValues(alpha: .78)),
                ),
              ),
            ]),
          ),
          if (k.takipte || k.yukleniyor) _CanliRozet(yukleniyor: k.yukleniyor),
        ]),
        const SizedBox(height: 14),
        SizedBox(
          height: 250,
          child: Stack(alignment: Alignment.center, children: [
            const RadarHalkasi(renk: _vurgu, boyut: 250),
            _Radar(yakinlar: yakinlar, yaricap: yaricap, konumVar: k.konumVar),
            // Merkez: sen
            Nabiz(
              genlik: .25,
              child: Container(
                width: 16,
                height: 16,
                decoration: BoxDecoration(
                  color: _vurgu,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [BoxShadow(color: Color(0x88FF6267), blurRadius: 14, spreadRadius: 2)],
                ),
              ),
            ),
            if (k.yon != null)
              Transform.rotate(
                angle: k.yon! * math.pi / 180,
                child: const Padding(
                  padding: EdgeInsets.only(bottom: 40),
                  child: Icon(Icons.navigation_rounded, color: Colors.white70, size: 18),
                ),
              ),
          ]),
        ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          _Bilgi(
            deger: k.konumVar ? SayiSayaci(toplam, stil: _Bilgi.stil) : Text('–', style: _Bilgi.stil),
            etiket: '${_yaricapYazisi(yaricap)} içinde',
          ),
          _Ayrac(),
          _Bilgi(
            deger: Text(yakinlar.isEmpty ? '–' : mesafeYazisi(yakinlar.first.km), style: _Bilgi.stil),
            etiket: 'en yakın yer',
          ),
          _Ayrac(),
          _Bilgi(
            deger: Text(k.dogrulukYazisi.isEmpty ? '–' : k.dogrulukYazisi, style: _Bilgi.stil),
            etiket: alt.contains('önce') || alt.contains('şimdi') ? 'GPS · ${alt.split(' · ').last}' : 'GPS doğruluğu',
          ),
        ]),
      ]),
    );
  }

  static String _ne(DateTime z) {
    final s = DateTime.now().difference(z).inSeconds;
    if (s < 60) return 'şimdi';
    if (s < 3600) return '${s ~/ 60} dk önce';
    return '${s ~/ 3600} sa önce';
  }
}

class _Ayrac extends StatelessWidget {
  @override
  Widget build(BuildContext context) =>
      Container(width: 1, height: 30, margin: const EdgeInsets.symmetric(horizontal: 14), color: Colors.white24);
}

class _Bilgi extends StatelessWidget {
  final Widget deger;
  final String etiket;
  const _Bilgi({required this.deger, required this.etiket});
  static TextStyle get stil => Yazi.metin(18, agirlik: 800, renk: Colors.white);

  @override
  Widget build(BuildContext context) => Column(children: [
        deger,
        const SizedBox(height: 2),
        Text(etiket, style: Yazi.metin(11.5, renk: Colors.white60)),
      ]);
}

class _CanliRozet extends StatelessWidget {
  final bool yukleniyor;
  const _CanliRozet({required this.yukleniyor});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: Colors.white12, borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Nabiz(
            genlik: .5,
            sure: const Duration(milliseconds: 700),
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                  color: yukleniyor ? const Color(0xFFF5A524) : const Color(0xFF2BC3B0), shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 6),
          Text(yukleniyor ? 'GPS' : 'Canlı', style: Yazi.metin(12, agirlik: 700, renk: Colors.white)),
        ]),
      );
}

// Dönen tarama çizgisi + yerler (kuzey yukarıda)
class _Radar extends StatefulWidget {
  final List<_Yakin> yakinlar;
  final double yaricap;
  final bool konumVar;
  const _Radar({required this.yakinlar, required this.yaricap, required this.konumVar});

  @override
  State<_Radar> createState() => _RadarState();
}

class _RadarState extends State<_Radar> with TickerProviderStateMixin {
  late final AnimationController _tarama =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 3200))..repeat();
  late final AnimationController _giris =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1100))..forward();

  @override
  void didUpdateWidget(_Radar old) {
    super.didUpdateWidget(old);
    if (old.yaricap != widget.yaricap || old.yakinlar.length != widget.yakinlar.length) _giris.forward(from: 0);
  }

  @override
  void dispose() {
    _tarama.dispose();
    _giris.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: 236,
        child: AnimatedBuilder(
          animation: Listenable.merge([_tarama, _giris]),
          builder: (_, __) => CustomPaint(
            painter: _RadarCizimi(
              t: _tarama.value,
              giris: Curves.easeOutBack.transform(_giris.value),
              yakinlar: widget.konumVar ? widget.yakinlar : const [],
              yaricap: widget.yaricap,
            ),
          ),
        ),
      );
}

class _RadarCizimi extends CustomPainter {
  final double t, giris, yaricap;
  final List<_Yakin> yakinlar;
  _RadarCizimi({required this.t, required this.giris, required this.yakinlar, required this.yaricap});

  @override
  void paint(Canvas canvas, Size s) {
    final m = s.center(Offset.zero);
    final r = s.width / 2;
    final cizgi = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white.withValues(alpha: .14)
      ..strokeWidth = 1;
    for (final o in [1.0, .66, .33]) {
      canvas.drawCircle(m, r * o, cizgi);
    }
    canvas.drawLine(m.translate(-r, 0), m.translate(r, 0), cizgi);
    canvas.drawLine(m.translate(0, -r), m.translate(0, r), cizgi);

    // Kuzey işareti
    final tp = TextPainter(
      text: TextSpan(text: 'K', style: Yazi.metin(11, agirlik: 800, renk: Colors.white70)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, m.translate(-tp.width / 2, -r - 2));

    // Tarama: arkasında sönen bir yelpaze
    final aci = t * 2 * math.pi - math.pi / 2;
    final yelpaze = Paint()
      ..shader = SweepGradient(
        startAngle: 0,
        endAngle: 2 * math.pi,
        colors: const [Color(0x00FF6267), Color(0x00FF6267), Color(0x66FF6267)],
        stops: const [0, .78, 1],
        transform: GradientRotation(aci),
      ).createShader(Rect.fromCircle(center: m, radius: r));
    canvas.drawCircle(m, r, yelpaze);
    canvas.drawLine(
      m,
      m + Offset(math.cos(aci), math.sin(aci)) * r,
      Paint()
        ..color = const Color(0xCCFF6267)
        ..strokeWidth = 2,
    );

    // Yerler: tarama geçince parlar, sonra söner
    for (final (i, y) in yakinlar.indexed) {
      final oran = (y.km / yaricap).clamp(0.0, 1.0) * giris;
      final b = (y.yon - 90) * math.pi / 180;
      final p = m + Offset(math.cos(b), math.sin(b)) * (r * 0.94 * oran);
      final fark = ((aci - b) % (2 * math.pi) + 2 * math.pi) % (2 * math.pi); // taramadan bu yana geçen açı
      final parlak = math.max(0.0, 1 - fark / (math.pi * 1.2));
      final renk = kategoriGorunumu(y.yer.kategori).renk;
      final boy = (i < 3 ? 4.6 : 3.2) + 2.2 * parlak;
      canvas.drawCircle(p, boy + 4, Paint()..color = renk.withValues(alpha: .25 * parlak));
      canvas.drawCircle(
          p,
          boy,
          Paint()
            ..color = Color.lerp(renk, Colors.white, .35 * parlak)!.withValues(alpha: .55 + .45 * parlak));
    }
  }

  @override
  bool shouldRepaint(_RadarCizimi o) => true;
}

// ------------------------------------------------------------------ Satır

class _YakinSatiri extends StatelessWidget {
  final _Yakin y;
  final double? hareketYonu;
  final String? ilAdi;
  final VoidCallback onTap;
  const _YakinSatiri({required this.y, required this.hareketYonu, required this.ilAdi, required this.onTap});

  static const _yonler = ['K', 'KD', 'D', 'GD', 'G', 'GB', 'B', 'KB'];

  @override
  Widget build(BuildContext context) {
    final yer = y.yer;
    final g = kategoriGorunumu(yer.kategori);
    // Yürürken ok gidilen yöne göre döner; dururken kuzeye göre gösterilir
    final ok = hareketYonu == null ? y.yon : y.yon - hareketYonu!;
    final yuruyus = (y.km / 4.5 * 60).round();
    final alt = [yer.tur, if (yer.ilce.isNotEmpty) yer.ilce.replaceAll(' Merkez', ' merkez')].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Dokun(
        onTap: onTap,
        etiket: '${yer.ad}, ${mesafeYazisi(y.km)}',
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Renk.yuzey,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Renk.kumCizgi),
          ),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(13),
              child: SizedBox.square(
                dimension: 58,
                child: yer.gorsel.isNotEmpty
                    ? AgGorsel(yer.gorsel, genislik: 330, yedek: _Kutu(g))
                    : _Kutu(g),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(yer.ad,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: Yazi.metin(15, agirlik: 800, renk: Renk.gece)),
                const SizedBox(height: 3),
                Text(alt, maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(12, renk: Renk.soluk)),
                if (y.km <= 3) ...[
                  const SizedBox(height: 3),
                  Row(children: [
                    Ikon(Ikonlar.ayakizi, boyut: 12, renk: Renk.turkuazYazi),
                    const SizedBox(width: 4),
                    Text('~${math.max(1, yuruyus)} dk yürüme',
                        style: Yazi.metin(11.5, agirlik: 600, renk: Renk.turkuazYazi)),
                  ]),
                ],
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text(mesafeYazisi(y.km), style: Yazi.metin(14.5, agirlik: 800, renk: Renk.gece)),
              const SizedBox(height: 4),
              Row(mainAxisSize: MainAxisSize.min, children: [
                if (hareketYonu == null)
                  Text(_yonler[((y.yon + 22.5) % 360 ~/ 45)],
                      style: Yazi.metin(11, agirlik: 700, renk: Renk.soluk)),
                const SizedBox(width: 3),
                TweenAnimationBuilder<double>(
                  tween: Tween(end: ok),
                  duration: const Duration(milliseconds: 600),
                  curve: Curves.easeOutBack,
                  builder: (_, a, child) => Transform.rotate(angle: (a - 45) * math.pi / 180, child: child),
                  child: Ikon(Ikonlar.yon, boyut: 16, renk: Renk.kobalt, dolu: true),
                ),
              ]),
            ]),
          ]),
        ),
      ),
    );
  }
}

class _Kutu extends StatelessWidget {
  final ({String ikon, Color renk}) g;
  const _Kutu(this.g);

  @override
  Widget build(BuildContext context) => Container(
        color: g.renk.withValues(alpha: .13),
        alignment: Alignment.center,
        child: Ikon(g.ikon, boyut: 24, renk: g.renk),
      );
}

// Keşfet'teki giriş kartı: küçük radar + bulunduğun yer
class YakinimdaKarti extends StatelessWidget {
  const YakinimdaKarti({super.key});

  @override
  Widget build(BuildContext context) {
    final k = context.watch<KonumDurumu>();
    final alt = k.konumVar
        ? '${k.bolgeYazisi ?? 'Konumun'} çevresindeki tarihî yerler, müzeler ve kafeler'
        : 'Çevrendeki tarihî yerler, müzeler ve kafeler · canlı GPS';
    return Dokun(
      etiket: 'Yakınımda',
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const YakinimdaEkrani())),
      child: Container(
        height: 92,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(colors: [_Baslik._zemin1, _Baslik._zemin2]),
          boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 20, offset: Offset(0, 10), spreadRadius: -6)],
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(children: [
          SizedBox(
            width: 92,
            child: Stack(alignment: Alignment.center, children: [
              const RadarHalkasi(renk: _Baslik._vurgu, boyut: 92),
              Nabiz(
                genlik: .2,
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: const BoxDecoration(color: _Baslik._vurgu, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: const Ikon(Ikonlar.hedef, boyut: 19, renk: Colors.white),
                ),
              ),
            ]),
          ),
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Yakınımda keşfet', style: Yazi.metin(16.5, agirlik: 800, renk: Colors.white)),
              const SizedBox(height: 3),
              Text(alt,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Yazi.metin(12.5, satir: 16, renk: Colors.white.withValues(alpha: .72))),
            ]),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Ikon(Ikonlar.sagOk, boyut: 20, renk: Colors.white),
          ),
        ]),
      ),
    );
  }
}
