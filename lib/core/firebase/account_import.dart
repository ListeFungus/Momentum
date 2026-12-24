import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:momentum/core/backup/backup_service.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/database/personal_tables.dart';
import 'package:momentum/core/firebase/account_sync.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

class AccountImport {
  const AccountImport(this.sync);

  final AccountSync sync;

  Future<AccountImportPreview> preview() async {
    final local = AppDatabase();
    try {
      final service = BackupService(local);
      final bytes = await service.export();
      final checked = await service.prepare(bytes);
      final tables = _tables(bytes);
      return AccountImportPreview(
        bytes: bytes,
        tasks: checked.taskCount,
        entries: checked.entryCount,
        projects: tables['projects']!.length,
        bundles: tables['task_value_bundles']!.length,
      );
    } finally {
      await local.close();
    }
  }

  Future<Directory> _folder() async {
    final root = await getApplicationSupportDirectory();
    final account = sha256.convert(utf8.encode(sync.uid));
    return Directory(
      '${root.path}/account-imports/$account',
    ).create(recursive: true);
  }

  File _pending(Directory folder) => File('${folder.path}/pending');

  Future<bool> hasPending() async => _pending(await _folder()).exists();

  Future<void> start(AccountImportPreview source) => _start(source.bytes);

  Future<void> startFromBackup(PreparedBackup backup) =>
      _start(BackupService.encode(backup));

  Future<void> _start(Uint8List bytes) async {
    if (sync.paused) {
      throw const BackupException(
        'Setze den Abgleich unter Konto & Synchronisierung fort, bevor du die Übernahme startest.',
      );
    }
    final folder = await _folder();
    final pending = _pending(folder);
    if (await pending.exists()) {
      throw const BackupException(
        'Eine Übernahme ist bereits vorbereitet. Setze sie unter Konto & Synchronisierung fort oder brich sie dort ab.',
      );
    }
    final id = const Uuid().v4();
    await File('${folder.path}/$id.json').writeAsBytes(bytes, flush: true);
    final marker = File('${folder.path}/$id.pending');
    await marker.writeAsString(id, flush: true);
    await marker.rename(pending.path);
    await resume();
  }

  Future<void> resume() async {
    final folder = await _folder();
    final pending = _pending(folder);
    final id = await _readId(pending);
    final bytes = await File('${folder.path}/$id.json').readAsBytes();
    final tables = _tables(bytes);
    final upload = _buildUpload(tables);
    await sync.runImport((call) async {
      final status = await call({
        'action': 'start',
        'importId': id,
        'rows': upload.count,
        'digest': upload.digest,
      });
      if (status['digest'] != upload.digest ||
          status['sourceRows'] != upload.count) {
        throw StateError('The import contents changed.');
      }
      if (status['state'] != 'active') {
        var offset = 0;
        final uploaded = (status['uploaded'] as num).toInt();
        for (final chunk in upload.chunks) {
          if (offset >= uploaded) {
            await call({
              'action': 'stage',
              'importId': id,
              'offset': offset,
              'chunk': chunk.encoded,
            });
          }
          offset += chunk.rows;
        }
        await call({'action': 'activate', 'importId': id});
      }
    });
    await pending.delete();
  }

  Future<void> cancel() async {
    final pending = _pending(await _folder());
    final id = await _readId(pending);
    await sync.runImport((call) async {
      final status = await call({'action': 'status', 'importId': id});
      if (status['state'] == 'staged') {
        await call({'action': 'cancel', 'importId': id});
      }
    });
    await pending.delete();
  }

  Future<String> _readId(File marker) async {
    final id = await marker.readAsString();
    if (!RegExp(r'^[a-f0-9-]{36}$').hasMatch(id)) {
      throw const FormatException('Invalid import marker.');
    }
    return id;
  }

  Map<String, List> _tables(Uint8List bytes) {
    final envelope = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    final encoded = envelope['payload'] as String;
    if (sha256.convert(utf8.encode(encoded)).toString() != envelope['sha256']) {
      throw const FormatException('Backup checksum mismatch.');
    }
    final payload = jsonDecode(encoded) as Map<String, dynamic>;
    if (payload['schemaVersion'] != personalSchemaVersion) {
      throw const FormatException('Unsupported backup schema.');
    }
    return (payload['tables'] as Map).cast<String, List>();
  }

  _Upload _buildUpload(Map<String, List> tables) {
    final keys = {
      for (final table in sync.database.allTables)
        table.actualTableName:
            table.$primaryKey.map((column) => column.$name).toList(),
    };
    final chunks = <_Chunk>[];
    var pending = <String>[];
    var size = 2;
    var count = 0;
    var digest = '0' * 64;

    void finishChunk() {
      if (pending.isEmpty) return;
      final encoded = '[${pending.join(',')}]';
      final chunkHash = sha256.convert(utf8.encode(encoded));
      digest = sha256.convert(utf8.encode('$digest$chunkHash')).toString();
      chunks.add(_Chunk(encoded, pending.length));
      count += pending.length;
      pending = [];
      size = 2;
    }

    for (final name in personalTables.keys) {
      for (final value in tables[name]!) {
        final row = Map<String, Object?>.from(value as Map);
        final encoded = jsonEncode({
          'table': name,
          'key': [for (final field in keys[name]!) row[field]],
          'before': null,
          'after': transferAccountRow(name, row, upload: true),
        });
        final bytes = utf8.encode(encoded).length + 1;
        if (bytes > 620000) {
          throw const FormatException('An entry is too large to import.');
        }
        if (pending.length == 100 || size + bytes > 620000) finishChunk();
        pending.add(encoded);
        size += bytes;
      }
    }
    finishChunk();
    return _Upload(chunks, count, digest);
  }
}

class AccountImportPreview {
  const AccountImportPreview({
    required this.bytes,
    required this.tasks,
    required this.entries,
    required this.projects,
    required this.bundles,
  });

  final Uint8List bytes;
  final int tasks;
  final int entries;
  final int projects;
  final int bundles;
}

class _Upload {
  const _Upload(this.chunks, this.count, this.digest);
  final List<_Chunk> chunks;
  final int count;
  final String digest;
}

class _Chunk {
  const _Chunk(this.encoded, this.rows);
  final String encoded;
  final int rows;
}
