import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../modul_b/mekan_detay_ekrani.dart';
import '../ortak/animasyon.dart';
import '../ortak/bilesenler.dart';
import '../ortak/gorsel_kaynaklari.dart';
import '../ortak/ikonlar.dart';
import '../ortak/katalog.dart';
import '../ortak/modeller.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'ag_gorsel.dart';
import 'atlas_harita.dart';
import 'iller.dart';
import 'yol_tarifi.dart';

// MODÜL C (Sümeyye Doğdu) - 81 il ekranları
//   IllerEkrani  : 81 ilin listesi (arama)
//   IlEkrani     : bir ilin müze, tarihî yer, gezilecek yer, kafe,
//                  restoran ve lokantaları (kategori, ilçe, arama)
//   YerDetayEkrani: tek bir yerin bilgileri, haritası, yol tarifi

({String ikon, Color renk}) kategoriGorunumu(String k) => switch (k) {
      'muze' => (ikon: Ikonlar.bina, renk: const Color(0xFF5B6CD6)),
      'tarihi' => (ikon: Ikonlar.tarih, renk: const Color(0xFFB7791F)),
      'gezilecek' => (ikon: Ikonlar.dag, renk: const Color(0xFF0E9F8E)),
      'kafe' => (ikon: Ikonlar.kahve, renk: const Color(0xFF8B5E3C)),
      'restoran' => (ikon: Ikonlar.catal, renk: const Color(0xFFE8494F)),
      _ => (ikon: Ikonlar.catal, renk: const Color(0xFFD9822B)),
    };

// İlin uygulamaya gömülü kapak fotoğrafı: katalogdaki şehir fotoğrafı
// (ör. sehir_istanbul) ya da il fotoğrafı (il_37). 81 ilin hepsinde var.
String? _sehirGorseli(String ilAdi, [String? plaka]) {
  for (final s in sehirler) {
    if (s.ad == ilAdi && gorselKaynaklari.containsKey('sehir_${s.id}')) return 'sehir_${s.id}';
  }
  if (plaka != null && gorselKaynaklari.containsKey('il_$plaka')) return 'il_$plaka';
  return null;
}

// İlin uygulamadaki kapak fotoğrafının kimliği (Gorsel ile gösterilir)
String gorselKimligi(Il il) => _sehirGorseli(il.ad, il.plaka) ?? '';

class _IlFotografi extends StatelessWidget {
  final Il il;
  final int genislik;
  const _IlFotografi(this.il, {this.genislik = 960});

  @override
  Widget build(BuildContext context) {
    final yerel = _sehirGorseli(il.ad, il.plaka);
    if (yerel != null) return Gorsel(yerel);
    return AgGorsel(il.gorsel, genislik: genislik, yedek: _PlakaZemini(il));
  }
}

class _PlakaZemini extends StatelessWidget {
  final Il il;
  const _PlakaZemini(this.il);

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFE8494F), Color(0xFFB7343A)],
          ),
        ),
        child: Center(
          child: Text(il.plaka, style: Yazi.baslik(44, renk: Colors.white.withValues(alpha: .9))),
        ),
      );
}

// ---------------------------------------------------------------- 81 il

class IllerEkrani extends StatefulWidget {
  const IllerEkrani({super.key});

  @override
  State<IllerEkrani> createState() => _IllerEkraniState();
}

class _IllerEkraniState extends State<IllerEkrani> {
  final arama = TextEditingController();
  late final Future<List<Il>> iller = IlVerisi.iller();

  @override
  void dispose() {
    arama.dispose();
    super.dispose();
  }

  String _kucuk(String s) => s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

