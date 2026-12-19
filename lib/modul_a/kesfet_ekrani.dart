import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../modul_b/gezi_detay_ekrani.dart';
import '../modul_b/gezi_durumu.dart';
import '../modul_b/mekan_detay_ekrani.dart';
import '../modul_b/mekanlar_ekrani.dart';
import '../modul_c/il_ekranlari.dart';
import '../modul_c/konum_durumu.dart';
import '../modul_c/mesafe_hesapla.dart';
import '../modul_c/rota_ekrani.dart';
import '../modul_c/yakinimda_ekrani.dart';
import '../ortak/animasyon.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';
import '../ortak/katalog.dart';
import '../ortak/modeller.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'oturum_durumu.dart';

// MODÜL A (Neşe Şeker) - Keşfet
// Tasarım dosyasındaki "03 Keşfet" ekranı: selamlama, arama, haftanın
// rotası, kategori çipleri, hafta sonu önerileri ve popüler rotalar.
class KesfetEkrani extends StatefulWidget {
  const KesfetEkrani({super.key});

  @override
  State<KesfetEkrani> createState() => _KesfetEkraniState();
}

class _KesfetEkraniState extends State<KesfetEkrani> {
  final sayfa = PageController(viewportFraction: 0.88);
  int kapakSirasi = 0;
  String seciliKategori = 'Doğa';
  Timer? _otomatik;
  final _kaydirma = ValueNotifier<double>(0); // üst şeridin belirmesi için

  void git(Widget s) =>
      Navigator.push(context, MaterialPageRoute(builder: (_) => s));

