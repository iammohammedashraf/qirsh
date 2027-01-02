// The frames for 1.22.29.2.212, drawn with the app's own language setting at
// Arabic rather than only the harness locale.
//
// The 211 frames printed "Nothing" in an Arabic sheet because the harness left
// the app's saved language at English; the string was right and the picture was
// wrong. These seed the setting itself, through the same JSON the app writes,
// and read it back through the provider's own load, so the frame cannot be a
// picture of a language the app is not in.
//
// The digits are set to Latin on purpose: the fonts a widget test can load do
// not carry the Arabic-Indic glyphs, so an Arabic-Indic figure draws as empty
// diamonds in a frame whatever the app does. The copy is Arabic and the figures
// are 123, which is a setting the app has (D-002).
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
import 'package:expensy/screens/add_transaction_screen.dart';
import 'package:expensy/widgets/reconcile_sheet.dart';

import 'support/capture.dart';
import 'support/frame_locale.dart';
import 'support/test_theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late AppDatabase db;

  setUp(() async {
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode(AppSettings(languageCode: 'ar', numeralStyle: 'latin').toJson()),
    });
    db = AppDatabase(NativeDatabase.memory());
    AppDatabase.setInstanceForTesting(db);
    useFrameLocale('ar', arabicDigits: false);
  });

  tearDown(() async {
    clearFrameLocale();
    await db.close();
    AppDatabase.setInstanceForTesting(null);
  });

  Future<AppProvider> seed({double balance = 4200}) async {
    final app = AppProvider();
    await app.load();
    app.settings.currency = 'EGP';
    app.settings.appFont = 'inter';
    await app.addAccount(Account(
        id: 'acc_cib',
        name: 'CIB',
        type: 'bank',
        balance: balance,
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

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('the reconcile sheet with nothing recorded, in Arabic',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final provider = await seed(balance: 0);
    await loadTestFonts();
    await tester.pumpWidget(app(
        provider,
        Builder(
          builder: (ctx) => Center(
            child: TextButton(
              onPressed: () =>
                  showReconcileSheet(ctx, provider.accountById('acc_cib')!),
              child: const Text('open'),
            ),
          ),
        )));
    await tester.pump();
    await tester.tap(find.text('open'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    // The one thing this frame exists to show: with nothing recorded, the
    // Arabic sheet says so in Arabic. The English word must not be on it.
    expect(find.textContaining('لا شيء'), findsWidgets,
        reason: 'the Arabic reconcile line must say "لا شيء", not "Nothing"');
    expect(find.textContaining('Nothing'), findsNothing);
    await captureFrame(tester, '212-ar-reconcile-nothing');
    await unmount(tester);
  });

  testWidgets('the correction card, its pair read whole', (tester) async {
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
    // Both figures whole, two decimals each, and the unit once at the end.
    // A value that does not fit is ellipsized, and an ellipsis on this row is
    // exactly the defect the frame exists to catch: assert the whole string is
    // one Text, not that an arrow is somewhere on the screen.
    expect(find.text('4,200.00  ←  5,000.00  جنيه مصري'), findsOneWidget,
        reason: 'the pair must be whole, with its unit once at the end');
    expect(find.textContaining('...'), findsNothing,
        reason: 'nothing on this card may be cut');
    await captureFrame(tester, '212-ar-correction-pair');
    await unmount(tester);
  });

  testWidgets('a fraction typed into a fresh amount lands in the fraction',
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
    for (final k in ['1', '0', '0', '.', '5', '0']) {
      await tester.tap(find.text(k).last);
      await tester.pump();
    }
    await tester.pump(const Duration(milliseconds: 300));
    // 100.50, not 10,050.00: the digit goes into the fraction he started.
    // The figure is drawn in two parts, the integer and the fraction, so the
    // fraction he typed reads as its own piece: 100 then .50, not 10,050.00.
    expect(find.text('100'), findsWidgets,
        reason: 'the integer part must stay 100, not take his fraction digits');
    expect(find.text('.50'), findsWidgets,
        reason: 'a started fraction must take his digits');
    await captureFrame(tester, '212-ar-keypad-fraction');
    await unmount(tester);
  });
}