  @override
  Widget build(BuildContext context) {
    final ust = MediaQuery.paddingOf(context).top;
    final alt = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: Renk.kum,
      body: FutureBuilder<List<Il>>(
        future: iller,
        builder: (context, s) {
          final q = _kucuk(arama.text.trim());
          final l = (s.data ?? const <Il>[])
              .where((il) => q.isEmpty || _kucuk(il.ad).contains(q) || il.plaka == q.padLeft(2, '0'))
              .toList();
          return CustomScrollView(slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(20, ust + 8, 20, 0),
              sliver: SliverList.list(children: [
                Row(children: [
                  BeyazYuvarlakButon(Ikonlar.geri, etiket: 'Geri', onTap: () => Navigator.pop(context)),
                ]),
                const SizedBox(height: 14),
                Text('Türkiye\'nin 81 ili', style: Yazi.baslik(30, satir: 35, renk: Renk.gece)),
                const SizedBox(height: 4),
                Text('Müzeler, tarihî yerler, kafeler, restoranlar ve lokantalar',
                    style: Yazi.metin(14, renk: Renk.govde)),
                const SizedBox(height: 16),
                _AramaKutusu(arama, 'İl adı ya da plaka', () => setState(() {})),
                const SizedBox(height: 16),
              ]),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + alt),
              sliver: SliverGrid.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 12,
                  mainAxisExtent: 168,
                ),
                itemCount: l.length,
                itemBuilder: (_, i) => Belir(
                  sira: i < 8 ? i : 0,
                  child: _IlKarti(
                    il: l[i],
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => IlEkrani(il: l[i]))),
                  ),
                ),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _IlKarti extends StatelessWidget {
  final Il il;
  final VoidCallback onTap;
  const _IlKarti({required this.il, required this.onTap});

  @override
  Widget build(BuildContext context) => Dokun(
        onTap: onTap,
        etiket: il.ad,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            height: 118,
            width: double.infinity,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(fit: StackFit.expand, children: [
                Hero(tag: 'il_${il.plaka}', child: _IlFotografi(il, genislik: 500)),
                Positioned(
                  left: 8,
                  top: 8,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(6)),
                    child: Text(il.plaka, style: Yazi.metin(11, agirlik: 800, renk: const Color(0xFF222222))),
                  ),
                ),
              ]),
            ),
          ),
          const SizedBox(height: 7),
          Text(il.ad,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(15, agirlik: 800, renk: Renk.gece)),
          Text('${noktaliSayi(il.sayi)} yer', style: Yazi.metin(12, renk: Renk.soluk)),
        ]),
      );
}

class _AramaKutusu extends StatelessWidget {
  final TextEditingController c;
  final String ipucu;
  final VoidCallback onDegisti;
  const _AramaKutusu(this.c, this.ipucu, this.onDegisti);

  @override
  Widget build(BuildContext context) => Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Renk.yuzey,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Renk.kumCizgi),
        ),
        child: Row(children: [
          Ikon(Ikonlar.ara, boyut: 19, renk: Renk.soluk),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: c,
              onChanged: (_) => onDegisti(),
              cursorColor: Renk.kobalt,
              style: Yazi.metin(15, agirlik: 600, renk: Renk.gece),
              decoration: InputDecoration(
                hintText: ipucu,
                hintStyle: Yazi.metin(15, agirlik: 500, renk: Renk.soluk),
                isCollapsed: true,
                contentPadding: EdgeInsets.zero,
                filled: false,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
          if (c.text.isNotEmpty)
            Dokun(
              etiket: 'Aramayı temizle',
              onTap: () {
                c.clear();
                onDegisti();
              },
              child: Ikon(Ikonlar.kapat, boyut: 17, renk: Renk.soluk),
            ),
        ]),
      );
}

// ---------------------------------------------------------------- İl

class IlEkrani extends StatefulWidget {
  final Il il;
  final String ilkKategori;
  final String? ilkIlce;
  const IlEkrani({super.key, required this.il, this.ilkKategori = 'one', this.ilkIlce});

  @override
  State<IlEkrani> createState() => _IlEkraniState();
}

