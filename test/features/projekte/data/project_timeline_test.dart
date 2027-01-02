import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/projekte/data/project_goals.dart';
import 'package:momentum/features/projekte/data/project_goal_repository.dart';
import 'package:momentum/features/projekte/data/project_contributions.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/auszeiten/data/time_off.dart';

void main() {
  late AppDatabase db;
  late ProjectGoalRepository goals;
  late DateTime today;
  DateTime july(int d) => DateTime(2027, 7, d);
  setUp(() async {
    today = july(5);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    goals = ProjectGoalRepository(db, now: () => today);
    await db.customStatement(
      "INSERT INTO projects(id,name) VALUES ('p','Keto')",
    );
    await goals.save(
      'p',
      ProjectGoalPlan(
        goals: [
          for (final fixed in [false, true])
            ProjectGoal(
              id: '$fixed',
              title: fixed ? 'Fest' : '6 Wochen',
              kind: ProjectGoalKind.period,
              start: DateTime(2027, 6, 14),
              end: july(25),
              fixedEnd: fixed,
            ),
          const ProjectGoal(
            id: 'kg',
            title: 'Gewicht',
            unit: 'kg',
            kind: ProjectGoalKind.measure,
          ),
        ],
      ),
      revision: 0,
    );
  });
  tearDown(() => db.close());

  test(
    'Preview and active days count overlapping absences once, including a pause on the extended end day',
    () async {
      final preview = await goals.previewPause(
        'p',
        pauseId: 'a',
        from: july(5),
        through: july(11),
      );
      expect(preview.single.before, july(25));
      expect(preview.single.after, july(32));
      expect((await goals.load('p')).revision, 1);
      await goals.setPause('p', pauseId: 'a', from: july(5), through: july(11));
      await goals.setPause('p', pauseId: 'b', from: july(9), through: july(11));
      await goals.setPause(
        'p',
        pauseId: 'c',
        from: july(32),
        through: july(32),
      );
      today = july(12);
      final scores = (await goals.load('p')).result.scores;
      expect(scores.first.value, '21 von 42 Tagen');
      expect(scores.first.detail, contains('02.08.2027'));
      expect(scores[1].value, '28 von 42 Tagen');
      expect(scores[1].detail, contains('25.07.2027'));
      await goals.removePause('p', pauseId: 'b');
      await goals.setPause('p', pauseId: 'a', from: july(5), through: july(8));
      expect(
        (await goals.load('p')).result.scores.first.detail,
        contains('29.07.2027'),
      );
      today = july(30);
      expect((await goals.load('p')).result.scores.first.reached, isTrue);
      expect((await goals.load('p')).result.closed, isFalse);
    },
  );
  test(
    'Abandon preserves scores, reopen continues, new run has new progress and a readable archive',
    () async {
      await goals.record('p', 'kg', revision: 1, date: july(4), amount: 78);
      await goals.savePhase(
        'p',
        revision: 2,
        title: 'Test',
        from: july(4),
        through: july(5),
      );
      await goals.abort('p', revision: 3);
      today = july(9);
      final previous = await goals.load('p');
      expect(previous.result.aborted, isTrue);
      expect(previous.result.scores.first.value, '21 von 42 Tagen');
      await goals.setClosed('p', revision: 4, closed: false);
      expect(
        (await goals.load('p')).result.scores.first.value,
        '25 von 42 Tagen',
      );
      await goals.abort('p', revision: 5);
      await expectLater(
        goals.restart('p', revision: 5),
        throwsA(isA<GoalProblem>()),
      );
      await goals.restart('p', revision: 6);
      final current = await goals.load('p');
      expect(current.result.closed, isFalse);
      expect(current.result.scores.first.value, '0 von 42 Tagen');
      expect(current.data.readings, isEmpty);
      expect(current.timeline.phases, isEmpty);
      expect(current.timeline.history.single.result.aborted, isTrue);
      expect(current.timeline.history.single.phases.single.title, 'Test');
      expect(current.timeline.history.single.samples['kg']!.single.amount, 78);
      await goals.record('p', 'kg', revision: 7, date: july(9), amount: 71);
      expect(
        (await goals.load(
          'p',
        )).timeline.history.single.samples['kg']!.single.amount,
        78,
      );
    },
  );
  test(
    'A phase compares before, during and after without changing underlying measurements',
    () async {
      for (var i = 1; i <= 5; i++) {
        await goals.record(
          'p',
          'kg',
          revision: i,
          date: july(i),
          amount: 90.0 - i,
        );
      }
      await goals.savePhase(
        'p',
        revision: 6,
        title: 'Keto',
        from: july(2),
        through: july(4),
      );
      final state = await goals.load('p');
      final phase = state.timeline.phases.single;
      final values = phase.compare(state.data.samples(state.plan.goals.last));
      expect([values.before, values.during, values.after], [89, 87, 85]);
      expect(state.data.readings, hasLength(5));
    },
  );
  test(
    'Visible task statistics filter by project and category, date and account',
    () async {
      await db.customStatement(
        "INSERT INTO projects(id,name,is_category) VALUES ('c','Ernährung',1)",
      );
      await db.customStatement(
        "UPDATE projects SET category_id='c' WHERE id='p'",
      );
      final tasks = AufgabenRepository(db, now: () => today);
      await tasks.createTask(
        name: 'Plan',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: 'p',
        taskType: 'task',
        recurrence: 'none',
      );
      final task = (await db.select(db.aufgaben).getSingle());
      await tasks.setTaskCompleted(
        taskId: task.id,
        scheduledDate: today,
        isCompleted: true,
      );
      final stats = await ProjectContributions(
        db,
      ).local(from: july(1), through: july(5), projectId: 'c');
      expect(stats.completed, 1);
      expect(stats.due, 1);
      expect(stats.average, 0.2);
    },
  );
  test(
    'Restart repeats completed preparations once and carries unfinished tasks with their deadline',
    () async {
      final tasks = AufgabenRepository(db, now: () => today);
      for (final name in ['Vorbereiten', 'Packen']) {
        await tasks.createTask(
          name: name,
          projectId: 'p',
          taskType: 'task',
          recurrence: 'none',
          dueDate: today,
          beschreibung: '',
          erfassungsmodus: 'checkbox',
        );
      }
      final all = await db.select(db.aufgaben).get();
      final prepared = all.singleWhere((a) => a.name == 'Vorbereiten');
      final open = all.singleWhere((a) => a.name == 'Packen');
      await tasks.setTaskCompleted(
        taskId: prepared.id,
        scheduledDate: today,
        isCompleted: true,
      );
      await goals.save(
        'p',
        const ProjectGoalPlan(
          goals: [
            ProjectGoal(
              id: 'check',
              title: 'Vorbereitung',
              kind: ProjectGoalKind.tasks,
            ),
          ],
        ),
        revision: 1,
      );
      expect(
        (await goals.load('p')).result.scores.single.value,
        '1 von 2 erledigt',
      );
      await goals.abort('p', revision: 2);
      today = july(6);
      await goals.restart('p', revision: 3);
      final current = await goals.load('p');
      expect(current.result.scores.single.value, '0 von 2 erledigt');
      expect(
        current.timeline.history.single.result.scores.single.value,
        '1 von 2 erledigt',
      );
      final after = await db.select(db.aufgaben).get();
      expect(after, hasLength(3));
      expect(after.singleWhere((a) => a.id == open.id).dueDate, july(5));
      final copy = after.singleWhere(
        (a) => a.id != open.id && a.id != prepared.id,
      );
      expect(copy.dueDate, july(6));
      await tasks.setTaskCompleted(
        taskId: open.id,
        scheduledDate: july(5),
        isCompleted: true,
      );
      expect(
        (await goals.load('p')).result.scores.single.value,
        '1 von 2 erledigt',
      );
      await tasks.setTaskCompleted(
        taskId: copy.id,
        scheduledDate: july(6),
        isCompleted: true,
      );
      expect(
        (await goals.load('p')).result.scores.single.value,
        '2 von 2 erledigt',
      );
    },
  );
  test(
    'Only common time off removes a shared routine from the project quota',
    () async {
      final tasks = AufgabenRepository(db, now: () => today);
      await tasks.createTask(
        name: 'Küche',
        projectId: 'p',
        taskType: 'task',
        recurrence: 'daily',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
      );
      final id = (await db.select(db.aufgaben).getSingle()).id;
      Future<int> due() => ProjectContributions(
        db,
      ).local(from: today, through: today, projectId: 'p').then((s) => s.due);
      for (final common in [false, true]) {
        await TimeOffPeriod(
          id: 'off',
          name: 'Reise',
          from: today,
          through: today,
          tasks: {id},
          personal: {id},
          shared: common ? {id} : {},
        ).write(db);
        expect(await due(), common ? 0 : 1);
      }
    },
  );
  test(
    'Month boundary, no tasks, unknown attribution and duplicate permissions',
    () {
      final all = [
        for (final id in ['a', 'b', 'b', 'c'])
          ContributionEvent(
            id: id,
            due: july(31),
            performed: july(33),
            actor: id == 'a' ? null : 'Anna',
          ),
        ContributionEvent(id: 'd', due: july(31)),
      ];
      final jul = ContributionSummary.from(
        all,
        from: july(1),
        through: july(31),
      );
      final aug = ContributionSummary.from(
        all,
        from: july(32),
        through: july(41),
      );
      expect(jul.completed, 0);
      expect(jul.quota, 0.75);
      expect(jul.maxLateDays, 2);
      expect(jul.late, 3);
      expect(jul.shares, isEmpty);
      expect(aug.completed, 3);
      expect(aug.average, 0.3);
      expect(aug.quota, isNull);
      expect(aug.shares['Anna'], closeTo(2 / 3, 0.001));
      expect(aug.shares[null], closeTo(1 / 3, 0.001));
    },
  );
}
