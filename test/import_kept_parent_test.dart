// Two defects in what a kept category tree does, both about a parent.
//
// 1. A kept parent that has lines of its own can be mapped in the review, and
//    mapping it left every kept child of it arriving as a root: the applier
//    looked for the parent only among the categories that were still kept, so a
//    parent that became one of his own was not found and the child fell to the
//    top of the tree. Keeping a name as imported is meant to keep the file's
//    shape, and so is mapping its parent.
//
// 2. The review listed every kept category the file carried, while the applier
//    created only the ones with lines of their own or a kept child under them.
//    A parent whose only child he then mapped stayed on the review as a
//    category coming in and never arrived.
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/import/cashew_csv.dart';
import 'package:expensy/import/import_draft.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/screens/import_review_screen.dart';
import 'package:expensy/theme/app_theme.dart';
import 'package:expensy/utils/service_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';

import 'support/capture.dart';
import 'support/test_theme.dart';

const _header = 'account,amount,currency,title,note,date,income,type,'
    'category name,subcategory name,color,icon,emoji,budget,objective';

/// A parent with a line of its own and a child under it, both kept as
/// imported: "Kvitteringer" is not one of the app's names.
const _parentAndChild = '$_header\n'
    'CIB,100,EGP,Receipt,,2025-03-08 10:00:00.000,false,null,'
    'Kvitteringer,,,,,,\n'
    'CIB,180,EGP,Pharmacy,,2025-03-09 10:00:00.000,false,null,'
    'Kvitteringer,Apotek,,,,,\n';

/// Only the child: the parent exists in the draft so the child can hang under
/// it, with no line of its own.
const _childOnly = '$_header\n'
    'CIB,180,EGP,Pharmacy,,2025-03-09 10:00:00.000,false,null,'
    'Kvitteringer,Apotek,,,,,\n';

DraftCategory _mapped(DraftCategory c, String mappedId) => DraftCategory(
      foreignName: c.foreignName,
      foreignSubName: c.foreignSubName,
      type: c.type,
      decision: CategoryDecision.mapped,
      mappedId: mappedId,
      lineCount: c.lineCount,
      pendingId: c.pendingId,
      parentMappedId: c.parentMappedId,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;
  late AppProvider app;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
    app = AppProvider();
    await app.load();
    await app.addAccount(Account(
      id: 'acc_cib',
      name: 'CIB',
      type: 'bank',
      balance: 5000,
      currency: 'EGP',
      colorValue: 0xFF1E88E5,
    ));
  });

  tearDown(() async {
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  test('a kept child stays under a parent he mapped onto one of his own',
      () async {
    final draft = app.buildCashewDraft(parseCashewCsv(_parentAndChild));
    final parent = draft.categories
        .firstWhere((c) => c.foreignSubName.isEmpty && c.foreignName == 'Kvitteringer');
    final target = app.categories.firstWhere((c) => c.parentId == null && c.type == 'expense');

    // What the review does when he taps the parent and picks one of his own:
    // the parent becomes mapped, and the lines it carried follow it.
    final categories = [
      for (final c in draft.categories)
        c.pendingId == parent.pendingId ? _mapped(c, target.id) : c,
    ];
    final lines = [
      for (final l in draft.lines)
        l.categoryId == parent.pendingId ? l.copyWith(categoryId: target.id) : l,
    ];
    await app.applyCashewDraft(
        draft.copyWith(categories: categories, lines: lines));

    final child = app.categories.where((c) => c.name == 'Apotek').toList();
    expect(child, hasLength(1));
    expect(child.single.parentId, target.id,
        reason: 'the child hangs under the category its parent was mapped to, '
            'not at the top of the tree');
  });

  testWidgets('the review lists no parent it will not create', (tester) async {
    await loadTestFonts();
    await initializeDateFormatting('en');
    ServiceLocalizations.setLanguageCode('en');
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final draft = app.buildCashewDraft(parseCashewCsv(_childOnly));
    final child = draft.categories.firstWhere((c) => c.foreignSubName.isNotEmpty);
    final target =
        app.categories.firstWhere((c) => c.parentId == null && c.type == 'expense');

    // He maps the child onto one of his own: the parent has no lines of its own
    // and nothing left hanging under it, so it is not a category that is coming.
    final categories = [
      for (final c in draft.categories)
        c.pendingId == child.pendingId ? _mapped(c, target.id) : c,
    ];
    final lines = [
      for (final l in draft.lines)
        l.categoryId == child.pendingId ? l.copyWith(categoryId: target.id) : l,
    ];
    final mappedDraft = draft.copyWith(categories: categories, lines: lines);

    await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: testTheme(),
        home: ImportReviewScreen(draft: mappedDraft),
      ),
    ));
    await settle(tester);

    expect(find.text('Kvitteringer'), findsNothing,
        reason: 'the review lists no parent it will not create');
  });
}
