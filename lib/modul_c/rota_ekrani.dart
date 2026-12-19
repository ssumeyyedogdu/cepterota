import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:share_plus/share_plus.dart';

import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';
import '../ortak/katalog.dart';
import '../ortak/modeller.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'atlas_harita.dart';
import 'mesafe_hesapla.dart';
import 'yol_tarifi.dart';

// MODÜL C (Sümeyye Doğdu) - Rota ekranı (tasarımdaki "07 Rota")
//
// Gezinin duraklarını haritada sırayla birleştirir ve alttaki kartta:
//  - toplam mesafe, nokta sayısı ve tahmini varış saati,
//  - üç ulaşım seçeneği (yürüyüş / toplu taşıma / araç) için süre,
//  - her durağa önceki duraktan kalan mesafe ve süre gösterilir.
// "Rotayı Başlat" bütün durakları ara nokta olarak Google Maps'e gönderir.
// Sağdaki katman düğmesi çizim harita ile gerçek harita arasında geçiş yapar.
enum Ulasim { yuruyus, topluTasima, arac }

class RotaEkrani extends StatefulWidget {
  final String baslik;
  final List<Mekan> duraklar;
  final DateTime? tarih;
  const RotaEkrani({super.key, required this.baslik, required this.duraklar, this.tarih});

  RotaEkrani.hazir(HazirRota rota, {super.key})
      : baslik = rota.tamAd,
        duraklar = rota.mekanlar,
        tarih = null;

  RotaEkrani.gezi(GeziPlani gezi, {super.key})
      : baslik = gezi.baslik,
        duraklar = [for (final id in gezi.durakIdleri) mekanBul(id)].whereType<Mekan>().toList(),
        tarih = gezi.baslangic;

  @override
  State<RotaEkrani> createState() => _RotaEkraniState();
}

// Tek bir bacak (iki durak arası) için yol mesafesi ve her ulaşım türüne süre
class _Bacak {
  final double km; // yol mesafesi (kuş uçuşu × 1,3)
  const _Bacak(this.km);

  int sure(Ulasim u) => switch (u) {
        Ulasim.yuruyus => max(1, (km / 4.5 * 60).round()),
        Ulasim.topluTasima => km < 0.8 ? max(1, (km / 4.5 * 60).round()) : (km / (km < 30 ? 18 : 60) * 60).round() + 6,
        Ulasim.arac => max(1, (km / (km < 25 ? 22 : 75) * 60).round() + 2),
      };
}

class _RotaEkraniState extends State<RotaEkrani> {
  late final List<_Bacak> bacaklar;
  late Ulasim ulasim;
  bool gercekHarita = false;
  static const _baslangicSaati = TimeOfDay(hour: 10, minute: 0);

  List<Mekan> get d => widget.duraklar;

  @override
  void initState() {
    super.initState();
    bacaklar = [
      for (var i = 1; i < d.length; i++)
        _Bacak(mesafeHesapla(d[i - 1].enlem, d[i - 1].boylam, d[i].enlem, d[i].boylam) * 1.3),
    ];
    // 6 km'den kısa rotalar yürüyüş, daha uzunları araçla başlar
    ulasim = toplamKm <= 6 ? Ulasim.yuruyus : Ulasim.arac;
  }

  double get toplamKm => bacaklar.fold(0.0, (t, b) => t + b.km);
  int sure(Ulasim u) => bacaklar.fold(0, (t, b) => t + b.sure(u));

  String saat(int dakikaSonra) {
    final t = _baslangicSaati.hour * 60 + _baslangicSaati.minute + dakikaSonra;
    final s = (t ~/ 60) % 24, dk = t % 60;
    return '${s.toString().padLeft(2, '0')}:${dk.toString().padLeft(2, '0')}';
  }

  String get gunYazisi {
    final t = widget.tarih;
    if (t == null) return 'Bugün';
    final bugun = DateUtils.dateOnly(DateTime.now());
    final fark = DateUtils.dateOnly(t).difference(bugun).inDays;
    if (fark == 0) return 'Bugün';
    if (fark == 1) return 'Yarın';
    return tarihYaz(t).split(' ').take(2).join(' ');
  }

