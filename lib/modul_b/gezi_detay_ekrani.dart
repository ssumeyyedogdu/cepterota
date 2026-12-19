import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../modul_a/yeni_gezi_ekrani.dart';
import '../modul_c/butce_ekrani.dart';
import '../modul_c/mesafe_hesapla.dart';
import '../modul_c/rota_ekrani.dart';
import '../modul_c/yol_tarifi.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';
import '../ortak/katalog.dart';
import '../ortak/modeller.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'gezi_durumu.dart';
import 'mekan_detay_ekrani.dart';
import 'mekanlar_ekrani.dart';
import 'yorum_ekle_ekrani.dart';

// MODÜL B (Fatma Akyasan) - Gezi detayı
//
// Üstte kapak fotoğrafı, altında beyaz kart: tarih, başlık, lacivert özet
// çubuğu (mesafe / yol / ziyaret), duraklar ve aralarındaki yol bilgisi.
// Duraklar tutamaçtan sürüklenerek sıralanır, sola kaydırılarak çıkarılır.
// "Rotada gör" tasarımdaki rota ekranını, "Yol tarifi" Google Maps'i açar.
// Tamamlanan gezilerde her durağın yanında "Değerlendir" düğmesi çıkar.
class GeziDetayEkrani extends StatefulWidget {
  final int geziId;
  const GeziDetayEkrani({super.key, required this.geziId});

  @override
  State<GeziDetayEkrani> createState() => _GeziDetayEkraniState();
}

class _GeziDetayEkraniState extends State<GeziDetayEkrani> {
  Future<void> durakEkle(GeziPlani gezi) async {
    final secilen = await Navigator.push<Mekan>(
      context,
      MaterialPageRoute(builder: (_) => const MekanlarEkrani(secimModu: true)),
    );
    if (secilen == null || !mounted) return;
    final eklendi = await context.read<GeziDurumu>().durakEkle(gezi.id, secilen.id);
    if (mounted) mesajGoster(context, eklendi ? '${secilen.ad} eklendi' : '${secilen.ad} zaten bu gezide');
  }

  Future<void> yolTarifi(List<Mekan> d) async {
    if (d.isEmpty) return;
    final n = [for (final m in d) (enlem: m.enlem, boylam: m.boylam)];
    final acildi = await yolTarifiAc(
      baslangic: n.length > 1 ? n.first : null,
      hedef: n.last,
      araDuraklar: n.length > 2 ? n.sublist(1, n.length - 1) : const [],
    );
    if (!acildi && mounted) mesajGoster(context, 'Harita uygulaması açılamadı', hata: true);
  }

