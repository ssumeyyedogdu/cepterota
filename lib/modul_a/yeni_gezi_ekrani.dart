import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../modul_b/gezi_durumu.dart';
import '../modul_b/mekanlar_ekrani.dart';
import '../modul_c/favori_durumu.dart';
import '../modul_c/mesafe_hesapla.dart';
import '../modul_c/rota_ekrani.dart';
import '../ortak/ana_iskelet.dart';
import '../ortak/bilesenler.dart';
import '../ortak/dogrulayicilar.dart';
import '../ortak/ikonlar.dart';
import '../ortak/katalog.dart';
import '../ortak/modeller.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';

// MODÜL A (Neşe Şeker) - Gezi planlama / düzenleme
// Tasarım dosyasındaki "06 Gezi Planla" ve "06b Boş Durum" ekranları:
// gezi adı, tarihler, mesafe/yol/ziyaret özeti, sürükleyerek sıralanan
// duraklar ve aralarındaki yol bilgisi. Yeni planlar taslak olarak
// otomatik kaydedilir; uygulama kapansa bile kaldığın yerden devam edersin.
class YeniGeziEkrani extends StatefulWidget {
  final String? sehir;
  final String? ilkDurak;
  final GeziPlani? duzenlenecek;
  const YeniGeziEkrani({super.key, this.sehir, this.ilkDurak, this.duzenlenecek});

  @override
  State<YeniGeziEkrani> createState() => _YeniGeziEkraniState();
}

class _YeniGeziEkraniState extends State<YeniGeziEkrani> {
  static const _taslakAnahtari = 'gezi_taslagi';
  final formKey = GlobalKey<FormState>();
  final baslik = TextEditingController();
  List<Mekan> duraklar = [];
  DateTimeRange? tarih;
  bool taslakKaydedildi = false;
  bool kaydediliyor = false;

  bool get duzenleme => widget.duzenlenecek != null;

  @override
  void initState() {
    super.initState();
    final g = widget.duzenlenecek;
    if (g != null) {
      baslik.text = g.baslik;
      duraklar = [for (final id in g.durakIdleri) mekanBul(id)].whereType<Mekan>().toList();
      if (g.tarihli) tarih = DateTimeRange(start: g.baslangic!, end: g.bitis!);
    } else if (widget.ilkDurak != null) {
      duraklar = [mekanBul(widget.ilkDurak!)].whereType<Mekan>().toList();
    } else {
      _taslagiYukle();
    }
  }

  @override
  void dispose() {
    baslik.dispose();
    super.dispose();
  }

  // ---- Taslak (yalnızca yeni planlarda) ----
  Future<void> _taslagiYukle() async {
    final t = (await SharedPreferences.getInstance()).getString(_taslakAnahtari);
    if (t == null || !mounted) return;
    final d = jsonDecode(t) as Map<String, dynamic>;
    setState(() {
      baslik.text = d['baslik'] as String? ?? '';
      duraklar = [for (final id in (d['duraklar'] as List).cast<String>()) mekanBul(id)].whereType<Mekan>().toList();
      final b = DateTime.tryParse(d['baslangic'] as String? ?? '');
      final s = DateTime.tryParse(d['bitis'] as String? ?? '');
      if (b != null && s != null) tarih = DateTimeRange(start: b, end: s);
      taslakKaydedildi = baslik.text.isNotEmpty || duraklar.isNotEmpty;
    });
  }

  Future<void> _taslakKaydet() async {
    if (duzenleme) return;
    final tercih = await SharedPreferences.getInstance();
    await tercih.setString(
      _taslakAnahtari,
      jsonEncode({
        'baslik': baslik.text,
        'duraklar': [for (final m in duraklar) m.id],
        'baslangic': tarih?.start.toIso8601String() ?? '',
        'bitis': tarih?.end.toIso8601String() ?? '',
      }),
    );
    if (mounted) setState(() => taslakKaydedildi = true);
  }

  Future<void> _taslagiSil() async => (await SharedPreferences.getInstance()).remove(_taslakAnahtari);

  // ---- Düzenleme ----
  void degisti(VoidCallback f) {
    setState(f);
    _taslakKaydet();
  }

