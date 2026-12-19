// Formlarda kullanılan kontrol (validasyon) kuralları.
// Her fonksiyon değer doğruysa null, hatalıysa hata mesajı döndürür;
// TextFormField'ın validator parametresine doğrudan verilebiliyor.
class Dogrulayicilar {
  static final _epostaKalibi = RegExp(r'^[\w.+-]+@[\w-]+\.[\w.-]+$');

  static String? ad(String? deger) {
    final v = deger?.trim() ?? '';
    if (v.isEmpty) return 'Ad soyad boş olamaz';
    if (v.length < 3) return 'En az 3 karakter girin';
    if (v.length > 40) return 'En fazla 40 karakter olabilir';
    return null;
  }

  static String? eposta(String? deger) {
    final v = deger?.trim() ?? '';
    if (v.isEmpty) return 'E-posta boş olamaz';
    if (!_epostaKalibi.hasMatch(v)) return 'Geçerli bir e-posta girin';
    return null;
  }

  // Kayıt şifresi: en az 8 karakter, en az bir harf ve bir rakam; çok bilinen
  // şifreler ve e-postanın kendisi kabul edilmez
  static const _yaygin = {
    '12345678', '123456789', '1234567890', 'password', 'password1', 'qwerty123', 'qwertyuiop',
    'abc12345', 'asdf1234', '11111111', '00000000', 'sifre123', 'şifre123', 'parola123', 'galatasaray1',
    'fenerbahce1', 'besiktas1', 'cepterota1', 'istanbul34', 'ankara06',
  };

  static String? yeniSifre(String? deger, {String? eposta}) {
    final v = deger ?? '';
    if (v.isEmpty) return 'Şifre boş olamaz';
    if (v.length < 8) return 'Şifre en az 8 karakter olmalı';
    if (v.length > 64) return 'Şifre en fazla 64 karakter olabilir';
    if (!RegExp(r'[A-Za-zÇĞİÖŞÜçğıöşü]').hasMatch(v)) return 'En az bir harf içermeli';
    if (!RegExp(r'\d').hasMatch(v)) return 'En az bir rakam içermeli';
    if (_yaygin.contains(v.toLowerCase())) return 'Bu şifre çok yaygın; tahmin edilmesi zor bir şifre seç';
    final kullanici = (eposta ?? '').split('@').first.toLowerCase();
    if (kullanici.length >= 4 && v.toLowerCase().contains(kullanici)) return 'Şifre e-posta adını içermemeli';
    return null;
  }

  // 0: geçersiz, 1 zayıf … 4 güçlü (uzunluk ve karakter çeşitliliği)
  static int sifrePuani(String v) {
    if (yeniSifre(v) != null) return v.isEmpty ? 0 : 1;
    var p = 1;
    if (v.length >= 10) p++;
    if (RegExp(r'[A-ZÇĞİÖŞÜ]').hasMatch(v) && RegExp(r'[a-zçğıöşü]').hasMatch(v)) p++;
    if (RegExp(r'[^A-Za-z0-9ÇĞİÖŞÜçğıöşü]').hasMatch(v)) p++;
    return p.clamp(1, 4);
  }

  static String? girisSifresi(String? deger) {
    if (deger == null || deger.isEmpty) return 'Şifre boş olamaz';
    return null;
  }

  static String? sifreTekrari(String? deger, String sifre) {
    if (deger == null || deger.isEmpty) return 'Şifreyi tekrar girin';
    if (deger != sifre) return 'Şifreler eşleşmiyor';
    return null;
  }

  static String? geziBasligi(String? deger) {
    final v = deger?.trim() ?? '';
    if (v.isEmpty) return 'Gezi başlığı boş olamaz';
    if (v.length < 3) return 'En az 3 karakter girin';
    if (v.length > 40) return 'En fazla 40 karakter olabilir';
    return null;
  }

  static String? tarihAraligi(DateTime? baslangic, DateTime? bitis) {
    if (baslangic == null || bitis == null) return 'Lütfen tarih aralığı seçin';
    if (bitis.isBefore(baslangic)) return 'Bitiş başlangıçtan önce olamaz';
    if (bitis.difference(baslangic).inDays > 60) return 'Gezi en fazla 60 gün olabilir';
    return null;
  }

  static String? yorum(String? deger) {
    final v = deger?.trim() ?? '';
    if (v.isEmpty) return 'Yorum boş olamaz';
    if (v.length < 10) return 'Yorum en az 10 karakter olmalı';
    if (v.length > 500) return 'Yorum en fazla 500 karakter olabilir';
    return null;
  }

  static String? puan(int puan) {
    if (puan < 1 || puan > 5) return 'Lütfen 1-5 arası puan verin';
    return null;
  }
}
