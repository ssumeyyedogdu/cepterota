import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../ortak/tema.dart';
import 'iller.dart';

// MODÜL C (Sümeyye Doğdu) - İnternetten fotoğraf (Wikimedia Commons)
//
// Fotoğraflar ilk açılışta iner, sonra telefonda saklanır (önbellek);
// tekrar açıldığında internet gerekmez. Yüklenemezse "yedek" gösterilir.
class AgGorsel extends StatelessWidget {
  final String dosya; // Commons dosya adı
  final int genislik; // 330 / 500 / 960 / 1280 / 1920
  final Widget? yedek;
  const AgGorsel(this.dosya, {super.key, this.genislik = 960, this.yedek});

  @override
  Widget build(BuildContext context) {
    final bos = yedek ?? ColoredBox(color: Renk.kumKart);
    if (dosya.isEmpty) return bos;
    return CachedNetworkImage(
      imageUrl: commonsAdresi(dosya, genislik: genislik),
      httpHeaders: const {'User-Agent': istemciAdi},
      fit: BoxFit.cover,
      fadeInDuration: const Duration(milliseconds: 220),
      placeholder: (_, __) => ColoredBox(color: Renk.kumKart),
      errorWidget: (_, __, ___) => bos,
    );
  }
}

final _atifOnbellek = <String, Future<({String yazar, String lisans})?>>{};

// Fotoğrafın sahibi ve lisansı (lisans gereği fotoğrafın üstünde gösterilir)
Future<({String yazar, String lisans})?> commonsAtfi(String dosya) => _atifOnbellek.putIfAbsent(dosya, () async {
      try {
        final u = Uri.https('commons.wikimedia.org', '/w/api.php', {
          'action': 'query',
          'format': 'json',
          'titles': 'File:$dosya',
          'prop': 'imageinfo',
          'iiprop': 'extmetadata',
          'iiextmetadatafilter': 'Artist|LicenseShortName',
        });
        final r = await http.get(u, headers: {'User-Agent': istemciAdi}).timeout(const Duration(seconds: 12));
        final p = (jsonDecode(r.body)['query']['pages'] as Map).values.first;
        final m = p['imageinfo'][0]['extmetadata'] as Map;
        final yazar = '${m['Artist']?['value'] ?? ''}'.replaceAll(RegExp(r'<[^>]+>'), '').trim();
        return (
          yazar: yazar.length > 40 ? '${yazar.substring(0, 40)}…' : yazar,
          lisans: '${m['LicenseShortName']?['value'] ?? ''}'
        );
      } catch (_) {
        return null;
      }
    });

final _wdOnbellek = <String, Future<({String aciklama, String gorsel})?>>{};

// Wikidata'dan kısa Türkçe açıklama ve fotoğraf (P18)
Future<({String aciklama, String gorsel})?> wikidataBilgisi(String qid) => _wdOnbellek.putIfAbsent(qid, () async {
      try {
        final u = Uri.https('www.wikidata.org', '/w/api.php', {
          'action': 'wbgetentities',
          'format': 'json',
          'ids': qid,
          'props': 'descriptions|claims',
          'languages': 'tr',
        });
        final r = await http.get(u, headers: {'User-Agent': istemciAdi}).timeout(const Duration(seconds: 12));
        final e = jsonDecode(r.body)['entities'][qid] as Map;
        final aciklama = '${e['descriptions']?['tr']?['value'] ?? ''}';
        final p18 = e['claims']?['P18'] as List?;
        final gorsel = p18 == null || p18.isEmpty ? '' : '${p18.first['mainsnak']['datavalue']['value']}';
        return (aciklama: aciklama, gorsel: gorsel);
      } catch (_) {
        return null;
      }
    });

// Fotoğrafın köşesindeki küçük atıf yazısı
class FotoAtfi extends StatelessWidget {
  final String dosya;
  const FotoAtfi(this.dosya, {super.key});

  @override
  Widget build(BuildContext context) => FutureBuilder(
        future: commonsAtfi(dosya),
        builder: (_, s) {
          final a = s.data;
          if (a == null) return const SizedBox();
          return Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(color: const Color(0x66000000), borderRadius: BorderRadius.circular(6)),
            child: Text(
              'Foto: ${a.yazar}${a.lisans.isEmpty ? '' : ' · ${a.lisans}'}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 9.5, color: Colors.white, fontWeight: FontWeight.w600),
            ),
          );
        },
      );
}
