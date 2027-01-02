import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/firebase/momentum_firebase.dart'
    show checkSharedRows;
import 'package:momentum/core/firebase/spark.dart';
import 'package:momentum/core/firebase/spark_store.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'package:momentum/features/projekte/data/project_goals.dart';
import 'spark_drift_test.dart' show sync;
import 'spark_smoke.dart' show token;

void main() {
  test(
    'Category grant covers new children, private items close all paths',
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

      final a = user('max'), b = user('lea'), c = user('tom');
      for (final s in [a, b, c]) {
        await s.people({
          'action': 'saveProfile',
          'name': s.uid[0],
          'handle': s.uid,
        });
      }
      final db = AppDatabase.forTesting(NativeDatabase.memory(), account: true);
      addTearDown(db.close);
      await db.accountJournal();
      final today = DateTime(2026, 12, 24);
      final repo = ProjectRepository(db, now: () => today);
      final tasks = AufgabenRepository(db, now: () => today);
      Future<String> create(String name, {String? parent}) async {
        await repo.createProject(
          name: name,
          description: '',
          colorHex: '#345678',
          taskIds: {},
          isCategory: parent == null,
          categoryId: parent,
        );
        return (await repo.watchProjects().first)
            .singleWhere((p) => p.name == name)
            .id;
      }

      Future<String> task(String name, String id, {bool hidden = false}) async {
        await tasks.createTask(
          name: name,
          beschreibung: '',
          erfassungsmodus: 'checkbox',
          projectId: id,
          startDate: today,
          isPrivate: hidden,
        );
        return (await db.select(db.aufgaben).get())
            .singleWhere((t) => t.name == name)
            .id;
      }

      Future<String> share(String kind, String id, {Spark? client}) async {
        final recipient = client ?? b;
        await a.invite({
          'recipient': recipient.uid,
          'kind': kind,
          'objectId': id,
          'invitationId': id,
          if (kind == 'bundle') 'includeSources': true,
          'history': client == null,
          'rights': {
            'record': true,
            'correct': true,
            'edit': true,
            'create': kind == 'project',
            'removeOwn': false,
          },
        });
        final grant = '${a.uid}~${recipient.uid}~$kind~$id';
        await recipient.changeGrant({
          'action': 'accept',
          'invitationId': grant,
          'offerVersion': 1,
        });
        return grant;
      }

      Future<Json> day() => b.feed({'action': 'day', 'day': '2026-12-24'});
      Future<void> denied(String path) => expectLater(
        b.db.get('spark/${a.uid}/$path'),
        throwsA(
          isA<SparkException>().having(
            (e) => e.code,
            'code',
            'permission-denied',
          ),
        ),
      );
      final category = await create('Gesundheit');
      final habit = await task('Trinken', category);
      await sync(a, db);
      final grant = await share('project', category);
      final child = await create('Lauf', parent: category);
      final runId = await task('Training', child);
      final secret = await task('Privat', child, hidden: true);
      await sync(a, db);
      await denied('items/$secret');
      expect((await day())['projects'], hasLength(2));
      expect((await day())['results'], hasLength(2));
      await b.project({'grantId': grant, 'projectId': child});
      final card = (await day())['results'].singleWhere(
        (c) => c['taskId'] == runId,
      );
      expect(card['recordingPath'], grant);
      await b.sharing({
        'operation': 'check',
        'action': 'recordCheckbox',
        'owner': a.uid,
        'entryId': card['entry'],
        'taskId': runId,
        'grantId': grant,
        'grantVersion': card['recordingVersion'],
        'baseRevision': card['revision'],
        'performedOn': '2026-12-24',
        'completed': true,
      });
      await sync(a, db);
      // A fresh grant without history can still see the habit, but not a prior answer.
      final historyFree = await share('project', category, client: c);
      await b.sharing({
        'action': 'editProject',
        'projectId': child,
        'grantId': grant,
        'grantVersion': 2,
        'operation': 'rename',
        'changes': {'name': 'Lauf 2027'},
      });
      await sync(a, db);
      expect(
        (await repo.watchChildren(category).first).single.name,
        'Lauf 2027',
      );
      await repo.goals.save(
        child,
        const ProjectGoalPlan(
          goals: [
            ProjectGoal(
              id: 'length',
              title: 'Strecke',
              kind: ProjectGoalKind.measure,
              unit: 'km',
              target: 10,
            ),
          ],
        ),
        revision: 0,
      );
      await repo.goals.record(
        child,
        'length',
        revision: 1,
        date: today,
        amount: 6,
      );
      await sync(a, db);
      final cursor = (await (await db.accountJournal()).position()).read<int>(
        'cursor',
      );
      final projection = (await repo.goals.load(child)).sharedProjection();
      await a.publishProjectGoals({
        'project': child,
        'cursor': cursor,
        ...projection,
      });
      expect(
        (await b.project({
          'grantId': grant,
          'projectId': child,
        }))['goalReadings'],
        projection['history'],
      );
      final partial = await c.project({
        'grantId': historyFree,
        'projectId': child,
      });
      expect(partial['goals'], projection['result']);
      expect(partial.containsKey('goalReadings'), isFalse);
      await expectLater(
        c.db.get('spark/${a.uid}/archives/goals_$child'),
        throwsA(
          isA<SparkException>().having(
            (e) => e.code,
            'code',
            'permission-denied',
          ),
        ),
      );

      Future<Json> thirdDay() => c.feed({'action': 'day', 'day': '2026-12-24'});
      expect((await thirdDay())['results'].single['taskId'], habit);
      await expectLater(
        c.db.get('spark/${a.uid}/sparkEvents/${card['entry']}'),
        throwsA(
          isA<SparkException>().having(
            (e) => e.code,
            'code',
            'permission-denied',
          ),
        ),
      );
      await share('task', runId);
      expect((await day())['results'], hasLength(2));
      await repo.visibility.setPrivate(
        projectId: child,
        id: runId,
        bundle: false,
        value: true,
      );
      await sync(a, db);
      expect((await day())['results'].single['taskId'], habit);
      await denied('items/$runId');
      await denied('sparkEvents/${card['entry']}');
      await repo.visibility.setPrivate(
        projectId: child,
        id: runId,
        bundle: false,
        value: false,
      );
      await sync(a, db);
      expect((await day())['results'], hasLength(2));
      Future<void> update(bool hidden, String? parent) async {
        await repo.updateProject(
          projectId: child,
          name: 'Lauf',
          description: '',
          colorHex: '#345678',
          categoryId: Value(parent),
          isPrivate: hidden,
        );
        await sync(a, db);
      }

      await update(true, category);
      await denied('archives/goals_$child');
      await denied('projects/$child');
      await denied('items/$runId');
      expect((await day())['projects'], hasLength(1));
      await update(false, null);
      await denied('projects/$child');
      await expectLater(
        c.db.get('spark/${a.uid}/items/$runId'),
        throwsA(
          isA<SparkException>().having(
            (e) => e.code,
            'code',
            'permission-denied',
          ),
        ),
      );
      // The independent task grant resumes, but no category access remains.
      expect((await day())['results'], hasLength(2));
      // A bundle with explicit access to two sources must stop granting both
      // source paths when the bundle itself is made private.
      for (final name in ['Vorher', 'Nachher']) {
        await tasks.createTask(
          name: name,
          beschreibung: '',
          erfassungsmodus: 'value',
          projectId: null,
          valueType: 'number',
          valueCommitment: 'pure_tracking',
          valueUnitKey: 'custom',
          valueUnitLabel: 'kcal',
        );
      }
      final values =
          (await db.select(db.aufgaben).get())
              .where((t) => t.erfassungsmodus == 'value')
              .toList();
      final bundle = await tasks.createValueBundle(
        name: 'Differenz',
        bundleType: 'difference',
        firstTaskId: values.first.id,
        secondTaskId: values.last.id,
        projectId: category,
      );
      await sync(a, db);
      expect(await a.bundleVersion(a.uid, bundle, '2026-12-24'), isNotNull);
      expect(
        (await day())['results'].any((row) => row['bundleId'] == bundle),
        isTrue,
      );
      await share('bundle', bundle);
      for (final t in values) {
        expect(await b.db.get('spark/${a.uid}/items/${t.id}'), isNotNull);
      }
      await repo.visibility.setPrivate(
        projectId: category,
        id: bundle,
        bundle: true,
        value: true,
      );
      await sync(a, db);
      await denied('items/$bundle');
      for (final t in values) {
        await denied('items/${t.id}');
      }
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
