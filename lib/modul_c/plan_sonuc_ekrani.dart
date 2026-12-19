import 'dart:async';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../modul_b/gezi_detay_ekrani.dart';
import '../modul_b/gezi_durumu.dart';
import '../modul_b/mekan_detay_ekrani.dart';
import '../ortak/animasyon.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';
import '../ortak/modeller.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'ai_planlayici.dart';
import 'atlas_harita.dart';
import 'butce.dart';
import 'ek_mekanlar.dart';
import 'mesafe_hesapla.dart';
import 'sesli_rehber.dart';

// MODÜL C (Sümeyye Doğdu) - AI planın sonucu
//
// Özet (tahmini maliyet, kişi başı, bütçe çubuğu), uyarılar, gün sekmeleri,
// günün haritası ve saatli zaman çizelgesi. Her durakta: Dinle (sesli
// rehber), Değiştir (Plan B: alternatifler önerilir, kullanıcı seçer) ve
// Çıkar. "Başka öneri" farklı bir plan üretir, "Planı kaydet" geziyi ve
// bütçesini kaydedip gezi detayını açar.
class PlanSonucEkrani extends StatefulWidget {
  final PlanIstegi istek;
  // true: veri hazır, "düşünme" animasyonu gösterilmeden plan hemen çıkar (testler)
  final bool hemen;
  const PlanSonucEkrani({super.key, required this.istek, this.hemen = false});

  @override
  State<PlanSonucEkrani> createState() => _PlanSonucEkraniState();
}

class _PlanSonucEkraniState extends State<PlanSonucEkrani> {
  late GeziPlaniSonucu plan;
  bool hazir = false;
  int taranan = 0; // düşünme ekranında gösterilen gerçek sayı
  int gunIdx = 0;
  bool kaydediliyor = false;

  @override
  void initState() {
    super.initState();
    if (widget.hemen) {
      plan = AkilliPlanlayici.planla(widget.istek);
      hazir = true;
    } else {
      _hazirla();
    }
  }

  // İllerin verisini yükle, planı hesapla. Adımlar gerçekten yapılanlar;
  // animasyon izlenebilsin diye en az ~2,6 sn sürer.
  Future<void> _hazirla() async {
    final basla = DateTime.now();
    await AkilliPlanlayici.hazirla(widget.istek);
    if (!mounted) return;
    setState(() => taranan = [
          for (final s in widget.istek.sehirler) AkilliPlanlayici.adaylar(s, widget.istek).length,
        ].fold(0, (a, b) => a + b));
    final p = AkilliPlanlayici.planla(widget.istek);
    final kalan = const Duration(milliseconds: 2600) - DateTime.now().difference(basla);
    if (kalan > Duration.zero) await Future<void>.delayed(kalan);
    if (!mounted) return;
    setState(() {
      plan = p;
      hazir = true;
    });
  }

  PlanGunu get gun => plan.gunler[gunIdx.clamp(0, plan.gunler.length - 1)];

  void yenidenPlanla(PlanIstegi i) => setState(() {
        plan = AkilliPlanlayici.planla(i);
        if (gunIdx >= plan.gunler.length) gunIdx = 0;
      });

  void baskaOneri() {
    yenidenPlanla(plan.istek.kopya(varyasyon: plan.istek.varyasyon + 1));
    mesajGoster(context, 'Farklı yerlerle yeni bir plan hazırlandı');
  }

