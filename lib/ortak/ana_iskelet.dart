import 'dart:ui';

import 'package:flutter/material.dart';

import '../modul_a/kesfet_ekrani.dart';
import '../modul_a/profil_ekrani.dart';
import '../modul_c/ai_planlayici_ekrani.dart';
import '../modul_b/gezilerim_ekrani.dart';
import '../modul_c/harita_ekrani.dart';
import 'ikonlar.dart';
import 'tasarim.dart';
import 'tema.dart';

// ORTAK ÇEKİRDEK - Uygulamanın ana iskeleti (alt sekme çubuğu)
//   Keşfet (A) · Haritam (C) · AI Rota (A) · Gezilerim (B) · Profil (A)
// Favoriler Profil'den ve Haritam'daki "Favoriler" filtresinden açılıyor.
// IndexedStack sayesinde sekmeler arasında geçince her sekmenin kaydırma
// konumu ve seçimleri korunuyor.
class AnaIskelet extends StatefulWidget {
  const AnaIskelet({super.key});

  static const kesfet = 0, harita = 1, aiRota = 2, gezilerim = 3, profil = 4;

  // Seçili sekme; açılan alt ekranlar da (ör. Mekanlar) bunu değiştirebiliyor
  static final seciliSekme = ValueNotifier<int>(0);

  // Alt ekranlardan sekme değiştirmek için: açık sayfaları kapatıp sekmeye geçer
  static void sekmeyeGec(BuildContext context, int sekme) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    seciliSekme.value = sekme;
  }

  @override
  State<AnaIskelet> createState() => _AnaIskeletState();
}

class _AnaIskeletState extends State<AnaIskelet> {
  int get sekme => AnaIskelet.seciliSekme.value;

  void sekmeSec(int i) => AnaIskelet.seciliSekme.value = i;

  void _degisti() => setState(() {});

  @override
  void initState() {
    super.initState();
    AnaIskelet.seciliSekme.addListener(_degisti);
  }

  @override
  void dispose() {
    AnaIskelet.seciliSekme.removeListener(_degisti);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBody: true, // içerik yarı saydam menünün altından akar
      body: _SekmeGecisi(
        index: sekme,
        children: const [
          KesfetEkrani(),
          HaritaEkrani(sekmeIcinde: true),
          AiPlanlayiciEkrani(),
          GezilerimEkrani(),
          ProfilEkrani(),
        ],
      ),
      bottomNavigationBar: AltMenu(secili: sekme, onSecim: sekmeSec),
    );
  }
}

// Açılan alt ekranlarda da (tasarımdaki gibi) alt menüyü gösterir
Widget altMenuyle(BuildContext context, int secili) =>
    AltMenu(secili: secili, onSecim: (i) => AnaIskelet.sekmeyeGec(context, i));

// Tasarımdaki alt menü: beyaz %95, bulanık arka plan, seçili sekmede açık mavi hap
class AltMenu extends StatelessWidget {
  final int secili;
  final ValueChanged<int> onSecim;
  const AltMenu({super.key, required this.secili, required this.onSecim});

  static const ogeler = [
    (ikon: Ikonlar.pusula, ad: 'Keşfet'),
    (ikon: Ikonlar.harita, ad: 'Haritam'),
    (ikon: Ikonlar.yildizlar, ad: 'AI Rota'),
    (ikon: Ikonlar.bavul, ad: 'Gezilerim'),
    (ikon: Ikonlar.kisi, ad: 'Profil'),
  ];

  @override
  Widget build(BuildContext context) {
    final alt = MediaQuery.paddingOf(context).bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          height: 58 + (alt > 0 ? alt : 8),
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 0),
          decoration: BoxDecoration(
            color: Renk.yuzey.withValues(alpha: 0.97),
            border: Border(top: BorderSide(color: Renk.kumCizgi)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < ogeler.length; i++)
                Dokun(
                  onTap: () => onSecim(i),
                  etiket: ogeler[i].ad,
                  child: SizedBox(
                    width: 64,
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 380),
                        curve: Curves.easeOutBack,
                        width: i == secili ? 54 : 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: i == secili ? Renk.kobalt.withValues(alpha: 0.13) : Colors.transparent,
                          borderRadius: BorderRadius.circular(99),
                        ),
                        alignment: Alignment.center,
                        child: AnimatedScale(
                          scale: i == secili ? 1.12 : 1,
                          duration: const Duration(milliseconds: 500),
                          curve: Curves.elasticOut,
                          child: Ikon(
                            ogeler[i].ikon,
                            boyut: 22,
                            renk: i == secili ? Renk.kobalt : Renk.soluk,
                            kalinlik: i == secili ? 2.2 : 1.8,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(ogeler[i].ad,
                          style: Yazi.metin(11,
                              agirlik: i == secili ? 800 : 600, renk: i == secili ? Renk.kobalt : Renk.soluk)),
                    ]),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// Sekme değişince yeni sekme hafifçe büyüyerek ve belirerek gelir;
// IndexedStack gibi sekmelerin durumu korunur.
class _SekmeGecisi extends StatefulWidget {
  final int index;
  final List<Widget> children;
  const _SekmeGecisi({required this.index, required this.children});

  @override
  State<_SekmeGecisi> createState() => _SekmeGecisiState();
}

class _SekmeGecisiState extends State<_SekmeGecisi> with SingleTickerProviderStateMixin {
  late final AnimationController _a =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 420), value: 1);

  @override
  void didUpdateWidget(_SekmeGecisi old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _a.forward(from: 0);
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _a,
        builder: (_, child) {
          final v = Curves.easeOutCubic.transform(_a.value);
          return Opacity(
            opacity: 0.2 + 0.8 * v,
            child: Transform.translate(offset: Offset(0, 18 * (1 - v)), child: child),
          );
        },
        child: IndexedStack(index: widget.index, children: widget.children),
      );
}
