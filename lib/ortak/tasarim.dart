import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ikonlar.dart';
import 'tema.dart';

// ORTAK ÇEKİRDEK - Tasarım dosyasındaki tekrar eden parçalar
// (ölçüler tasarımdaki px değerleriyle aynı)

// Basınca hafifçe solan dokunma alanı (dalga efekti tasarımda yok)
class Dokun extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final String? etiket; // ekran okuyucu için
  const Dokun({super.key, required this.child, this.onTap, this.etiket});

  @override
  State<Dokun> createState() => _DokunState();
}

class _DokunState extends State<Dokun> {
  bool basili = false;

  @override
  Widget build(BuildContext context) {
    final govde = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap == null
          ? null
          : () {
              HapticFeedback.selectionClick(); // hafif dokunma titreşimi
              widget.onTap!();
            },
      onTapDown: widget.onTap == null ? null : (_) => setState(() => basili = true),
      onTapUp: (_) => setState(() => basili = false),
      onTapCancel: () => setState(() => basili = false),
      // Basınca hafifçe küçülür, bırakınca yumuşak bir yayla geri gelir
      child: AnimatedScale(
        scale: basili ? 0.965 : 1,
        duration: basili ? const Duration(milliseconds: 100) : const Duration(milliseconds: 380),
        curve: basili ? Curves.easeOut : Curves.easeOutBack,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 120),
          opacity: basili ? 0.85 : 1,
          child: widget.child,
        ),
      ),
    );
    if (widget.onTap == null) return widget.child;
    return Semantics(button: true, label: widget.etiket, child: govde);
  }
}

// 44px beyaz yuvarlak buton (geri, kapat, bildirim)
class BeyazYuvarlakButon extends StatelessWidget {
  final String ikon;
  final VoidCallback? onTap;
  final double boyut;
  final double ikonBoyutu;
  final Color? renk;
  final String? etiket;
  final Widget? rozet;
  const BeyazYuvarlakButon(this.ikon,
      {super.key, this.onTap, this.boyut = 44, this.ikonBoyutu = 20, this.renk, this.etiket, this.rozet});

  @override
  Widget build(BuildContext context) => Dokun(
        onTap: onTap,
        etiket: etiket,
        child: Container(
          width: boyut,
          height: boyut,
          decoration: BoxDecoration(color: Renk.yuzey, shape: BoxShape.circle, boxShadow: Renk.butonGolgesi),
          child: Stack(alignment: Alignment.center, children: [
            Ikon(ikon, boyut: ikonBoyutu, renk: (renk ?? Renk.gece)),
            if (rozet != null) Positioned(top: 10, right: 11, child: rozet!),
          ]),
        ),
      );
}

// Fotoğraf üstündeki buzlu cam buton
class CamButon extends StatelessWidget {
  final String ikon;
  final VoidCallback? onTap;
  final double boyut;
  final double ikonBoyutu;
  final String? etiket;
  const CamButon(this.ikon, {super.key, this.onTap, this.boyut = 44, this.ikonBoyutu = 20, this.etiket});

  @override
  Widget build(BuildContext context) => Dokun(
        onTap: onTap,
        etiket: etiket,
        child: Cam(
          yaricap: boyut / 2,
          child: Container(
            width: boyut,
            height: boyut,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
            ),
            alignment: Alignment.center,
            child: Ikon(ikon, boyut: ikonBoyutu, renk: Colors.white),
          ),
        ),
      );
}

// backdrop-filter: blur(...)
class Cam extends StatelessWidget {
  final Widget child;
  final double yaricap;
  final double bulaniklik;
  const Cam({super.key, required this.child, this.yaricap = 99, this.bulaniklik = 14});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(yaricap),
        child: BackdropFilter(filter: ImageFilter.blur(sigmaX: bulaniklik / 2, sigmaY: bulaniklik / 2), child: child),
      );
}

