// test/transactions_bulk_move_test.dart
// His words (app chat, Dec 28 2026 14:15): a multiselect move between
// categories from the transactions list. The list already had a bulk-edit
// sheet with a category field - a six-field form where a move is one field -
// so the selection carries its own move: one tap, the app's category sheet,
// and every selected row filed under the pick in one step.
//
// A category belongs to one kind of row, so a selection that spans expenses and
// incomes is refused with the reason rather than applied to half of it.
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/transactions_screen.dart';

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

  Widget host(AppProvider app) => ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          theme: testTheme(),
          home: const Scaffold(body: TransactionsScreen()),
        ),
      );

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('the selection moves every picked row to the chosen category',
      (tester) async {
    await loadTestFonts();
    final app = await seedPublishLedger();
    await tester.pumpWidget(host(app));
    await settle(tester);

    // Two expense rows: the groceries and the fuel.
    final groceries = app.categories
        .firstWhere((c) => c.name.toLowerCase().contains('grocer'));
    final transport = app.categories
        .firstWhere((c) => c.type == 'expense' && c.id == 'cw_transport');

    await tester.longPress(find.text('Groceries'));
    await settle(tester);
    await tester.longPress(find.text('Fuel'));
    await settle(tester);

    // The selection's own move sits on the toolbar.
    expect(find.byKey(const ValueKey('bulkMoveButton')), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('bulkMoveButton')));
    await settle(tester);

    // The app's category sheet, with this kind of row's categories.
    expect(find.byKey(const Key('categoryGrid')), findsOneWidget,
        reason: 'the move did not open the category sheet');
    // A leaf category: a parent that has children opens them instead of
    // filing the row on itself.
    final target = app.categories.firstWhere((c) =>
        c.type == 'expense' &&
        !c.isSystem &&
        !c.isSubcategory &&
        !app.categories.any((k) => k.parentId == c.id) &&
        c.id != groceries.id);
    final tile = find.byKey(Key('categoryTile_${target.id}'));
    expect(tile, findsOneWidget);
    await tester.tap(tile);
    await settle(tester);

    expect(app.transactions.firstWhere((t) => t.id == 'tx_1').categoryId,
        target.id);
    final fuel = app.transactions.firstWhere((t) => t.description == 'Fuel');
    expect(fuel.categoryId, target.id);
    expect(transport.id, isNot(target.id));
    // The selection is done once the move lands.
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('a selection of two kinds is refused, not half-moved',
      (tester) async {
    await loadTestFonts();
    final app = await seedPublishLedger();
    await tester.pumpWidget(host(app));
    await settle(tester);

    // One expense and one income.
    await tester.longPress(find.text('Groceries'));
    await settle(tester);
    await tester.longPress(find.text('Salary'));
    await settle(tester);

    final before = {
      for (final t in app.transactions) t.id: t.categoryId,
    };
    await tester.tap(find.byKey(const ValueKey('bulkMoveButton')));
    await settle(tester);

    // No sheet: the move says why it cannot run.
    expect(find.textContaining('one kind'), findsOneWidget);
    for (final t in app.transactions) {
      expect(t.categoryId, before[t.id],
          reason: '${t.id} moved although the selection spans two kinds');
    }
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('the move can file a row on a sub-category', (tester) async {
    await loadTestFonts();
    final app = await seedPublishLedger();
    await tester.pumpWidget(host(app));
    await settle(tester);

    // A parent that has children, and one of its children.
    final parent = app.categories.firstWhere((c) =>
        c.type == 'expense' &&
        !c.isSystem &&
        !c.isSubcategory &&
        app.categories.any((k) => k.parentId == c.id));
    final child =
        app.categories.firstWhere((c) => c.parentId == parent.id);

    await tester.longPress(find.text('Groceries'));
    await settle(tester);
    await tester.tap(find.byKey(const ValueKey('bulkMoveButton')));
    await settle(tester);

    // Into the parent, then onto the child: the sheet drills down.
    await tester.tap(find.byKey(Key('categoryTile_${parent.id}')));
    await settle(tester);
    expect(find.byKey(const Key('subcategoryList')), findsOneWidget,
        reason: 'the sheet does not open a parent that has sub-categories');
    await tester.tap(find.byKey(Key('subcategoryRow_${child.id}')));
    await settle(tester);

    expect(app.transactions.firstWhere((t) => t.id == 'tx_1').categoryId,
        child.id);
    await tester.pump(const Duration(seconds: 5));
  });
}
