import 'dart:convert';
import 'dart:io';
import 'package:sqlite3/sqlite3.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/backup/backup_service.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/projekte/data/project_goals.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';

import '../../../core/backup/backup_service_test.dart' as backups;

void main() {
  late AppDatabase db;
  late ProjectRepository repo;
  late AufgabenRepository tasks;
  late DateTime day;
  const g = ProjectGoal(
    id: 'g',
    title: 'Fünf Kilo abnehmen',
    kind: ProjectGoalKind.measure,
    measure: GoalMeasure.decrease,
    target: 5,
    unit: 'kg',
  );
  const all = ProjectGoal(
    id: 'all',
    title: 'Alle Aufgaben',
    kind: ProjectGoalKind.tasks,
  );
  const optional = ProjectGoal(
    id: 'opt',
    title: 'Extra',
    kind: ProjectGoalKind.measure,
    optional: true,
  );
  setUp(() async {
    day = DateTime(2026, 3, 28);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = ProjectRepository(db, now: () => day);
    tasks = AufgabenRepository(db, now: () => day);
    await db.customStatement(
      "INSERT INTO projects(id,name) VALUES ('p','Reise'),('q','Privat')",
    );
  });
  tearDown(() async => db.close());
  Future<Aufgabe> task(
    String name, {
    bool habit = false,
    bool value = false,
  }) async {
    await tasks.createTask(
      name: name,
      beschreibung: '',
      erfassungsmodus: value ? 'value' : 'checkbox',
      projectId: value ? 'q' : 'p',
      taskType: habit ? 'habit' : 'task',
      recurrence: habit ? 'daily' : 'none',
      valueType: value ? 'number' : 'none',
      valueCommitment: value ? 'pure_tracking' : 'none',
      valueUnitKey: value ? 'km' : 'none',
    );
    return (await db.select(db.aufgaben).get()).firstWhere(
      (e) => e.name == name,
    );
  }

  Future<void> check(Aufgabe a) => tasks.setTaskCompleted(
    taskId: a.id,
    scheduledDate: day,
    isCompleted: true,
  );
  Future<ProjectGoalResult> status() =>
      repo.goals.load('p').then((s) => s.result);
  final invalid = throwsA(isA<GoalProblem>());

  test(
    'Schema 26 upgrade is additive, including assignments, archived projects and entries',
    () async {
      final dir = await Directory.systemTemp.createTemp('goals-migration');
      final file = File('${dir.path}/old.sqlite');
      var disk = AppDatabase.forTesting(NativeDatabase(file));
      addTearDown(() async {
        await disk.close();
        await dir.delete(recursive: true);
      });
      await disk.customStatement(
        "INSERT INTO projects(id,name) VALUES ('before','Garten')",
      );
      final old = AufgabenRepository(disk, now: () => day);
      await old.createTask(
        name: 'Gießen',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: 'before',
      );
      final before = await disk.select(disk.aufgaben).getSingle();
      await old.setTaskCompleted(
        taskId: before.id,
        scheduledDate: day,
        isCompleted: true,
      );
      await ProjectRepository(disk).archiveProject('before');
      final project = await disk.select(disk.projects).getSingle();
      final entry = await disk.select(disk.taskEntries).getSingle();
      await disk.close();
      final raw = sqlite3.open(file.path);
      raw.execute('DROP TABLE project_goal_readings');
      raw.execute('DROP TABLE project_goal_plans');
      raw.execute('PRAGMA user_version=26');
      raw.dispose();
      disk = AppDatabase.forTesting(NativeDatabase(file));
      expect(await disk.select(disk.projectGoalPlans).get(), isEmpty);
      expect(await disk.select(disk.projectGoalReadings).get(), isEmpty);
      expect(
        await disk.select(disk.projects).getSingle(),
        project.copyWith(isCategory: true),
      );
      expect(await disk.select(disk.aufgaben).getSingle(), before);
      expect(await disk.select(disk.taskEntries).getSingle(), entry);
      expect(
        await disk.customSelect('PRAGMA foreign_key_check').get(),
        isEmpty,
      );
    },
  );

  test(
    'Creation rolls back on incompatible source, no reassignment survives',
    () async {
      final checkbox = await task('Packen');
      final goal = ProjectGoal(
        id: 'missing',
        title: 'Messwert',
        kind: ProjectGoalKind.measure,
        sources: [checkbox.id],
      );
      await expectLater(
        repo.createProject(
          name: 'Fehler',
          description: '',
          colorHex: '#123456',
          taskIds: {checkbox.id},
          goalPlan: ProjectGoalPlan(goals: [goal]),
        ),
        invalid,
      );
      expect((await db.select(db.aufgaben).getSingle()).projectId, 'p');
      expect(await db.select(db.projects).get(), hasLength(2));
      expect(await db.select(db.projectGoalPlans).get(), isEmpty);
    },
  );

  test(
    'Date window limits both the sum and the shared readings. Durations use minutes',
    () async {
      await tasks.createTask(
        name: 'Sensible Quelle',
        beschreibung: 'Privat',
        erfassungsmodus: 'value',
        valueType: 'duration',
        valueCommitment: 'pure_tracking',
        projectId: 'q',
      );
      final source = await db.select(db.aufgaben).getSingle();
      final start = day;
      for (final n in [30, 90]) {
        await tasks.setTaskEntryValue(
          task: source,
          scheduledDate: day,
          valueType: 'duration',
          durationSeconds: n,
        );
        day = DateTime(2026, 3, day.day + 1);
      }
      final goal = ProjectGoal(
        id: 'd',
        title: 'Aktivzeit',
        kind: ProjectGoalKind.measure,
        sources: [source.id],
        unit: 'min',
        target: 0.5,
        start: start,
        end: start,
        measure: GoalMeasure.sum,
      );
      await repo.goals.save('p', ProjectGoalPlan(goals: [goal]), revision: 0);
      final state = await repo.goals.load('p');
      expect(state.result.ready, isTrue);
      final payload = state.sharedProjection();
      expect(payload['history'], contains('0,5 min'));
      expect(payload['history'], isNot(contains('1,5 min')));
      expect(jsonEncode(payload), isNot(contains(source.id)));
      expect(jsonEncode(payload), isNot(contains('Sensible Quelle')));
    },
  );

  test(
    'All tasks stay live until manual completion, freeze and reopen',
    () async {
      await repo.goals.save(
        'p',
        const ProjectGoalPlan(goals: [all, optional]),
        revision: 0,
      );
      expect((await status()).canClose, isFalse);
      await task('Trinken', habit: true);
      final first = await task('Packen');
      await check(first);
      expect((await status()).ready, isTrue);
      expect((await status()).closed, isFalse);
      final second = await task('Pass einstecken');
      expect((await status()).scores.first.fraction, 0.5);
      await expectLater(
        repo.goals.setClosed('p', revision: 1, closed: true),
        invalid,
      );
      await check(second);
      await repo.goals.setClosed('p', revision: 1, closed: true);
      await task('Licht aus');
      expect((await status()).scores.first.value, '2 von 2 erledigt');
      await expectLater(
        repo.goals.save('p', const ProjectGoalPlan(), revision: 2),
        invalid,
      );
      await expectLater(
        repo.goals.record('p', 'opt', revision: 2, date: day, amount: 2),
        invalid,
      );
      await repo.goals.setClosed('p', revision: 2, closed: false);
      expect((await status()).scores.first.value, '2 von 3 erledigt');
      expect((await status()).ready, isFalse);
      final selected = ProjectGoal(
        id: 'selection',
        title: 'Reise',
        kind: ProjectGoalKind.tasks,
        sources: [first.id],
      );
      await repo.goals.save(
        'p',
        ProjectGoalPlan(goals: [selected]),
        revision: 3,
      );
      expect((await status()).ready, isTrue);
    },
  );

  test(
    'Manual measure has real baseline, corrections, stale and delete guards, valid backups',
    () async {
      await repo.goals.save(
        'p',
        const ProjectGoalPlan(goals: [g]),
        revision: 0,
      );
      await repo.goals.record('p', 'g', revision: 1, date: day, amount: 83.25);
      expect((await status()).ready, isFalse);
      await expectLater(
        repo.goals.record('p', 'g', revision: 1, date: day, amount: 2),
        invalid,
      );
      day = DateTime(2026, 3, 30);
      await repo.goals.record('p', 'g', revision: 2, date: day, amount: 80.75);
      expect((await status()).scores.first.fraction, .5);
      final reading = (await repo.goals.load('p')).readingsFor('g').last;
      await repo.goals.record(
        'p',
        'g',
        readingId: reading.id,
        revision: 3,
        date: day,
        amount: 78.25,
      );
      expect((await status()).ready, isTrue);
      await expectLater(
        repo.goals.save('p', const ProjectGoalPlan(), revision: 4),
        invalid,
      );
      await expectLater(
        repo.goals.record('p', 'g', revision: 4, date: day, amount: double.nan),
        invalid,
      );
      await expectLater(
        repo.goals.record(
          'p',
          'g',
          revision: 4,
          date: DateTime(2026, 4),
          amount: 0,
        ),
        invalid,
      );
      await repo.goals.setClosed('p', revision: 4, closed: true);
      final backup = BackupService(db);
      final bytes = await backup.export();
      await backup.restore(await backup.prepare(bytes));
      expect((await status()).closed, isTrue);
      for (final mutate in <void Function(Map<String, dynamic>)>[
        (p) => p['tables']['project_goal_plans'][0]['configuration'] = '{}',
        (p) => p['tables']['project_goal_plans'][0]['completion'] = '{}',
        (p) => p['tables']['project_goal_readings'][0]['day'] = '2026-02-31',
        (p) => p['tables']['project_goal_readings'][0]['goal_id'] = 'unknown',
      ]) {
        await expectLater(
          backup.prepare(backups.changePayload(bytes, mutate)),
          throwsA(isA<BackupException>()),
        );
      }
      await repo.goals.setClosed('p', revision: 5, closed: false);
      await repo.goals.removeReading('p', 'g', reading.id, revision: 6);
      expect((await status()).ready, isFalse);
      await repo.goals.save(
        'p',
        const ProjectGoalPlan(),
        revision: 7,
        discardReadings: {'g'},
      );
      expect(await db.select(db.projectGoalReadings).get(), isEmpty);
    },
  );

  test(
    'One external tracking feeds several goals and projects without changing ownership',
    () async {
      final tracking = await task('Privater Name', value: true, habit: true);
      final goal = ProjectGoal(
        id: 'km',
        title: 'Wandern',
        kind: ProjectGoalKind.measure,
        sources: [tracking.id],
        target: 10,
        unit: 'km',
        measure: GoalMeasure.sum,
      );
      final count = ProjectGoal(
        id: 'days',
        title: 'Training',
        kind: ProjectGoalKind.regularity,
        sources: [tracking.id],
        target: 2,
      );
      final plan = ProjectGoalPlan(goals: [goal, count]);
      await repo.goals.save('p', plan, revision: 0);
      await repo.createProject(
        name: 'Projekt B',
        description: '',
        colorHex: '#123456',
        taskIds: {},
        goalPlan: plan,
      );
      final b = (await db.select(db.projects).get()).firstWhere(
        (p) => p.name == 'Projekt B',
      );
      for (final n in [2.5, 7.5]) {
        day = DateTime(2026, 3, day.day + 1);
        await tasks.setTaskEntryValue(
          task: tracking,
          scheduledDate: day,
          valueType: 'number',
          numberValue: n,
        );
      }
      final result = await status();
      expect(result.ready, isTrue);
      expect(result.scores.first.value, '10 km');
      expect(jsonEncode(result), isNot(contains('Privater Name')));
      expect(jsonEncode(result), isNot(contains(tracking.id)));
      expect((await repo.goals.load(b.id)).result.ready, isTrue);
      expect((await db.select(db.aufgaben).getSingle()).projectId, 'q');
      expect(await db.select(db.taskEntryValues).get(), hasLength(2));
      await db.customStatement("UPDATE aufgaben SET value_unit_key='m'");
      expect((await status()).scores.first.blocked, isTrue);
      await db.customStatement("UPDATE aufgaben SET trashed_at=1,purge_at=2");
      expect((await status()).ready, isFalse);
      await expectLater(repo.goals.save('p', plan, revision: 1), invalid);
    },
  );

  test(
    'Minimum, any and manual rules distinguish zero from missing, ignore optional goals',
    () async {
      const zero = ProjectGoal(
        id: 'z',
        title: 'Kein Zucker',
        kind: ProjectGoalKind.measure,
        atMost: true,
        target: 0,
      );
      const goals = [g, zero, all, optional];
      await expectLater(
        repo.goals.save(
          'p',
          const ProjectGoalPlan(
            goals: goals,
            rule: GoalRule.minimum,
            minimum: 4,
          ),
          revision: 0,
        ),
        invalid,
      );
      await repo.goals.save(
        'p',
        const ProjectGoalPlan(goals: goals, rule: GoalRule.any),
        revision: 0,
      );
      await repo.goals.record('p', 'opt', revision: 1, date: day, amount: 2);
      expect((await status()).ready, isFalse);
      await repo.goals.record('p', 'z', revision: 2, date: day, amount: 0);
      expect((await status()).ready, isTrue);
      await repo.goals.save(
        'p',
        const ProjectGoalPlan(goals: goals, rule: GoalRule.minimum, minimum: 2),
        revision: 3,
      );
      expect((await status()).ready, isFalse);
      await check(await task('Start'));
      expect((await status()).ready, isTrue);
      await repo.goals.save(
        'p',
        const ProjectGoalPlan(goals: goals, rule: GoalRule.manual),
        revision: 4,
      );
      expect((await status()).ready, isFalse);
      expect((await status()).canClose, isTrue);
    },
  );

  test(
    'Rate counts open planned dates and streak counts calendar days. Full period ends at midnight',
    () async {
      final a = await task('Lernen', habit: true);
      final b = await task('Üben', habit: true);
      await check(a);
      final plan = ProjectGoalPlan(
        goals: [
          for (final f in GoalFrequency.values)
            ProjectGoal(
              id: f.name,
              title: f.name,
              kind: ProjectGoalKind.regularity,
              sources: [a.id, b.id],
              frequency: f,
              target: f == GoalFrequency.percent ? 90 : 2,
            ),
          ProjectGoal(
            id: 'period',
            title: 'Keto',
            kind: ProjectGoalKind.period,
            start: day,
            end: DateTime(2026, 3, 29),
          ),
        ],
      );
      await repo.goals.save('p', plan, revision: 0);
      expect((await status()).scores[1].value, '1 von 2 · 50 %');
      await check(b);
      expect((await status()).scores[2].fraction, .5);
      day = DateTime(2026, 3, 29);
      await check(a);
      expect((await status()).scores[2].reached, isTrue);
      expect((await status()).scores.last.fraction, .5);
      day = DateTime(2026, 3, 30);
      expect((await status()).scores.last.reached, isTrue);
    },
  );

  test(
    'Archive and trash keep readings private from edits, purge removes only this plan',
    () async {
      await repo.goals.save(
        'p',
        const ProjectGoalPlan(goals: [g]),
        revision: 0,
      );
      await repo.goals.record('p', 'g', revision: 1, date: day, amount: 82);
      await repo.archiveProject('p');
      await expectLater(
        repo.goals.record('p', 'g', revision: 2, date: day, amount: 80),
        invalid,
      );
      await repo.unarchiveProject('p');
      await repo.deleteProject('p');
      await expectLater(
        repo.goals.setClosed('p', revision: 2, closed: true),
        invalid,
      );
      expect((await repo.goals.load('p')).readingsFor('g'), hasLength(1));
      await repo.purgeProject('p');
      expect(await db.select(db.projectGoalPlans).get(), isEmpty);
      expect(await db.select(db.projectGoalReadings).get(), isEmpty);
      expect(
        (await db.select(db.projects).get())
            .firstWhere((p) => p.id == 'q')
            .name,
        'Privat',
      );
    },
  );
}
