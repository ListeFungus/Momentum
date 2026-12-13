import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';

void main() {
  test(
    'cold habit list with a populated history',
    () async {
      const historyDays = int.fromEnvironment(
        'HABITS_HISTORY_DAYS',
        defaultValue: 120,
      );
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final start = DateTime(today.year, today.month, today.day - historyDays);
      final repository = AufgabenRepository(db, now: () => today);

      for (var index = 0; index < 30; index++) {
        await repository.createTask(
          name: 'Benchmark Habit $index',
          beschreibung: '',
          erfassungsmodus: 'three_state',
          projectId: null,
          recurrence: 'daily',
          startDate: start,
        );
      }

      final initial = Stopwatch()..start();
      final first =
          await repository
              .watchTaskListForDate(today, taskType: TaskTypes.habit)
              .first;
      initial.stop();
      expect(first.tasks.length, 30);

      final entryCount = await db
          .select(db.taskEntries)
          .get()
          .then((rows) => rows.length);
      expect(entryCount, greaterThan(30 * historyDays));

      // A fresh repository simulates reopening the app with its existing data.
      final reopened = AufgabenRepository(db, now: () => today);
      final restart = Stopwatch()..start();
      final second =
          await reopened
              .watchTaskListForDate(today, taskType: TaskTypes.habit)
              .first;
      restart.stop();
      expect(second.tasks.length, 30);

      final warm = Stopwatch()..start();
      final third =
          await reopened
              .watchTaskListForDate(today, taskType: TaskTypes.habit)
              .first;
      warm.stop();
      expect(third.tasks.length, 30);

      final separated = AufgabenRepository(db, now: () => today);
      final scheduler = Stopwatch()..start();
      await separated.ensureTaskInstancesUpToDate(date: today);
      scheduler.stop();
      final projection = Stopwatch()..start();
      final fourth =
          await separated
              .watchTaskListForDate(today, taskType: TaskTypes.habit)
              .first;
      projection.stop();
      expect(fourth.tasks.length, 30);
      debugPrint(
        'HABITS_LOAD initial_ms=${initial.elapsedMilliseconds} '
        'restart_ms=${restart.elapsedMilliseconds} '
        'warm_ms=${warm.elapsedMilliseconds} '
        'scheduler_ms=${scheduler.elapsedMilliseconds} '
        'projection_ms=${projection.elapsedMilliseconds} '
        'days=$historyDays '
        'entries=$entryCount',
      );

      expect(restart.elapsedMilliseconds, lessThan(1500));
    },
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