  Future<void> menu(GeziPlani gezi, List<Mekan> d) async {
    final secim = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Renk.yuzey,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            _MenuSatiri(Ikonlar.kalem, 'Geziyi düzenle', () => Navigator.pop(c, 'duzenle')),
            _MenuSatiri(Ikonlar.paylas, 'Paylaş', () => Navigator.pop(c, 'paylas')),
            _MenuSatiri(Ikonlar.cop, 'Geziyi sil', () => Navigator.pop(c, 'sil'), renk: const Color(0xFFD93A3F)),
          ]),
        ),
      ),
    );
    if (!mounted || secim == null) return;
    if (secim == 'duzenle') {
      Navigator.push(context, MaterialPageRoute(builder: (_) => YeniGeziEkrani(duzenlenecek: gezi)));
    } else if (secim == 'paylas') {
      final b = StringBuffer('${gezi.baslik}\n');
      if (gezi.tarihli) b.writeln(tarihAraligiYaz(gezi.baslangic!, gezi.bitis!));
      for (var i = 0; i < d.length; i++) {
        b.writeln('${i + 1}. ${d[i].ad}');
      }
      b.write('CepteROTA ile planlandı');
      SharePlus.instance.share(ShareParams(text: b.toString()));
    } else if (secim == 'sil') {
      final durum = context.read<GeziDurumu>();
      if (await onayIste(context, 'Geziyi sil', '"${gezi.baslik}" kalıcı olarak silinecek.', evet: 'Sil')) {
        if (!mounted) return;
        Navigator.pop(context);
        await durum.sil(gezi.id);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final durum = context.watch<GeziDurumu>();
    final gezi = durum.geziBul(widget.geziId);
    if (gezi == null) {
      return Scaffold(
        backgroundColor: Renk.kum,
        appBar: AppBar(backgroundColor: Renk.kum),
        body: const BosDurum(baslik: 'Bu gezi artık yok', mesaj: 'Silinmiş olabilir; Gezilerim listesine dönebilirsin.'),
      );
    }
    final d = [for (final id in gezi.durakIdleri) mekanBul(id)].whereType<Mekan>().toList();
    final km = yolMesafesi([for (final m in d) (enlem: m.enlem, boylam: m.boylam)]);
    var yolDk = 0;
    for (var i = 1; i < d.length; i++) {
      yolDk += tahminiSureDakika(mesafeHesapla(d[i - 1].enlem, d[i - 1].boylam, d[i].enlem, d[i].boylam));
    }
    final ziyaretDk = d.fold<int>(0, (t, m) => t + ziyaretDakikasi(m.ziyaretSuresi));
    final bugun = DateUtils.dateOnly(DateTime.now());
    final tamamlandi = gezi.tarihli && gezi.bitis!.isBefore(bugun);
    final ust = MediaQuery.paddingOf(context).top;

    return Scaffold(
      backgroundColor: Renk.kum,
      body: Stack(children: [
        CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: 260 + ust - 54,
              child: Stack(fit: StackFit.expand, children: [
                if (gezi.kapakMekanId != null) Gorsel(gezi.kapakMekanId!) else ColoredBox(color: Renk.kumKart),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x590B1B3F), Color(0x000B1B3F), Color(0x660B1B3F)],
                    ),
                  ),
                ),
              ]),
            ),
          ),
          SliverToBoxAdapter(
            child: Transform.translate(
              offset: const Offset(0, -28),
              child: Container(
                decoration: BoxDecoration(
                  color: Renk.kum,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
                ),
                padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    buyukHarf(gezi.tarihli
                        ? '${gezi.sehir} · ${tarihAraligiYaz(gezi.baslangic!, gezi.bitis!)}'
                        : '${gezi.sehir} · Tarih seçilmedi'),
                    style: Yazi.ust(),
                  ),
                  const SizedBox(height: 8),
                  Text(gezi.baslik, style: Yazi.baslik(30, satir: 34, aralik: -0.8, renk: Renk.gece)),
                  if (gezi.notlar.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(gezi.notlar, style: Yazi.metin(14, satir: 21, renk: Renk.govde)),
                  ],
                  const SizedBox(height: 18),
                  Container(
                    height: 62,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    decoration: BoxDecoration(color: Renk.koyuDolgu, borderRadius: BorderRadius.circular(20)),
                    child: Row(children: [
                      _OzetHucre('Toplam mesafe', d.length < 2 ? '—' : '${km < 1 ? mesafeYazisi(km) : '${km.round()} km'}'),
                      _OzetHucre('Tahmini yol', yolDk == 0 ? '—' : sureYazisi(yolDk)),
                      _OzetHucre(gezi.tarihli ? 'Süre' : 'Ziyaret',
                          gezi.tarihli ? '${gezi.gunSayisi} gün' : uzunSure(ziyaretDk),
                          cizgi: false),
                    ]),
                  ),
                  const SizedBox(height: 12),
                  ButceOzetKarti(gezi: gezi, duraklar: d),
                  const SizedBox(height: 24),
                  Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    Text.rich(TextSpan(children: [
                      TextSpan(text: 'Duraklar ', style: Yazi.metin(18, agirlik: 700, renk: Renk.gece)),
                      TextSpan(text: '· ${d.length}', style: Yazi.metin(18, agirlik: 600, renk: Renk.soluk)),
                    ])),
                    const Spacer(),
                    if (d.length > 1) ...[
                      Ikon(Ikonlar.tutamac, boyut: 14, renk: Renk.soluk),
                      const SizedBox(width: 4),
                      Text('Sürükleyip sırala', style: Yazi.metin(12, renk: Renk.soluk)),
                    ],
                  ]),
                  const SizedBox(height: 12),
                ]),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            sliver: SliverReorderableList(
              itemCount: d.length,
              onReorder: (a, b) => durum.duraklariSirala(gezi.id, a, b),
              proxyDecorator: (child, _, __) => Material(color: Colors.transparent, child: child),
              itemBuilder: (context, i) {
                final m = d[i];
                return Column(key: ValueKey(m.id), mainAxisSize: MainAxisSize.min, children: [
                  Dismissible(
                    key: ValueKey('cikar_${m.id}'),
                    direction: DismissDirection.endToStart,
                    onDismissed: (_) => durum.durakCikar(gezi.id, m.id),
                    background: Container(
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 20),
                      decoration: BoxDecoration(color: Renk.kalp, borderRadius: BorderRadius.circular(20)),
                      child: const Ikon(Ikonlar.cop, boyut: 20, renk: Colors.white),
                    ),
                    child: _DurakKarti(
                      mekan: m,
                      sira: i,
                      adet: d.length,
                      onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => MekanDetayEkrani(mekan: m))),
                      sag: tamamlandi
                          ? Dokun(
                              onTap: () => Navigator.push(
                                  context, MaterialPageRoute(builder: (_) => YorumEkleEkrani(mekan: m))),
                              child: Container(
                                height: 30,
                                padding: const EdgeInsets.symmetric(horizontal: 10),
                                decoration:
                                    BoxDecoration(color: Renk.acikMavi, borderRadius: BorderRadius.circular(99)),
                                alignment: Alignment.center,
                                child: Text('Değerlendir', style: Yazi.metin(11, agirlik: 800, renk: Renk.kobaltKoyu)),
                              ),
                            )
                          : ReorderableDragStartListener(
                              index: i,
                              child: Padding(
                                padding: EdgeInsets.all(4),
                                child: Ikon(Ikonlar.tutamac, boyut: 22, renk: Renk.kumKoyu),
                              ),
                            ),
                    ),
                  ),
                  if (i < d.length - 1) _AraYol(a: m, b: d[i + 1]),
                ]);
              },
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(24, 12, 24, 120 + MediaQuery.paddingOf(context).bottom),
            sliver: SliverToBoxAdapter(
              child: Dokun(
                onTap: () => durakEkle(gezi),
                child: Container(
                  height: 48,
                  decoration: BoxDecoration(
                    color: Renk.yuzey,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Renk.kumCizgi),
                  ),
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Ikon(Ikonlar.arti, boyut: 18, kalinlik: 2.2, renk: Renk.etiket),
                    const SizedBox(width: 8),
                    Text(d.isEmpty ? 'İlk durağı ekle' : 'Destinasyon ekle',
                        style: Yazi.metin(14, agirlik: 700, renk: Renk.etiket)),
                  ]),
                ),
              ),
            ),
          ),
        ]),
        Positioned(
          top: ust + 6,
          left: 24,
          right: 24,
          child: Row(children: [
            CamButon(Ikonlar.geri, etiket: 'Geri', onTap: () => Navigator.pop(context)),
            const Spacer(),
            CamButon(Ikonlar.kalem, etiket: 'Düzenle', onTap: () => Navigator.push(
                context, MaterialPageRoute(builder: (_) => YeniGeziEkrani(duzenlenecek: gezi)))),
            const SizedBox(width: 10),
            CamButon(Ikonlar.liste, etiket: 'Seçenekler', onTap: () => menu(gezi, d)),
          ]),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: AltEylemCubugu(
            child: Row(children: [
              Dokun(
                etiket: 'Yol tarifi',
                onTap: d.isEmpty ? null : () => yolTarifi(d),
                child: Container(
                  width: 54,
                  height: 54,
                  decoration: BoxDecoration(
                    color: Renk.yuzey,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Renk.kenar),
                  ),
                  alignment: Alignment.center,
                  child: Ikon(Ikonlar.yon, boyut: 20, renk: Renk.gece),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AnaButon(
                  'Rotada Gör',
                  solIkon: Ikonlar.harita,
                  yukseklik: 54,
                  onTap: d.isEmpty
                      ? null
                      : () => Navigator.push(context, MaterialPageRoute(builder: (_) => RotaEkrani.gezi(gezi))),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}

class _MenuSatiri extends StatelessWidget {
  final String ikon, yazi;
  final VoidCallback onTap;
  final Color? renk;
  const _MenuSatiri(this.ikon, this.yazi, this.onTap, {this.renk});

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Ikon(ikon, boyut: 20, renk: (renk ?? Renk.gece)),
        title: Text(yazi, style: Yazi.metin(15, agirlik: 600, renk: (renk ?? Renk.gece))),
        onTap: onTap,
      );
}

class _OzetHucre extends StatelessWidget {
  final String etiket, deger;
  final bool cizgi;
  const _OzetHucre(this.etiket, this.deger, {this.cizgi = true});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          decoration:
              cizgi ? const BoxDecoration(border: Border(right: BorderSide(color: Color(0x24FFFFFF)))) : null,
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Text(etiket, style: Yazi.metin(11, agirlik: 600, renk: const Color(0xA6FFFFFF))),
            const SizedBox(height: 2),
            FittedBox(child: Text(deger, style: Yazi.metin(17, agirlik: 700, renk: Colors.white))),
          ]),
        ),
      );
}

