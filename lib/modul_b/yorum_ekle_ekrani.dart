import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../modul_a/oturum_durumu.dart';
import '../ortak/bilesenler.dart';
import '../ortak/dogrulayicilar.dart';
import '../ortak/ikonlar.dart';
import '../ortak/modeller.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'gezi_durumu.dart';
import 'yorum_deposu.dart';

// MODÜL B (Fatma Akyasan) - Değerlendirme (tasarımdaki "10 Değerlendirme")
// Yıldız puanı, hızlı etiketler, yorum metni (en az 10, en çok 500 karakter)
// ve isteğe bağlı fotoğraf. Mekan bitmiş bir gezide varsa "Gezildi" rozeti ve
// ziyaret tarihi gösterilir. Seçilen etiketler yorumun sonuna eklenir.
class YorumEkleEkrani extends StatefulWidget {
  final Mekan mekan;
  const YorumEkleEkrani({super.key, required this.mekan});

  @override
  State<YorumEkleEkrani> createState() => _YorumEkleEkraniState();
}

class _YorumEkleEkraniState extends State<YorumEkleEkrani> {
  static const anlamlar = ['', 'Hiç beğenmedim', 'Pek değil', 'Fena değil', 'Çok iyi!', 'Mükemmel!'];
  static const etiketler = ['Fotoğraf için ideal', 'Kalabalık', 'Aile dostu', 'Ulaşımı kolay'];

  final formKey = GlobalKey<FormState>();
  final metin = TextEditingController();
  final odak = FocusNode();
  int puan = 0;
  String? puanHatasi;
  final Set<String> secilenler = {};
  Uint8List? foto;
  bool kaydediliyor = false;

  @override
  void initState() {
    super.initState();
    odak.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    metin.dispose();
    odak.dispose();
    super.dispose();
  }

