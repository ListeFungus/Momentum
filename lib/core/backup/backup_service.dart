import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/database/calendar_dates.dart';
import 'package:momentum/core/database/personal_tables.dart';
import 'package:momentum/features/calendar/data/calendar_planning.dart';
import 'package:momentum/features/projekte/data/project_goals.dart';
import 'analysis_export.dart';

class BackupException implements Exception {
  const BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// A validated snapshot. Only [BackupService.prepare] can construct one.
class PreparedBackup {
  PreparedBackup._(this.createdAt, this._tables);
  final DateTime createdAt;
  final Map<String, List<Map<String, Object?>>> _tables;
  int get taskCount => _tables['aufgaben']!.length;
  int get entryCount => _tables['task_entries']!.length;
  bool get hasAmbiguousDays => _tables['task_entries']!.any((row) {
    final date = DateTime.fromMillisecondsSinceEpoch(
      (row['scheduled_date'] as int) * 1000,
    );
    return date != DateTime(date.year, date.month, date.day);
  });
}

class BackupService {
  BackupService(this._database);
  final AppDatabase _database;
  Future<Uint8List> exportAnalysis() => exportAnalysisJson(_database);
  static const maxFileBytes = 50 * 1024 * 1024;

  // Validate a foreign contribution in an isolated database, including every
  // column, uniqueness constraint and foreign key, before accepting it.
  static Future<void> checkContribution(
    String project,
    Map<String, List<Map<String, Object?>>> content,
  ) async {
    final scratch = AppDatabase.withExecutor(NativeDatabase.memory());
    try {
      await scratch.customStatement(
        "INSERT INTO projects(id,name) VALUES (?,?)",
        [project, 'Projekt'],
      );
      final tables = {
        for (final table in personalTables.keys)
          table: content[table] ?? <Map<String, Object?>>[],
      };
      tables['projects'] = [
        (await scratch.customSelect('SELECT * FROM projects').getSingle()).data,
      ];
      await BackupService(
        scratch,
      ).prepare(encode(PreparedBackup._(DateTime.now(), tables)));
    } finally {
      await scratch.close();
    }
  }

  Future<Uint8List> export() async {
    final tables = await _database.transaction(() async {
      final result = <String, List<Map<String, Object?>>>{};
      for (final name in personalTables.keys) {
        final rows =
            await _database.customSelect('SELECT * FROM "$name"').get();
        result[name] = rows.map((row) => row.data).toList();
      }
      return result;
    });
    return encode(PreparedBackup._(DateTime.now().toUtc(), tables));
  }

