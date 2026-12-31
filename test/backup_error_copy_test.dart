// The backup errors are read by a person, in their own language. They used to
// be English literals thrown from the provider, so an Arabic-first app reported
// a failed import in English. Each one is an ARB string now, and this pins both
// wordings so a translation cannot drift into a friendlier sentence than the
// English it stands for.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:expensy/l10n/app_localizations.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final en = lookupAppLocalizations(const Locale('en'));
  final ar = lookupAppLocalizations(const Locale('ar'));

  // The English text is exactly what the provider threw before the strings
  // moved: an error is not the place to reword a sentence.
  final sentences = <String, String>{
    'password empty': en.backup_passwordEmpty,
    'self test': en.backup_errorSelfTestFailed,
    'key store': en.backup_errorKeyStoreFailed,
    'not a backup file': en.backup_errorNotBackupFile,
    'not a json object': en.backup_errorNotJsonObject,
    'no recognisable data': en.backup_errorNoQirshData,
    'selective full restore': en.backup_errorSelectiveFullRestore,
  };

  test('each backup error reads as the sentence it always did', () {
    expect(sentences['password empty'], 'Password cannot be empty');
    expect(sentences['self test'],
        'Encryption self-test verification failed');
    expect(sentences['key store'],
        'Failed to securely store encryption key in Android KeyStore');
    expect(sentences['not a backup file'],
        'Please select a valid .json or .enc Qirsh backup file.');
    expect(sentences['not a json object'],
        'Invalid backup file: top-level value is not a JSON object.');
    expect(sentences['no recognisable data'],
        'Invalid backup file: no recognisable Qirsh data found.');
    expect(sentences['selective full restore'],
        'Cannot perform Full Restore on a selective backup. Please use Selective Restore instead.');
  });

  test('the two stragglers say the same sentence they did', () {
    expect(en.backup_errorSchemaIncompatible,
        'Invalid backup file: schema incompatible.');
    expect(en.backup_errorNewerBackup('5', '4'),
        'Backup version 5 is newer than current app version (4).');
    expect(RegExp(r'[\u0600-\u06FF]').hasMatch(ar.backup_errorSchemaIncompatible),
        isTrue);
    final newer = ar.backup_errorNewerBackup('5', '4');
    expect(RegExp(r'[\u0600-\u06FF]').hasMatch(newer), isTrue,
        reason: 'the newer-backup error has no Arabic in it: $newer');
    expect(newer.contains('5') && newer.contains('4'), isTrue,
        reason: 'both version figures survive the translation: $newer');
  });

  test('every backup error has Arabic beside it, in Arabic letters', () {
    final arabic = <String, String>{
      'password empty': ar.backup_passwordEmpty,
      'self test': ar.backup_errorSelfTestFailed,
      'key store': ar.backup_errorKeyStoreFailed,
      'not a backup file': ar.backup_errorNotBackupFile,
      'not a json object': ar.backup_errorNotJsonObject,
      'no recognisable data': ar.backup_errorNoQirshData,
      'selective full restore': ar.backup_errorSelectiveFullRestore,
    };
    final arabicLetters = RegExp(r'[\u0600-\u06FF]');
    for (final entry in arabic.entries) {
      expect(arabicLetters.hasMatch(entry.value), isTrue,
          reason: '${entry.key} has no Arabic in it: ${entry.value}');
      expect(entry.value, isNot(sentences[entry.key]),
          reason: '${entry.key} was left in English');
    }
  });
}
