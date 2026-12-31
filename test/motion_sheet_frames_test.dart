// The sheet is the transition a person meets most: every entry form comes up
// on one. These frames are the rise, caught twice on the way, so the shape of
// the arrival can be judged by looking at it rather than described.
//
// Pass -d MOTION_TAG=after with the change in, so the before and the after of
// the same moment sit side by side.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/theme/glass.dart';
import 'package:expensy/utils/service_localizations.dart';

import 'support/capture.dart';
import 'support/publish_ledger.dart';
import 'support/test_theme.dart';

String get _tag =>
    const String.fromEnvironment('MOTION_TAG', defaultValue: 'before');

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

  testWidgets('the sheet arrives with weight, and its top edge holds',
      (tester) async {
    await loadTestFonts();
    await initializeDateFormatting('en');
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final app = await seedPublishLedger(homeExtras: false);
    ServiceLocalizations.setLanguageCode('en');
    SharedPreferences.setMockInitialValues({
      'settings': jsonEncode({'languageCode': 'en'}),
    });

    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        navigatorKey: key,
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: testTheme(),
        builder: (context, nav) =>
            RepaintBoundary(key: const Key('shotAll'), child: nav!),
        home: const RepaintBoundary(
          key: shotKey,
          child: Scaffold(body: Center(child: Text('the page under it'))),
        ),
      ),
    ));
    await settle(tester);

    // A sheet with real height, so the rise is a rise and the top edge has
    // somewhere to be.
    key.currentState!.push(glassSheetRoute<void>(
      builder: (_) => Container(
        key: const Key('sheetBody'),
        height: 520,
        alignment: Alignment.topCenter,
        padding: const EdgeInsets.only(top: 24),
        decoration: const BoxDecoration(
          color: Color(0xFF1B1410),
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: const Text('sheet body'),
      ),
    ));

    // Two points on the way up: a third and two thirds of the route's 260ms.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 87));
    await captureFrame(tester, 'motion-sheet-third-$_tag',
        key: const Key('shotAll'), onStage: find.byKey(const Key('sheetBody')));
    await tester.pump(const Duration(milliseconds: 87));
    await captureFrame(tester, 'motion-sheet-twoThirds-$_tag',
        key: const Key('shotAll'), onStage: find.byKey(const Key('sheetBody')));
    await tester.pumpAndSettle();
    await captureFrame(tester, 'motion-sheet-settled-$_tag',
        key: const Key('shotAll'), onStage: find.byKey(const Key('sheetBody')));
    app.dispose();
  });
}
