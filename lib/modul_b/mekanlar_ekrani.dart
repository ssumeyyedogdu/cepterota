import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../modul_c/favori_durumu.dart';
import '../modul_c/harita_ekrani.dart';
import '../modul_c/il_ekranlari.dart';
import '../ortak/animasyon.dart';
import '../modul_c/iller.dart';
import '../modul_c/konum_durumu.dart';
import '../ortak/ana_iskelet.dart';
import '../ortak/bilesenler.dart';
import '../ortak/ikonlar.dart';
import '../ortak/katalog.dart';
import '../ortak/modeller.dart';
import '../ortak/tasarim.dart';
import '../ortak/tema.dart';
import 'mekan_detay_ekrani.dart';

enum Siralama { onerilen, ad, yakinlik }

// MODÜL B (Fatma Akyasan) - Keşfedilecek Yerler
// Tasarım dosyasındaki "04 Mekanlar" ekranı: arama, filtre çipleri,
// sonuç sayısı, sıralama ve fotoğraflı mekan kartları.
// Arama 81 ilin tüm yerlerini kapsar (Modül C il verisi): il, ilçe ve
// mekân adı birlikte yazılabilir, ör. "Kastamonu Küre" ya da "Rize kafe".
class MekanlarEkrani extends StatefulWidget {
  final String? kategori;
  final bool aramaAcik;
  final bool filtreAcik;
  // Gezi planına durak seçerken: kartlar seçim yapar ve sayfa seçilen mekanı döndürür
  final bool secimModu;
  const MekanlarEkrani(
      {super.key, this.kategori, this.aramaAcik = false, this.filtreAcik = false, this.secimModu = false});

  @override
  State<MekanlarEkrani> createState() => _MekanlarEkraniState();
}

class _MekanlarEkraniState extends State<MekanlarEkrani> {
  late String? kategori = widget.kategori;
  final aramaKutusu = TextEditingController();
  String arama = '';
  bool populer = true;
  bool yakinimda = false;
  bool ucretsiz = false;
  Siralama siralama = Siralama.onerilen;
  List<Il>? iller;
  String? yerKategorisi; // Türkiye araması için: muze, tarihi, gezilecek, kafe, restoran, lokanta
  int gosterilen = 40;
  String? _sonSorgu;
  TurkiyeAramaSonucu _sonuc = TurkiyeAramaSonucu.bos;

  @override
  void initState() {
    super.initState();
    if (widget.filtreAcik) WidgetsBinding.instance.addPostFrameCallback((_) => filtreleriAc());
    IlVerisi.iller().then((l) {
      if (mounted) setState(() => iller = l);
    });
    if (!widget.secimModu) {
      IlVerisi.tumYerler().then((_) {
        if (mounted) setState(() => _sonSorgu = null);
      });
    }
  }

  TurkiyeAramaSonucu get turkiye {
    final hazir = IlVerisi.tumYerlerHazir != null;
    final anahtar = '$arama|$hazir|${iller != null}';
    if (_sonSorgu != anahtar) {
      _sonSorgu = anahtar;
      _sonuc = turkiyedeAra(arama, iller ?? const []);
    }
    return _sonuc;
  }

  // Türkiye verisinin kategorisi, rehberdeki (katalog) kategorilere karşılığı
  static bool _katalogUyar(Mekan m, String? k) => switch (k) {
        null => true,
        'muze' || 'tarihi' => m.kategori == 'Tarih',
        'gezilecek' => m.kategori != 'Tarih' && m.kategori != 'Gastronomi',
        _ => m.kategori == 'Gastronomi',
      };

  @override
  void dispose() {
    aramaKutusu.dispose();
    super.dispose();
  }

  Future<bool> konumHazirla() async {
    final k = context.read<KonumDurumu>();
    if (k.konumVar) return true;
    await k.konumAl();
    if (!mounted) return false;
    if (!k.konumVar) mesajGoster(context, k.hata ?? 'Konum alınamadı', hata: true);
    return k.konumVar;
  }

  Future<void> yakinimdaDegistir() async {
    if (!yakinimda && !await konumHazirla()) return;
    setState(() => yakinimda = !yakinimda);
  }