  Future<void> fotografSec() async {
    final kaynak = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: Renk.yuzey,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: Ikon(Ikonlar.kamera, renk: Renk.gece),
            title: Text('Fotoğraf çek', style: Yazi.metin(15, agirlik: 600, renk: Renk.gece)),
            onTap: () => Navigator.pop(c, ImageSource.camera),
          ),
          ListTile(
            leading: Ikon(Ikonlar.resim, renk: Renk.gece),
            title: Text('Galeriden seç', style: Yazi.metin(15, agirlik: 600, renk: Renk.gece)),
            onTap: () => Navigator.pop(c, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (kaynak == null) return;
    try {
      final d = await ImagePicker().pickImage(source: kaynak, maxWidth: 1280, maxHeight: 1280, imageQuality: 75);
      if (d == null) return;
      final b = await d.readAsBytes();
      setState(() => foto = b);
    } catch (_) {
      if (mounted) mesajGoster(context, 'Fotoğraf alınamadı; kamera/galeri iznini kontrol et.', hata: true);
    }
  }

  Future<void> gonder() async {
    final gecerli = formKey.currentState!.validate();
    setState(() => puanHatasi = Dogrulayicilar.puan(puan));
    if (!gecerli || puanHatasi != null) return;
    setState(() => kaydediliyor = true);
    final ekler = etiketler.where(secilenler.contains).join(' · ');
    await YorumDeposu.ekle(
      kullanici: context.read<OturumDurumu>().kullanici!,
      mekanId: widget.mekan.id,
      puan: puan,
      metin: ekler.isEmpty ? metin.text : '${metin.text.trim()}\n\n$ekler',
      foto: foto,
    );
    if (!mounted) return;
    Navigator.pop(context, true);
    mesajGoster(context, 'Değerlendirmen yayınlandı. Teşekkürler!');
  }

  void sonra() {
    Navigator.pop(context, false);
    mesajGoster(context, 'Tamam, daha sonra hatırlatırız.');
  }

  // Mekanın yer aldığı, tarihi geçmiş en son gezinin başlangıç günü
  DateTime? ziyaretTarihi(BuildContext context) {
    final bugun = DateUtils.dateOnly(DateTime.now());
    final gecmis = context
        .watch<GeziDurumu>()
        .geziler
        .where((g) => g.tarihli && g.bitis!.isBefore(bugun) && g.durakIdleri.contains(widget.mekan.id))
        .toList()
      ..sort((a, b) => b.baslangic!.compareTo(a.baslangic!));
    return gecmis.isEmpty ? null : gecmis.first.baslangic;
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.mekan;
    final ust = MediaQuery.paddingOf(context).top;
    final ziyaret = ziyaretTarihi(context);
    final okuyucu = ((m.yorumSayisi / 100).round() * 100).clamp(100, 999900);

    return Scaffold(
      backgroundColor: Renk.kum,
      body: Form(
        key: formKey,
        child: Column(children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(24, ust + 6, 24, 24),
              children: [
                Row(children: [
                  BeyazYuvarlakButon(Ikonlar.kapat, etiket: 'Kapat', onTap: () => Navigator.pop(context, false)),
                  const Spacer(),
                  Dokun(onTap: sonra, child: Text('Sonra hatırlat', style: Yazi.metin(13, agirlik: 700, renk: Renk.soluk))),
                ]),
                const SizedBox(height: 14),
                // Mekan kartı
                Container(
                  height: 72,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: kartSusu(yaricap: 20),
                  child: Row(children: [
                    ClipRRect(borderRadius: BorderRadius.circular(14), child: Gorsel(m.id, genislik: 52, yukseklik: 52)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(m.ad,
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(15, agirlik: 700, renk: Renk.gece)),
                        const SizedBox(height: 3),
                        Row(children: [
                          Ikon(Ikonlar.konum, boyut: 12, renk: Renk.soluk),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              ziyaret == null
                                  ? '${m.konumYazisi}${m.konumYazisi.contains(m.sehir) ? '' : ', ${m.sehir}'}'
                                  : '${m.konumYazisi}${m.konumYazisi.contains(m.sehir) ? '' : ', ${m.sehir}'} · Ziyaret: ${DateFormat('d MMMM', 'tr').format(ziyaret)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Yazi.metin(12, agirlik: 500, renk: Renk.soluk),
                            ),
                          ),
                        ]),
                      ]),
                    ),
                    if (ziyaret != null) ...[
                      const SizedBox(width: 8),
                      Container(
                        height: 26,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(color: const Color(0xFFDDF5F1), borderRadius: BorderRadius.circular(99)),
                        alignment: Alignment.center,
                        child: Text('Gezildi', style: Yazi.metin(11, agirlik: 800, renk: const Color(0xFF0E8C7E))),
                      ),
                    ],
                  ]),
                ),
                const SizedBox(height: 26),
                const SayfaBasligi('Bu mekânı nasıl ', italik: 'buldun?', hiza: TextAlign.center),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Text('Deneyimin, bir sonraki gezgine yol gösterecek.',
                      textAlign: TextAlign.center, style: Yazi.metin(14, satir: 20, renk: Renk.govde)),
                ),
                const SizedBox(height: 20),
                Semantics(
                  label: 'Puan, 5 üzerinden $puan',
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 1; i <= 5; i++) ...[
                      if (i > 1) const SizedBox(width: 10),
                      Dokun(
                        etiket: '$i yıldız',
                        onTap: () => setState(() {
                          puan = i;
                          puanHatasi = null;
                        }),
                        child: _Yildiz(dolu: i <= puan),
                      ),
                    ],
                  ]),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 24,
                  child: Center(
                    child: Text(
                      puanHatasi ?? (puan == 0 ? 'Yıldızlara dokun' : anlamlar[puan]),
                      style: puanHatasi != null
                          ? Yazi.metin(13, agirlik: 600, renk: const Color(0xFFD93A3F))
                          : Yazi.baslik(17, italik: true, renk: puan == 0 ? Renk.soluk : Renk.kehribarYazi),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
                  for (final e in etiketler)
                    Cip(
                      e,
                      secili: secilenler.contains(e),
                      tikli: true,
                      yukseklik: 34,
                      yaziBoyutu: 13,
                      yatay: 13,
                      yaziRengi: secilenler.contains(e) ? null : Renk.govde,
                      onTap: () => setState(() => secilenler.contains(e) ? secilenler.remove(e) : secilenler.add(e)),
                    ),
                ]),
                const SizedBox(height: 22),
                Text('Deneyimini anlat', style: Yazi.metin(13, agirlik: 600, renk: Renk.etiket)),
                const SizedBox(height: 6),
                FormField<String>(
                  validator: (_) => Dogrulayicilar.yorum(metin.text),
                  builder: (alan) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      height: 108,
                      padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                      decoration: BoxDecoration(
                        color: Renk.yuzey,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: alan.hasError ? const Color(0xFFD93A3F) : (odak.hasFocus ? Renk.kobalt : Renk.kumCizgi),
                          width: odak.hasFocus || alan.hasError ? 1.5 : 1,
                        ),
                        boxShadow: odak.hasFocus ? [BoxShadow(color: Renk.acikMavi, spreadRadius: 4)] : null,
                      ),
                      child: Column(children: [
                        Expanded(
                          child: TextField(
                            controller: metin,
                            focusNode: odak,
                            maxLines: null,
                            expands: true,
                            maxLength: 500,
                            textCapitalization: TextCapitalization.sentences,
                            cursorColor: Renk.kobalt,
                            onChanged: (v) {
                              alan.didChange(v);
                              setState(() {});
                            },
                            style: Yazi.metin(14, agirlik: 500, satir: 20, renk: Renk.gece),
                            decoration: InputDecoration.collapsed(
                              hintText: 'Ne beğendin? Gidecek birine ne önerirsin?',
                              hintStyle: Yazi.metin(14, agirlik: 500, satir: 20, renk: Renk.soluk),
                            ).copyWith(enabledBorder: InputBorder.none, focusedBorder: InputBorder.none, filled: false).copyWith(counterText: ''),
                            buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text('${metin.text.length}/500', style: Yazi.metin(11, agirlik: 600, renk: Renk.soluk)),
                        ),
                      ]),
                    ),
                    if (alan.hasError)
                      Padding(
                        padding: const EdgeInsets.only(top: 6, left: 4),
                        child: Text(alan.errorText!, style: Yazi.metin(12, agirlik: 600, renk: const Color(0xFFD93A3F))),
                      ),
                  ]),
                ),
                const SizedBox(height: 20),
                Text.rich(TextSpan(children: [
                  TextSpan(text: 'Fotoğraflar ', style: Yazi.metin(13, agirlik: 600, renk: Renk.etiket)),
                  TextSpan(text: '· isteğe bağlı', style: Yazi.metin(13, agirlik: 500, renk: Renk.soluk)),
                ])),
                const SizedBox(height: 8),
                Row(children: [
                  if (foto != null) ...[
                    SizedBox(
                      width: 72,
                      height: 72,
                      child: Stack(clipBehavior: Clip.none, children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(16),
                          child: Image.memory(foto!, width: 72, height: 72, fit: BoxFit.cover),
                        ),
                        Positioned(
                          top: -6,
                          right: -6,
                          child: Dokun(
                            etiket: 'Fotoğrafı kaldır',
                            onTap: () => setState(() => foto = null),
                            child: Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(
                                color: Renk.koyuDolgu,
                                shape: BoxShape.circle,
                                border: Border.all(color: Renk.kum, width: 2),
                              ),
                              alignment: Alignment.center,
                              child: const Ikon(Ikonlar.kapat, boyut: 11, kalinlik: 2.6, renk: Colors.white),
                            ),
                          ),
                        ),
                      ]),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Dokun(
                    onTap: fotografSec,
                    etiket: foto == null ? 'Fotoğraf ekle' : 'Fotoğrafı değiştir',
                    child: CustomPaint(
                      foregroundPainter: _KesikliKutu(),
                      child: Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(color: Renk.kumKart, borderRadius: BorderRadius.circular(16)),
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Ikon(Ikonlar.kamera, boyut: 20, renk: Renk.kobalt),
                          const SizedBox(height: 4),
                          Text(foto == null ? 'Fotoğraf ekle' : 'Değiştir',
                              style: Yazi.metin(10.5, agirlik: 700, renk: Renk.kobalt)),
                        ]),
                      ),
                    ),
                  ),
                ]),
              ],
            ),
          ),
          AltEylemCubugu(
            dolgu: const EdgeInsets.fromLTRB(24, 12, 24, 34),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              AnaButon('Değerlendirmeyi Gönder',
                  sagIkon: Ikonlar.gonder, yukseklik: 54, yukleniyor: kaydediliyor, onTap: gonder),
              const SizedBox(height: 8),
              Text('Teşekkürler! Yorumun ${noktaliSayi(okuyucu)} gezgine ilham olacak 🧭',
                  textAlign: TextAlign.center, style: Yazi.metin(12, agirlik: 500, renk: Renk.soluk)),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _Yildiz extends StatelessWidget {
  final bool dolu;
  const _Yildiz({required this.dolu});

  static const _yol = 'M12 2.6l2.9 5.9 6.5.9-4.7 4.6 1.1 6.5L12 17.4l-5.8 3.1 1.1-6.5L2.6 9.4l6.5-.9Z';

  @override
  Widget build(BuildContext context) => SvgPicture.string(
        dolu
            ? '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="$_yol" fill="#F5A524" stroke="#F5A524" stroke-width="1.2" stroke-linejoin="round"/></svg>'
            : '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"><path d="$_yol" fill="#FFFFFF" stroke="#E9DFCF" stroke-width="1.4" stroke-linejoin="round"/></svg>',
        width: 44,
        height: 44,
      );
}

class _KesikliKutu extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final yol = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(16)).deflate(0.75));
    final p = Paint()
      ..color = Renk.kumKoyu
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    for (final m in yol.computeMetrics()) {
      for (double d = 0; d < m.length; d += 9) {
        canvas.drawPath(m.extractPath(d, d + 5), p);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
