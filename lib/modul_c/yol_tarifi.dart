import 'package:url_launcher/url_launcher.dart';

// MODÜL C - Yol tarifi
//
// Google Maps'in herkese açık "Maps URLs" adresi kullanılıyor; telefonda
// Google Maps uygulaması varsa orada, yoksa tarayıcıda açılıyor.
// Bu yöntem API anahtarı ve ücret gerektirmiyor.
// Belge: https://developers.google.com/maps/documentation/urls/get-started
Uri yolTarifiAdresi({
  required ({double enlem, double boylam}) hedef,
  ({double enlem, double boylam})? baslangic,
  List<({double enlem, double boylam})> araDuraklar = const [],
  String ulasim = 'driving',
}) {
  String nokta(({double enlem, double boylam}) n) => '${n.enlem},${n.boylam}';
  return Uri.https('www.google.com', '/maps/dir/', {
    'api': '1',
    if (baslangic != null) 'origin': nokta(baslangic),
    'destination': nokta(hedef),
    if (araDuraklar.isNotEmpty) 'waypoints': araDuraklar.map(nokta).join('|'),
    'travelmode': ulasim,
  });
}

Future<bool> yolTarifiAc({
  required ({double enlem, double boylam}) hedef,
  ({double enlem, double boylam})? baslangic,
  List<({double enlem, double boylam})> araDuraklar = const [],
  String ulasim = 'driving',
}) {
  return launchUrl(
    yolTarifiAdresi(hedef: hedef, baslangic: baslangic, araDuraklar: araDuraklar, ulasim: ulasim),
    mode: LaunchMode.externalApplication,
  );
}