  Future<void> sirala(Siralama s) async {
    if (s == Siralama.yakinlik && !await konumHazirla()) return;
    setState(() => siralama = s);
  }

  int get etkinFiltre => [populer, yakinimda, ucretsiz, kategori != null].where((e) => e).length;

  void filtreleriAc() => showModalBottomSheet<void>(
        context: context,
        builder: (c) => StatefulBuilder(
          builder: (c, yenile) {
            void degis(VoidCallback f) {
              setState(f);
              yenile(() {});
            }

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Filtreler', style: Yazi.baslik(22, satir: 26, aralik: -0.4, renk: Renk.gece)),
                  const SizedBox(height: 16),
                  Text(buyukHarf('Kategori'), style: Yazi.ust(renk: Renk.soluk)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    Cip('Tümü', secili: kategori == null, onTap: () => degis(() => kategori = null)),
                    for (final k in kategoriler)
                      Cip(k, secili: kategori == k, onTap: () => degis(() => kategori = kategori == k ? null : k)),
                  ]),
                  const SizedBox(height: 18),
                  Text(buyukHarf('Seçenekler'), style: Yazi.ust(renk: Renk.soluk)),
                  const SizedBox(height: 10),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    Cip('En Popüler', secili: populer, tikli: true, onTap: () => degis(() => populer = !populer)),
                    Cip('Ücretsiz', secili: ucretsiz, tikli: true, onTap: () => degis(() => ucretsiz = !ucretsiz)),
                    Cip('Yakınımda', secili: yakinimda, tikli: true, onTap: () async {
                      await yakinimdaDegistir();
                      yenile(() {});
                    }),
                  ]),
                  const SizedBox(height: 22),
                  AnaButon('Sonuçları göster', onTap: () => Navigator.pop(c)),
                ]),
              ),
            );
          },
        ),
      );

  @override
  Widget build(BuildContext context) {
    final konum = context.watch<KonumDurumu>();
    final favori = context.watch<FavoriDurumu>();
    final aramaVar = arama.isNotEmpty;
    final tr = aramaVar ? turkiye : TurkiyeAramaSonucu.bos;
    final liste = mekanlar.where((m) {
      if (kategori != null && m.kategori != kategori) return false;
      if (aramaVar && !_katalogUyar(m, yerKategorisi)) return false;
      if (ucretsiz && !m.ucretsiz) return false;
      if (yakinimda && konum.konumVar && konum.uzaklik(m.enlem, m.boylam)! > 100) return false;
      return !aramaVar || tr.metinUyar('${m.ad} ${m.sehir} ${m.konumYazisi} ${m.kategori}');
    }).toList();
    // 81 il verisinden gelen yerler (yalnızca aramada; ücretsiz/kategori
    // bilgisi bu kayıtlarda olmadığından o filtreler katalog içindir)
    final turkiyeHazir = IlVerisi.tumYerlerHazir != null;
    final sayilar = <String, int>{};
    for (final y in tr.yerler) {
      sayilar[y.kategori] = (sayilar[y.kategori] ?? 0) + 1;
    }
    final yerListesi = widget.secimModu || kategori != null || ucretsiz
        ? <Yer>[]
        : tr.yerler.where((y) {
            if (yerKategorisi != null && y.kategori != yerKategorisi) return false;
            if (yakinimda && konum.konumVar && konum.uzaklik(y.enlem, y.boylam)! > 100) return false;
            return true;
          }).toList();
    if (siralama == Siralama.ad) yerListesi.sort((x, y) => x.ad.compareTo(y.ad));
    if (siralama == Siralama.yakinlik && konum.konumVar) {
      yerListesi.sort((x, y) => konum.uzaklik(x.enlem, x.boylam)!.compareTo(konum.uzaklik(y.enlem, y.boylam)!));
    }
    final ilAdi = {for (final i in iller ?? const <Il>[]) i.plaka: i.ad};
    final toplamYer = (iller ?? const <Il>[]).fold<int>(mekanlar.length, (t, i) => t + i.sayi);
    final konumKartlari = <({String baslik, String alt, Il il, String? ilce})>[
      for (final e in tr.ilceler.take(4)) (baslik: e.ilce, alt: '${e.il.ad} · ilçe', il: e.il, ilce: e.ilce),
      for (final i in tr.iller)
        if (!tr.ilceler.any((e) => e.il == i))
          (baslik: i.ad, alt: 'İl · ${noktaliSayi(i.sayi)} yer', il: i, ilce: null),
    ];
    switch (siralama) {
      case Siralama.onerilen:
        liste.sort((x, y) => populer ? y.yorumSayisi.compareTo(x.yorumSayisi) : y.puan.compareTo(x.puan));
      case Siralama.ad:
        liste.sort((x, y) => x.ad.compareTo(y.ad));
      case Siralama.yakinlik:
        if (konum.konumVar) {
          liste.sort((x, y) => konum.uzaklik(x.enlem, x.boylam)!.compareTo(konum.uzaklik(y.enlem, y.boylam)!));
        }
    }
    final siraAdi =
        switch (siralama) { Siralama.onerilen => 'Önerilen', Siralama.ad => 'A–Z', Siralama.yakinlik => 'En yakın' };
    final ozet = [
      if (kategori != null) kategori!.toLowerCase(),
      if (ucretsiz) 'ücretsiz',
      if (yakinimda) 'yakınımda',
      if (populer) 'popüler',
    ];
    final ozetYazisi = ozet.isEmpty ? '' : ' · ${ozet.first[0].toUpperCase()}${ozet.join(', ').substring(1)}';
    final kapsam = kategori == null ? 'Türkiye genelinde' : '$kategori kategorisinde';
    final ust = MediaQuery.paddingOf(context).top;

    return Scaffold(
      extendBody: true,
      bottomNavigationBar: widget.secimModu ? null : altMenuyle(context, AnaIskelet.kesfet),
      body: ListView(
        padding: EdgeInsets.fromLTRB(0, ust + 6, 0, 120),
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(children: [
              BeyazYuvarlakButon(Ikonlar.geri, etiket: 'Geri', onTap: () => Navigator.pop(context)),
              const Spacer(),
              if (!widget.secimModu)
                _ListeHaritaAnahtari(
                  onHarita: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => HaritaEkrani(mekanListesi: liste, baslik: 'Keşfedilecek Yerler')),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.secimModu ? 'Durak seç' : 'Keşfedilecek Yerler',
                  style: Yazi.baslik(31, satir: 36, aralik: -0.9, renk: Renk.gece)),
              const SizedBox(height: 4),
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: '$kapsam '),
                  WidgetSpan(
                    alignment: PlaceholderAlignment.baseline,
                    baseline: TextBaseline.alphabetic,
                    child: SayiSayaci(widget.secimModu ? mekanlar.length : toplamYer,
                        son: ' yer', stil: Yazi.metin(14, agirlik: 700, renk: Renk.gece)),
                  ),
                  if (!widget.secimModu && iller != null) TextSpan(text: ' · ${iller!.length} il'),
                ]),
                style: Yazi.metin(14, renk: Renk.soluk),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(children: [
              Expanded(
                child: Container(
                  height: 50,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: Renk.yuzey,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: Renk.kumCizgi),
                  ),
                  child: Row(children: [
                    Ikon(Ikonlar.ara, boyut: 19, renk: Renk.soluk),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: aramaKutusu,
                        autofocus: widget.aramaAcik,
                        onChanged: (v) => setState(() {
                          arama = v.trim();
                          gosterilen = 40;
                        }),
                        cursorColor: Renk.kobalt,
                        style: Yazi.metin(15, agirlik: 500, renk: Renk.gece),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          contentPadding: EdgeInsets.zero,
                          filled: false,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          hintText: widget.secimModu ? 'Mekân veya şehir ara' : 'İl, ilçe veya mekân ara',
                          hintStyle: Yazi.metin(15, agirlik: 500, renk: Renk.soluk),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
              const SizedBox(width: 10),
              Dokun(
                etiket: 'Filtreler, $etkinFiltre filtre etkin',
                onTap: filtreleriAc,
                child: SizedBox(
                  width: 50,
                  height: 50,
                  child: Stack(clipBehavior: Clip.none, children: [
                    Container(
                      decoration: BoxDecoration(color: Renk.koyuDolgu, borderRadius: BorderRadius.circular(16)),
                      alignment: Alignment.center,
                      child: const Ikon(Ikonlar.filtre, boyut: 19, renk: Colors.white),
                    ),
                    if (etkinFiltre > 0)
                      Positioned(
                        top: -4,
                        right: -4,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: Renk.kobalt,
                            shape: BoxShape.circle,
                            border: Border.all(color: Renk.kum, width: 2),
                          ),
                          alignment: Alignment.center,
                          child: Text('$etkinFiltre', style: Yazi.metin(10, agirlik: 800, renk: Colors.white)),
                        ),
                      ),
                  ]),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 38,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              children: [
                Cip('En Popüler',
                    secili: populer,
                    on: Ikon(Ikonlar.yildizDolu, boyut: 14, renk: populer ? Renk.kehribar : Renk.kehribar, dolu: true),
                    onTap: () => setState(() => populer = !populer)),
                const SizedBox(width: 8),
                Cip('Yakınımda',
                    secili: yakinimda,
                    on: Ikon(Ikonlar.hedef, boyut: 15, renk: yakinimda ? Colors.white : Renk.etiket),
                    onTap: yakinimdaDegistir),
                const SizedBox(width: 8),
                Cip('Ücretsiz',
                    secili: ucretsiz,
                    tikli: true,
                    zemin: ucretsiz ? Renk.nane : null,
                    kenar: ucretsiz ? Renk.turkuaz : null,
                    yaziRengi: ucretsiz ? Renk.turkuazKoyu : null,
                    onTap: () => setState(() => ucretsiz = !ucretsiz)),
                if (aramaVar && !widget.secimModu)
                  for (final k in yerKategorileri.skip(1)) ...[
                    const SizedBox(width: 8),
                    Cip(k.ad,
                        secili: yerKategorisi == k.id,
                        sayi: turkiyeHazir ? '${sayilar[k.id] ?? 0}' : null,
                        onTap: () => setState(() {
                              yerKategorisi = yerKategorisi == k.id ? null : k.id;
                              gosterilen = 40;
                            })),
                  ]
                else
                  for (final k in kategoriler) ...[
                    const SizedBox(width: 8),
                    Cip(k, secili: kategori == k, onTap: () => setState(() => kategori = kategori == k ? null : k)),
                  ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(children: [
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                        text: aramaVar
                            ? '${noktaliSayi(liste.length + yerListesi.length)} sonuç'
                            : '${liste.length} öne çıkan yer',
                        style: Yazi.metin(13, agirlik: 700, renk: Renk.gece)),
                    TextSpan(text: ozetYazisi),
                  ]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Yazi.metin(13, renk: Renk.soluk),
                ),
              ),
              PopupMenuButton<Siralama>(
                tooltip: 'Sırala',
                initialValue: siralama,
                onSelected: sirala,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: Siralama.onerilen, child: Text('Önerilen')),
                  PopupMenuItem(value: Siralama.ad, child: Text('Ada göre (A–Z)')),
                  PopupMenuItem(value: Siralama.yakinlik, child: Text('Bana en yakın')),
                ],
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(siraAdi, style: Yazi.metin(13, agirlik: 700, renk: Renk.gece)),
                  const SizedBox(width: 4),
                  Ikon(Ikonlar.asagi, boyut: 16, renk: Renk.gece),
                ]),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          if (!aramaVar && !widget.secimModu) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 10),
              child: Text('İllere göre keşfet', style: Yazi.metin(17, agirlik: 800, renk: Renk.gece)),
            ),
            const IlSeridi(),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 22, 24, 10),
              child: Text('Rehberimizden', style: Yazi.metin(17, agirlik: 800, renk: Renk.gece)),
            ),
          ],
          if (konumKartlari.isNotEmpty && !widget.secimModu)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 6),
              child: Column(children: [
                for (final k in konumKartlari)
                  Belir(
                      key: ValueKey('konum${k.baslik}'),
                      child: _KonumKarti(
                        baslik: k.baslik,
                        alt: k.alt,
                        onTap: () => Navigator.push(
                            context, MaterialPageRoute(builder: (_) => IlEkrani(il: k.il, ilkIlce: k.ilce))),
                      )),
              ]),
            ),
          if (aramaVar && !turkiyeHazir && !widget.secimModu)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 4, 24, 12),
              child: Row(children: [
                const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                const SizedBox(width: 10),
                Text('81 ilin verisi hazırlanıyor…', style: Yazi.metin(13, renk: Renk.soluk)),
              ]),
            ),
          if (liste.isEmpty && yerListesi.isEmpty && (turkiyeHazir || !aramaVar || widget.secimModu))
            BosDurum(
              baslik: 'Eşleşen yer yok',
              mesaj: !aramaVar
                  ? 'Seçtiğin filtrelere uyan bir yer bulamadık. Birkaç filtreyi kaldırmayı dene.'
                  : tr.ilceler.isNotEmpty
                      ? '${tr.ilceler.first.ilce} için bu aramaya uyan kayıtlı yer yok. Yukarıdaki ilçe kartından tüm kategorilere bakabilirsin.'
                      : '“$arama” için sonuç bulunamadı. İl ya da ilçe adıyla aramayı dene.',
            ),
          if (aramaVar && liste.isNotEmpty && yerListesi.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 10),
              child: Text('Rehberimizden', style: Yazi.metin(17, agirlik: 800, renk: Renk.gece)),
            ),
          for (final (i, m) in liste.indexed)
            Belir(
                key: ValueKey('k${m.id}$arama'),
                sira: i,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                  child: MekanKarti(
                    mekan: m,
                    favoride: favori.favorideMi(m.id),
                    onFavori: () => favori.degistir(m.id),
                    onTap: widget.secimModu
                        ? () => Navigator.pop(context, m)
                        : () => Navigator.push(context, MaterialPageRoute(builder: (_) => MekanDetayEkrani(mekan: m))),
                  ),
                )),
          if (yerListesi.isNotEmpty) ...[
            if (liste.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 10),
                child: Text('Tüm yerler', style: Yazi.metin(17, agirlik: 800, renk: Renk.gece)),
              ),
            for (final (i, y) in yerListesi.take(gosterilen).indexed)
              Belir(
                  key: ValueKey('y${y.id}$arama$yerKategorisi'),
                  sira: i < 12 ? i : 0,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: YerSatiri(
                      yer: y,
                      ilAdi: ilAdi[y.plaka],
                      onTap: () => Navigator.push(context,
                          MaterialPageRoute(builder: (_) => YerDetayEkrani(yer: y, ilAdi: ilAdi[y.plaka] ?? ''))),
                    ),
                  )),
            if (yerListesi.length > gosterilen)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
                child: IkincilButon('Daha fazla göster (${noktaliSayi(yerListesi.length - gosterilen)} yer daha)',
                    onTap: () => setState(() => gosterilen += 60)),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: Text('© OpenStreetMap katkıcıları · Wikidata', style: Yazi.metin(11, renk: Renk.soluk)),
            ),
          ],
        ],
      ),
    );
  }
}

