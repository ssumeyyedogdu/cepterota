import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../ortak/animasyon.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';
import '../ortak/modeller.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'butce.dart';

// MODÜL C (Sümeyye Doğdu) - Bütçe ve harcama takibi
//
// Gezinin toplam bütçesi, kişi sayısı, günlük limit ve kişi başı tutar.
// Kategori bazında tahmini maliyet ile gerçekleşen harcama yan yana.
// Bütçe aşılınca uygulama içinde uyarı gösterilir (bildirim gönderilmez).
// Bütçe ve harcamalar kullanıcı tarafından silinebilir.

const _kategoriIkonu = {
  'Ulaşım': Ikonlar.otobus,
  'Yemek': Ikonlar.catal,
  'Konaklama': Ikonlar.yatak,
  'Etkinlik': Ikonlar.bilet,
  'Diğer': Ikonlar.cuzdan,
};

int _gunSayisi(GeziPlani g) => g.tarihli ? g.gunSayisi : 1;

// Gezi detayındaki özet kart
class ButceOzetKarti extends StatefulWidget {
  final GeziPlani gezi;
  final List<Mekan> duraklar;
  const ButceOzetKarti({super.key, required this.gezi, required this.duraklar});

  @override
  State<ButceOzetKarti> createState() => _ButceOzetKartiState();
}

class _ButceOzetKartiState extends State<ButceOzetKarti> {
  late Future<(Butce?, double)> veri = _yukle();

  Future<(Butce?, double)> _yukle() async {
    final b = await ButceDeposu.butce(widget.gezi.id);
    final h = await ButceDeposu.harcamalar(widget.gezi.id);
    return (b, h.fold(0.0, (t, x) => t + x.tutar));
  }

  Future<void> ac() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ButceEkrani(gezi: widget.gezi, duraklar: widget.duraklar)),
    );
    if (mounted) setState(() => veri = _yukle());
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<(Butce?, double)>(
        future: veri,
        builder: (context, s) {
          final b = s.data?.$1;
          final harcanan = s.data?.$2 ?? 0;
          final asim = b != null && harcanan > b.toplam;
          return Dokun(
            onTap: ac,
            etiket: 'Bütçe ve harcamalar',
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Renk.yuzey,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: asim ? Renk.hata : Renk.kumCizgi),
              ),
              child: Row(children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(color: Renk.nane, borderRadius: BorderRadius.circular(12)),
                  alignment: Alignment.center,
                  child: Ikon(Ikonlar.cuzdan, boyut: 20, renk: Renk.turkuazYazi),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Bütçe ve harcamalar', style: Yazi.metin(15, agirlik: 800, renk: Renk.gece)),
                    const SizedBox(height: 3),
                    if (b == null)
                      Text('Henüz bütçe yok · oluşturmak için dokun', style: Yazi.metin(12, renk: Renk.soluk))
                    else ...[
                      Text(
                        asim
                            ? 'Bütçe ${tlYaz(harcanan - b.toplam)} aşıldı'
                            : '${tlYaz(harcanan)} / ${tlYaz(b.toplam)} harcandı',
                        style: Yazi.metin(12, agirlik: asim ? 800 : 500, renk: asim ? Renk.hata : Renk.soluk),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: b.toplam <= 0 ? 0 : (harcanan / b.toplam).clamp(0, 1).toDouble(),
                          minHeight: 5,
                          backgroundColor: Renk.gri100,
                          color: asim ? Renk.hata : Renk.turkuaz,
                        ),
                      ),
                    ],
                  ]),
                ),
                const SizedBox(width: 8),
                Ikon(Ikonlar.sag, boyut: 18, renk: Renk.soluk),
              ]),
            ),
          );
        },
      );
}

class ButceEkrani extends StatefulWidget {
  final GeziPlani gezi;
  final List<Mekan> duraklar;
  const ButceEkrani({super.key, required this.gezi, required this.duraklar});

  @override
  State<ButceEkrani> createState() => _ButceEkraniState();
}

class _ButceEkraniState extends State<ButceEkrani> {
  Butce? butce;
  List<Harcama> harcamalar = [];
  bool yuklendi = false;

  @override
  void initState() {
    super.initState();
    yukle();
  }

  Future<void> yukle() async {
    final b = await ButceDeposu.butce(widget.gezi.id);
    final h = await ButceDeposu.harcamalar(widget.gezi.id);
    if (!mounted) return;
    setState(() {
      butce = b;
      harcamalar = h;
      yuklendi = true;
    });
  }

