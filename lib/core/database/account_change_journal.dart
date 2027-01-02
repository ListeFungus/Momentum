import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:momentum/core/database/personal_tables.dart';

/// Captures writes from the existing repositories, including cascades, in the
/// same SQLite transaction as the original data. Uses separate tables from
/// personal backup and from the projections that the app reads.
class AccountChangeJournal {
  const AccountChangeJournal(this.database);

  final GeneratedDatabase database;

  Future<void> install() async {
    await database.customStatement('''
      CREATE TABLE IF NOT EXISTS sync_context (
        id INTEGER NOT NULL PRIMARY KEY CHECK (id = 1),
        operation_id TEXT,
        applying_remote INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await database.customStatement('''
      INSERT OR IGNORE INTO sync_context (id) VALUES (1)
    ''');
    await database.customStatement('''
      CREATE TABLE IF NOT EXISTS sync_outbox (
        sequence INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
        operation_id TEXT NOT NULL,
        table_name TEXT NOT NULL,
        row_key TEXT NOT NULL,
        before_json TEXT,
        after_json TEXT
      )
    ''');
    await database.customStatement('''
      CREATE INDEX IF NOT EXISTS sync_outbox_operation
      ON sync_outbox (operation_id, sequence)
    ''');
    await database.customStatement('''
      CREATE TABLE IF NOT EXISTS sync_position (
        id INTEGER NOT NULL PRIMARY KEY CHECK (id = 1),
        cursor INTEGER NOT NULL DEFAULT 0,
        complete INTEGER NOT NULL DEFAULT 0,
        paused INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await database.customStatement('''
      INSERT OR IGNORE INTO sync_position (id) VALUES (1)
    ''');
    await database.customStatement('''
      CREATE TABLE IF NOT EXISTS sync_inbox (
        table_name TEXT NOT NULL,
        row_key TEXT NOT NULL,
        data_json TEXT,
        PRIMARY KEY (table_name, row_key)
      )
    ''');
    await database.customStatement('''
      CREATE TABLE IF NOT EXISTS sync_requests (
        sequence INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
        operation_id TEXT NOT NULL UNIQUE,
        payload TEXT NOT NULL,
        rejected INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await database.customStatement('''
      CREATE TABLE IF NOT EXISTS sync_projections (
        cache_key TEXT NOT NULL PRIMARY KEY,
        payload TEXT NOT NULL
      )
    ''');
    for (final table in database.allTables) {
      if (personalTables.containsKey(table.actualTableName)) {
        await _installTriggers(table);
      }
    }
  }

  Future<void> _installTriggers(TableInfo table) async {
    final name = table.actualTableName;
    final columns = table.$columns.map((column) => column.$name).toList();
    final keyColumns = table.$primaryKey.map((column) => column.$name);
    String row(String qualifier) =>
        'json_object(${columns.map((column) => "'$column', $qualifier.${_quote(column)}").join(', ')})';
    String key(String qualifier) =>
        'json_array(${keyColumns.map((column) => '$qualifier.${_quote(column)}').join(', ')})';
    final changed = columns
        .map((column) {
          final quoted = _quote(column);
          return 'OLD.$quoted IS NOT NEW.$quoted';
        })
        .join(' OR ');

    await _trigger(name, 'insert', key('NEW'), 'NULL', row('NEW'));
    await _trigger(name, 'delete', key('OLD'), row('OLD'), 'NULL');
    // The usual repository update retains the key. An imported/migrated row
    // that changes a key is represented as an explicit deletion and insertion.
    final sameKey = '${key('OLD')} = ${key('NEW')}';
    await _trigger(
      name,
      'update',
      key('NEW'),
      row('OLD'),
      row('NEW'),
      when: '($changed) AND $sameKey',
    );
    await _trigger(
      name,
      'update',
      key('OLD'),
      row('OLD'),
      'NULL',
      nameSuffix: '_previous_key',
      when: 'NOT ($sameKey)',
    );
    await _trigger(
      name,
      'update',
      key('NEW'),
      'NULL',
      row('NEW'),
      nameSuffix: '_new_key',
      when: 'NOT ($sameKey)',
    );
  }

  Future<void> _trigger(
    String table,
    String action,
    String key,
    String before,
    String after, {
    String nameSuffix = '',
    String when = '1',
  }) => database.customStatement('''
    CREATE TRIGGER IF NOT EXISTS ${_quote('sync_${table}_$action$nameSuffix')}
    AFTER $action ON ${_quote(table)}
    WHEN (SELECT applying_remote FROM sync_context WHERE id = 1) = 0 AND ($when)
    BEGIN
      INSERT INTO sync_outbox (operation_id, table_name, row_key, before_json, after_json)
      VALUES (
        coalesce((SELECT operation_id FROM sync_context WHERE id = 1), lower(hex(randomblob(16)))),
        '$table', $key, $before, $after
      );
    END
  ''');

  String _quote(String identifier) => '"${identifier.replaceAll('"', '""')}"';

  Future<T> group<T>(Future<T> Function() action) async {
    final previous = (await database
            .customSelect('SELECT operation_id FROM sync_context WHERE id = 1')
            .getSingle())
        .readNullable<String>('operation_id');
    if (previous != null) return action();

    await database.customStatement('''
      UPDATE sync_context SET operation_id = lower(hex(randomblob(16))) WHERE id = 1
    ''');
    try {
      return await action();
    } finally {
      await database.customStatement('''
        UPDATE sync_context SET operation_id = NULL WHERE id = 1
      ''');
    }
  }

  Future<List<AccountChange>> nextOperation() async {
    final rows =
        await database.customSelect('''
      SELECT * FROM sync_outbox
      WHERE operation_id = (
        SELECT operation_id FROM sync_outbox ORDER BY sequence LIMIT 1
      )
      ORDER BY sequence
    ''').get();
    return rows.map(AccountChange.fromRow).toList(growable: false);
  }

  Future<int> pendingOperations() async {
    final row =
        await database
            .customSelect(
              'SELECT count(DISTINCT operation_id) AS pending FROM sync_outbox',
            )
            .getSingle();
    return row.read<int>('pending');
  }

  Future<void> queueRequest(
    String operation,
    Map<String, Object?> payload,
  ) => database.customStatement(
    'INSERT OR IGNORE INTO sync_requests (operation_id, payload) VALUES (?, ?)',
    [operation, jsonEncode(payload)],
  );

  Future<int> pendingCount() async {
    final row =
        await database.customSelect('''
      SELECT
        (SELECT count(DISTINCT operation_id) FROM sync_outbox) +
        (SELECT count(*) FROM sync_requests WHERE rejected = 0) AS pending
    ''').getSingle();
    return row.read<int>('pending');
  }

  Future<QueryRow?> nextRequest() =>
      database.customSelect('''
    SELECT operation_id, payload FROM sync_requests
    WHERE rejected = 0 ORDER BY sequence LIMIT 1
  ''').getSingleOrNull();

  Future<List<Map<String, dynamic>>> pendingSharedCheckboxes() async =>
      (await pendingSharedEntries())
          .where((e) => e['action'] == 'recordCheckbox')
          .toList();

  Future<List<Map<String, dynamic>>> pendingSharedEntries() async {
    final rows =
        await database.customSelect(r'''
      SELECT payload FROM sync_requests
      WHERE rejected = 0 AND json_extract(payload, '$.action') IN ('recordCheckbox','recordBoolean','recordValue')
      ORDER BY sequence
    ''').get();
    return [
      for (final row in rows)
        jsonDecode(row.read<String>('payload')) as Map<String, dynamic>,
    ];
  }

  Future<void> finishRequest(String operation, {required bool rejected}) =>
      database.customStatement(
        rejected
            ? 'UPDATE sync_requests SET rejected = 1 WHERE operation_id = ?'
            : 'DELETE FROM sync_requests WHERE operation_id = ?',
        [operation],
      );

  Future<bool> requestWasRejected(String operation) async =>
      await database
          .customSelect(
            '''
        SELECT 1 FROM sync_requests WHERE operation_id = ? AND rejected = 1
      ''',
            variables: [Variable<String>(operation)],
          )
          .getSingleOrNull() !=
      null;

  Future<void> cacheProjection(
    String key,
    Map<String, Object?> data,
  ) => database.customStatement(
    'INSERT OR REPLACE INTO sync_projections (cache_key, payload) VALUES (?, ?)',
    [key, jsonEncode(data)],
  );

  Future<Map<String, dynamic>?> cachedProjection(String key) async {
    final row =
        await database
            .customSelect(
              'SELECT payload FROM sync_projections WHERE cache_key = ?',
              variables: [Variable<String>(key)],
            )
            .getSingleOrNull();
    return row == null
        ? null
        : jsonDecode(row.read<String>('payload')) as Map<String, dynamic>;
  }

  Future<void> discardProjection(String key) => database.customStatement(
    'DELETE FROM sync_projections WHERE cache_key = ?',
    [key],
  );

  Future<void> invalidateSharingProjections() => database.customStatement('''
    DELETE FROM sync_projections
    WHERE cache_key LIKE 'share:%' OR cache_key LIKE 'shared-day:%'
  ''');

  Future<void> acknowledge(String operationId) => database.customStatement(
    'DELETE FROM sync_outbox WHERE operation_id = ?',
    [operationId],
  );

  Future<QueryRow> position() =>
      database
          .customSelect(
            'SELECT cursor, complete, paused FROM sync_position WHERE id = 1',
          )
          .getSingle();

  Future<void> setPaused(bool paused) => database.customStatement(
    'UPDATE sync_position SET paused = ? WHERE id = 1',
    [paused ? 1 : 0],
  );

  Future<void> resetDownload() =>
      database.customStatement('DELETE FROM sync_inbox');

  Future<void> stage(List<RemoteAccountRow> records) => database.batch((batch) {
    for (final record in records) {
      batch.customStatement(
        'INSERT OR REPLACE INTO sync_inbox (table_name, row_key, data_json) VALUES (?, ?, ?)',
        [
          record.table,
          jsonEncode(record.key),
          record.data == null ? null : jsonEncode(record.data),
        ],
      );
    }
  });

  Future<bool> publishDownload(int cursor) async {
    final tables =
        database.allTables
            .where((table) => personalTables.containsKey(table.actualTableName))
            .toList();
    final applied = await database.transaction(() async {
      if (await pendingOperations() != 0) return false;
      final staged =
          await database.customSelect('''
        SELECT DISTINCT table_name FROM sync_inbox
      ''').get();
      final affected =
          staged.map((row) => row.read<String>('table_name')).toSet();
      await database.customStatement('PRAGMA defer_foreign_keys = ON');
      await database.customStatement(
        'UPDATE sync_context SET applying_remote = 1 WHERE id = 1',
      );
      for (final table in tables.reversed) {
        if (affected.contains(table.actualTableName)) {
          await _applyDeletes(table);
        }
      }
      for (final table in tables) {
        if (affected.contains(table.actualTableName)) {
          await _applyUpserts(table);
        }
      }
      // Older project rows did not carry a category flag. An existing goal
      // plan takes precedence when bootstrapping from such an account.
      if (affected.contains('projects') ||
          affected.contains('project_goal_plans')) {
        await database.customStatement(
          'UPDATE projects SET is_category=0 WHERE is_category=1 AND id IN (SELECT project_id FROM project_goal_plans)',
        );
      }
      if ((await database.customSelect('PRAGMA foreign_key_check').get())
          .isNotEmpty) {
        throw StateError('The downloaded records have incomplete references.');
      }
      await database.customStatement(
        'UPDATE sync_context SET applying_remote = 0 WHERE id = 1',
      );
      await database.customStatement(
        'UPDATE sync_position SET cursor = ?, complete = 1 WHERE id = 1',
        [cursor],
      );
      await resetDownload();
      return true;
    });
    if (applied) database.markTablesUpdated(tables.toSet());
    return applied;
  }

  Future<void> _applyDeletes(TableInfo table) {
    final name = table.actualTableName;
    final keys = table.$primaryKey.map((column) => column.$name).toList();
    final matchingKeys = [
      for (var index = 0; index < keys.length; index++)
        "${_quote(name)}.${_quote(keys[index])} = json_extract(row_key, '\$[$index]')",
    ].join(' AND ');
    return database.customStatement(
      '''
      DELETE FROM ${_quote(name)}
      WHERE EXISTS (
        SELECT 1 FROM sync_inbox
        WHERE table_name = ? AND data_json IS NULL AND $matchingKeys
      )
    ''',
      [name],
    );
  }

  Future<void> _applyUpserts(TableInfo table) {
    final name = table.actualTableName;
    final columns = table.$columns.map((column) => column.$name).toList();
    final keys = table.$primaryKey.map((column) => column.$name).toSet();
    final extracts = columns
        .map((column) => "json_extract(data_json, '\$.$column')")
        .join(', ');
    final updates = columns
        .where((column) => !keys.contains(column))
        .map((column) => '${_quote(column)} = excluded.${_quote(column)}')
        .join(', ');
    return database.customStatement(
      '''
      INSERT INTO ${_quote(name)} (${columns.map(_quote).join(', ')})
      SELECT $extracts FROM sync_inbox WHERE table_name = ? AND data_json IS NOT NULL
      ON CONFLICT (${keys.map(_quote).join(', ')})
      ${updates.isEmpty ? 'DO NOTHING' : 'DO UPDATE SET $updates'}
    ''',
      [name],
    );
  }
}

class AccountChange {
  AccountChange.fromRow(QueryRow row)
    : operationId = row.read<String>('operation_id'),
      table = row.read<String>('table_name'),
      key = (jsonDecode(row.read<String>('row_key')) as List).cast<Object>(),
      before = _decodeRow(row.readNullable<String>('before_json')),
      after = _decodeRow(row.readNullable<String>('after_json'));

  final String operationId;
  final String table;
  final List<Object> key;
  final Map<String, Object?>? before;
  final Map<String, Object?>? after;

  static Map<String, Object?>? _decodeRow(String? value) =>
      value == null ? null : jsonDecode(value) as Map<String, Object?>;
}

class RemoteAccountRow {
  const RemoteAccountRow(this.table, this.key, this.data);

  final String table;
  final List<Object> key;
  final Map<String, Object?>? data;
}
