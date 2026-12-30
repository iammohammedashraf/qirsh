// The launch card draws what the app does, not the paperwork about it.
//
// A correction to an entry and a "what this build does not carry" line are
// audit lines: a reader scrolling the fixed list reads a correction as one more
// fix. They stay in the record, on the release page and in Settings > Changelog
// as a note block, and they are not rows on the card he sees on launch.
import 'package:drift/native.dart';
import 'package:expensy/changelog/record.dart';
import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/generated/changelog.g.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/changelog_screen.dart';
import 'package:expensy/screens/whats_new_screen.dart';
import 'package:expensy/utils/app_version.dart';
import 'package:expensy/utils/numerals.dart';
import 'package:expensy/utils/service_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/test_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
  });

  tearDown(() async {
    ServiceLocalizations.setLanguageCode('en');
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  for (final lang in ['ar', 'en']) {
    // The card draws the build the app is running, so a test that reads it
    // without naming a build is a test about whichever build is current, and
    // it goes stale the moment the next one is written. The audit rule is
    // checked against 190, whose entry is the one carrying corrections, and
    // the running build gets its own test below.
    testWidgets('the launch card at 190 carries no audit line ($lang)',
        (tester) async {
      await _pump(
          tester, lang, const WhatsNewScreen(version: '1.22.21.4.190'));
      final drawn = _drawn(tester);
      final correction = lang == 'ar'
          ? 'تصحيح لهذا الإدخال'
          : 'Correction to this entry';
      final doesNotCarry = lang == 'ar'
          ? 'ما لا يحمله هذا الإصدار'
          : 'What this build does not carry';
      expect(drawn, isNot(contains(correction)),
          reason: 'a correction is not a change the reader can see');
      expect(drawn, isNot(contains(doesNotCarry)));
      // The build's three user-facing changes are still there.
      expect(drawn, contains(lang == 'ar' ? 'كل عدّ' : 'Every Count'));
      expect(drawn, contains(lang == 'ar' ? '٣ تغييرات' : '3 changes'));
    });

    testWidgets('the running build\'s card draws its own changes ($lang)',
        (tester) async {
      // The screen draws the running build's own section, not the whole card
      // its work has grown into, so the count and the name come from that
      // entry - the same source the screen reads.
      final entry = recordFor(kAppVersion)!;
      final work = kChangelogWorks[entry.work]!;
      final changes = entry.lines.where((l) => !l.audit).toList();
      final paperwork = entry.lines.where((l) => l.audit).toList();
      await _pump(tester, lang, const WhatsNewScreen());
      final drawn = _drawn(tester);
      final ar = lang == 'ar';
      expect(drawn, contains(ar ? work.ar : work.en),
          reason: 'the card is named for the work it belongs to');
      final l = await AppLocalizations.delegate.load(Locale(lang));
      expect(
          drawn,
          contains(l.whatsNew_changes(
              changes.length, Numerals.count(changes.length))),
          reason: 'it counts the changes it draws, and only those');
      for (final line in paperwork) {
        expect(drawn, isNot(contains(ar ? line.titleAr : line.title)),
            reason: 'paperwork is not a change the reader can see');
      }
    });

    testWidgets('the Changelog screen still shows them as a note ($lang)',
        (tester) async {
      await _pump(tester, lang, const ChangelogScreen());
      // The screen is a list of every card, newest first, and it builds only
      // what is on screen: the 190 note is below the running build's card now.
      final note = find.byKey(const Key('changelogAuditNote_1.22.21.4.190'));
      await tester.scrollUntilVisible(note, 400,
          scrollable: find.byType(Scrollable).first);
      expect(note, findsOneWidget,
          reason: 'the record keeps its paperwork, on the screen that is the '
              'record');
    });
  }
}

String _drawn(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? '')
    .join('\n');

Future<void> _pump(WidgetTester tester, String lang, Widget home) async {
  await initializeDateFormatting(lang);
  ServiceLocalizations.setLanguageCode(lang);
  SharedPreferences.setMockInitialValues({
    'settings': '{"languageCode":"$lang"}',
  });
  final app = AppProvider();
  await app.load();
  app.settings.currency = 'EGP';
  await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
    value: app,
    child: MaterialApp(
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: Locale(lang),
      theme: testTheme(),
      home: home,
    ),
  ));
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}
