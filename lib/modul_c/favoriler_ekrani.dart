import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../modul_b/mekan_detay_ekrani.dart';
import '../modul_b/mekanlar_ekrani.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';
import '../ortak/katalog.dart';
import '../ortak/modeller.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'favori_durumu.dart';
import 'konum_durumu.dart';
import 'mesafe_hesapla.dart';

// MODÜL C (Sümeyye Doğdu) - Favorilerim (tasarımdaki "09 Favoriler")
//  - Izgara / liste görünümü arasında geçiş
//  - Favoriler içinde arama ve kategori çipleri (her çipte o kategorideki sayı)
//  - Kalbe dokununca yer favorilerden çıkar; alttaki lacivert bildirimdeki
//    "Geri al" ile aynı sıraya geri döner (5 saniye boyunca)
class FavorilerEkrani extends StatefulWidget {
  const FavorilerEkrani({super.key});

  @override
  State<FavorilerEkrani> createState() => _FavorilerEkraniState();
}

class _FavorilerEkraniState extends State<FavorilerEkrani> {
  final arama = TextEditingController();
  bool izgara = true;
  String? kategori; // null = Tümü
  ({Mekan mekan, ({int sira, DateTime? tarih}) eski})? sonCikarilan;
  Timer? _zamanlayici;

  @override
  void dispose() {
    arama.dispose();
    _zamanlayici?.cancel();
    super.dispose();
  }

  Future<void> cikar(Mekan m) async {
    final eski = await context.read<FavoriDurumu>().cikar(m.id);
    if (eski == null || !mounted) return;
    _zamanlayici?.cancel();
    setState(() => sonCikarilan = (mekan: m, eski: eski));
    _zamanlayici = Timer(const Duration(seconds: 5), () {
      if (mounted) setState(() => sonCikarilan = null);
    });
  }

  void geriAl() {
    final s = sonCikarilan;
    if (s == null) return;
    context.read<FavoriDurumu>().geriAl(s.mekan.id, s.eski);
    _zamanlayici?.cancel();
    setState(() => sonCikarilan = null);
  }

  void ac(Mekan m) => Navigator.push(context, MaterialPageRoute(builder: (_) => MekanDetayEkrani(mekan: m)));