// Kobalt ana buton (Giriş Yap, Gezime Ekle, Geziyi Kaydet...)
class AnaButon extends StatelessWidget {
  final String yazi;
  final VoidCallback? onTap;
  final String? solIkon;
  final String? sagIkon;
  final double ikonKalinligi;
  final double yukseklik;
  final double yaziBoyutu;
  final Color? renk;
  final bool golge;
  final bool yukleniyor;
  const AnaButon(
    this.yazi, {
    super.key,
    this.onTap,
    this.solIkon,
    this.sagIkon,
    this.ikonKalinligi = 1.8,
    this.yukseklik = 56,
    this.yaziBoyutu = 16,
    this.renk,
    this.golge = true,
    this.yukleniyor = false,
  });

  @override
  Widget build(BuildContext context) {
    final aktif = onTap != null;
    final on = aktif ? Colors.white : Renk.soluk;
    return Dokun(
      onTap: yukleniyor ? null : onTap,
      child: Container(
        height: yukseklik,
        decoration: BoxDecoration(
          color: aktif ? (renk ?? Renk.kobalt) : Renk.gri100,
          borderRadius: BorderRadius.circular(18),
          boxShadow: aktif && golge && renk == null ? Renk.maviParilti : null,
        ),
        alignment: Alignment.center,
        child: yukleniyor
            ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white))
            : Row(mainAxisSize: MainAxisSize.min, children: [
                if (solIkon != null) ...[Ikon(solIkon!, boyut: 18, renk: on, kalinlik: ikonKalinligi), const SizedBox(width: 8)],
                Flexible(
                  child: Text(yazi,
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(yaziBoyutu, agirlik: 700, renk: on)),
                ),
                if (sagIkon != null) ...[const SizedBox(width: 8), Ikon(sagIkon!, boyut: 18, renk: on, kalinlik: ikonKalinligi)],
              ]),
      ),
    );
  }
}

// Beyaz, gri kenarlı ikinci buton (Yol Tarifi Al)
class IkincilButon extends StatelessWidget {
  final String yazi;
  final VoidCallback? onTap;
  final String? solIkon;
  final double yukseklik;
  const IkincilButon(this.yazi, {super.key, this.onTap, this.solIkon, this.yukseklik = 54});

  @override
  Widget build(BuildContext context) => Dokun(
        onTap: onTap,
        child: Container(
          height: yukseklik,
          decoration: BoxDecoration(
            color: Renk.yuzey,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: Renk.kenar),
          ),
          alignment: Alignment.center,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (solIkon != null) ...[Ikon(solIkon!, boyut: 18, renk: Renk.gece), const SizedBox(width: 8)],
            Text(yazi, style: Yazi.metin(15, agirlik: 700, renk: Renk.gece)),
          ]),
        ),
      );
}

// Ekranın altına sabitlenen eylem çubuğu (yarı saydam kum zemin, üst çizgi)
class AltEylemCubugu extends StatelessWidget {
  final Widget child;
  final Color? zemin;
  final Color? cizgi;
  final bool golge;
  final EdgeInsets dolgu;
  const AltEylemCubugu({
    super.key,
    required this.child,
    this.zemin,
    this.cizgi,
    this.golge = false,
    this.dolgu = const EdgeInsets.fromLTRB(24, 14, 24, 14),
  });

  @override
  Widget build(BuildContext context) {
    final alt = MediaQuery.paddingOf(context).bottom;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
        child: Container(
          // tasarımda alt boşluk 34px = iPhone ana ekran çubuğu alanı
          padding: dolgu.copyWith(bottom: alt > dolgu.bottom ? alt : dolgu.bottom),
          decoration: BoxDecoration(
            color: (zemin ?? Renk.kum.withValues(alpha: 0.96)),
            border: Border(top: BorderSide(color: (cizgi ?? Renk.kumKart))),
            boxShadow: golge ? const [BoxShadow(color: Color(0x0F0B1B3F), offset: Offset(0, -10), blurRadius: 30)] : null,
          ),
          child: child,
        ),
      ),
    );
  }
}

