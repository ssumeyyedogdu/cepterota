import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../ortak/animasyon.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';
import '../ortak/katalog.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'ai_planlayici.dart';
import 'il_ekranlari.dart' show gorselKimligi;
import 'iller.dart';
import 'plan_sonuc_ekrani.dart';

// MODÜL C (Sümeyye Doğdu) - AI Rota sekmesi: akıllı gezi planlayıcı formu
//
// Üstte serbest metin kutusu: "500 TL ile İstanbul'da bir gün" yazılınca
// anlaşılan bilgiler forma işlenir. Altta form: nereye, ne zaman, kaç kişi,
// bütçe, ilgi alanları, ulaşım, tempo, konaklama ve özel ihtiyaçlar.
// "Planımı oluştur" ile AkilliPlanlayici günlük programı hesaplar.
class AiPlanlayiciEkrani extends StatefulWidget {
  const AiPlanlayiciEkrani({super.key});

  @override
  State<AiPlanlayiciEkrani> createState() => _AiPlanlayiciEkraniState();
}

class _AiPlanlayiciEkraniState extends State<AiPlanlayiciEkrani> {
  final istem = TextEditingController();
  final butceKutusu = TextEditingController();
  final List<String> secilenSehirler = ['İstanbul'];
  late DateTimeRange tarih = _varsayilanTarih();
  int kisi = 2;
  final Set<String> ilgiler = {'Tarih'};
  PlanUlasim ulasim = PlanUlasim.yuruyusToplu;
  Tempo tempo = Tempo.dengeli;
  String konaklama = 'Orta';
  bool erisilebilir = false;
  bool cocuklu = false;
  String? anlasilan; // metinden anlaşılanların özeti
  List<String> anlasilanlar = []; // çip olarak gösterilen parçalar
  List<Il> tumIller = [];
  String? ilce;

  @override
  void initState() {
    super.initState();
    IlVerisi.iller().then((l) {
      if (mounted) setState(() => tumIller = l);
    });
  }

  Il? get tekIl =>
      secilenSehirler.length == 1 ? tumIller.where((i) => i.ad == secilenSehirler.first).firstOrNull : null;

  static DateTimeRange _varsayilanTarih() {
    final bugun = DateUtils.dateOnly(DateTime.now());
    // bir sonraki cumartesi-pazar
    final cumartesi = bugun.add(Duration(days: (DateTime.saturday - bugun.weekday + 7) % 7));
    return DateTimeRange(start: cumartesi, end: cumartesi.add(const Duration(days: 1)));
  }

  int get gun => tarih.end.difference(tarih.start).inDays + 1;

  // Hızlı seçim: rehberde yeri olan şehirler + seçilen diğer iller
  List<String> get sehirListesi => [
        for (final s in sehirler)
          if (mekanlar.any((m) => m.sehir == s.ad)) s.ad,
        for (final s in secilenSehirler)
          if (!sehirler.any((x) => x.ad == s && mekanlar.any((m) => m.sehir == s))) s,
      ];

