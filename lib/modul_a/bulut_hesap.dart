import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import 'kullanici_deposu.dart' show HesapHatasi;

// MODÜL A - E-posta doğrulaması (Firebase Authentication)
//
// Hesap açılırken e-posta adresine Firebase bir doğrulama bağlantısı
// gönderir. Bağlantıya tıklanmadan hesap kullanılamaz; böylece başkasının
// e-postasıyla hesap açılamaz. Şifre sıfırlama bağlantısı da buradan gider.
// Şifreyi Firebase saklar (uygulama sunucusu yok). Gezi, favori ve yorumlar
// yine yalnızca telefondaki veritabanında kalır.
//
// Firebase projesi ayarlanmamışsa (android/app/google-services.json yoksa)
// [hazir] false olur ve yeni hesap açılamaz; örnek hesap ve misafir girişi
// çalışmaya devam eder.
class BulutHesap {
  static bool hazir = false;

  static Future<void> baslat() async {
    try {
      await Firebase.initializeApp();
      await FirebaseAuth.instance.setLanguageCode('tr'); // e-postalar Türkçe gider
      hazir = true;
    } catch (_) {
      hazir = false;
    }
  }

  static FirebaseAuth get _auth => FirebaseAuth.instance;

  static void _hazirMi() {
    if (!hazir) {
      throw const HesapHatasi('E-posta doğrulama servisi bu sürümde ayarlı değil. '
          'Örnek hesapla ya da hesapsız devam edebilirsin.');
    }
  }

  // Hesap aç ve doğrulama e-postası gönder
  static Future<void> kayit(String ad, String eposta, String sifre) async {
    _hazirMi();
    try {
      final k = await _auth.createUserWithEmailAndPassword(email: eposta, password: sifre);
      await k.user?.updateDisplayName(ad);
      await k.user?.sendEmailVerification();
    } on FirebaseAuthException catch (h) {
      throw HesapHatasi(_mesaj(h));
    }
  }

  // Giriş: şifre doğruysa e-postanın doğrulanıp doğrulanmadığını döndürür
  static Future<bool> giris(String eposta, String sifre) async {
    _hazirMi();
    try {
      final k = await _auth.signInWithEmailAndPassword(email: eposta, password: sifre);
      await k.user?.reload();
      return _auth.currentUser?.emailVerified ?? false;
    } on FirebaseAuthException catch (h) {
      throw HesapHatasi(_mesaj(h));
    }
  }

  // Eski (doğrulanmamış) yerel hesap: Firebase'de yoksa açılır ve doğrulama
  // e-postası gider; varsa girilir. (E-posta numaralandırma koruması açıkken
  // Firebase "kullanıcı yok" demediği için önce açmayı deneriz.)
  static Future<bool> girisYaDaAc(String ad, String eposta, String sifre) async {
    _hazirMi();
    try {
      final k = await _auth.createUserWithEmailAndPassword(email: eposta, password: sifre);
      await k.user?.updateDisplayName(ad);
      await k.user?.sendEmailVerification();
      return false;
    } on FirebaseAuthException catch (h) {
      if (h.code != 'email-already-in-use') throw HesapHatasi(_mesaj(h));
    }
    return giris(eposta, sifre);
  }

  static Future<bool> dogrulandiMi() async {
    if (!hazir) return false;
    final u = _auth.currentUser;
    if (u == null) return false;
    try {
      await u.reload();
    } catch (_) {}
    return _auth.currentUser?.emailVerified ?? false;
  }

  static Future<void> tekrarGonder() async {
    _hazirMi();
    try {
      await _auth.currentUser?.sendEmailVerification();
    } on FirebaseAuthException catch (h) {
      throw HesapHatasi(_mesaj(h));
    }
  }

  static Future<void> sifreSifirla(String eposta) async {
    _hazirMi();
    try {
      await _auth.sendPasswordResetEmail(email: eposta);
    } on FirebaseAuthException catch (h) {
      // Hesabın var olup olmadığı açığa vurulmasın
      if (h.code == 'user-not-found' || h.code == 'invalid-email') return;
      throw HesapHatasi(_mesaj(h));
    }
  }

  static Future<void> sifreDegistir(String eposta, String eski, String yeni) async {
    if (!hazir || _auth.currentUser == null) return;
    try {
      await _auth.currentUser!
          .reauthenticateWithCredential(EmailAuthProvider.credential(email: eposta, password: eski));
      await _auth.currentUser!.updatePassword(yeni);
    } on FirebaseAuthException catch (h) {
      throw HesapHatasi(_mesaj(h));
    }
  }

  // Doğrulanmamış hesabı vazgeçince sil (e-posta başkasınınsa kayıt kalmasın)
  static Future<void> dogrulanmamisiSil() async {
    if (!hazir) return;
    final u = _auth.currentUser;
    if (u != null && !u.emailVerified) {
      try {
        await u.delete();
      } catch (_) {}
    }
    await cikis();
  }

  static Future<void> hesabiSil() async {
    if (!hazir) return;
    try {
      await _auth.currentUser?.delete();
    } catch (_) {}
    await cikis();
  }

  static Future<void> cikis() async {
    if (!hazir) return;
    try {
      await _auth.signOut();
    } catch (_) {}
  }

  static String _mesaj(FirebaseAuthException h) => switch (h.code) {
        'email-already-in-use' => 'Bu e-posta ile zaten bir hesap var. Giriş yapmayı dene.',
        'invalid-email' => 'Geçerli bir e-posta girin',
        'weak-password' => 'Şifre çok zayıf; daha uzun ve tahmin edilmesi zor bir şifre seç',
        'user-not-found' => 'E-posta veya şifre hatalı',
        'wrong-password' || 'invalid-credential' || 'INVALID_LOGIN_CREDENTIALS' => 'E-posta veya şifre hatalı',
        'user-disabled' => 'Bu hesap kapatılmış',
        'too-many-requests' => 'Çok fazla deneme yapıldı. Biraz bekleyip tekrar dene.',
        'network-request-failed' => 'İnternet bağlantısı yok. Bağlanıp tekrar dene.',
        'requires-recent-login' => 'Güvenlik için çıkış yapıp tekrar giriş yapman gerekiyor',
        'operation-not-allowed' => 'E-posta ile giriş Firebase projesinde açık değil',
        _ => 'İşlem tamamlanamadı (${h.code})',
      };
}
