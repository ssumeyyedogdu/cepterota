import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../modul_a/kesfet_ekrani.dart' show Avatar;
import '../modul_a/oturum_durumu.dart';
import '../modul_a/yeni_gezi_ekrani.dart';
import '../modul_c/mesafe_hesapla.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';
import '../ortak/katalog.dart';
import '../ortak/modeller.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'gezi_detay_ekrani.dart';
import 'gezi_durumu.dart';
import 'yorum_deposu.dart';

// MODÜL B (Fatma Akyasan) - Gezilerim (tasarımdaki "08 Gezilerim")
// Geziler üç gruba ayrılır:
//   Yaklaşan    : tarihi bugün ya da sonrasında biten geziler
//   Kaydedilen  : henüz tarih seçilmemiş planlar
//   Tamamlanan  : bitiş tarihi geçmiş geziler
// İlk sekmede en yakın gezi büyük kapak kartıyla, diğerleri ilerleme
// çubuğuyla; altında kaydedilen planlar ve tamamlananlar listelenir.
enum _Sekme { yaklasan, kaydedilen, tamamlanan }

List<Mekan> _duraklar(GeziPlani g) => [for (final id in g.durakIdleri) mekanBul(id)].whereType<Mekan>().toList();
double _km(GeziPlani g) => yolMesafesi([for (final m in _duraklar(g)) (enlem: m.enlem, boylam: m.boylam)]);

// Planın ne kadar hazır olduğu: tarih (%30) + durak sayısı (her durak %10, en çok %50) + not (%20)
int planYuzdesi(GeziPlani g) =>
    ((g.tarihli ? 30 : 0) + (g.durakIdleri.length.clamp(0, 5) * 10) + (g.notlar.trim().isEmpty ? 0 : 20)).clamp(0, 100);

class GezilerimEkrani extends StatefulWidget {
  const GezilerimEkrani({super.key});

  @override
  State<GezilerimEkrani> createState() => _GezilerimEkraniState();
}

class _GezilerimEkraniState extends State<GezilerimEkrani> {
  _Sekme sekme = _Sekme.yaklasan;

  void yeni() => Navigator.push(context, MaterialPageRoute(builder: (_) => const YeniGeziEkrani()));

  @override
  Widget build(BuildContext context) {
    final geziler = context.watch<GeziDurumu>().geziler;
    final bugun = DateUtils.dateOnly(DateTime.now());
    final yaklasan = geziler.where((g) => g.tarihli && !g.bitis!.isBefore(bugun)).toList()
      ..sort((a, b) => a.baslangic!.compareTo(b.baslangic!));
    final kaydedilen = geziler.where((g) => !g.tarihli).toList();
    final tamamlanan = geziler.where((g) => g.tarihli && g.bitis!.isBefore(bugun)).toList()
      ..sort((a, b) => b.bitis!.compareTo(a.bitis!));
    final toplamKm = geziler.fold<double>(0, (t, g) => t + _km(g));
    final ust = MediaQuery.paddingOf(context).top;

    final List<Widget> icerik;
    if (geziler.isEmpty) {
      icerik = [
        const SizedBox(height: 30),
        BosDurum(
          etiket: 'Henüz gezi yok',
          baslik: 'İlk rotanı çizelim',
          mesaj: 'Gitmek istediğin yerleri ekle; sırayı, mesafeyi ve yol süresini biz hesaplayalım.',
          eylem: AnaButon('Yeni Gezi Oluştur', solIkon: Ikonlar.arti, onTap: yeni, yukseklik: 50),
        ),
      ];
    } else {
      icerik = switch (sekme) {
        _Sekme.yaklasan => [
            if (yaklasan.isEmpty)
              const _BosSekme('Yaklaşan gezin yok. Bir plana tarih ekleyince burada görünür.')
            else ...[
              _KapakKarti(gezi: yaklasan.first),
              for (final g in yaklasan.skip(1)) ...[const SizedBox(height: 12), _IlerlemeKarti(gezi: g)],
            ],
            if (kaydedilen.isNotEmpty) ...[
              const SizedBox(height: 22),
              _Baslik('Kaydedilen planlar', 'Tümü', () => setState(() => sekme = _Sekme.kaydedilen)),
              const SizedBox(height: 14),
              SizedBox(
                height: 132,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  itemCount: kaydedilen.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (_, i) => _PlanKarti(gezi: kaydedilen[i]),
                ),
              ),
            ],
            if (tamamlanan.isNotEmpty) ...[
              const SizedBox(height: 22),
              _Baslik('Tamamlananlar', '${tamamlanan.length} gezi', () => setState(() => sekme = _Sekme.tamamlanan)),
              const SizedBox(height: 12),
              _TamamlananSatiri(gezi: tamamlanan.first),
            ],
          ],
        _Sekme.kaydedilen => [
            if (kaydedilen.isEmpty) const _BosSekme('Tarihsiz plan yok. Tarih seçmeden kaydettiğin geziler burada durur.'),
            for (final g in kaydedilen) ...[_IlerlemeKarti(gezi: g), const SizedBox(height: 12)],
          ],
        _Sekme.tamamlanan => [
            if (tamamlanan.isEmpty) const _BosSekme('Tamamlanan gezi yok. Tarihi geçen geziler burada arşivlenir.'),
            for (final g in tamamlanan) ...[_TamamlananSatiri(gezi: g), const SizedBox(height: 10)],
          ],
      };
    }

