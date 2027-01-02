import 'dart:io';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'dart:convert';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/database/account_change_journal.dart';
import 'package:momentum/core/firebase/account_sync.dart';
import 'package:momentum/core/firebase/momentum_firebase.dart'
    show checkSharedRows;
import 'package:momentum/core/firebase/spark.dart';
import 'package:momentum/core/firebase/spark_store.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/projekte/data/project_goal_repository.dart';
import 'package:momentum/features/projekte/data/project_goals.dart';
import 'spark_smoke.dart' show token;

Future<List<Json>> changes(AccountChangeJournal journal) async => [
  for (final c in await journal.nextOperation())
    {
      'table': c.table,
      'key': c.key,
      'before': transferAccountRow(c.table, c.before, upload: true),
      'after': transferAccountRow(c.table, c.after, upload: true),
    },
];

Future<void> sync(Spark client, AppDatabase db) async {
  final journal = await db.accountJournal();
  while (await journal.pendingOperations() > 0) {
    final id = (await journal.nextOperation()).first.operationId;
    final input = {'operation': id, 'changes': await changes(journal)};
    await client.submit(input);
    await journal.acknowledge(id);
  }
  final page = await client.pull({
    'cursor': (await journal.position()).read<int>('cursor'),
  });
  await journal.stage([
    for (final row in page['rows'])
      RemoteAccountRow(
        row['table'],
        (row['key'] as List).cast<Object>(),
        transferAccountRow(row['table'], row['data'], upload: false),
      ),
  ]);
  expect(await journal.publishDownload(page['cursor']), isTrue);
}

