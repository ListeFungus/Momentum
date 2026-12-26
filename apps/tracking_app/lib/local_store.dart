import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:workout_tracking/model.dart';

class LocalStore implements WorkoutStore {
  final Database db;
  LocalStore(this.db) {
    try {
      db.execute('PRAGMA synchronous=FULL');
      final version = db.userVersion;
      if (version > 2) throw UnsupportedError('Neuere Datenbank');
      _atomic(() {
        if (version == 0) {
          db.execute(
            'CREATE TABLE workouts (id TEXT PRIMARY KEY NOT NULL, payload TEXT NOT NULL)',
          );
        }
        if (version < 2) {
          db.execute(
            'CREATE TABLE before_restore (id INTEGER PRIMARY KEY CHECK(id=1), snapshot BLOB NOT NULL)',
          );
          db.userVersion = 2;
        }
        load();
      });
    } catch (_) {
      db.dispose();
      rethrow;
    }
  }
  static Future<LocalStore> open() async {
    final root = await getApplicationSupportDirectory();
    return LocalStore(sqlite3.open('${root.path}/workouts.sqlite'));
  }

  void _atomic(void Function() write) {
    db.execute('BEGIN IMMEDIATE');
    try {
      write();
      db.execute('COMMIT');
    } catch (_) {
      db.execute('ROLLBACK');
      rethrow;
    }
  }

  @override
  Journal load() => Journal.fromRows(
    db.select('SELECT id,payload FROM workouts').map((row) {
      final data = jsonDecode(row['payload'] as String) as Json;
      if (data['key'] != row['id']) throw const FormatException();
      return data;
    }),
  );
  @override
  void save(WorkoutRecord record) {
    db.execute('INSERT OR REPLACE INTO workouts (id,payload) VALUES (?,?)', [
      record.key,
      jsonEncode(record.toJson()),
    ]);
  }

  @override
  void replace(Journal data) {
    _atomic(() {
      final old = load().backup();
      db.execute('INSERT OR REPLACE INTO before_restore VALUES (1,?)', [old]);
      db.execute('DELETE FROM workouts');
      for (final record in data.records.values) {
        save(record);
      }
      load();
    });
  }

  @override
  bool get hasPrevious =>
      db.select('SELECT id FROM before_restore LIMIT 1').isNotEmpty;
  @override
  Journal? previous() {
    final rows = db.select('SELECT snapshot FROM before_restore WHERE id=1');
    return rows.isEmpty
        ? null
        : Journal.restore(rows.single['snapshot'] as Uint8List);
  }

  @override
  Future<bool> exportBytes(Uint8List bytes) async {
    final time = DateTime.now()
        .toIso8601String()
        .substring(0, 19)
        .replaceAll(':', '-');
    return await FilePicker.platform.saveFile(
          dialogTitle: 'Trainingsdaten sichern',
          fileName: 'Workout-$time.json',
          bytes: bytes,
        ) !=
        null;
  }

  @override
  Future<Uint8List?> importBytes() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.any,
      allowMultiple: false,
    );
    if (result == null) return null;
    final path = result.files.single.path;
    if (path == null) throw const FormatException();
    return File(path).readAsBytes();
  }
}