    return ColoredBox(
      color: Renk.kum,
      child: ListView(
        padding: EdgeInsets.fromLTRB(24, ust + 8, 24, 120),
        children: [
          Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Gezilerim', style: Yazi.baslik(32, satir: 36, aralik: -1, renk: Renk.gece)),
                const SizedBox(height: 2),
                Text('${geziler.length} gezi · ${noktaliSayi(toplamKm.round())} km',
                    style: Yazi.metin(13, renk: Renk.soluk)),
              ]),
            ),
            Dokun(
              onTap: yeni,
              child: Container(
                height: 44,
                padding: const EdgeInsets.fromLTRB(12, 0, 16, 0),
                decoration: BoxDecoration(
                  color: Renk.kobalt,
                  borderRadius: BorderRadius.circular(99),
                  boxShadow: const [
                    BoxShadow(color: Color(0xB31F4FE0), offset: Offset(0, 10), blurRadius: 20, spreadRadius: -10),
                  ],
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  const Ikon(Ikonlar.arti, boyut: 18, kalinlik: 2.4, renk: Colors.white),
                  const SizedBox(width: 6),
                  Text('Yeni Gezi Oluştur', style: Yazi.metin(14, agirlik: 700, renk: Colors.white)),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 16),
          _Sekmeler(
            secili: sekme,
            sayilar: [yaklasan.length, kaydedilen.length, tamamlanan.length],
            onSec: (s) => setState(() => sekme = s),
          ),
          const SizedBox(height: 16),
          ...icerik,
        ],
      ),
    );
  }
}

class _Sekmeler extends StatelessWidget {
  final _Sekme secili;
  final List<int> sayilar;
  final ValueChanged<_Sekme> onSec;
  const _Sekmeler({required this.secili, required this.sayilar, required this.onSec});

  static const _adlar = ['Yaklaşan', 'Kaydedilen', 'Tamamlanan'];

  @override
  Widget build(BuildContext context) => Container(
        height: 44,
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: Renk.kumKart, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          for (final s in _Sekme.values) ...[
            if (s.index > 0) const SizedBox(width: 4),
            Expanded(
              child: Dokun(
                onTap: () => onSec(s),
                etiket: '${_adlar[s.index]} ${sayilar[s.index]}',
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  decoration: BoxDecoration(
                    color: s == secili ? Renk.yuzey : Colors.transparent,
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: s == secili
                        ? const [BoxShadow(color: Color(0x140B1B3F), offset: Offset(0, 2), blurRadius: 6)]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(_adlar[s.index],
                        style: Yazi.metin(13,
                            agirlik: s == secili ? 700 : 600, renk: s == secili ? Renk.gece : Renk.govde)),
                    const SizedBox(width: 6),
                    if (s == secili)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                        decoration: BoxDecoration(color: Renk.kobalt, borderRadius: BorderRadius.circular(99)),
                        child: Text('${sayilar[s.index]}', style: Yazi.metin(11, agirlik: 700, renk: Colors.white)),
                      )
                    else
                      Text('${sayilar[s.index]}', style: Yazi.metin(13, agirlik: 600, renk: Renk.soluk)),
                  ]),
                ),
              ),
            ),
          ],
        ]),
      );
}

class _Baslik extends StatelessWidget {
  final String baslik, eylem;
  final VoidCallback onEylem;
  const _Baslik(this.baslik, this.eylem, this.onEylem);

  @override
  Widget build(BuildContext context) => Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(child: Text(baslik, style: Yazi.metin(18, agirlik: 700, renk: Renk.gece))),
          Dokun(onTap: onEylem, child: Text(eylem, style: Yazi.metin(13, agirlik: 700, renk: Renk.kobalt))),
        ],
      );
}