  @override
  void initState() {
    super.initState();
    // Haftanın rotası kapakları kendiliğinden kayar
    _otomatik = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || !sayfa.hasClients) return;
      final n = hazirRotalar.length;
      sayfa.animateToPage((kapakSirasi + 1) % n,
          duration: const Duration(milliseconds: 900),
          curve: Curves.easeInOutCubic);
    });
  }

  @override
  void dispose() {
    _otomatik?.cancel();
    sayfa.dispose();
    _kaydirma.dispose();
    super.dispose();
  }

  // Yaklaşan gezi hatırlatmaları (zil)
  void bildirimleriAc(List<GeziPlani> yaklasan) {
    final bugun = DateUtils.dateOnly(DateTime.now());
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Bildirimler',
                    style: Yazi.baslik(22,
                        satir: 26, aralik: -0.4, renk: Renk.gece)),
                const SizedBox(height: 12),
                if (yaklasan.isEmpty)
                  Text(
                      'Yaklaşan bir gezin yok. Yeni bir gezi planladığında hatırlatmalar burada görünür.',
                      style: Yazi.metin(14, satir: 21, renk: Renk.govde)),
                for (final g in yaklasan)
                  Dokun(
                    onTap: () {
                      Navigator.pop(context);
                      git(GeziDetayEkrani(geziId: g.id));
                    },
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: kartSusu(yaricap: 20),
                      child: Row(children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                              color: Renk.acikMavi,
                              borderRadius: BorderRadius.circular(12)),
                          alignment: Alignment.center,
                          child: Ikon(Ikonlar.takvim,
                              boyut: 18, renk: Renk.kobalt),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(g.baslik,
                                    style: Yazi.metin(14,
                                        agirlik: 700, renk: Renk.gece)),
                                const SizedBox(height: 2),
                                Text(
                                    _kalanYazisi(
                                        g.baslangic!.difference(bugun).inDays),
                                    style: Yazi.metin(12, renk: Renk.soluk)),
                              ]),
                        ),
                      ]),
                    ),
                  ),
              ]),
        ),
      ),
    );
  }

  static String _kalanYazisi(int gun) =>
      gun <= 0 ? 'Gezin bugün başlıyor' : 'Gezine $gun gün kaldı';

  @override
  Widget build(BuildContext context) {
    final kullanici = context.watch<OturumDurumu>().kullanici;
    final konum = context.watch<KonumDurumu>();
    final geziler = context.watch<GeziDurumu>().geziler;
    final bugun = DateUtils.dateOnly(DateTime.now());
    final yaklasan = geziler
        .where((g) => g.tarihli && !g.baslangic!.isBefore(bugun))
        .toList()
      ..sort((a, b) => a.baslangic!.compareTo(b.baslangic!));
    final yakinda =
        yaklasan.any((g) => g.baslangic!.difference(bugun).inDays <= 30);
    final ad = kullanici == null || kullanici.misafirMi
        ? 'Gezgin'
        : kullanici.ad.split(' ').first;
    final ust = MediaQuery.paddingOf(context).top;

    // Konum: GPS'ten en yakın şehir; konum yoksa İstanbul varsayılır
    final referans =
        konum.enYakinSehir() ?? sehirler.firstWhere((s) => s.id == 'istanbul');
    final konumYazisi = konum.konumVar
        ? '${konum.bolgeYazisi ?? referans.ad}${konum.dogrulukYazisi.isEmpty || konum.manuel ? '' : ' · ${konum.dogrulukYazisi}'}'
        : 'Konumunu bul · ${referans.ad}';

    final kapaklar = hazirRotalar;
    final populer = [hazirRotalar[3], hazirRotalar[1], hazirRotalar[2]];
    final haftaSonu = [for (final id in haftaSonuOnerileri) mekanBul(id)]
        .whereType<Mekan>()
        .toList();

    return Stack(children: [
      NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.depth == 0 && n.metrics.axis == Axis.vertical)
            _kaydirma.value = n.metrics.pixels;
          return false;
        },
        child: ListView(
          padding: EdgeInsets.only(top: ust + 6, bottom: 120),
          children: _sirayla([
            // Selamlama
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(children: [
                Avatar(kullanici: kullanici, boyut: 46),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Merhaba, $ad',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Yazi.metin(17,
                                agirlik: 700, aralik: -0.2, renk: Renk.gece)),
                        const SizedBox(height: 2),
                        Dokun(
                          onTap: konum.yukleniyor ? null : konum.konumAl,
                          child: Row(children: [
                            Ikon(Ikonlar.pinDolu,
                                boyut: 13, renk: Renk.kobalt, dolu: true),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                  konum.yukleniyor
                                      ? 'Konum alınıyor…'
                                      : konumYazisi,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Yazi.metin(13, renk: Renk.soluk)),
                            ),
                          ]),
                        ),
                      ]),
                ),
                BeyazYuvarlakButon(
                  Ikonlar.zil,
                  etiket: 'Bildirimler',
                  onTap: () => bildirimleriAc(yaklasan),
                  rozet: yakinda
                      ? Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                              color: Renk.kalp,
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: Colors.white, width: 2)),
                        )
                      : null,
                ),
              ]),
            ),
            const SizedBox(height: 14),

            // Arama
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(children: [
                Expanded(
                  child: Dokun(
                    onTap: () => git(const MekanlarEkrani(aramaAcik: true)),
                    child: Container(
                      height: 52,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      decoration: BoxDecoration(
                        color: Renk.yuzey,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(
                              color: Color(0x1A0B1B3F),
                              offset: Offset(0, 8),
                              blurRadius: 24,
                              spreadRadius: -8),
                          BoxShadow(color: Renk.kumKart, spreadRadius: 1),
                        ],
                      ),
                      child: Row(children: [
                        Ikon(Ikonlar.ara, boyut: 20, renk: Renk.soluk),
                        const SizedBox(width: 10),
                        Text('Nereye gitmek istiyorsun?',
                            style:
                                Yazi.metin(15, agirlik: 500, renk: Renk.soluk)),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Dokun(
                  etiket: 'Filtreler',
                  onTap: () => git(const MekanlarEkrani(filtreAcik: true)),
                  child: Container(
                    width: 52,
                    height: 52,
                    decoration: BoxDecoration(
                        color: Renk.koyuDolgu,
                        borderRadius: BorderRadius.circular(18)),
                    alignment: Alignment.center,
                    child: const Ikon(Ikonlar.filtre,
                        boyut: 20, renk: Colors.white),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 14),

            // Yakınımda (canlı GPS + radar)
            const Padding(
                padding: EdgeInsets.symmetric(horizontal: 24),
                child: YakinimdaKarti()),
            const SizedBox(height: 14),

            // Haftanın rotası (kaydırılabilir)
            SizedBox(
              height: 184 + 24,
              child: PageView.builder(
                controller: sayfa,
                itemCount: kapaklar.length,
                onPageChanged: (i) => setState(() => kapakSirasi = i),
                // 3B kaydırma: ortadaki kart tam boy, yandakiler küçülüp hafifçe döner
                itemBuilder: (context, i) => AnimatedBuilder(
                  animation: sayfa,
                  builder: (context, child) {
                    final p = sayfa.hasClients && sayfa.position.haveDimensions
                        ? sayfa.page!
                        : kapakSirasi.toDouble();
                    final d = (p - i).clamp(-1.0, 1.0);
                    return Transform(
                      alignment:
                          d > 0 ? Alignment.centerRight : Alignment.centerLeft,
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.0012)
                        ..rotateY(d * 0.35)
                        ..scaleByDouble(
                            1 - d.abs() * 0.1, 1 - d.abs() * 0.1, 1, 1),
                      child: Opacity(opacity: 1 - d.abs() * 0.35, child: child),
                    );
                  },
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 6, 24),
                    child: _HaftaninRotasi(
                      rota: kapaklar[i],
                      onTap: () => git(RotaEkrani.hazir(kapaklar[i])),
                    ),
                  ),
                ),
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -14),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < kapaklar.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 2.5),
                    width: i == kapakSirasi ? 18 : 5,
                    height: 5,
                    decoration: BoxDecoration(
                        color: i == kapakSirasi ? Renk.gece : Renk.kenar,
                        borderRadius: BorderRadius.circular(99)),
                  ),
              ]),
            ),
            const SizedBox(height: 1),

            // Kategoriler
            SizedBox(
              height: 42,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                itemCount: kategoriler.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final k = kategoriler[i];
                  return _KategoriCipi(
                    kategori: k,
                    secili: k == seciliKategori,
                    onTap: () {
                      setState(() => seciliKategori = k);
                      git(MekanlarEkrani(kategori: k));
                    },
                  );
                },
              ),
            ),
            const SizedBox(height: 22),

            // 81 il
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: BolumBasligi('81 İli Keşfet',
                  eylem: 'Tümünü gör', onEylem: () => git(const IllerEkrani())),
            ),
            const SizedBox(height: 8),
            const IlSeridi(),
            const SizedBox(height: 24),

            // Hafta sonu için
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: BolumBasligi('Hafta Sonu İçin',
                  eylem: 'Tümünü gör',
                  onEylem: () => git(const MekanlarEkrani())),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 176,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                itemCount: haftaSonu.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (context, i) {
                  final m = haftaSonu[i];
                  return _HaftaSonuKarti(
                    mekan: m,
                    altYazi: _haftaSonuAltYazisi(m, referans, konum),
                    puanGoster: i < 2,
                    onTap: () => git(MekanDetayEkrani(mekan: m)),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),

            // Popüler rotalar
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: BolumBasligi('Popüler Rotalar',
                  eylem: 'Tümünü gör', onEylem: () => git(const _TumRotalar())),
            ),
            const SizedBox(height: 10),
            for (final r in populer)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                child: PopulerRotaKarti(
                    rota: r, onTap: () => git(RotaEkrani.hazir(r))),
              ),
          ]),
        ),
      ),
      // Aşağı kaydırınca beliren buzlu üst şerit (başlık + konum)
      ValueListenableBuilder<double>(
        valueListenable: _kaydirma,
        builder: (context, v, _) {
          final g = ((v - 70) / 50).clamp(0.0, 1.0);
          if (g == 0) return const SizedBox.shrink();
          return Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: IgnorePointer(
              ignoring: g < .5,
              child: Opacity(
                opacity: g,
                child: Transform.translate(
                  offset: Offset(0, -10 * (1 - g)),
                  child: Cam(
                    yaricap: 0,
                    bulaniklik: 28,
                    child: Container(
                      height: ust + 52,
                      padding: EdgeInsets.only(top: ust),
                      decoration: BoxDecoration(
                        color: Renk.kum.withValues(alpha: .82),
                        border: Border(
                            bottom: BorderSide(
                                color: Renk.kumCizgi.withValues(alpha: g))),
                      ),
                      child: Row(children: [
                        const SizedBox(width: 24),
                        Text('Keşfet',
                            style:
                                Yazi.metin(17, agirlik: 800, renk: Renk.gece)),
                        const Spacer(),
                        Ikon(Ikonlar.pinDolu,
                            boyut: 13, renk: Renk.kobalt, dolu: true),
                        const SizedBox(width: 4),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 170),
                          child: Text(konumYazisi,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Yazi.metin(13, renk: Renk.soluk)),
                        ),
                        const SizedBox(width: 8),
                        Dokun(
                          etiket: 'Ara',
                          onTap: () =>
                              git(const MekanlarEkrani(aramaAcik: true)),
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child:
                                Ikon(Ikonlar.ara, boyut: 20, renk: Renk.gece),
                          ),
                        ),
                        const SizedBox(width: 14),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    ]);
  }

  // Bölümler ekran açılırken sırayla aşağıdan kayarak belirir
  static List<Widget> _sirayla(List<Widget> l) => [
        for (var i = 0; i < l.length; i++)
          l[i] is SizedBox ? l[i] : Belir(sira: i ~/ 2, child: l[i]),
      ];

  // "Sakarya · İstanbul'dan 1,5 sa" — aynı şehirdeyse semt yazılır
  String _haftaSonuAltYazisi(Mekan m, Sehir referans, KonumDurumu konum) {
    if (m.sehir == referans.ad)
      return '${m.sehir} · ${m.konumYazisi.split(',').first}';
    final km =
        mesafeHesapla(referans.enlem, referans.boylam, m.enlem, m.boylam);
    return "${m.sehir} · ${referans.ad}'${_ek(referans.ad)} ${kisaSure(tahminiSureDakika(km))}";
  }

  // "İstanbul'dan", "İzmir'den" — ünlü uyumuna göre ayrılma eki
  static String _ek(String ad) {
    const kalin = 'aıou';
    const ince = 'eiöü';
    for (var i = ad.length - 1; i >= 0; i--) {
      final h = ad[i].toLowerCase();
      if (kalin.contains(h)) return 'dan';
      if (ince.contains(h)) return 'den';
    }
    return 'dan';
  }
}

// Profil fotoğrafı: örnek hesapta tasarımdaki fotoğraf, diğerlerinde baş harfler
class Avatar extends StatelessWidget {
  final Kullanici? kullanici;
  final double boyut;
  const Avatar({super.key, required this.kullanici, this.boyut = 46});

  @override
  Widget build(BuildContext context) {
    final k = kullanici;
    final ornek = k != null && k.eposta == 'sumeyye.ay@ornek.com';
    final harfler = k == null || k.misafirMi
        ? 'M'
        : k.ad
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((p) => p.isEmpty ? '' : p[0])
            .join()
            .toUpperCase();
    return Container(
      width: boyut,
      height: boyut,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Renk.acikMavi,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(
              color: Color(0x1F0B1B3F), offset: Offset(0, 4), blurRadius: 12)
        ],
      ),
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      child: ornek
          ? Gorsel('avatar_demo', genislik: boyut, yukseklik: boyut)
          : Text(harfler,
              style: Yazi.metin(boyut * 0.36,
                  agirlik: 800, renk: Renk.kobaltKoyu)),
    );
  }
}