class _KonumKarti extends StatelessWidget {
  final String baslik, alt;
  final VoidCallback onTap;
  const _KonumKarti({required this.baslik, required this.alt, required this.onTap});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Dokun(
          onTap: onTap,
          etiket: '$baslik, $alt',
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Renk.yuzey,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Renk.kumCizgi),
            ),
            child: Row(children: [
              Container(
                width: 44,
                height: 44,
                decoration:
                    BoxDecoration(color: Renk.kobalt.withValues(alpha: .12), borderRadius: BorderRadius.circular(12)),
                alignment: Alignment.center,
                child: Ikon(Ikonlar.konum, boyut: 20, renk: Renk.kobalt),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(baslik, style: Yazi.metin(16, agirlik: 800, renk: Renk.gece)),
                  Text(alt, style: Yazi.metin(12.5, renk: Renk.soluk)),
                ]),
              ),
              Text('Tümünü gör', style: Yazi.metin(13, agirlik: 700, renk: Renk.kobalt)),
              const SizedBox(width: 4),
              Ikon(Ikonlar.sag, boyut: 16, renk: Renk.kobalt),
            ]),
          ),
        ),
      );
}

class _ListeHaritaAnahtari extends StatelessWidget {
  final VoidCallback onHarita;
  const _ListeHaritaAnahtari({required this.onHarita});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(color: Renk.kumKart, borderRadius: BorderRadius.circular(99)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            height: 36,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: Renk.yuzey,
              borderRadius: BorderRadius.circular(99),
              boxShadow: const [BoxShadow(color: Color(0x140B1B3F), offset: Offset(0, 2), blurRadius: 6)],
            ),
            child: Row(children: [
              Ikon(Ikonlar.liste, boyut: 16, renk: Renk.gece),
              const SizedBox(width: 6),
              Text('Liste', style: Yazi.metin(13, agirlik: 700, renk: Renk.gece)),
            ]),
          ),
          const SizedBox(width: 2),
          Dokun(
            onTap: onHarita,
            child: SizedBox(
              height: 36,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(children: [
                  Ikon(Ikonlar.harita, boyut: 16, renk: Renk.govde),
                  const SizedBox(width: 6),
                  Text('Harita', style: Yazi.metin(13, agirlik: 600, renk: Renk.govde)),
                ]),
              ),
            ),
          ),
        ]),
      );
}

