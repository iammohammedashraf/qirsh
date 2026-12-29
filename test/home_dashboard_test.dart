import 'package:expensy/widgets/home/home_dashboard.dart';
import 'package:flutter/material.dart';
import 'package:expensy/l10n/app_localizations.dart';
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

  testWidgets('the size chips say the record\'s words, not English literals',
      (tester) async {
    late String ar;
    late String en;
    Widget at(Locale locale, void Function(String, String, String) keep) =>
        Localizations(
          locale: locale,
          delegates: AppLocalizations.localizationsDelegates,
          child: Builder(builder: (c) {
            final l = AppLocalizations.of(c)!;
            keep(HomeSize.s.label(l), HomeSize.m.label(l), HomeSize.l.label(l));
            return const SizedBox();
          }),
        );
    await tester.pumpWidget(Column(children: [
      at(const Locale('ar'), (s, m, l) => ar = '$s|$m|$l'),
      at(const Locale('en'), (s, m, l) => en = '$s|$m|$l'),
    ]));
    expect(en, 'Small|Medium|Large');
    expect(ar, 'صغير|متوسط|كبير');
  });
}
