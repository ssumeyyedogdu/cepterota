import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../modul_b/mekan_detay_ekrani.dart';
import '../modul_c/atlas_harita.dart';
import '../modul_c/harita_ekrani.dart';
import '../modul_c/konum_durumu.dart';
import '../ortak/bilesenler.dart';
import '../ortak/katalog.dart';
import '../ortak/modeller.dart';
import '../ortak/tema.dart';
import 'yeni_gezi_ekrani.dart';

// MODÜL A (Neşe Şeker) - Şehir sayfası
// Fotoğraf + serif şehir adı; altında şehrin yerlerini gösteren küçük harita
// ve yerlerin listesi. Tek birincil eylem: bu şehirde rota oluştur.
class SehirDetayEkrani extends StatefulWidget {
  final Sehir sehir;
  const SehirDetayEkrani({super.key, required this.sehir});

  @override
  State<SehirDetayEkrani> createState() => _SehirDetayEkraniState();
}

class _SehirDetayEkraniState extends State<SehirDetayEkrani> {
  String kategori = 'Tümü';
  Mekan? secili;

  @override
  Widget build(BuildContext context) {
    final s = widget.sehir;
    final konum = context.watch<KonumDurumu>();
    final tumu = sehrinMekanlari(s.ad)..sort((a, b) => b.puan.compareTo(a.puan));
    final liste = tumu.where((m) => kategori == 'Tümü' || m.kategori == kategori).toList();
    final sekmeler = ['Tümü', ...kategoriler.where((k) => tumu.any((m) => m.kategori == k))];
    final uzaklik = konum.uzaklik(s.enlem, s.boylam);

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            stretch: true,
            backgroundColor: Tema.zemin(context),
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: YuvarlakButon(ikon: Icons.arrow_back_rounded, ipucu: 'Geri', onTap: () => Navigator.pop(context)),
            ),
            flexibleSpace: FlexibleSpaceBar(
              stretchModes: const [StretchMode.zoomBackground],
              background: Stack(fit: StackFit.expand, children: [
                Gorsel('sehir_${s.id}'),
                const DecoratedBox(decoration: altKarartma),
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 18,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    UstEtiket(s.bolge, renk: Colors.white70),
                    const SizedBox(height: 4),
                    Text(s.ad, style: Tema.baslik(context, boyut: 44, renk: Colors.white)),
                    const SizedBox(height: 6),
                    GorselKaynagiYazisi('sehir_${s.id}', renk: Colors.white60),
                  ]),
                ),
              ]),
            ),
          ),
          SliverToBoxAdapter(
            child: ortalanmis(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(s.aciklama, style: Tema.govde(context, boyut: 16)),
                  const SizedBox(height: 18),
                  VeriSatiri([
                    (deger: '${tumu.length}', etiket: 'yer'),
                    (deger: s.kategori, etiket: 'öne çıkan'),
                    (deger: uzaklik == null ? '—' : '${uzaklik.round()} km', etiket: 'uzaklık'),
                  ], boyut: 20),
                  const SizedBox(height: 20),
                  FilledButton(
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                    onPressed: () =>
                        Navigator.push(context, MaterialPageRoute(builder: (_) => YeniGeziEkrani(sehir: s.ad))),
                    child: Text('${s.ad} rotası oluştur'),
                  ),
                ]),
              ),
            ),
          ),
          // Şehrin haritası: yerler ve seçili olan
          SliverToBoxAdapter(
            child: Bolum('Haritada', eylem: 'Büyük harita', onEylem: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => HaritaEkrani(sehir: s.ad)));
            }),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(Tema.kose),
                child: SizedBox(
                  height: 220,
                  child: AtlasHarita(
                    mekanlar: liste,
                    secili: secili,
                    kenarBosluk: const EdgeInsets.all(30),
                    onSec: (m) => setState(() => secili = m),
                    onBosTikla: () => setState(() => secili = null),
                  ),
                ),
              ),
            ),
          ),
          const SliverToBoxAdapter(child: Bolum('Gezilecek yerler')),
          SliverToBoxAdapter(
            child: MetinSekmeleri(secenekler: sekmeler, secili: kategori, onSecim: (k) => setState(() => kategori = k)),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 40),
            sliver: SliverList.separated(
              itemCount: liste.length,
              separatorBuilder: (_, __) => const Divider(),
              itemBuilder: (context, i) {
                final m = liste[i];
                final km = konum.uzaklik(m.enlem, m.boylam);
                return MekanSatiri(
                  mekan: m,
                  secili: m == secili,
                  deger: km == null ? m.ziyaretSuresi : '${km.toStringAsFixed(km < 100 ? 1 : 0).replaceAll('.', ',')} km',
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MekanDetayEkrani(mekan: m))),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