// Bölüm başlığı: "Hafta Sonu İçin ............ Tümünü gör"
class BolumBasligi extends StatelessWidget {
  final String baslik;
  final String? eylem;
  final VoidCallback? onEylem;
  final double boyut;
  final double eylemBoyutu;
  const BolumBasligi(this.baslik, {super.key, this.eylem, this.onEylem, this.boyut = 20, this.eylemBoyutu = 14});

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(child: Text(baslik, style: Yazi.metin(boyut, agirlik: 700, aralik: boyut >= 20 ? -0.3 : 0, renk: Renk.gece))),
          if (eylem != null)
            Dokun(onTap: onEylem, child: Text(eylem!, style: Yazi.metin(eylemBoyutu, agirlik: 700, renk: Renk.kobalt))),
        ],
      );
}

// Etiketli giriş alanı (E-posta, Şifre, Gezi adı): odaklanınca kobalt kenar ve halka
class TasarimAlani extends StatefulWidget {
  final String? etiket;
  final TextEditingController controller;
  final String? ipucu;
  final String? solIkon;
  final Widget? sag;
  final bool gizli;
  final TextInputType? klavye;
  final TextInputAction? eylem;
  final Iterable<String>? otomatikDoldurma;
  final ValueChanged<String>? onGonder;
  final ValueChanged<String>? onDegis;
  final String? Function(String?)? dogrula;
  final double yukseklik;
  final double yaziBoyutu;
  final int yaziAgirligi;
  final double etiketBoyutu;
  final double etiketAraligi;
  final int satir;
  final int? enFazla;
  final FocusNode? odak;
  const TasarimAlani({
    super.key,
    this.etiket,
    required this.controller,
    this.ipucu,
    this.solIkon,
    this.sag,
    this.gizli = false,
    this.klavye,
    this.eylem,
    this.otomatikDoldurma,
    this.onGonder,
    this.onDegis,
    this.dogrula,
    this.yukseklik = 56,
    this.yaziBoyutu = 16,
    this.yaziAgirligi = 400,
    this.etiketBoyutu = 14,
    this.etiketAraligi = 8,
    this.satir = 1,
    this.enFazla,
    this.odak,
  });

  @override
  State<TasarimAlani> createState() => _TasarimAlaniState();
}

class _TasarimAlaniState extends State<TasarimAlani> {
  late final FocusNode odak = widget.odak ?? FocusNode();
  bool odakli = false;

  @override
  void initState() {
    super.initState();
    odak.addListener(() => setState(() => odakli = odak.hasFocus));
  }

