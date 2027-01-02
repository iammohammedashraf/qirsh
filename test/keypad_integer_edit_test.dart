// The keypad edits an amount that is already there.
//
// It used to append at the very end of the text, which is the fraction on any
// amount the app had prefilled: 100.00 plus a 9 became 100.009, and the only
// way to change the figure was to hold backspace until it read 0.00. A digit
// now goes into the integer part, the fraction stays where it is and keeps two
// digits, and backspace backs out of the integer part.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/widgets/app_numeric_keypad.dart';

import 'support/test_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<void> pump(WidgetTester tester, TextEditingController c) async {
    await tester.pumpWidget(MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('en'),
      theme: testTheme(surface: TestSurface.dark),
      home: Scaffold(
        body: Column(
          children: [
            TextField(controller: c, readOnly: true),
            AppNumericKeypad(controller: c, ember: true),
          ],
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    if (key == '⌫') {
      await tester.tap(find.byIcon(Icons.backspace_outlined).last);
    } else {
      await tester.tap(find.text(key).last);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('a digit goes into the integer part, not the fraction',
      (tester) async {
    final c = TextEditingController(text: '100.00');
    addTearDown(c.dispose);
    await pump(tester, c);

    await tapKey(tester, '9');
    expect(c.text, '1,009.00',
        reason: 'the digit landed in the fraction instead of the figure');

    await tapKey(tester, '9');
    expect(c.text, '10,099.00');

    await tapKey(tester, '⌫');
    expect(c.text, '1,009.00',
        reason: 'backspace ate the fraction instead of the figure');
  });

  testWidgets('the fraction keeps two digits', (tester) async {
    final c = TextEditingController(text: '100.00');
    addTearDown(c.dispose);
    await pump(tester, c);

    await tapKey(tester, '.');
    expect(c.text, '100.00',
        reason: 'a third decimal digit is a keystroke the figure cannot show');
  });

  testWidgets('a fraction he starts takes his digits, up to two',
      (tester) async {
    final c = TextEditingController(text: '');
    addTearDown(c.dispose);
    await pump(tester, c);
    for (final k in ['1', '0', '0', '.', '5', '0']) {
      await tapKey(tester, k);
    }
    expect(c.text, '100.50',
        reason: 'the fraction could not be typed at all');
  });

  testWidgets('an empty field still types a plain figure', (tester) async {
    final c = TextEditingController(text: '');
    addTearDown(c.dispose);
    await pump(tester, c);

    for (final k in ['4', '2', '0', '0']) {
      await tapKey(tester, k);
    }
    expect(c.text, '4,200');
  });
}
