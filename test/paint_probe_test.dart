// What repaints while the entry sheet sits still. If the blurred backdrop is
// marked for paint on every frame with nothing moving above it, the blur is
// being recomputed for a picture that did not change.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/add_transaction_screen.dart';
import 'package:expensy/theme/glass.dart';
import 'package:expensy/utils/service_localizations.dart';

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

  testWidgets('what repaints while the entry sheet is settled', (tester) async {
    await loadTestFonts();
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
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        theme: testTheme(),
        home: const Scaffold(body: Center(child: Text('under'))),
      ),
    ));
    await tester.pump();

    key.currentState!.push(glassSheetRoute<void>(
        builder: (_) => const AddTransactionScreen()));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 60));
    }

    expect(find.byType(GlassBackdrop), findsWidgets);
    final filters = find.byType(BackdropFilter, skipOffstage: false);
    debugPrint('PAINTPROBE backdrops=${filters.evaluate().length}');

    // Now: nothing is animating. Ask Flutter who is being marked for paint.
    final marks = <String>[];
    debugPrintMarkNeedsPaintStacks = true;
    final captured = <String>[];
    final originalDebugPrint = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) captured.add(message);
    };
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    debugPrintMarkNeedsPaintStacks = false;
    debugPrint = originalDebugPrint;
    for (final line in captured) {
      if (line.contains('BackdropFilter') ||
          line.contains('GlassBackdrop') ||
          line.contains('_PaneBlur')) {
        marks.add(line);
      }
    }
    debugPrint('PAINTPROBE any paint marks at all: ${captured.length}');
    debugPrint('PAINTPROBE backdrop paint marks in 30 idle frames: ${marks.length}');
    for (final m in marks.take(3)) {
      debugPrint('PAINTPROBE mark: $m');
    }
    app.dispose();
  });
}