  void cikar(Mekan m) {
    final onceki = plan;
    yenidenPlanla(plan.istek.kopya(haric: {...plan.istek.haric, m.id}));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('${m.ad} plandan çıkarıldı'),
        action: SnackBarAction(label: 'Geri al', onPressed: () => setState(() => plan = onceki)),
      ));
  }

  Future<void> degistir(Mekan m) async {
    final yeni = await showModalBottomSheet<Mekan>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Renk.yuzey,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _AlternatifSayfasi(plan: plan, mekan: m),
    );
    if (yeni == null || !mounted) return;
    setState(() => plan = AkilliPlanlayici.degistir(plan, m, yeni));
    mesajGoster(context, '${m.ad} yerine ${yeni.ad} eklendi');
  }

  Future<void> kaydet() async {
    if (plan.tumMekanlar.isEmpty) {
      mesajGoster(context, 'Planda kaydedilecek durak yok.', hata: true);
      return;
    }
    setState(() => kaydediliyor = true);
    final i = plan.istek;
    final geziler = context.read<GeziDurumu>();
    final id = await geziler.ekle(
      baslik: plan.baslik,
      sehir: i.sehirler.join(' · '),
      kategori: i.ilgiler.isEmpty ? 'Şehir' : i.ilgiler.first,
      baslangic: i.baslangic,
      bitis: i.baslangic.add(Duration(days: i.gun - 1)),
      notlar: 'AI Rota ile oluşturuldu: ${i.kisi} kişi, ${i.konaklama.toLowerCase()} konaklama. '
          'Tahmini maliyet ${tlYaz(plan.toplamMaliyet)} (uygulama içi varsayımlarla hesaplandı).',
      duraklar: [for (final m in plan.tumMekanlar) m.id],
    );
    await EkMekanlar.kalicilastir(plan.tumMekanlar.map((m) => m.id));
    await ButceDeposu.kaydet(Butce(
      geziId: id,
      toplam: i.butce ?? plan.toplamMaliyet.roundToDouble(),
      kisi: i.kisi,
      tahmin: plan.maliyet,
    ));
    if (!mounted) return;
    mesajGoster(context, 'Plan Gezilerim\'e kaydedildi');
    Navigator.pushReplacement(context, MaterialPageRoute(builder: (_) => GeziDetayEkrani(geziId: id)));
  }

  @override
  Widget build(BuildContext context) {
    if (!hazir) {
      return Scaffold(backgroundColor: Renk.kum, body: _Dusunuyor(istek: widget.istek, taranan: taranan));
    }
    final ust = MediaQuery.paddingOf(context).top;
    final alt = MediaQuery.paddingOf(context).bottom;
    final i = plan.istek;
    final bitis = i.baslangic.add(Duration(days: i.gun - 1));
    return Scaffold(
      backgroundColor: Renk.kum,
      body: Stack(children: [
        ListView(
          padding: EdgeInsets.fromLTRB(0, ust + 8, 0, 110 + alt),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(children: [
                BeyazYuvarlakButon(Ikonlar.geri, etiket: 'Geri', onTap: () => Navigator.pop(context)),
                const Spacer(),
                BeyazYuvarlakButon(Ikonlar.yenile, etiket: 'Başka öneri', onTap: baskaOneri),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('AI ROTA PLANI', style: Yazi.ust()),
                const SizedBox(height: 6),
                Text(plan.baslik, style: Yazi.baslik(28, satir: 33, renk: Renk.gece)),
                const SizedBox(height: 6),
                Text(
                  '${i.gun == 1 ? DateFormat('d MMMM EEEE', 'tr').format(i.baslangic) : tarihAraligiYaz(i.baslangic, bitis)}'
                  ' · ${i.kisi} kişi · ${plan.tumMekanlar.length} durak',
                  style: Yazi.metin(14, renk: Renk.govde),
                ),
                const SizedBox(height: 16),
                _OzetKarti(plan: plan),
                // bütçe aşımı zaten özet kartında yazıyor
                for (final u in plan.uyarilar.where((u) => !(plan.istek.butce != null && u.contains('aşıyor')))) ...[
                  const SizedBox(height: 10),
                  _Not(ikon: Ikonlar.uyari, renk: Renk.kehribarYazi, yazi: u),
                ],
                if (plan.butceAsiliyor && plan.oneriler.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  _Not(
                    ikon: Ikonlar.cuzdan,
                    renk: Renk.turkuazYazi,
                    yazi: 'Tasarruf önerileri:\n${plan.oneriler.map((o) => '• $o').join('\n')}',
                  ),
                ],
              ]),
            ),
            const SizedBox(height: 20),
            // Gün sekmeleri
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                itemCount: plan.gunler.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, k) => Cip(
                  '${plan.gunler[k].no}. gün · ${plan.gunler[k].sehir}',
                  secili: k == gunIdx,
                  yukseklik: 40,
                  yaziBoyutu: 14,
                  onTap: () => setState(() => gunIdx = k),
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (gun.mekanlar.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(18),
                  child: SizedBox(
                    height: 190,
                    child: AtlasHarita(
                      key: ValueKey('${gunIdx}_${gun.mekanlar.map((m) => m.id).join()}'),
                      mekanlar: gun.mekanlar,
                      rota: true,
                      etkilesimli: false,
                      kenarBosluk: const EdgeInsets.all(28),
                    ),
                  ),
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Text(
                '${DateFormat('d MMMM EEEE', 'tr').format(gun.tarih)} · '
                '${saatYaz(AkilliPlanlayici.gunBaslangici)}–${saatYaz(gun.bitisDakika)} · '
                '${gun.km.toStringAsFixed(gun.km < 10 ? 1 : 0)} km yol',
                style: Yazi.metin(13, agirlik: 600, renk: Renk.soluk),
              ),
            ),
            const SizedBox(height: 8),
            if (gun.ogeler.isEmpty)
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text('Bu gün için uygun yer bulunamadı. Şehir ya da ilgi alanı ekleyip yeniden dene.',
                    style: Yazi.metin(14, renk: Renk.govde)),
              ),
            for (var k = 0; k < gun.ogeler.length; k++)
              Belir(
                  key: ValueKey('z$gunIdx-$k-${gun.ogeler[k].baslik}'),
                  sira: k,
                  aralik: const Duration(milliseconds: 55),
                  child: _ZamanSatiri(
                    oge: gun.ogeler[k],
                    son: k == gun.ogeler.length - 1,
                    onDinle: gun.ogeler[k].mekan == null ? null : () => sesliRehberAc(context, gun.ogeler[k].mekan!),
                    onDegistir: gun.ogeler[k].mekan == null ? null : () => degistir(gun.ogeler[k].mekan!),
                    onCikar: gun.ogeler[k].mekan == null ? null : () => cikar(gun.ogeler[k].mekan!),
                    onAc: (gun.ogeler[k].mekan ?? gun.ogeler[k].yemek) == null
                        ? null
                        : () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) =>
                                    MekanDetayEkrani(mekan: (gun.ogeler[k].mekan ?? gun.ogeler[k].yemek)!))),
                  )),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: _MaliyetDokumu(plan: plan),
            ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: AltEylemCubugu(
            dolgu: EdgeInsets.fromLTRB(20, 12, 20, 12 + alt),
            child: Row(children: [
              Expanded(
                flex: 2,
                child: AnaButon('Başka öneri',
                    solIkon: Ikonlar.yenile, renk: Renk.koyuDolgu, golge: false, yukseklik: 54, onTap: baskaOneri),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 3,
                child: AnaButon('Planı kaydet',
                    solIkon: Ikonlar.bavul,
                    yukseklik: 54,
                    yukleniyor: kaydediliyor,
                    onTap: kaydediliyor ? null : kaydet),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _OzetKarti extends StatelessWidget {
  final GeziPlaniSonucu plan;
  const _OzetKarti({required this.plan});

  @override
  Widget build(BuildContext context) {
    final butce = plan.istek.butce;
    final oran = butce == null || butce <= 0 ? null : plan.toplamMaliyet / butce;
    final asim = oran != null && oran > 1;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: kartSusu(yaricap: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Tahmini toplam', style: Yazi.metin(12, agirlik: 700, renk: Renk.soluk)),
              const SizedBox(height: 2),
              Text(tlYaz(plan.toplamMaliyet), style: Yazi.baslik(26, renk: Renk.gece)),
            ]),
          ),
          Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Text('Kişi başı', style: Yazi.metin(12, agirlik: 700, renk: Renk.soluk)),
            const SizedBox(height: 2),
            Text(tlYaz(plan.kisiBasi), style: Yazi.metin(17, agirlik: 800, renk: Renk.gece)),
          ]),
        ]),
        if (oran != null) ...[
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: oran.clamp(0, 1).toDouble(),
              minHeight: 8,
              backgroundColor: Renk.gri100,
              color: asim ? Renk.hata : Renk.turkuaz,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            asim
                ? 'Bütçeni (${tlYaz(butce!)}) ${tlYaz(plan.toplamMaliyet - butce)} aşıyor'
                : 'Bütçenin %${(oran * 100).round()}\'i · ${tlYaz(butce! - plan.toplamMaliyet)} pay kalıyor',
            style: Yazi.metin(13, agirlik: 700, renk: asim ? Renk.hata : Renk.turkuazYazi),
          ),
        ],
      ]),
    );
  }
}

