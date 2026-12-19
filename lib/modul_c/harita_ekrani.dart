import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../modul_b/mekan_detay_ekrani.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';
import '../ortak/katalog.dart';
import '../ortak/modeller.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'atlas_harita.dart';
import 'favori_durumu.dart';
import 'konum_durumu.dart';
import 'mesafe_hesapla.dart';
import 'yol_tarifi.dart';

// MODÜL C (Sümeyye Doğdu) - Harita
//
// Harita bütün ekranı kaplıyor. Üstte beyaz başlık kartı ve kategori çipleri
// (rota ekranındaki gibi gölgeli beyaz kutular). Altta yukarı çekilebilen
// beyaz kart: seçili yerin özeti ve listedeki diğer yerler.
// mekanListesi verilirse (ör. Mekanlar ekranındaki "Harita" görünümü) yalnızca
// o yerler gösterilir.
class HaritaEkrani extends StatefulWidget {
  final bool sekmeIcinde;
  final Mekan? seciliMekan;
  final String? sehir;
  final bool sadeceFavoriler;
  final List<Mekan>? mekanListesi;
  final String? baslik;

  const HaritaEkrani({
    super.key,
    this.sekmeIcinde = false,
    this.seciliMekan,
    this.sehir,
    this.sadeceFavoriler = false,
    this.mekanListesi,
    this.baslik,
  });

  @override
  State<HaritaEkrani> createState() => _HaritaEkraniState();
}

const _golge = [BoxShadow(color: Color(0x400B1B3F), offset: Offset(0, 10), blurRadius: 24, spreadRadius: -8)];

class _HaritaEkraniState extends State<HaritaEkrani> {
  late String filtre = widget.sadeceFavoriler ? 'Favoriler' : 'Tümü';
  late String? sehirFiltresi = widget.sehir;
  late Mekan? secili = widget.seciliMekan;

  List<Mekan> liste(FavoriDurumu favori) => (widget.mekanListesi ?? mekanlar).where((m) {
        if (sehirFiltresi != null && m.sehir != sehirFiltresi) return false;
        if (filtre == 'Tümü') return true;
        if (filtre == 'Favoriler') return favori.favorideMi(m.id);
        return m.kategori == filtre;
      }).toList();

  Future<void> konumBul() async {
    final k = context.read<KonumDurumu>();
    await k.konumAl();
    if (mounted && !k.konumVar) mesajGoster(context, k.hata ?? 'Konum alınamadı', hata: true);
  }

