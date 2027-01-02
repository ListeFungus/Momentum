import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:sqlite3/common.dart';

import 'calendar_dates.dart';

// Some bundled SQLite builds omit localtime. Resolve the date with the same
// Dart runtime as the task scheduler. The callback has no side effects.
void registerCalendarDay(CommonDatabase db) {
  db.createFunction(
    functionName: 'momentum_local_day',
    argumentCount: const AllowedArgumentCount(1),
    directOnly: false,
    function: (args) {
      final stamp = args.single;
      if (stamp is! int || stamp.abs() > 8640000000000) return null;
      final local = DateTime.fromMillisecondsSinceEpoch(stamp * 1000);
      if (local != DateTime(local.year, local.month, local.day)) return null;
      return local.toIso8601String().split('T').first;
    },
  );
}

/// Local-only index of the day intended by a stored midnight. No task IDs or
/// answers. A timestamp without a known day must never be rounded or guessed.
class LocalCalendarDays {
  LocalCalendarDays(this.db);
  final GeneratedDatabase db;
  final _columns = <String, Set<String>>{};
  bool _account = false;

  Future<void> install({required bool account}) async {
    // Scratch databases used only to validate an import have no native setup.
    final registered =
        await db
            .customSelect(
              "SELECT 1 FROM pragma_function_list WHERE name='momentum_local_day' LIMIT 1",
            )
            .getSingleOrNull();
    if (registered == null) return;
    _account = account;
    final schema =
        await db.customSelect('''
      SELECT m.name AS tbl, p.name AS col
      FROM sqlite_master m, pragma_table_info(m.name) p
      WHERE m.type='table'
    ''').get();
    var installed = false;
    for (final row in schema) {
      final table = row.read<String>('tbl');
      final field = row.read<String>('col');
      if (table == 'local_calendar_days') installed = true;
      if (calendarDateColumns[table]?.contains(field) ?? false) {
        _columns.putIfAbsent(table, () => {}).add(field);
      }
    }
    if (!installed) {
      await db.transaction(() async {
        await db.customStatement('''
          CREATE TABLE local_calendar_days (stamp INTEGER PRIMARY KEY, day TEXT NOT NULL)
        ''');
        for (final table in _columns.entries) {
          for (final key in table.value) {
            await db.customStatement(_remember(key, 'FROM "${table.key}"'));
          }
        }
      });
    } else {
      await _align();
    }
    // Connection-local so old clients and external tools never depend on
    // triggers from another version. Imports and remote writes use them too.
    for (final table in _columns.entries) {
      final fields = table.value;
      final body = fields.map((key) => _remember('NEW.$key', '')).join(';\n');
      for (final event in ['INSERT', 'UPDATE OF ${fields.join(',')}']) {
        await db.customStatement('''
          CREATE TEMP TRIGGER days_${table.key}_${event.split(' ').first}
          AFTER $event ON "${table.key}" BEGIN $body; END
        ''');
      }
    }
  }

  String _remember(String stamp, String source) => '''
    INSERT INTO local_calendar_days(stamp,day)
    SELECT $stamp, momentum_local_day($stamp) $source
    WHERE $stamp IS NOT NULL AND momentum_local_day($stamp) IS NOT NULL
    ON CONFLICT(stamp) DO NOTHING
  ''';

  Future<void> refresh() async {
    await db.customSelect('SELECT 1').getSingle();
    if (_columns.isNotEmpty && await _align()) {
      db.markTablesUpdated(
        db.allTables
            .where((t) => _columns.containsKey(t.actualTableName))
            .toSet(),
      );
    }
  }

