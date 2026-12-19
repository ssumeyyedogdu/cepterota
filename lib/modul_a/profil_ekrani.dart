import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../modul_b/gezi_durumu.dart';
import '../modul_c/favori_durumu.dart';
import '../ortak/bilesenler.dart';
import '../ortak/dogrulayicilar.dart';
import '../ortak/ana_iskelet.dart';
import '../ortak/ikonlar.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import '../modul_c/favoriler_ekrani.dart';
import 'bulut_hesap.dart';
import 'gizlilik_ekrani.dart';
import 'kayit_ekrani.dart';
import 'kullanici_deposu.dart';
import 'oturum_durumu.dart';

// MODÜL A (Neşe Şeker) - Profil ve ayarlar
class ProfilEkrani extends StatelessWidget {
  const ProfilEkrani({super.key});

  Future<void> hesabiSil(BuildContext context) async {
    final onay = await onayIste(
      context,
      'Hesabı sil',
      'Hesabın ve ona ait bütün rotalar, kaydedilen yerler ve yorumlar kalıcı olarak silinecek. Bu geri alınamaz.',
      evet: 'Hesabı sil',
    );
    if (onay && context.mounted) await context.read<OturumDurumu>().hesabiSil();
  }

  @override
  Widget build(BuildContext context) {
    final oturum = context.watch<OturumDurumu>();
    final k = oturum.kullanici;
    if (k == null) return const SizedBox();
    final rota = context.watch<GeziDurumu>().geziler.length;
    final kayit = context.watch<FavoriDurumu>().sayi;
    void git(Widget s) => Navigator.push(context, MaterialPageRoute(builder: (_) => s));
    final basHarf = k.ad.trim().isEmpty ? '?' : k.ad.trim().characters.first.toUpperCase();

    return ColoredBox(
      color: Renk.kum,
      child: SafeArea(
        bottom: false,
        child: ortalanmis(
          child: ListView(
            padding: EdgeInsets.fromLTRB(20, 16, 20, 120 + MediaQuery.paddingOf(context).bottom),
            children: [
              Text('Profil', style: Yazi.baslik(30, renk: Renk.gece)),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: kartSusu(yaricap: 20),
                child: Row(children: [
                  Container(
                    width: 58,
                    height: 58,
                    decoration: BoxDecoration(color: Renk.koyuDolgu, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: Text(basHarf, style: Yazi.metin(24, agirlik: 800, renk: Colors.white)),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(k.ad, style: Yazi.metin(19, agirlik: 800, renk: Renk.gece)),
                      const SizedBox(height: 2),
                      Text(k.misafirMi ? 'Hesapsız kullanım' : k.eposta,
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(13, renk: Renk.soluk)),
                    ]),
                  ),
                ]),
              ),
              const SizedBox(height: 12),
              Row(children: [
                _Sayac(
                    deger: '$rota',
                    etiket: 'Gezi',
                    ikon: Ikonlar.bavul,
                    onTap: () => AnaIskelet.sekmeyeGec(context, AnaIskelet.gezilerim)),
                const SizedBox(width: 12),
                _Sayac(
                    deger: '$kayit',
                    etiket: 'Kaydedilen yer',
                    ikon: Ikonlar.kalp,
                    onTap: () => git(const FavorilerEkrani())),
              ]),
              if (k.misafirMi) ...[
                const SizedBox(height: 16),
                Text('Rotaların bu cihazda duruyor. Hesap açarsan şifreyle korunur ve yorum yazabilirsin.',
                    style: Yazi.metin(14, satir: 21, renk: Renk.govde)),
                const SizedBox(height: 12),
                AnaButon('Hesap oluştur', yukseklik: 52, onTap: () => git(const KayitEkrani())),
              ],
              _Grup('Gezilerim', [
                _Satir('Favorilerim', () => git(const FavorilerEkrani()), ikon: Ikonlar.kalp),
              ]),
              _Grup('Görünüm', [
                _Satir(
                  'Koyu mod',
                  () => oturum.koyuModuDegistir(!oturum.koyuMod),
                  ikon: oturum.koyuMod ? Ikonlar.ay : Ikonlar.gunes,
                  sagWidget: Switch(value: oturum.koyuMod, onChanged: oturum.koyuModuDegistir),
                ),
              ]),
              if (!k.misafirMi)
                _Grup('Hesap', [
                  _Satir(
                      'Şifre değiştir', () => showDialog<void>(context: context, builder: (_) => _SifreDegistir(k.id)),
                      ikon: Ikonlar.kilit),
                ]),
              _Grup('Hakkında', [
                _Satir('Gizlilik politikası', () => git(const GizlilikEkrani()), ikon: Ikonlar.kalkan),
              ]),
              const SizedBox(height: 24),
              IkincilButon(k.misafirMi ? 'Oturumu kapat' : 'Çıkış yap',
                  solIkon: Ikonlar.cikis, yukseklik: 52, onTap: () => context.read<OturumDurumu>().cikisYap()),
              if (!k.misafirMi) ...[
                const SizedBox(height: 8),
                Center(
                  child: TextButton(
                    style: TextButton.styleFrom(foregroundColor: Renk.hata),
                    onPressed: () => hesabiSil(context),
                    child: const Text('Hesabımı ve verilerimi sil'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Sayac extends StatelessWidget {
  final String deger, etiket, ikon;
  final VoidCallback onTap;
  const _Sayac({required this.deger, required this.etiket, required this.ikon, required this.onTap});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Dokun(
          onTap: onTap,
          etiket: etiket,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: kartSusu(yaricap: 18),
            child: Row(children: [
              Ikon(ikon, boyut: 20, renk: Renk.kobalt),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(deger, style: Yazi.metin(20, agirlik: 800, renk: Renk.gece)),
                  Text(etiket, style: Yazi.metin(12, renk: Renk.soluk)),
                ]),
              ),
            ]),
          ),
        ),
      );
}

class _Grup extends StatelessWidget {
  final String baslik;
  final List<Widget> satirlar;
  const _Grup(this.baslik, this.satirlar);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(baslik, style: Yazi.metin(15, agirlik: 800, renk: Renk.gece)),
          const SizedBox(height: 8),
          Container(
            decoration: kartSusu(yaricap: 18),
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              for (var i = 0; i < satirlar.length; i++) ...[
                if (i > 0) Divider(height: 1, indent: 52, color: Renk.kumCizgi),
                satirlar[i],
              ],
            ]),
          ),
        ]),
      );
}

