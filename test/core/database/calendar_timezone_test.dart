import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/backup/backup_service.dart';
import 'package:momentum/core/database/account_change_journal.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/database/calendar_dates.dart';
import 'package:momentum/core/database/local_calendar_days.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:sqlite3/sqlite3.dart';

// Use the same on-disk database for each round trip. Only the test fixture's
// local-midnight encoding changes, never the machine's time zone.
void main() {
  const offsetByDay = {
    '2026-03-29': 1,
    '2026-03-30': 2,
    '2026-10-25': 2,
    '2026-10-26': 1,
  };
  final end = DateTime(2026, 10, 26);
  test(
    'Datumsgrenze verschiebt benachbarte Instanzen in beide Richtungen',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = AufgabenRepository(db, now: () => end);
      await repo.createTask(
        name: 'Täglich',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: null,
        startDate: DateTime(2026, 10, 23),
        recurrence: 'daily',
      );
      await repo.ensureTaskInstancesUpToDate();
      Future<Map<String, int>> occurrences() async => {
        for (final entry in await db.select(db.taskEntries).get())
          entry.id: entry.scheduledDate.millisecondsSinceEpoch ~/ 1000,
      };
      final initial = await occurrences();
      expect(initial, hasLength(4));
      final days = LocalCalendarDays(db);
      final moves = {for (final stamp in initial.values) stamp: stamp + 86400};
      expect(moves.values.any(moves.containsKey), isTrue);
      await db.transaction(() => days.shiftOverlappingOccurrences(moves));
      expect(
        await occurrences(),
        initial.map((id, stamp) => MapEntry(id, moves[stamp])),
      );
      await db.transaction(
        () => days.shiftOverlappingOccurrences({
          for (final move in moves.entries) move.value: move.key,
        }),
      );
      expect(await occurrences(), initial);
    },
  );

  test('Erster Start übernimmt nur eindeutig lokale Mitternacht', () async {
    final dir = await Directory.systemTemp.createTemp('momentum-old-zone-');
    final file = File('${dir.path}/old.sqlite');
    addTearDown(() => dir.delete(recursive: true));
    final old = AppDatabase.forTesting(NativeDatabase(file));
    final repo = AufgabenRepository(old, now: () => end);
    await repo.createQuickTask('Bestand');
    await old.customStatement(
      'UPDATE task_entries SET scheduled_date=scheduled_date+1800',
    );
    final before = await _snapshot(old);
    await old.close();
    final db = AppDatabase.forTesting(
      NativeDatabase(file, setup: registerCalendarDay),
    );
    addTearDown(db.close);
    await Future.wait([db.refreshCalendarDays(), db.refreshCalendarDays()]);
    final labels =
        await db.customSelect('SELECT day FROM local_calendar_days').get();
    expect(labels.map((r) => r.read<String>('day')), ['2026-10-26']);
    expect(await _snapshot(db), before);
  });

  for (final account in [false, true]) {
    test('Lokale Tage nach Zeitzonenwechsel, Kontodatenbank $account', () async {
      final dir = await Directory.systemTemp.createTemp('momentum-zone-');
      final file = File('${dir.path}/test.sqlite');
      addTearDown(() => dir.delete(recursive: true));
      AppDatabase open() => AppDatabase.forTesting(
        NativeDatabase(
          file,
          setup: (db) {
            db.execute('PRAGMA synchronous=OFF');
            registerCalendarDay(db);
          },
        ),
        account: account,
      );
      final source = open();
      final repo = AufgabenRepository(source, now: () => end);
      for (final day in offsetByDay.keys) {
        await repo.createQuickTask(day, dueDate: DateTime.parse(day));
      }
      final firstTask = (await source.select(source.aufgaben).get()).firstWhere(
        (task) => task.name == '2026-03-29',
      );
      await repo.setTaskCompleted(
        taskId: firstTask.id,
        scheduledDate: firstTask.dueDate!,
        isCompleted: true,
        performedOn: firstTask.dueDate!,
      );
      final index =
          await source
              .customSelect('SELECT day FROM local_calendar_days')
              .get();
      expect(
        index.map((row) => row.read<String>('day')),
        unorderedEquals(offsetByDay.keys),
      );
      if (account) {
        final journal = await source.accountJournal();
        final entry =
            (await source
                    .customSelect(
                      'SELECT * FROM task_entries WHERE performed_on IS NOT NULL',
                    )
                    .getSingle())
                .data;
        await journal.stage([
          RemoteAccountRow('task_entries', [entry['id']!], entry),
          const RemoteAccountRow('task_entries', ['deleted'], null),
        ]);
      }
      final before = await _snapshot(source);
      final backup = await BackupService(source).export();
      await source.close();

      for (final offset in [null, 0, 330]) {
        final raw = sqlite3.open(file.path);
        try {
          raw.execute('BEGIN');
          _moveFixture(raw, offsetByDay, minutes: offset, account: account);
          raw.execute('COMMIT');
        } finally {
          raw.dispose();
        }
        final target = open();
        try {
          final entries = await target.select(target.taskEntries).get();
          expect(
            entries.map((e) => e.scheduledDate),
            unorderedEquals(offsetByDay.keys.map(DateTime.parse)),
          );
          expect(await _snapshot(target), before);
          expect(
            await AufgabenRepository(
              target,
              now: () => end,
            ).ensureTaskInstancesUpToDate(),
            0,
          );
          expect(await _snapshot(target), before);
          final prepared = await BackupService(target).prepare(backup);
          expect(prepared.hasAmbiguousDays, isFalse);
        } finally {
          await target.close();
        }
      }
    });
  }
}

