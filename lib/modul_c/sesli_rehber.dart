import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';

import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';
import '../ortak/modeller.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';

// MODÜL C (Sümeyye Doğdu) - Sesli rehber
//
// Cihazın kendi metin okuma motoruyla (flutter_tts, tr-TR) bir yerin
// bilgilerini sesli anlatır. Anlatım YALNIZCA uygulamanın katalogundaki
// bilgilerden kurulur: açıklama, konum, ziyaret süresi, ücret,
// erişilebilirlik. Uydurma tarihî bilgi eklenmez; ekranda kaynak notu var.
//
// Modlar: Kısa (özet), Detaylı (tüm bölümler), Çocuk (daha yavaş ve
// sade cümlelerle aynı bilgiler).

enum RehberModu { kisa, detayli, cocuk }

typedef RehberBolumu = ({String baslik, String metin});

// "3–4 saat" → "3 ile 4 saat"; cümle sonu yoksa nokta ekler
String _cumle(String s) {
  final t = s.trim();
  if (t.isEmpty) return t;
  return RegExp(r'[.!?…]$').hasMatch(t) ? t : '$t.';
}

String _sure(String s) => s.replaceAllMapped(RegExp(r'(\d+)\s*[–-]\s*(\d+)'), (m) => '${m[1]} ile ${m[2]}');

List<RehberBolumu> rehberMetni(Mekan m, RehberModu mod) {
  final yer = m.konum == null ? m.sehir : (m.konum!.contains(m.sehir) ? m.konum! : '${m.konum}, ${m.sehir}');
  final sure = _sure(m.ziyaretSuresi);
  final giris = m.ucretsiz
      ? 'Girişin ücretsiz olması da ayrıca güzel.'
      : (m.ucret.toLowerCase().contains('müzekart')
          ? 'Müzekart\'ın varsa girişte işine yarayacak.'
          : 'Giriş ücretli; biletini almayı unutma.');
  switch (mod) {
    case RehberModu.kisa:
      return [
        (baslik: 'Tanıtım', metin: '${m.ad}. Hoş geldin! Şu an $yer civarındayız. ${_cumle(m.kisaAciklama)}'),
        (
          baslik: 'Pratik bilgi',
          metin: 'Burayı rahatça gezmek için yaklaşık $sure ayırmanı öneririm. $giris İyi gezmeler!'
        ),
      ];
    case RehberModu.detayli:
      return [
        (
          baslik: 'Tanıtım',
          metin: '${m.ad}. Hoş geldin! $yer bölgesindeyiz; burası daha çok ${m.kategoriMetni.toLowerCase()} '
              'meraklılarının ilgisini çeken bir yer.'
        ),
        (baslik: 'Hakkında', metin: _cumle(m.aciklama)),
        (baslik: 'Ziyaret', metin: 'Acele etmeden gezmek istersen yaklaşık $sure ayırmanı öneririm. $giris'),
        (
          baslik: 'Erişilebilirlik',
          metin: m.erisim == 'Bilgi yok'
              ? 'Erişilebilirlik konusunda elimizde kesin bir bilgi yok; gitmeden önce bir sorman iyi olur.'
              : 'Erişilebilirlik açısından durum şöyle: ${_cumle(m.erisim.toLowerCase())}'
        ),
        (
          baslik: 'Kapanış',
          metin: 'Açılış saatleri zaman zaman değişebiliyor, çıkmadan önce bir göz at. Keyifli gezmeler!'
        ),
      ];
    case RehberModu.cocuk:
      return [
        (
          baslik: 'Merhaba',
          metin: 'Merhaba küçük gezgin! Bugün seninle yeni bir yer keşfedeceğiz: ${m.ad}. Burası ${m.sehir} şehrinde.'
        ),
        (baslik: 'Burası neresi?', metin: _cumle(m.kisaAciklama)),
        (
          baslik: 'Ne kadar kalırız?',
          metin: 'Burayı gezmek aşağı yukarı $sure sürüyor. Gözlerini dört aç, en sevdiğin yeri sonra bize anlat!'
        ),
      ];
  }
}