class _Satir extends StatelessWidget {
  final String yazi;
  final VoidCallback? onTap;
  final String? ikon;
  final Widget? sagWidget;
  const _Satir(this.yazi, this.onTap, {this.ikon, this.sagWidget});

  @override
  Widget build(BuildContext context) => Dokun(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 54),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          child: Row(children: [
            if (ikon != null) ...[
              Ikon(ikon!, boyut: 20, renk: Renk.gece),
              const SizedBox(width: 16),
            ],
            Expanded(child: Text(yazi, style: Yazi.metin(15, agirlik: 600, renk: Renk.gece))),
            if (sagWidget != null)
              sagWidget!
            else if (onTap != null)
              Ikon(Ikonlar.sag, boyut: 18, renk: Renk.soluk),
          ]),
        ),
      );
}

class _SifreDegistir extends StatefulWidget {
  final int kullaniciId;
  const _SifreDegistir(this.kullaniciId);

  @override
  State<_SifreDegistir> createState() => _SifreDegistirState();
}

class _SifreDegistirState extends State<_SifreDegistir> {
  final formKey = GlobalKey<FormState>();
  final eski = TextEditingController();
  final yeni = TextEditingController();
  String? hata;

  @override
  void dispose() {
    eski.dispose();
    yeni.dispose();
    super.dispose();
  }

  Future<void> kaydet() async {
    if (!formKey.currentState!.validate()) return;
    try {
      // Önce Firebase (doğrulama hesabı), sonra telefondaki kayıt
      final k = await KullaniciDeposu.idIleBul(widget.kullaniciId);
      if (k != null && k.eposta != demoEposta) await BulutHesap.sifreDegistir(k.eposta, eski.text, yeni.text);
      await KullaniciDeposu.sifreDegistir(widget.kullaniciId, eski.text, yeni.text);
      if (!mounted) return;
      Navigator.pop(context);
      mesajGoster(context, 'Şifren değişti');
    } on HesapHatasi catch (h) {
      setState(() => hata = h.mesaj);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: const Text('Şifre değiştir'),
        content: Form(
          key: formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextFormField(
              controller: eski,
              obscureText: true,
              decoration: InputDecoration(labelText: 'Mevcut şifre', errorText: hata),
              validator: Dogrulayicilar.girisSifresi,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: yeni,
              obscureText: true,
              decoration: const InputDecoration(labelText: 'Yeni şifre'),
              validator: Dogrulayicilar.yeniSifre,
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Vazgeç')),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Tema.vurgu(context)),
            onPressed: kaydet,
            child: const Text('Kaydet'),
          ),
        ],
      );
}
