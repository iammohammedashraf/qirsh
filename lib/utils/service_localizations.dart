// lib/utils/service_localizations.dart
import 'dart:ui';
import 'package:intl/intl.dart';

import 'numerals.dart';
import '../l10n/app_localizations.dart';

/// Provides synchronized [AppLocalizations] and [Intl.defaultLocale] for
/// services, providers, and non-widget helpers without needing a [BuildContext].
class ServiceLocalizations {
  ServiceLocalizations._();

  static String _languageCode = 'system';

  /// Every language the app ships, in the order the picker lists them.
  static const Set<String> supportedLanguageCodes = _supportedCodes;

  static const Set<String> _supportedCodes = {
    'ar',
    'en',
  };

  /// Updates the active language code and keeps [Intl.defaultLocale] aligned.
  static void setLanguageCode(String code) {
    _languageCode = code.trim().isEmpty ? 'system' : code.trim();
    Intl.defaultLocale = effectiveLanguageCode;
    Numerals.setLanguageCode(effectiveLanguageCode);
  }

  /// Resolves the effective two-letter ISO language code.
  static String get effectiveLanguageCode {
    if (_languageCode != 'system' && _supportedCodes.contains(_languageCode)) {
      return _languageCode;
    }
    final platformLang = PlatformDispatcher.instance.locale.languageCode;
    if (_supportedCodes.contains(platformLang)) {
      return platformLang;
    }
    return 'en';
  }

  /// The locale to hand Flutter for a saved code, or null to follow the device.
  ///
  /// A saved code the app no longer ships resolves through
  /// [effectiveLanguageCode] instead of being passed through raw: a raw 'de' is
  /// not in `supportedLocales`, and Flutter's resolution then takes the first
  /// supported locale, which is Arabic - a reader who once chose German would
  /// open the app in a language he never picked.
  static Locale? localeFor(String code) {
    if (code == 'system') return null;
    // A code the app ships is used as given: the argument decides, not whatever
    // the service was last set to, so the answer does not depend on call order.
    // Only a code that is no longer shipped falls through to the effective one.
    return Locale(_supportedCodes.contains(code) ? code : effectiveLanguageCode);
  }

  /// Returns the [AppLocalizations] instance for the active language.
  static AppLocalizations get current =>
      lookupAppLocalizations(Locale(effectiveLanguageCode));
}