Future<void> sesliRehberAc(BuildContext context, Mekan m) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => SesliRehberEkrani(mekan: m)));

class SesliRehberEkrani extends StatefulWidget {
  final Mekan mekan;
  const SesliRehberEkrani({super.key, required this.mekan});

  @override
  State<SesliRehberEkrani> createState() => _SesliRehberEkraniState();
}

class _SesliRehberEkraniState extends State<SesliRehberEkrani> {
  final tts = FlutterTts();
  RehberModu mod = RehberModu.kisa;
  int bolum = 0;
  bool caliyor = false;
  double hiz = 1.0; // 0.75 / 1.0 / 1.25 (kullanıcıya gösterilen)
  bool? turkceVar; // null: henüz bilinmiyor
  bool motorHatasi = false;

  List<RehberBolumu> get bolumler => rehberMetni(widget.mekan, mod);

  @override
  void initState() {
    super.initState();
    _hazirla();
  }

  Future<void> _hazirla() async {
    try {
      tts.setCompletionHandler(() {
        if (!mounted || !caliyor) return;
        if (bolum < bolumler.length - 1) {
          setState(() => bolum++);
          _oku(durdur: false);
        } else {
          setState(() {
            caliyor = false;
            bolum = 0;
          });
        }
      });
      tts.setErrorHandler((_) {
        if (mounted) setState(() => caliyor = false);
      });
      await tts
          .setIosAudioCategory(IosTextToSpeechAudioCategory.playback, [IosTextToSpeechAudioCategoryOptions.duckOthers]);
      final var_ = await tts.isLanguageAvailable('tr-TR');
      await tts.setLanguage('tr-TR');
      await _enDogalSes();
      if (mounted) setState(() => turkceVar = var_ == true || var_ == 1);
    } catch (_) {
      if (mounted) setState(() => motorHatasi = true);
    }
  }

  // Cihazdaki Türkçe sesler arasından en doğal olanı seçer: Android'de
  // Google'ın yapay sinir ağı (ağ/yüksek kalite) sesleri, iOS'ta
  // "Gelişmiş/Premium" sesler. Bulamazsa varsayılan Türkçe ses kalır.
  Future<void> _enDogalSes() async {
    final sesler = await tts.getVoices;
    if (sesler is! List) return;
    int puan(Map v) {
      final ad = '${v['name']}'.toLowerCase();
      final kalite = '${v['quality'] ?? ''}'.toLowerCase();
      var p = 0;
      if (ad.contains('network') || '${v['network_required']}' == '1' || '${v['network_required']}' == 'true') p += 40;
      if (kalite.contains('premium')) p += 50;
      if (kalite.contains('enhanced') || kalite.contains('very_high') || kalite == '500' || kalite == '400') p += 30;
      if (kalite.contains('high') || kalite == '300') p += 10;
      if (ad.contains('local')) p -= 5;
      if (ad.contains('compact')) p -= 20;
      return p;
    }

    final tr = [
      for (final v in sesler)
        if (v is Map && '${v['locale']}'.toLowerCase().replaceAll('_', '-').startsWith('tr')) v
    ]..sort((a, b) => puan(b).compareTo(puan(a)));
    if (tr.isEmpty) return;
    await tts.setVoice({'name': '${tr.first['name']}', 'locale': '${tr.first['locale']}'});
  }

  // Doğal konuşma hızı: Android'de 0.5 normal hız; biraz yavaş okumak
  // anlatıcı gibi, daha anlaşılır duyuluyor.
  double get _motorHizi => (mod == RehberModu.cocuk ? 0.42 : 0.47) * hiz;

  // Okunacak metni konuşmaya uygun hale getirir (₺ → lira, kısaltmalar)
  String _konusma(String t) => t
      .replaceAll('₺', ' lira')
      .replaceAll(' km', ' kilometre')
      .replaceAll(' dk', ' dakika')
      .replaceAll(';', ',')
      .replaceAll('·', ',');

