import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../ortak/modeller.dart';
import 'iller.dart';

// MODÜL C (Sümeyye Doğdu) - 81 il verisindeki yerleri planlara durak yapmak
//
// Katalogdaki (elle hazırlanmış) mekanlar Mekan sınıfıyla tutuluyor.
// AI planlayıcı ve gezi planları 81 ilin OpenStreetMap/Wikidata yerlerini de
// kullanabilsin diye her yer burada bir Mekan'a çevrilip kaydedilir.
// Plana kaydedilen yerler telefonda saklanır; uygulama yeniden açılınca
// gezi detayında yine görünür. Puan ve yorum sayısı bu kayıtlarda yoktur
// (0); uydurulmaz.
class EkMekanlar {
  static final _mekan = <String, Mekan>{};
  static final _yer = <String, (Yer, String)>{};
  static const _anahtar = 'ek_mekanlar';

  static Mekan? bul(String id) => _mekan[id];
  static (Yer, String)? yer(String id) => _yer[id];
  static String gorsel(String id) => _yer[id]?.$1.gorsel ?? '';
  static bool ekMi(String id) => _yer.containsKey(id);

  // Uygulamadaki kategoriye karşılığı (Tarih, Doğa, Deniz, Şehir, Gastronomi)
  static String katalogKategorisi(Yer y) => switch (y.kategori) {
        'muze' || 'tarihi' => 'Tarih',
        'kafe' || 'restoran' || 'lokanta' => 'Gastronomi',
        _ => switch (y.tur) {
            'Plaj' => 'Deniz',
            'Park' || 'Tema parkı' || 'Hayvanat bahçesi' || 'Akvaryum' || 'Gezilecek yer' => 'Şehir',
            _ => 'Doğa',
          },
      };

  // Türüne göre ortalama ziyaret süresi (planlama için tahmin)
  static String ziyaretSuresi(Yer y) => switch (y.tur) {
        'Müze' || 'Sanat müzesi' || 'Saray' => '1,5 saat',
        'Ören yeri' || 'Antik kent' || 'Milli park' || 'Tabiat parkı' => '2 saat',
        'Plaj' => '2,5 saat',
        'Kale' || 'Kalıntı' || 'Manastır' || 'Kervansaray' || 'Mağara' || 'Şelale' || 'Göl' || 'Kanyon' => '1 saat',
        'Cami' || 'Kilise' || 'Sinagog' || 'Medrese' || 'Tarihî yapı' || 'Konak' || 'Hamam' || 'Tarihî hamam' =>
          '30 dk',
        'Türbe' || 'Anıt' || 'Kapı' || 'Su kemeri' || 'Köprü' || 'Tarihî köprü' || 'Kule' || 'Sur' || 'Seyir noktası' =>
          '20 dk',
        'Dağ' => '2 saat',
        'Kafe' || 'Pastane' || 'Şekerci' => '30 dk',
        'Restoran' || 'Lokanta' || 'Kebap / döner' || 'Hızlı yemek' => '1 saat',
        _ => '45 dk',
      };

  // Genelde ücretsiz olan türler; diğerleri bütçede "ücretli" sayılır
  static String ucret(Yer y) => const {
        'Cami', 'Kilise', 'Sinagog', 'Türbe', 'Anıt', 'Kapı', 'Su kemeri', 'Köprü', 'Tarihî köprü', 'Sur',
        'Seyir noktası', 'Park', 'Dağ', 'Göl', 'Kule', 'Plaj',
      }.contains(y.tur)
          ? 'Ücretsiz'
          : 'Ücret bilgisi yok';

  static Mekan yerden(Yer y, String ilAdi) {
    final h = _mekan[y.id];
    if (h != null) return h;
    final kat = katalogKategorisi(y);
    final konum = y.ilce.isEmpty ? ilAdi : y.ilce.replaceAll(' Merkez', '');
    final m = Mekan(
      id: y.id,
      ad: y.ad,
      sehir: ilAdi,
      kategori: kat,
      aciklama: '${y.tur} · $konum, $ilAdi. Bilgiler ${y.wikidataKaydi ? 'Wikidata' : 'OpenStreetMap'} kaynaklı.',
      enlem: y.enlem,
      boylam: y.boylam,
      puan: 0,
      ziyaretSuresi: ziyaretSuresi(y),
      ucret: ucret(y),
      ikon: Icons.place,
      etiket: '$kat · ${y.tur}',
      konum: konum,
      kisa: '${y.tur} · $konum',
      yorumSayisi: 0,
      kategoriYazisi: y.tur,
    );
    _mekan[y.id] = m;
    _yer[y.id] = (y, ilAdi);
    return m;
  }

  // Plana kaydedilen ek yerleri telefonda sakla
  static Future<void> kalicilastir(Iterable<String> idler) async {
    final secilen = idler.where(_yer.containsKey).toList();
    if (secilen.isEmpty) return;
    try {
      final t = await SharedPreferences.getInstance();
      final eski = jsonDecode(t.getString(_anahtar) ?? '{}') as Map<String, dynamic>;
      for (final id in secilen) {
        final (y, il) = _yer[id]!;
        eski[id] = {'il': il, 'plaka': y.plaka, 'd': y.dizi()};
      }
      await t.setString(_anahtar, jsonEncode(eski));
    } catch (_) {}
  }

  static Future<void> yukle() async {
    try {
      final t = await SharedPreferences.getInstance();
      final m = jsonDecode(t.getString(_anahtar) ?? '{}') as Map<String, dynamic>;
      for (final e in m.values) {
        yerden(Yer.diziden(e['d'] as List, e['plaka'] as String), e['il'] as String);
      }
    } catch (_) {}
  }
}