Future<Map<String, Object?>> _snapshot(AppDatabase db) async => {
  for (final table in [
    'aufgaben',
    'task_definition_versions',
    'task_entries',
    if (db.isAccountDatabase) 'sync_outbox',
    if (db.isAccountDatabase) 'sync_inbox',
  ])
    table:
        (await db.customSelect('SELECT * FROM $table ORDER BY rowid').get())
            .map(
              (row) => {
                for (final cell in row.data.entries)
                  cell.key:
                      cell.key.endsWith('_json') && cell.value is String
                          ? jsonDecode(cell.value as String)
                          : cell.value,
              },
            )
            .toList(),
};

void _moveFixture(
  Database raw,
  Map<String, int> offsets, {
  required int? minutes,
  required bool account,
}) {
  if (account) raw.execute('UPDATE sync_context SET applying_remote=1');
  raw.execute(
    'CREATE TABLE IF NOT EXISTS local_calendar_days (stamp INTEGER PRIMARY KEY, day TEXT NOT NULL)',
  );
  raw.execute('DELETE FROM local_calendar_days');
  for (final entry in offsets.entries) {
    final local = DateTime.parse(entry.key).millisecondsSinceEpoch ~/ 1000;
    final stamp =
        DateTime.parse('${entry.key}T00:00:00Z').millisecondsSinceEpoch ~/
            1000 -
        (minutes ?? entry.value * 60) * 60;
    for (final table in calendarDateColumns.entries) {
      for (final field in table.value) {
        raw.execute('UPDATE ${table.key} SET $field=? WHERE $field=?', [
          stamp,
          local,
        ]);
        if (account) {
          for (final image in ['before_json', 'after_json', 'data_json']) {
            final queue = image == 'data_json' ? 'sync_inbox' : 'sync_outbox';
            raw.execute(
              "UPDATE $queue SET $image=json_replace($image, '\$.$field', ?) WHERE table_name=? AND json_extract($image, '\$.$field')=?",
              [stamp, table.key, local],
            );
          }
        }
      }
    }
    raw.execute(
      'INSERT OR REPLACE INTO local_calendar_days (stamp,day) VALUES (?,?)',
      [stamp, entry.key],
    );
  }
  if (account) raw.execute('UPDATE sync_context SET applying_remote=0');
}