void main() {
  test(
    'Shared daily habit, persistent offline operation, reverse sync and project contribution',
    () async {
      driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
      final run = DateTime.now().microsecondsSinceEpoch;
      Spark user(String prefix) {
        final uid = '$prefix$run';
        final s = Spark(
          SparkStore(
            uid,
            () async => token(uid, true),
            emulator: '127.0.0.1:8188',
          ),
          validateContribution: checkSharedRows,
        );
        addTearDown(s.db.close);
        return s;
      }

      final a = user('max'), b = user('lea'), a2 = user('max');
      for (final s in [a, b]) {
        await s.people({
          'action': 'saveProfile',
          'name': s.uid[0],
          'handle': s.uid,
        });
      }
      final dir = await Directory.systemTemp.createTemp('momentum-spark');
      addTearDown(() => dir.delete(recursive: true));
      AppDatabase local(String key) {
        final db = AppDatabase.forTesting(
          key == 'offline'
              ? NativeDatabase(File('${dir.path}/$key.sqlite'))
              : NativeDatabase.memory(),
          account: true,
        );
        return db;
      }

      final owner = local('owner'), second = local('second');
      addTearDown(owner.close);
      addTearDown(second.close);
      final today = DateTime(2026, 12, 24), tomorrow = DateTime(2026, 12, 25);
      var clock = today;
      final repo = AufgabenRepository(owner, now: () => clock);
      await owner.accountJournal();
      await owner.customStatement(
        "INSERT INTO projects(id,name) VALUES ('house','Haushalt')",
      );
      await repo.createTask(
        name: 'Sport',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: 'house',
        startDate: today,
      );
      await sync(a, owner);
      final rights = {
        'record': true,
        'correct': true,
        'edit': true,
        'create': true,
        'removeOwn': false,
      };
      final invitation = {
        'recipient': b.uid,
        'kind': 'project',
        'objectId': 'house',
        'invitationId': 'house',
        'newOnly': true,
        'history': false,
        'rights': rights,
      };
      await a.invite(invitation);
      Future<void> checkDuplicate() => expectLater(
        a.invite({...invitation, 'invitationId': 'second'}),
        throwsA(
          isA<SparkException>().having((e) => e.code, 'code', 'already-exists'),
        ),
      );
      await checkDuplicate();
      final grant = '${a.uid}~${b.uid}~project~house';
      await b.changeGrant({
        'action': 'accept',
        'invitationId': grant,
        'offerVersion': 1,
      });
      await checkDuplicate();
      final sent =
          (await a.sharing({'action': 'listGrants'}))['results'].single;
      final received =
          (await b.sharing({'action': 'listGrants'}))['results'].single;
      expect(sent['recipientName'], 'l');
      expect(received['senderHandle'], a.uid);
      expect(received.containsKey('sources'), isFalse);
      Future<Json> day(String d) async =>
          (await b.feed({'action': 'day', 'day': d}))['results'].single;
      final card = await day('2026-12-24');
      expect(card['taskType'], 'habit');
      expect(card['task']['recurrence'], 'daily');
      expect(card['record']['id'], card['entry']);
      expect(card['historyStatuses'], {'2026-12-24': 'pending'});
      final offline = local('offline');
      final input = {
        'operation': 'offline',
        'action': 'recordCheckbox',
        'owner': a.uid,
        'entryId': card['entry'],
        'taskId': card['taskId'],
        'grantId': card['recordingPath'],
        'grantVersion': card['recordingVersion'],
        'baseRevision': card['revision'],
        'performedOn': '2026-12-24',
        'completed': true,
      };
      await (await offline.accountJournal()).queueRequest('offline', input);
      await offline.close();
      final reopened = local('offline');
      addTearDown(reopened.close);
      final journal = await reopened.accountJournal();
      final stored = jsonDecode(
        (await journal.nextRequest())!.read<String>('payload'),
      );
      await b.record(stored);
      await b.record(stored);
      await journal.finishRequest('offline', rejected: false);
      await sync(a, owner);
      await sync(a2, second);
      for (final db in [owner, second]) {
        final done = (await db.select(db.taskEntries).get()).single;
        expect(done.status, 'success');
        expect(done.id, card['entry']);
      }
      clock = tomorrow;
      await repo.ensureTaskInstancesUpToDate(date: clock);
      await sync(a, owner);
      final nextDay = await day('2026-12-25');
      expect(nextDay['status'], 'pending');
      expect(nextDay['historyStatuses'], {
        '2026-12-24': 'success',
        '2026-12-25': 'pending',
      });
      expect((await day('2026-12-24'))['status'], 'success');
      await repo.setTaskCompleted(
        taskId: card['taskId'],
        scheduledDate: tomorrow,
        isCompleted: true,
      );
      await sync(a, owner);
      expect((await day('2026-12-25'))['status'], 'success');
      await reopened.customStatement(
        "INSERT INTO projects(id,name) VALUES ('house','Haushalt')",
      );
      await journal.acknowledge(
        (await journal.nextOperation()).first.operationId,
      );
      await AufgabenRepository(reopened, now: () => today).createTask(
        name: 'Einkaufen',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: 'house',
        startDate: today,
      );
      await b.sharing({
        'action': 'createProjectContent',
        'operation': 'newtask',
        'grantId': grant,
        'grantVersion': 2,
        'changes': await changes(journal),
      });
      await sync(a, owner);
      expect(
        (await owner.select(owner.aufgaben).get()).map((e) => e.name),
        contains('Einkaufen'),
      );
      expect((await b.project({'grantId': grant}))['tasks'], hasLength(2));
      final shopping = (await owner.select(owner.aufgaben).get()).firstWhere(
        (e) => e.name == 'Einkaufen',
      );
      await b.sharing({
        'action': 'edit',
        'name': 'Bäcker',
        'taskId': shopping.id,
        'grantId': grant,
        'grantVersion': 2,
        'operation': 'rename',
      });
      await sync(a, owner);
      expect(
        (await owner.select(owner.aufgaben).get()).map((e) => e.name),
        contains('Bäcker'),
      );
      final source = local('source');
      addTearDown(source.close);
      await source.accountJournal();
      await AufgabenRepository(source, now: () => today).createTask(
        name: 'Lesen',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: null,
        startDate: today,
      );
      await sync(b, source);
      final sourceId = (await source.select(source.aufgaben).get()).single.id;
      for (final history in [true, false]) {
        final sourceTask =
            history
                ? sourceId
                : (await source.select(source.aufgaben).get())
                    .firstWhere((e) => e.isActive)
                    .id;
        for (final mode in ['copy', 'transfer']) {
          final id = '${mode}_${history}_$run';
          final selection = {
            'task': sourceTask,
            'kind': 'task',
            'project': 'house',
            'targetOwner': a.uid,
            'destinationGrant': grant,
            'id': id,
            'mode': mode,
            'history': history,
          };
          final preview = await b.transfer({...selection, 'action': 'preview'});
          await b.transfer({
            ...selection,
            'action': 'propose',
            'fingerprint': preview['fingerprint'],
          });
          await a.transfer({'action': 'confirm', 'id': id});
          await a.transfer({'action': 'confirm', 'id': id});
          await sync(b, source);
          expect(
            (await source.select(source.aufgaben).get())
                .firstWhere((e) => e.id == sourceTask)
                .isActive,
            mode == 'copy',
          );
        }
        if (history) {
          await AufgabenRepository(source, now: () => today).createTask(
            name: 'Buch',
            beschreibung: '',
            erfassungsmodus: 'checkbox',
            projectId: null,
            startDate: today,
          );
          await sync(b, source);
        }
      }
      await sync(a, owner);
      final sharedTasks =
          (await b.project({'grantId': grant}))['tasks'] as List;
      final ownerTasks = (await owner.select(owner.aufgaben).get()).where(
        (t) => t.projectId == 'house',
      );
      expect(ownerTasks, hasLength(6));
      expect(
        sharedTasks.map((task) => task['name']),
        unorderedEquals(ownerTasks.map((task) => task.name)),
      );
      await a.changeGrant({
        'action': 'access',
        'grantId': grant,
        'grantVersion': 2,
        'history': false,
        'rights': {for (final key in rights.keys) key: false},
      });
      expect((await b.project({'grantId': grant}))['canCreate'], isFalse);
      final denied = throwsA(
        isA<SparkException>().having(
          (e) => e.code,
          'code',
          'permission-denied',
        ),
      );
      await expectLater(
        b.sharing({
          'action': 'createProjectContent',
          'grantId': grant,
          'operation': 'forbidden',
          'grantVersion': 3,
          'changes': [],
        }),
        denied,
      );
      await expectLater(
        b.transfer({
          'action': 'preview',
          'task': sourceId,
          'kind': 'task',
          'project': 'house',
          'targetOwner': a.uid,
          'destinationGrant': grant,
          'id': 'no-access',
          'mode': 'transfer',
          'history': false,
        }),
        denied,
      );
      final goals = ProjectGoalRepository(owner, now: () => clock);
      await goals.save(
        'house',
        const ProjectGoalPlan(
          goals: [
            ProjectGoal(
              id: 'distance',
              title: 'Zehn Kilometer',
              kind: ProjectGoalKind.measure,
              unit: 'km',
              target: 10,
              measure: GoalMeasure.sum,
            ),
          ],
        ),
        revision: 0,
      );
      await goals.record(
        'house',
        'distance',
        revision: 1,
        date: today,
        amount: 6.5,
      );
      await goals.record(
        'house',
        'distance',
        revision: 2,
        date: tomorrow,
        amount: 4,
      );
      await sync(a, owner);
      final cursor = (await (await owner.accountJournal()).position())
          .read<int>('cursor');
      final projection = (await goals.load('house')).sharedProjection();
      await a.publishProjectGoals({
        'project': 'house',
        'cursor': cursor,
        ...projection,
      });
      final shared = await b.project({'grantId': grant});
      expect(shared['goals'], projection['result']);
      expect(shared['goals'], contains('10,5 km'));
      expect(shared['goals'], isNot(contains('distance')));
      expect(shared.containsKey('goalReadings'), isFalse);
      final historyPath = 'spark/${a.uid}/archives/goals_house';
      await expectLater(b.db.get(historyPath), denied);
      await a.changeGrant({
        'action': 'access',
        'grantId': grant,
        'grantVersion': 3,
        'rights': rights,
        'history': true,
      });
      expect(
        (await b.project({'grantId': grant}))['goalReadings'],
        projection['history'],
      );
      await expectLater(
        b.db.commit([
          b.db.put(historyPath, {'project': 'house'}),
        ]),
        denied,
      );
      await goals.setClosed('house', revision: 3, closed: true);
      await sync(a, owner);
      final next = (await (await owner.accountJournal()).position()).read<int>(
        'cursor',
      );
      await expectLater(
        a.publishProjectGoals({
          'project': 'house',
          'cursor': cursor,
          ...projection,
        }),
        throwsA(isA<SparkException>().having((e) => e.code, 'code', 'aborted')),
      );
      await a.publishProjectGoals({
        'project': 'house',
        'cursor': next,
        ...(await goals.load('house')).sharedProjection(),
      });
      expect(
        (await b.project({'grantId': grant}))['goals'],
        contains('closedOn'),
      );
      await b.changeGrant({
        'action': 'leave',
        'grantId': grant,
        'grantVersion': 4,
      });
      await expectLater(b.db.get(historyPath), denied);
      await expectLater(b.project({'grantId': grant}), denied);
      await sync(a2, second);
      final other = await ProjectGoalRepository(
        second,
        now: () => clock,
      ).load('house');
      expect(other.result.closed, isTrue);
      expect(other.data.readings, hasLength(2));
      expect(await second.select(second.aufgaben).get(), hasLength(6));
    },
    timeout: const Timeout(Duration(minutes: 6)),
  );
}