class _IlEkraniState extends State<IlEkrani> {
  late String kategori = widget.ilkKategori;
  late String? ilce = widget.ilkIlce;
  final arama = TextEditingController();
  List<Yer>? yerler;
  bool guncelleniyor = false;
  int gosterilen = 60;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    final l = await IlVerisi.yerler(widget.il.plaka);
    if (!mounted) return;
    setState(() {
      yerler = l;
      // İlçe seçilerek açıldıysa o ilçede yeri olan ilk kategoriye geç
      if (ilce != null && !_kategoridekiler(l, kategori).any((y) => y.ilce == ilce)) {
        for (final k in yerKategorileri) {
          if (_kategoridekiler(l, k.id).any((y) => y.ilce == ilce)) {
            kategori = k.id;
            break;
          }
        }
      }
    });
  }

  @override
  void dispose() {
    arama.dispose();
    super.dispose();
  }

  Future<void> guncelle() async {
    setState(() => guncelleniyor = true);
    try {
      final n = await IlVerisi.guncelle(widget.il.plaka);
      await _yukle();
      if (mounted) mesajGoster(context, '${widget.il.ad} güncellendi · ${noktaliSayi(n)} yer');
    } catch (_) {
      if (mounted)
        mesajGoster(context, 'Şu an güncellenemedi; internet bağlantını kontrol edip tekrar dene.', hata: true);
    } finally {
      if (mounted) setState(() => guncelleniyor = false);
    }
  }

  String _kucuk(String s) => s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();

  List<Yer> _kategoridekiler(List<Yer> l, String k) => k == 'one'
      ? (l.where((y) => y.oneCikan).toList()
        ..sort((a, b) => (b.gorsel.isNotEmpty ? 1 : 0).compareTo(a.gorsel.isNotEmpty ? 1 : 0)))
      : l.where((y) => y.kategori == k).toList();

  @override
  Widget build(BuildContext context) {
    final il = widget.il;
    final ust = MediaQuery.paddingOf(context).top;
    final alt = MediaQuery.paddingOf(context).bottom;
    final tum = yerler ?? const <Yer>[];
    final sayilar = {for (final k in yerKategorileri) k.id: _kategoridekiler(tum, k.id).length};
    final q = _kucuk(arama.text.trim());
    final kat = _kategoridekiler(tum, kategori);
    final ilceler = ({...kat.map((y) => y.ilce).where((s) => s.isNotEmpty), if (ilce != null) ilce!}.toList()..sort());
    final liste = kat
        .where((y) =>
            (ilce == null || y.ilce == ilce) && (q.isEmpty || _kucuk(y.ad).contains(q) || _kucuk(y.tur).contains(q)))
        .toList();
    if (kategori != 'one') liste.sort((a, b) => a.ad.compareTo(b.ad));
    final rehber = mekanlar.where((m) => m.sehir == il.ad).toList();
    final guncel = IlVerisi.sonGuncelleme(il.plaka);

    return Scaffold(
      backgroundColor: Renk.kum,
      body: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.pixels > n.metrics.maxScrollExtent - 600 && gosterilen < liste.length) {
            setState(() => gosterilen += 60);
          }
          return false;
        },
        child:
            CustomScrollView(physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()), slivers: [
          // Kaydırınca küçülüp üstte sabitlenen, aşağı çekince büyüyen fotoğraflı başlık
          SliverAppBar(
            pinned: true,
            stretch: true,
            expandedHeight: 270,
            backgroundColor: Renk.kum,
            surfaceTintColor: Colors.transparent,
            automaticallyImplyLeading: false,
            leadingWidth: 64,
            leading: Center(child: CamButon(Ikonlar.geri, etiket: 'Geri', onTap: () => Navigator.pop(context))),
            actions: [
              guncelleniyor
                  ? const SizedBox(
                      width: 44,
                      height: 44,
                      child: Padding(
                        padding: EdgeInsets.all(12),
                        child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                      ),
                    )
                  : CamButon(Ikonlar.yenile, etiket: 'Verileri güncelle', onTap: guncelle),
              const SizedBox(width: 16),
            ],
            flexibleSpace: LayoutBuilder(builder: (context, c) {
              final acik = ((c.maxHeight - kToolbarHeight - ust) / (270 - kToolbarHeight)).clamp(0.0, 1.0);
              return FlexibleSpaceBar(
                collapseMode: CollapseMode.parallax,
                stretchModes: const [StretchMode.zoomBackground, StretchMode.blurBackground],
                centerTitle: true,
                title: Opacity(
                  opacity: (1 - acik * 3).clamp(0.0, 1.0),
                  child: Text(il.ad, style: Yazi.metin(17, agirlik: 800, renk: Colors.white)),
                ),
                background: Stack(fit: StackFit.expand, children: [
                  Hero(tag: 'il_${il.plaka}', child: KenBurns(child: _IlFotografi(il, genislik: 1920))),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x80000000), Color(0x00000000), Color(0xC0000000)],
                        stops: [0, .4, 1],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    right: 20,
                    bottom: 18,
                    child: Opacity(
                      opacity: acik,
                      child: Belir(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text('${il.plaka} · ${buyukHarf(il.ad)}', style: Yazi.ust(renk: Colors.white70)),
                          const SizedBox(height: 4),
                          Text(il.ad, style: Yazi.baslik(36, renk: Colors.white)),
                          if (yerler != null)
                            SayiSayaci(tum.length, son: ' yer', stil: Yazi.metin(14, renk: Colors.white70)),
                        ]),
                      ),
                    ),
                  ),
                  if (_sehirGorseli(il.ad, il.plaka) case final id?)
                    Positioned(
                      left: 150,
                      right: 12,
                      bottom: 4,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: GorselKaynagiYazisi(id, renk: Colors.white60),
                      ),
                    ),
                ]),
              );
            }),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                itemCount: yerKategorileri.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final k = yerKategorileri[i];
                  return Cip(
                    k.ad,
                    secili: k.id == kategori,
                    sayi: yerler == null ? null : '${sayilar[k.id]}',
                    onTap: () => setState(() {
                      kategori = k.id;
                      ilce = null;
                      gosterilen = 60;
                    }),
                  );
                },
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            sliver: SliverList.list(children: [
              Row(children: [
                Expanded(child: _AramaKutusu(arama, 'Bu kategoride ara', () => setState(() => gosterilen = 60))),
                if (ilceler.length > 1 || ilce != null) ...[
                  const SizedBox(width: 8),
                  PopupMenuButton<String?>(
                    tooltip: 'İlçe seç',
                    onSelected: (v) => setState(() {
                      ilce = v == '' ? null : v;
                      gosterilen = 60;
                    }),
                    itemBuilder: (_) => [
                      const PopupMenuItem(value: '', child: Text('Tüm ilçeler')),
                      for (final s in ilceler) PopupMenuItem(value: s, child: Text(s)),
                    ],
                    child: Container(
                      height: 50,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: ilce == null ? Renk.yuzey : Renk.koyuDolgu,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: ilce == null ? Renk.kumCizgi : Renk.koyuDolgu),
                      ),
                      alignment: Alignment.center,
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Ikon(Ikonlar.konum, boyut: 16, renk: ilce == null ? Renk.gece : Colors.white),
                        const SizedBox(width: 6),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 90),
                          child: Text(ilce ?? 'İlçe',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Yazi.metin(13, agirlik: 700, renk: ilce == null ? Renk.gece : Colors.white)),
                        ),
                      ]),
                    ),
                  ),
                ],
              ]),
              if (kategori == 'one' && rehber.isNotEmpty && q.isEmpty && ilce == null) ...[
                const SizedBox(height: 18),
                Text('Rehberimizden', style: Yazi.metin(17, agirlik: 800, renk: Renk.gece)),
                const SizedBox(height: 10),
                SizedBox(
                  height: 150,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: rehber.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (_, i) => _RehberKarti(
                      mekan: rehber[i],
                      onTap: () => Navigator.push(
                          context, MaterialPageRoute(builder: (_) => MekanDetayEkrani(mekan: rehber[i]))),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (yerler == null)
                const Padding(padding: EdgeInsets.only(top: 4), child: IskeletListe())
              else if (liste.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 30),
                  child: Text(
                    q.isNotEmpty
                        ? 'Aramana uyan yer bulunamadı.'
                        : ilce != null
                            ? '$ilce için bu kategoride kayıtlı yer yok. Başka bir kategori seç ya da tüm ilçelere bak.'
                            : 'Bu kategoride henüz kayıtlı yer yok. Sağ üstteki yenile düğmesiyle güncel veriyi çekebilirsin.',
                    style: Yazi.metin(14, satir: 21, renk: Renk.soluk),
                  ),
                )
              else
                Text('${noktaliSayi(liste.length)} sonuç', style: Yazi.metin(13, agirlik: 700, renk: Renk.soluk)),
            ]),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            sliver: SliverList.builder(
              itemCount: liste.length < gosterilen ? liste.length : gosterilen,
              itemBuilder: (_, i) => Belir(
                  sira: i < 10 ? i : 0,
                  child: YerSatiri(
                    yer: liste[i],
                    onTap: () => Navigator.push(
                        context, MaterialPageRoute(builder: (_) => YerDetayEkrani(yer: liste[i], ilAdi: il.ad))),
                  )),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 12, 20, 28 + alt),
              child: Text(
                '© OpenStreetMap katkıcıları · Wikidata${guncel == null ? '' : ' · ${guncel.day}.${guncel.month}.${guncel.year} güncel'}',
                style: Yazi.metin(11, renk: Renk.soluk),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _RehberKarti extends StatelessWidget {
  final Mekan mekan;
  final VoidCallback onTap;
  const _RehberKarti({required this.mekan, required this.onTap});

  @override
  Widget build(BuildContext context) => Dokun(
        onTap: onTap,
        etiket: mekan.ad,
        child: SizedBox(
          width: 140,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(fit: StackFit.expand, children: [
              Gorsel(mekan.id),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x00000000), Color(0xB3000000)],
                    stops: [.45, 1],
                  ),
                ),
              ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: Text(mekan.ad,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Yazi.metin(14, agirlik: 800, satir: 17, renk: Colors.white)),
              ),
            ]),
          ),
        ),
      );
}

