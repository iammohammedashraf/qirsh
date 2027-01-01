// test/upgrade_v55_test.dart
//
// A v54 install upgrading to v55. جمعية reminders ship on, and a circle that
// was written before the default changed still carries the old 0 - the app
// cannot tell that apart from a switch he turned off, so the migration turns
// it on once. What matters: the circle's own figures survive untouched, and a
// circle added after the upgrade starts on.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:drift/native.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:expensy/database/app_database.dart';
import 'helpers/platform_mocks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('v54 -> v55 upgrade', () {
    late File dbFile;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      mockBackupPlatformChannels();
      dbFile = File(
          '${Directory.systemTemp.path}/expensy_v55_$pid.sqlite');
      if (dbFile.existsSync()) dbFile.deleteSync();
    });

    tearDown(() {
      if (dbFile.existsSync()) dbFile.deleteSync();
    });

    test('an existing circle keeps its figures and its reminder comes on',
        () async {
      var db = AppDatabase(NativeDatabase(dbFile));
      await db.customInsert(
        "INSERT INTO gam3yas (id, name, monthly_amount, duration_months,"
        " start_date, months_paid, currency, reminder_enabled, reminder_time,"
        " created_at) VALUES"
        " ('g1', 'Family circle', 500, 10, '2026-01-05T00:00:00.000', 2,"
        " 'EGP', 0, '09:00', '2026-01-01T00:00:00.000')",
      );
      await db.close();

      db = AppDatabase(NativeDatabase(dbFile));
      await db.customStatement('PRAGMA user_version = 54');
      await db.close();

      // Reopen: onUpgrade(54 -> 55) runs the real migration block.
      db = AppDatabase(NativeDatabase(dbFile));
      AppDatabase.setInstanceForTesting(db);

      final row = await db
          .customSelect("SELECT * FROM gam3yas WHERE id = 'g1'")
          .getSingle();
      expect(row.read<int>('reminder_enabled'), 1);
      // Nothing else moved.
      expect(row.read<String>('name'), 'Family circle');
      expect(row.read<double>('monthly_amount'), 500);
      expect(row.read<int>('duration_months'), 10);
      expect(row.read<int>('months_paid'), 2);
      expect(row.read<String>('reminder_time'), '09:00');

      await db.close();
      AppDatabase.setInstanceForTesting(null);
    });

    test('a circle added after the upgrade starts with its reminder on',
        () async {
      var db = AppDatabase(NativeDatabase(dbFile));
      await db.customStatement('PRAGMA user_version = 54');
      await db.close();

      db = AppDatabase(NativeDatabase(dbFile));
      AppDatabase.setInstanceForTesting(db);
      await db.customInsert(
        "INSERT INTO gam3yas (id, name, monthly_amount, duration_months,"
        " start_date, created_at) VALUES"
        " ('g2', 'Work circle', 300, 6, '2026-02-01T00:00:00.000',"
        " '2026-01-01T00:00:00.000')",
      );

      final row = await db
          .customSelect("SELECT * FROM gam3yas WHERE id = 'g2'")
          .getSingle();
      expect(row.read<int>('reminder_enabled'), 1);

      await db.close();
      AppDatabase.setInstanceForTesting(null);
    });
  });
}