  // 81 il arasından seçim (aramalı alt sayfa)
  Future<void> ilEkle() async {
    final secilen = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _IlSecici(iller: tumIller, secili: secilenSehirler),
    );
    if (secilen == null) return;
    setState(() {
      if (!secilenSehirler.contains(secilen)) secilenSehirler.add(secilen);
      ilce = null;
    });
  }

  @override
  void dispose() {
    istem.dispose();
    butceKutusu.dispose();
    super.dispose();
  }

  void metniAnla() {
    final c = metniCoz(istem.text, iller: tumIller);
    final parcalar = <String>[];
    setState(() {
      if (c.sehirler.isNotEmpty) {
        secilenSehirler
          ..clear()
          ..addAll(c.sehirler);
        ilce = c.ilce;
        parcalar.add(c.ilce == null ? secilenSehirler.join(', ') : '${secilenSehirler.first} · ${c.ilce}');
      }
      if (c.baslangic != null) {
        final g = gun;
        tarih = DateTimeRange(start: c.baslangic!, end: c.baslangic!.add(Duration(days: g - 1)));
        parcalar.add(DateFormat('d MMMM EEEE', 'tr').format(c.baslangic!));
      }
      if (c.gun != null) {
        final g = c.gun!.clamp(1, 7);
        tarih = DateTimeRange(start: tarih.start, end: tarih.start.add(Duration(days: g - 1)));
        parcalar.add('$g gün');
      }
      if (c.kisi != null) {
        kisi = c.kisi!.clamp(1, 10);
        parcalar.add('$kisi kişi');
      }
      if (c.butce != null) {
        butceKutusu.text = c.butce!.round().toString();
        parcalar.add('bütçe ${tlYazKisa(c.butce!)}');
      }
      if (c.ilgiler.isNotEmpty) {
        ilgiler
          ..clear()
          ..addAll(c.ilgiler);
        parcalar.addAll(c.ilgiler);
      }
      if (c.tempo != null) {
        tempo = c.tempo!;
        parcalar.add(
            switch (tempo) { Tempo.sakin => 'sakin tempo', Tempo.dengeli => 'dengeli', Tempo.yogun => 'yoğun tempo' });
      }
      if (c.ulasim != null) {
        ulasim = c.ulasim!;
        parcalar.add(ulasim == PlanUlasim.arac ? 'araçla' : 'toplu taşıma');
      }
      if (c.konaklama != null) {
        konaklama = c.konaklama!;
        parcalar.add('${konaklama.toLowerCase()} konaklama');
      }
      if (c.cocuklu == true) {
        cocuklu = true;
        parcalar.add('çocuklu');
      }
      if (c.erisilebilir == true) {
        erisilebilir = true;
        parcalar.add('erişilebilir');
      }
      anlasilanlar = parcalar;
      anlasilan = parcalar.isEmpty
          ? 'Metinden bir şey çıkaramadım. İl, ilçe, gün sayısı ya da bütçe yazmayı dene.'
          : 'Anladıklarım aşağıdaki forma işlendi; kontrol edip değiştirebilirsin.';
    });
    FocusScope.of(context).unfocus();
  }

  Future<void> tarihSec() async {
    final bugun = DateUtils.dateOnly(DateTime.now());
    final s = await showDateRangePicker(
      context: context,
      firstDate: bugun,
      lastDate: bugun.add(const Duration(days: 365)),
      initialDateRange: tarih,
      helpText: 'Gezi tarihleri (en çok 7 gün)',
      saveText: 'Tamam',
    );
    if (s == null) return;
    if (s.end.difference(s.start).inDays >= 7) {
      if (mounted) mesajGoster(context, 'Planlayıcı en çok 7 günlük gezi hazırlıyor.', hata: true);
      return;
    }
    setState(() => tarih = s);
  }

  void olustur() {
    if (secilenSehirler.isEmpty) {
      mesajGoster(context, 'En az bir şehir seç.', hata: true);
      return;
    }
    final butce = double.tryParse(butceKutusu.text.replaceAll('.', '').trim());
    if (butceKutusu.text.trim().isNotEmpty && (butce == null || butce <= 0)) {
      mesajGoster(context, 'Bütçeyi sayı olarak yaz (ör. 5000).', hata: true);
      return;
    }
    final istek = PlanIstegi(
      sehirler: [...secilenSehirler],
      baslangic: tarih.start,
      gun: gun,
      kisi: kisi,
      butce: butce,
      ilgiler: {...ilgiler},
      ulasim: ulasim,
      tempo: tempo,
      konaklama: konaklama,
      erisilebilir: erisilebilir,
      cocuklu: cocuklu,
      ilce: secilenSehirler.length == 1 ? ilce : null,
    );
    Navigator.push(context, MaterialPageRoute(builder: (_) => PlanSonucEkrani(istek: istek)));
  }

  @override
  Widget build(BuildContext context) {
    final ust = MediaQuery.paddingOf(context).top;
    final alt = MediaQuery.paddingOf(context).bottom;
    return ColoredBox(
      color: Renk.kum,
      child: Stack(children: [
        ListView(
          padding: EdgeInsets.fromLTRB(20, ust + 12, 20, 90 + alt),
          children: [
            Row(children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(color: Renk.acikMavi, borderRadius: BorderRadius.circular(12)),
                alignment: Alignment.center,
                child: Ikon(Ikonlar.yildizlar, boyut: 19, renk: Renk.kobalt),
              ),
              const SizedBox(width: 10),
              Text('AI Rota', style: Yazi.metin(15, agirlik: 800, renk: Renk.kobalt)),
            ]),
            const SizedBox(height: 14),
            Text('Gezini birlikte\nplanlayalım', style: Yazi.baslik(30, satir: 35, renk: Renk.gece)),
            const SizedBox(height: 8),
            Text('Bütçene, zamanına ve ilgi alanlarına göre gün gün program, yol süreleri ve tahmini maliyet.',
                style: Yazi.metin(14, satir: 21, renk: Renk.govde)),
            const SizedBox(height: 18),
            // Serbest metin
            Container(
              padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
              decoration: BoxDecoration(
                color: Renk.yuzey,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: Renk.kumCizgi),
                boxShadow: Renk.kartGolgesi,
              ),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: istem,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => metniAnla(),
                    style: Yazi.metin(15, agirlik: 600, renk: Renk.gece),
                    cursorColor: Renk.kobalt,
                    decoration: _sade('Nereyi, ne zaman, kimlerle gezmek istersin? Aklındakini yaz.', 15),
                  ),
                ),
                const SizedBox(width: 8),
                Dokun(
                  etiket: 'Metni anla',
                  onTap: metniAnla,
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: Renk.kobalt, borderRadius: BorderRadius.circular(14)),
                    alignment: Alignment.center,
                    child: const Ikon(Ikonlar.sagOk, boyut: 20, renk: Colors.white, kalinlik: 2.2),
                  ),
                ),
              ]),
            ),
            if (anlasilan != null) ...[
              const SizedBox(height: 10),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Nabiz(child: Ikon(Ikonlar.yildizlar, boyut: 14, renk: Renk.kobalt)),
                ),
                const SizedBox(width: 6),
                Expanded(child: Text(anlasilan!, style: Yazi.metin(13, satir: 19, renk: Renk.govde))),
              ]),
              if (anlasilanlar.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final (k, p) in anlasilanlar.indexed)
                    Belir(
                      key: ValueKey('anla$k$p'),
                      sira: k,
                      aralik: const Duration(milliseconds: 90),
                      kayma: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: Renk.kobalt.withValues(alpha: .1),
                          borderRadius: BorderRadius.circular(99),
                          border: Border.all(color: Renk.kobalt.withValues(alpha: .25)),
                        ),
                        child: Text(p, style: Yazi.metin(12.5, agirlik: 700, renk: Renk.kobalt)),
                      ),
                    ),
                ]),
              ],
            ],
            const SizedBox(height: 22),
            _Bolum(
              baslik: 'Nereye?',
              alt: '81 ilin hepsi planlanabilir. Birden fazla il seçersen günler illere bölünür.',
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final s in sehirListesi)
                    Cip(
                      s,
                      secili: secilenSehirler.contains(s),
                      yukseklik: 38,
                      yaziBoyutu: 14,
                      tikli: true,
                      onTap: () => setState(() {
                        secilenSehirler.contains(s) ? secilenSehirler.remove(s) : secilenSehirler.add(s);
                        ilce = null;
                      }),
                    ),
                  Cip('81 il',
                      yukseklik: 38,
                      yaziBoyutu: 14,
                      on: Ikon(Ikonlar.arti, boyut: 15, renk: Renk.kobalt, kalinlik: 2.2),
                      onTap: tumIller.isEmpty ? null : ilEkle),
                ]),
                if (tekIl case final il? when il.ilceler.length > 1) ...[
                  const SizedBox(height: 12),
                  PopupMenuButton<String>(
                    tooltip: 'İlçe seç',
                    onSelected: (v) => setState(() => ilce = v == '' ? null : v),
                    itemBuilder: (_) => [
                      PopupMenuItem(value: '', child: Text('Tüm ${il.ad}')),
                      for (final x in il.ilceler) PopupMenuItem(value: x, child: Text(x)),
                    ],
                    child: Container(
                      height: 46,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: BoxDecoration(
                        color: ilce == null ? Renk.yuzey : Renk.koyuDolgu,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: ilce == null ? Renk.kumCizgi : Renk.koyuDolgu),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Ikon(Ikonlar.konum, boyut: 17, renk: ilce == null ? Renk.gece : Colors.white),
                        const SizedBox(width: 8),
                        Text(ilce == null ? 'İlçe: tüm ${il.ad}' : 'İlçe: $ilce',
                            style: Yazi.metin(14, agirlik: 700, renk: ilce == null ? Renk.gece : Colors.white)),
                        const SizedBox(width: 6),
                        Ikon(Ikonlar.asagi, boyut: 15, renk: ilce == null ? Renk.soluk : Colors.white70),
                      ]),
                    ),
                  ),
                ],
              ]),
            ),
            _Bolum(
              baslik: 'Ne zaman?',
              child: Dokun(
                onTap: tarihSec,
                child: Container(
                  height: 56,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: Renk.yuzey,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Renk.kumCizgi),
                  ),
                  child: Row(children: [
                    Ikon(Ikonlar.takvim, boyut: 19, renk: Renk.gece),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        gun == 1
                            ? DateFormat('d MMMM EEEE', 'tr').format(tarih.start)
                            : '${tarihAraligiYaz(tarih.start, tarih.end)} · $gun gün',
                        style: Yazi.metin(15, agirlik: 700, renk: Renk.gece),
                      ),
                    ),
                    Ikon(Ikonlar.sag, boyut: 18, renk: Renk.soluk),
                  ]),
                ),
              ),
            ),
            _Bolum(
              baslik: 'Kaç kişi, ne kadar bütçe?',
              child: Row(children: [
                Container(
                  height: 56,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: Renk.yuzey,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Renk.kumCizgi),
                  ),
                  child: Row(children: [
                    _Adim(Ikonlar.eksi, 'Bir kişi azalt', kisi > 1 ? () => setState(() => kisi--) : null),
                    SizedBox(
                      width: 62,
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Text('$kisi', style: Yazi.metin(17, agirlik: 800, renk: Renk.gece)),
                        Text('kişi', style: Yazi.metin(11, renk: Renk.soluk)),
                      ]),
                    ),
                    _Adim(Ikonlar.arti, 'Bir kişi artır', kisi < 10 ? () => setState(() => kisi++) : null),
                  ]),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    height: 56,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: Renk.yuzey,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Renk.kumCizgi),
                    ),
                    child: Row(children: [
                      Ikon(Ikonlar.cuzdan, boyut: 19, renk: Renk.gece),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: butceKutusu,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(7)
                          ],
                          style: Yazi.metin(15, agirlik: 700, renk: Renk.gece),
                          cursorColor: Renk.kobalt,
                          decoration: _sade('Toplam bütçe (isteğe bağlı)', 14),
                        ),
                      ),
                      Text('₺', style: Yazi.metin(16, agirlik: 800, renk: Renk.soluk)),
                    ]),
                  ),
                ),
              ]),
            ),
            _Bolum(
              baslik: 'Neleri seversin?',
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final k in kategoriler)
                  Cip(
                    k,
                    secili: ilgiler.contains(k),
                    yukseklik: 38,
                    yaziBoyutu: 14,
                    on: Ikon(kategoriStili(k).ikon,
                        boyut: 15, renk: ilgiler.contains(k) ? Colors.white : kategoriStili(k).renk),
                    onTap: () => setState(() => ilgiler.contains(k) ? ilgiler.remove(k) : ilgiler.add(k)),
                  ),
              ]),
            ),
            _Bolum(
              baslik: 'Nasıl gezeceksin?',
              child: _Secici<PlanUlasim>(
                secenekler: const [
                  (deger: PlanUlasim.yuruyusToplu, ad: 'Yürüyüş + toplu taşıma', ikon: Ikonlar.otobus),
                  (deger: PlanUlasim.arac, ad: 'Araçla', ikon: Ikonlar.araba),
                ],
                secili: ulasim,
                onSec: (u) => setState(() => ulasim = u),
              ),
            ),
            _Bolum(
              baslik: 'Tempo',
              alt: switch (tempo) {
                Tempo.sakin => 'Günde ~5,5 saat; ziyaretler acele etmeden.',
                Tempo.dengeli => 'Günde ~7,5 saat; molalarla dengeli bir gün.',
                Tempo.yogun => 'Günde ~9,5 saat; olabildiğince çok yer.',
              },
              child: _Secici<Tempo>(
                secenekler: const [
                  (deger: Tempo.sakin, ad: 'Sakin', ikon: null),
                  (deger: Tempo.dengeli, ad: 'Dengeli', ikon: null),
                  (deger: Tempo.yogun, ad: 'Yoğun', ikon: null),
                ],
                secili: tempo,
                onSec: (t) => setState(() => tempo = t),
              ),
            ),
            _Bolum(
              baslik: 'Konaklama ve yemek',
              child: _Secici<String>(
                secenekler: const [
                  (deger: 'Ekonomik', ad: 'Ekonomik', ikon: null),
                  (deger: 'Orta', ad: 'Orta', ikon: null),
                  (deger: 'Konforlu', ad: 'Konforlu', ikon: null),
                ],
                secili: konaklama,
                onSec: (k) => setState(() => konaklama = k),
              ),
            ),
            _Bolum(
              baslik: 'Özel ihtiyaçlar',
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: Renk.yuzey,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Renk.kumCizgi),
                ),
                child: Column(children: [
                  SwitchListTile(
                    value: erisilebilir,
                    onChanged: (v) => setState(() => erisilebilir = v),
                    title: const Text('Erişilebilir rota'),
                    subtitle: const Text('Erişilebilir olduğu bilinen yerler öne alınır'),
                  ),
                  Divider(color: Renk.kumCizgi),
                  SwitchListTile(
                    value: cocuklu,
                    onChanged: (v) => setState(() => cocuklu = v),
                    title: const Text('Çocukla geziyorum'),
                    subtitle: const Text('Günler kısalır, çok uzun ziyaretler geri planda kalır'),
                  ),
                ]),
              ),
            ),
          ],
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: alt,
          child: MediaQuery.removePadding(
            context: context,
            removeBottom: true,
            child: AltEylemCubugu(
              dolgu: const EdgeInsets.fromLTRB(20, 10, 20, 10),
              child: AnaButon('Planımı oluştur', solIkon: Ikonlar.yildizlar, yukseklik: 52, onTap: olustur),
            ),
          ),
        ),
      ]),
    );
  }
}