class _KategoriKutusu extends StatelessWidget {
  final String kategori;
  final double boyut;
  const _KategoriKutusu(this.kategori, {this.boyut = 56});

  @override
  Widget build(BuildContext context) {
    final g = kategoriGorunumu(kategori);
    return Container(
      width: boyut,
      height: boyut,
      decoration: BoxDecoration(color: g.renk.withValues(alpha: .13)),
      alignment: Alignment.center,
      child: Ikon(g.ikon, boyut: boyut * .4, renk: g.renk),
    );
  }
}

class YerSatiri extends StatelessWidget {
  final Yer yer;
  final VoidCallback onTap;
  const YerSatiri({super.key, required this.yer, required this.onTap, this.ilAdi});
  final String? ilAdi;

  @override
  Widget build(BuildContext context) {
    final alt = [
      yer.tur,
      if (yer.ilce.isNotEmpty) yer.ilce,
      if (ilAdi != null && !yer.ilce.startsWith(ilAdi!)) ilAdi!,
      if (yer.mutfak.isNotEmpty) mutfakYaz(yer.mutfak)
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Dokun(
        onTap: onTap,
        etiket: yer.ad,
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Renk.yuzey,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Renk.kumCizgi),
          ),
          child: Row(children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 60,
                height: 60,
                child: yer.gorsel.isNotEmpty
                    ? AgGorsel(yer.gorsel, genislik: 330, yedek: _KategoriKutusu(yer.kategori, boyut: 60))
                    : _KategoriKutusu(yer.kategori, boyut: 60),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(yer.ad,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: Yazi.metin(15, agirlik: 800, renk: Renk.gece)),
                const SizedBox(height: 3),
                Text(alt, maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(12, renk: Renk.soluk)),
                if (yer.saatler.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(saatleriYaz(yer.saatler),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(11.5, renk: Renk.turkuazYazi)),
                ],
              ]),
            ),
            Ikon(Ikonlar.sag, boyut: 17, renk: Renk.soluk),
          ]),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Yer detayı

