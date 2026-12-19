import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:provider/provider.dart';

import '../ortak/bilesenler.dart';
import '../ortak/dogrulayicilar.dart';
import '../ortak/ikonlar.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'bulut_hesap.dart';
import 'dogrulama_ekrani.dart';
import 'gizlilik_ekrani.dart';
import 'kayit_ekrani.dart';
import 'kullanici_deposu.dart';
import 'oturum_durumu.dart';

// MODÜL A (Neşe Şeker) - Açılış ve giriş ekranları
// Tasarım dosyasındaki "01 Giriş" ve "02 Kullanıcı Girişi" ekranları.

// 01 - Açılış: tam ekran İstanbul fotoğrafı, örnek rota çizimi, iki buton
class GirisEkrani extends StatelessWidget {
  const GirisEkrani({super.key});

  @override
  Widget build(BuildContext context) {
    final ust = MediaQuery.paddingOf(context).top;
    final alt = MediaQuery.paddingOf(context).bottom;
    final yukseklik = MediaQuery.sizeOf(context).height;
    return Scaffold(
      backgroundColor: Renk.koyuDolgu,
      body: Stack(children: [
        const Positioned.fill(child: Gorsel('giris_kapak')),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x8C0B1B3F), Color(0x000B1B3F), Color(0x000B1B3F), Color(0xC70B1B3F), Renk.gece],
                stops: [0, 0.22, 0.42, 0.66, 0.88],
              ),
            ),
          ),
        ),
        // Logo ve dil
        Positioned(
          top: ust + 22,
          left: 24,
          right: 24,
          child: Row(children: [
            const Logo(boyut: 38),
            const SizedBox(width: 10),
            const LogoYazisi(boyut: 24, renk: Colors.white),
            const Spacer(),
            Cam(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(99),
                  border: Border.all(color: Colors.white.withValues(alpha: 0.35)),
                ),
                child: Text('TR', style: Yazi.metin(12, agirlik: 700, renk: Colors.white)),
              ),
            ),
          ]),
        ),
        // Örnek rota: Eminönü → Galata
        if (yukseklik > 700)
          Positioned(top: ust + 246, left: 34, right: 34, child: const _OrnekRota()),
        // Alt blok
        Positioned(
          left: 24,
          right: 24,
          bottom: (alt > 0 ? alt : 24) + 10,
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              _nokta(22, Colors.white),
              const SizedBox(width: 6),
              _nokta(6, Colors.white.withValues(alpha: 0.4)),
              const SizedBox(width: 6),
              _nokta(6, Colors.white.withValues(alpha: 0.4)),
            ]),
            const SizedBox(height: 22),
            SayfaBasligi('Yeni yerler,\n',
                italik: 'yeni hikâyeler.',
                boyut: 44,
                satir: 46,
                aralik: -1.4,
                renk: Colors.white,
                italikRenk: Renk.mavi100),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 300),
              child: Text('Hayalindeki geziyi keşfet, planla ve yola çık.',
                  style: Yazi.metin(16, satir: 24, renk: Colors.white.withValues(alpha: 0.8))),
            )),
            const SizedBox(height: 26),
            Dokun(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KullaniciGirisiEkrani())),
              child: Container(
                height: 56,
                decoration: BoxDecoration(
                  color: Renk.kobalt,
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: const [
                    BoxShadow(color: Color(0xCC2F63F5), offset: Offset(0, 14), blurRadius: 30, spreadRadius: -12)
                  ],
                ),
                alignment: Alignment.center,
                child: Text('Giriş Yap', style: Yazi.metin(16, agirlik: 700, renk: Colors.white)),
              ),
            ),
            const SizedBox(height: 12),
            Dokun(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KayitEkrani())),
              child: Cam(
                yaricap: 18,
                bulaniklik: 18,
                child: Container(
                  height: 56,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: Colors.white.withValues(alpha: 0.4)),
                  ),
                  alignment: Alignment.center,
                  child: Text('Hesap Oluştur', style: Yazi.metin(16, agirlik: 700, renk: Colors.white)),
                ),
              ),
            ),
            const SizedBox(height: 22),
            Dokun(
              onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const GizlilikEkrani())),
              child: Text.rich(
                TextSpan(children: [
                  const TextSpan(text: 'Devam ederek '),
                  TextSpan(text: 'Kullanım Koşulları', style: _alti),
                  const TextSpan(text: ' ve '),
                  TextSpan(text: 'Gizlilik Politikası', style: _alti),
                  const TextSpan(text: "'nı kabul edersin."),
                ]),
                textAlign: TextAlign.center,
                style: Yazi.metin(12, satir: 17, renk: Colors.white.withValues(alpha: 0.6)),
              ),
            ),
          ]),
        ),
      ]),
    );
  }

  static const _alti = TextStyle(decoration: TextDecoration.underline, decorationColor: Color(0x99FFFFFF));

  static Widget _nokta(double genislik, Color renk) =>
      Container(width: genislik, height: 6, decoration: BoxDecoration(color: renk, borderRadius: BorderRadius.circular(99)));
}

