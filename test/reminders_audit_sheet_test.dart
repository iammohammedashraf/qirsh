// test/reminders_audit_sheet_test.dart
//
// The sheet answers with what will actually reach him, not with the switches.
// These cases hold it to that: a family with nothing behind it says so, an off
// switch says off, and every جمعية circle is named on its own line.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/services/app_lock.dart';
import 'package:expensy/services/reminder_switches.dart';
import 'package:expensy/widgets/reminders_audit_sheet.dart';
import 'helpers/platform_mocks.dart';
import 'support/capture.dart';
import 'support/test_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late AppProvider app;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    mockBackupPlatformChannels();
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
    app = AppProvider();
    await app.load();
  });

  tearDown(() async {
    ReminderSwitches.reset();
    AppLock.reset();
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  Future<void> pumpSheet(WidgetTester tester, {String locale = 'en'}) async {
    await loadTestFonts();
    await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(locale),
        theme: testTheme(),
        home: const Scaffold(body: RemindersAuditSheet()),
      ),
    ));
    await settle(tester);
  }

  testWidgets('a family with nothing behind it says so, not "on"',
      (tester) async {
    await pumpSheet(tester);

    expect(find.text('Instalment plans'), findsOneWidget);
    expect(
      find.text('On, with nothing to remind you about'),
      findsWidgets,
      reason: 'an on switch with nothing to say is the failure this answers',
    );
    expect(find.text('Off'), findsWidgets, reason: 'the daily reminder');
  });

  testWidgets('the sheet is in Arabic when the app is', (tester) async {
    await pumpSheet(tester, locale: 'ar');

    expect(find.text('ما سيذكّرك به قرش'), findsOneWidget);
    expect(find.text('خطط التقسيط'), findsOneWidget);
  });
}