  Future<void> tarihSec() async {
    final bugun = DateUtils.dateOnly(DateTime.now());
    final secim = await showDateRangePicker(
      context: context,
      firstDate: duzenleme ? DateTime(2020) : bugun,
      lastDate: bugun.add(const Duration(days: 730)),
      initialDateRange: tarih,
      helpText: 'Gezi tarihleri',
      saveText: 'Tamam',
    );
    if (secim == null) return;
    final hata = Dogrulayicilar.tarihAraligi(secim.start, secim.end);
    if (hata != null) {
      if (mounted) mesajGoster(context, hata, hata: true);
      return;
    }
    degisti(() => tarih = secim);
  }

  Future<void> durakEkle() async {
    final secilen = await Navigator.push<Mekan>(
      context,
      MaterialPageRoute(builder: (_) => const MekanlarEkrani(secimModu: true)),
    );
    if (secilen != null) ekle(secilen);
  }

  void ekle(Mekan m) {
    if (duraklar.any((d) => d.id == m.id)) {
      mesajGoster(context, '${m.ad} zaten planda');
      return;
    }
    degisti(() => duraklar = [...duraklar, m]);
  }

  void cikar(Mekan m) => degisti(() => duraklar = duraklar.where((d) => d.id != m.id).toList());

  void sirala(int eski, int yeni) => degisti(() {
        final l = [...duraklar];
        if (yeni > eski) yeni -= 1;
        l.insert(yeni, l.removeAt(eski));
        duraklar = l;
      });

