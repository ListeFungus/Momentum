import 'dart:async';

import 'package:drift/native.dart';
import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_instance_scheduler.dart';
import 'package:momentum/features/aufgaben/data/task_card_metric_preference.dart';

void main() {
  test('Tageswechsel überspringt Fristprüfungen für erledigte Tage', () async {
    final previousPrinter = driftRuntimeOptions.debugPrint;
    driftRuntimeOptions.debugPrint = (_) {};
    addTearDown(() => driftRuntimeOptions.debugPrint = previousPrinter);
    final db = AppDatabase.forTesting(
      NativeDatabase.memory(logStatements: true),
    );
    addTearDown(db.close);
    final today = DateTime(2026, 12, 31);
    final repository = AufgabenRepository(db, now: () => today);
    for (final policy in ['direct', 'buffer', 'carryover', 'none']) {
      await repository.createTask(
        name: policy,
        beschreibung: '',
        erfassungsmodus: 'three_state',
        projectId: null,
        missedPolicy: policy,
        startDate: DateTime(2026, 9, 1),
      );
    }
    await repository.ensureTaskInstancesUpToDate();
    final next = DateTime(2027, 1, 1);
    final restarted = AufgabenRepository(db, now: () => next);
    var queries = 0;
    driftRuntimeOptions.debugPrint = (message) {
      if (message.startsWith('Drift: Sent ')) queries++;
    };
    final timer = Stopwatch()..start();
    final created = await restarted.ensureTaskInstancesUpToDate();
    timer.stop();
    // ignore: avoid_print
    print('day change: $queries statements in ${timer.elapsedMilliseconds} ms');
    final count = queries;
    expect(created, 4);
    final tasks = {
      for (final t in await db.select(db.aufgaben).get()) t.id: t.name,
    };
    final counts = <String, int>{};
    for (final entry in await db.select(db.taskEntries).get()) {
      if (entry.status == 'pending') {
        counts.update(tasks[entry.taskId]!, (n) => n + 1, ifAbsent: () => 1);
      }
    }
    expect(counts, {'direct': 1, 'buffer': 2, 'carryover': 3, 'none': 123});
    expect(count, lessThan(80));
  });

  test('diagnostic: bereits vorbereiteter Tag mit 90 Tagen Historie', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final today = DateTime(2026, 12, 9);
    final repository = AufgabenRepository(db, now: () => today);
    await repository.createTask(
      name: 'Täglicher Habit',
      beschreibung: '',
      erfassungsmodus: 'three_state',
      projectId: null,
      startDate: DateTime(2026, 9, 10),
    );
    final scheduler = TaskInstanceScheduler(db, now: () => today);
    final first = Stopwatch()..start();
    final created = await scheduler.ensureEntriesForDate(date: today);
    first.stop();
    final second = Stopwatch()..start();
    final createdAgain = await scheduler.ensureEntriesForDate(date: today);
    second.stop();
    expect(created, greaterThan(0));
    expect(createdAgain, 0);
    expect(second.elapsedMilliseconds, lessThan(1000));
    // ignore: avoid_print
    print(
      'scheduler first=${first.elapsedMilliseconds}ms second=${second.elapsedMilliseconds}ms',
    );
  });

  test(
    'lange Historie lädt ohne tausende wiederholte Datenbankabfragen',
    () async {
      final previousPrinter = driftRuntimeOptions.debugPrint;
      driftRuntimeOptions.debugPrint = (_) {};
      final db = AppDatabase.forTesting(
        NativeDatabase.memory(logStatements: true),
      );
      addTearDown(db.close);
      final today = DateTime(2026, 12, 10);
      final repository = AufgabenRepository(db, now: () => today);
      await repository.createTask(
        name: 'Alter täglicher Habit',
        beschreibung: '',
        erfassungsmodus: 'three_state',
        projectId: null,
        startDate: DateTime(2026, 9, 12),
      );
      for (var index = 0; index < 4; index++) {
        await repository.createTask(
          name: 'Neues Tracking $index',
          beschreibung: '',
          erfassungsmodus: 'value',
          projectId: null,
          taskType: 'habit',
          recurrence: 'daily',
          startDate: DateTime(2026, 12, 8),
          valueType: 'number',
          valueCommitment: 'pure_tracking',
          valueUnitKey: 'custom',
        );
      }
      var queries = 0;
      driftRuntimeOptions.debugPrint = (message) {
        if (message.startsWith('Drift: Sent ')) {
          queries++;
        }
      };
      try {
        await repository.ensureTaskInstancesUpToDate();
        final firstPassQueries = queries;
        queries = 0;
        await repository.displayGroups.watchDay(today).first;
        expect(firstPassQueries, lessThan(700));
        expect(queries, lessThan(300));
      } finally {
        driftRuntimeOptions.debugPrint = previousPrinter;
      }
    },
  );

  test('neue Aufgabe macht vorbereiteten Tag wieder prüfbar', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final today = DateTime(2026, 12, 10);
    final repository = AufgabenRepository(db, now: () => today);
    await repository.ensureTaskInstancesUpToDate();
    await repository.createTask(
      name: 'Neuer Habit',
      beschreibung: '',
      erfassungsmodus: 'three_state',
      projectId: null,
      startDate: DateTime(2026, 12, 9),
    );
    final task = await db.select(db.aufgaben).getSingle();
    expect(
      (await db.select(db.taskEntries).get()).where(
        (entry) => entry.taskId == task.id && entry.scheduledDate == today,
      ),
      isEmpty,
    );
    await repository.ensureTaskInstancesUpToDate();
    expect(
      (await db.select(db.taskEntries).get()).where(
        (entry) => entry.taskId == task.id && entry.scheduledDate == today,
      ),
      hasLength(1),
    );
  });

  test('Gruppenansicht lädt nur Mitglieder statt aller Aufgaben', () async {
    final previousPrinter = driftRuntimeOptions.debugPrint;
    driftRuntimeOptions.debugPrint = (_) {};
    final db = AppDatabase.forTesting(
      NativeDatabase.memory(logStatements: true),
    );
    addTearDown(db.close);
    final today = DateTime(2026, 12, 10);
    final repository = AufgabenRepository(db, now: () => today);
    await repository.createTask(
      name: 'Gruppenmitglied',
      beschreibung: '',
      erfassungsmodus: 'three_state',
      projectId: null,
      startDate: today,
    );
    final task = await db.select(db.aufgaben).getSingle();
    final group = await repository.displayGroups.store.create('Gruppe');
    await repository.displayGroups.store.assign(task.id, group);
    for (var index = 0; index < 20; index++) {
      await repository.createTask(
        name: 'Unzugeordnet $index',
        beschreibung: '',
        erfassungsmodus: 'value',
        projectId: null,
        startDate: today,
        valueType: 'number',
        valueCommitment: 'pure_tracking',
        valueUnitKey: 'custom',
      );
    }
    var queries = 0;
    driftRuntimeOptions.debugPrint = (message) {
      if (message.startsWith('Drift: Sent ')) queries++;
    };
    try {
      final day = await repository.displayGroups.readDay(today);
      expect(day.single.items.single.task.id, task.id);
      expect(queries, lessThan(100));
    } finally {
      driftRuntimeOptions.debugPrint = previousPrinter;
    }
  });

  test('erster Aufgabenstream berechnet Kartenkennzahlen nur einmal', () async {
    final previousPrinter = driftRuntimeOptions.debugPrint;
    driftRuntimeOptions.debugPrint = (_) {};
    final db = AppDatabase.forTesting(
      NativeDatabase.memory(logStatements: true),
    );
    addTearDown(db.close);
    final today = DateTime(2026, 12, 10);
    final repository = AufgabenRepository(db, now: () => today);
    await repository.createTask(
      name: 'Habit',
      beschreibung: '',
      erfassungsmodus: 'three_state',
      projectId: null,
      startDate: today,
    );
    await repository.ensureTaskInstancesUpToDate();
    var preferenceQueries = 0;
    driftRuntimeOptions.debugPrint = (message) {
      if (message.contains('FROM "task_card_metric_preferences"')) {
        preferenceQueries++;
      }
    };
    try {
      await repository.watchTaskListForDate(today).first;
      expect(preferenceQueries, lessThan(4));
    } finally {
      driftRuntimeOptions.debugPrint = previousPrinter;
    }
  });

  test(
    'Kartenkennzahlen aktualisieren sich nach Einstellungsänderung',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final today = DateTime(2026, 12, 10);
      final repository = AufgabenRepository(db, now: () => today);
      await repository.createTask(
        name: 'Habit',
        beschreibung: '',
        erfassungsmodus: 'three_state',
        projectId: null,
        startDate: today,
      );
      final task = await db.select(db.aufgaben).getSingle();
      final updates = StreamIterator(repository.watchTaskListForDate(today));
      try {
        expect(await updates.moveNext(), isTrue);
        expect(updates.current.tasks.single.cardMetrics, isNotEmpty);
        await repository.setTaskCardMetricPreference(
          taskId: task.id,
          config: TaskCardMetricPreferenceConfig.hidden,
        );
        expect(await updates.moveNext(), isTrue);
        expect(updates.current.tasks.single.cardMetrics, isEmpty);
      } finally {
        await updates.cancel();
      }
    },
  );
}
