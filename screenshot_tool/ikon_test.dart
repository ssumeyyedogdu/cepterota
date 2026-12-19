// Uygulama ikonunu (1024x1024 PNG) üreten yardımcı test.
// Çalıştırma: flutter test screenshot_tool/ikon_test.dart --update-goldens
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _font() async {
  final yol = '${Platform.environment['FLUTTER_ROOT']}/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf';
  final l = FontLoader('MaterialIcons')..addFont(Future.value(ByteData.view(File(yol).readAsBytesSync().buffer)));
  await l.load();
}

Widget _ikon({required bool arkaPlan}) => Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        color: arkaPlan ? const Color(0xFF0D0D12) : const Color(0x00000000),
        alignment: Alignment.center,
        child: Icon(Icons.route, size: arkaPlan ? 640 : 480, color: const Color(0xFFA27BFF)),
      ),
    );

void main() {
  testWidgets('ikon', (tester) async {
    await tester.runAsync(_font);
    tester.view.physicalSize = const Size(1024, 1024);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(RepaintBoundary(child: _ikon(arkaPlan: true)));
    await expectLater(find.byType(RepaintBoundary).first, matchesGoldenFile('../assets/ikon/ikon.png'));
    await tester.pumpWidget(RepaintBoundary(child: _ikon(arkaPlan: false)));
    await expectLater(find.byType(RepaintBoundary).first, matchesGoldenFile('../assets/ikon/ikon_on.png'));
  });
}
