import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../modul_c/ag_gorsel.dart';
import '../modul_c/ek_mekanlar.dart';
import 'gorsel_kaynaklari.dart';
import 'ikonlar.dart';
import 'katalog.dart';
import 'modeller.dart';
import 'tasarim.dart';
import 'tema.dart';

// ORTAK ÇEKİRDEK - Arayüz bileşenleri
// Tasarım dosyasına uygun genel parçalar (tarih yazımı, fotoğraf, puan, boş durum...).

final _tarih = DateFormat('d MMMM yyyy', 'tr');
final _kisa = DateFormat('d MMM', 'tr');
String tarihYaz(DateTime t) => _tarih.format(t);
String tarihAraligiYaz(DateTime a, DateTime b) {
  if (a.year == b.year && a.month == b.month) return '${a.day}–${b.day} ${DateFormat('MMMM yyyy', 'tr').format(b)}';
  if (a.year == b.year) return '${_kisa.format(a)} – ${_kisa.format(b)} ${b.year}';
  return '${tarihYaz(a)} – ${tarihYaz(b)}';
}

void mesajGoster(BuildContext context, String mesaj, {bool hata = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(mesaj),
      backgroundColor: hata ? const Color(0xFFD93B42) : null,
      duration: const Duration(milliseconds: 2600),
    ));
}

Future<bool> onayIste(BuildContext context, String baslik, String mesaj, {String evet = 'Evet'}) async {
  final sonuc = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(baslik),
      content: Text(mesaj, style: Tema.govde(context)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Vazgeç')),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Tema.vurgu(context)),
          onPressed: () => Navigator.pop(context, true),
          child: Text(evet),
        ),
      ],
    ),
  );
  return sonuc ?? false;
}

Widget ortalanmis({required Widget child, double maxGenislik = 680}) =>
    Center(child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxGenislik), child: child));

// Şehir/mekan fotoğrafı (assets/gorseller/<id>.jpg); yoksa düz ton
class Gorsel extends StatelessWidget {
  final String id;
  final double? genislik;
  final double? yukseklik;
  const Gorsel(this.id, {super.key, this.genislik, this.yukseklik});

  @override
  Widget build(BuildContext context) {
    // 81 il verisinden gelen yer: Commons fotoğrafı ya da kategori görseli
    final ek = EkMekanlar.bul(id);
    if (ek != null) {
      final st = kategoriStili(ek.kategori);
      final yedek = Container(
        width: genislik,
        height: yukseklik,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [st.renk.withValues(alpha: .22), st.renk.withValues(alpha: .08)],
          ),
        ),
        alignment: Alignment.center,
        child: Ikon(st.ikon, boyut: ((genislik ?? 120) * .38).clamp(16, 64).toDouble(), renk: st.renk),
      );
      final dosya = EkMekanlar.gorsel(id);
      if (dosya.isEmpty) return yedek;
      return SizedBox(width: genislik, height: yukseklik, child: AgGorsel(dosya, genislik: 500, yedek: yedek));
    }
    return Image.asset(
        'assets/gorseller/$id.jpg',
        fit: BoxFit.cover,
        width: genislik,
        height: yukseklik,
        gaplessPlayback: true,
        errorBuilder: (context, _, __) => Container(width: genislik, height: yukseklik, color: Tema.gomulu(context)),
      );
  }
}

class GorselKaynagiYazisi extends StatelessWidget {
  final String id;
  final Color? renk;
  const GorselKaynagiYazisi(this.id, {super.key, this.renk});

  @override
  Widget build(BuildContext context) {
    final k = gorselKaynaklari[id];
    if (k == null || k.adres.isEmpty) return const SizedBox();
    return Text('Foto: ${k.yazar} · ${k.lisans}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Yazi.metin(10.5, renk: renk ?? Renk.soluk));
  }
}

// Fotoğraf üstünde okunaklı yazı için alttan karartma
const altKarartma = BoxDecoration(
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0x00000000), Color(0x8A000000)],
    stops: [0.45, 1],
  ),
);

// Küçük harf aralıklı üst etiket
class UstEtiket extends StatelessWidget {
  final String yazi;
  final Color? renk;
  const UstEtiket(this.yazi, {super.key, this.renk});

