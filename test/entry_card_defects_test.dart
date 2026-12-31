// Two defects the owner found on the entry sheet, pinned so they cannot come
// back quietly: a description row that had been removed, and a category value
// painted in the category's own colour so a neutral one read as unset.
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/add_transaction_screen.dart';
import 'package:expensy/theme/ember.dart';

import 'support/publish_ledger.dart';
import 'support/test_theme.dart';

Widget _app(AppProvider app) => ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: testTheme(),
        home: const AddTransactionScreen(),
      ),
    );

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

  testWidgets('the sheet offers a description beside the note', (tester) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = await seedPublishLedger(homeExtras: false);
    await tester.pumpWidget(_app(app));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    // The row was removed on 22 Dec with the reason that the list names an
    // entry by its category. It does not: it prints the description whenever
    // one exists, so without this row no new entry could carry a name.
    expect(find.byKey(const Key('descRow')), findsOneWidget,
        reason: 'the description row is missing again');
    expect(find.byKey(const Key('noteRow')), findsOneWidget,
        reason: 'the note row must stay exactly as it was');
    app.dispose();
  });

  testWidgets('a category value is drawn in the text colour', (tester) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = await seedPublishLedger(homeExtras: false);
    await tester.pumpWidget(_app(app));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    // Every value on the card is text, whatever the thing behind it is: a
    // category with a dull colour made a set value look like an empty one.
    final values = tester.widgetList<Text>(find.byType(Text)).where((t) {
      final s = t.style;
      return s != null && s.fontSize == 14.5 && s.fontWeight == FontWeight.w700;
    });
    expect(values, isNotEmpty, reason: 'no row values were found to check');
    for (final v in values) {
      expect(v.style!.color, Ember.text,
          reason: 'a row value is painted "${v.data}" in '
              '${v.style!.color}, not the text colour');
    }
    app.dispose();
  });
}