  double get harcanan => harcamalar.fold(0.0, (t, h) => t + h.tutar);
  double kategoriHarcamasi(String k) => harcamalar.where((h) => h.kategori == k).fold(0.0, (t, h) => t + h.tutar);

  Future<void> butceDuzenle() async {
    final sonuc = await showModalBottomSheet<Butce>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Renk.yuzey,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _ButceFormu(gezi: widget.gezi, duraklar: widget.duraklar, mevcut: butce),
    );
    if (sonuc == null) return;
    await ButceDeposu.kaydet(sonuc);
    await yukle();
  }

  Future<void> harcamaEkle() async {
    final eklendi = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Renk.yuzey,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (_) => _HarcamaFormu(gezi: widget.gezi),
    );
    if (eklendi != true) return;
    final onceAsim = butce != null && harcanan > butce!.toplam;
    await yukle();
    if (!mounted) return;
    if (butce != null && harcanan > butce!.toplam && !onceAsim) {
      mesajGoster(context, 'Dikkat: bütçeni ${tlYaz(harcanan - butce!.toplam)} aştın', hata: true);
    }
  }

  Future<void> harcamaSil(Harcama h) async {
    await ButceDeposu.harcamaSil(h.id);
    await yukle();
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text('${tlYaz(h.tutar)} harcama silindi'),
        action: SnackBarAction(
          label: 'Geri al',
          onPressed: () async {
            await ButceDeposu.harcamaEkle(h.geziId, h.kategori, h.tutar, h.aciklama, h.tarih);
            await yukle();
          },
        ),
      ));
  }

  Future<void> tumunuSil() async {
    final evet = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Bütçe silinsin mi?'),
        content: const Text('Bu gezinin bütçesi ve bütün harcama kayıtları kalıcı olarak silinir.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text('Sil', style: TextStyle(color: Renk.hata)),
          ),
        ],
      ),
    );
    if (evet != true) return;
    await ButceDeposu.sil(widget.gezi.id);
    await yukle();
    if (mounted) mesajGoster(context, 'Bütçe ve harcamalar silindi');
  }

  @override
  Widget build(BuildContext context) {
    final ust = MediaQuery.paddingOf(context).top;
    final alt = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: Renk.kum,
      body: Stack(children: [
        ListView(
          padding: EdgeInsets.fromLTRB(20, ust + 8, 20, 110 + alt),
          children: [
            Row(children: [
              BeyazYuvarlakButon(Ikonlar.geri, etiket: 'Geri', onTap: () => Navigator.pop(context)),
              const Spacer(),
              if (butce != null) ...[
                BeyazYuvarlakButon(Ikonlar.kalem, etiket: 'Bütçeyi düzenle', onTap: butceDuzenle),
                const SizedBox(width: 8),
                BeyazYuvarlakButon(Ikonlar.cop, etiket: 'Bütçeyi sil', onTap: tumunuSil),
              ],
            ]),
            const SizedBox(height: 14),
            Text(buyukHarf(widget.gezi.baslik), style: Yazi.ust(), maxLines: 1, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 6),
            Text('Bütçe ve harcamalar', style: Yazi.baslik(28, satir: 33, renk: Renk.gece)),
            const SizedBox(height: 16),
            if (!yuklendi)
              const IskeletListe(adet: 4)
            else if (butce == null)
              _BosButce(onTap: butceDuzenle)
            else ...[
              _ButceKarti(gezi: widget.gezi, butce: butce!, harcanan: harcanan, harcamalar: harcamalar),
              const SizedBox(height: 22),
              Text('Kategoriler', style: Yazi.metin(17, agirlik: 800, renk: Renk.gece)),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: kartSusu(yaricap: 18),
                child: Column(children: [
                  for (final k in harcamaKategorileri)
                    _KategoriSatiri(
                      kategori: k,
                      tahmin: butce!.tahmin[k] ?? 0,
                      harcanan: kategoriHarcamasi(k),
                      son: k == harcamaKategorileri.last,
                    ),
                ]),
              ),
              const SizedBox(height: 22),
              Text('Harcamalar · ${harcamalar.length}', style: Yazi.metin(17, agirlik: 800, renk: Renk.gece)),
              const SizedBox(height: 10),
              if (harcamalar.isEmpty)
                Text('Henüz harcama eklemedin. Aşağıdaki düğmeyle ilk harcamanı ekle.',
                    style: Yazi.metin(14, satir: 20, renk: Renk.soluk)),
              for (final h in harcamalar)
                Dismissible(
                  key: ValueKey('harcama_${h.id}'),
                  direction: DismissDirection.endToStart,
                  onDismissed: (_) => harcamaSil(h),
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 20),
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(color: Renk.hata, borderRadius: BorderRadius.circular(16)),
                    child: const Ikon(Ikonlar.cop, boyut: 20, renk: Colors.white),
                  ),
                  child: _HarcamaSatiri(h),
                ),
              if (harcamalar.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text('Silmek için sola kaydır.', style: Yazi.metin(12, renk: Renk.soluk)),
                ),
            ],
          ],
        ),
        if (butce != null)
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: AltEylemCubugu(
              dolgu: EdgeInsets.fromLTRB(20, 12, 20, 12 + alt),
              child: AnaButon('Harcama ekle', solIkon: Ikonlar.arti, yukseklik: 54, onTap: harcamaEkle),
            ),
          ),
      ]),
    );
  }
}

