import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/backup/backup_service.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';

void main() {
  test(
    'repository writes reach the durable journal in their transaction',
    () async {
      final temporary = await Directory.systemTemp.createTemp(
        'momentum-journal-',
      );
      final file = File('${temporary.path}/account.sqlite');
      var database = AppDatabase.forTesting(
        NativeDatabase(file),
        account: true,
      );
      addTearDown(() async {
        await database.close();
        await temporary.delete(recursive: true);
      });
      final journal = await database.accountJournal();
      final repo = AufgabenRepository(
        database,
        now: () => DateTime(2026, 12, 15),
      );
      await repo.createTask(
        name: 'Einkaufen',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: null,
        startDate: DateTime(2026, 12, 15),
      );
      final initial = await journal.nextOperation();
      expect(
        initial.map((change) => change.table),
        containsAll(['aufgaben', 'task_definition_versions', 'task_entries']),
      );
      final operation = initial.first.operationId;
      await journal.acknowledge(operation);
      expect(await journal.pendingOperations(), 0);

      final task = (await database.select(database.aufgaben).get()).single;
      await expectLater(
        database.transaction(() async {
          await database.customStatement(
            'UPDATE aufgaben SET name = ? WHERE id = ?',
            ['ungueltig', task.id],
          );
          throw StateError('rollback');
        }),
        throwsStateError,
      );
      expect(await journal.pendingOperations(), 0);
      await database.customStatement('UPDATE aufgaben SET name = name');
      expect(await journal.pendingOperations(), 0);

      await repo.setTaskCompleted(
        taskId: task.id,
        scheduledDate: DateTime(2026, 12, 15),
        isCompleted: true,
      );
      final offline = await journal.nextOperation();
      expect(offline, isNotEmpty);
      expect(offline.map((change) => change.operationId).toSet(), hasLength(1));
      expect(offline.map((change) => change.table), contains('task_entries'));
      await journal.setPaused(true);
      final shared = {
        'action': 'recordCheckbox',
        'owner': 'other',
        'entryId': 'entry',
        'completed': true,
        'grantId': 'grant',
        'grantVersion': 1,
        'baseRevision': 0,
      };
      await journal.queueRequest('shared-completion', shared);
      expect(await journal.pendingCount(), 2);
      await database.close();

      database = AppDatabase.forTesting(NativeDatabase(file), account: true);
      final reopened = await database.accountJournal();
      expect(await reopened.pendingOperations(), 1);
      expect((await reopened.position()).read<int>('paused'), 1);
      expect(await reopened.pendingCount(), 2);
      expect(await reopened.pendingSharedCheckboxes(), [shared]);
      await reopened.finishRequest('shared-completion', rejected: true);
      expect(await reopened.requestWasRejected('shared-completion'), isTrue);
      expect(await reopened.pendingCount(), 1);
      expect(await reopened.pendingSharedCheckboxes(), isEmpty);
      expect(
        (await reopened.nextOperation()).first.operationId,
        offline.first.operationId,
      );

      final backup = await BackupService(database).export();
      final envelope = jsonDecode(utf8.decode(backup)) as Map<String, dynamic>;
      final payload =
          jsonDecode(envelope['payload'] as String) as Map<String, dynamic>;
      expect(payload['schemaVersion'], 26);
      expect((payload['tables'] as Map).keys, isNot(contains('sync_outbox')));
      final local = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(local.close);
      final localBackups = BackupService(local);
      await localBackups.restore(await localBackups.prepare(backup));
      expect((await local.select(local.aufgaben).get()).single.id, task.id);
    },
  );
}