  @override
  Widget build(BuildContext context) => Text(yazi.toUpperCase(), style: Tema.ustEtiket(context, renk: renk));
}

// Bölüm başlığı: solda küçük etiket, sağda isteğe bağlı bağlantı, altında ince çizgi
class Bolum extends StatelessWidget {
  final String baslik;
  final String? eylem;
  final VoidCallback? onEylem;
  final EdgeInsets dolgu;
  const Bolum(this.baslik, {super.key, this.eylem, this.onEylem, this.dolgu = const EdgeInsets.fromLTRB(20, 28, 20, 10)});

  @override
  Widget build(BuildContext context) => Padding(
        padding: dolgu.copyWith(left: 24, right: 24),
        child: BolumBasligi(baslik, eylem: eylem, onEylem: onEylem, boyut: 18, eylemBoyutu: 13),
      );
}

// Veri satırı: değerler hizalı rakamla büyük, etiketleri küçük; aralarında ince dikey çizgi.
// Rota özeti, mekan bilgisi gibi yerlerde kutucuk yerine kullanılır.
class VeriSatiri extends StatelessWidget {
  final List<({String deger, String etiket})> ogeler;
  final double boyut;
  const VeriSatiri(this.ogeler, {super.key, this.boyut = 22});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < ogeler.length; i++) ...[
            if (i > 0)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: VerticalDivider(width: 1, color: Tema.ayrac(context)),
              ),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(ogeler[i].deger, style: Tema.sayi(context, boyut: boyut)),
                  ),
                  const SizedBox(height: 4),
                  Text(ogeler[i].etiket, maxLines: 1, overflow: TextOverflow.ellipsis, style: Tema.aciklama(context, boyut: 12)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// Fotoğraf üstündeki küçük yuvarlak buton (geri, kaydet)
class YuvarlakButon extends StatelessWidget {
  final IconData ikon;
  final VoidCallback? onTap;
  final Color? renk;
  final String? ipucu;
  final double boyut;
  const YuvarlakButon({super.key, required this.ikon, this.onTap, this.renk, this.ipucu, this.boyut = 40});

  @override
  Widget build(BuildContext context) {
    final b = Dokun(
      onTap: onTap,
      child: Container(
        width: boyut,
        height: boyut,
        decoration: BoxDecoration(color: Renk.yuzey, shape: BoxShape.circle, boxShadow: Renk.butonGolgesi),
        child: Center(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
            child: Icon(ikon, key: ValueKey(ikon), size: boyut * 0.46, color: renk ?? Tema.metin(context)),
          ),
        ),
      ),
    );
    return ipucu == null ? b : Tooltip(message: ipucu!, child: b);
  }
}

class KaydetButonu extends StatelessWidget {
  final bool kayitli;
  final VoidCallback onTap;
  final double boyut;
  const KaydetButonu({super.key, required this.kayitli, required this.onTap, this.boyut = 40});

  @override
  Widget build(BuildContext context) => YuvarlakButon(
        ikon: kayitli ? Icons.favorite_rounded : Icons.favorite_border_rounded,
        renk: kayitli ? Renk.kalp : null,
        ipucu: kayitli ? 'Favorilerden çıkar' : 'Favorilere ekle',
        boyut: boyut,
        onTap: onTap,
      );
}

// Puan: küçük yıldız + hizalı rakam
class Puan extends StatelessWidget {
  final double puan;
  final Color? renk;
  const Puan(this.puan, {super.key, this.renk});

  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Ikon(Ikonlar.yildizDolu, boyut: 13, renk: Renk.kehribar, dolu: true),
        const SizedBox(width: 3),
        Text(puanYazisi(puan), style: Yazi.metin(12, agirlik: 700, renk: renk ?? Renk.gece)),
      ]);
}