class YerDetayEkrani extends StatefulWidget {
  final Yer yer;
  final String ilAdi;
  const YerDetayEkrani({super.key, required this.yer, required this.ilAdi});

  @override
  State<YerDetayEkrani> createState() => _YerDetayEkraniState();
}

class _YerDetayEkraniState extends State<YerDetayEkrani> {
  late final Future<({String aciklama, String gorsel})?> wd =
      widget.yer.wikidata.isEmpty ? Future.value(null) : wikidataBilgisi(widget.yer.wikidata);

  Mekan get _haritaMekani => Mekan(
        id: widget.yer.id,
        ad: widget.yer.ad,
        sehir: widget.ilAdi,
        kategori: 'Şehir',
        aciklama: '',
        enlem: widget.yer.enlem,
        boylam: widget.yer.boylam,
        puan: 0,
        ziyaretSuresi: '',
        ucret: '',
        ikon: Icons.place,
      );

  Future<void> _ac(Uri u) async {
    if (!await launchUrl(u, mode: LaunchMode.externalApplication) && mounted) {
      mesajGoster(context, 'Açılamadı.', hata: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final y = widget.yer;
    final ust = MediaQuery.paddingOf(context).top;
    final alt = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: Renk.kum,
      body: FutureBuilder(
        future: wd,
        builder: (context, s) {
          final gorsel = y.gorsel.isNotEmpty ? y.gorsel : (s.data?.gorsel ?? '');
          final aciklama = s.data?.aciklama ?? '';
          return Stack(children: [
            ListView(padding: EdgeInsets.only(bottom: 110 + alt), children: [
              SizedBox(
                height: gorsel.isEmpty ? 190 + ust : 300 + ust,
                child: Stack(fit: StackFit.expand, children: [
                  if (gorsel.isEmpty)
                    _BuyukKategori(y.kategori)
                  else
                    AgGorsel(gorsel, genislik: 1920, yedek: _BuyukKategori(y.kategori)),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x59000000), Color(0x00000000)],
                        stops: [0, .4],
                      ),
                    ),
                  ),
                  Positioned(
                    top: ust + 8,
                    left: 16,
                    right: 16,
                    child: Row(children: [
                      CamButon(Ikonlar.geri, etiket: 'Geri', onTap: () => Navigator.pop(context)),
                      const Spacer(),
                      CamButon(Ikonlar.paylas,
                          ikonBoyutu: 19,
                          etiket: 'Paylaş',
                          onTap: () => SharePlus.instance.share(ShareParams(
                              text: '${y.ad} (${y.ilce.isEmpty ? widget.ilAdi : '${y.ilce}, ${widget.ilAdi}'})\n'
                                  'https://www.google.com/maps/search/?api=1&query=${y.enlem},${y.boylam}'))),
                    ]),
                  ),
                  if (gorsel.isNotEmpty) Positioned(right: 12, bottom: 10, child: FotoAtfi(gorsel)),
                ]),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(buyukHarf(y.tur), style: Yazi.ust(renk: kategoriGorunumu(y.kategori).renk)),
                  const SizedBox(height: 6),
                  Text(y.ad, style: Yazi.baslik(27, satir: 32, renk: Renk.gece)),
                  const SizedBox(height: 6),
                  Row(children: [
                    Ikon(Ikonlar.pinDolu, boyut: 14, renk: Renk.kobalt, dolu: true),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(y.ilce.isEmpty ? widget.ilAdi : '${y.ilce}, ${widget.ilAdi}',
                          style: Yazi.metin(14, renk: Renk.govde)),
                    ),
                  ]),
                  if (aciklama.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(aciklama[0].toUpperCase() + aciklama.substring(1),
                        style: Yazi.metin(15, satir: 22, renk: Renk.govde)),
                  ],
                  const SizedBox(height: 16),
                  Container(
                    decoration: kartSusu(yaricap: 18),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Column(children: [
                      if (y.saatler.isNotEmpty) _Bilgi(Ikonlar.saat, 'Açılış saatleri', saatleriYaz(y.saatler)),
                      if (y.mutfak.isNotEmpty) _Bilgi(Ikonlar.catal, 'Mutfak', mutfakYaz(y.mutfak)),
                      if (y.adres.isNotEmpty) _Bilgi(Ikonlar.konum, 'Adres', y.adres),
                      if (y.telefon.isNotEmpty)
                        _Bilgi(Ikonlar.bilgi, 'Telefon', y.telefon,
                            onTap: () => _ac(Uri(scheme: 'tel', path: y.telefon.replaceAll(' ', '')))),
                      if (y.web.isNotEmpty)
                        _Bilgi(Ikonlar.caprazOk, 'Web sitesi', y.web.replaceFirst(RegExp(r'^https?://(www\.)?'), ''),
                            onTap: () => _ac(Uri.parse(y.web.startsWith('http') ? y.web : 'https://${y.web}'))),
                      _Bilgi(Ikonlar.harita, 'Konum', '${y.enlem.toStringAsFixed(5)}, ${y.boylam.toStringAsFixed(5)}',
                          son: true),
                    ]),
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(18),
                    child: SizedBox(
                      height: 180,
                      child: AtlasHarita(mekanlar: [_haritaMekani], etkilesimli: false),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Dokun(
                    onTap: () => _ac(Uri.parse(y.osmAdresi)),
                    child: Text(y.wikidataKaydi ? 'Kaynak: Wikidata (CC0)' : '© OpenStreetMap katkıcıları',
                        style: Yazi.metin(11, renk: Renk.soluk)),
                  ),
                ]),
              ),
            ]),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: AltEylemCubugu(
                dolgu: EdgeInsets.fromLTRB(20, 12, 20, 12 + alt),
                child: AnaButon('Yol tarifi al',
                    solIkon: Ikonlar.yon,
                    yukseklik: 54,
                    onTap: () => yolTarifiAc(hedef: (enlem: y.enlem, boylam: y.boylam))),
              ),
            ),
          ]);
        },
      ),
    );
  }
}