// Kutunun içindeki çerçevesiz metin alanı (temadaki kenarlıkları ezer)
InputDecoration _sade(String ipucu, double boyut) => InputDecoration(
      hintText: ipucu,
      hintStyle: Yazi.metin(boyut, agirlik: 500, renk: Renk.soluk),
      isCollapsed: true,
      contentPadding: EdgeInsets.zero,
      filled: false,
      border: InputBorder.none,
      enabledBorder: InputBorder.none,
      focusedBorder: InputBorder.none,
    );

String tlYazKisa(double t) => '${NumberFormat.decimalPattern('tr').format(t.round())} ₺';

class _Bolum extends StatelessWidget {
  final String baslik;
  final String? alt;
  final Widget child;
  const _Bolum({required this.baslik, required this.child, this.alt});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(baslik, style: Yazi.metin(17, agirlik: 800, renk: Renk.gece)),
          if (alt != null) ...[
            const SizedBox(height: 3),
            Text(alt!, style: Yazi.metin(13, renk: Renk.soluk)),
          ],
          const SizedBox(height: 10),
          child,
        ]),
      );
}

class _Adim extends StatelessWidget {
  final String ikon, etiket;
  final VoidCallback? onTap;
  const _Adim(this.ikon, this.etiket, this.onTap);

