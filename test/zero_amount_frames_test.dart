// The frames for the zero round: what nothing looks like, in both languages.
//
// Same harness as the other render tests - the boundary is the root, the app
// inside it carries the localisation delegates and the locale - because a
// boundary that is not the root comes back the size of the text it wraps.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/theme/app_theme.dart';
import 'package:expensy/theme/ember.dart';
import 'package:expensy/utils/service_localizations.dart';

import 'support/capture.dart';
import 'support/test_theme.dart';

Widget _app(Locale locale, Widget child) => RepaintBoundary(
      key: shotKey,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        theme: testTheme(surface: TestSurface.light),
        home: child,
      ),
    );

/// One card, two figures: nothing, and a figure that still carries its decimals.
Widget _card(String currency) => Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(formatAmount(0, currency),
                style: const TextStyle(fontSize: 34)),
            const SizedBox(height: 18),
            Text(formatAmount(800, currency),
                style: const TextStyle(fontSize: 34)),
          ],
        ),
      ),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final tag in const ['en', 'ar']) {
    testWidgets('nothing and a whole amount, side by side ($tag)',
        (tester) async {
      await loadTestFonts();
      ServiceLocalizations.setLanguageCode(tag);
      tester.view.physicalSize = const Size(1170, 900);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(_app(Locale(tag), _card('EGP')));
      await settle(tester, steps: 6);

      await captureFrame(tester, 'zero_amount_$tag',
          onStage: find.text(formatAmount(0, 'EGP')));

      // The frame is only worth taking if it shows the two things this round is
      // about: nothing in his words, and a figure that still writes its decimals.
      expect(find.text(formatAmount(0, 'EGP')), findsOneWidget);
      expect(formatAmount(0, 'EGP'), tag == 'ar' ? 'لا شيء' : 'Nothing');
      // A whole amount still writes its decimals, in whichever digits the
      // language writes: ٨٠٠.٠٠ in Arabic, 800.00 in English.
      expect(formatAmount(800, 'EGP'),
          contains(tag == 'ar' ? '٨٠٠.٠٠' : '800.00'));
    });
  }
}
