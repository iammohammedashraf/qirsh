import 'package:expensy/widgets/home/home_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:expensy/widgets/home/home_dashboard_text.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/utils/numerals.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('layout parsing drops unknown ids, duplicates and illegal sizes', () {
    final l = parseHomeLayout(
        ['debts:s', 'debts:l', 'bogus:m', 'netWorth:s', 'cards:m']);
    expect(l.map((e) => e.id).toList(), ['debts', 'netWorth', 'cards']);
    expect(l[0].size, HomeSize.s);
    expect(l[1].size, HomeSize.l); // netWorth only supports full width
    expect(l[2].size, HomeSize.m);
  });

  test('empty layout falls back to the default; none-token yields empty', () {
    expect(parseHomeLayout([]).length, kDefaultHomeLayout.length);
    expect(parseHomeLayout(['none:l']), isEmpty);
    expect(parseHomeLayout([]).any((e) => e.id == 'cards'), isFalse);
  });

  testWidgets('the empty budgets value reads in the app language', (tester) async {
    late String ar;
    late String en;
    // The value is a record key now, not a word the substring table translates:
    // it reads from AppLocalizations, so the test loads the real delegates the
    // app loads rather than the default widget ones alone.
    await tester.pumpWidget(Column(children: [
      Localizations(
        locale: const Locale('ar'),
        delegates: AppLocalizations.localizationsDelegates,
        child: Builder(builder: (c) {
          ar = budgetsEmptyValue(c);
          return const SizedBox();
        }),
      ),
      Localizations(
        locale: const Locale('en'),
        delegates: AppLocalizations.localizationsDelegates,
        child: Builder(builder: (c) {
          en = budgetsEmptyValue(c);
          return const SizedBox();
        }),
      ),
    ]));
    // The card's value, not only its subtitle: this is the word that stayed
    // Latin on an Arabic Home while every card around it read «لا شيء».
    expect(ar, 'لا شيء');
    expect(en, 'None');
  });

  testWidgets('the payments tile subtitle comes from the record, not a table',
      (tester) async {
    late String ar;
    late String en;
    Widget at(Locale locale, void Function(String) keep) => Localizations(
          locale: locale,
          delegates: AppLocalizations.localizationsDelegates,
          child: Builder(builder: (c) {
            keep(AppLocalizations.of(c)!
                .home_paymentsNext(2, Numerals.count(2), 'Rent'));
            return const SizedBox();
          }),
        );
    await tester.pumpWidget(Column(children: [
      at(const Locale('ar'), (v) => ar = v),
      at(const Locale('en'), (v) => en = v),
    ]));
    // English is unchanged from what the substitution table used to produce.
    expect(en, '2 payments · next Rent');
    // Arabic is the record's own dual, not a word swapped inside an English
    // sentence: the table used to leave «دفعات» here whatever the count was.
    expect(ar.contains('دفعتان'), isTrue);
    expect(ar.contains('Rent'), isTrue);
  });
}