class _BosSekme extends StatelessWidget {
  final String yazi;
  const _BosSekme(this.yazi);

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Renk.yuzey,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: Renk.kumKart),
        ),
        child: Text(yazi, textAlign: TextAlign.center, style: Yazi.metin(14, satir: 21, renk: Renk.govde)),
      );
}

void _ac(BuildContext context, GeziPlani g) =>
    Navigator.push(context, MaterialPageRoute(builder: (_) => GeziDetayEkrani(geziId: g.id)));

// En yakın gezi: kapak fotoğraflı büyük kart
class _KapakKarti extends StatelessWidget {
  final GeziPlani gezi;
  const _KapakKarti({required this.gezi});

  @override
  Widget build(BuildContext context) {
    final kalan = DateUtils.dateOnly(gezi.baslangic!).difference(DateUtils.dateOnly(DateTime.now())).inDays;
    final kalanYazi = kalan <= 0 ? 'Gezi sürüyor' : (kalan == 1 ? 'Yarın' : '$kalan gün kaldı');
    final kullanici = context.watch<OturumDurumu>().kullanici;
    return Dokun(
      onTap: () => _ac(context, gezi),
      etiket: gezi.baslik,
      child: Container(
        height: 184,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          boxShadow: const [BoxShadow(color: Color(0x800B1B3F), offset: Offset(0, 18), blurRadius: 36, spreadRadius: -18)],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(26),
          child: Stack(fit: StackFit.expand, children: [
            if (gezi.kapakMekanId != null) Gorsel(gezi.kapakMekanId!),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: [0.2, 1],
                  colors: [Color(0x1A0B1B3F), Color(0xD90B1B3F)],
                ),
              ),
            ),
            Positioned(
              top: 14,
              left: 14,
              child: Cam(
                child: Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
                  decoration: BoxDecoration(
                    color: const Color(0x33FFFFFF),
                    borderRadius: BorderRadius.circular(99),
                    border: Border.all(color: const Color(0x59FFFFFF)),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Ikon(Ikonlar.takvim, boyut: 14, renk: Colors.white),
                    const SizedBox(width: 6),
                    Text(tarihAraligiYaz(gezi.baslangic!, gezi.bitis!),
                        style: Yazi.metin(12, agirlik: 700, renk: Colors.white)),
                  ]),
                ),
              ),
            ),
            Positioned(
              top: 15,
              right: 14,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
                decoration: BoxDecoration(color: Renk.turkuaz, borderRadius: BorderRadius.circular(99)),
                child: Text(kalanYazi, style: Yazi.metin(11, agirlik: 800, renk: Colors.white)),
              ),
            ),
            Positioned(
              left: 18,
              right: 18,
              bottom: 16,
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(gezi.baslik,
                        maxLines: 2,
                        style: Yazi.baslik(25, satir: 28, aralik: -0.5, renk: Colors.white)),
                    const SizedBox(height: 6),
                    DefaultTextStyle(
                      style: Yazi.metin(12, agirlik: 600, renk: const Color(0xE0FFFFFF)),
                      child: Row(children: [
                        Text('${gezi.durakIdleri.length} durak'),
                        const SizedBox(width: 12),
                        Text('${gezi.gunSayisi} gün'),
                        const SizedBox(width: 12),
                        Text('${_km(gezi).round()} km'),
                      ]),
                    ),
                  ]),
                ),
                const SizedBox(width: 12),
                // gezi sahibi + davet (paylaşım) yuvası
                SizedBox(
                  width: 50,
                  height: 30,
                  child: Stack(children: [
                    Container(
                      decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
                      child: Avatar(kullanici: kullanici, boyut: 26),
                    ),
                    Positioned(
                      left: 20,
                      child: Container(
                        width: 30,
                        height: 30,
                        decoration: BoxDecoration(
                          color: Renk.kehribar,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        alignment: Alignment.center,
                        child: Ikon(Ikonlar.arti, boyut: 13, kalinlik: 2.6, renk: Renk.gece),
                      ),
                    ),
                  ]),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}

// Fotoğraf + başlık + plan ilerleme çubuğu
class _IlerlemeKarti extends StatelessWidget {
  final GeziPlani gezi;
  const _IlerlemeKarti({required this.gezi});

  @override
  Widget build(BuildContext context) {
    final yuzde = planYuzdesi(gezi);
    final tarih = gezi.tarihli ? tarihAraligiYaz(gezi.baslangic!, gezi.bitis!) : 'Tarih seçilmedi';
    return Dokun(
      onTap: () => _ac(context, gezi),
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
        decoration: kartSusu(yaricap: 22),
        child: Row(children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: gezi.kapakMekanId == null
                ? Container(width: 64, height: 64, color: Renk.kumKart)
                : Gorsel(gezi.kapakMekanId!, genislik: 64, yukseklik: 64),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(gezi.baslik,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(15, agirlik: 700, renk: Renk.gece)),
              const SizedBox(height: 4),
              Text('$tarih · ${gezi.durakIdleri.length} durak', style: Yazi.metin(12, renk: Renk.soluk)),
              const SizedBox(height: 4),
              Row(children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: yuzde / 100,
                      minHeight: 6,
                      backgroundColor: Renk.gri100,
                      color: Renk.kobalt,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text('Plan %$yuzde', style: Yazi.metin(11, agirlik: 700, renk: Renk.kobaltKoyu)),
              ]),
            ]),
          ),
        ]),
      ),
    );
  }
}

