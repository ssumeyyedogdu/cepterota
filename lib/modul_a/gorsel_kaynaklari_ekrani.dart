import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../ortak/bilesenler.dart';
import '../ortak/gorsel_kaynaklari.dart';
import '../ortak/katalog.dart';

// MODÜL A (Neşe Şeker) - Fotoğraf kaynakları
// Lisans gereği bütün fotoğrafların sahibi ve lisansı burada listeleniyor.
class GorselKaynaklariEkrani extends StatelessWidget {
  const GorselKaynaklariEkrani({super.key});

  String ad(String id) {
    if (id.startsWith('sehir_')) {
      return sehirler.firstWhere((s) => 'sehir_${s.id}' == id).ad;
    }
    return mekanBul(id)?.ad ?? id;
  }

  @override
  Widget build(BuildContext context) {
    final r = Theme.of(context).colorScheme;
    final idler = gorselKaynaklari.keys.toList()..sort((a, b) => ad(a).compareTo(ad(b)));
    return Scaffold(
      appBar: AppBar(title: const Text('Fotoğraf kaynakları')),
      body: ortalanmis(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
          children: [
            Text(
              'Uygulamadaki fotoğraflar Wikimedia Commons\'tan alınmış serbest lisanslı görsellerdir. '
              'Fotoğraf sahiplerine teşekkür ederiz. Ayrıntı için bir satıra dokunun.',
              style: TextStyle(color: r.onSurfaceVariant, height: 1.5),
            ),
            const SizedBox(height: 12),
            for (final id in idler)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Gorsel(id, genislik: 52, yukseklik: 52),
                ),
                title: Text(ad(id), style: const TextStyle(fontWeight: FontWeight.w700)),
                subtitle: Text('${gorselKaynaklari[id]!.yazar} · ${gorselKaynaklari[id]!.lisans}'),
                trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                onTap: () => launchUrl(Uri.parse(gorselKaynaklari[id]!.adres), mode: LaunchMode.externalApplication),
              ),
            const Divider(height: 32),
            Text('Yazı tipleri: Instrument Sans ve Newsreader (SIL Open Font License 1.1)',
                style: TextStyle(color: r.onSurfaceVariant, fontSize: 13)),
          ],
        ),
      ),
    );
  }
}
