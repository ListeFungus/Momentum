import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_goal.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';
import 'package:momentum/features/auszeiten/data/time_off.dart';

void main() {
  DateTime day(int d) => DateTime(2027, 7, d);
  late AppDatabase db;
  late AufgabenRepository repo;
  late DateTime clock;
  setUp(() {
    clock = day(5);
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = AufgabenRepository(db, now: () => clock);
  });
  tearDown(() => db.close());
  Future<Aufgabe> routine({
    String missed = 'direct',
    String recurrence = 'daily',
  }) async {
    await repo.createTask(
      name: 'Küche',
      beschreibung: '',
      erfassungsmodus: 'checkbox',
      projectId: null,
      recurrence: recurrence,
      missedPolicy: missed,
      goalType: TaskGoalType.countPerPeriod,
      goalValue: 5,
    );
    return db.select(db.aufgaben).getSingle();
  }

  Future<void> off(Aufgabe task, int start, int end) => TimeOffPeriod(
    id: 'vacation',
    name: 'Urlaub',
    from: day(start),
    through: day(end),
    tasks: {task.id},
  ).write(db);
  Future<void> answer(Aufgabe task, int d) =>
      repo.setBooleanHabitValue(task: task, scheduledDate: day(d), value: true);

  test(
    'Urlaub hält die Termine offen, zählt weder Ja noch Nein und überbrückt die Serie',
    () async {
      final task = await routine();
      await off(task, 7, 9);
      clock = day(11);
      await repo.ensureTaskInstancesUpToDate();
      for (final d in [5, 6, 7, 10, 11]) {
        await answer(task, d);
      }
      final entries = await db.select(db.taskEntries).get();
      expect(entries, hasLength(7));
      expect(
        entries.singleWhere((e) => e.scheduledDate == day(8)).status,
        'pending',
      );
      expect(
        entries.singleWhere((e) => e.scheduledDate == day(7)).status,
        'success',
      );
      final summary = await repo.getTaskAnalyticsSummary(
        taskId: task.id,
        today: clock,
      );
      expect(summary.successCount, 4);
      expect(summary.dueCount, 4);
      expect(summary.pendingCount, 0);
      expect((await repo.watchStreak(task.id).first).current, 4);
      expect(
        (await repo.watchDailyCompletionSummary(endingOn: clock).first).total,
        4,
      );
      final goal = await repo.getTaskGoalEvaluationSummary(
        task: task,
        today: clock,
      );
      expect(goal.state, 'not_evaluated');
      final history = await repo.getTaskGoalHistorySummary(
        task: task,
        today: day(12),
      );
      expect(history.blocks.single.state, 'not_evaluated');
    },
  );
  test(
    'Kein Übertrag für ausgesetzte Tage, ältere Pflichten bleiben sichtbar',
    () async {
      final task = await routine(missed: 'carryover');
      await off(task, 6, 8);
      clock = day(9);
      await repo.ensureTaskInstancesUpToDate();
      final list = await repo.watchTasksForDate(clock).first;
      expect(
        list.map((t) => t.scheduledDate),
        unorderedEquals([day(5), day(9)]),
      );
    },
  );
  test(
    'Nach Abschluss geplant gibt es höchstens einen fälligen Rückkehrtermin',
    () async {
      final task = await routine(
        recurrence: HabitRecurrence.customAfterCompletion(2),
      );
      await answer(task, 5);
      await off(task, 6, 9);
      clock = day(10);
      await repo.ensureTaskInstancesUpToDate();
      final list = await repo.watchTasksForDate(clock).first;
      expect(list.map((t) => t.scheduledDate), [day(10)]);
      expect(
        (await db.select(db.taskEntries).get()).map((e) => e.scheduledDate),
        unorderedEquals([day(5), day(7), day(10)]),
      );
    },
  );

  test(
    'Nur persönliche Auszeit lässt gemeinsame Fristen unverändert',
    () async {
      final task = await routine();
      await TimeOffPeriod(
        id: 'privat',
        name: 'Urlaub',
        from: day(5),
        through: day(5),
        tasks: {task.id},
        personal: {task.id},
      ).write(db);
      await TimeOffPeriod(
        id: 'gemeinsam',
        name: 'Brückentag',
        from: day(6),
        through: day(6),
        tasks: {task.id},
        shared: {task.id},
      ).write(db);
      clock = day(7);
      await repo.ensureTaskInstancesUpToDate();
      final entries = await db.select(db.taskEntries).get();
      expect(
        entries.singleWhere((e) => e.scheduledDate == day(5)).status,
        isNot('pending'),
      );
      expect(
        entries.singleWhere((e) => e.scheduledDate == day(6)).status,
        'pending',
      );
      await answer(task, 7);
      expect(
        (await repo.getTaskAnalyticsSummary(
          taskId: task.id,
          today: clock,
        )).dueCount,
        1,
      );
    },
  );
}
