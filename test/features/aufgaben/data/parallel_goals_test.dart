import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_goal.dart';
import 'package:momentum/features/aufgaben/data/parallel_goals.dart';
import 'package:momentum/features/auszeiten/data/time_off.dart';

void main() {
  late AppDatabase db;
  late AufgabenRepository repo;
  DateTime day(int n) => DateTime(2027, 1, n);
  const longer = GoalRule(
    id: 'long',
    type: TaskGoalType.percentage,
    value: 80,
    period: GoalPeriod.days,
    days: 30,
    rollingPercentage: true,
  );
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = AufgabenRepository(db, now: () => day(30));
  });
  tearDown(() => db.close());
  Future<Aufgabe> create({GoalRule extra = longer}) async {
    await repo.createTask(
      name: 'Lesen',
      beschreibung: '',
      erfassungsmodus: 'checkbox',
      projectId: null,
      missedPolicy: 'direct',
      startDate: day(1),
      goalType: TaskGoalType.rollingSuccessCount,
      goalWindowDays: 7,
      goalValue: 5,
      goals: GoalSet(additional: [extra]),
    );
    return db.select(db.aufgaben).getSingle();
  }

  test(
    'Zwei unabhängige Fenster, Hauptziel, Pause und Archiv behalten frühere Ergebnisse',
    () async {
      final task = await create();
      await db.delete(db.taskEntries).go();
      for (var d = 1; d <= 30; d++) {
        final success = d <= 16 || d >= 26;
        await db
            .into(db.taskEntries)
            .insert(
              TaskEntriesCompanion.insert(
                id: '$d',
                taskId: task.id,
                scheduledDate: day(d),
                updatedAt: day(d),
                status: Value(success ? 'success' : 'failure'),
                checkboxValue: Value(success),
                resolutionOrigin: const Value('manual'),
              ),
            );
      }
      final result = await repo.parallelGoals(task, day(30));
      expect(result.first.isMain, isTrue);
      expect(result.first.achieved, isTrue);
      expect(result.first.result, contains('5 von 5'));
      expect(result.last.achieved, isFalse);
      expect(result.last.result, contains('70 %'));
      final set = await GoalSet.load(db, task.id);
      await set.copy(main: 'long').save(db, task, day(31));
      final next = await repo.parallelGoals(task, day(31));
      expect(next.last.isMain, isTrue);
      expect(next.first.rule.value, 5);
      expect(
        next.last.result,
        '66,7 %',
        reason: 'Das rollierende Ziel zählt weiterhin die letzten 30 Tage.',
      );
      await set
          .copy(additional: [longer.copy(state: GoalState.paused)])
          .save(db, task, day(32));
      expect((await repo.parallelGoals(task, day(32))).last.result, 'Pausiert');
      await set
          .copy(additional: [longer.copy(state: GoalState.archived)])
          .save(db, task, day(33));
      expect(await repo.parallelGoals(task, day(33)), hasLength(1));
      expect(
        (await repo.parallelGoals(task, day(30))).last.result,
        contains('70 %'),
      );
      expect(
        (await GoalSet.load(db, task.id)).additional.single.state,
        GoalState.archived,
      );
    },
  );
  test('Ungültiges zweites Ziel verhindert die gesamte Anlage', () async {
    await expectLater(create(extra: longer.copy(value: 101)), throwsStateError);
    expect(await db.select(db.aufgaben).get(), isEmpty);
  });
  test('Erst endgültiges Löschen entfernt alle Zielrevisionen', () async {
    final task = await create();
    await repo.moveTaskToTrash(await repo.previewTaskDeletion(task.id));
    expect((await GoalSet.load(db, task.id)).additional, hasLength(1));
    await repo.permanentlyDeleteTask(task.id);
    expect((await GoalSet.load(db, task.id)).additional, isEmpty);
  });
  test('Eine Auszeit verkürzt nur das betroffene Zielfenster', () async {
    final task = await create();
    await db
        .into(db.taskEntries)
        .insert(
          TaskEntriesCompanion.insert(
            id: 'urlaub',
            taskId: task.id,
            scheduledDate: day(3),
            updatedAt: day(3),
          ),
          mode: InsertMode.insertOrIgnore,
        );
    await TimeOffPeriod(
      id: 'off',
      name: 'Urlaub',
      from: day(3),
      through: day(4),
      tasks: {task.id},
    ).write(db);
    final result = await repo.parallelGoals(task, day(30));
    expect(result.first.result, isNot(contains('Ohne Wertung')));
    expect(result.last.result, contains('Ohne Wertung'));
  });
  test(
    'Messwerte dürfen verschiedene Vergleiche auf derselben Eingabe abbilden',
    () async {
      await repo.createTask(
        name: 'Strecke',
        beschreibung: '',
        erfassungsmodus: 'value',
        valueType: 'number',
        valueCommitment: 'required',
        projectId: null,
        startDate: day(30),
        missedPolicy: 'direct',
        goalType: TaskGoalType.valueSumMin,
        goalValue: 8,
        goalWindowDays: 7,
        goals: const GoalSet(
          additional: [
            GoalRule(
              id: 'avg',
              type: TaskGoalType.valueAverageMax,
              value: 3,
              days: 30,
            ),
          ],
        ),
      );
      final task = await db.select(db.aufgaben).getSingle();
      final entry = await db.select(db.taskEntries).getSingle();
      await (db.update(db.taskEntries)..where(
        (t) => t.id.equals(entry.id),
      )).write(const TaskEntriesCompanion(status: Value('recorded')));
      await db
          .into(db.taskEntryValues)
          .insert(
            TaskEntryValuesCompanion.insert(
              id: 'value',
              entryId: entry.id,
              valueType: 'number',
              numberValue: const Value(10),
              updatedAt: day(30),
            ),
          );
      final result = await repo.parallelGoals(task, day(30));
      expect(result.map((g) => g.achieved), [true, false]);
      expect(await db.select(db.taskEntryValues).get(), hasLength(1));
    },
  );
}
