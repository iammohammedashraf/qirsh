// test/entry_card_no_hero_dot_test.dart
// The hero on the entry card drew a dot beside its eyebrow. It carried no
// meaning, and on a card where it was the only one it read as an unexplained
// status marker, so he asked for it off every figure.
//
// The guard is on the source: the hero has no dot to draw, so no form can ask
// for one. The frame beside it is one representative form, drawn in both
// languages, so the change is looked at rather than only asserted.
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
import 'package:expensy/providers/app_provider.dart';
import 'package:expensy/screens/assets_screen.dart';
import 'package:expensy/utils/service_localizations.dart';
import 'package:expensy/widgets/entry_card.dart';

import 'support/capture.dart';
import 'support/publish_ledger.dart';
import 'support/test_theme.dart';

Future<void> _capture(WidgetTester tester, String name) async {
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

  test('the hero has no dot to draw', () {
    final ember = File('lib/theme/ember.dart').readAsStringSync();
    final card = File('lib/widgets/entry_card.dart').readAsStringSync();
    expect(ember.contains('dotColor'), isFalse,
        reason: 'the hero still carries a dot colour');
    expect(card.contains('dotColor'), isFalse,
        reason: 'the entry card still passes a dot colour to its hero');
    // The dot itself: the 9x9 circle the hero used to paint beside the eyebrow.
    expect(ember.contains('BoxShape.circle,\n                    ),'),
        isFalse,
        reason: 'a circle is still painted in the hero');
  });

  for (final lang in ['en', 'ar']) {
    testWidgets('one entry form on the shared card ($lang)', (tester) async {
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

      final app = await seedPublishLedger(homeExtras: false);
      await tester.pumpWidget(ChangeNotifierProvider<AppProvider>.value(
        value: app,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: Locale(lang),
          theme: testTheme(),
          builder: (context, nav) => RepaintBoundary(key: shotKey, child: nav!),
          home: const Scaffold(body: AssetsScreen()),
        ),
      ));
      await settle(tester);
      AssetsScreen.openAssetSheet(tester.element(find.byType(AssetsScreen)));
      await settle(tester);

      expect(find.byType(EntryCard), findsOneWidget,
          reason: 'the asset form is drawn on the shared entry card');
      await _capture(tester, 'round9-entry-card-$lang');
    });
  }
}
