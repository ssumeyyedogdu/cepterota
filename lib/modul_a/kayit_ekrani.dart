import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ortak/animasyon.dart';
import '../ortak/bilesenler.dart';
import '../ortak/dogrulayicilar.dart';
import '../ortak/ikonlar.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'dogrulama_ekrani.dart';
import 'gizlilik_ekrani.dart';
import 'kullanici_deposu.dart';
import 'oturum_durumu.dart';

// MODÜL A (Neşe Şeker) - Hesap oluşturma (validasyonlu form)
//
// Hesap açılınca e-postaya doğrulama bağlantısı gider; bağlantıya
// tıklanmadan hesap kullanılamaz (DogrulamaEkrani).
class KayitEkrani extends StatefulWidget {
  const KayitEkrani({super.key});

  @override
  State<KayitEkrani> createState() => _KayitEkraniState();
}

class _KayitEkraniState extends State<KayitEkrani> {
  final formKey = GlobalKey<FormState>();
  final ad = TextEditingController();
  final eposta = TextEditingController();
  final sifre = TextEditingController();
  final sifreTekrar = TextEditingController();
  bool sifreGizli = true;
  bool onay = false;
  bool onayHatasi = false;
  bool yukleniyor = false;

  @override
  void dispose() {
    for (final c in [ad, eposta, sifre, sifreTekrar]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> kayitOl() async {
    final gecerli = formKey.currentState!.validate();
    setState(() => onayHatasi = !onay);
    if (!gecerli || !onay) return;
    FocusScope.of(context).unfocus();
    setState(() => yukleniyor = true);
    try {
      await context.read<OturumDurumu>().kayitOl(ad.text, eposta.text, sifre.text);
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => DogrulamaEkrani(
            yeniKayit: true,
            bilgi: DogrulamaGerekli(
                ad: ad.text.trim(), eposta: eposta.text.trim().toLowerCase(), sifre: sifre.text, gonderildi: true),
          ),
        ),
      );
    } on HesapHatasi catch (h) {
      if (mounted) mesajGoster(context, h.mesaj, hata: true);
    } finally {
      if (mounted) setState(() => yukleniyor = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ust = MediaQuery.paddingOf(context).top;
    final alt = MediaQuery.paddingOf(context).bottom;
    final adimlar = <Widget>[
      Text('Hesap oluştur', style: Yazi.baslik(32, satir: 36, aralik: -0.9, renk: Renk.gece)),
      const SizedBox(height: 8),
      Text('Rotaların, favorilerin ve yorumların hesabınla korunur. E-postanı doğruladıktan sonra hesabın açılır.',
          style: Yazi.metin(15, satir: 22, renk: Renk.govde)),
      const SizedBox(height: 24),
      TasarimAlani(
        etiket: 'Ad Soyad',
        controller: ad,
        solIkon: Ikonlar.kisi,
        eylem: TextInputAction.next,
        otomatikDoldurma: const [AutofillHints.name],
        dogrula: Dogrulayicilar.ad,
      ),
      const SizedBox(height: 16),
      TasarimAlani(
        etiket: 'E-posta',
        controller: eposta,
        solIkon: Ikonlar.eposta,
        klavye: TextInputType.emailAddress,
        eylem: TextInputAction.next,
        otomatikDoldurma: const [AutofillHints.email],
        dogrula: Dogrulayicilar.eposta,
      ),
      const SizedBox(height: 16),
      TasarimAlani(
        etiket: 'Şifre',
        controller: sifre,
        solIkon: Ikonlar.kilit,
        gizli: sifreGizli,
        eylem: TextInputAction.next,
        otomatikDoldurma: const [AutofillHints.newPassword],
        onDegis: (_) => setState(() {}),
        dogrula: (v) => Dogrulayicilar.yeniSifre(v, eposta: eposta.text),
        sag: Dokun(
          etiket: sifreGizli ? 'Şifreyi göster' : 'Şifreyi gizle',
          onTap: () => setState(() => sifreGizli = !sifreGizli),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(color: Renk.acikMavi, borderRadius: BorderRadius.circular(12)),
            alignment: Alignment.center,
            child: Ikon(sifreGizli ? Ikonlar.goz : Ikonlar.gozKapali, boyut: 20, renk: Renk.kobaltKoyu),
          ),
        ),
      ),
      const SizedBox(height: 10),
      SifreGucu(sifre: sifre.text),
      const SizedBox(height: 16),
      TasarimAlani(
        etiket: 'Şifre (tekrar)',
        controller: sifreTekrar,
        solIkon: Ikonlar.kilit,
        gizli: sifreGizli,
        onGonder: (_) => kayitOl(),
        dogrula: (v) => Dogrulayicilar.sifreTekrari(v, sifre.text),
      ),
      const SizedBox(height: 18),
      Dokun(
        onTap: () => setState(() {
          onay = !onay;
          onayHatasi = false;
        }),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: 22,
            height: 22,
            margin: const EdgeInsets.only(top: 1),
            decoration: BoxDecoration(
              color: onay ? Renk.koyuDolgu : Renk.yuzey,
              borderRadius: BorderRadius.circular(7),
              border: onay ? null : Border.all(color: onayHatasi ? Renk.hata : Renk.kenar, width: 1.4),
            ),
            alignment: Alignment.center,
            child: onay ? const Ikon(Ikonlar.tik, boyut: 14, kalinlik: 3, renk: Colors.white) : null,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                WidgetSpan(
                  child: GestureDetector(
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GizlilikEkrani())),
                    child: Text('Gizlilik politikasını',
                        style: Yazi.metin(14, agirlik: 700, renk: Renk.kobalt)),
                  ),
                ),
                const TextSpan(text: ' okudum, kabul ediyorum.'),
              ]),
              style: Yazi.metin(14, satir: 20, renk: Renk.govde),
            ),
          ),
        ]),
      ),
      if (onayHatasi)
        Padding(
          padding: const EdgeInsets.only(left: 32, top: 6),
          child: Text('Devam etmek için onay gerekli', style: Yazi.metin(12.5, renk: Renk.hata)),
        ),
      const SizedBox(height: 24),
      AnaButon('Hesabı oluştur', sagIkon: Ikonlar.sagOk, yukleniyor: yukleniyor, onTap: kayitOl),
      const SizedBox(height: 16),
      Center(
        child: Dokun(
          onTap: () => Navigator.pop(context),
          child: Text.rich(
            TextSpan(children: [
              const TextSpan(text: 'Zaten hesabın var mı? '),
              TextSpan(text: 'Giriş Yap', style: Yazi.metin(14, agirlik: 700, renk: Renk.kobalt)),
            ]),
            style: Yazi.metin(14, renk: Renk.govde),
          ),
        ),
      ),
    ];
    return Scaffold(
      backgroundColor: Renk.kum,
      body: ortalanmis(
        maxGenislik: 520,
        child: Form(
          key: formKey,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          child: AutofillGroup(
            child: ListView(
              padding: EdgeInsets.fromLTRB(24, ust + 8, 24, alt + 24),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: BeyazYuvarlakButon(Ikonlar.geri, etiket: 'Geri', onTap: () => Navigator.maybePop(context)),
                ),
                const SizedBox(height: 18),
                for (final (i, w) in adimlar.indexed)
                  w is SizedBox ? w : Belir(sira: i ~/ 2, aralik: const Duration(milliseconds: 45), kayma: 22, child: w),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Şifre gücü çubuğu (4 parça, renk ve yazıyla)
class SifreGucu extends StatelessWidget {
  final String sifre;
  const SifreGucu({super.key, required this.sifre});

  @override
  Widget build(BuildContext context) {
    final p = Dogrulayicilar.sifrePuani(sifre);
    final (yazi, renk) = switch (p) {
      0 => ('En az 8 karakter; harf ve rakam içermeli', Renk.soluk),
      1 => ('Zayıf', Renk.hata),
      2 => ('Orta', Renk.kehribarYazi),
      3 => ('İyi', Renk.turkuazYazi),
      _ => ('Güçlü', Renk.turkuazYazi),
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        for (var i = 0; i < 4; i++) ...[
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              height: 5,
              decoration: BoxDecoration(
                color: i < p ? renk : Renk.kumCizgi,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          if (i < 3) const SizedBox(width: 6),
        ],
      ]),
      const SizedBox(height: 6),
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 200),
        child: Text(yazi, key: ValueKey(yazi), style: Yazi.metin(12.5, agirlik: 600, renk: renk)),
      ),
    ]);
  }
}