  @override
  Widget build(BuildContext context) {
    final favori = context.watch<FavoriDurumu>();
    final konum = context.watch<KonumDurumu>();
    final gosterilen = liste(favori);
    if (secili != null && !gosterilen.contains(secili)) secili = null;
    final mq = MediaQuery.of(context);
    final ust = mq.padding.top;
    final altMenu = widget.sekmeIcinde ? 58.0 + (mq.padding.bottom > 0 ? mq.padding.bottom : 8.0) : 0.0;
    final altOran = mq.size.height > mq.size.width * 1.2 ? 0.34 : 0.24;
    final baslik = widget.baslik ?? sehirFiltresi ?? 'Türkiye haritası';

    return Scaffold(
      backgroundColor: const Color(0xFFCFE2F3),
      body: Stack(children: [
        Positioned.fill(
          child: AtlasHarita(
            mekanlar: gosterilen,
            secili: secili,
            turkiyeGorunumu: sehirFiltresi == null && widget.seciliMekan == null && widget.mekanListesi == null,
            konum: konum.konumVar ? (enlem: konum.enlem!, boylam: konum.boylam!) : null,
            kenarBosluk: EdgeInsets.fromLTRB(16, ust + 120, 70, mq.size.height * altOran + 12),
            onSec: (m) => setState(() => secili = m),
            onBosTikla: () => setState(() => secili = null),
          ),
        ),
        // Üst: başlık kartı + çipler
        Positioned(
          top: ust + 6,
          left: 0,
          right: 0,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                if (!widget.sekmeIcinde) ...[
                  _HaritaDugmesi(Ikonlar.geri, etiket: 'Geri', boyut: 48, onTap: () => Navigator.pop(context)),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: Container(
                    height: 48,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration:
                        BoxDecoration(color: Renk.yuzey, borderRadius: BorderRadius.circular(16), boxShadow: _golge),
                    child: Row(children: [
                      Ikon(Ikonlar.harita, boyut: 18, renk: Renk.kobalt),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(baslik,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Yazi.metin(13, agirlik: 700, renk: Renk.gece)),
                          Text('${gosterilen.length} yer gösteriliyor', style: Yazi.metin(11, renk: Renk.soluk)),
                        ]),
                      ),
                      if (sehirFiltresi != null && widget.mekanListesi == null)
                        Dokun(
                          onTap: () => setState(() => sehirFiltresi = null),
                          child: Text('Tüm Türkiye', style: Yazi.metin(12, agirlik: 700, renk: Renk.kobalt)),
                        ),
                    ]),
                  ),
                ),
              ]),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                children: [
                  for (final f in ['Tümü', 'Favoriler', ...kategoriler]) ...[
                    if (f != 'Tümü') const SizedBox(width: 8),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(99),
                        boxShadow: const [BoxShadow(color: Color(0x1A0B1B3F), offset: Offset(0, 4), blurRadius: 10)],
                      ),
                      child: Cip(
                        f == 'Favoriler' ? 'Favoriler ${favori.sayi}' : f,
                        secili: filtre == f,
                        yukseklik: 36,
                        yaziBoyutu: 13,
                        yatay: 14,
                        kenar: Colors.transparent,
                        on: f == 'Favoriler'
                            ? Ikon(Ikonlar.kalpDolu, boyut: 13, renk: filtre == f ? Colors.white : Renk.kalp, dolu: true)
                            : null,
                        onTap: () => setState(() {
                          filtre = f;
                          secili = null;
                        }),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ]),
        ),
        // Sağ: konum düğmesi
        Positioned(
          right: 16,
          top: ust + 120,
          child: _HaritaDugmesi(
            konum.konumVar ? Ikonlar.hedef : Ikonlar.yon,
            etiket: 'Konumumu bul',
            renk: Renk.kobalt,
            yukleniyor: konum.yukleniyor,
            onTap: konumBul,
          ),
        ),
        // Alt kart
        Padding(
          padding: EdgeInsets.only(bottom: altMenu),
          child: DraggableScrollableSheet(
            initialChildSize: altOran,
            minChildSize: 0.12,
            maxChildSize: 0.86,
            snap: true,
            snapSizes: [altOran],
            builder: (context, kaydirma) => Container(
              decoration: BoxDecoration(
                color: Renk.yuzey,
                borderRadius: BorderRadius.vertical(top: Radius.circular(30)),
                boxShadow: [BoxShadow(color: Color(0x240B1B3F), offset: Offset(0, -12), blurRadius: 40)],
              ),
              child: ListView(
                controller: kaydirma,
                padding: EdgeInsets.fromLTRB(20, 10, 20, widget.sekmeIcinde ? 16 : mq.padding.bottom + 16),
                children: [
                  Center(
                    child: Container(
                      width: 38,
                      height: 5,
                      decoration: BoxDecoration(color: Renk.kenar, borderRadius: BorderRadius.circular(99)),
                    ),
                  ),
                  const SizedBox(height: 14),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    switchInCurve: Curves.easeOutCubic,
                    transitionBuilder: (c, a) => FadeTransition(
                      opacity: a,
                      child: SizeTransition(sizeFactor: a, axisAlignment: -1, child: c),
                    ),
                    child: secili == null
                        ? Padding(
                            key: const ValueKey('ipucu'),
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text(
                                gosterilen.isEmpty ? 'Bu filtrede yer yok' : 'Yakındaki yerler',
                                style: Yazi.baslik(22, satir: 26, aralik: -0.4, renk: Renk.gece),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                gosterilen.isEmpty
                                    ? (filtre == 'Favoriler' ? 'Henüz favorin yok.' : 'Başka bir kategori dene.')
                                    : 'Haritada bir noktaya ya da listede bir yere dokun.',
                                style: Yazi.metin(13, renk: Renk.soluk),
                              ),
                            ]),
                          )
                        : _SeciliPanel(key: ValueKey(secili!.id), mekan: secili!, favori: favori, konum: konum),
                  ),
                  const SizedBox(height: 12),
                  for (final m in gosterilen)
                    if (m != secili) _YerSatiri(mekan: m, konum: konum, onTap: () => setState(() => secili = m)),
                ],
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

class _HaritaDugmesi extends StatelessWidget {
  final String ikon;
  final String etiket;
  final double boyut;
  final Color? renk;
  final bool yukleniyor;
  final VoidCallback onTap;
  const _HaritaDugmesi(this.ikon,
      {required this.etiket, required this.onTap, this.boyut = 46, this.renk, this.yukleniyor = false});

  @override
  Widget build(BuildContext context) => Dokun(
        etiket: etiket,
        onTap: yukleniyor ? null : onTap,
        child: Container(
          width: boyut,
          height: boyut,
          decoration: BoxDecoration(
            color: Renk.yuzey,
            borderRadius: BorderRadius.circular(boyut >= 48 ? 16 : 14),
            boxShadow: _golge,
          ),
          alignment: Alignment.center,
          child: yukleniyor
              ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Renk.kobalt))
              : Ikon(ikon, boyut: 20, renk: (renk ?? Renk.gece)),
        ),
      );
}

