import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';

void main() {
  test('schema 29 upgrades without overwriting existing records', () async {
    final dir = await Directory.systemTemp.createTemp('upgrade-');
    final file = File('${dir.path}/old.db');
    var db = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(() async {
      await db.close();
      await dir.delete(recursive: true);
    });
    await db.customStatement('CREATE TABLE legacy (id INTEGER PRIMARY KEY)');
    await db.customStatement('INSERT INTO legacy VALUES (17)');
    await db.customStatement('DROP TABLE IF EXISTS feature_records');
    await db.customStatement('PRAGMA user_version=29');
    await db.close();
    db = AppDatabase.forTesting(NativeDatabase(file));
    await db.customStatement(
      "INSERT INTO feature_records(kind,entity_id,payload) VALUES ('a','17','{}'),('b','17','{}')",
    );
    expect(
      (await db.customSelect('SELECT * FROM feature_records').get()).length,
      2,
    );
    expect(
      (await db.customSelect('SELECT id FROM legacy').getSingle()).read<int>(
        'id',
      ),
      17,
    );
  });
}