class _HaftaninRotasi extends StatelessWidget {
  final HazirRota rota;
  final VoidCallback onTap;
  const _HaftaninRotasi({required this.rota, required this.onTap});

  @override
  Widget build(BuildContext context) => Dokun(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            boxShadow: const [
              BoxShadow(
                  color: Color(0x730B1B3F),
                  offset: Offset(0, 18),
                  blurRadius: 36,
                  spreadRadius: -16)
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Stack(fit: StackFit.expand, children: [
              KenBurns(child: Gorsel(rota.kapak)),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x000B1B3F), Color(0xD10B1B3F)],
                    stops: [0.35, 1],
                  ),
                ),
              ),
              Positioned(
                top: 14,
                left: 14,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                  decoration: BoxDecoration(
                      color: Renk.turkuaz,
                      borderRadius: BorderRadius.circular(99)),
                  child: Text('HAFTANIN ROTASI',
                      style: Yazi.metin(11,
                          agirlik: 800, aralik: 0.8, renk: Colors.white)),
                ),
              ),
              const Positioned(
                  top: 12,
                  right: 12,
                  child: CamButon(Ikonlar.kalp, boyut: 36, ikonBoyutu: 18)),
              Positioned(
                left: 18,
                right: 70,
                bottom: 16,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SayfaBasligi(rota.baslik,
                          italik: rota.italik,
                          boyut: 25,
                          satir: 28,
                          aralik: -0.6,
                          renk: Colors.white),
                      const SizedBox(height: 6),
                      Row(children: [
                        Ikon(Ikonlar.yildizDolu,
                            boyut: 12, renk: Renk.kehribar, dolu: true),
                        const SizedBox(width: 4),
                        Text(puanYazisi(rota.puan), style: _meta),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                              '${rota.bolge} · ${rota.gun} gün · ${rota.duraklar.length} durak',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _meta),
                        ),
                      ]),
                    ]),
              ),
              Positioned(
                right: 16,
                bottom: 16,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration:
                      BoxDecoration(color: Renk.yuzey, shape: BoxShape.circle),
                  alignment: Alignment.center,
                  child: Ikon(Ikonlar.caprazOk, boyut: 20, renk: Renk.gece),
                ),
              ),
            ]),
          ),
        ),
      );

  static final _meta =
      Yazi.metin(12, agirlik: 600, renk: const Color(0xD9FFFFFF));
}