  Future<void> _oku({bool durdur = true}) async {
    try {
      if (durdur) await tts.stop();
      await tts.setSpeechRate(_motorHizi);
      await tts.setPitch(mod == RehberModu.cocuk ? 1.08 : 1.0);
      await tts.speak(_konusma(bolumler[bolum].metin));
    } catch (_) {
      if (mounted) {
        setState(() {
          caliyor = false;
          motorHatasi = true;
        });
      }
    }
  }

  Future<void> oynatDuraklat() async {
    if (motorHatasi) {
      mesajGoster(context, 'Bu cihazda metin okuma motoru çalışmıyor.', hata: true);
      return;
    }
    if (caliyor) {
      setState(() => caliyor = false);
      try {
        await tts.stop();
      } catch (_) {}
    } else {
      setState(() => caliyor = true);
      await _oku();
    }
  }

  void git(int yeni) {
    setState(() => bolum = yeni.clamp(0, bolumler.length - 1));
    if (caliyor) _oku();
  }

  void modSec(RehberModu m) {
    setState(() {
      mod = m;
      bolum = 0;
    });
    if (caliyor) _oku();
  }

  @override
  void dispose() {
    tts.stop().then((_) {}, onError: (_) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = widget.mekan;
    final ust = MediaQuery.paddingOf(context).top;
    final alt = MediaQuery.paddingOf(context).bottom;
    final b = bolumler;
    return Scaffold(
      backgroundColor: Renk.kum,
      body: Column(children: [
        Expanded(
          child: ListView(padding: EdgeInsets.zero, children: [
            SizedBox(
              height: 250 + ust,
              child: Stack(fit: StackFit.expand, children: [
                Gorsel(m.id),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x55000000), Color(0x00000000), Color(0xAA000000)],
                      stops: [0, .45, 1],
                    ),
                  ),
                ),
                Positioned(
                  top: ust + 8,
                  left: 16,
                  child: BeyazYuvarlakButon(Ikonlar.geri, etiket: 'Geri', onTap: () => Navigator.pop(context)),
                ),
                Positioned(
                  left: 20,
                  right: 20,
                  bottom: 18,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      const Ikon(Ikonlar.kulaklik, boyut: 15, renk: Colors.white),
                      const SizedBox(width: 6),
                      Text('SESLİ REHBER', style: Yazi.ust(renk: Colors.white)),
                    ]),
                    const SizedBox(height: 6),
                    Text(m.ad, style: Yazi.baslik(28, satir: 32, renk: Colors.white)),
                    const SizedBox(height: 2),
                    Text(m.konumYazisi, style: Yazi.metin(14, renk: Colors.white.withValues(alpha: .85))),
                  ]),
                ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
              child: Wrap(spacing: 8, runSpacing: 8, children: [
                for (final (md, ad) in [
                  (RehberModu.kisa, 'Kısa'),
                  (RehberModu.detayli, 'Detaylı'),
                  (RehberModu.cocuk, 'Çocuk modu'),
                ])
                  Cip(ad, secili: mod == md, onTap: () => modSec(md)),
              ]),
            ),
            if (motorHatasi || turkceVar == false)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Renk.kehribarYazi.withValues(alpha: .08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    motorHatasi
                        ? 'Bu cihazda metin okuma motoru bulunamadı. Metni aşağıdan okuyabilirsin.'
                        : 'Cihazında Türkçe ses paketi yüklü görünmüyor. Ayarlar › Metin okuma bölümünden '
                            'Türkçe sesi indirebilirsin; o zamana kadar metin aşağıda.',
                    style: Yazi.metin(13, satir: 19, renk: Renk.etiket),
                  ),
                ),
              ),
            const SizedBox(height: 10),
            for (var k = 0; k < b.length; k++)
              Dokun(
                onTap: () => git(k),
                etiket: '${b[k].baslik} bölümüne git',
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  margin: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: k == bolum ? Renk.yuzey : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: k == bolum ? Renk.kobalt : Renk.kumCizgi, width: k == bolum ? 1.5 : 1),
                  ),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text('${k + 1}. ${b[k].baslik}',
                          style: Yazi.metin(14, agirlik: 800, renk: k == bolum ? Renk.kobalt : Renk.gece)),
                      const Spacer(),
                      if (k == bolum && caliyor) Ikon(Ikonlar.dalga, boyut: 16, renk: Renk.kobalt),
                    ]),
                    const SizedBox(height: 6),
                    Text(b[k].metin, style: Yazi.metin(14, satir: 21, renk: Renk.govde)),
                  ]),
                ),
              ),
            const SizedBox(height: 20),
          ]),
        ),
        // Oynatıcı
        Container(
          padding: EdgeInsets.fromLTRB(20, 12, 20, 12 + alt),
          decoration: BoxDecoration(
            color: Renk.yuzey,
            border: Border(top: BorderSide(color: Renk.kumCizgi)),
          ),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(
                value: (bolum + (caliyor ? .5 : 0)) / b.length,
                minHeight: 4,
                backgroundColor: Renk.gri100,
                color: Renk.kobalt,
              ),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Dokun(
                etiket: 'Okuma hızı',
                onTap: () => setState(() {
                  hiz = hiz == 1.0 ? 1.25 : (hiz == 1.25 ? 0.75 : 1.0);
                  if (caliyor) _oku();
                }),
                child: Container(
                  width: 54,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: Renk.kumKart, borderRadius: BorderRadius.circular(10)),
                  child: Text('${hiz.toString().replaceAll('.', ',').replaceAll(',0', '')}x',
                      style: Yazi.metin(13, agirlik: 800, renk: Renk.gece)),
                ),
              ),
              const Spacer(),
              _OynaticiDugme(Ikonlar.geriSar, 'Önceki bölüm', bolum > 0 ? () => git(bolum - 1) : null),
              const SizedBox(width: 14),
              Dokun(
                etiket: caliyor ? 'Duraklat' : 'Dinle',
                onTap: oynatDuraklat,
                child: Container(
                  width: 62,
                  height: 62,
                  decoration: BoxDecoration(color: Renk.kobalt, shape: BoxShape.circle, boxShadow: Renk.butonGolgesi),
                  alignment: Alignment.center,
                  child: Ikon(caliyor ? Ikonlar.duraklat : Ikonlar.oynat, boyut: 26, renk: Colors.white),
                ),
              ),
              const SizedBox(width: 14),
              _OynaticiDugme(Ikonlar.ileri, 'Sonraki bölüm', bolum < b.length - 1 ? () => git(bolum + 1) : null),
              const Spacer(),
              SizedBox(
                width: 54,
                child: Text('${bolum + 1}/${b.length}',
                    textAlign: TextAlign.right, style: Yazi.metin(13, agirlik: 700, renk: Renk.soluk)),
              ),
            ]),
          ]),
        ),
      ]),
    );
  }
}

