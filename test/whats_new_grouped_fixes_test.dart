// The launch card's short line: several small fixes gathered into one row that
// says what improved and opens to each of them.
//
// His ruling: a fix that does not change a screen joins the short line; a
// feature, or a change a reader can see, keeps its own row; and the line is the
// fixes' own words joined, never a sentence written for the card, so it cannot
// say more or less than they do.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:expensy/l10n/app_localizations.dart';
import 'package:expensy/screens/whats_new_screen.dart';
import 'package:expensy/utils/numerals.dart';
import 'package:expensy/utils/service_localizations.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'support/test_theme.dart';

ChangeItem _fix(String title, {String? improves, String? improvesAr}) =>
    ChangeItem(Icons.check_rounded, title, 'detail',
        kind: ChangeKind.fix, improves: improves, improvesAr: improvesAr);

ChangeItem _feature(String title) =>
    ChangeItem(Icons.star_rounded, title, 'detail', kind: ChangeKind.feature);

ReleaseNotes _notes(List<ChangeItem> items) => ReleaseNotes(
    '1.22.23.0.192', 'Short Line', const Color(0xFF6FD0A8), items,
    headlineAr: 'سطر قصير');

String _drawn(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((t) => t.data ?? '')
    .join('\n');

Future<void> _pump(WidgetTester tester, String lang, ReleaseNotes notes) async {
  await initializeDateFormatting(lang);
  ServiceLocalizations.setLanguageCode(lang);
  await tester.pumpWidget(MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: Locale(lang),
    theme: testTheme(),
    home: Scaffold(
      body: SingleChildScrollView(
        child: KindGroups(
            notes: notes,
            isAr: lang == 'ar',
            active: true,
            keyPrefix: 't'),
      ),
    ),
  ));
  for (var i = 0; i < 6; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}


// ---------------------------------------------------------------- frames

const Key _shotKey = Key('shot');

Future<ByteData> _fontBytes(String path) async {
  try {
    return await rootBundle.load(path);
  } catch (_) {
    return ByteData.view(File(path).readAsBytesSync().buffer);
  }
}

Future<void> _loadFonts() async {
  final inter =
      FontLoader('Inter')..addFont(_fontBytes('assets/fonts/Inter.ttf'));
  await inter.load();
  final tajawal = FontLoader('Tajawal')
    ..addFont(_fontBytes('assets/fonts/Tajawal-Regular.ttf'))
    ..addFont(_fontBytes('assets/fonts/Tajawal-Medium.ttf'))
    ..addFont(_fontBytes('assets/fonts/Tajawal-Bold.ttf'));
  await tajawal.load();
  final root = Platform.environment['FLUTTER_ROOT'];
  if (root != null) {
    final icons = File(
        '$root/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (icons.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
      await loader.load();
    }
  }
}

Widget _framed(Widget home, Locale locale) => MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
          brightness: Brightness.dark,
          fontFamily: locale.languageCode == 'ar' ? 'Tajawal' : 'Inter'),
      home: RepaintBoundary(key: _shotKey, child: home),
    );

void _frames() {
  testWidgets('frames: a build with a feature and four small fixes, both ways',
      (tester) async {
    await _loadFonts();
    tester.view.devicePixelRatio = 3.0;
    tester.view.physicalSize = const Size(1170, 2400);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    Directory('build/screenshots').createSync(recursive: true);

    Future<void> shot(String name) async {
      final boundary =
          tester.renderObject<RenderRepaintBoundary>(find.byKey(_shotKey));
      await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2.0);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        File('build/screenshots/$name.png')
            .writeAsBytesSync(data!.buffer.asUint8List());
      });
      expect(File('build/screenshots/$name.png').lengthSync(),
          greaterThan(20000));
    }

    final notes = ReleaseNotes(
      '1.22.23.0.192',
      'Short Line',
      const Color(0xFF6FD0A8),
      <ChangeItem>[
        const ChangeItem(Icons.account_balance_wallet_rounded,
            'A new screen for the month ahead', 'detail',
            kind: ChangeKind.feature),
        _fix('The counts say the plural the language asks for',
            improves: 'the Arabic counts',
            improvesAr: 'نصوص العدّ العربية'),
        _fix('The home-screen widget is the word the app already used',
            improves: 'the widget word', improvesAr: 'كلمة الأداة'),
        _fix('The arrow points the way it is going',
            improves: 'the folded arrow', improvesAr: 'السهم المطوي'),
        _fix('The category delete asks before it says done',
            improves: 'the category delete', improvesAr: 'حذف التصنيف'),
      ],
      headlineAr: 'سطر قصير',
    );

    for (final lang in ['en', 'ar']) {
      await tester.pumpWidget(const SizedBox());
      await tester.pumpAndSettle();
      await tester.pumpWidget(_framed(
          Scaffold(
              body: SingleChildScrollView(
                  child: KindGroups(
                      notes: notes,
                      isAr: lang == 'ar',
                      active: true,
                      keyPrefix: 'f'))),
          Locale(lang)));
      await tester.pumpAndSettle();
      await shot('grouped-fixes-$lang');

      await tester.tap(find.byKey(const Key('grouped_f_fix')));
      await tester.pumpAndSettle();
      await shot('grouped-fixes-$lang-open');
    }
  });
}