class _KategoriCipi extends StatelessWidget {
  final String kategori;
  final bool secili;
  final VoidCallback onTap;
  const _KategoriCipi(
      {required this.kategori, required this.secili, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final st = kategoriStili(kategori);
    return Dokun(
      onTap: onTap,
      child: Container(
        height: 42,
        padding: const EdgeInsets.fromLTRB(6, 0, 16, 0),
        decoration: BoxDecoration(
          color: secili ? Renk.koyuDolgu : Renk.yuzey,
          borderRadius: BorderRadius.circular(99),
          border: secili ? null : Border.all(color: Renk.kumCizgi),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
                color: secili ? Renk.turkuaz : st.zemin,
                shape: BoxShape.circle),
            alignment: Alignment.center,
            child:
                Ikon(st.ikon, boyut: 17, renk: secili ? Colors.white : st.renk),
          ),
          const SizedBox(width: 8),
          Text(kategori,
              style: Yazi.metin(14,
                  agirlik: secili ? 700 : 600,
                  renk: secili ? Colors.white : Renk.etiket)),
        ]),
      ),
    );
  }
}

class _HaftaSonuKarti extends StatelessWidget {
  final Mekan mekan;
  final String altYazi;
  final bool puanGoster;
  final VoidCallback onTap;
  const _HaftaSonuKarti(
      {required this.mekan,
      required this.altYazi,
      required this.puanGoster,
      required this.onTap});