// Liste satırı: küçük fotoğraf, ad (serif değil, sans), meta; sağda hizalı değer
class MekanSatiri extends StatelessWidget {
  final Mekan mekan;
  final VoidCallback onTap;
  final String? deger; // sağda hizalı (ör. "12,4 km")
  final Widget? sag;
  final bool secili;
  const MekanSatiri({super.key, required this.mekan, required this.onTap, this.deger, this.sag, this.secili = false});

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(Tema.koseKucuk),
            child: Gorsel(mekan.id, genislik: 56, yukseklik: 56),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(mekan.ad,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w600,
                    color: secili ? Tema.vurgu(context) : Tema.metin(context),
                  )),
              const SizedBox(height: 3),
              Row(children: [
                Flexible(
                  child: Text('${mekan.sehir} · ${mekan.kategori}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: Tema.aciklama(context)),
                ),
                const SizedBox(width: 8),
                Puan(mekan.puan),
              ]),
            ]),
          ),
          if (deger != null) ...[
            const SizedBox(width: 10),
            Text(deger!, style: Tema.sayi(context, boyut: 14, agirlik: FontWeight.w500)),
          ],
          if (sag != null) sag!,
        ]),
      ),
    );
  }
}

// Yatay kaydırılan yazı sekmeleri; seçili olanın altında kiremit çizgi
class MetinSekmeleri extends StatelessWidget {
  final List<String> secenekler;
  final String secili;
  final ValueChanged<String> onSecim;
  final EdgeInsets dolgu;
  final Map<String, String>? etiketler; // görünen yazıyı değiştirmek için (ör. sayıyla)
  const MetinSekmeleri({
    super.key,
    required this.secenekler,
    required this.secili,
    required this.onSecim,
    this.dolgu = const EdgeInsets.symmetric(horizontal: 20),
    this.etiketler,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 42,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: dolgu,
        itemCount: secenekler.length,
        separatorBuilder: (_, __) => const SizedBox(width: 20),
        itemBuilder: (context, i) {
          final s = secenekler[i];
          final sec = s == secili;
          return InkWell(
            onTap: () => onSecim(s),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(etiketler?[s] ?? s,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: sec ? FontWeight.w700 : FontWeight.w500,
                      color: sec ? Tema.metin(context) : Tema.soluk(context),
                      fontFeatures: const [FontFeature.tabularFigures()],
                    )),
                const SizedBox(height: 6),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 2,
                  width: sec ? 22 : 0,
                  color: Tema.vurgu(context),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

// Boş durum: illüstrasyon yok; kısa serif cümle, açıklama ve tek eylem
class BosDurum extends StatelessWidget {
  final String baslik;
  final String mesaj;
  final Widget? eylem;
  final String? etiket;
  const BosDurum({super.key, required this.baslik, required this.mesaj, this.eylem, this.etiket});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(28, 40, 28, 40),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (etiket != null) ...[UstEtiket(etiket!), const SizedBox(height: 10)],
            Text(baslik, style: Yazi.baslik(22, satir: 26, aralik: -0.4, renk: Renk.gece)),
            const SizedBox(height: 6),
            Text(mesaj, style: Yazi.metin(14, satir: 21, renk: Renk.govde)),
            if (eylem != null) ...[const SizedBox(height: 22), eylem!],
          ],
        ),
      );
}

class PuanYildizlari extends StatelessWidget {
  final int puan;
  final double boyut;
  final ValueChanged<int>? onDegis;
  const PuanYildizlari({super.key, required this.puan, this.boyut = 18, this.onDegis});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 1; i <= 5; i++)
            GestureDetector(
              onTap: onDegis == null ? null : () => onDegis!(i),
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: onDegis == null ? 0 : 5),
                child: Semantics(
                  label: onDegis == null ? null : '$i yıldız',
                  child: i <= puan
                      ? Ikon(Ikonlar.yildizCizgi, boyut: boyut, renk: Renk.kehribar, dolu: true)
                      : Ikon(Ikonlar.yildizCizgi, boyut: boyut, renk: Renk.kumCizgi, kalinlik: 1.4),
                ),
              ),
            ),
        ],
      );
}

// Yükleniyor: kısa, sade çizgi
class YukleniyorCizgisi extends StatelessWidget {
  const YukleniyorCizgisi({super.key});
  @override
  Widget build(BuildContext context) =>
      const Padding(padding: EdgeInsets.all(24), child: LinearProgressIndicator(minHeight: 2));
}

String sehirGorselId(String sehirAdi) =>
    'sehir_${sehirler.firstWhere((s) => s.ad == sehirAdi, orElse: () => sehirler.first).id}';