class _BuyukKategori extends StatelessWidget {
  final String kategori;
  const _BuyukKategori(this.kategori);

  @override
  Widget build(BuildContext context) {
    final g = kategoriGorunumu(kategori);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [g.renk.withValues(alpha: .85), g.renk],
        ),
      ),
      child: Align(
        alignment: const Alignment(0, .3),
        child: Ikon(g.ikon, boyut: 64, renk: Colors.white.withValues(alpha: .9)),
      ),
    );
  }
}

class _Bilgi extends StatelessWidget {
  final String ikon, etiket, deger;
  final VoidCallback? onTap;
  final bool son;
  const _Bilgi(this.ikon, this.etiket, this.deger, {this.onTap, this.son = false});

  @override
  Widget build(BuildContext context) => Dokun(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(border: son ? null : Border(bottom: BorderSide(color: Renk.kumCizgi))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(padding: const EdgeInsets.only(top: 2), child: Ikon(ikon, boyut: 18, renk: Renk.govde)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(etiket, style: Yazi.metin(12, renk: Renk.soluk)),
                const SizedBox(height: 2),
                Text(deger,
                    style: Yazi.metin(14, agirlik: 700, satir: 20, renk: onTap == null ? Renk.gece : Renk.kobalt)),
              ]),
            ),
          ]),
        ),
      );
}