  @override
  Widget build(BuildContext context) {
    final tumu = context.watch<FavoriDurumu>().favoriler;
    final konum = context.watch<KonumDurumu>();
    final ust = MediaQuery.paddingOf(context).top;
    final alt = MediaQuery.paddingOf(context).bottom;
    final sehirSayisi = tumu.map((m) => m.sehir).toSet().length;

    final sayilar = <String, int>{for (final k in kategoriler) k: tumu.where((m) => m.kategori == k).length};
    final q = arama.text.trim().toLowerCase();
    final liste = tumu.where((m) {
      if (kategori != null && m.kategori != kategori) return false;
      if (q.isEmpty) return true;
      return m.ad.toLowerCase().contains(q) || m.sehir.toLowerCase().contains(q) || m.konumYazisi.toLowerCase().contains(q);
    }).toList();

    final sayfa = Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: Renk.kum,
      body: Stack(children: [
        CustomScrollView(slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(24, ust + 8, 24, 0),
            sliver: SliverList.list(children: [
              Row(children: [
                if (sayfa) ...[
                  BeyazYuvarlakButon(Ikonlar.geri, etiket: 'Geri', onTap: () => Navigator.pop(context)),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Favorilerim', style: Yazi.baslik(32, satir: 36, aralik: -1, renk: Renk.gece)),
                    const SizedBox(height: 2),
                    Text('${tumu.length} kayıtlı yer · $sehirSayisi şehir', style: Yazi.metin(13, renk: Renk.soluk)),
                  ]),
                ),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(color: Renk.kumKart, borderRadius: BorderRadius.circular(14)),
                  child: Row(children: [
                    _GorunumDugmesi(Ikonlar.izgara, 'Izgara görünümü', izgara, () => setState(() => izgara = true)),
                    const SizedBox(width: 2),
                    _GorunumDugmesi(Ikonlar.liste, 'Liste görünümü', !izgara, () => setState(() => izgara = false)),
                  ]),
                ),
              ]),
              const SizedBox(height: 14),
              Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                decoration: BoxDecoration(
                  color: Renk.yuzey,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Renk.kumCizgi),
                ),
                child: Row(children: [
                  Ikon(Ikonlar.ara, boyut: 18, renk: Renk.soluk),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: arama,
                      onChanged: (_) => setState(() {}),
                      style: Yazi.metin(15, agirlik: 500, renk: Renk.gece),
                      cursorColor: Renk.kobalt,
                      decoration: InputDecoration.collapsed(
                        hintText: 'Favorilerinde ara',
                        hintStyle: Yazi.metin(15, agirlik: 500, renk: Renk.soluk),
                      ).copyWith(enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false),
                    ),
                  ),
                  if (arama.text.isNotEmpty)
                    Dokun(
                      etiket: 'Aramayı temizle',
                      onTap: () => setState(arama.clear),
                      child: Ikon(Ikonlar.kapat, boyut: 18, renk: Renk.soluk),
                    ),
                ]),
              ),
              const SizedBox(height: 14),
            ]),
          ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 24),
                children: [
                  _SayiCipi('Tümü', tumu.length, kategori == null, () => setState(() => kategori = null)),
                  for (final k in kategoriler)
                    if (sayilar[k]! > 0) ...[
                      const SizedBox(width: 8),
                      _SayiCipi(k, sayilar[k]!, kategori == k, () => setState(() => kategori = k)),
                    ],
                ],
              ),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
          if (tumu.isEmpty)
            SliverToBoxAdapter(
              child: BosDurum(
                etiket: 'Favori yok',
                baslik: 'Kalbi olan yerler burada',
                mesaj: 'Beğendiğin yerlerdeki kalbe dokun; hepsi burada toplanır.',
                eylem: AnaButon('Yerleri keşfet',
                    yukseklik: 50,
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MekanlarEkrani()))),
              ),
            )
          else if (liste.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text('Aramana uyan favori bulunamadı.',
                    textAlign: TextAlign.center, style: Yazi.metin(14, renk: Renk.govde)),
              ),
            )
          else if (izgara)
            SliverPadding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 110 + alt),
              sliver: SliverGrid(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 13,
                  mainAxisSpacing: 18,
                  mainAxisExtent: 158 + 8 + 46,
                ),
                delegate: SliverChildBuilderDelegate(
                  (_, i) => _IzgaraKarti(mekan: liste[i], onTap: () => ac(liste[i]), onKalp: () => cikar(liste[i])),
                  childCount: liste.length,
                ),
              ),
            )
          else
            SliverPadding(
              padding: EdgeInsets.fromLTRB(24, 0, 24, 110 + alt),
              sliver: SliverList.separated(
                itemCount: liste.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) {
                  final m = liste[i];
                  final uzaklik =
                      konum.konumVar ? mesafeHesapla(konum.enlem!, konum.boylam!, m.enlem, m.boylam) : null;
                  return _ListeSatiri(mekan: m, uzaklik: uzaklik, onTap: () => ac(m), onKalp: () => cikar(m));
                },
              ),
            ),
        ]),
        // Geri al bildirimi (alt menünün hemen üstünde)
        if (sonCikarilan != null)
          Positioned(
            left: 16,
            right: 16,
            bottom: (sayfa ? 12 : 70) + (alt > 0 ? alt : 8),
            child: _GeriAlBildirimi(mekan: sonCikarilan!.mekan, onGeriAl: geriAl),
          ),
      ]),
    );
  }
}

class _GorunumDugmesi extends StatelessWidget {
  final String ikon, etiket;
  final bool secili;
  final VoidCallback onTap;
  const _GorunumDugmesi(this.ikon, this.etiket, this.secili, this.onTap);

  @override
  Widget build(BuildContext context) => Dokun(
        etiket: etiket,
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 38,
          height: 36,
          decoration: BoxDecoration(
            color: secili ? Renk.yuzey : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            boxShadow: secili ? const [BoxShadow(color: Color(0x140B1B3F), offset: Offset(0, 2), blurRadius: 6)] : null,
          ),
          alignment: Alignment.center,
          child: Ikon(ikon, boyut: 18, renk: secili ? Renk.gece : Renk.soluk),
        ),
      );
}

class _SayiCipi extends StatelessWidget {
  final String ad;
  final int sayi;
  final bool secili;
  final VoidCallback onTap;
  const _SayiCipi(this.ad, this.sayi, this.secili, this.onTap);

  @override
  Widget build(BuildContext context) => Dokun(
        onTap: onTap,
        etiket: '$ad $sayi',
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: secili ? Renk.koyuDolgu : Renk.yuzey,
            borderRadius: BorderRadius.circular(99),
            border: secili ? null : Border.all(color: Renk.kenar),
          ),
          alignment: Alignment.center,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(ad, style: Yazi.metin(13, agirlik: secili ? 700 : 600, renk: secili ? Colors.white : Renk.etiket)),
            const SizedBox(width: 6),
            Text('$sayi',
                style: Yazi.metin(13,
                    agirlik: secili ? 700 : 600, renk: secili ? Colors.white.withValues(alpha: 0.6) : Renk.soluk)),
          ]),
        ),
      );
}

class _KalpDugmesi extends StatelessWidget {
  final VoidCallback onTap;
  const _KalpDugmesi({required this.onTap});