  @override
  void dispose() {
    if (widget.odak == null) odak.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FormField<String>(
      initialValue: widget.controller.text,
      validator: widget.dogrula == null ? null : (_) => widget.dogrula!(widget.controller.text),
      builder: (alan) {
        final hata = alan.errorText;
        final kenarRengi = hata != null ? const Color(0xFFD93B42) : (odakli ? Renk.kobalt : Renk.kumCizgi);
        final ikonRengi = odakli ? Renk.kobalt : Renk.soluk;
        final cokSatir = widget.satir > 1;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          if (widget.etiket != null) ...[
            Text(widget.etiket!, style: Yazi.metin(widget.etiketBoyutu, agirlik: 600, renk: Renk.etiket)),
            SizedBox(height: widget.etiketAraligi),
          ],
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            height: cokSatir ? null : widget.yukseklik,
            padding: EdgeInsets.fromLTRB(cokSatir ? 14 : 16, cokSatir ? 12 : 0, widget.sag != null && !cokSatir ? 8 : 16,
                cokSatir ? 8 : 0),
            decoration: BoxDecoration(
              color: Renk.yuzey,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: kenarRengi, width: odakli || hata != null ? 1.5 : 1),
              boxShadow: odakli ? const [BoxShadow(color: Color(0x1F2F63F5), spreadRadius: 4)] : null,
            ),
            child: Row(crossAxisAlignment: cokSatir ? CrossAxisAlignment.start : CrossAxisAlignment.center, children: [
              if (widget.solIkon != null) ...[Ikon(widget.solIkon!, boyut: 20, renk: ikonRengi), const SizedBox(width: 12)],
              Expanded(
                child: TextField(
                  controller: widget.controller,
                  focusNode: odak,
                  obscureText: widget.gizli,
                  obscuringCharacter: '•',
                  keyboardType: cokSatir ? TextInputType.multiline : widget.klavye,
                  textInputAction: widget.eylem,
                  autofillHints: widget.otomatikDoldurma,
                  maxLines: cokSatir ? widget.satir : 1,
                  minLines: cokSatir ? widget.satir : 1,
                  maxLength: widget.enFazla,
                  onSubmitted: widget.onGonder,
                  onChanged: (v) {
                    alan.didChange(v);
                    widget.onDegis?.call(v);
                  },
                  cursorColor: Renk.kobalt,
                  style: Yazi.metin(widget.gizli ? widget.yaziBoyutu + 2 : widget.yaziBoyutu,
                      agirlik: widget.yaziAgirligi,
                      satir: cokSatir ? 20 : null,
                      aralik: widget.gizli ? 2 : null,
                      renk: Renk.gece),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    contentPadding: EdgeInsets.zero,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    counterText: '',
                    hintText: widget.ipucu,
                    hintStyle: Yazi.metin(widget.yaziBoyutu, agirlik: 500, renk: Renk.soluk),
                  ),
                ),
              ),
              if (widget.sag != null) ...[const SizedBox(width: 12), widget.sag!],
            ]),
          ),
          if (hata != null)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(hata, style: Yazi.metin(12, agirlik: 600, renk: const Color(0xFFD93B42))),
            ),
        ]);
      },
    );
  }
}

// Hap biçimli seçim çipi (En Popüler, Tümü 24, Fotoğraf için ideal...)
class Cip extends StatelessWidget {
  final String yazi;
  final bool secili;
  final VoidCallback? onTap;
  final Widget? on; // yazıdan önce (ikon)
  final String? sayi;
  final double yukseklik;
  final double yaziBoyutu;
  final double yatay;
  final Color? seciliZemin;
  final Color? kenar;
  final Color? zemin;
  final Color? yaziRengi;
  final bool tikli; // seçiliyken başta tik göster
  const Cip(
    this.yazi, {
    super.key,
    this.secili = false,
    this.onTap,
    this.on,
    this.sayi,
    this.yukseklik = 38,
    this.yaziBoyutu = 14,
    this.yatay = 16,
    this.seciliZemin,
    this.kenar,
    this.zemin,
    this.yaziRengi,
    this.tikli = false,
  });

  @override
  Widget build(BuildContext context) {
    final yRenk = yaziRengi ?? (secili ? Colors.white : Renk.etiket);
    return Dokun(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        height: yukseklik,
        padding: EdgeInsets.symmetric(horizontal: yatay),
        decoration: BoxDecoration(
          color: zemin ?? (secili ? (seciliZemin ?? Renk.koyuDolgu) : Renk.yuzey),
          borderRadius: BorderRadius.circular(99),
          border: secili && kenar == null ? null : Border.all(color: kenar ?? Renk.kenar),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (tikli && secili) ...[Ikon(Ikonlar.tik, boyut: 14, kalinlik: 2.4, renk: yRenk), const SizedBox(width: 6)],
          if (on != null) ...[on!, const SizedBox(width: 6)],
          Text(yazi, style: Yazi.metin(yaziBoyutu, agirlik: secili ? 700 : 600, renk: yRenk)),
          if (sayi != null) ...[
            const SizedBox(width: 6),
            Text(sayi!,
                style: Yazi.metin(yaziBoyutu,
                    agirlik: secili ? 700 : 600,
                    renk: secili ? Colors.white.withValues(alpha: 0.6) : Renk.soluk)),
          ],
        ]),
      ),
    );
  }
}

