// A reader who had picked one of the ten languages the app used to offer keeps
// that code in his settings. It is no longer shipped, so it has to resolve to a
// language the app actually has - and not to the first supported locale by
// accident, which is Arabic.
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/utils/service_localizations.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => ServiceLocalizations.setLanguageCode('system'));

  test('a saved code the app no longer ships resolves to a shipped one', () {
    for (final gone in [
      'de', 'fr', 'es', 'hi', 'bn', 'pt', 'zh', 'ja', 'ru', 'it',
    ]) {
      ServiceLocalizations.setLanguageCode(gone);
      final resolved = ServiceLocalizations.effectiveLanguageCode;
      expect(['ar', 'en'], contains(resolved),
          reason: '$gone is no longer shipped, so it resolves to one that is');
      expect(resolved, isNot('ar'),
          reason: 'the platform here is not Arabic, so landing on the first '
              'supported locale would be the bug, not the fix');
    }
  });

  test('the raw code is the trap, and localeFor is what avoids it', () {
    // Passing the saved code straight to Flutter takes the first supported
    // locale - Arabic - for a reader who chose German. That is the bug this
    // guards, so the test states it rather than describing it.
    expect(
        basicLocaleListResolution(
                [const Locale('de')], AppLocalizations.supportedLocales)
            .languageCode,
        'ar');
    expect(ServiceLocalizations.localeFor('de')!.languageCode, isNot('ar'));
    expect(ServiceLocalizations.localeFor('de')!.languageCode, 'en');
    expect(ServiceLocalizations.localeFor('system'), isNull);
  });

  test('a shipped code still resolves to itself', () {
    ServiceLocalizations.setLanguageCode('ar');
    expect(ServiceLocalizations.effectiveLanguageCode, 'ar');
    ServiceLocalizations.setLanguageCode('en');
    expect(ServiceLocalizations.effectiveLanguageCode, 'en');
  });

  test('localeFor answers from its argument, not from the current state', () {
    ServiceLocalizations.setLanguageCode('ar');
    expect(ServiceLocalizations.localeFor('en')!.languageCode, 'en',
        reason: 'a shipped code is used as given, whatever the service holds');
    expect(ServiceLocalizations.localeFor('ar')!.languageCode, 'ar');
  });
}