class _BosButce extends StatelessWidget {
  final VoidCallback onTap;
  const _BosButce({required this.onTap});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: kartSusu(yaricap: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Ikon(Ikonlar.cuzdan, boyut: 28, renk: Renk.turkuazYazi),
          const SizedBox(height: 12),
          Text('Bu gezi için bütçe belirle', style: Yazi.metin(18, agirlik: 800, renk: Renk.gece)),
          const SizedBox(height: 6),
          Text(
            'Duraklarına ve gün sayısına göre bir tahmin hazırlarız; tutarı istediğin gibi değiştirebilirsin. '
            'Sonra harcamalarını ekleyip bütçeyle karşılaştır.',
            style: Yazi.metin(14, satir: 21, renk: Renk.govde),
          ),
          const SizedBox(height: 16),
          AnaButon('Bütçe oluştur', solIkon: Ikonlar.arti, yukseklik: 52, onTap: onTap),
        ]),
      );
}

class _ButceKarti extends StatelessWidget {
  final GeziPlani gezi;
  final Butce butce;
  final double harcanan;
  final List<Harcama> harcamalar;
  const _ButceKarti({required this.gezi, required this.butce, required this.harcanan, required this.harcamalar});

  @override
  Widget build(BuildContext context) {
    final kalan = butce.toplam - harcanan;
    final asim = kalan < 0;
    final gun = _gunSayisi(gezi);
    final gunluk = butce.toplam / gun;
    final bugun = DateUtils.dateOnly(DateTime.now());
    final bugunHarcanan = harcamalar.where((h) => DateUtils.isSameDay(h.tarih, bugun)).fold(0.0, (t, h) => t + h.tutar);
    final geziGunu = gezi.tarihli && !bugun.isBefore(gezi.baslangic!) && !bugun.isAfter(gezi.bitis!);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(color: Renk.koyuDolgu, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Harcanan', style: Yazi.metin(12, agirlik: 700, renk: Colors.white70)),
        const SizedBox(height: 2),
        Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
          Text(tlYaz(harcanan), style: Yazi.baslik(30, renk: Colors.white)),
          const SizedBox(width: 6),
          Text('/ ${tlYaz(butce.toplam)}', style: Yazi.metin(15, agirlik: 600, renk: Colors.white70)),
        ]),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(5),
          child: LinearProgressIndicator(
            value: butce.toplam <= 0 ? 0 : (harcanan / butce.toplam).clamp(0, 1).toDouble(),
            minHeight: 8,
            backgroundColor: Colors.white24,
            color: asim ? const Color(0xFFFF6B6B) : const Color(0xFF2BC3B0),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          asim ? 'Bütçe ${tlYaz(-kalan)} aşıldı' : '${tlYaz(kalan)} kaldı',
          style: Yazi.metin(14, agirlik: 800, renk: asim ? const Color(0xFFFF8A8A) : Colors.white),
        ),
        const SizedBox(height: 14),
        Container(height: 1, color: Colors.white24),
        const SizedBox(height: 12),
        Row(children: [
          _Hucre('Kişi başı', tlYaz(butce.toplam / max(butce.kisi, 1)), '${butce.kisi} kişi'),
          _Hucre('Günlük limit', tlYaz(gunluk), '$gun gün'),
          if (geziGunu)
            _Hucre('Bugün', tlYaz(bugunHarcanan), bugunHarcanan > gunluk ? 'limit aşıldı' : 'limit içinde',
                uyari: bugunHarcanan > gunluk),
        ]),
      ]),
    );
  }
}