class _Not extends StatelessWidget {
  final String ikon, yazi;
  final Color renk;
  const _Not({required this.ikon, required this.renk, required this.yazi});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: renk.withValues(alpha: .08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: renk.withValues(alpha: .25)),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Ikon(ikon, boyut: 17, renk: renk),
          const SizedBox(width: 10),
          Expanded(child: Text(yazi, style: Yazi.metin(13, satir: 19, renk: Renk.etiket))),
        ]),
      );
}

class _ZamanSatiri extends StatelessWidget {
  final PlanOgesi oge;
  final bool son;
  final VoidCallback? onDinle, onDegistir, onCikar, onAc;
  const _ZamanSatiri({required this.oge, required this.son, this.onDinle, this.onDegistir, this.onCikar, this.onAc});

  @override
  Widget build(BuildContext context) {
    final ziyaret = oge.tur == OgeTuru.ziyaret;
    final (String ikon, Color renk) = switch (oge.tur) {
      OgeTuru.ziyaret => (kategoriStili(oge.mekan!.kategori).ikon, kategoriStili(oge.mekan!.kategori).renk),
      OgeTuru.yol => (
          oge.baslik == 'Yürüyüş' ? Ikonlar.ayakizi : (oge.baslik.contains('Araç') ? Ikonlar.araba : Ikonlar.otobus),
          Renk.soluk
        ),
      OgeTuru.mola => (oge.baslik.contains('Kahve') ? Ikonlar.kahve : Ikonlar.catal, Renk.kehribarYazi),
      OgeTuru.sehirlerArasi => (Ikonlar.otobus, Renk.kobalt),
    };
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 64,
          child: Padding(
            padding: EdgeInsets.only(left: 20, top: ziyaret ? 16 : 10),
            child: Text(saatYaz(oge.basla),
                style: Yazi.metin(12, agirlik: ziyaret ? 800 : 600, renk: ziyaret ? Renk.gece : Renk.soluk)),
          ),
        ),
        SizedBox(
          width: 28,
          child: Column(children: [
            Container(width: 2, height: ziyaret ? 14 : 8, color: Renk.kumCizgi),
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: ziyaret ? renk.withValues(alpha: .14) : Renk.kum,
                shape: BoxShape.circle,
                border: ziyaret ? null : Border.all(color: Renk.kumCizgi),
              ),
              alignment: Alignment.center,
              child: Ikon(ikon, boyut: 14, renk: renk),
            ),
            Expanded(child: Container(width: 2, color: son ? Colors.transparent : Renk.kumCizgi)),
          ]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 20, top: 6, bottom: 6),
            child: ziyaret
                ? _ziyaretKarti()
                : (oge.yemek != null ? Dokun(onTap: onAc, child: _kisaSatir()) : _kisaSatir()),
          ),
        ),
      ]),
    );
  }

  Widget _kisaSatir() => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 2),
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: oge.baslik, style: Yazi.metin(13, agirlik: 700, renk: Renk.govde)),
            TextSpan(text: ' · ${oge.sure} dk'),
            if (oge.not != null)
              TextSpan(
                text: ' · ${oge.not}',
                style: oge.yemek == null
                    ? null
                    : Yazi.metin(13, agirlik: 700, renk: Renk.kobalt).copyWith(
                        decoration: TextDecoration.underline, decorationColor: Renk.kobalt.withValues(alpha: .4)),
              ),
          ]),
          style: Yazi.metin(13, renk: Renk.soluk),
        ),
      );

  Widget _ziyaretKarti() {
    final m = oge.mekan!;
    return Container(
      decoration: kartSusu(yaricap: 16),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Dokun(
          onTap: onAc,
          etiket: '${m.ad} ayrıntıları',
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(10), child: Gorsel(m.id, genislik: 56, yukseklik: 56)),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(m.ad,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Yazi.metin(15, agirlik: 800, renk: Renk.gece)),
                  const SizedBox(height: 3),
                  Text('${oge.sure} dk · ${oge.not ?? m.ucret}', style: Yazi.metin(12, renk: Renk.soluk)),
                  if (oge.neden != null && oge.neden!.isNotEmpty) ...[
                    const SizedBox(height: 5),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Padding(
                        padding: const EdgeInsets.only(top: 1),
                        child: Ikon(Ikonlar.yildizlar, boyut: 12, renk: Renk.kobalt),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(oge.neden!,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: Yazi.metin(11.5, satir: 16, agirlik: 600, renk: Renk.kobalt)),
                      ),
                    ]),
                  ],
                ]),
              ),
            ]),
          ),
        ),
        Container(height: 1, color: Renk.kumCizgi),
        Row(children: [
          _KartEylem(Ikonlar.kulaklik, 'Dinle', onDinle),
          _KartEylem(Ikonlar.yenile, 'Değiştir', onDegistir),
          _KartEylem(Ikonlar.kapat, 'Çıkar', onCikar),
        ]),
      ]),
    );
  }
}