class _DurakKarti extends StatelessWidget {
  final Mekan mekan;
  final int sira, adet;
  final Widget sag;
  final VoidCallback onTap;
  const _DurakKarti({required this.mekan, required this.sira, required this.adet, required this.sag, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final ilk = sira == 0;
    final son = sira == adet - 1 && adet > 1;
    final rozet = ilk ? Renk.turkuaz : (son ? Renk.gece : Renk.kobalt);
    final ek = ilk ? ' · Başlangıç' : (son ? ' · Bitiş' : '');
    return Dokun(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
        decoration: kartSusu(yaricap: 20),
        child: Row(children: [
          SizedBox(
            width: 56,
            height: 56,
            child: Stack(clipBehavior: Clip.none, children: [
              ClipRRect(borderRadius: BorderRadius.circular(14), child: Gorsel(mekan.id, genislik: 56, yukseklik: 56)),
              Positioned(
                top: -6,
                left: -6,
                child: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: rozet,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: Text('${sira + 1}', style: Yazi.metin(11, agirlik: 800, renk: Colors.white)),
                ),
              ),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(mekan.ad,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(15, agirlik: 700, renk: Renk.gece)),
              const SizedBox(height: 3),
              Text('${mekan.konumYazisi} · ${mekan.ziyaretSuresi}$ek',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(12, renk: Renk.soluk)),
            ]),
          ),
          const SizedBox(width: 6),
          sag,
        ]),
      ),
    );
  }
}

class _AraYol extends StatelessWidget {
  final Mekan a, b;
  const _AraYol({required this.a, required this.b});

  @override
  Widget build(BuildContext context) {
    final km = mesafeHesapla(a.enlem, a.boylam, b.enlem, b.boylam);
    final yol = km * 1.3;
    final yurume = km < 2;
    return SizedBox(
      height: 24,
      child: Row(children: [
        const SizedBox(width: 27),
        Column(children: [
          for (var i = 0; i < 4; i++) ...[
            Container(width: 2, height: 3, color: Renk.kumKoyu),
            const SizedBox(height: 3),
          ],
        ]),
        const SizedBox(width: 10),
        Ikon(yurume ? Ikonlar.ayakizi : Ikonlar.araba, boyut: 13, renk: Renk.govde),
        const SizedBox(width: 4),
        Text('${yol < 1 ? mesafeYazisi(yol) : '${yol.round()} km'} · ${sureYazisi(tahminiSureDakika(km, hiz: yurume ? 5 : null))}',
            style: Yazi.metin(11, agirlik: 700, renk: Renk.govde)),
      ]),
    );
  }
}