class _Hucre extends StatelessWidget {
  final String etiket, deger, alt;
  final bool uyari;
  const _Hucre(this.etiket, this.deger, this.alt, {this.uyari = false});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(etiket, style: Yazi.metin(11, agirlik: 700, renk: Colors.white60)),
          const SizedBox(height: 2),
          Text(deger, style: Yazi.metin(15, agirlik: 800, renk: Colors.white)),
          Text(alt, style: Yazi.metin(11, renk: uyari ? const Color(0xFFFF8A8A) : Colors.white60)),
        ]),
      );
}

class _KategoriSatiri extends StatelessWidget {
  final String kategori;
  final double tahmin, harcanan;
  final bool son;
  const _KategoriSatiri({required this.kategori, required this.tahmin, required this.harcanan, required this.son});

  @override
  Widget build(BuildContext context) {
    final asim = tahmin > 0 && harcanan > tahmin;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(border: son ? null : Border(bottom: BorderSide(color: Renk.kumCizgi))),
      child: Row(children: [
        Ikon(_kategoriIkonu[kategori]!, boyut: 18, renk: Renk.govde),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(kategori, style: Yazi.metin(14, agirlik: 700, renk: Renk.gece)),
            const SizedBox(height: 4),
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: tahmin <= 0 ? (harcanan > 0 ? 1 : 0) : (harcanan / tahmin).clamp(0, 1).toDouble(),
                minHeight: 4,
                backgroundColor: Renk.gri100,
                color: asim ? Renk.hata : Renk.turkuaz,
              ),
            ),
          ]),
        ),
        const SizedBox(width: 14),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text(tlYaz(harcanan), style: Yazi.metin(14, agirlik: 800, renk: asim ? Renk.hata : Renk.gece)),
          Text(tahmin > 0 ? 'tahmin ${tlYaz(tahmin)}' : 'tahmin yok', style: Yazi.metin(11, renk: Renk.soluk)),
        ]),
      ]),
    );
  }
}

class _HarcamaSatiri extends StatelessWidget {
  final Harcama h;
  const _HarcamaSatiri(this.h);

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Renk.yuzey,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Renk.kumCizgi),
        ),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: Renk.kumKart, borderRadius: BorderRadius.circular(11)),
            alignment: Alignment.center,
            child: Ikon(_kategoriIkonu[h.kategori] ?? Ikonlar.cuzdan, boyut: 17, renk: Renk.gece),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(h.aciklama.isEmpty ? h.kategori : h.aciklama,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(14, agirlik: 700, renk: Renk.gece)),
              Text('${h.kategori} · ${DateFormat('d MMM', 'tr').format(h.tarih)}',
                  style: Yazi.metin(12, renk: Renk.soluk)),
            ]),
          ),
          Text(tlYaz(h.tutar), style: Yazi.metin(15, agirlik: 800, renk: Renk.gece)),
        ]),
      );
}

class _ButceFormu extends StatefulWidget {
  final GeziPlani gezi;
  final List<Mekan> duraklar;
  final Butce? mevcut;
  const _ButceFormu({required this.gezi, required this.duraklar, this.mevcut});

  @override
  State<_ButceFormu> createState() => _ButceFormuState();
}

class _ButceFormuState extends State<_ButceFormu> {
  late int kisi = widget.mevcut?.kisi ?? 2;
  String seviye = 'Orta';
  late final toplam = TextEditingController(
      text: widget.mevcut == null
          ? _tahmin().values.fold(0.0, (a, b) => a + b).round().toString()
          : widget.mevcut!.toplam.round().toString());
  bool elleDegisti = false;

  Map<String, double> _tahmin() => geziMaliyetTahmini(
        duraklar: widget.duraklar,
        gun: _gunSayisi(widget.gezi),
        kisi: kisi,
        konaklama: seviye,
      );

  void tahminiYaz() {
    if (widget.mevcut != null || elleDegisti) return;
    toplam.text = _tahmin().values.fold(0.0, (a, b) => a + b).round().toString();
  }

  @override
  void dispose() {
    toplam.dispose();
    super.dispose();
  }