class _OynaticiDugme extends StatelessWidget {
  final String ikon, etiket;
  final VoidCallback? onTap;
  const _OynaticiDugme(this.ikon, this.etiket, this.onTap);

  @override
  Widget build(BuildContext context) => Dokun(
        etiket: etiket,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(child: Ikon(ikon, boyut: 24, renk: onTap == null ? Renk.kenar : Renk.gece)),
        ),
      );
}

// Mekân detayında "Sesli rehberi dinle" kartı
class RehberKarti extends StatelessWidget {
  final VoidCallback onTap;
  const RehberKarti({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => Dokun(
        onTap: onTap,
        etiket: 'Sesli rehberi dinle',
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Renk.yuzey,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Renk.kumCizgi),
          ),
          child: Row(children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(color: Renk.kobalt, shape: BoxShape.circle),
              alignment: Alignment.center,
              child: const Ikon(Ikonlar.kulaklik, boyut: 19, renk: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Sesli rehberi dinle', style: Yazi.metin(15, agirlik: 800, renk: Renk.gece)),
                const SizedBox(height: 2),
                Text('Kısa, detaylı ya da çocuk modu', style: Yazi.metin(12, renk: Renk.soluk)),
              ]),
            ),
            Ikon(Ikonlar.oynat, boyut: 18, renk: Renk.kobalt),
          ]),
        ),
      );
}
