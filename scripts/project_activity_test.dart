import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/firebase/spark.dart';
import 'package:momentum/core/firebase/spark_store.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'spark_drift_test.dart' show sync;
import 'spark_smoke.dart' show token;

void main() {
  test(
    'Shared project contributions respect working days, restrictions and permissions',
    () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final run = DateTime.now().microsecondsSinceEpoch;
      Spark client(String prefix) {
        final uid = '$prefix$run';
        final s = Spark(
          SparkStore(
            uid,
            () async => token(uid, true),
            emulator: '127.0.0.1:8188',
          ),
        );
        addTearDown(s.db.close);
        return s;
      }

      final a = client('alex'), b = client('bea');
      for (final s in [a, b]) {
        await s.people({
          'action': 'saveProfile',
          'name': s.uid[0],
          'handle': s.uid,
        });
      }
      final db = AppDatabase.forTesting(NativeDatabase.memory(), account: true);
      addTearDown(db.close);
      await db.accountJournal();
      final now = DateTime(2026, 12, 31);
      final repo = ProjectRepository(db, now: () => now);
      final tasks = AufgabenRepository(db, now: () => now);
      await repo.createProject(
        name: 'Gemeinsam',
        description: '',
        colorHex: '#345678',
        taskIds: {},
        isCategory: true,
      );
      final project = (await db.select(db.projects).getSingle()).id;
      await tasks.createTask(
        name: 'Küche',
        taskType: 'task',
        recurrence: 'none',
        startDate: now,
        dueDate: now,
        erfassungsmodus: 'checkbox',
        projectId: project,
        beschreibung: '',
      );
      final task = (await db.select(db.aufgaben).getSingle()).id;
      await sync(a, db);
      await a.invite({
        'recipient': b.uid,
        'kind': 'project',
        'objectId': project,
        'invitationId': project,
        'history': true,
        'rights': {
          'record': true,
          'correct': true,
          'edit': false,
          'create': false,
          'removeOwn': false,
        },
      });
      final grant = '${a.uid}~${b.uid}~project~$project';
      await b.changeGrant({
        'action': 'accept',
        'invitationId': grant,
        'offerVersion': 1,
      });
      Future<Json> card() async =>
          (await b.feed({
            'action': 'day',
            'day': '2026-12-31',
          }))['results'].single;
      Future<void> flag(String kind, String payload) async {
        await db.transaction(() async {
          await db
              .into(db.featureRecords)
              .insertOnConflictUpdate(
                FeatureRecord(
                  kind: kind,
                  entityId: task,
                  payload: payload,
                  updatedAt: now,
                ),
              );
        });
        await sync(a, db);
      }

      final entry = await card();
      final request = {
        'action': 'recordCheckbox',
        'operation': 'check',
        'owner': a.uid,
        'entryId': entry['entry'],
        'taskId': task,
        'grantId': grant,
        'grantVersion': entry['recordingVersion'],
        'baseRevision': entry['revision'],
        'performedOn': '2027-01-02',
        'completed': true,
      };
      await flag('taskBlocked', '["2026-12-31"]');
      expect((await card())['recordingPath'], isNull);
      await expectLater(b.sharing(request), throwsA(isA<SparkException>()));
      await flag('taskBlocked', '[]');
      await flag(
        'workTemplate',
        '{"steps":[{"id":"s","name":"Private Einzelheit"}]}',
      );
      expect((await card())['ownerOnly'], isNotNull);
      expect(
        (await b.db.require('spark/${a.uid}/items/$task')).data.toString(),
        isNot(contains('Einzelheit')),
      );
      await flag('workTemplate', '{"steps":[]}');
      await b.sharing(request);
      await sync(a, db);
      Future<Json> activity(Spark who, String day) => who.sharing({
        'action': 'projectContributions',
        'own': who == a ? [entry['entry']] : [],
        'from': day,
        'through': day,
        'includeReceived': who == b,
        'projectId': project,
        if (who == b) 'owner': a.uid,
      });
      final mine = await activity(a, '2027-01-02');
      expect(mine['names'][mine['actors'][entry['entry']]], 'b');
      for (final day in ['2026-12-31', '2027-01-02']) {
        final received = await activity(b, day);
        expect(received['partial'], isFalse);
        final event = received['received'].single;
        expect(event['actor'], 'self');
        expect(event['performed'], '2027-01-02');
        expect(event['due'], '2026-12-31');
      }
      await tasks.setTaskCompleted(
        taskId: task,
        scheduledDate: now,
        isCompleted: true,
        performedOn: now,
      );
      await sync(a, db);
      final corrected = (await activity(b, '2026-12-31'))['received'].single;
      expect(corrected['actor'], 'self');
      expect(corrected['performed'], '2026-12-31');
      await b.sharing({
        ...request,
        'operation': 'undo',
        'completed': false,
        'baseRevision': (await card())['revision'],
      });
      await sync(a, db);
      final reopened = (await activity(b, '2026-12-31'))['received'].single;
      expect(reopened['done'], isFalse);
      expect(reopened['actor'], isNull);
      await tasks.setTaskCompleted(
        taskId: task,
        scheduledDate: now,
        isCompleted: true,
      );
      await sync(a, db);
      final again = await activity(a, '2026-12-31');
      expect(again['actors'][entry['entry']], 'self');
      await flag('timeOffShared', '["2026-12-31"]');
      expect((await card())['isExcused'], isTrue);
      expect((await activity(b, '2026-12-31'))['received'], isEmpty);
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