// Tarihsiz plan kartı (yatay liste)
class _PlanKarti extends StatelessWidget {
  final GeziPlani gezi;
  const _PlanKarti({required this.gezi});

  @override
  Widget build(BuildContext context) {
    final n = gezi.durakIdleri.length;
    final alt = n < 3
        ? '$n durak'
        : '${_km(gezi).round()} km · ${gezi.notlar.trim().isEmpty ? 'Tarih seçilmedi' : gezi.notlar.trim()}';
    return Dokun(
      onTap: () => _ac(context, gezi),
      child: SizedBox(
        width: 150,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
            height: 84,
            width: 150,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: Stack(fit: StackFit.expand, children: [
                if (gezi.kapakMekanId != null) Gorsel(gezi.kapakMekanId!) else ColoredBox(color: Renk.kumKart),
                if (n >= 3)
                  Positioned(
                    left: 8,
                    bottom: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(color: const Color(0xF0FFFFFF), borderRadius: BorderRadius.circular(99)),
                      child: Text('$n durak', style: Yazi.metin(10, agirlik: 800, renk: Renk.gece)),
                    ),
                  ),
              ]),
            ),
          ),
          const SizedBox(height: 8),
          Text(gezi.baslik,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(14, agirlik: 700, renk: Renk.gece)),
          const SizedBox(height: 1),
          Text(alt, maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(11, renk: Renk.soluk)),
        ]),
      ),
    );
  }
}

class _TamamlananSatiri extends StatelessWidget {
  final GeziPlani gezi;
  const _TamamlananSatiri({required this.gezi});

  @override
  Widget build(BuildContext context) {
    final k = context.watch<OturumDurumu>().kullanici;
    return Dokun(
      onTap: () => _ac(context, gezi),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
        decoration: BoxDecoration(
          color: Renk.yuzey,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: Renk.kumKart),
        ),
        child: Row(children: [
          SizedBox(
            width: 52,
            height: 52,
            child: Stack(clipBehavior: Clip.none, children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: ColorFiltered(
                  colorFilter: const ColorFilter.matrix(_doygunluk85),
                  child: gezi.kapakMekanId == null
                      ? Container(width: 52, height: 52, color: Renk.kumKart)
                      : Gorsel(gezi.kapakMekanId!, genislik: 52, yukseklik: 52),
                ),
              ),
              Positioned(
                right: -5,
                bottom: -5,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: Renk.turkuaz,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                  ),
                  alignment: Alignment.center,
                  child: const Ikon(Ikonlar.tik, boyut: 11, kalinlik: 3, renk: Colors.white),
                ),
              ),
            ]),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(gezi.baslik,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(14, agirlik: 700, renk: Renk.gece)),
              const SizedBox(height: 2),
              FutureBuilder<List<Yorum>>(
                future: k == null ? Future.value(const []) : YorumDeposu.kullanicininYorumlari(k.id),
                builder: (context, s) {
                  final yorum = (s.data ?? const []).where((y) => gezi.durakIdleri.contains(y.mekanId)).length;
                  final ay = toBeginningOfSentenceCase(DateFormat('MMMM yyyy', 'tr').format(gezi.baslangic!));
                  return Text(
                    '$ay · ${gezi.durakIdleri.length} yer${yorum > 0 ? ' · $yorum değerlendirme' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Yazi.metin(12, renk: Renk.soluk),
                  );
                },
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

// CSS "saturate(0.85)" karşılığı renk matrisi
const _doygunluk85 = <double>[
  0.8936, 0.0915, 0.0149, 0, 0, //
  0.0319, 0.9535, 0.0149, 0, 0, //
  0.0319, 0.0915, 0.8766, 0, 0, //
  0, 0, 0, 1, 0,
];
