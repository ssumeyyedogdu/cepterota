import 'dart:typed_data';

import 'package:flutter/material.dart';

// Uygulamada kullanılan veri sınıfları.

class Sehir {
  final String id;
  final String ad;
  final String bolge;
  final String kategori;
  final String aciklama;
  final String adres;
  final double enlem;
  final double boylam;
  final IconData ikon;

  const Sehir({
    required this.id,
    required this.ad,
    required this.bolge,
    required this.kategori,
    required this.aciklama,
    required this.adres,
    required this.enlem,
    required this.boylam,
    required this.ikon,
  });
}

class Mekan {
  final String id;
  final String ad;
  final String sehir;
  final String kategori;
  final String aciklama;
  final double enlem;
  final double boylam;
  final double puan;
  final String ziyaretSuresi;
  final String ucret;
  final IconData ikon;
  // Tasarımdaki kart ve detay ekranları için ek bilgiler (boşsa türetilir)
  final String? etiket; // üst etiket, ör. "Tarih · Cami"
  final String? konum; // semt/ilçe, ör. "Sultanahmet, Fatih"
  final String? kisa; // listelerde tek satırlık açıklama
  final int yorumSayisi; // katalogdaki değerlendirme sayısı
  final String? kategoriYazisi; // detaydaki "Kategori" kutusu
  final String erisim; // "Erişilebilirlik" kutusu

  const Mekan({
    required this.id,
    required this.ad,
    required this.sehir,
    required this.kategori,
    required this.aciklama,
    required this.enlem,
    required this.boylam,
    required this.puan,
    required this.ziyaretSuresi,
    required this.ucret,
    required this.ikon,
    this.etiket,
    this.konum,
    this.kisa,
    this.yorumSayisi = 1200,
    this.kategoriYazisi,
    this.erisim = 'Bilgi yok', // doğrulanmış veri yoksa kesin bilgi gösterilmez
  });

  String get ustEtiket => etiket ?? kategori;
  String get konumYazisi => konum ?? sehir;
  String get kisaAciklama => kisa ?? aciklama;
  String get kategoriMetni => kategoriYazisi ?? kategori;
  bool get ucretsiz => ucret == 'Ücretsiz';
}

// Giriş yapan kullanıcı. Misafir kullanıcının id'si 0.
class Kullanici {
  final int id;
  final String ad;
  final String eposta;

  const Kullanici({required this.id, required this.ad, required this.eposta});

  static const misafir = Kullanici(id: 0, ad: 'Misafir', eposta: '');
  bool get misafirMi => id == 0;
}

class GeziPlani {
  final int id;
  final String baslik;
  final String sehir;
  final String kategori;
  final DateTime? baslangic; // tarih seçilmemiş planlarda boş
  final DateTime? bitis;
  final String notlar;
  final List<String> durakIdleri; // ziyaret sırasına göre
  final String? kapak; // kapak fotoğrafı olarak kullanılacak durak (boşsa ilk durak)

  const GeziPlani({
    required this.id,
    required this.baslik,
    required this.sehir,
    required this.kategori,
    required this.baslangic,
    required this.bitis,
    required this.notlar,
    required this.durakIdleri,
    this.kapak,
  });

  bool get tarihli => baslangic != null && bitis != null;
  int get gunSayisi => tarihli ? bitis!.difference(baslangic!).inDays + 1 : 0;
  String? get kapakMekanId => kapak ?? (durakIdleri.isEmpty ? null : durakIdleri.first);

  GeziPlani kopya({
    String? baslik,
    String? sehir,
    String? kategori,
    DateTime? baslangic,
    DateTime? bitis,
    bool tarihiSil = false,
    String? notlar,
    List<String>? durakIdleri,
  }) =>
      GeziPlani(
        id: id,
        baslik: baslik ?? this.baslik,
        sehir: sehir ?? this.sehir,
        kategori: kategori ?? this.kategori,
        baslangic: tarihiSil ? null : (baslangic ?? this.baslangic),
        bitis: tarihiSil ? null : (bitis ?? this.bitis),
        notlar: notlar ?? this.notlar,
        durakIdleri: durakIdleri ?? this.durakIdleri,
        kapak: kapak,
      );
}

class Yorum {
  final int id;
  final int kullaniciId;
  final String kullaniciAdi;
  final String mekanId;
  final int puan;
  final String metin;
  final Uint8List? foto; // fotoğraf baytları (SQLite'ta BLOB)
  final DateTime tarih;

  const Yorum({
    required this.id,
    required this.kullaniciId,
    required this.kullaniciAdi,
    required this.mekanId,
    required this.puan,
    required this.metin,
    required this.foto,
    required this.tarih,
  });
}
