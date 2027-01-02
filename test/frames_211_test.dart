// The frames for 1.22.29.1.211, in Arabic: the screens this round changed.
//
// Each frame is drawn in this run with the language set before the fonts load,
// so a frame cannot be a stale picture of another language.
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/models/models.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/add_transaction_screen.dart';
import 'package:expensy/widgets/reconcile_sheet.dart';

import 'support/capture.dart';
import 'support/frame_locale.dart';
import 'support/test_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
    useFrameLocale('ar');
  });

  tearDown(() async {
    clearFrameLocale();
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  Future<AppProvider> seed() async {
    final app = AppProvider();
    await app.load();
    app.settings.currency = 'EGP';
    app.settings.appFont = 'inter';
    await app.addAccount(Account(
        id: 'acc_cib',
        name: 'CIB',
        type: 'bank',
        balance: 4200,
        currency: 'EGP',
        colorValue: 0xFF42A5F5,
        createdAt: DateTime(2026, 1, 1)));
    await app.addCategory(AppCategory(
        id: 'cat_food',
        name: 'Food',
        nameAr: 'أكل',
        type: 'expense',
        colorValue: 0xFFFF7043));
    return app;
  }

  Widget app(AppProvider provider, Widget home) => RepaintBoundary(
        key: shotKey,
        child: ChangeNotifierProvider<AppProvider>.value(
          value: provider,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('ar'),
            theme: testTheme(surface: TestSurface.dark),
            home: Scaffold(body: home),
          ),
        ),
      );

  testWidgets('the entry form, deposit and withdraw under the switch',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final provider = await seed();
    await loadTestFonts();
    await tester.pumpWidget(app(provider, const AddTransactionScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await captureFrame(tester, '211-ar-entry-deposit-withdraw');
  });

  testWidgets('the reconcile sheet, on his figure', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final provider = await seed();
    await loadTestFonts();
    await tester.pumpWidget(app(
        provider,
        Builder(
          builder: (ctx) => Center(
            child: TextButton(
              onPressed: () => showReconcileSheet(
                  ctx, provider.accountById('acc_cib')!),
              child: const Text('open'),
            ),
          ),
        )));
    await tester.pump();
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await captureFrame(tester, '211-ar-reconcile-sheet');
  });

  testWidgets('a correction card, with the pair it moved between',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final provider = await seed();
    await provider.updateAccount(
        provider.accountById('acc_cib')!.copyWith(balance: 5000));
    final correction = provider.transactions
        .firstWhere((t) => t.accountId == 'acc_cib' && t.isCorrection);
    await loadTestFonts();
    await tester
        .pumpWidget(app(provider, AddTransactionScreen(existing: correction)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await captureFrame(tester, '211-ar-correction-pair');
  });

  testWidgets('a digit typed into an amount lands in its figure',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final provider = await seed();
    await loadTestFonts();
    await tester.pumpWidget(app(provider, const AddTransactionScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // 1,000.00, then a 9: the digit goes into the integer part and the
    // fraction stays where it is.
    for (final k in ['1', '0', '0', '0', '.', '0', '0']) {
      await tester.tap(find.text(k).last);
      await tester.pump();
    }
    await tester.tap(find.text('9').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await captureFrame(tester, '211-ar-keypad-integer-edit');
  });
}