class _YerSatiri extends StatelessWidget {
  final Mekan mekan;
  final KonumDurumu konum;
  final VoidCallback onTap;
  const _YerSatiri({required this.mekan, required this.konum, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final u = konum.uzaklik(mekan.enlem, mekan.boylam);
    return Dokun(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(children: [
          ClipRRect(borderRadius: BorderRadius.circular(14), child: Gorsel(mekan.id, genislik: 52, yukseklik: 52)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(mekan.ad,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(14, agirlik: 700, renk: Renk.gece)),
              const SizedBox(height: 2),
              Text(mekan.konumYazisi,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(12, renk: Renk.soluk)),
            ]),
          ),
          const SizedBox(width: 8),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Row(children: [
              Ikon(Ikonlar.yildizDolu, boyut: 12, renk: Renk.kehribar, dolu: true),
              const SizedBox(width: 3),
              Text(puanYazisi(mekan.puan), style: Yazi.metin(12, agirlik: 700, renk: Renk.gece)),
            ]),
            if (u != null) ...[
              const SizedBox(height: 2),
              Text(mesafeYazisi(u), style: Yazi.metin(11, agirlik: 600, renk: Renk.soluk)),
            ],
          ]),
        ]),
      ),
    );
  }
}

class _SeciliPanel extends StatelessWidget {
  final Mekan mekan;
  final FavoriDurumu favori;
  final KonumDurumu konum;
  const _SeciliPanel({super.key, required this.mekan, required this.favori, required this.konum});

  @override
  Widget build(BuildContext context) {
    final uzaklik = konum.uzaklik(mekan.enlem, mekan.boylam);
    final kayitli = favori.favorideMi(mekan.id);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        ClipRRect(borderRadius: BorderRadius.circular(18), child: Gorsel(mekan.id, genislik: 84, yukseklik: 84)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(buyukHarf(mekan.ustEtiket), style: Yazi.ust()),
            const SizedBox(height: 4),
            Text(mekan.ad,
                maxLines: 2, overflow: TextOverflow.ellipsis, style: Yazi.baslik(21, satir: 25, aralik: -0.4, renk: Renk.gece)),
            const SizedBox(height: 6),
            Row(children: [
              Ikon(Ikonlar.yildizDolu, boyut: 13, renk: Renk.kehribar, dolu: true),
              const SizedBox(width: 4),
              Text(puanYazisi(mekan.puan), style: Yazi.metin(13, agirlik: 700, renk: Renk.gece)),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  uzaklik == null ? mekan.konumYazisi : '${mesafeYazisi(uzaklik)} uzakta',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Yazi.metin(13, renk: Renk.soluk),
                ),
              ),
            ]),
          ]),
        ),
        Dokun(
          etiket: kayitli ? 'Favorilerden çıkar' : 'Favorilere ekle',
          onTap: () => favori.degistir(mekan.id),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Renk.gri100)),
            alignment: Alignment.center,
            child: Ikon(kayitli ? Ikonlar.kalpDolu : Ikonlar.kalp,
                boyut: 18, renk: kayitli ? Renk.kalp : Renk.gece, dolu: kayitli),
          ),
        ),
      ]),
      const SizedBox(height: 14),
      Row(children: [
        Expanded(
          child: IkincilButon('Ayrıntılar',
              yukseklik: 50,
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MekanDetayEkrani(mekan: mekan)))),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: AnaButon(
            'Yol tarifi',
            solIkon: Ikonlar.yon,
            yukseklik: 50,
            yaziBoyutu: 15,
            onTap: () => yolTarifiAc(
              hedef: (enlem: mekan.enlem, boylam: mekan.boylam),
              baslangic: konum.konumVar ? (enlem: konum.enlem!, boylam: konum.boylam!) : null,
            ),
          ),
        ),
      ]),
      const SizedBox(height: 8),
    ]);
  }
}