  Future<void> kaydet() async {
    if (!formKey.currentState!.validate() || duraklar.isEmpty) return;
    setState(() => kaydediliyor = true);
    final geziler = context.read<GeziDurumu>();
    // Şehir: ilk durağın şehri; kategori: duraklarda en sık geçen kategori
    final sehir = duraklar.first.sehir;
    final sayac = <String, int>{};
    for (final m in duraklar) {
      sayac[m.kategori] = (sayac[m.kategori] ?? 0) + 1;
    }
    final kategori = (sayac.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
    final idler = [for (final m in duraklar) m.id];

    if (duzenleme) {
      final g = widget.duzenlenecek!;
      await geziler.guncelle(GeziPlani(
        id: g.id,
        baslik: baslik.text,
        sehir: sehir,
        kategori: kategori,
        baslangic: tarih?.start,
        bitis: tarih?.end,
        notlar: g.notlar,
        durakIdleri: idler,
        kapak: g.kapak,
      ));
      await geziler.duraklariKaydet(g.id, idler);
      if (!mounted) return;
      Navigator.pop(context);
      mesajGoster(context, 'Gezi güncellendi');
      return;
    }
    await geziler.ekle(
      baslik: baslik.text,
      sehir: sehir,
      kategori: kategori,
      baslangic: tarih?.start,
      bitis: tarih?.end,
      notlar: '',
      duraklar: idler,
    );
    await _taslagiSil();
    if (!mounted) return;
    mesajGoster(context, '${baslik.text.trim()} kaydedildi');
    AnaIskelet.sekmeyeGec(context, AnaIskelet.gezilerim);
  }

  @override
  Widget build(BuildContext context) {
    final ust = MediaQuery.paddingOf(context).top;
    final bos = duraklar.isEmpty;
    final noktalar = [for (final m in duraklar) (enlem: m.enlem, boylam: m.boylam)];
    final toplamKm = yolMesafesi(noktalar);
    var yolDk = 0;
    for (var i = 1; i < duraklar.length; i++) {
      yolDk += tahminiSureDakika(mesafeHesapla(duraklar[i - 1].enlem, duraklar[i - 1].boylam, duraklar[i].enlem, duraklar[i].boylam));
    }
    final ziyaretDk = duraklar.fold<int>(0, (t, m) => t + ziyaretDakikasi(m.ziyaretSuresi));

    return Scaffold(
      backgroundColor: Renk.kum,
      body: Stack(children: [
        Form(
          key: formKey,
          child: CustomScrollView(slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(24, ust + 6, 24, 0),
              sliver: SliverList.list(children: [
                Row(children: [
                  BeyazYuvarlakButon(Ikonlar.kapat, etiket: 'Kapat', onTap: () => Navigator.pop(context)),
                  const Spacer(),
                  if (taslakKaydedildi && !bos || duzenleme)
                    Row(children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: duzenleme ? Renk.turkuaz : Renk.kehribar,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(duzenleme ? 'Düzenleniyor' : 'Taslak kaydedildi',
                          style: Yazi.metin(13, agirlik: 600, renk: Renk.soluk)),
                    ]),
                ]),
                const SizedBox(height: 10),
                SayfaBasligi(duzenleme ? 'Geziyi ' : 'Yeni bir gezi ', italik: duzenleme ? 'düzenle' : 'planla'),
                const SizedBox(height: 16),
                TasarimAlani(
                  etiket: 'Gezi adı',
                  controller: baslik,
                  ipucu: 'Örn. Karadeniz yaylaları',
                  yukseklik: 52,
                  yaziBoyutu: 16,
                  yaziAgirligi: bos && baslik.text.isEmpty ? 500 : 600,
                  etiketBoyutu: 13,
                  etiketAraligi: 6,
                  dogrula: Dogrulayicilar.geziBasligi,
                  onDegis: (_) => degisti(() {}),
                  sag: baslik.text.isEmpty ? null : Ikon(Ikonlar.kalem, boyut: 18, renk: Renk.soluk),
                ),
                const SizedBox(height: 14),
                if (tarih == null)
                  _TarihKutusu(
                    etiket: 'Tarihler',
                    deger: 'Gidiş ve dönüş tarihini seç',
                    soluk: true,
                    ok: true,
                    onTap: tarihSec,
                  )
                else
                  Row(children: [
                    Expanded(child: _TarihKutusu(etiket: 'Başlangıç', deger: _tarih(tarih!.start), onTap: tarihSec)),
                    const SizedBox(width: 10),
                    Expanded(child: _TarihKutusu(etiket: 'Bitiş', deger: _tarih(tarih!.end), onTap: tarihSec)),
                  ]),
                const SizedBox(height: 16),
              ]),
            ),
            if (bos)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 140),
                sliver: SliverToBoxAdapter(child: _BosDurum(onEkle: durakEkle, onFavori: ekle)),
              )
            else ...[
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                sliver: SliverList.list(children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                    Text.rich(TextSpan(children: [
                      TextSpan(text: 'Destinasyonlar ', style: Yazi.metin(18, agirlik: 700, renk: Renk.gece)),
                      TextSpan(text: '· ${duraklar.length}', style: Yazi.metin(18, agirlik: 600, renk: Renk.soluk)),
                    ])),
                    const Spacer(),
                    if (duraklar.length > 1) ...[
                      Ikon(Ikonlar.tutamac, boyut: 14, renk: Renk.soluk),
                      const SizedBox(width: 4),
                      Text('Sürükleyip sırala', style: Yazi.metin(12, renk: Renk.soluk)),
                    ],
                  ]),
                  const SizedBox(height: 12),
                  _OzetCubugu(km: toplamKm, yolDk: yolDk, ziyaretDk: ziyaretDk),
                  const SizedBox(height: 6),
                ]),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                sliver: SliverReorderableList(
                  itemCount: duraklar.length,
                  onReorder: sirala,
                  proxyDecorator: (child, i, anim) => AnimatedBuilder(
                    animation: anim,
                    builder: (context, _) => Transform.translate(
                      offset: Offset(8 * anim.value, 0),
                      child: Transform.rotate(
                        angle: -1.6 * pi / 180 * anim.value,
                        child: Material(
                          color: Colors.transparent,
                          child: _DurakKarti(
                            mekan: duraklar[i],
                            sira: i,
                            adet: duraklar.length,
                            surukleniyor: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                  itemBuilder: (context, i) {
                    final m = duraklar[i];
                    return ReorderableDelayedDragStartListener(
                      key: ValueKey(m.id),
                      index: i,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Dismissible(
                          key: ValueKey('sil_${m.id}'),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) => cikar(m),
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            decoration: BoxDecoration(color: Renk.kalp, borderRadius: BorderRadius.circular(20)),
                            child: const Ikon(Ikonlar.cop, boyut: 20, renk: Colors.white),
                          ),
                          child: _DurakKarti(
                            mekan: m,
                            sira: i,
                            adet: duraklar.length,
                            tutamac: ReorderableDragStartListener(
                              index: i,
                              child: Padding(
                                padding: EdgeInsets.all(4),
                                child: Ikon(Ikonlar.tutamac, boyut: 22, renk: Renk.kumKoyu),
                              ),
                            ),
                          ),
                        ),
                        if (i < duraklar.length - 1) _AraYol(a: m, b: duraklar[i + 1]),
                      ]),
                    );
                  },
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 140),
                sliver: SliverToBoxAdapter(
                  child: Column(children: [
                    Dokun(
                      onTap: durakEkle,
                      child: CustomPaint(
                        painter: _KesikliKenar(renk: Renk.kumKoyu, yaricap: 16),
                        child: SizedBox(
                          height: 48,
                          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                            Ikon(Ikonlar.arti, boyut: 18, kalinlik: 2.2, renk: Renk.etiket),
                            const SizedBox(width: 8),
                            Text('Destinasyon ekle', style: Yazi.metin(14, agirlik: 700, renk: Renk.etiket)),
                          ]),
                        ),
                      ),
                    ),
                    if (duraklar.length > 1) ...[
                      const SizedBox(height: 10),
                      Text('Durağı silmek için sola kaydır', style: Yazi.metin(12, renk: Renk.soluk)),
                    ],
                  ]),
                ),
              ),
            ],
          ]),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: AltEylemCubugu(
            child: bos
                ? const AnaButon('Geziyi Kaydet', yukseklik: 54)
                : Row(children: [
                    Dokun(
                      etiket: 'Rotayı haritada gör',
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => RotaEkrani(
                            baslik: baslik.text.trim().isEmpty ? 'Yeni gezi' : baslik.text.trim(),
                            duraklar: duraklar,
                          ),
                        ),
                      ),
                      child: Container(
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(
                          color: Renk.yuzey,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: Renk.kenar),
                        ),
                        alignment: Alignment.center,
                        child: Ikon(Ikonlar.harita, boyut: 20, renk: Renk.gece),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: AnaButon('Geziyi Kaydet',
                          solIkon: Ikonlar.tik, ikonKalinligi: 2.4, yukseklik: 54, yukleniyor: kaydediliyor, onTap: kaydet),
                    ),
                  ]),
          ),
        ),
      ]),
    );
  }

  static String _tarih(DateTime t) => DateFormat('d MMM, EEEE', 'tr').format(t);
}