  void kaydet() {
    final t = double.tryParse(toplam.text.trim());
    if (t == null || t <= 0) {
      mesajGoster(context, 'Geçerli bir tutar yaz.', hata: true);
      return;
    }
    Navigator.pop(
      context,
      Butce(
        geziId: widget.gezi.id,
        toplam: t,
        kisi: kisi,
        tahmin: widget.mevcut != null && widget.mevcut!.kisi == kisi ? widget.mevcut!.tahmin : _tahmin(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.mevcut == null ? 'Bütçe oluştur' : 'Bütçeyi düzenle',
                  style: Yazi.metin(20, agirlik: 800, renk: Renk.gece)),
              const SizedBox(height: 16),
              Text('Kaç kişisiniz?', style: Yazi.metin(14, agirlik: 700, renk: Renk.gece)),
              const SizedBox(height: 8),
              Wrap(spacing: 8, children: [
                for (var k = 1; k <= 6; k++)
                  Cip('$k',
                      secili: kisi == k,
                      onTap: () => setState(() {
                            kisi = k;
                            tahminiYaz();
                          })),
              ]),
              if (widget.mevcut == null) ...[
                const SizedBox(height: 14),
                Text('Konaklama ve yemek', style: Yazi.metin(14, agirlik: 700, renk: Renk.gece)),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: [
                  for (final s in const ['Ekonomik', 'Orta', 'Konforlu'])
                    Cip(s,
                        secili: seviye == s,
                        onTap: () => setState(() {
                              seviye = s;
                              tahminiYaz();
                            })),
                ]),
              ],
              const SizedBox(height: 14),
              Text('Toplam bütçe', style: Yazi.metin(14, agirlik: 700, renk: Renk.gece)),
              const SizedBox(height: 8),
              TextField(
                controller: toplam,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
                onChanged: (_) => elleDegisti = true,
                decoration: const InputDecoration(suffixText: '₺'),
              ),
              if (widget.mevcut == null) ...[
                const SizedBox(height: 6),
                Text('Önerilen tutar ${_gunSayisi(widget.gezi)} gün ve ${widget.duraklar.length} durak için tahmindir.',
                    style: Yazi.metin(12, renk: Renk.soluk)),
              ],
              const SizedBox(height: 18),
              AnaButon('Kaydet', yukseklik: 52, onTap: kaydet),
            ]),
          ),
        ),
      );
}

class _HarcamaFormu extends StatefulWidget {
  final GeziPlani gezi;
  const _HarcamaFormu({required this.gezi});

  @override
  State<_HarcamaFormu> createState() => _HarcamaFormuState();
}

class _HarcamaFormuState extends State<_HarcamaFormu> {
  String kategori = 'Yemek';
  final tutar = TextEditingController();
  final aciklama = TextEditingController();
  DateTime tarih = DateUtils.dateOnly(DateTime.now());
  bool kaydediliyor = false;

  @override
  void dispose() {
    tutar.dispose();
    aciklama.dispose();
    super.dispose();
  }

  Future<void> kaydet() async {
    final t = double.tryParse(tutar.text.trim());
    if (t == null || t <= 0) {
      mesajGoster(context, 'Tutarı yaz.', hata: true);
      return;
    }
    setState(() => kaydediliyor = true);
    await ButceDeposu.harcamaEkle(widget.gezi.id, kategori, t, aciklama.text, tarih);
    if (mounted) Navigator.pop(context, true);
  }

  Future<void> tarihSec() async {
    final s = await showDatePicker(
      context: context,
      initialDate: tarih,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (s != null) setState(() => tarih = s);
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Harcama ekle', style: Yazi.metin(20, agirlik: 800, renk: Renk.gece)),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final k in harcamaKategorileri)
                  Cip(k,
                      secili: kategori == k,
                      on: Ikon(_kategoriIkonu[k]!, boyut: 15, renk: kategori == k ? Colors.white : Renk.govde),
                      onTap: () => setState(() => kategori = k)),
              ]),
              const SizedBox(height: 14),
              TextField(
                controller: tutar,
                autofocus: true,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(7)],
                decoration: const InputDecoration(labelText: 'Tutar', suffixText: '₺'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: aciklama,
                maxLength: 60,
                decoration: const InputDecoration(labelText: 'Açıklama (isteğe bağlı)', counterText: ''),
              ),
              const SizedBox(height: 10),
              Dokun(
                onTap: tarihSec,
                child: Row(children: [
                  Ikon(Ikonlar.takvim, boyut: 18, renk: Renk.govde),
                  const SizedBox(width: 8),
                  Text(DateFormat('d MMMM yyyy', 'tr').format(tarih),
                      style: Yazi.metin(14, agirlik: 700, renk: Renk.gece)),
                  const SizedBox(width: 6),
                  Text('değiştir',
                      style: Yazi.metin(13, renk: Renk.soluk).copyWith(decoration: TextDecoration.underline)),
                ]),
              ),
              const SizedBox(height: 18),
              AnaButon('Ekle', yukseklik: 52, yukleniyor: kaydediliyor, onTap: kaydediliyor ? null : kaydet),
            ]),
          ),
        ),
      );
}
