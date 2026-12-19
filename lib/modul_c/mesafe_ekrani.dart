import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../ortak/bilesenler.dart';
import '../ortak/katalog.dart';
import '../ortak/modeller.dart';
import '../ortak/tema.dart';
import 'atlas_harita.dart';
import 'konum_durumu.dart';
import 'mesafe_hesapla.dart';
import 'yol_tarifi.dart';

// MODÜL C (Sümeyye Doğdu) - Mesafe ölçümü (validasyonlu form)
//
// Üstte iki nokta arasındaki çizginin haritası; altta "Nereden / Nereye"
// seçimi ve sonuç. Kurallar: iki nokta da seçilmeli, ikisi aynı olamaz,
// "Konumum" seçildiyse konum alınmış olmalı.
class MesafeEkrani extends StatefulWidget {
  final Mekan? baslangic;
  final Mekan? varis;
  const MesafeEkrani({super.key, this.baslangic, this.varis});

  @override
  State<MesafeEkrani> createState() => _MesafeEkraniState();
}

class _MesafeEkraniState extends State<MesafeEkrani> {
  static const konumumId = '__konumum__';
  final formKey = GlobalKey<FormState>();
  String? nereden, nereye;
  double? sonuc;

  @override
  void initState() {
    super.initState();
    nereden = widget.baslangic?.id;
    nereye = widget.varis?.id;
    if (nereden == null && nereye != null && context.read<KonumDurumu>().konumVar) nereden = konumumId;
  }

  Nokta? nokta(String? id) {
    if (id == null) return null;
    if (id == konumumId) {
      final k = context.read<KonumDurumu>();
      return k.konumVar ? (enlem: k.enlem!, boylam: k.boylam!) : null;
    }
    final m = mekanBul(id);
    return m == null ? null : (enlem: m.enlem, boylam: m.boylam);
  }

  String ad(String id) => id == konumumId ? 'Konumun' : mekanBul(id)!.ad;

  String? dogrula(String? id) {
    if (id == null) return 'Bir nokta seç';
    if (nereden != null && nereden == nereye) return 'İki nokta aynı olamaz';
    if (id == konumumId && !context.read<KonumDurumu>().konumVar) return 'Önce konumunu bul';
    return null;
  }

  void hesapla() {
    if (!formKey.currentState!.validate()) return setState(() => sonuc = null);
    final a = nokta(nereden)!, b = nokta(nereye)!;
    setState(() => sonuc = mesafeHesapla(a.enlem, a.boylam, b.enlem, b.boylam));
  }

  Widget secici(String etiket, String? deger, ValueChanged<String?> degisti) => DropdownButtonFormField<String>(
        key: ValueKey('$etiket-$deger'),
        initialValue: deger,
        isExpanded: true,
        decoration: InputDecoration(labelText: etiket),
        items: [
          const DropdownMenuItem(value: konumumId, child: Text('Konumum', style: TextStyle(fontWeight: FontWeight.w600))),
          for (final m in mekanlar) DropdownMenuItem(value: m.id, child: Text('${m.ad} · ${m.sehir}', overflow: TextOverflow.ellipsis)),
        ],
        onChanged: (d) {
          degisti(d);
          setState(() => sonuc = null);
        },
        validator: dogrula,
      );

  @override
  Widget build(BuildContext context) {
    final konum = context.watch<KonumDurumu>();
    final ust = MediaQuery.paddingOf(context).top;
    // Haritada gösterilecekler: mekanlar ve (varsa) konum
    final haritaMekanlari = [for (final id in [nereden, nereye]) if (id != null && id != konumumId) mekanBul(id)!];
    final konumUcu = (nereden == konumumId || nereye == konumumId) && konum.konumVar
        ? [(enlem: konum.enlem!, boylam: konum.boylam!)]
        : <Nokta>[];
    final ikiUcVar = haritaMekanlari.length + konumUcu.length == 2;

    return Scaffold(
      body: Column(children: [
        SizedBox(
          height: (MediaQuery.sizeOf(context).height * 0.36).clamp(220.0, 360.0),
          child: Stack(children: [
            Positioned.fill(
              child: AtlasHarita(
                mekanlar: haritaMekanlari,
                ekNoktalar: konumUcu,
                rota: ikiUcVar,
                turkiyeGorunumu: haritaMekanlari.isEmpty && konumUcu.isEmpty,
                kenarBosluk: EdgeInsets.fromLTRB(40, ust + 60, 40, 28),
              ),
            ),
            Positioned(
              top: ust + 10,
              left: 16,
              child: YuvarlakButon(ikon: Icons.arrow_back_rounded, ipucu: 'Geri', onTap: () => Navigator.pop(context)),
            ),
          ]),
        ),
        const Divider(),
        Expanded(
          child: Form(
            key: formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
              children: [
                Text('Mesafe ölç', style: Tema.baslik(context, boyut: 30)),
                const SizedBox(height: 16),
                secici('Nereden', nereden, (d) => nereden = d),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => setState(() {
                      final g = nereden;
                      nereden = nereye;
                      nereye = g;
                      sonuc = null;
                    }),
                    icon: const Icon(Icons.swap_vert_rounded, size: 18),
                    label: const Text('Yer değiştir'),
                  ),
                ),
                secici('Nereye', nereye, (d) => nereye = d),
                const SizedBox(height: 6),
                Row(children: [
                  Expanded(
                    child: Text(konum.konumVar ? 'Konumun hazır.' : (konum.hata ?? '“Konumum” için konumunu bul.'),
                        style: Tema.aciklama(context)),
                  ),
                  TextButton(
                    onPressed: konum.yukleniyor ? null : () => context.read<KonumDurumu>().konumAl(),
                    child: Text(konum.yukleniyor ? 'Alınıyor…' : 'Konumu bul'),
                  ),
                ]),
                const SizedBox(height: 10),
                FilledButton(onPressed: hesapla, child: const Text('Hesapla')),
                AnimatedSize(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  child: sonuc == null ? const SizedBox(width: double.infinity) : _sonuc(sonuc!),
                ),
              ],
            ),
          ),
        ),
      ]),
    );
  }

  Widget _sonuc(double km) => Padding(
        padding: const EdgeInsets.only(top: 26),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          UstEtiket('${ad(nereden!)} → ${ad(nereye!)}'),
          const SizedBox(height: 8),
          Text(mesafeYazisi(km), style: Tema.sayi(context, boyut: 52, agirlik: FontWeight.w500, renk: Tema.vurgu(context))),
          Text('kuş uçuşu', style: Tema.aciklama(context)),
          const SizedBox(height: 18),
          VeriSatiri([
            (deger: sureYazisi(tahminiSureDakika(km)), etiket: 'araçla, yaklaşık'),
            if (km < 15) (deger: sureYazisi(tahminiSureDakika(km, hiz: 5)), etiket: 'yürüyerek'),
          ], boyut: 20),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            icon: const Icon(Icons.directions_rounded),
            label: const Text('Google Maps’te yol tarifi'),
            onPressed: () async {
              final ok = await yolTarifiAc(baslangic: nokta(nereden), hedef: nokta(nereye)!, ulasim: km < 3 ? 'walking' : 'driving');
              if (!ok && mounted) mesajGoster(context, 'Harita uygulaması açılamadı', hata: true);
            },
          ),
        ]),
      );
}