  @override
  Widget build(BuildContext context) => Dokun(
        etiket: etiket,
        onTap: onTap,
        child: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Renk.kenar)),
          alignment: Alignment.center,
          child: Ikon(ikon, boyut: 16, kalinlik: 2.2, renk: onTap == null ? Renk.kenar : Renk.gece),
        ),
      );
}

// Bölümlü seçici (segment): seçili olan koyu dolgulu
class _Secici<T> extends StatelessWidget {
  final List<({T deger, String ad, String? ikon})> secenekler;
  final T secili;
  final ValueChanged<T> onSec;
  const _Secici({required this.secenekler, required this.secili, required this.onSec});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: Renk.kumKart, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          for (final s in secenekler) ...[
            if (s != secenekler.first) const SizedBox(width: 4),
            Expanded(
              child: Dokun(
                onTap: () => onSec(s.deger),
                etiket: s.ad,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 44,
                  decoration: BoxDecoration(
                    color: s.deger == secili ? Renk.yuzey : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: s.deger == secili ? Renk.butonGolgesi : null,
                  ),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (s.ikon != null) ...[
                      Ikon(s.ikon!, boyut: 16, renk: s.deger == secili ? Renk.gece : Renk.soluk),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(s.ad,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Yazi.metin(13,
                              agirlik: s.deger == secili ? 800 : 600,
                              renk: s.deger == secili ? Renk.gece : Renk.govde)),
                    ),
                  ]),
                ),
              ),
            ),
          ],
        ]),
      );
}

