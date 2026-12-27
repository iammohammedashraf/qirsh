// The Lab page: empty, one item, and the master switch off, in both languages
// - plus the rule the page exists for, that the master switch silences without
// erasing what the person chose, and that a choice survives a restart.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/bank_reader_screen.dart';
import 'package:expensy/screens/lab_screen.dart';
import 'package:expensy/services/lab_features.dart';

import 'support/capture.dart';
import 'support/publish_ledger.dart';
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
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  Future<AppProvider> seeded(String lang) async {
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode({'languageCode': lang}),
    });
    return seedPublishLedger();
  }

  Widget host(AppProvider app, Widget child, String lang) =>
      ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(lang),
          theme: testTheme(),
          home: RepaintBoundary(key: shotKey, child: child),
        ),
      );

  for (final lang in const ['en', 'ar']) {
    for (final state in const ['empty', 'one', 'master-off']) {
      testWidgets('the Lab page ($lang, $state)', (tester) async {
        await loadTestFonts();
        tester.view.physicalSize = const Size(1170, 2400);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final app = await seeded(lang);
        final features =
            state == 'empty' ? <LabFeature>[] : <LabFeature>[kBankReaderFeature];
        if (state == 'master-off') {
          app.updateSetting('labMaster', false);
          app.updateSetting('labSwitches',
              labSwitchesWith(app.settings.labSwitches, 'bank_reader', true));
        }
        await app.load();

        await tester.pumpWidget(host(app, LabScreen(features: features), lang));
        await settle(tester, steps: 8);

        expect(find.byKey(const Key('labMasterSwitch')), findsOneWidget);
        if (features.isEmpty) {
          expect(find.byKey(const Key('labItem-bank_reader')), findsNothing);
        } else {
          expect(find.byKey(const Key('labItem-bank_reader')), findsOneWidget);
        }
        await captureFrame(tester, 'lab-$state-$lang');
      });
    }
  }

  // A feature's own settings page, in both languages. The reader has nothing
  // to set yet, so the page says that rather than showing an empty list.
  for (final lang in const ['en', 'ar']) {
    testWidgets('the reader settings page ($lang)', (tester) async {
      await loadTestFonts();
      tester.view.physicalSize = const Size(1170, 2400);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final app = await seeded(lang);
      await app.load();

      await tester
          .pumpWidget(host(app, const BankReaderScreen(), lang));
      await settle(tester, steps: 8);

      expect(find.byType(BankReaderScreen), findsOneWidget);
    // The row opens the reader itself, which is where its settings live - not
    // a page that only says there is nothing to set.
      expectScriptsFitLocale(tester, Locale(lang));
      await captureFrame(tester, 'lab-settings-bank-$lang');
    });
  }

  // The row goes through to the feature's own page. The switch sits inside the
  // same row, so a tap on the row must not be a tap on the switch.
  testWidgets('a Lab row opens its feature settings', (tester) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(1170, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = await seeded('en');
    await app.load();

    await tester.pumpWidget(
        host(app, LabScreen(features: [kBankReaderFeature]), 'en'));
    await settle(tester, steps: 8);
    expect(find.byType(BankReaderScreen), findsNothing);

    await tester.tap(find.byKey(const Key('labItem-bank_reader')));
    await settle(tester, steps: 10);
    expect(find.byType(BankReaderScreen), findsOneWidget);
    // The page behind the row is the reader's real settings, not a stub: the
    // gap chips are settings a person can actually change.
    // A settings control a person can actually change, not a page that says
    // there is nothing to set: the sender field and its add button sit at the
    // top of the reader's own page.
    expect(find.byKey(const Key('bank_sender_field')), findsOneWidget,
        reason: 'the Lab row opened a page with no settings on it');
    expect(find.byKey(const Key('bank_sender_add')), findsOneWidget);
  });

  // The Lab must not ship empty - that is why it was deferred three times - and
  // it must not ship a row whose page is a stub either. The first half is this
  // test; the second is the widget test above, which opens the row and finds
  // the feature's real settings on the page it lands on.
  test('the Lab ships a row, and every row has a page', () {
    expect(kLabFeatures, isNotEmpty,
        reason: 'the Lab is shipping empty, which is the one thing it cannot do');
    for (final f in kLabFeatures) {
      expect(f.settings, isNotNull, reason: '${f.id} has no page behind its row');
    }
    expect(kLabFeatures.map((f) => f.id), contains('bank_reader'),
        reason: 'the reader is the Lab\'s first tenant');
  });

  // A plain test, not a widget test: updateSetting schedules a save, and the
  // widget binding fails a test that leaves a timer pending after the tree is
  // gone - which is the app's own debounce, not a defect.
  test('the master switch silences without erasing, across a restart',
      () async {
    final app = await seeded('en');
    // The master switch is off until someone turns it on, and a feature under
    // it is off while it is off - so the master goes on first.
    app.updateSetting('labMaster', true);
    app.updateSetting('labSwitches',
        labSwitchesWith(app.settings.labSwitches, 'bank_reader', true));
    expect(labFeatureOn(app.settings, 'bank_reader'), isTrue);

    // Master off: the feature is off, but the person's own choice is intact.
    app.updateSetting('labMaster', false);
    expect(labFeatureOn(app.settings, 'bank_reader'), isFalse);
    expect(labSwitchValue(app.settings, 'bank_reader'), isTrue);

    // Back on: exactly what they had.
    app.updateSetting('labMaster', true);
    expect(labFeatureOn(app.settings, 'bank_reader'), isTrue);

    // And a restart: the same settings come back off the store.
    final again = AppSettings.fromJson(
        jsonDecode(jsonEncode(app.settings.toJson())) as Map<String, dynamic>);
    expect(again.labMaster, isTrue);
    expect(labSwitchValue(again, 'bank_reader'), isTrue);

    // A feature nobody has touched is off, and so is one that was never
    // mentioned in the map at all.
    expect(labFeatureOn(again, 'transfer_detection'), isFalse);
  });
}