class _KartEylem extends StatelessWidget {
  final String ikon, yazi;
  final VoidCallback? onTap;
  const _KartEylem(this.ikon, this.yazi, this.onTap);

  @override
  Widget build(BuildContext context) => Expanded(
        child: Dokun(
          onTap: onTap,
          etiket: yazi,
          child: SizedBox(
            height: 40,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              Ikon(ikon, boyut: 15, renk: Renk.govde),
              const SizedBox(width: 6),
              Text(yazi, style: Yazi.metin(13, agirlik: 700, renk: Renk.govde)),
            ]),
          ),
        ),
      );
}

class _MaliyetDokumu extends StatelessWidget {
  final GeziPlaniSonucu plan;
  const _MaliyetDokumu({required this.plan});

  @override
  Widget build(BuildContext context) {
    final enBuyuk = plan.maliyet.values.fold(1.0, (a, b) => b > a ? b : a);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: kartSusu(yaricap: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Tahmini maliyet dökümü', style: Yazi.metin(16, agirlik: 800, renk: Renk.gece)),
        const SizedBox(height: 12),
        for (final e in plan.maliyet.entries)
          if (e.value > 0)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(e.key, style: Yazi.metin(14, agirlik: 600, renk: Renk.govde))),
                  Text(tlYaz(e.value), style: Yazi.metin(14, agirlik: 800, renk: Renk.gece)),
                ]),
                const SizedBox(height: 5),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: e.value / enBuyuk,
                    minHeight: 5,
                    backgroundColor: Renk.gri100,
                    color: Renk.kobalt,
                  ),
                ),
              ]),
            ),
      ]),
    );
  }
}

