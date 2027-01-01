// test/reminders_audit_card_test.dart
//
// The one-time card on Home: it names the reminders that are off, once. It must
// draw nothing when every money family is on, and it must not come back after he
// has seen it.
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
import 'package:expensy/widgets/reminders_audit_card.dart';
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

  Future<void> pumpCard(WidgetTester tester) async {
    await loadTestFonts();
    await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: testTheme(),
        home: const Scaffold(body: RemindersAuditCard()),
      ),
    ));
    await settle(tester);
  }

  testWidgets('nothing to say when every money family is on', (tester) async {
    await pumpCard(tester);

    expect(find.text('What Qirsh will remind you about'), findsNothing);
  });

  testWidgets('a family switched off puts the card on his screen, once',
      (tester) async {
    app.updateSetting('remindersLoans', false);
    await pumpCard(tester);

    expect(find.text('What Qirsh will remind you about'), findsOneWidget);
    expect(find.text('1 of 6 reminders are off. Tap to see which.'),
        findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await settle(tester);

    expect(app.settings.remindersAuditSeen, isTrue);
    expect(find.text('What Qirsh will remind you about'), findsNothing);
  });
}