// "cepteRota" yazısı: Fraunces 600 + italik 400
class LogoYazisi extends StatelessWidget {
  final double boyut;
  final Color? renk;
  const LogoYazisi({super.key, this.boyut = 24, this.renk});

  @override
  Widget build(BuildContext context) => Text.rich(TextSpan(children: [
        TextSpan(text: 'cepte', style: Yazi.baslik(boyut, aralik: -0.4, renk: (renk ?? Renk.gece))),
        TextSpan(text: 'Rota', style: Yazi.baslik(boyut, italik: true, aralik: -0.4, renk: (renk ?? Renk.gece))),
      ]));
}

// Açılış ekranındaki noktalı örnek rota (tasarımdaki SVG çizimi)
class _OrnekRota extends StatelessWidget {
  const _OrnekRota();

  static const _yol = '<svg xmlns="http://www.w3.org/2000/svg" width="325" height="130" viewBox="0 0 325 130">'
      '<path d="M14 108 C 70 104, 92 58, 160 62 S 268 40, 306 16" fill="none" stroke="#fff" stroke-width="2" '
      'stroke-linecap="round" stroke-dasharray="0.1 7" opacity="0.9"/></svg>';

  Widget _etiket(String yazi) => Cam(
        bulaniklik: 12,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(color: Renk.koyuDolgu.withValues(alpha: 0.55), borderRadius: BorderRadius.circular(99)),
          child: Text(yazi, style: Yazi.metin(11, agirlik: 700, renk: Colors.white)),
        ),
      );

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 130,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(left: 0, top: 0, child: SvgPicture.string(_yol, width: 325, height: 130)),
          Positioned(
            left: 6,
            top: 100,
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                  color: Renk.turkuaz, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 3)),
            ),
          ),
          Positioned(
            left: 152,
            top: 54,
            child: Container(
              width: 16,
              height: 16,
              decoration: BoxDecoration(
                  color: Colors.white, shape: BoxShape.circle, border: Border.all(color: Renk.kobalt, width: 4)),
            ),
          ),
          const Positioned(
              left: 296, top: 0, child: Ikon(Ikonlar.pinDolu, boyut: 26, renk: Colors.white, dolu: true)),
          Positioned(left: 0, top: 72, child: _etiket('Eminönü')),
          Positioned(left: 118, top: 22, child: _etiket('Galata')),
          Positioned(
            right: 30,
            top: 34,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.94), borderRadius: BorderRadius.circular(12)),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Ikon(Ikonlar.rota, boyut: 13, renk: Renk.gece),
                const SizedBox(width: 5),
                Text('3 durak · 4,2 km', style: Yazi.metin(11, agirlik: 700, renk: Renk.gece)),
              ]),
            ),
          ),
        ]),
      );
}

// 02 - Kullanıcı girişi: üstte Galata fotoğrafı, altta kum renkli form
class KullaniciGirisiEkrani extends StatefulWidget {
  const KullaniciGirisiEkrani({super.key});

  @override
  State<KullaniciGirisiEkrani> createState() => _KullaniciGirisiEkraniState();
}

class _KullaniciGirisiEkraniState extends State<KullaniciGirisiEkrani> {
  final formKey = GlobalKey<FormState>();
  final eposta = TextEditingController();
  final sifre = TextEditingController();
  bool sifreGizli = true;
  bool hatirla = true;
  bool yukleniyor = false;

  @override
  void dispose() {
    eposta.dispose();
    sifre.dispose();
    super.dispose();
  }