// Plan B: aynı şehirden alternatifler. Hiçbiri otomatik uygulanmaz.
class _AlternatifSayfasi extends StatefulWidget {
  final GeziPlaniSonucu plan;
  final Mekan mekan;
  const _AlternatifSayfasi({required this.plan, required this.mekan});

  @override
  State<_AlternatifSayfasi> createState() => _AlternatifSayfasiState();
}

class _AlternatifSayfasiState extends State<_AlternatifSayfasi> {
  bool ucretsiz = false;

  @override
  Widget build(BuildContext context) {
    final l = AkilliPlanlayici.alternatifler(widget.plan, widget.mekan, ucretsiz: ucretsiz);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Center(
            child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Renk.kenar, borderRadius: BorderRadius.circular(2))),
          ),
          const SizedBox(height: 16),
          Text('Plan B', style: Yazi.ust()),
          const SizedBox(height: 4),
          Text('${widget.mekan.ad} yerine', style: Yazi.metin(20, agirlik: 800, renk: Renk.gece)),
          const SizedBox(height: 4),
          Text('Yakındaki, plana alınmamış yerler. Seçmezsen plan değişmez.', style: Yazi.metin(13, renk: Renk.soluk)),
          const SizedBox(height: 12),
          Cip('Yalnızca ücretsiz', secili: ucretsiz, tikli: true, onTap: () => setState(() => ucretsiz = !ucretsiz)),
          const SizedBox(height: 12),
          if (l.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Text('Bu şehirde uygun başka yer kalmadı.', style: Yazi.metin(14, renk: Renk.govde)),
            ),
          for (final m in l)
            Dokun(
              onTap: () => Navigator.pop(context, m),
              etiket: '${m.ad} ile değiştir',
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  ClipRRect(borderRadius: BorderRadius.circular(10), child: Gorsel(m.id, genislik: 52, yukseklik: 52)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m.ad, style: Yazi.metin(15, agirlik: 800, renk: Renk.gece)),
                      const SizedBox(height: 2),
                      Text(
                        '${m.kategori} · ${mesafeYazisi(AkilliPlanlayici.yolculuk(widget.mekan, m, widget.plan.istek.ulasim).km)} · ${m.ucret}',
                        style: Yazi.metin(12, renk: Renk.soluk),
                      ),
                    ]),
                  ),
                  Ikon(Ikonlar.sag, boyut: 18, renk: Renk.soluk),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

