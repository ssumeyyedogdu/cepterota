// CepteROTA uygulama ayarları
//
// GOOGLE MAPS ANAHTARI
// Google Cloud Console'dan "Maps SDK for Android" için aldığınız anahtarı
// aşağıdaki tırnakların arasına yapıştırın. Android derlemesi anahtarı
// buradan otomatik okur (android/app/build.gradle.kts).
// Anahtar boş bırakılırsa harita ekranı çevrimdışı Türkiye haritasına geçer.
const String googleMapsApiKey = '';

bool get googleMapsAnahtariVar => googleMapsApiKey.trim().isNotEmpty;

const String uygulamaAdi = 'CepteROTA';
const String uygulamaSurumu = '3.0.0';