class _TarihKutusu extends StatelessWidget {
  final String etiket;
  final String deger;
  final bool soluk;
  final bool ok;
  final VoidCallback onTap;
  const _TarihKutusu({required this.etiket, required this.deger, required this.onTap, this.soluk = false, this.ok = false});

  @override
  Widget build(BuildContext context) => Dokun(
        onTap: onTap,
        child: Container(
          height: 58,
          padding: EdgeInsets.fromLTRB(12, 0, ok ? 14 : 12, 0),
          decoration: BoxDecoration(
            color: Renk.yuzey,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Renk.kumCizgi),
          ),
          child: Row(children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(color: Renk.acikMavi, borderRadius: BorderRadius.circular(11)),
              alignment: Alignment.center,
              child: Ikon(Ikonlar.takvim, boyut: 17, renk: Renk.kobalt),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(etiket, style: Yazi.metin(11, agirlik: 600, renk: Renk.soluk)),
                const SizedBox(height: 1),
                Text(deger,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: soluk
                        ? Yazi.metin(14, agirlik: 500, renk: Renk.soluk)
                        : Yazi.metin(14, agirlik: 700, renk: Renk.gece)),
              ]),
            ),
            if (ok) Ikon(Ikonlar.sag, boyut: 18, renk: Renk.soluk),
          ]),
        ),
      );
}

// Lacivert özet çubuğu: Toplam mesafe · Tahmini yol · Ziyaret
class _OzetCubugu extends StatelessWidget {
  final double km;
  final int yolDk;
  final int ziyaretDk;
  const _OzetCubugu({required this.km, required this.yolDk, required this.ziyaretDk});

  @override
  Widget build(BuildContext context) {
    Widget hucre(String etiket, String deger, {bool cizgi = true}) => Expanded(
          child: Container(
            decoration: cizgi
                ? const BoxDecoration(border: Border(right: BorderSide(color: Color(0x24FFFFFF))))
                : null,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(etiket, style: Yazi.metin(11, agirlik: 600, renk: const Color(0xA6FFFFFF))),
              const SizedBox(height: 2),
              FittedBox(child: Text(deger, style: Yazi.metin(17, agirlik: 700, renk: Colors.white))),
            ]),
          ),
        );
    return Container(
      height: 62,
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(color: Renk.koyuDolgu, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        hucre('Toplam mesafe', km < 1 ? mesafeYazisi(km) : '${km.round()} km'),
        hucre('Tahmini yol', yolDk == 0 ? '—' : sureYazisi(yolDk)),
        hucre('Ziyaret', uzunSure(ziyaretDk), cizgi: false),
      ]),
    );
  }
}

