// test/reminders_audit_circles_test.dart
//
// The sheet names every جمعية circle on its own line. Seeded straight into the
// table before the provider's one load, so the add path - which also arms a
// notification - is not in the way of what this test is about.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/database/db_helper.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/services/app_lock.dart';
import 'package:expensy/services/reminder_switches.dart';
import 'package:expensy/widgets/reminders_audit_sheet.dart';
import 'helpers/platform_mocks.dart';
import 'support/capture.dart';
import 'support/test_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a circle is named on its own line, with its own date',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    mockBackupPlatformChannels();
    final db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
    await DBHelper.insertGam3ya(Gam3ya(
      id: 'g1',
      name: 'Family circle',
      monthlyAmount: 500,
      durationMonths: 10,
      startDate: DateTime(2027, 1, 5),
      createdAt: DateTime(2026, 12, 1),
    ));
    final app = AppProvider();
    await app.load();
    await loadTestFonts();

    await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: testTheme(),
        home: const Scaffold(body: RemindersAuditSheet()),
      ),
    ));
    await settle(tester);

    expect(find.text('Family circle'), findsOneWidget);
    expect(find.text('Next 5 Jan 2027'), findsOneWidget);

    ReminderSwitches.reset();
    AppLock.reset();
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });
}
