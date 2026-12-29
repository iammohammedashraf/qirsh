// An account and a card carry a name in each language, and the screen shows
// the one for the language it is in.
//
// He asked for the category rule to apply here too: the name is entered in the
// app's default language, English, with an optional Arabic name beside it, and
// the app shows the name in the UI language, falling back to the other when one
// is missing. Existing names stay as they are and read as the English name
// until he fills the other one in.
import 'package:flutter_test/flutter_test.dart';

import 'package:expensy/models/models.dart';
import 'package:expensy/utils/account_names.dart';

Account _account(String id, String name,
        {String nameAr = '', String? linkedAccountId, String type = 'bank'}) =>
    Account(
      id: id,
      name: name,
      nameAr: nameAr,
      type: type,
      balance: 0,
      colorValue: 0xFF1E88E5,
      linkedAccountId: linkedAccountId,
    );

void main() {
  test('an account keeps its Arabic name through the stored map', () {
    final a = _account('acc_cib', 'CIB', nameAr: 'البنك التجاري الدولي');
    final back = Account.fromMap(a.toMap());
    expect(back.name, 'CIB');
    expect(back.nameAr, 'البنك التجاري الدولي');
  });

  test('an account with no Arabic name reads as empty, not as null', () {
    final back = Account.fromMap(_account('acc_cash', 'Cash').toMap());
    expect(back.nameAr, '');
  });

  test('the name shown is the one for the language, falling back', () {
    final named = _account('acc_cib', 'CIB', nameAr: 'البنك التجاري الدولي');
    expect(named.nameIn('en'), 'CIB');
    expect(named.nameIn('ar'), 'البنك التجاري الدولي');

    // No Arabic name: Arabic falls back to the English one, which is never
    // empty, rather than drawing a blank row.
    final englishOnly = _account('acc_cash', 'Cash');
    expect(englishOnly.nameIn('ar'), 'Cash');
  });

  test('a card under its account is named in the language on screen', () {
    final parent = _account('acc_cib', 'CIB', nameAr: 'البنك التجاري الدولي');
    final card = _account('acc_cib_debit', 'CIB Debit', linkedAccountId: 'acc_cib',
        type: 'debit');
    final all = <Account>[parent, card];

    expect(accountDisplayName(card, all, languageCode: 'en'),
        'CIB Debit Card');
    expect(accountDisplayName(card, all, languageCode: 'ar'),
        'البنك التجاري الدولي Debit Card');
    expect(accountDisplayName(parent, all, languageCode: 'ar'),
        'البنك التجاري الدولي');
  });
}