void main() {
  _frames();
  test('the line is the phrases joined, and nothing of its own', () {
    final items = <ChangeItem>[
      _fix('A', improves: 'the Arabic counts'),
      _fix('B', improves: 'the widget word'),
      _fix('C', improves: 'the folded arrow'),
      _fix('D', improvesAr: 'بدون', improves: 'the sign-in'),
    ];
    expect(groupedSummary(items, isAr: false),
        'The Arabic counts, the widget word, the folded arrow and the sign-in');
    expect(groupedCount(items), 4);
  });

  test('one fix, or none, is not a group', () {
    expect(groupedSummary(<ChangeItem>[_fix('A', improves: 'one')],
        isAr: false), isNull);
    expect(groupedSummary(<ChangeItem>[_fix('A')], isAr: false), isNull);
    expect(groupedSummary(<ChangeItem>[], isAr: false), isNull);
  });

  test('a line about the record is never counted in', () {
    final items = <ChangeItem>[
      _fix('A', improves: 'the Arabic counts'),
      _fix('B', improves: 'the widget word'),
      const ChangeItem(Icons.check_rounded, 'Correction to this entry', 'x',
          kind: ChangeKind.fix, audit: true, improves: 'paperwork'),
    ];
    expect(groupedSummary(items, isAr: false),
        'The Arabic counts and the widget word');
    expect(groupedCount(items), 2);
  });

  testWidgets('the small fixes are one line, the feature keeps its row',
      (tester) async {
    final notes = _notes(<ChangeItem>[
      _feature('A whole new screen'),
      _fix('The counts say the plural', improves: 'the Arabic counts'),
      _fix('The widget says the word the app already used', improves: 'the widget word'),
    ]);
    await _pump(tester, 'en', notes);
    final drawn = _drawn(tester);
    expect(drawn, contains('The Arabic counts and the widget word'),
        reason: 'the line is what the fixes say they improved');
    expect(drawn, contains('2'), reason: 'the count sits beside it');
    expect(drawn, contains('A whole new screen'),
        reason: 'a feature keeps its own row');
    expect(drawn, isNot(contains('The counts say the plural')),
        reason: 'the fixes are behind the line, not above it');
    expect(find.byKey(const Key('grouped_t_fix')), findsOneWidget);
  });

  testWidgets('opening the line lists each fix on its own', (tester) async {
    final notes = _notes(<ChangeItem>[
      _fix('The counts say the plural', improves: 'the Arabic counts'),
      _fix('The widget says the word the app already used', improves: 'the widget word'),
    ]);
    await _pump(tester, 'en', notes);
    await tester.tap(find.byKey(const Key('grouped_t_fix')));
    await tester.pumpAndSettle();
    final drawn = _drawn(tester);
    expect(drawn, contains('The counts say the plural'));
    expect(drawn, contains('The widget says the word the app already used'));
  });

  testWidgets('a fix no phrase can sum up keeps its own row', (tester) async {
    final notes = _notes(<ChangeItem>[
      _fix('The counts say the plural', improves: 'the Arabic counts'),
      _fix('The widget says the word the app already used', improves: 'the widget word'),
      _fix('The pay button moved out from under the add button'),
    ]);
    await _pump(tester, 'en', notes);
    final drawn = _drawn(tester);
    expect(drawn, contains('The Arabic counts and the widget word'));
    expect(drawn, contains('2'), reason: 'it stands for two, not three');
    expect(drawn, contains('The pay button moved out from under the add button'),
        reason: 'work the line cannot sum up is not hidden behind it');
  });

  testWidgets('the Arabic line joins the phrases in Arabic, with its figure',
      (tester) async {
    final notes = _notes(<ChangeItem>[
      _fix('A',
          improves: 'the Arabic counts',
          improvesAr: 'نصوص العدّ العربية'),
      _fix('B', improves: 'the widget word', improvesAr: 'كلمة الأداة'),
    ]);
    await _pump(tester, 'ar', notes);
    final drawn = _drawn(tester);
    expect(drawn, contains('نصوص العدّ العربية وكلمة الأداة'));
    expect(drawn, contains(Numerals.count(2)),
        reason: 'the figure comes from the numeral formatting, not the string');
    expect(drawn, isNot(contains('2')));
  });
}
