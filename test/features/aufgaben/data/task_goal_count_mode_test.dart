import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';
import 'package:momentum/features/aufgaben/data/missed_policy.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';
import 'package:momentum/features/aufgaben/data/task_goal.dart';
import 'package:momentum/features/aufgaben/data/task_goal_evaluation_display.dart';
import 'package:momentum/features/aufgaben/data/task_goal_evaluation_summary.dart';
import 'package:momentum/features/aufgaben/data/task_value_type.dart';

void main() {
  final monday = DateTime(2024, 2, 5);
  DateTime day(int offset) => DateTime(2024, 2, 5 + offset);
  late AppDatabase db;
  late AufgabenRepository repository;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repository = AufgabenRepository(db, now: () => day(7));
  });
  tearDown(() => db.close());

  Future<Aufgabe> create(
    String type, {
    String period = GoalPeriod.week,
    String alignment = GoalPeriodAlignment.calendar,
    DateTime? start,
    int? windowDays,
    int target = 6,
    bool numeric = false,
  }) async {
    await repository.createTask(
      name: 'Training',
      beschreibung: '',
      projectId: null,
      erfassungsmodus: numeric ? 'value' : 'three_state',
      valueType: numeric ? TaskValueType.number : TaskValueType.none,
      startDate: start ?? monday,
      missedPolicy: MissedPolicy.direct,
      goalType: type,
      goalValue: target,
      goalWindowDays: windowDays,
      goalPeriod: period,
      goalPeriodAlignment: alignment,
    );
    return db.select(db.aufgaben).getSingle();
  }

  test(
    '80 Prozent in zehn Tagen zählen ab Startdatum und beginnen dann neu',
    () async {
      final task = await create(
        TaskGoalType.percentage,
        period: GoalPeriod.days,
        windowDays: 10,
        start: day(-3),
        target: 80,
      );
      final version = await db.select(db.taskDefinitionVersions).getSingle();
      expect(version.goalPeriod, GoalPeriod.days);
      expect(version.goalWindowDays, 10);
      expect(version.goalPeriodAlignment, GoalPeriodAlignment.fromStartDate);
      for (var i = 0; i < 10; i++) {
        await repository.setBooleanHabitValue(
          task: task,
          scheduledDate: day(i - 3),
          value: i < 8,
        );
      }

      final live = await repository.getTaskGoalEvaluationSummary(
        task: task,
        today: day(6),
      );
      expect(live.periodStart, day(-3));
      expect(live.periodEnd, day(6));
      expect(live.windowDays, 10);
      expect(live.requiredSuccessCount, 8);
      expect(live.countedEntries, 8);
      expect(live.state, TaskGoalEvaluationState.achieved);

      final next = await repository.getTaskGoalEvaluationSummary(
        task: task,
        today: day(7),
      );
      expect(next.periodStart, day(7));
      expect(next.periodEnd, day(16));
      expect(next.countedEntries, 0);
      final history = await repository.getTaskGoalHistorySummary(
        task: task,
        today: day(7),
      );
      expect(history.blocks.single.periodStart, live.periodStart);
      expect(history.blocks.single.periodEnd, live.periodEnd);
      expect(history.blocks.single.requiredSuccessCount, 8);
      expect(history.blocks.single.state, live.state);
    },
  );

  test('Ein einzelner Tag ist zulässig und Prozentziele runden auf', () async {
    final task = await create(
      TaskGoalType.percentage,
      period: GoalPeriod.days,
      windowDays: 1,
      target: 75,
    );
    final period = TaskGoalPeriod.live(task, day(3));
    expect(period.start, day(3));
    expect(period.end, day(3));
    expect(requiredSuccessesForTask(task, days: period.days), 1);
    expect(requiredSuccessesForTask(task, days: 10), 8);
  });

  test(
    'Fehlende und nicht positive Tagesanzahlen werden nicht gespeichert',
    () async {
      for (final count in <int?>[null, 0, -1]) {
        await expectLater(
          create(
            TaskGoalType.percentage,
            period: GoalPeriod.days,
            windowDays: count,
          ),
          throwsArgumentError,
        );
      }
      expect(await db.select(db.aufgaben).get(), isEmpty);
    },
  );

  for (final (type, expected) in [
    (TaskGoalType.countPerPeriod, 5),
    (TaskGoalType.negativePerPeriod, 1),
    (TaskGoalType.activePerPeriod, 6),
  ]) {
    test('5 Ja, 1 Nein, 1 automatischer Fehlschlag – $type', () async {
      final task = await create(type);
      for (var i = 0; i < 7; i++) {
        await repository.setBooleanHabitValue(
          task: task,
          scheduledDate: day(i),
          value: i < 5,
        );
      }
      await (db.update(db.taskEntries)
        ..where((t) => t.scheduledDate.equals(day(6)))).write(
        const TaskEntriesCompanion(
          resolutionOrigin: Value(TaskEntryResolutionOrigin.automatic),
        ),
      );
      final live = await repository.getTaskGoalEvaluationSummary(
        task: task,
        today: day(6),
      );
      expect(live.periodStart, monday);
      expect(live.periodEnd, day(6));
      expect(live.countedEntries, expected);
      expect(live.successCount, 5);
      expect(live.failureCount, 2);
      expect(live.successProgress, expected / 6);
      expect(
        live.state,
        expected == 6
            ? TaskGoalEvaluationState.achieved
            : TaskGoalEvaluationState.missed,
      );
      expect(
        TaskGoalEvaluationDisplay.fromSummary(live).status.detail,
        '$expected von 6 ${TaskGoalType.mode(type).unit}',
      );
      final history =
          await repository
              .watchTaskGoalHistorySummary(task: task, today: day(7))
              .first;
      expect(history.blocks.single.countedEntries, expected);
      expect(history.blocks.single.state, live.state);
      expect(
        TaskGoalHistoryDisplay.fromSummary(history).blocks.single.detail,
        TaskGoalEvaluationDisplay.fromSummary(live).status.detail,
      );
      await repository.setBooleanHabitValue(
        task: task,
        scheduledDate: day(7),
        value: false,
      );
      final next =
          await repository
              .watchTaskGoalEvaluationSummary(task: task, today: day(7))
              .first;
      expect(next.periodStart, day(7));
      expect(next.countedEntries, type == TaskGoalType.countPerPeriod ? 0 : 1);
      expect(next.state, TaskGoalEvaluationState.reachable);
    });
  }

  test(
    'Keine Doppelzählung nach Änderung, kein Punkt für offen oder neutral',
    () async {
      final task = await create(TaskGoalType.rollingActiveCount);
      await repository.setBooleanHabitValue(
        task: task,
        scheduledDate: monday,
        value: true,
      );
      await repository.setBooleanHabitValue(
        task: task,
        scheduledDate: monday,
        value: false,
      );
      await repository.setTaskEntryNoEntry(
        task: task,
        scheduledDate: day(1),
        reason: 'Pause',
      );
      await repository.setBooleanHabitValue(
        task: task,
        scheduledDate: day(2),
        value: null,
      );
      final live = await repository.getTaskGoalEvaluationSummary(
        task: task,
        today: day(2),
      );
      expect(live.periodStart, day(-4));
      expect(live.periodEnd, day(2));
      expect(live.countedEntries, 1);
      expect(live.pendingCount, 1);
      expect(live.noEntryCount, 1);
    },
  );

  test('Ein erfasster Wert von null zählt als aktive Eingabe', () async {
    final task = await create(
      TaskGoalType.activePerPeriod,
      numeric: true,
      target: 1,
    );
    await repository.setTaskEntryValue(
      task: task,
      scheduledDate: monday,
      valueType: TaskValueType.number,
      numberValue: 0,
    );
    final live = await repository.getTaskGoalEvaluationSummary(
      task: task,
      today: monday,
    );
    expect(live.countedEntries, 1);
    expect(live.state, TaskGoalEvaluationState.achieved);
  });

  test(
    'Kalendermonate und Prozentziele berücksichtigen Schaltjahre und Teilmonate',
    () async {
      final task = await create(
        TaskGoalType.activePercentage,
        period: GoalPeriod.month,
        start: DateTime(2024, 1, 25),
        target: 80,
      );
      final live = await repository.getTaskGoalEvaluationSummary(
        task: task,
        today: monday,
      );
      expect(live.periodStart, DateTime(2024, 2));
      expect(live.periodEnd, DateTime(2024, 2, 29));
      expect(live.requiredSuccessCount, 24);
      final history = await repository.getTaskGoalHistorySummary(
        task: task,
        today: DateTime(2024, 4),
      );
      expect(history.blocks.map((b) => b.requiredSuccessCount), [25, 24, 25]);
      expect(history.blocks.last.isEvaluated, isFalse);
      expect(history.blocks.last.message, partialPeriodMessage);
      expect(
        nextGoalBlockStartForTask(task, DateTime(2024, 12, 31)),
        DateTime(2025),
      );
    },
  );

  test('Kalenderziel berücksichtigt nur verbleibende geplante Tage', () async {
    final task = await create(TaskGoalType.activePerPeriod);
    final fixed = task.copyWith(
      recurrence: HabitRecurrence.weeklyFixedDays,
      activeWeekdays: '1,3,5',
    );
    final period = TaskGoalPeriod.live(fixed, monday);
    expect(period.remainingDays(fixed, monday), 2);
    expect(period.remainingDays(fixed, day(4)), 0);
  });

  test('Ab Startdatum bleibt der 31. nach Februar der Anker', () async {
    final task = await create(
      TaskGoalType.negativePercentage,
      period: GoalPeriod.month,
      alignment: GoalPeriodAlignment.fromStartDate,
      start: DateTime(2024, 1, 31),
      target: 50,
    );
    expect(currentGoalBlockStartForTask(task, monday), DateTime(2024, 1, 31));
    expect(nextGoalBlockStartForTask(task, monday), DateTime(2024, 2, 29));
    expect(
      nextGoalBlockStartForTask(task, DateTime(2024, 3, 10)),
      DateTime(2024, 3, 31),
    );
  });

  test(
    'Wochenbeginn und vorgemerkter Wechsel folgen der Ausrichtung',
    () async {
      final task = await create(TaskGoalType.negativePerPeriod, start: day(2));
      expect(currentGoalBlockStartForTask(task, day(5)), monday);
      final anchored = task.copyWith(
        goalPeriodAlignment: GoalPeriodAlignment.fromStartDate,
      );
      expect(currentGoalBlockStartForTask(anchored, day(5)), day(2));
      expect(nextGoalBlockStartForTask(anchored, day(5)), day(9));
      await repository.scheduleTaskGoalChangeForNextBlock(
        taskId: task.id,
        today: day(5),
        goalType: TaskGoalType.activePerPeriod,
        goalValue: 4,
        goalWindowDays: null,
        goalPeriod: GoalPeriod.week,
        goalPeriodAlignment: GoalPeriodAlignment.calendar,
      );
      final planned = await repository.getNextPlannedGoalChange(
        task: task,
        today: day(5),
      );
      expect(planned?.validFrom, day(7));
      expect(planned?.goalType, TaskGoalType.activePerPeriod);
    },
  );
}
