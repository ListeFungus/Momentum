import 'dart:convert';
import 'package:drift/drift.dart' show Variable;
import 'package:flutter/foundation.dart';
import 'package:momentum/core/database/app_database.dart';

/// Device preferences scoped to the current database, outside personal sync
/// and backup. A read on an unconfigured device never changes its schema.
class LocalPreferences extends ChangeNotifier {
  LocalPreferences(this._db);
  final AppDatabase _db;
  late final Future<Map<String, dynamic>> _values = _load();

  Future<Map<String, dynamic>> _load() async {
    final table =
        await _db
            .customSelect(
              "SELECT name FROM sqlite_master WHERE type='table' AND name='local_preferences'",
            )
            .getSingleOrNull();
    if (table == null) return {};
    return {
      for (final row
          in await _db.customSelect('SELECT * FROM local_preferences').get())
        row.read<String>('key'): jsonDecode(row.read<String>('value')),
    };
  }

  Future<dynamic> read(String key) async => (await _values)[key];

  Future<void> put(String key, Object? value) async {
    final all = await _values;
    await _db.transaction(() async {
      await _db.customStatement(
        'CREATE TABLE IF NOT EXISTS local_preferences (key TEXT PRIMARY KEY, value TEXT NOT NULL)',
      );
      await _db.customUpdate(
        'INSERT OR REPLACE INTO local_preferences (key, value) VALUES (?, ?)',
        variables: [
          Variable.withString(key),
          Variable.withString(jsonEncode(value)),
        ],
      );
    });
    all[key] = value;
    notifyListeners();
  }

  Future<DayBudget> get budget async {
    final raw = await read('budget');
    return DayBudget(raw?['tasks'], raw?['minutes']);
  }
}

class DayBudget {
  const DayBudget(this.tasks, this.minutes);
  final int? tasks, minutes;
  String? warning(Iterable<int?> durations) {
    if (tasks == null && minutes == null) return null;
    var total = 0, count = 0;
    for (final time in durations) {
      count++;
      total += time ?? 0;
    }
    final hints = [
      if (tasks != null && count > tasks!) '$count von $tasks Aufgaben',
      if (minutes != null && total > minutes!) '$total von $minutes Min.',
    ];
    return hints.isEmpty ? null : hints.join(' · ');
  }
}
