// The motion pass, on pixels.
//
// Two transitions a person actually meets: the deck answering a swipe, and a
// screen arriving. Both are captured mid-flight, because a still of a settled
// screen says nothing about how it got there. Run with the tag in the name so
// the before and the after can be put side by side.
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
import 'package:expensy/screens/accounts_screen.dart';
import 'package:expensy/screens/position_screen.dart';
import 'package:expensy/theme/ember_motion.dart';
import 'package:expensy/utils/service_localizations.dart';

import 'support/capture.dart';
import 'support/publish_ledger.dart';
import 'support/test_theme.dart';

Widget _app(AppProvider app, Widget child, String lang) =>
    ChangeNotifierProvider<AppProvider>.value(
      value: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: Locale(lang),
        theme: testTheme(),
        builder: (context, nav) =>
            RepaintBoundary(key: const Key('shotAll'), child: nav!),
        home: RepaintBoundary(key: shotKey, child: child),
      ),
    );

/// The tag in a frame's name: pass -d MOTION_TAG=after when the change is in.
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

  testWidgets('the deck moves while the finger is down', (tester) async {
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
    await tester.pumpWidget(_app(app, const AccountsScreen(), 'en'));
    await settle(tester);

    final l10n =
        AppLocalizations.of(tester.element(find.byType(AccountsScreen)))!;
    await tester.tap(find.text(l10n.accounts_tabCards));
    await settle(tester);

    // A swipe in progress: the finger has travelled 90 logical pixels to the
    // left and has not lifted. A deck that answers only on release draws the
    // same frame it drew at rest.
    final deck = find.byKey(const ValueKey('cardDeck'));
    expect(deck, findsOneWidget);
    final gesture = await tester.startGesture(tester.getCenter(deck));
    await tester.pump();
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(const Offset(-15, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await captureFrame(tester, 'motion-deck-drag-$_tag');
    await gesture.up();
    await settle(tester);
    await captureFrame(tester, 'motion-deck-settled-$_tag');
    app.dispose();
  });

  testWidgets('a screen arrives instead of appearing', (tester) async {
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
            key: shotKey, child: AccountsScreen()),
      ),
    ));
    await settle(tester);

    // A screen that is not this one, so the frame shows one page arriving over
    // another instead of two copies of the same layout ghosting each other.
    key.currentState!.push(EmberMotion.page((_) => const PositionScreen()));
    // A third of the way in: the new screen is on its way, the old one is
    // still under it and has begun to give way. This is the frame the eye
    // judges the weight by.
    await tester.pump();
    await tester.pump(EmberMotion.base * 0.33);
    await captureFrame(tester, 'motion-push-third-$_tag',
        key: const Key('shotAll'));
    await tester.pump(EmberMotion.base * 0.22);
    await captureFrame(tester, 'motion-push-half-$_tag',
        key: const Key('shotAll'));
    await tester.pumpAndSettle();
    app.dispose();
  });
}
