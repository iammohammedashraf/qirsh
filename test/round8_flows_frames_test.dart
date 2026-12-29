// test/round8_flows_frames_test.dart
// The two surfaces item 3 adds, drawn at phone size in both languages: the
// multiselect's own move with the category sheet over it, and the delete
// question with its two answers.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/categories_screen.dart';
import 'package:expensy/screens/transactions_screen.dart';
import 'package:expensy/utils/service_localizations.dart';

import 'support/capture.dart';
import 'support/publish_ledger.dart';
import 'support/test_theme.dart';

Future<AppProvider> _categoriesSeed() async {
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
  AppCategory cat(String id, String name, {String? parent}) => AppCategory(
      id: id, name: name, type: 'expense', colorValue: 0xFFEF6C00,
      parentId: parent);
  app.categories = [
    ...app.categories,
    cat('cat_food', 'Food'),
    cat('cat_grocery', 'Groceries', parent: 'cat_food'),
    cat('cat_fun', 'Fun'),
  ];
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

Widget _app(AppProvider app, String lang, Widget child) =>
    ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(lang),
        theme: testTheme(),
        builder: (context, nav) => RepaintBoundary(key: shotKey, child: nav!),
        home: Scaffold(body: child),
      ),
    );

Future<void> _capture(WidgetTester tester, String name, Finder onStage) async {
  expect(onStage, findsWidgets, reason: '$name: the thing is not on stage');
  final boundary =
      tester.renderObject<RenderRepaintBoundary>(find.byKey(shotKey));
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: 3.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    Directory('build/screenshots').createSync(recursive: true);
    File('build/screenshots/$name.png')
        .writeAsBytesSync(data!.buffer.asUint8List());
  });
  expect(File('build/screenshots/$name.png').lengthSync(), greaterThan(20000));
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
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

  for (final lang in ['en', 'ar']) {
    testWidgets('the multiselect move, with its category sheet ($lang)',
        (tester) async {
      await _prepare(tester, lang);
      final ledger = await seedPublishLedger();
      await tester.pumpWidget(_app(ledger, lang, const TransactionsScreen()));
      await _settle(tester);
      await tester.longPress(find.text('Groceries'));
      await _settle(tester);
      await tester.tap(find.byKey(const ValueKey('bulkMoveButton')));
      await _settle(tester);
      // One destination for a set of rows: the sheet opens without its
      // Multiple / Pick 1 switch.
      expect(find.text('Multiple'), findsNothing);
      expect(find.text('Pick 1'), findsNothing);
      await _capture(tester, 'round8-bulk-move-$lang',
          find.byKey(const Key('categoryGrid')));
    });

    testWidgets('the delete question and its two answers ($lang)',
        (tester) async {
      await _prepare(tester, lang);
      final cats = await _categoriesSeed();
      await tester.pumpWidget(_app(cats, lang, const CategoriesScreen()));
      await _settle(tester);
      final deleteButton = find.byKey(const Key('deleteCategory_cat_fun'));
      await tester.ensureVisible(deleteButton);
      await tester.pump();
      await tester.tap(deleteButton);
      await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 400)));
      await _settle(tester);
      await _capture(tester, 'round8-category-delete-$lang',
          find.byKey(const Key('leaveUncategorized')));

      // The destination is chosen in the app's own category sheet, the same
      // one the move opens.
      await tester.tap(find.textContaining(lang == 'ar'
          ? 'انقلها إلى تصنيف'
          : 'Move them to a category'));
      await _settle(tester);
      expect(find.text('Multiple'), findsNothing);
      expect(find.text('Pick 1'), findsNothing);
      await _capture(tester, 'round8-category-delete-picker-$lang',
          find.byKey(const Key('categoryGrid')));
    });
  }
}

/// Fonts, phone size, and the language where the app reads it.
Future<void> _prepare(WidgetTester tester, String lang) async {
  await loadTestFonts();
  await initializeDateFormatting(lang);
  tester.view.physicalSize = const Size(1170, 2532);
  tester.view.devicePixelRatio = 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  ServiceLocalizations.setLanguageCode(lang);
  SharedPreferences.setMockInitialValues({
    'settings': jsonEncode({'languageCode': lang}),
  });
  addTearDown(() => ServiceLocalizations.setLanguageCode('en'));
}