class _DurakKarti extends StatelessWidget {
  final Mekan mekan;
  final int sira;
  final int adet;
  final bool surukleniyor;
  final Widget? tutamac;
  const _DurakKarti({required this.mekan, required this.sira, required this.adet, this.surukleniyor = false, this.tutamac});

  @override
  Widget build(BuildContext context) {
    final ilk = sira == 0;
    final son = sira == adet - 1 && adet > 1;
    final rozet = surukleniyor ? Renk.kobalt : (ilk ? Renk.turkuaz : (son ? Renk.gece : Renk.kobalt));
    final ek = ilk ? ' · Başlangıç' : (son ? ' · Bitiş' : '');
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
      decoration: BoxDecoration(
        color: Renk.yuzey,
        borderRadius: BorderRadius.circular(20),
        border: surukleniyor ? Border.all(color: Renk.kobalt, width: 1.5) : null,
        boxShadow: surukleniyor
            ? const [BoxShadow(color: Color(0x590B1B3F), offset: Offset(0, 24), blurRadius: 40, spreadRadius: -14)]
            : Renk.kartGolgesi,
      ),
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
            Text(mekan.ad, maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(15, agirlik: 700, renk: Renk.gece)),
            const SizedBox(height: 3),
            Text('${mekan.konumYazisi} · ${mekan.ziyaretSuresi}$ek',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(12, renk: Renk.soluk)),
          ]),
        ),
        if (surukleniyor)
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: Renk.acikMavi, borderRadius: BorderRadius.circular(10)),
            alignment: Alignment.center,
            child: Ikon(Ikonlar.tutamac, boyut: 20, renk: Renk.kobalt),
          )
        else if (tutamac != null)
          tutamac!,
      ]),
    );
  }
}

// İki durak arası: kesikli çizgi + araba ikonu + "78 km · 1 sa 5 dk"
class _AraYol extends StatelessWidget {
  final Mekan a;
  final Mekan b;
  const _AraYol({required this.a, required this.b});

  @override
  Widget build(BuildContext context) {
    final km = mesafeHesapla(a.enlem, a.boylam, b.enlem, b.boylam);
    final yol = km * 1.3;
    return SizedBox(
      height: 24,
      child: Row(children: [
        const SizedBox(width: 27),
        CustomPaint(size: const Size(2, 24), painter: _KesikliCizgi()),
        const SizedBox(width: 10),
        Ikon(km < 2 ? Ikonlar.ayakizi : Ikonlar.araba, boyut: 13, renk: Renk.govde),
        const SizedBox(width: 4),
        Text('${yol < 1 ? mesafeYazisi(yol) : '${yol.round()} km'} · ${sureYazisi(tahminiSureDakika(km, hiz: km < 2 ? 5 : null))}',
            style: Yazi.metin(11, agirlik: 700, renk: Renk.govde)),
      ]),
    );
  }
}

class _KesikliCizgi extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = Renk.kumKoyu;
    for (double y = 0; y < size.height; y += 6) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 3), p);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// border: 1.5px dashed
class _KesikliKenar extends CustomPainter {
  final Color renk;
  final double yaricap;
  _KesikliKenar({required this.renk, required this.yaricap});

  @override
  void paint(Canvas canvas, Size size) {
    final yol = Path()
      ..addRRect(RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(yaricap)).deflate(0.75));
    final p = Paint()
      ..color = renk
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in yol.computeMetrics()) {
      for (double d = 0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _KesikliKenar old) => old.renk != renk;
}

// 06b - Henüz durak yokken: katlanmış harita çizimi + ilk durak + favorilerden ekle
class _BosDurum extends StatelessWidget {
  final VoidCallback onEkle;
  final ValueChanged<Mekan> onFavori;
  const _BosDurum({required this.onEkle, required this.onFavori});

