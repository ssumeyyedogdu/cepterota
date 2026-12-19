import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'bulut_hesap.dart';
import 'kullanici_deposu.dart';
import 'oturum_durumu.dart';

// MODÜL A - E-posta doğrulama ekranı
//
// Kayıttan sonra (ya da doğrulanmamış hesapla girişte) açılır. Ekran
// açıkken birkaç saniyede bir Firebase'e sorulur; kullanıcı e-postadaki
// bağlantıya tıklayınca kendiliğinden giriş yapılır. "Tekrar gönder" 60 sn'de
// bir kullanılabilir. Vazgeçilirse doğrulanmamış hesap silinir.
class DogrulamaEkrani extends StatefulWidget {
  final DogrulamaGerekli bilgi;
  final bool yeniKayit;
  const DogrulamaEkrani({super.key, required this.bilgi, this.yeniKayit = false});

  @override
  State<DogrulamaEkrani> createState() => _DogrulamaEkraniState();
}

class _DogrulamaEkraniState extends State<DogrulamaEkrani> with TickerProviderStateMixin {
  late bool gonderildi = widget.bilgi.gonderildi;
  bool kontrolEdiliyor = false;
  bool gonderiliyor = false;
  int bekleme = 0; // tekrar gönderme için kalan saniye
  Timer? _sayac, _yoklama;
  late final AnimationController _zarf =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();
  late final AnimationController _dalga =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 2200))..repeat();

  @override
  void initState() {
    super.initState();
    if (gonderildi) _basla();
  }

  void _basla() {
    _bekle();
    _yoklama?.cancel();
    _yoklama = Timer.periodic(const Duration(seconds: 4), (_) => _kontrol(sessiz: true));
  }

  void _bekle() {
    setState(() => bekleme = 60);
    _sayac?.cancel();
    _sayac = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      setState(() => bekleme--);
      if (bekleme <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _sayac?.cancel();
    _yoklama?.cancel();
    _zarf.dispose();
    _dalga.dispose();
    super.dispose();
  }

  Future<void> _gonder() async {
    setState(() => gonderiliyor = true);
    try {
      final b = widget.bilgi;
      if (gonderildi) {
        await BulutHesap.tekrarGonder();
      } else {
        final zatenDogrulandi = await BulutHesap.girisYaDaAc(b.ad, b.eposta, b.sifre);
        if (zatenDogrulandi) {
          await _tamam();
          return;
        }
      }
      if (!mounted) return;
      setState(() => gonderildi = true);
      _basla();
      _zarf.forward(from: 0);
      mesajGoster(context, 'Doğrulama bağlantısı gönderildi');
    } on HesapHatasi catch (h) {
      if (mounted) mesajGoster(context, h.mesaj, hata: true);
    } finally {
      if (mounted) setState(() => gonderiliyor = false);
    }
  }

  Future<void> _kontrol({bool sessiz = false}) async {
    if (kontrolEdiliyor || !gonderildi) return;
    if (!sessiz) setState(() => kontrolEdiliyor = true);
    final tamam = await BulutHesap.dogrulandiMi();
    if (!mounted) return;
    if (tamam) return _tamam();
    if (!sessiz) {
      setState(() => kontrolEdiliyor = false);
      mesajGoster(context, 'Henüz doğrulanmadı. E-postadaki bağlantıya tıkladıktan sonra tekrar dene.', hata: true);
    }
  }

  Future<void> _tamam() async {
    _yoklama?.cancel();
    final oturum = context.read<OturumDurumu>();
    await oturum.dogrulamaTamamlandi(widget.bilgi.eposta);
    if (!mounted) return;
    Navigator.popUntil(context, (r) => r.isFirst);
    mesajGoster(context, 'E-postan doğrulandı. Hoş geldin, ${oturum.kullanici?.ad.split(' ').first ?? ''}.');
  }

  Future<void> _vazgec() async {
    if (widget.yeniKayit) {
      await BulutHesap.dogrulanmamisiSil();
      await KullaniciDeposu.dogrulanmamisiSil(widget.bilgi.eposta);
    } else {
      await BulutHesap.cikis();
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final ust = MediaQuery.paddingOf(context).top;
    final alt = MediaQuery.paddingOf(context).bottom;
    final e = widget.bilgi.eposta;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (bitti, _) {
        if (!bitti) _vazgec();
      },
      child: Scaffold(
        backgroundColor: Renk.kum,
        body: Padding(
          padding: EdgeInsets.fromLTRB(24, ust + 8, 24, alt + 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Align(
              alignment: Alignment.centerLeft,
              child: BeyazYuvarlakButon(Ikonlar.geri, etiket: 'Vazgeç', onTap: _vazgec),
            ),
            const Spacer(),
            Center(child: _Zarf(giris: _zarf, dalga: _dalga, gonderildi: gonderildi)),
            const SizedBox(height: 34),
            Text(gonderildi ? 'E-postanı kontrol et' : 'E-postanı doğrula',
                textAlign: TextAlign.center, style: Yazi.baslik(30, satir: 34, aralik: -0.8, renk: Renk.gece)),
            const SizedBox(height: 12),
            Text.rich(
              TextSpan(children: [
                TextSpan(text: gonderildi ? 'Doğrulama bağlantısını ' : 'Bu hesabı kullanmak için '),
                TextSpan(text: e, style: Yazi.metin(15, agirlik: 800, renk: Renk.gece)),
                TextSpan(
                    text: gonderildi
                        ? ' adresine gönderdik. Bağlantıya tıkladığında burası kendiliğinden açılır.'
                        : ' adresinin sana ait olduğunu doğrulaman gerekiyor. Bu adrese bir doğrulama bağlantısı göndereceğiz.'),
              ]),
              textAlign: TextAlign.center,
              style: Yazi.metin(15, satir: 22, renk: Renk.govde),
            ),
            if (gonderildi) ...[
              const SizedBox(height: 18),
              Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                SizedBox.square(
                  dimension: 14,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Renk.turkuaz),
                ),
                const SizedBox(width: 10),
                Text('Doğrulama bekleniyor', style: Yazi.metin(13.5, agirlik: 600, renk: Renk.turkuazYazi)),
              ]),
              const SizedBox(height: 8),
              Text('Gelen kutunda yoksa Spam / Gereksiz klasörüne bak.',
                  textAlign: TextAlign.center, style: Yazi.metin(12.5, renk: Renk.soluk)),
            ],
            const Spacer(flex: 2),
            if (gonderildi) ...[
              AnaButon('Doğruladım, devam et',
                  sagIkon: Ikonlar.sagOk, yukleniyor: kontrolEdiliyor, onTap: () => _kontrol()),
              const SizedBox(height: 12),
              IkincilButon(
                bekleme > 0 ? 'Tekrar gönder (${bekleme}sn)' : 'Bağlantıyı tekrar gönder',
                solIkon: Ikonlar.yenile,
                onTap: bekleme > 0 || gonderiliyor ? null : _gonder,
              ),
            ] else
              AnaButon('Doğrulama bağlantısı gönder', sagIkon: Ikonlar.gonder, yukleniyor: gonderiliyor, onTap: _gonder),
            const SizedBox(height: 10),
            Center(
              child: Dokun(
                onTap: _vazgec,
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: Text(widget.yeniKayit ? 'Farklı bir e-posta kullan' : 'Vazgeç',
                      style: Yazi.metin(14, agirlik: 700, renk: Renk.soluk)),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

// Uçarak gelen zarf + çevresinde yayılan dalgalar
class _Zarf extends StatelessWidget {
  final Animation<double> giris, dalga;
  final bool gonderildi;
  const _Zarf({required this.giris, required this.dalga, required this.gonderildi});

  @override
  Widget build(BuildContext context) => SizedBox.square(
        dimension: 190,
        child: AnimatedBuilder(
          animation: Listenable.merge([giris, dalga]),
          builder: (_, __) {
            final g = Curves.easeOutBack.transform(giris.value.clamp(0, 1));
            final yuzme = math.sin(dalga.value * 2 * math.pi) * 5;
            return Stack(alignment: Alignment.center, children: [
              for (var i = 0; i < 3; i++)
                Builder(builder: (_) {
                  final v = (dalga.value + i / 3) % 1;
                  return Container(
                    width: 96 + 94 * v,
                    height: 96 + 94 * v,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(color: Renk.kobalt.withValues(alpha: (1 - v) * .28 * g), width: 1.5),
                    ),
                  );
                }),
              Transform.translate(
                offset: Offset(0, (1 - g) * 60 + yuzme),
                child: Transform.rotate(
                  angle: (1 - g) * -0.4,
                  child: Container(
                    width: 104,
                    height: 104,
                    decoration: BoxDecoration(
                      color: Renk.kobalt,
                      borderRadius: BorderRadius.circular(32),
                      boxShadow: [
                        BoxShadow(
                            color: Renk.kobalt.withValues(alpha: .35), blurRadius: 30, offset: const Offset(0, 14)),
                      ],
                    ),
                    alignment: Alignment.center,
                    child: Ikon(Ikonlar.eposta, boyut: 46, renk: Colors.white, kalinlik: 1.7),
                  ),
                ),
              ),
              if (gonderildi)
                Positioned(
                  right: 38,
                  top: 40,
                  child: Transform.scale(
                    scale: Curves.elasticOut.transform(((giris.value - .45) / .55).clamp(0, 1)),
                    child: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: Renk.turkuaz,
                        shape: BoxShape.circle,
                        border: Border.all(color: Renk.kum, width: 3),
                      ),
                      alignment: Alignment.center,
                      child: const Ikon(Ikonlar.tik, boyut: 17, kalinlik: 3, renk: Colors.white),
                    ),
                  ),
                ),
            ]);
          },
        ),
      );
}
