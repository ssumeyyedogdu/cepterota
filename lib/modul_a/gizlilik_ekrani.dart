import 'package:flutter/material.dart';

import '../ortak/bilesenler.dart';

// MODÜL A (Neşe Şeker) - Gizlilik politikası
// Play Store, konum ve kamera kullanan uygulamalardan gizlilik politikası istiyor.
class GizlilikEkrani extends StatelessWidget {
  const GizlilikEkrani({super.key});

  static const bolumler = [
    (
      'Hangi verileri topluyoruz?',
      'Hesap oluşturduğunuzda adınız, e-posta adresiniz ve şifrenizin geri çözülemeyen '
          'özeti; ayrıca oluşturduğunuz gezi planları, favorileriniz ve yazdığınız yorumlar '
          've eklediğiniz fotoğraflar saklanır.'
    ),
    (
      'Veriler nerede saklanıyor?',
      'Gezileriniz, favorileriniz, yorumlarınız ve bütçeniz yalnızca bu cihazdaki veritabanında tutulur. '
          'Hesabınızı korumak için yalnızca adınız, e-posta adresiniz ve şifreniz Google Firebase '
          'Authentication servisine gönderilir; e-postanın size ait olduğu doğrulama bağlantısıyla '
          'kontrol edilir. CepteROTA verilerinizi satmaz veya üçüncü kişilerle paylaşmaz.'
    ),
    (
      'Konum',
      'Konumunuz yalnızca siz "GPS Al", "Konumum" dediğinizde ya da Yakınımda ekranı açıkken, '
          'mesafeleri hesaplamak için alınır. Yakınımda ekranından çıkınca takip durur; arka planda '
          'konum takibi yapılmaz. Son konumunuz mesafeleri hızlı göstermek için yalnızca bu cihazda '
          '24 saat saklanır, hiçbir yere gönderilmez.'
    ),
    (
      'Kamera ve fotoğraflar',
      'Kamera veya galeri yalnızca bir yoruma fotoğraf eklemek istediğinizde, sizin '
          'onayınızla açılır. Seçtiğiniz fotoğraf sadece bu cihazda saklanır.'
    ),
    (
      'Harita ve yol tarifi',
      'Harita görünümü Google Maps tarafından sağlanır. "Yol Tarifi Al" dediğinizde Google '
          'Maps uygulaması açılır; bu hizmetlerin kullanımı Google\'ın gizlilik politikasına tabidir.'
    ),
    (
      'Verilerinizi silme',
      'Profil ekranındaki "Hesabımı ve verilerimi sil" seçeneği ile hesabınızı ve size ait '
          'bütün verileri kalıcı olarak silebilirsiniz. Uygulamayı kaldırmak da tüm verileri siler.'
    ),
    (
      'İletişim',
      'Sorularınız için Google Play mağaza sayfasındaki geliştirici iletişim adresini kullanabilirsiniz.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final r = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Gizlilik politikası')),
      body: SafeArea(
        child: ortalanmis(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              for (final (baslik, metin) in bolumler) ...[
                Text(baslik,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 6),
                Text(metin, style: TextStyle(height: 1.55, color: r.onSurface)),
                const SizedBox(height: 18),
              ],
              Text('Son güncelleme: Aralık 2026', style: TextStyle(color: r.onSurfaceVariant)),
            ],
          ),
        ),
      ),
    );
  }
}
