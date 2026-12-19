import 'package:path/path.dart' as yol;
import 'package:sqflite/sqflite.dart';

// ORTAK ÇEKİRDEK - SQLite veritabanı
//
// Uygulama açılırken veritabanı bir kez açılıyor ve tablolar yoksa
// oluşturuluyor. Her modül kendi tablosuna kendi "depo" sınıfıyla
// erişiyor (KullaniciDeposu, GeziDeposu, YorumDeposu, FavoriDeposu).
class Veritabani {
  static const _surum = 5;
  static Database? _db;

  static Database get db {
    final d = _db;
    if (d == null) throw StateError('Veritabanı henüz açılmadı');
    return d;
  }

  // dosyaYolu testlerde ':memory:' (bellekte geçici veritabanı) verilebiliyor
  static Future<void> ac({String? dosyaYolu}) async {
    if (_db != null) return;
    final hedef = dosyaYolu ?? yol.join(await getDatabasesPath(), 'cepterota.db');
    _db = await openDatabase(
      hedef,
      version: _surum,
      onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
      onCreate: _tablolariOlustur,
      onUpgrade: (db, eski, yeni) async {
        // 2. sürüm: gezilere kapak fotoğrafı sütunu eklendi
        if (eski < 2) await db.execute('ALTER TABLE geziler ADD COLUMN kapak TEXT');
        // 3. sürüm: gezi bütçesi ve harcamalar
        if (eski < 3) await _butceTablolari(db);
        // 4. sürüm: 81 il canlı veri önbelleği
        if (eski < 4) await _onbellekTablosu(db);
        // 5. sürüm: e-posta doğrulaması (eski hesaplar doğrulanmamış sayılır)
        if (eski < 5) await db.execute('ALTER TABLE kullanicilar ADD COLUMN dogrulandi INTEGER NOT NULL DEFAULT 0');
      },
    );
  }

  static Future<void> kapat() async {
    await _db?.close();
    _db = null;
  }

  // OpenStreetMap'ten canlı yenilenen il verileri (internetsiz de açılsın)
  static Future<void> _onbellekTablosu(Database db) => db.execute('''
      CREATE TABLE IF NOT EXISTS canli_onbellek (
        anahtar TEXT PRIMARY KEY,
        veri TEXT NOT NULL,
        zaman TEXT NOT NULL
      )''');

  static Future<void> _tablolariOlustur(Database db, int surum) async {
    await db.execute('''
      CREATE TABLE kullanicilar (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        ad TEXT NOT NULL,
        eposta TEXT NOT NULL UNIQUE,
        sifre_ozeti TEXT NOT NULL,
        tuz TEXT NOT NULL,
        olusturma TEXT NOT NULL,
        dogrulandi INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('''
      CREATE TABLE favoriler (
        kullanici_id INTEGER NOT NULL,
        mekan_id TEXT NOT NULL,
        eklenme TEXT NOT NULL,
        PRIMARY KEY (kullanici_id, mekan_id)
      )''');
    await db.execute('''
      CREATE TABLE geziler (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kullanici_id INTEGER NOT NULL,
        baslik TEXT NOT NULL,
        sehir TEXT NOT NULL,
        kategori TEXT NOT NULL,
        baslangic TEXT NOT NULL,
        bitis TEXT NOT NULL,
        notlar TEXT NOT NULL DEFAULT '',
        kapak TEXT
      )''');
    await db.execute('''
      CREATE TABLE gezi_duraklari (
        gezi_id INTEGER NOT NULL REFERENCES geziler(id) ON DELETE CASCADE,
        mekan_id TEXT NOT NULL,
        sira INTEGER NOT NULL,
        PRIMARY KEY (gezi_id, mekan_id)
      )''');
    await db.execute('''
      CREATE TABLE yorumlar (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kullanici_id INTEGER NOT NULL,
        kullanici_adi TEXT NOT NULL,
        mekan_id TEXT NOT NULL,
        puan INTEGER NOT NULL CHECK (puan BETWEEN 1 AND 5),
        metin TEXT NOT NULL,
        foto BLOB,
        tarih TEXT NOT NULL
      )''');
    await db.execute('CREATE INDEX yorum_mekan ON yorumlar(mekan_id)');
    await _butceTablolari(db);
    await _onbellekTablosu(db);
  }

  // Bütçe modülü: her gezinin bir bütçesi (toplam, kişi sayısı, kategori
  // tahminleri JSON olarak) ve gerçekleşen harcamaları var.
  static Future<void> _butceTablolari(Database db) async {
    await db.execute('''
      CREATE TABLE butceler (
        gezi_id INTEGER PRIMARY KEY REFERENCES geziler(id) ON DELETE CASCADE,
        toplam REAL NOT NULL,
        kisi INTEGER NOT NULL DEFAULT 1,
        tahmin TEXT NOT NULL DEFAULT '{}'
      )''');
    await db.execute('''
      CREATE TABLE harcamalar (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        gezi_id INTEGER NOT NULL REFERENCES geziler(id) ON DELETE CASCADE,
        kategori TEXT NOT NULL,
        tutar REAL NOT NULL CHECK (tutar > 0),
        aciklama TEXT NOT NULL DEFAULT '',
        tarih TEXT NOT NULL
      )''');
    await db.execute('CREATE INDEX harcama_gezi ON harcamalar(gezi_id)');
  }
}