  /// Encodes the validated, migrated personal tables for account import.
  static Uint8List encode(PreparedBackup backup) {
    final payload = jsonEncode({
      'schemaVersion': personalSchemaVersion,
      'createdAt': backup.createdAt.toUtc().toIso8601String(),
      'calendarDates': backupCalendarDates(backup._tables),
      'tables': backup._tables,
    });
    final bytes = Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'format': 'momentum-backup',
          'formatVersion': 1,
          'sha256': sha256.convert(utf8.encode(payload)).toString(),
          'payload': payload,
        }),
      ),
    );
    if (bytes.length > maxFileBytes) {
      throw const BackupException(
        'Der Datenbestand überschreitet die derzeit unterstützte Sicherungsgröße von 50 MB.',
      );
    }
    return bytes;
  }

  Future<PreparedBackup> prepare(Uint8List bytes) async {
    if (bytes.length > maxFileBytes) {
      throw const BackupException('Die Sicherungsdatei ist größer als 50 MB.');
    }
    final scratch = AppDatabase.withExecutor(NativeDatabase.memory());
    try {
      final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
      if (envelope['format'] != 'momentum-backup' ||
          envelope['formatVersion'] != 1) {
        throw const BackupException(
          'Diese Datei ist keine unterstützte Momentum-Sicherung.',
        );
      }
      final payload = envelope['payload'] as String;
      if (sha256.convert(utf8.encode(payload)).toString() !=
          envelope['sha256']) {
        throw const BackupException(
          'Die Sicherungsdatei ist beschädigt oder wurde verändert.',
        );
      }
      final content = jsonDecode(payload) as Map<String, dynamic>;
      final schema = content['schemaVersion'];
      if (schema is! int || schema < 22 || schema > personalSchemaVersion) {
        throw const BackupException(
          'Die Datenversion dieser Sicherung passt nicht zu dieser App-Version. Der aktuelle Bestand bleibt erhalten.',
        );
      }
      final createdAt = DateTime.parse(content['createdAt'] as String);
      final rawTables = content['tables'] as Map<String, dynamic>;
      final dates =
          content['calendarDates'] as Map<String, dynamic>? ?? const {};
      final sourceTables = {
        for (final entry in personalTables.entries)
          if (entry.value <= schema) entry.key,
      };
      if (rawTables.length != sourceTables.length ||
          !sourceTables.containsAll(rawTables.keys)) {
        throw const BackupException(
          'Die Sicherung enthält nicht alle benötigten Datenbereiche.',
        );
      }
      final tables = <String, List<Map<String, Object?>>>{};
      final goalProjects = <Object?>{
        for (final plan in rawTables['project_goal_plans'] as List? ?? const [])
          plan['project_id'],
      };
      for (final name in personalTables.keys) {
        tables[name] = [];
        if (!sourceTables.contains(name)) continue;
        final currentColumns =
            await scratch.customSelect('PRAGMA table_info("$name")').get();
        final hasPlanning = {
          'aufgaben',
          'task_entries',
          'task_definition_versions',
        }.contains(name);
        final legacyPlanning = schema < 24 && hasPlanning;
        final columns =
            currentColumns
                .where(
                  (column) =>
                      !legacyPlanning ||
                      !{
                        'planned_start_minute',
                        'planned_duration_minutes',
                      }.contains(column.read<String>('name')),
                )
                .toList();
        final rows = rawTables[name] as List<dynamic>;
        for (final rawRow in rows) {
          final row = Map<String, Object?>.from(rawRow as Map);
          if (schema < 29 && name == 'aufgaben') {
            row['allow_early_completion'] = 0;
          }
          if (schema < 28) {
            restoreContainerDefaults(
              name,
              row,
              hasGoal: goalProjects.contains(row['id']),
            );
          }
          if (row.length != columns.length) {
            throw const BackupException(
              'Die Sicherung enthält unvollständige Datensätze.',
            );
          }
          for (final column in columns) {
            final key = column.read<String>('name');
            final value = row[key];
            final type = column.read<String>('type').toUpperCase();
            final valid =
                row.containsKey(key) &&
                (value == null
                    ? column.read<int>('notnull') == 0
                    : switch (type) {
                      'TEXT' => value is String,
                      'INTEGER' => value is int,
                      'REAL' => value is num && value.isFinite,
                      _ => false,
                    });
            if (!valid) {
              throw const BackupException(
                'Die Sicherung enthält ungültige Datenfelder.',
              );
            }
          }
          // Validate the original schema first; only then introduce new nullable fields.
          if (legacyPlanning) {
            row['planned_start_minute'] = null;
            row['planned_duration_minutes'] = null;
          }
          if (hasPlanning) {
            CalendarPlanning(
              startMinute: row['planned_start_minute'] as int?,
              durationMinutes: row['planned_duration_minutes'] as int?,
            ).validate();
          }
          if (name == 'task_pending_definition_changes' &&
              row['group_key'] == 'calendar') {
            if (schema < 24 || row['payload_version'] != 1) {
              throw const BackupException(
                'Ungültige Version einer Kalenderänderung.',
              );
            }
            CalendarPlanning.decode(row['payload_json'] as String);
          }
          restoreCalendarDates(name, row, dates);
          tables[name]!.add(row);
        }
      }
      _validateTypeChanges(tables);
      final categories = {
        for (final p in tables['projects']!)
          if (p['is_category'] == 1) p['id'],
      };
      for (final p in tables['projects']!) {
        final parent = p['category_id'];
        if ((p['is_category'] == 1 &&
                (parent != null ||
                    goalProjects.contains(p['id']) ||
                    p['is_private'] == 1)) ||
            (parent != null && !categories.contains(parent))) {
          throw const BackupException(
            'Die Sicherung enthält eine ungültige Kategoriezuordnung.',
          );
        }
      }
      final manualGoals = <(String, String)>{};
      for (final row in tables['project_goal_plans']!) {
        final plan = ProjectGoalPlan.decode(row['configuration'] as String);
        if (row['completion'] case final String text) {
          ProjectGoalResult.completion(text, plan);
        }
        for (final goal in plan.goals.where((g) => g.direct)) {
          manualGoals.add((row['project_id'] as String, goal.id));
        }
      }
      for (final row in tables['project_goal_readings']!) {
        parseGoalDay(row['day'] as String);
        if (!manualGoals.contains((row['project_id'], row['goal_id']))) {
          throw const BackupException(
            'Ein Messwert gehört zu keinem Projektziel.',
          );
        }
      }
      final members =
          tables['task_display_group_members']!
              .map((m) => m['task_id'])
              .toSet();
      if (tables['task_value_bundle_versions']!.any(
        (v) =>
            v['cancelled_at'] == null &&
            (members.contains(v['first_task_id']) ||
                members.contains(v['second_task_id'])),
      )) {
        throw const BackupException(
          'Bündelgebundene Einträge können keiner Gruppe zugeordnet werden.',
        );
      }
      final backup = PreparedBackup._(createdAt, tables);
      await _replace(scratch, backup);
      return backup;
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException(
        'Die Datei konnte nicht als vollständige Momentum-Sicherung geprüft werden. Der aktuelle Bestand bleibt erhalten.',
      );
    } finally {
      await scratch.close();
    }
  }

  Future<void> restore(PreparedBackup backup) async {
    if (_database.isAccountDatabase) {
      throw const BackupException(
        'Eine Sicherung kann im lokalen Bereich wiederhergestellt werden. '
        'Melde dich dafür zuerst ab.',
      );
    }
    try {
      await _replace(_database, backup);
      _database.markTablesUpdated(
        _database.allTables
            .where((table) => personalTables.containsKey(table.actualTableName))
            .toSet(),
      );
    } catch (_) {
      throw const BackupException(
        'Wiederherstellung fehlgeschlagen. Der vorherige Datenbestand wurde beibehalten.',
      );
    }
  }

  void _validateTypeChanges(Map<String, List<Map<String, Object?>>> tables) {
    final versions = {
      for (final v in tables['task_definition_versions']!) v['id']: v,
    };
    for (final change in tables['task_type_changes']!) {
      final version = versions[change['definition_version_id']];
      if (version == null || version['task_id'] != change['task_id']) {
        throw const BackupException(
          'Ungültige Definitionszuordnung im Artenwechsel.',
        );
      }
      final decoded = jsonDecode(change['previous_types_json'] as String);
      if (decoded is! List ||
          (change['scope'] == 'new_entries' && decoded.isNotEmpty)) {
        throw const BackupException('Ungültiges Artenwechsel-Protokoll.');
      }
      final seen = <String>{};
      for (final item in decoded) {
        if (item is! Map ||
            item.length != 2 ||
            item['versionId'] is! String ||
            !{'task', 'habit'}.contains(item['taskType']) ||
            !seen.add(item['versionId'] as String) ||
            versions[item['versionId']]?['task_id'] != change['task_id'] ||
            (versions[item['versionId']]!['version_number'] as int) >=
                (version['version_number'] as int)) {
          throw const BackupException(
            'Ungültige frühere Artzuordnung im Protokoll.',
          );
        }
      }
      if (change['scope'] == 'all_history') {
        final expected =
            versions.values
                .where(
                  (v) =>
                      v['task_id'] == change['task_id'] &&
                      (v['version_number'] as int) <
                          (version['version_number'] as int),
                )
                .map((v) => v['id'])
                .toSet();
        if (seen.length != expected.length || !seen.containsAll(expected)) {
          throw const BackupException(
            'Unvollständige frühere Artzuordnung im Protokoll.',
          );
        }
      }
    }
  }

  Future<void> _replace(AppDatabase database, PreparedBackup backup) async {
    await database.transaction(() async {
      await database.customStatement('PRAGMA defer_foreign_keys = ON');
      for (final name in personalTables.keys.toList().reversed) {
        await database.customStatement('DELETE FROM "$name"');
      }
      for (final name in personalTables.keys) {
        for (final row in backup._tables[name]!) {
          final columns = row.keys.map((key) => '"$key"').join(', ');
          final placeholders = List.filled(row.length, '?').join(', ');
          await database.customStatement(
            'INSERT INTO "$name" ($columns) VALUES ($placeholders)',
            row.values.toList(),
          );
        }
      }
      if ((await database.customSelect('PRAGMA foreign_key_check').get())
          .isNotEmpty) {
        throw const BackupException(
          'Ungültige Verknüpfungen in der Sicherung.',
        );
      }
    });
  }
}