  static const _cizim = '<svg xmlns="http://www.w3.org/2000/svg" width="210" height="132" viewBox="0 0 210 132">'
      '<ellipse cx="105" cy="120" rx="86" ry="8" fill="#F4EEE4"/>'
      '<path d="M30 26 L78 14 L130 28 L180 16 L180 104 L130 116 L78 102 L30 114 Z" fill="#F4EEE4"/>'
      '<path d="M78 14 L130 28 L130 116 L78 102 Z" fill="#E9DFCF"/>'
      '<path d="M30 26 L78 14 L78 102 L30 114 Z" fill="#FAF7F2" stroke="#E9DFCF"/>'
      '<path d="M130 28 L180 16 L180 104 L130 116 Z" fill="#FAF7F2" stroke="#E9DFCF"/>'
      '<path d="M40 92 C 60 88, 66 60, 92 62 S 132 82, 150 52" fill="none" stroke="#2F63F5" stroke-width="2.4" stroke-linecap="round" stroke-dasharray="0.1 7"/>'
      '<circle cx="40" cy="92" r="6" fill="#14B8A6" stroke="#fff" stroke-width="2.5"/>'
      '<path d="M150 20a13 13 0 0 0-13 13c0 9.6 13 20 13 20s13-10.4 13-20a13 13 0 0 0-13-13Z" fill="#2F63F5"/>'
      '<circle cx="150" cy="33" r="4.6" fill="#fff"/>'
      '<path d="M96 44 l3 -8 l3 8 l-3 -2 Z" fill="#0B1B3F"/>'
      '<circle cx="99" cy="44" r="10" fill="none" stroke="#C9B79A" stroke-width="1.2"/>'
      '</svg>';

  @override
  Widget build(BuildContext context) {
    final favoriler = context.watch<FavoriDurumu>().favoriler.take(3).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      CustomPaint(
        foregroundPainter: _KesikliKenar(renk: Renk.kumCizgi, yaricap: 28),
        child: Container(
          decoration: BoxDecoration(color: Renk.yuzey, borderRadius: BorderRadius.circular(28)),
          padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
          child: Column(children: [
            Stack(alignment: Alignment.topCenter, children: [
              SvgPicture.string(_cizim, width: 210, height: 132),
              Positioned(
                top: 23,
                left: 96,
                child: Text('K', style: Yazi.metin(8, agirlik: 800, renk: Renk.kumKoyu)),
              ),
            ]),
            const SizedBox(height: 14),
            Text('Haritan henüz boş', style: Yazi.baslik(22, satir: 26, aralik: -0.4, renk: Renk.gece)),
            const SizedBox(height: 6),
            Text('Gitmek istediğin yerleri ekle. Sırayı, mesafeyi ve yol süresini biz hesaplayalım.',
                textAlign: TextAlign.center, style: Yazi.metin(14, satir: 21, renk: Renk.govde)),
            const SizedBox(height: 14),
            Center(
              child: Dokun(
                onTap: onEkle,
                child: Container(
                  height: 50,
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  decoration: BoxDecoration(
                    color: Renk.kobalt,
                    borderRadius: BorderRadius.circular(16),
                    boxShadow: Renk.maviParilti,
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Ikon(Ikonlar.arti, boyut: 18, kalinlik: 2.2, renk: Colors.white),
                    const SizedBox(width: 8),
                    Text('İlk durağını ekle', style: Yazi.metin(15, agirlik: 700, renk: Colors.white)),
                  ]),
                ),
              ),
            ),
          ]),
        ),
      ),
      if (favoriler.isNotEmpty) ...[
        const SizedBox(height: 24),
        Text(buyukHarf('Favorilerinden ekle'), style: Yazi.ust(boyut: 12, renk: Renk.soluk)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in favoriler)
            Dokun(
              onTap: () => onFavori(m),
              child: Container(
                height: 40,
                padding: const EdgeInsets.fromLTRB(4, 0, 12, 0),
                decoration: BoxDecoration(
                  color: Renk.yuzey,
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: Renk.kumCizgi),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  ClipOval(child: Gorsel(m.id, genislik: 32, yukseklik: 32)),
                  const SizedBox(width: 8),
                  Text(m.ad.split(' ').first, style: Yazi.metin(13, agirlik: 700, renk: Renk.gece)),
                  const SizedBox(width: 8),
                  Ikon(Ikonlar.arti, boyut: 14, kalinlik: 2.4, renk: Renk.kobalt),
                ]),
              ),
            ),
        ]),
      ],
    ]);
  }
}