// Tasarımdaki yatay mekan kartı (fotoğraf + etiket + ad + konum + açıklama + puan/süre)
class MekanKarti extends StatelessWidget {
  final Mekan mekan;
  final bool favoride;
  final VoidCallback onTap;
  final VoidCallback onFavori;
  const MekanKarti(
      {super.key, required this.mekan, required this.favoride, required this.onTap, required this.onFavori});

  @override
  Widget build(BuildContext context) {
    final st = kategoriStili(mekan.kategori);
    return Dokun(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
        decoration: kartSusu(),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          ClipRRect(borderRadius: BorderRadius.circular(18), child: Gorsel(mekan.id, genislik: 108, yukseklik: 120)),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text(buyukHarf(mekan.ustEtiket),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.ust(renk: st.etiket)),
                  ),
                  Dokun(
                    etiket: favoride ? 'Favorilerden çıkar' : 'Favorilere ekle',
                    onTap: onFavori,
                    child: favoride
                        ? Ikon(Ikonlar.kalpDolu, boyut: 20, renk: Renk.kalp, dolu: true)
                        : Ikon(Ikonlar.kalp, boyut: 20, renk: Renk.soluk),
                  ),
                ]),
                const SizedBox(height: 4),
                Text(mekan.ad,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Yazi.metin(16, agirlik: 700, satir: 20, renk: Renk.gece)),
                const SizedBox(height: 4),
                Row(children: [
                  Ikon(Ikonlar.konum, boyut: 13, renk: Renk.soluk),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(mekan.konumYazisi,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(12, renk: Renk.soluk)),
                  ),
                ]),
                const SizedBox(height: 4),
                Text(mekan.kisaAciklama,
                    maxLines: 2, overflow: TextOverflow.ellipsis, style: Yazi.metin(12, satir: 17, renk: Renk.govde)),
                const SizedBox(height: 6),
                Row(children: [
                  Ikon(Ikonlar.yildizDolu, boyut: 13, renk: Renk.kehribar, dolu: true),
                  const SizedBox(width: 3),
                  Text(puanYazisi(mekan.puan), style: Yazi.metin(12, agirlik: 700, renk: Renk.gece)),
                  const SizedBox(width: 3),
                  Text('(${binYazisi(mekan.yorumSayisi)})', style: Yazi.metin(12, renk: Renk.soluk)),
                  const SizedBox(width: 12),
                  Ikon(Ikonlar.saat, boyut: 13, renk: Renk.govde),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(mekan.ziyaretSuresi,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: Yazi.metin(12, renk: Renk.govde)),
                  ),
                ]),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}
