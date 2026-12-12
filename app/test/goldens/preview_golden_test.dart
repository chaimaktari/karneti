import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:karneti/core/l10n/gen/app_localizations.dart';
import 'package:karneti/core/theme/app_theme.dart';
import 'package:karneti/core/ui/design_preview.dart';
import 'package:material_ui/material_ui.dart';

Future<void> loadFonts() async {
  for (final (family, files) in [
    ('Lato', ['Lato-Regular.ttf', 'Lato-Bold.ttf']),
    ('NotoSansArabic', ['NotoSansArabic.ttf']),
  ]) {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(
        Future.value(
          ByteData.sublistView(File('assets/fonts/$f').readAsBytesSync()),
        ),
      );
    }
    await loader.load();
  }
}

void main() {
  setUpAll(loadFonts);
  // Goldens are host-dependent: generate/compare on the CI OS with --update-goldens.
  for (final width in [360.0, 390.0, 1024.0, 1440.0]) {
    for (final lang in ['fr', 'ar']) {
      testWidgets('design preview $lang ${width.toInt()}', (t) async {
        t.view.physicalSize = Size(width, 1400);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        await t.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: buildTheme(arabic: lang == 'ar'),
            locale: Locale(lang),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const DesignPreview(),
          ),
        );
        await t.pumpAndSettle();
        await expectLater(
          find.byType(DesignPreview),
          matchesGoldenFile('preview_${lang}_${width.toInt()}.png'),
        );
      });
    }
  }
}