// 81 il arasından aramalı seçim
class _IlSecici extends StatefulWidget {
  final List<Il> iller;
  final List<String> secili;
  const _IlSecici({required this.iller, required this.secili});

  @override
  State<_IlSecici> createState() => _IlSeciciState();
}

class _IlSeciciState extends State<_IlSecici> {
  String q = '';

  @override
  Widget build(BuildContext context) {
    final a = aramaMetni(q);
    final l = widget.iller.where((i) => a.isEmpty || aramaMetni(i.ad).contains(a) || i.plaka == a).toList();
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .78,
      child: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('İl seç', style: Yazi.baslik(22, renk: Renk.gece)),
            const SizedBox(height: 10),
            Container(
              height: 48,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                color: Renk.kum,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Renk.kumCizgi),
              ),
              child: Row(children: [
                Ikon(Ikonlar.ara, boyut: 18, renk: Renk.soluk),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    autofocus: true,
                    onChanged: (v) => setState(() => q = v),
                    style: Yazi.metin(15, agirlik: 600, renk: Renk.gece),
                    decoration: _sade('İl adı ya da plaka', 15),
                  ),
                ),
              ]),
            ),
          ]),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            itemCount: l.length,
            itemBuilder: (_, k) {
              final il = l[k];
              final secili = widget.secili.contains(il.ad);
              return Belir(
                key: ValueKey('ilsec${il.plaka}$q'),
                sira: k < 10 ? k : 0,
                kayma: 18,
                child: Dokun(
                  onTap: () => Navigator.pop(context, il.ad),
                  etiket: il.ad,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Gorsel(gorselKimligi(il), genislik: 54, yukseklik: 54),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(il.ad, style: Yazi.metin(16, agirlik: 800, renk: Renk.gece)),
                          Text('${il.plaka} · ${noktaliSayi(il.sayi)} yer · ${il.ilceler.length} ilçe',
                              style: Yazi.metin(12.5, renk: Renk.soluk)),
                        ]),
                      ),
                      if (secili) Ikon(Ikonlar.tik, boyut: 18, renk: Renk.kobalt, kalinlik: 2.4),
                    ]),
                  ),
                ),
              );
            },
          ),
        ),
      ]),
    );
  }
}