  @override
  Widget build(BuildContext context) => Dokun(
        onTap: onTap,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(24),
          child: SizedBox(
            width: 158,
            height: 176,
            child: Stack(fit: StackFit.expand, children: [
              Gorsel(mekan.id),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x000B1B3F), Color(0xD90B1B3F)],
                    stops: [0.38, 1],
                  ),
                ),
              ),
              if (puanGoster)
                Positioned(top: 10, left: 10, child: PuanRozeti(mekan.puan)),
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(mekan.ad.replaceAll(' Travertenleri', ''),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Yazi.baslik(19, satir: 22, renk: Colors.white)),
                      const SizedBox(height: 3),
                      Text(altYazi,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Yazi.metin(11,
                              agirlik: 600, renk: const Color(0xD1FFFFFF))),
                    ]),
              ),
            ]),
          ),
        ),
      );
}

// Popüler rota kartı: iki üst üste fotoğraf + etiket, ad, özet
class PopulerRotaKarti extends StatelessWidget {
  final HazirRota rota;
  final VoidCallback onTap;
  const PopulerRotaKarti({super.key, required this.rota, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final m = rota.mekanlar;
    final km =
        yolMesafesi([for (final x in m) (enlem: x.enlem, boylam: x.boylam)]);
    return Dokun(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: kartSusu(yaricap: 22),
        child: Row(children: [
          SizedBox(
            width: 84,
            height: 64,
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(
                left: 0,
                top: 8,
                child: Transform.rotate(
                  angle: -6 * 3.14159 / 180,
                  child: _cerceveliFoto(rota.ikinciKapak ?? rota.kapak, 48,
                      golge: false),
                ),
              ),
              Positioned(
                  left: 30,
                  top: 0,
                  child: _cerceveliFoto(rota.kapak, 52, golge: true)),
            ]),
          ),
          const SizedBox(width: 14),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(buyukHarf(rota.ustEtiket),
                  style: Yazi.ust(aralik: 1, renk: Renk.turkuaz)),
              const SizedBox(height: 4),
              Text(rota.tamAd,
                  style: Yazi.metin(16, agirlik: 700, renk: Renk.gece)),
              const SizedBox(height: 4),
              Text('${m.length} durak · ${rota.gun} gün · ${km.round()} km',
                  style: Yazi.metin(12, renk: Renk.soluk)),
            ]),
          ),
        ]),
      ),
    );
  }

  static Widget _cerceveliFoto(String id, double boyut,
          {required bool golge}) =>
      Container(
        width: boyut,
        height: boyut,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: golge
              ? const [
                  BoxShadow(
                      color: Color(0x2E0B1B3F),
                      offset: Offset(0, 6),
                      blurRadius: 12)
                ]
              : null,
        ),
        child: ClipRRect(
            borderRadius: BorderRadius.circular(12), child: Gorsel(id)),
      );
}

// "Tümünü gör": bütün hazır rotalar
class _TumRotalar extends StatelessWidget {
  const _TumRotalar();

  @override
  Widget build(BuildContext context) {
    final ust = MediaQuery.paddingOf(context).top;
    return Scaffold(
      body: ListView(
        padding: EdgeInsets.fromLTRB(24, ust + 6, 24, 40),
        children: [
          Row(children: [
            BeyazYuvarlakButon(Ikonlar.geri,
                etiket: 'Geri', onTap: () => Navigator.pop(context))
          ]),
          const SizedBox(height: 14),
          const SayfaBasligi('Popüler ', italik: 'rotalar'),
          const SizedBox(height: 4),
          Text('${hazirRotalar.length} hazır rota',
              style: Yazi.metin(14, renk: Renk.soluk)),
          const SizedBox(height: 18),
          for (final r in hazirRotalar)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PopulerRotaKarti(
                rota: r,
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => RotaEkrani.hazir(r))),
              ),
            ),
        ],
      ),
    );
  }
}
