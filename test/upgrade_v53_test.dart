// test/upgrade_v53_test.dart
// A v52 install upgrading to v53: the three statement columns are dropped from
// a file-backed database, user_version is set back to 52, and reopening runs the
// real v53 migration block. What matters is that the card he already has keeps
// its rows and its stored statement figure, and that the new columns arrive
// empty rather than with something invented.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'helpers/platform_mocks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('v52 -> v53 upgrade', () {
    late File dbFile;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      mockBackupPlatformChannels();
      dbFile = File(
          '${Directory.systemTemp.path}/expensy_v53_${DateTime.now().microsecondsSinceEpoch}.sqlite');
    });

    tearDown(() {
      if (dbFile.existsSync()) dbFile.deleteSync();
    });

    test('a card keeps its statement figure and gets the new columns empty',
        () async {
      var db = AppDatabase(NativeDatabase(dbFile));
      await db.customInsert(
        "INSERT INTO accounts (id, name, type, balance, currency, color_value,"
        " statement_day, due_day, statement_amount, statement_amount_date,"
        " statement_amount_source, created_at) VALUES"
        " ('card1', 'CIB Credit', 'credit', -500, 'EGP', 4280265386,"
        " 25, 10, 7420.5, '2026-12-25T00:00:00.000', 'bank',"
        " '2026-12-01T00:00:00.000')",
      );
      await db.close();

      db = AppDatabase(NativeDatabase(dbFile));
      for (final sql in const [
        'ALTER TABLE accounts DROP COLUMN statement_minimum_due',
        'ALTER TABLE accounts DROP COLUMN statement_minimum_due_date',
        'ALTER TABLE accounts DROP COLUMN statement_due_date',
      ]) {
        await db.customStatement(sql);
      }
      await db.customStatement('PRAGMA user_version = 52');
      await db.close();

      // Reopen: onUpgrade(52 -> 53) runs the real migration block.
      db = AppDatabase(NativeDatabase(dbFile));
      AppDatabase.setInstanceForTesting(db);

      final accounts = await db.getAccounts();
      expect(accounts.length, 1);
      final card = accounts.first;
      expect(card.name, 'CIB Credit');
      expect(card.statementAmount, 7420.5,
          reason: 'the figure he already had survives the upgrade');
      expect(card.statementAmountSource, 'bank');
      expect(card.statementMinimumDue, isNull,
          reason: 'nothing is invented for a statement that never said one');
      expect(card.statementMinimumDueDate, isNull);
      expect(card.statementDueDate, isNull);

      await db.close();
      AppDatabase.setInstanceForTesting(null);
    });
  });
}