  String km(double k) => k < 1 ? mesafeYazisi(k) : mesafeYazisi(k);

  void baslat() {
    if (d.isEmpty) return;
    final n = [for (final m in d) (enlem: m.enlem, boylam: m.boylam)];
    yolTarifiAc(
      baslangic: n.length > 1 ? n.first : null,
      hedef: n.last,
      araDuraklar: n.length > 2 ? n.sublist(1, n.length - 1) : const [],
      ulasim: switch (ulasim) {
        Ulasim.yuruyus => 'walking',
        Ulasim.topluTasima => 'transit',
        Ulasim.arac => 'driving',
      },
    );
  }

  void paylas() {
    final metin = StringBuffer('${widget.baslik}\n');
    for (var i = 0; i < d.length; i++) {
      metin.writeln('${i + 1}. ${d[i].ad}');
    }
    metin.write('${km(toplamKm)} · CepteROTA ile planlandı');
    SharePlus.instance.share(ShareParams(text: metin.toString()));
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final kayma = mq.padding.top - 54; // tasarım 54 pt durum çubuğuna göre çizildi
    final genislik = mq.size.width;
    final olcek = genislik / 393;
    final sheetUst = 418 * olcek + kayma;
    final sehirIci = toplamKm <= 6;

    return Scaffold(
      backgroundColor: const Color(0xFFCFE2F3),
      body: Stack(children: [
        // ---- Harita ----
        Positioned(
          left: 0,
          right: 0,
          top: gercekHarita ? 0 : kayma,
          height: gercekHarita ? sheetUst + 30 : 520 * olcek,
          child: gercekHarita
              ? AtlasHarita(
                  mekanlar: d,
                  rota: true,
                  kenarBosluk: EdgeInsets.only(top: mq.padding.top + 70, bottom: 50, left: 30, right: 70),
                )
              : FittedBox(
                  fit: BoxFit.fitWidth,
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: 393,
                    height: 520,
                    child: _CizimHarita(duraklar: d, sure: sureYazisi(sure(ulasim))),
                  ),
                ),
        ),
        if (!gercekHarita && kayma > 0)
          Positioned(top: 0, left: 0, right: 0, height: kayma, child: const ColoredBox(color: Color(0xFFF2EDE4))),

        // ---- Üst satır: geri + rota özeti ----
        Positioned(
          top: mq.padding.top + 6,
          left: 16,
          right: 16,
          child: Row(children: [
            _HaritaButonu(Ikonlar.geri, boyut: 48, yaricap: 16, etiket: 'Geri', onTap: () => Navigator.pop(context)),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Renk.yuzey,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: _golge,
                ),
                child: Row(children: [
                  Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Container(width: 8, height: 8, decoration: BoxDecoration(color: Renk.turkuaz, shape: BoxShape.circle)),
                    const SizedBox(height: 2),
                    Container(width: 2, height: 6, color: Renk.kenar),
                    const SizedBox(height: 2),
                    Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(color: Renk.koyuDolgu, borderRadius: BorderRadius.circular(2))),
                  ]),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(
                        d.isEmpty ? widget.baslik : '${_kisaAd(d.first)} → ${_kisaAd(d.last)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Yazi.metin(13, agirlik: 700, renk: Renk.gece),
                      ),
                      Text(
                        '${max(0, d.length - 2)} ara durak · $gunYazisi ${saat(0)}',
                        style: Yazi.metin(11, renk: Renk.soluk),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
          ]),
        ),

        // ---- Sağ düğmeler ----
        Positioned(
          top: 236 * olcek + kayma,
          right: 16,
          child: Column(children: [
            _HaritaButonu(
              Ikonlar.katman,
              etiket: gercekHarita ? 'Çizim haritaya dön' : 'Gerçek haritayı göster',
              onTap: () => setState(() => gercekHarita = !gercekHarita),
            ),
            const SizedBox(height: 10),
            _HaritaButonu(Ikonlar.yon, renk: Renk.kobalt, etiket: 'Yol tarifi', onTap: baslat),
          ]),
        ),

        // ---- Alt kart ----
        Positioned(
          top: sheetUst,
          left: 0,
          right: 0,
          bottom: 0,
          child: Container(
            decoration: BoxDecoration(
              color: Renk.yuzey,
              borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
              boxShadow: [BoxShadow(color: Color(0x240B1B3F), offset: Offset(0, -12), blurRadius: 40)],
            ),
            padding: EdgeInsets.fromLTRB(20, 10, 20, max(mq.padding.bottom, 14)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Center(
                child: Container(
                    width: 38,
                    height: 5,
                    decoration: BoxDecoration(color: Renk.kenar, borderRadius: BorderRadius.circular(99))),
              ),
              const SizedBox(height: 14),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(widget.baslik,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Yazi.baslik(22, satir: 26, aralik: -0.4, renk: Renk.gece)),
                    const SizedBox(height: 2),
                    Text('${km(toplamKm)} · ${d.length} nokta · Varış ${saat(sure(ulasim))}',
                        style: Yazi.metin(13, renk: Renk.soluk)),
                  ]),
                ),
                Dokun(
                  etiket: 'Paylaş',
                  onTap: paylas,
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Renk.yuzey,
                      border: Border.all(color: Renk.gri100),
                    ),
                    alignment: Alignment.center,
                    child: Ikon(Ikonlar.paylas, boyut: 18, renk: Renk.gece),
                  ),
                ),
              ]),
              const SizedBox(height: 14),
              Row(children: [
                for (final u in Ulasim.values) ...[
                  if (u != Ulasim.yuruyus) const SizedBox(width: 8),
                  Expanded(
                    child: _UlasimKarti(
                      ikon: switch (u) {
                        Ulasim.yuruyus => Ikonlar.ayakizi,
                        Ulasim.topluTasima => Ikonlar.otobus,
                        Ulasim.arac => Ikonlar.araba,
                      },
                      ad: switch (u) {
                        Ulasim.yuruyus => 'Yürüyüş',
                        Ulasim.topluTasima => 'Toplu taşıma',
                        Ulasim.arac => 'Araç',
                      },
                      sure: sureYazisi(sure(u)),
                      alt: switch (u) {
                        Ulasim.yuruyus => km(toplamKm),
                        Ulasim.topluTasima => _topluTasimaNotu(),
                        Ulasim.arac => sehirIci ? 'Trafik yoğun' : 'Otoyol ağırlıklı',
                      },
                      uyari: u == Ulasim.arac && sehirIci,
                      secili: ulasim == u,
                      onTap: () => setState(() => ulasim = u),
                    ),
                  ),
                ],
              ]),
              const SizedBox(height: 14),
              Expanded(
                child: ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: d.length,
                  itemBuilder: (context, i) => _DurakSatiri(
                    mekan: d[i],
                    sira: i,
                    son: i == d.length - 1 && d.length > 1,
                    sag: i == 0
                        ? saat(0)
                        : '${km(bacaklar[i - 1].km)} · ${sureYazisi(bacaklar[i - 1].sure(ulasim))}',
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Dokun(
                onTap: baslat,
                child: Container(
                  height: 54,
                  decoration: BoxDecoration(color: Renk.koyuDolgu, borderRadius: BorderRadius.circular(18)),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    const Ikon(Ikonlar.yon, boyut: 18, renk: Colors.white),
                    const SizedBox(width: 8),
                    Text('Rotayı Başlat', style: Yazi.metin(16, agirlik: 700, renk: Colors.white)),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }

  String _topluTasimaNotu() {
    if (d.isEmpty) return '';
    final sehir = d.first.sehir;
    if (sehir == 'İstanbul') return 'T1 tramvay';
    if (toplamKm > 60) return 'Şehirlerarası otobüs';
    return 'Otobüs · dolmuş';
  }

  // "Sultanahmet Meydanı" → "Sultanahmet" (üst karttaki kısa gösterim)
  static String _kisaAd(Mekan m) {
    final p = m.ad.split(' ');
    if (p.length > 1 && const ['Meydanı', 'Camii', 'Sarnıcı', 'Çarşısı', 'Milli', 'Parkı'].contains(p[1])) return p.first;
    return m.ad;
  }
}

const _golge = [BoxShadow(color: Color(0x400B1B3F), offset: Offset(0, 10), blurRadius: 24, spreadRadius: -8)];

class _HaritaButonu extends StatelessWidget {
  final String ikon;
  final double boyut;
  final double yaricap;
  final Color? renk;
  final String etiket;
  final VoidCallback onTap;
  const _HaritaButonu(this.ikon,
      {required this.etiket, required this.onTap, this.boyut = 46, this.yaricap = 14, this.renk});

  @override
  Widget build(BuildContext context) => Dokun(
        etiket: etiket,
        onTap: onTap,
        child: Container(
          width: boyut,
          height: boyut,
          decoration: BoxDecoration(color: Renk.yuzey, borderRadius: BorderRadius.circular(yaricap), boxShadow: _golge),
          alignment: Alignment.center,
          child: Ikon(ikon, boyut: 20, renk: (renk ?? Renk.gece)),
        ),
      );
}

class _UlasimKarti extends StatelessWidget {
  final String ikon, ad, sure, alt;
  final bool secili, uyari;
  final VoidCallback onTap;
  const _UlasimKarti(
      {required this.ikon,
      required this.ad,
      required this.sure,
      required this.alt,
      required this.secili,
      required this.onTap,
      this.uyari = false});

  @override
  Widget build(BuildContext context) => Dokun(
        onTap: onTap,
        etiket: '$ad $sure',
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: secili ? Renk.kobalt : Renk.kum,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: secili ? Renk.kobalt : Renk.kumKart),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Ikon(ikon, boyut: 14, renk: secili ? Colors.white : Renk.govde),
              const SizedBox(width: 6),
              Flexible(
                child: Text(ad,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Yazi.metin(12, agirlik: 700, renk: secili ? Colors.white : Renk.govde)),
              ),
            ]),
            const SizedBox(height: 4),
            Text(sure, style: Yazi.metin(18, agirlik: 700, renk: secili ? Colors.white : Renk.gece)),
            const SizedBox(height: 4),
            Text(alt,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Yazi.metin(11,
                    renk: secili
                        ? Colors.white.withValues(alpha: 0.8)
                        : (uyari ? const Color(0xFFB45309) : Renk.soluk))),
          ]),
        ),
      );
}