  // Read and apply the map in one transaction. Two successive resume events
  // must never both apply a move that overlaps the previous day's stamp.
  Future<bool> _align() => db.transaction(() async {
    final changed =
        await db.customSelect('''
      SELECT stamp,day FROM local_calendar_days WHERE momentum_local_day(stamp) IS NOT day
    ''').get();
    if (changed.isEmpty) return false;
    final moves = <int, int>{};
    for (final row in changed) {
      final stamp = row.read<int>('stamp');
      final day = row.read<String>('day');
      final local = DateTime.tryParse(day);
      if (local == null || local.isUtc) continue;
      final original =
          DateTime.utc(
            local.year,
            local.month,
            local.day,
          ).millisecondsSinceEpoch ~/
          1000;
      if ((original - stamp).abs() > 14 * 3600 ||
          local.hour != 0 ||
          local.toIso8601String().split('T').first != day) {
        continue;
      }
      final target = local.millisecondsSinceEpoch ~/ 1000;
      if (target != stamp) moves[stamp] = target;
    }
    if (moves.isEmpty) return false;
    // Keep absolute response times and revisions untouched. Projecting the
    // same dates in another zone is not a new account operation.
    final overlap = moves.values.any(moves.containsKey);
    await db.customStatement(
      'CREATE TEMP TABLE day_moves (stamp INTEGER PRIMARY KEY, target INTEGER NOT NULL)',
    );
    await db.batch((b) {
      for (final move in moves.entries) {
        b.customStatement('INSERT INTO day_moves VALUES (?,?)', [
          move.key,
          move.value,
        ]);
      }
    });
    if (_account) {
      await db.customStatement(
        'UPDATE sync_context SET applying_remote=1 WHERE id=1',
      );
      await _alignQueue('sync_outbox', ['before_json', 'after_json'], moves);
      await _alignQueue('sync_inbox', ['data_json'], moves);
    }
    for (final table in _columns.entries) {
      var fields = table.value;
      if (table.key == 'task_entries' && overlap) {
        await shiftOverlappingOccurrences(moves);
        fields = fields.difference({'scheduled_date'});
        if (fields.isEmpty) continue;
      }
      final assignments = fields.map(
        (key) =>
            '$key=coalesce((SELECT target FROM day_moves WHERE stamp=$key),$key)',
      );
      final condition = fields.map(
        (key) => '$key IN (SELECT stamp FROM day_moves)',
      );
      await db.customStatement(
        'UPDATE "${table.key}" SET ${assignments.join(', ')} WHERE ${condition.join(' OR ')}',
      );
    }
    if (_account) {
      await db.customStatement(
        'UPDATE sync_context SET applying_remote=0 WHERE id=1',
      );
    }
    await db.customStatement(
      'DELETE FROM local_calendar_days WHERE stamp IN (SELECT stamp FROM day_moves)',
    );
    await db.customStatement(_remember('target', 'FROM day_moves'));
    await db.customStatement('DROP TABLE day_moves');
    return true;
  });

  /// UTC+14 and UTC−10 can reuse the previous or next day's midnight. Move
  /// the outer dates first to keep UNIQUE(task_id, scheduled_date) valid.
  Future<void> shiftOverlappingOccurrences(Map<int, int> moves) async {
    final earlier = moves.keys.where((s) => moves[s]! < s).toList()..sort();
    final later = moves.keys.where((s) => moves[s]! > s).toList()..sort();
    await db.batch((b) {
      for (final stamp in [...earlier, ...later.reversed]) {
        b.customStatement(
          'UPDATE task_entries SET scheduled_date=? WHERE scheduled_date=?',
          [moves[stamp], stamp],
        );
      }
    });
  }

  Future<void> _alignQueue(
    String queue,
    List<String> images,
    Map<int, int> moves,
  ) async {
    final rows =
        await db
            .customSelect(
              'SELECT rowid AS rid,table_name,${images.join(',')} FROM $queue',
            )
            .get();
    for (final row in rows) {
      final keys = _columns[row.read<String>('table_name')];
      if (keys == null) continue;
      for (final column in images) {
        final payload = row.readNullable<String>(column);
        if (payload == null) continue;
        final data = jsonDecode(payload) as Map<String, dynamic>;
        var changed = false;
        for (final key in keys) {
          final target = moves[data[key]];
          if (target == null) continue;
          data[key] = target;
          changed = true;
        }
        if (changed) {
          await db.customStatement(
            'UPDATE $queue SET $column=? WHERE rowid=?',
            [jsonEncode(data), row.read<int>('rid')],
          );
        }
      }
    }
  }
}