  @override
  Widget build(BuildContext context) => Dokun(
        etiket: 'Favorilerden çıkar',
        onTap: onTap,
        child: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.95), shape: BoxShape.circle),
          alignment: Alignment.center,
          child: Ikon(Ikonlar.kalpDolu, boyut: 17, renk: Renk.kalp, dolu: true),
        ),
      );
}

class _IzgaraKarti extends StatelessWidget {
  final Mekan mekan;
  final VoidCallback onTap, onKalp;
  const _IzgaraKarti({required this.mekan, required this.onTap, required this.onKalp});

  @override
  Widget build(BuildContext context) => Dokun(
        onTap: onTap,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            height: 158,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(fit: StackFit.expand, children: [
                Hero(tag: 'mekan-${mekan.id}', child: Gorsel(mekan.id)),
                Positioned(top: 10, right: 10, child: _KalpDugmesi(onTap: onKalp)),
                Positioned(left: 10, bottom: 10, child: PuanRozeti(mekan.puan)),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(mekan.ad,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(15, agirlik: 700, renk: Renk.gece)),
              const SizedBox(height: 2),
              Row(children: [
                Ikon(Ikonlar.konum, boyut: 12, renk: Renk.soluk),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(_konum(mekan),
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(12, renk: Renk.soluk)),
                ),
              ]),
            ]),
          ),
        ]),
      );
}

// "Göreme, Nevşehir" gibi uzun konumlarda kartta yalnızca şehir yeterli olabilir;
// tasarımda doğa/tarih alanlarında şehir, şehir içi yerlerde "ilçe, şehir" yazıyor.
String _konum(Mekan m) => m.konumYazisi;

class _ListeSatiri extends StatelessWidget {
  final Mekan mekan;
  final double? uzaklik;
  final VoidCallback onTap, onKalp;
  const _ListeSatiri({required this.mekan, required this.uzaklik, required this.onTap, required this.onKalp});

  @override
  Widget build(BuildContext context) => Dokun(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
          decoration: kartSusu(yaricap: 20),
          child: Row(children: [
            ClipRRect(borderRadius: BorderRadius.circular(14), child: Gorsel(mekan.id, genislik: 72, yukseklik: 72)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(buyukHarf(mekan.ustEtiket), style: Yazi.ust(boyut: 10)),
                const SizedBox(height: 3),
                Text(mekan.ad,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(15, agirlik: 700, renk: Renk.gece)),
                const SizedBox(height: 3),
                Row(children: [
                  Ikon(Ikonlar.yildizDolu, boyut: 12, renk: Renk.kehribar, dolu: true),
                  const SizedBox(width: 3),
                  Text(puanYazisi(mekan.puan), style: Yazi.metin(12, agirlik: 700, renk: Renk.gece)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      uzaklik == null ? mekan.konumYazisi : '${mekan.konumYazisi} · ${mesafeYazisi(uzaklik!)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Yazi.metin(12, renk: Renk.soluk),
                    ),
                  ),
                ]),
              ]),
            ),
            const SizedBox(width: 6),
            Dokun(
              etiket: 'Favorilerden çıkar',
              onTap: onKalp,
              child: Container(
                width: 36,
                height: 36,
                decoration: const BoxDecoration(color: Color(0xFFFDECEC), shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Ikon(Ikonlar.kalpDolu, boyut: 17, renk: Renk.kalp, dolu: true),
              ),
            ),
          ]),
        ),
      );
}

class _GeriAlBildirimi extends StatelessWidget {
  final Mekan mekan;
  final VoidCallback onGeriAl;
  const _GeriAlBildirimi({required this.mekan, required this.onGeriAl});

  @override
  Widget build(BuildContext context) => Container(
        height: 56,
        padding: const EdgeInsets.fromLTRB(10, 0, 8, 0),
        decoration: BoxDecoration(
          color: Renk.koyuDolgu,
          borderRadius: BorderRadius.circular(18),
          boxShadow: const [BoxShadow(color: Color(0x990B1B3F), offset: Offset(0, 16), blurRadius: 32, spreadRadius: -12)],
        ),
        child: Row(children: [
          ClipRRect(borderRadius: BorderRadius.circular(12), child: Gorsel(mekan.id, genislik: 38, yukseklik: 38)),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: mekan.ad, style: const TextStyle(fontWeight: FontWeight.w700)),
                const TextSpan(text: ' favorilerden çıkarıldı'),
              ]),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Yazi.metin(13, satir: 18, renk: Colors.white),
            ),
          ),
          const SizedBox(width: 12),
          Dokun(
            onTap: onGeriAl,
            child: Container(
              height: 38,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(color: const Color(0x1FFFFFFF), borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Ikon(Ikonlar.geriAl, boyut: 15, renk: Renk.mavi200),
                const SizedBox(width: 5),
                Text('Geri al', style: Yazi.metin(13, agirlik: 800, renk: Renk.mavi200)),
              ]),
            ),
          ),
        ]),
      );
}