  Future<void> girisYap() async {
    if (!formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => yukleniyor = true);
    try {
      await context.read<OturumDurumu>().girisYap(eposta.text, sifre.text, hatirla: hatirla);
      if (mounted) Navigator.popUntil(context, (r) => r.isFirst);
    } on DogrulamaGerekli catch (d) {
      if (mounted) Navigator.push(context, MaterialPageRoute(builder: (_) => DogrulamaEkrani(bilgi: d)));
    } on HesapHatasi catch (h) {
      if (mounted) mesajGoster(context, h.mesaj, hata: true);
    } finally {
      if (mounted) setState(() => yukleniyor = false);
    }
  }

  // Hoca ve test edenler için: tasarımdaki örnek hesapla tek dokunuşla giriş
  void ornekHesap() {
    eposta.text = demoEposta;
    sifre.text = demoSifre;
    setState(() {});
    girisYap();
  }

  // Şifre sıfırlama bağlantısı e-postaya gider (hesabın olup olmadığı söylenmez)
  Future<void> sifremiUnuttum() async {
    if (!BulutHesap.hazir) {
      mesajGoster(context, 'Şifre sıfırlama bu sürümde kullanılamıyor; hesapsız devam edebilirsin.', hata: true);
      return;
    }
    final e = eposta.text.trim();
    if (Dogrulayicilar.eposta(e) != null) {
      mesajGoster(context, 'Önce e-posta adresini yaz, sıfırlama bağlantısını oraya gönderelim.', hata: true);
      return;
    }
    try {
      await BulutHesap.sifreSifirla(e.toLowerCase());
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('E-postanı kontrol et'),
          content: Text('$e bir hesaba bağlıysa şifre sıfırlama bağlantısı gönderildi. '
              'Yeni şifreni belirledikten sonra buradan giriş yapabilirsin.'),
          actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Tamam'))],
        ),
      );
    } on HesapHatasi catch (h) {
      if (mounted) mesajGoster(context, h.mesaj, hata: true);
    }
  }

  void sosyalGiris(String ad) =>
      mesajGoster(context, '$ad ile giriş bu sürümde yok; e-posta ve şifrenle giriş yapabilirsin.');

  @override
  Widget build(BuildContext context) {
    final ust = MediaQuery.paddingOf(context).top;
    final alt = MediaQuery.paddingOf(context).bottom;
    final epostaGecerli = Dogrulayicilar.eposta(eposta.text) == null;
    return Scaffold(
      backgroundColor: Renk.kum,
      body: SingleChildScrollView(
        child: Stack(children: [
          // Üst fotoğraf (290px)
          SizedBox(
            height: 290,
            width: double.infinity,
            child: Stack(fit: StackFit.expand, children: [
              Image.asset('assets/gorseller/giris_galata.jpg', fit: BoxFit.cover, alignment: const Alignment(0, -0.3)),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0x730B1B3F), Color(0x0D0B1B3F), Color(0x590B1B3F)],
                    stops: [0, 0.45, 1],
                  ),
                ),
              ),
            ]),
          ),
          Positioned(
            top: ust + 8,
            left: 20,
            child: CamButon(Ikonlar.geri, etiket: 'Geri', onTap: () => Navigator.maybePop(context)),
          ),
          Positioned(
            top: ust + 18,
            right: 20,
            child: Cam(
              child: Container(
                padding: const EdgeInsets.fromLTRB(8, 6, 12, 6),
                color: Renk.koyuDolgu.withValues(alpha: 0.5),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Ikon(Ikonlar.pinDolu, boyut: 14, renk: Colors.white, dolu: true),
                  const SizedBox(width: 6),
                  Text('Galata, Beyoğlu', style: Yazi.metin(12, agirlik: 600, renk: Colors.white)),
                ]),
              ),
            ),
          ),
          // Form yaprağı
          Container(
            margin: const EdgeInsets.only(top: 252),
            constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).height - 252),
            decoration: BoxDecoration(
              color: Renk.kum,
              borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
            ),
            padding: EdgeInsets.fromLTRB(24, 30, 24, alt + 20),
            child: Stack(clipBehavior: Clip.none, children: [
              Positioned(
                right: -6,
                top: -8,
                child: Opacity(
                  opacity: 0.55,
                  child: SvgPicture.string(
                    '<svg xmlns="http://www.w3.org/2000/svg" width="120" height="60" viewBox="0 0 120 60">'
                    '<path d="M4 50c18-2 24-26 46-24s30-14 42-20" fill="none" stroke="#C9B79A" stroke-width="1.6" '
                    'stroke-linecap="round" stroke-dasharray="0.1 5"/><circle cx="4" cy="50" r="3.5" fill="#C9B79A"/>'
                    '<path d="M104 2a7 7 0 0 0-7 7c0 5.2 7 10.8 7 10.8s7-5.6 7-10.8a7 7 0 0 0-7-7Z" fill="#C9B79A"/></svg>',
                    width: 120,
                    height: 60,
                  ),
                ),
              ),
              Form(
                key: formKey,
                child: AutofillGroup(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Text('Tekrar hoş geldin!', style: Yazi.baslik(32, satir: 36, aralik: -0.9, renk: Renk.gece)),
                    const SizedBox(height: 8),
                    Text('Kayıtlı gezilerin ve favorilerin seni bekliyor.',
                        style: Yazi.metin(15, satir: 22, renk: Renk.govde)),
                    const SizedBox(height: 22),
                    TasarimAlani(
                      etiket: 'E-posta',
                      controller: eposta,
                      solIkon: Ikonlar.eposta,
                      klavye: TextInputType.emailAddress,
                      eylem: TextInputAction.next,
                      otomatikDoldurma: const [AutofillHints.email],
                      dogrula: Dogrulayicilar.eposta,
                      onDegis: (_) => setState(() {}),
                      sag: epostaGecerli
                          ? Container(
                              width: 22,
                              height: 22,
                              decoration: BoxDecoration(color: Renk.nane, shape: BoxShape.circle),
                              alignment: Alignment.center,
                              child: Ikon(Ikonlar.tik, boyut: 13, kalinlik: 3, renk: Renk.turkuaz),
                            )
                          : null,
                    ),
                    const SizedBox(height: 16),
                    TasarimAlani(
                      etiket: 'Şifre',
                      controller: sifre,
                      solIkon: Ikonlar.kilit,
                      gizli: sifreGizli,
                      yaziBoyutu: sifreGizli ? 18 : 16,
                      otomatikDoldurma: const [AutofillHints.password],
                      onGonder: (_) => girisYap(),
                      dogrula: Dogrulayicilar.girisSifresi,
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
                    const SizedBox(height: 16),
                    Row(children: [
                      Dokun(
                        onTap: () => setState(() => hatirla = !hatirla),
                        child: Row(children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 150),
                            width: 20,
                            height: 20,
                            decoration: BoxDecoration(
                              color: hatirla ? Renk.koyuDolgu : Renk.yuzey,
                              borderRadius: BorderRadius.circular(6),
                              border: hatirla ? null : Border.all(color: Renk.kenar, width: 1.4),
                            ),
                            alignment: Alignment.center,
                            child: hatirla ? const Ikon(Ikonlar.tik, boyut: 13, kalinlik: 3, renk: Colors.white) : null,
                          ),
                          const SizedBox(width: 8),
                          Text('Beni hatırla', style: Yazi.metin(14, renk: Renk.govde)),
                        ]),
                      ),
                      const Spacer(),
                      Dokun(
                        onTap: sifremiUnuttum,
                        child: Text('Şifremi Unuttum', style: Yazi.metin(14, agirlik: 700, renk: Renk.kobalt)),
                      ),
                    ]),
                    const SizedBox(height: 22),
                    AnaButon('Giriş Yap', sagIkon: Ikonlar.sagOk, yukleniyor: yukleniyor, onTap: girisYap),
                    const SizedBox(height: 22),
                    Row(children: [
                      Expanded(child: Divider(color: Renk.kumCizgi)),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        child: Text('veya', style: Yazi.metin(13, agirlik: 500, renk: Renk.soluk)),
                      ),
                      Expanded(child: Divider(color: Renk.kumCizgi)),
                    ]),
                    const SizedBox(height: 18),
                    IkincilButon('Örnek hesapla dene', solIkon: Ikonlar.kisi, onTap: yukleniyor ? null : ornekHesap),
                    const SizedBox(height: 22),
                    Center(
                      child: Dokun(
                        onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const KayitEkrani())),
                        child: Text.rich(
                          TextSpan(children: [
                            const TextSpan(text: 'Hesabın yok mu? '),
                            TextSpan(text: 'Kayıt Ol', style: Yazi.metin(14, agirlik: 700, renk: Renk.kobalt)),
                          ]),
                          style: Yazi.metin(14, renk: Renk.govde),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