// Plan hesaplanırken: dönen ışıklı halka ve gerçekten yapılan adımlar
class _Dusunuyor extends StatefulWidget {
  final PlanIstegi istek;
  final int taranan;
  const _Dusunuyor({required this.istek, required this.taranan});

  @override
  State<_Dusunuyor> createState() => _DusunuyorState();
}

class _DusunuyorState extends State<_Dusunuyor> with SingleTickerProviderStateMixin {
  late final AnimationController _don = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))
    ..repeat();
  int adim = 0;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(milliseconds: 480), (_) {
      if (mounted && adim < 5) setState(() => adim++);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _don.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final i = widget.istek;
    final yer = i.ilce == null ? i.sehirler.join(', ') : '${i.sehirler.first} · ${i.ilce}';
    final adimlar = [
      '$yer verisi yükleniyor',
      widget.taranan > 0 ? '${noktaliSayi(widget.taranan)} aday yer tarandı' : 'Aday yerler taranıyor',
      i.ilgiler.isEmpty ? 'Yerler önem sırasına konuyor' : '${i.ilgiler.join(', ')} ilgine göre puanlanıyor',
      'Günlük rota 2-opt ile kısaltılıyor',
      'Yakındaki lokanta ve kafeler seçiliyor',
      'Tahmini maliyet hesaplanıyor',
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(
            width: 150,
            height: 150,
            child: Stack(alignment: Alignment.center, children: [
              RadarHalkasi(renk: Renk.kobalt, boyut: 150),
              AnimatedBuilder(
                animation: _don,
                builder: (_, __) => Transform.rotate(
                  angle: _don.value * 6.2832,
                  child: Container(
                    width: 96,
                    height: 96,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: SweepGradient(colors: [
                        Renk.kobalt.withValues(alpha: 0),
                        Renk.kobalt,
                        const Color(0xFFFFB648),
                        Renk.kobalt.withValues(alpha: 0),
                      ], stops: const [
                        0,
                        .5,
                        .75,
                        1
                      ]),
                    ),
                  ),
                ),
              ),
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(color: Renk.kum, shape: BoxShape.circle),
                alignment: Alignment.center,
                child: Nabiz(genlik: .15, child: Ikon(Ikonlar.yildizlar, boyut: 34, renk: Renk.kobalt)),
              ),
            ]),
          ),
          const SizedBox(height: 26),
          Text('Planın hazırlanıyor', style: Yazi.baslik(26, renk: Renk.gece)),
          const SizedBox(height: 18),
          for (var k = 0; k < adimlar.length; k++)
            AnimatedOpacity(
              duration: const Duration(milliseconds: 350),
              opacity: k <= adim ? 1 : 0.18,
              child: AnimatedSlide(
                duration: const Duration(milliseconds: 420),
                curve: Curves.easeOutCubic,
                offset: k <= adim ? Offset.zero : const Offset(0, .4),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                      child: k < adim
                          ? Container(
                              key: const ValueKey('tamam'),
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(color: Renk.turkuaz, shape: BoxShape.circle),
                              alignment: Alignment.center,
                              child: const Ikon(Ikonlar.tik, boyut: 13, renk: Colors.white, kalinlik: 3),
                            )
                          : SizedBox(
                              key: const ValueKey('suruyor'),
                              width: 22,
                              height: 22,
                              child: k == adim
                                  ? CircularProgressIndicator(strokeWidth: 2.4, color: Renk.kobalt)
                                  : DecoratedBox(
                                      decoration: BoxDecoration(
                                          shape: BoxShape.circle, border: Border.all(color: Renk.kumCizgi, width: 2)),
                                    ),
                            ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(adimlar[k], style: Yazi.metin(15, agirlik: k == adim ? 800 : 600, renk: Renk.gece)),
                    ),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}
