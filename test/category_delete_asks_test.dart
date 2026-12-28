// test/category_delete_asks_test.dart
// His words (app chat, Dec 28 2026 14:15): deleting a category asks first -
// move its transactions to another category, or leave them uncategorized - and
// transactions are never deleted silently with their category.
//
// The screen already asked where the rows should go, but it only offered other
// categories: a delete whose rows he did not want to re-file had no answer. The
// question now carries "leave them uncategorized", and a category with
// sub-categories says what happens to them before it goes: they become
// categories of their own and keep their own rows.
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/categories_screen.dart';

import 'support/test_theme.dart';

Future<AppProvider> _seed() async {
  final app = AppProvider();
  await app.load();
  app.settings.currency = 'EGP';
  app.settings.appFont = 'inter';
  await app.addAccount(Account(
      id: 'acc_cib',
      name: 'CIB',
      type: 'bank',
      balance: 10000,
      currency: 'EGP',
      colorValue: 0xFF1E88E5));

  AppCategory cat(String id, String name,
          {String? parent, String type = 'expense'}) =>
      AppCategory(
          id: id, name: name, type: type, colorValue: 0xFFEF6C00,
          parentId: parent);
  app.categories = [
    ...app.categories,
    cat('cat_food', 'Food'),
    cat('cat_grocery', 'Groceries', parent: 'cat_food'),
    cat('cat_fun', 'Fun'),
  ];
  await app.addTransaction(AppTransaction(
    id: 'tx_grocery',
    type: 'expense',
    amount: 300,
    description: 'Groceries',
    accountId: 'acc_cib',
    categoryId: 'cat_grocery',
    date: DateTime.now().subtract(const Duration(days: 1)),
  ));
  await app.addTransaction(AppTransaction(
    id: 'tx_fun',
    type: 'expense',
    amount: 120,
    description: 'Cinema',
    accountId: 'acc_cib',
    categoryId: 'cat_fun',
    date: DateTime.now().subtract(const Duration(days: 2)),
  ));
  return app;
}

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

  Future<void> pump(WidgetTester tester, AppProvider app) async {
    await loadTestFonts();
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: testTheme(),
        home: const CategoriesScreen(),
      ),
    ));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Taps and lets the real database work finish: the delete flow asks the
  /// provider how many rows are filed on the category, and that answer comes
  /// from a query the fake clock does not advance.
  Future<void> tapAndSettle(WidgetTester tester, Finder f) async {
    // The category list is long, and the delete button of a category sits far
    // down it: bring the target into the viewport before tapping it.
    await tester.ensureVisible(f);
    await tester.pump();
    await tester.tap(f);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('the delete asks, and the rows can be left uncategorized',
      (tester) async {
    final app = await _seed();
    await pump(tester, app);

    await tapAndSettle(tester, find.byKey(const Key('deleteCategory_cat_fun')));

    // The question, with both answers.
    expect(find.byKey(const Key('leaveUncategorized')), findsOneWidget);
    await tapAndSettle(tester, find.byKey(const Key('leaveUncategorized')));
    await tapAndSettle(tester, find.text('Move and delete').last);

    // The row is still there, and it has no category - not deleted with it.
    final row = app.transactions.firstWhere((t) => t.id == 'tx_fun');
    // The app's own «غير مصنف»: the tile the picker shows, not an empty id.
    expect(row.categoryId, 'sys_uncategorised');
    expect(app.categories.any((c) => c.id == 'cat_fun'), isFalse);
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('a category with sub-categories says what happens to them',
      (tester) async {
    final app = await _seed();
    await pump(tester, app);

    await tapAndSettle(
        tester, find.byKey(const Key('deleteCategory_cat_food')));

    expect(find.textContaining('sub-categor'), findsWidgets);
    await tapAndSettle(tester, find.text('Delete').last);

    expect(app.categories.any((c) => c.id == 'cat_food'), isFalse);
    final child = app.categories.firstWhere((c) => c.id == 'cat_grocery');
    expect(child.parentId, anyOf(isNull, ''),
        reason: 'the sub-category did not become a category of its own');
    // Its own row is untouched: it was never the parent's.
    expect(app.transactions.firstWhere((t) => t.id == 'tx_grocery').categoryId,
        'cat_grocery');
    await tester.pump(const Duration(seconds: 4));
  });

  test('every child sits directly after its parent, and the parents hold order',
      () {
    AppCategory c(String id, String name, {String? parent, int order = 0}) =>
        AppCategory(
            id: id,
            name: name,
            type: 'expense',
            colorValue: 0xFFEF6C00,
            parentId: parent,
            orderIndex: order);
    final options = [
      c('a', 'A', order: 0),
      c('b', 'B', order: 1),
      c('b1', 'B one', parent: 'b', order: 0),
      c('b2', 'B two', parent: 'b', order: 1),
      c('a1', 'A one', parent: 'a', order: 0),
      c('c', 'C', order: 2),
      c('x1', 'Orphan', parent: 'gone', order: 0),
    ];
    final ordered = categoryDestinationsInOrder(options);

    // Parents in one consistent order.
    final parents = ordered.where((o) => !o.isSubcategory).map((o) => o.id);
    expect(parents.toList(), ['a', 'b', 'c']);
    // Every child directly after its own parent, in the parent's own order.
    expect(ordered.map((o) => o.id).toList(),
        ['a', 'a1', 'b', 'b1', 'b2', 'c', 'x1']);
    // Nothing is lost on the way: a child whose parent is gone is still there.
    expect(ordered.length, options.length);
  });
}