// Fotoğraf üstündeki beyaz puan rozeti (★ 4.7)
class PuanRozeti extends StatelessWidget {
  final double puan;
  const PuanRozeti(this.puan, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
        decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.95), borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Ikon(Ikonlar.yildizDolu, boyut: 11, renk: Renk.kehribar, dolu: true),
          const SizedBox(width: 3),
          Text(puanYazisi(puan), style: Yazi.metin(11, agirlik: 800, renk: const Color(0xFF222222))),
        ]),
      );
}

String puanYazisi(double p) => p.toStringAsFixed(1);

// 12400 → "12,4B"
String binYazisi(int n) {
  if (n < 1000) return '$n';
  final b = n / 1000;
  final s = b >= 10 ? b.toStringAsFixed(1) : b.toStringAsFixed(1);
  return '${s.replaceAll('.', ',').replaceAll(',0', '')}B';
}

// 8214 → "8.214"
String noktaliSayi(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write('.');
    b.write(s[i]);
  }
  return b.toString();
}

// Sayfa başlığı (Fraunces, isteğe bağlı italik son kelime): "Yeni bir gezi *planla*"
class SayfaBasligi extends StatelessWidget {
  final String duz;
  final String? italik;
  final double boyut;
  final double satir;
  final double aralik;
  final Color? renk;
  final TextAlign hiza;
  final Color? italikRenk;
  const SayfaBasligi(this.duz,
      {super.key,
      this.italik,
      this.boyut = 31,
      this.satir = 36,
      this.aralik = -0.9,
      this.renk,
      this.hiza = TextAlign.start,
      this.italikRenk});

  @override
  Widget build(BuildContext context) => Text.rich(
        TextSpan(children: [
          TextSpan(text: duz, style: Yazi.baslik(boyut, satir: satir, aralik: aralik, renk: (renk ?? Renk.gece))),
          if (italik != null)
            TextSpan(
                text: italik,
                style: Yazi.baslik(boyut, italik: true, satir: satir, aralik: aralik, renk: italikRenk ?? Renk.kobalt)),
        ]),
        textAlign: hiza,
      );
}

// İçerik kartı: beyaz, yumuşak gölgeli
BoxDecoration kartSusu({double yaricap = 24, bool golge = true, Color? kenar}) => BoxDecoration(
      color: Renk.yuzey,
      borderRadius: BorderRadius.circular(yaricap),
      boxShadow: golge ? Renk.kartGolgesi : null,
      border: kenar == null ? null : Border.all(color: kenar),
    );

// Kategoriye göre tasarımdaki ikon ve renkler (Keşfet çipleri, detay kutusu)
({String ikon, Color zemin, Color renk, Color etiket}) kategoriStili(String kategori) {
  switch (kategori) {
    case 'Doğa':
      return (ikon: Ikonlar.dag, zemin: Renk.nane, renk: Renk.turkuazYazi, etiket: Renk.turkuazYazi);
    case 'Tarih':
      return (ikon: Ikonlar.tarih, zemin: Renk.kumKart, renk: const Color(0xFF8A6A3F), etiket: Renk.turkuazYazi);
    case 'Deniz':
      return (ikon: Ikonlar.dalga, zemin: Renk.acikMavi, renk: Renk.kobalt, etiket: Renk.kobaltKoyu);
    case 'Şehir':
      return (ikon: Ikonlar.bina, zemin: const Color(0xFFEEF0F4), renk: const Color(0xFF3B4C75), etiket: const Color(0xFF3B4C75));
    default:
      return (ikon: Ikonlar.catal, zemin: const Color(0xFFFDEEE0), renk: const Color(0xFFC2410C), etiket: const Color(0xFFC2410C));
  }
}