// Keşfet'teki yatay il şeridi: en çok yeri olan iller önde
class IlSeridi extends StatelessWidget {
  const IlSeridi({super.key});

  @override
  Widget build(BuildContext context) => FutureBuilder<List<Il>>(
        future: IlVerisi.iller(),
        builder: (context, s) {
          final l = [...?s.data]..sort((a, b) => b.sayi.compareTo(a.sayi));
          return SizedBox(
            height: 150,
            child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                itemCount: l.length,
                separatorBuilder: (_, __) => const SizedBox(width: 12),
                itemBuilder: (_, i) => Belir(
                      sira: i < 5 ? i : 0,
                      yon: Axis.horizontal,
                      kayma: 60,
                      child: SizedBox(
                        width: 130,
                        child: Dokun(
                          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => IlEkrani(il: l[i]))),
                          etiket: l[i].ad,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Stack(fit: StackFit.expand, children: [
                              Hero(tag: 'il_${l[i].plaka}', child: _IlFotografi(l[i], genislik: 500)),
                              const DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [Color(0x00000000), Color(0xB3000000)],
                                    stops: [.4, 1],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 10,
                                right: 10,
                                bottom: 10,
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(l[i].ad, style: Yazi.metin(15, agirlik: 800, renk: Colors.white)),
                                  Text('${noktaliSayi(l[i].sayi)} yer', style: Yazi.metin(11, renk: Colors.white70)),
                                ]),
                              ),
                            ]),
                          ),
                        ),
                      ),
                    )),
          );
        },
      );
}