class _DurakSatiri extends StatelessWidget {
  final Mekan mekan;
  final int sira;
  final bool son;
  final String sag;
  const _DurakSatiri({required this.mekan, required this.sira, required this.son, required this.sag});

  @override
  Widget build(BuildContext context) {
    final Widget isaret;
    if (sira == 0) {
      isaret = Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: Renk.turkuaz,
          shape: BoxShape.circle,
          border: Border.all(color: Renk.nane, width: 3),
        ),
      );
    } else if (son) {
      isaret = SizedBox(
        width: 28,
        child: Center(
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(color: Renk.koyuDolgu, borderRadius: BorderRadius.circular(8)),
            alignment: Alignment.center,
            child: const Ikon(Ikonlar.bayrak, boyut: 13, renk: Colors.white),
          ),
        ),
      );
    } else {
      isaret = SizedBox(
        width: 28,
        child: Center(
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(color: Renk.kobalt, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text('$sira', style: Yazi.metin(11, agirlik: 800, renk: Colors.white)),
          ),
        ),
      );
    }
    return SizedBox(
      height: 30,
      child: Row(children: [
        isaret,
        const SizedBox(width: 12),
        Expanded(
          child: Text(mekan.ad,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(14, agirlik: 700, renk: Renk.gece)),
        ),
        Text(sag, style: Yazi.metin(12, renk: Renk.soluk)),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Çizim harita (tasarımdaki stilize İstanbul haritası). Duraklar bu alana
// enlem/boylamlarına göre yerleştirilir; Tarihi Yarımada rotasında tasarımdaki
// konumlar ve semt adları birebir kullanılır.
class _CizimHarita extends StatelessWidget {
  final List<Mekan> duraklar;
  final String sure;
  const _CizimHarita({required this.duraklar, required this.sure});

  static const _yarimada = ['sultanahmet', 'ayasofya', 'yerebatan', 'misir_carsisi', 'galata'];
  static const _yarimadaYolu =
      'M250 392 L262 352 L238 326 C 214 300, 192 284, 180 264 L168 238 L150 132 C 140 110, 128 96, 118 80';
  static const _yarimadaNoktalari = [
    Offset(250, 392),
    Offset(263, 351),
    Offset(238, 326),
    Offset(180, 264),
    Offset(118, 80),
  ];

  static const _zemin = '<svg xmlns="http://www.w3.org/2000/svg" width="393" height="520" viewBox="0 0 393 520">'
      '<rect width="393" height="520" fill="#CFE2F3"/>'
      '<path d="M0 0 L338 0 L322 40 L300 70 L0 196 Z" fill="#F2EDE4"/>'
      '<path d="M0 300 L330 172 L352 214 L346 300 L322 380 L300 520 L0 520 Z" fill="#F2EDE4"/>'
      '<path d="M262 212 C 290 196, 322 190, 336 208 C 340 236, 318 262, 292 262 C 272 258, 258 236, 262 212 Z" fill="#D7EAD0"/>'
      '<path d="M40 40 C 70 30, 96 44, 92 66 C 82 84, 52 82, 40 66 Z" fill="#D7EAD0"/>'
      '<path d="M60 420 C 92 404, 130 414, 128 440 C 118 466, 74 462, 60 444 Z" fill="#D7EAD0"/>'
      '<g stroke="#FFFFFF" stroke-width="7" stroke-linecap="round" fill="none">'
      '<path d="M0 360 L320 300"/><path d="M20 480 L300 410"/><path d="M90 300 L140 520"/><path d="M200 262 L230 520"/>'
      '<path d="M0 120 L300 20"/><path d="M60 0 L150 160"/><path d="M200 0 L230 100"/></g>'
      '<g stroke="#FFFFFF" stroke-width="3" stroke-linecap="round" fill="none" opacity="0.9">'
      '<path d="M0 400 L310 350"/><path d="M40 330 L60 520"/><path d="M260 280 L280 520"/><path d="M0 160 L250 70"/>'
      '<path d="M110 0 L200 140"/><path d="M160 300 L330 460"/><path d="M10 260 L120 520"/></g>'
      '<path d="M0 330 L328 270" stroke="#F6D58A" stroke-width="6" stroke-linecap="round" fill="none"/>'
      '<path d="M168 238 L150 132" stroke="#E2D7C5" stroke-width="10" stroke-linecap="round"/>'
      '<path d="M168 238 L150 132" stroke="#FFFFFF" stroke-width="6" stroke-linecap="round"/>'
      '</svg>';

  bool get yarimada => duraklar.map((m) => m.id).join(',') == _yarimada.join(',');

  // Durakları başlangıç sağ altta, bitiş sol üstte kalacak biçimde alana sığdırır
  List<Offset> _noktalar() {
    if (yarimada) return _yarimadaNoktalari;
    if (duraklar.isEmpty) return const [];
    if (duraklar.length == 1) return const [Offset(200, 240)];
    final kx = cos(duraklar.first.enlem * pi / 180);
    final ham = [for (final m in duraklar) Offset(m.boylam * kx, -m.enlem)];
    // ilk → son yönünü tasarımdaki gibi sağ alttan sol üste çevir
    final yon = ham.last - ham.first;
    final hedef = const Offset(118, 80) - const Offset(250, 392);
    final aci = atan2(hedef.dy, hedef.dx) - atan2(yon.dy, yon.dx);
    final donmus = [
      for (final p in ham)
        Offset(
          (p.dx - ham.first.dx) * cos(aci) - (p.dy - ham.first.dy) * sin(aci),
          (p.dx - ham.first.dx) * sin(aci) + (p.dy - ham.first.dy) * cos(aci),
        ),
    ];
    final minX = donmus.map((p) => p.dx).reduce(min), maxX = donmus.map((p) => p.dx).reduce(max);
    final minY = donmus.map((p) => p.dy).reduce(min), maxY = donmus.map((p) => p.dy).reduce(max);
    const alan = Rect.fromLTRB(90, 80, 290, 392);
    final o = min(alan.width / max(maxX - minX, 1e-9), alan.height / max(maxY - minY, 1e-9));
    final w = (maxX - minX) * o, h = (maxY - minY) * o;
    final sol = alan.left + (alan.width - w) / 2, ust = alan.top + (alan.height - h) / 2;
    return [for (final p in donmus) Offset(sol + (p.dx - minX) * o, ust + (p.dy - minY) * o)];
  }

  @override
  Widget build(BuildContext context) {
    final n = _noktalar();
    final yol = yarimada ? null : _yumusakYol(n);
    Widget etiket(String yazi, double x, double y, TextStyle s, {double aci = 0}) => Positioned(
          left: x,
          top: y - (s.fontSize ?? 10) * 0.95,
          child: Transform.rotate(angle: aci * pi / 180, alignment: Alignment.bottomLeft, child: Text(yazi, style: s)),
        );
    final semt = Yazi.metin(10, agirlik: 800, aralik: 1.6, renk: const Color(0xFFA79B87));
    final su = Yazi.baslik(15, italik: true, renk: const Color(0xFF5B8BC0));

    // süre etiketi: rotanın ortasına yakın
    final orta = n.length > 1 ? (yarimada ? const Offset(196, 172) : _ortaNokta(n) + const Offset(14, -12)) : null;

    return Stack(clipBehavior: Clip.none, children: [
      SvgPicture.string(_zemin, width: 393, height: 520),
      if (yarimada) ...[
        etiket('Haliç', 40, 236, su, aci: -22),
        etiket('Boğaziçi', 362, 150, su.copyWith(fontSize: 14), aci: 78),
        etiket('BEYOĞLU', 26, 110, semt),
        etiket('FATİH', 40, 390, semt),
        etiket('Gülhane Parkı', 270, 236, Yazi.metin(9, agirlik: 700, renk: const Color(0xFF6E9A63))),
        etiket('Galata Köprüsü', 176, 196, Yazi.metin(9, agirlik: 700, renk: const Color(0xFF8A7F6E)), aci: -80),
      ],
      if (n.length > 1)
        Positioned.fill(
          child: SvgPicture.string(
            '<svg xmlns="http://www.w3.org/2000/svg" width="393" height="520" viewBox="0 0 393 520">'
            '<path d="${yarimada ? _yarimadaYolu : yol}" fill="none" stroke="#FFFFFF" stroke-width="11" stroke-linecap="round" stroke-linejoin="round"/>'
            '<path d="${yarimada ? _yarimadaYolu : yol}" fill="none" stroke="#2F63F5" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>'
            '<circle cx="${n.first.dx}" cy="${n.first.dy}" r="22" fill="#2F63F5" opacity="0.14"/>'
            '</svg>',
          ),
        ),
      // başlangıç
      if (n.isNotEmpty) ...[
        Positioned(
          left: n.first.dx - 12,
          top: n.first.dy - 12,
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: Renk.turkuaz,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 3),
              boxShadow: const [BoxShadow(color: Color(0x4D0B1B3F), offset: Offset(0, 4), blurRadius: 10)],
            ),
          ),
        ),
        Positioned(
          left: n.first.dx + 14,
          top: n.first.dy - 8,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Renk.yuzey,
              borderRadius: BorderRadius.circular(8),
              boxShadow: const [BoxShadow(color: Color(0x260B1B3F), offset: Offset(0, 4), blurRadius: 10)],
            ),
            child: Text('Başlangıç', style: Yazi.metin(10, agirlik: 800, renk: Renk.gece)),
          ),
        ),
      ],
      // ara duraklar
      for (var i = 1; i < n.length - 1; i++)
        Positioned(
          left: n[i].dx - 13,
          top: n[i].dy - 13,
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: Renk.kobalt,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2.5),
              boxShadow: const [BoxShadow(color: Color(0x4D0B1B3F), offset: Offset(0, 4), blurRadius: 10)],
            ),
            alignment: Alignment.center,
            child: Text('$i', style: Yazi.metin(12, agirlik: 800, renk: Colors.white)),
          ),
        ),
      // bitiş bayrağı
      if (n.length > 1) ...[
        Positioned(
          left: n.last.dx - 18,
          top: n.last.dy - 40,
          child: SvgPicture.string(
            '<svg xmlns="http://www.w3.org/2000/svg" width="36" height="44" viewBox="0 0 24 29">'
            '<path d="M12 1a10 10 0 0 0-10 10c0 7.6 10 16.5 10 16.5S22 18.6 22 11A10 10 0 0 0 12 1Z" fill="#0B1B3F" stroke="#fff" stroke-width="1.6"/>'
            '<path d="M8.5 15V6.5m0 0c2-1 3.5.8 5.5 0v5c-2 .8-3.5-1-5.5 0" fill="none" stroke="#fff" stroke-width="1.5" stroke-linecap="round" stroke-linejoin="round"/>'
            '</svg>',
            width: 36,
            height: 44,
          ),
        ),
        Positioned(
          left: n.last.dx + 22,
          top: n.last.dy - 30,
          child: Container(
            constraints: const BoxConstraints(maxWidth: 200),
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: Renk.koyuDolgu,
              borderRadius: BorderRadius.circular(10),
              boxShadow: const [BoxShadow(color: Color(0x400B1B3F), offset: Offset(0, 4), blurRadius: 10)],
            ),
            child: Text(duraklar.last.ad,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Yazi.metin(11, agirlik: 700, renk: Colors.white)),
          ),
        ),
      ],
      if (orta != null)
        Positioned(
          left: orta.dx,
          top: orta.dy,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: Renk.yuzey,
              borderRadius: BorderRadius.circular(10),
              boxShadow: const [BoxShadow(color: Color(0x290B1B3F), offset: Offset(0, 6), blurRadius: 14)],
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Ikon(Ikonlar.saat, boyut: 13, renk: Renk.kobalt),
              const SizedBox(width: 4),
              Text(sure, style: Yazi.metin(11, agirlik: 700, renk: Renk.gece)),
            ]),
          ),
        ),
    ]);
  }

  // Duraklardan geçen yumuşatılmış (Catmull-Rom) SVG yolu
  static String _yumusakYol(List<Offset> p) {
    if (p.length < 2) return '';
    final b = StringBuffer('M${_s(p[0].dx)} ${_s(p[0].dy)}');
    for (var i = 0; i < p.length - 1; i++) {
      final p0 = i == 0 ? p[i] : p[i - 1];
      final p1 = p[i], p2 = p[i + 1];
      final p3 = i + 2 < p.length ? p[i + 2] : p2;
      final c1 = p1 + (p2 - p0) / 6, c2 = p2 - (p3 - p1) / 6;
      b.write(' C${_s(c1.dx)} ${_s(c1.dy)}, ${_s(c2.dx)} ${_s(c2.dy)}, ${_s(p2.dx)} ${_s(p2.dy)}');
    }
    return b.toString();
  }

  static String _s(double v) => v.toStringAsFixed(1);

  static Offset _ortaNokta(List<Offset> p) {
    final i = p.length ~/ 2;
    return p.length.isEven ? Offset.lerp(p[i - 1], p[i], 0.5)! : p[i];
  }
}
