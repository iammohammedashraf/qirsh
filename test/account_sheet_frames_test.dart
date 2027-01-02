// The Edit Account sheet: the figure and the way it is edited.
//
// Two defects he hit on his phone, held here so they cannot come back: tapping
// the balance opened no keyboard at all, because the hero's tap handler was a
// no-op in this sheet while the entry screen's own opened the pad; and the
// figure drew the stored number raw - 12345.67, no separator, its decimals
// shrunk and sitting low against a bold run.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/accounts_screen.dart';

import 'support/capture.dart';
import 'support/frame_locale.dart';
import 'support/test_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the balance opens the keypad, and the figure is one number',
      (tester) async {
    useFrameLocale('en');
    addTearDown(clearFrameLocale);
    await loadTestFonts();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode({'languageCode': 'en'}),
    });
    AppDatabase.setInstanceForTesting(AppDatabase(NativeDatabase.memory()));
    final app = AppProvider();
    await app.load();
    app.settings.currency = 'EGP';
    app.settings.appFont = 'inter';
    await app.addAccount(Account(
        id: 'acc_cib',
        name: 'CIB',
        type: 'bank',
        balance: 12345.67,
        currency: 'EGP',
        colorValue: 0xFF1E88E5));

    await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: RepaintBoundary(
        key: shotKey,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          theme: testTheme(),
          home: const AccountsScreen(),
        ),
      ),
    ));
    await settle(tester);

    AccountsScreen.openSheet(tester.element(find.byType(AccountsScreen)),
        existing: app.accountById('acc_cib'));
    await settle(tester);

    // The figure is one number: the thousands are grouped, and the decimals
    // are their own run on the figure's own line rather than a shrunk tail.
    expect(find.text('12,345'), findsOneWidget,
        reason: 'the balance is drawn without its thousands separator');
    expect(find.text('.67'), findsOneWidget,
        reason: 'the decimals are not drawn as their own run');
    await captureFrame(tester, 'account-edit-1-en',
        onStage: find.text('Edit Account'));

    // The pad is closed until the figure is tapped, and tapping it brings the
    // keys up: this is the control that did nothing at all.
    expect(find.text('7'), findsNothing,
        reason: 'the keypad is on screen before the figure was tapped');
    await tester.tap(find.byKey(const Key('accountBalanceTap')));
    await settle(tester);
    expect(find.text('7'), findsWidgets,
        reason: 'tapping the balance opened no keypad');
    await captureFrame(tester, 'account-edit-2-en',
        onStage: find.text('Edit Account'));
  });
}
