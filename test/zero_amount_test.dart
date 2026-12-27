// Nothing reads as nothing.
//
// Ruled Dec 27, 2026: an amount that is zero reads «لا شيء», not «٠.٠٠». The
// decimals rule is not touched by it - every figure with a value still writes
// its two decimals, which he ruled twice (20 and 22 December) and which the
// record keeps. So both halves are pinned here: the zero word, and a whole
// amount that still carries its .00.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expensy/theme/app_theme.dart';
import 'package:expensy/theme/ember.dart';
import 'package:expensy/utils/numerals.dart';
import 'package:expensy/utils/service_localizations.dart';


void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  tearDown(() {
    ServiceLocalizations.setLanguageCode('en');
    Numerals.setStyle(null);
  });

  test('a zero amount reads the word, in both languages', () {
    ServiceLocalizations.setLanguageCode('ar');
    expect(formatAmount(0, 'EGP'), 'لا شيء');
    expect(signedAmount(0, 'EGP', '-'), 'لا شيء',
        reason: 'nothing takes no sign');

    ServiceLocalizations.setLanguageCode('en');
    expect(formatAmount(0, 'EGP'), 'Nothing');
    expect(signedAmount(0, 'EGP', '-'), 'Nothing');
  });

  test('the word follows the language, not the numeral set', () {
    // A display setting that unifies every figure to 123 does not turn his
    // language off: zero still reads in his words.
    ServiceLocalizations.setLanguageCode('ar');
    Numerals.setStyle('latin');
    expect(formatAmount(0, 'EGP'), 'لا شيء');

    ServiceLocalizations.setLanguageCode('en');
    Numerals.setStyle('latin');
    expect(formatAmount(0, 'EGP'), 'Nothing');
  });

  test('what rounds to nothing is nothing; a cent is not', () {
    ServiceLocalizations.setLanguageCode('en');
    expect(formatAmount(0.004, 'EGP'), 'Nothing');
    expect(formatAmount(0.01, 'EGP'), contains('0.01'));
    expect(formatAmount(-0.001, 'EGP'), 'Nothing');
  });

  test('a whole amount still writes its decimals, in both languages', () {
    // The half he ruled twice and that this round does not touch.
    ServiceLocalizations.setLanguageCode('en');
    expect(formatAmount(800, 'EGP'), contains('800.00'));
    expect(formatAmount(3000, 'EGP'), contains('3,000.00'));

    ServiceLocalizations.setLanguageCode('ar');
    final arabic = formatAmount(800, 'EGP');
    expect(arabic, isNot('لا شيء'));
    expect(arabic.contains('\u0660'), isTrue,
        reason: 'Arabic writes Arabic-Indic digits: $arabic');
  });

  test('a figure with no currency reads the word too', () {
    ServiceLocalizations.setLanguageCode('en');
    expect(moneyFigure(0), 'Nothing');
    ServiceLocalizations.setLanguageCode('ar');
    expect(moneyFigure(0), 'لا شيء');
  });

  for (final tag in const ['en', 'ar']) {
    testWidgets('a money widget draws the word without a fraction ($tag)',
        (tester) async {
      ServiceLocalizations.setLanguageCode(tag);
      final shown = formatAmount(0, 'EGP');
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Center(
            child: EmberMoney(shown, variant: EmberMoneyVariant.hero),
          ),
        ),
      ));
      // The widget splits a figure from its fraction; the word has neither, so
      // it must come through whole rather than sliced at a dot it does not have.
      expect(find.textContaining(tag == 'ar' ? 'لا شيء' : 'Nothing'),
          findsOneWidget);
      expect(find.textContaining('.'), findsNothing,
          reason: 'no fraction is drawn beside the word');
    });
  }
}
