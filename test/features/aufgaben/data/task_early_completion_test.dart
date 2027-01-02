import 'dart:io';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';
import 'package:momentum/features/aufgaben/data/task_entry_correction_service.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';
import 'package:momentum/features/aufgaben/data/task_value_commitment.dart';
import 'package:momentum/features/aufgaben/data/task_value_type.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';
import 'package:momentum/features/calendar/data/calendar_projection.dart';

void main() {
  late AppDatabase db;
  late AufgabenRepository repository;
  late DateTime clock;
  Directory? temporary;
  final today = DateTime(2026, 3, 25);
  final monday = DateTime(2026, 3, 30);

  setUp(() {
    clock = today;
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repository = AufgabenRepository(db, now: () => clock);
  });
  tearDown(() async {
    await db.close();
    await temporary?.delete(recursive: true);
    temporary = null;
  });

  Future<Aufgabe> create({
    DateTime? start,
    String recurrence = HabitRecurrence.weeklyFixedDays,
    String capture = 'checkbox',
    String commitment = TaskValueCommitment.none,
    bool allowEarly = true,
    String type = TaskTypes.task,
  }) async {
    await repository.createTask(
      name: 'Bericht',
      beschreibung: '',
      erfassungsmodus: capture,
      projectId: null,
      taskType: type,
      startDate: start ?? today,
      recurrence: recurrence,
      activeWeekdays: {DateTime.monday},
      plannedStartMinute: 540,
      plannedDurationMinutes: 45,
      allowEarlyCompletion: allowEarly,
      valueType: capture == 'value' ? TaskValueType.number : TaskValueType.none,
      valueCommitment: commitment,
    );
    return db.select(db.aufgaben).getSingle();
  }

  Future<void> setPermission(Aufgabe task, bool allowed) =>
      repository.updateTask(
        taskId: task.id,
        name: task.name,
        description: task.beschreibung,
        projectId: null,
        taskType: task.taskType,
        startDate: task.startDate,
        dueDate: task.dueDate,
        questionText: task.questionText,
        successValue: task.successValue,
        activeWeekdays: {DateTime.monday},
        recurrence: task.recurrence,
        allowEarlyCompletion: allowed,
      );

  test(
    'Ohne Vorarbeiten bleibt der Termin bis Montag nur im Kalender',
    () async {
      await repository.createTask(
        name: 'Bericht',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: null,
        taskType: TaskTypes.task,
        startDate: monday,
        recurrence: HabitRecurrence.weeklyFixedDays,
        activeWeekdays: {DateTime.monday},
      );
      final entry = await db.select(db.taskEntries).getSingle();
      expect(await repository.watchTasksByUrgency().first, isEmpty);
      final range = await repository.calendarRepository.loadRange(
        today,
        monday,
        const CalendarFilter(),
      );
      expect(range.onDay(monday).single.entry, entry);
      await expectLater(
        repository.setTaskCompleted(
          taskId: entry.taskId,
          scheduledDate: monday,
          isCompleted: true,
        ),
        throwsStateError,
      );
      await expectLater(
        repository.applyStatusCorrections(
          taskId: entry.taskId,
          targets: [
            TaskStatusCorrectionTarget(
              entryId: entry.id,
              status: TaskEntryStatus.success,
            ),
          ],
        ),
        throwsA(isA<TaskCorrectionException>()),
      );
      expect(await db.select(db.taskEntries).getSingle(), entry);
      clock = monday;
      expect(
        (await repository.watchTasksByUrgency().first).single.entry,
        entry,
      );
    },
  );

  for (final stored in [true, false]) {
    test(
      'Vorarbeiten am Mittwoch erledigt genau den Montag (gespeichert $stored)',
      () async {
        final task = await create(start: stored ? monday : today);
        final before = await db.select(db.taskEntries).get();
        expect(before, hasLength(stored ? 1 : 0));
        for (var i = 0; i < 2; i++) {
          final item = (await repository.watchTasksByUrgency().first).single;
          expect(item.scheduledDate, monday);
          expect(item.entry, before.firstOrNull);
          final range = await repository.calendarRepository.loadRange(
            today,
            monday,
            const CalendarFilter(),
          );
          expect(range.onDay(monday).single.entry, item.entry);
        }
        expect(await db.select(db.taskEntries).get(), before);
        Future<void> complete(DateTime day) => repository.setTaskCompleted(
          taskId: task.id,
          scheduledDate: day,
          isCompleted: true,
        );
        await expectLater(complete(DateTime(2026, 4, 6)), throwsStateError);
        await expectLater(complete(DateTime(2026, 3, 29)), throwsStateError);
        await complete(monday);
        await expectLater(complete(monday), throwsStateError);
        final answer = await db.select(db.taskEntries).getSingle();
        if (stored) expect(answer.id, before.single.id);
        expect(answer.scheduledDate, monday);
        expect(answer.status, TaskEntryStatus.success);
        expect(answer.effectiveAt, today);
        expect(answer.performedOn, today);
        expect(answer.respondedAt, today);
        expect(answer.plannedStartMinute, 540);
        expect(answer.plannedDurationMinutes, 45);
        expect(await repository.watchTasksByUrgency().first, isEmpty);
        final range = await repository.calendarRepository.loadRange(
          today,
          monday,
          const CalendarFilter(),
        );
        expect(range.onDay(monday).single.entry, answer);
        expect(range.onDay(today), isEmpty);
        clock = monday;
        await repository.ensureTaskInstancesUpToDate();
        expect(await db.select(db.taskEntries).getSingle(), answer);
        final onDueDay =
            await repository
                .watchTasksForDate(monday, taskType: TaskTypes.task)
                .first;
        expect(onDueDay.single.isCompleted, isTrue);
        expect(
          (await repository.watchTasksByUrgency().first).where(
            (item) => item.scheduledDate == monday,
          ),
          isEmpty,
        );
      },
    );
  }

  for (final capture in ['checkbox', 'three_state']) {
    test('Rücknahme erzeugt keinen zukünftigen Termin ($capture)', () async {
      final task = await create(capture: capture);
      await expectLater(
        capture == 'checkbox'
            ? repository.setTaskCompleted(
              taskId: task.id,
              scheduledDate: monday,
              isCompleted: false,
            )
            : repository.setBooleanHabitValue(
              task: task,
              scheduledDate: monday,
              value: null,
            ),
        throwsStateError,
      );
      expect(await db.select(db.taskEntries).get(), isEmpty);
    });
  }

  test('Schalter wirkt sofort, auch für eine noch geöffnete Karte', () async {
    final task = await create(allowEarly: false);
    expect(await repository.watchTasksByUrgency().first, isEmpty);
    await setPermission(task, true);
    final card = (await repository.watchTasksByUrgency().first).single;
    await setPermission(card.task, false);
    expect(await repository.watchTasksByUrgency().first, isEmpty);
    await expectLater(
      repository.setTaskCompleted(
        taskId: task.id,
        scheduledDate: card.scheduledDate!,
        isCompleted: true,
      ),
      throwsStateError,
    );
    expect(await db.select(db.taskEntries).get(), isEmpty);
    expect(await db.select(db.taskDefinitionVersions).get(), hasLength(1));
  });

  test(
    'Schema 28 behält Instanzen und nimmt Vorarbeiten ins Journal auf',
    () async {
      final dir = await Directory.systemTemp.createTemp('early-test-');
      temporary = dir;
      final file = File('${dir.path}/old.sqlite');
      await db.close();
      db = AppDatabase.forTesting(NativeDatabase(file));
      repository = AufgabenRepository(db, now: () => clock);
      final task = await create(start: monday, allowEarly: false);
      final entry = await db.select(db.taskEntries).getSingle();
      await db.close();
      final raw = sqlite3.open(file.path);
      raw.execute('ALTER TABLE aufgaben DROP COLUMN allow_early_completion');
      raw.execute(
        'CREATE TRIGGER sync_aufgaben_update AFTER UPDATE ON aufgaben BEGIN SELECT 1; END',
      );
      raw.execute('PRAGMA user_version=28');
      raw.dispose();

      db = AppDatabase.forTesting(NativeDatabase(file), account: true);
      repository = AufgabenRepository(db, now: () => clock);
      final journal = await db.accountJournal();
      expect(await db.select(db.aufgaben).getSingle(), task);
      expect(await db.select(db.taskEntries).getSingle(), entry);
      expect(await journal.pendingOperations(), 0);
      await setPermission(task, true);
      final change = (await journal.nextOperation()).single;
      expect(change.table, 'aufgaben');
      expect(change.before!['allow_early_completion'], 0);
      expect(change.after!['allow_early_completion'], 1);
      await journal.acknowledge(change.operationId);
      expect(
        (await repository.watchTasksByUrgency().first).single.scheduledDate,
        monday,
      );
      expect(await journal.pendingOperations(), 0);
      await repository.setTaskCompleted(
        taskId: task.id,
        scheduledDate: monday,
        isCompleted: true,
      );
      final write = (await journal.nextOperation()).single;
      expect(write.table, 'task_entries');
      expect(write.after!['id'], entry.id);
      expect(write.after!['status'], 'success');
    },
  );

  test(
    'Abhängige Serie zeigt nur den durch eine echte Antwort festgelegten Folgetermin',
    () async {
      final task = await create(
        recurrence: HabitRecurrence.weeklyAfterCompletion,
      );
      final next = DateTime(2026, 4, 1);
      Future<void> complete(DateTime day) => repository.setTaskCompleted(
        taskId: task.id,
        scheduledDate: day,
        isCompleted: true,
      );
      final open = await repository.calendarRepository.loadRange(
        today,
        next,
        const CalendarFilter(),
      );
      expect(open.unknown.single.earliest, next);
      expect(open.onDay(next), isEmpty);
      expect(
        (await repository.watchTasksByUrgency().first).single.scheduledDate,
        today,
      );
      await expectLater(complete(next), throwsStateError);
      await complete(today);
      clock = DateTime(2026, 3, 27);
      final fixed = await repository.calendarRepository.loadRange(
        today,
        next,
        const CalendarFilter(),
      );
      expect(fixed.onDay(next).single.isVirtual, isTrue);
      expect(
        (await repository.watchTasksByUrgency().first).single.scheduledDate,
        next,
      );
      expect(await db.select(db.taskEntries).get(), hasLength(1));
      await complete(next);
      final following = DateTime(2026, 4, 3);
      final range = await repository.calendarRepository.loadRange(
        today,
        following,
        const CalendarFilter(),
      );
      expect(range.onDay(next).single.entry!.performedOn, clock);
      expect(range.onDay(following).single.isVirtual, isTrue);
      clock = following;
      await repository.ensureTaskInstancesUpToDate();
      final rows = await db.select(db.taskEntries).get();
      expect(
        rows.map((entry) => entry.scheduledDate),
        unorderedEquals([today, next, following]),
      );
      expect(
        rows
            .where((entry) => entry.status == TaskEntryStatus.pending)
            .single
            .scheduledDate,
        following,
      );
    },
  );

  test('Wiederholung nach Reise zählt ab dem Durchführungstag', () async {
    final task = await create(
      recurrence: HabitRecurrence.weeklyAfterCompletion,
    );
    await repository.setTaskCompleted(
      taskId: task.id,
      scheduledDate: today,
      isCompleted: true,
    );
    // In the destination zone, the original instant falls on the previous day.
    await db.customStatement(
      'UPDATE task_entries SET effective_at=effective_at-3600',
    );
    final next = DateTime(2026, 4, 1);
    final previous = DateTime(2026, 3, 31);
    final range = await repository.calendarRepository.loadRange(
      today,
      next,
      const CalendarFilter(),
    );
    expect(range.onDay(previous), isEmpty);
    expect(range.onDay(next).single.isVirtual, isTrue);
    clock = next;
    await repository.ensureTaskInstancesUpToDate();
    expect(
      (await db.select(db.taskEntries).get()).map((e) => e.scheduledDate),
      unorderedEquals([today, next]),
    );
  });

  test(
    'Frühe Ja/Nein-Antwort nur als Erfolg, auch vor dem Serienbeginn rückgängig',
    () async {
      final task = await create(capture: 'three_state', start: monday);
      Future<void> answer(bool? value) => repository.setBooleanHabitValue(
        task: task,
        scheduledDate: monday,
        value: value,
      );
      await expectLater(answer(false), throwsStateError);
      await answer(true);
      expect((await db.select(db.taskEntries).getSingle()).performedOn, today);
      await answer(null);
      final reopened = (await repository.watchTasksByUrgency().first).single;
      expect(reopened.entry!.status, TaskEntryStatus.pending);
      expect(reopened.entry!.performedOn, isNull);
      await answer(true);
      expect(
        (await db.select(db.taskEntries).getSingle()).status,
        TaskEntryStatus.success,
      );
    },
  );

  test(
    'Wertaufgabe braucht eine echte Eingabe, auch Null ist ein Messwert',
    () async {
      final task = await create(
        capture: 'value',
        commitment: TaskValueCommitment.required,
        start: monday,
      );
      Future<void> answer(double? number) => repository.setTaskEntryValue(
        task: task,
        scheduledDate: monday,
        valueType: TaskValueType.number,
        numberValue: number,
      );
      await expectLater(answer(null), throwsArgumentError);
      await answer(0);
      final entry = await db.select(db.taskEntries).getSingle();
      expect(entry.status, TaskEntryStatus.recorded);
      expect(entry.scheduledDate, monday);
      expect(entry.performedOn, today);
      expect((await db.select(db.taskEntryValues).getSingle()).numberValue, 0);
    },
  );

  test('Frühe Pflichtwerte erfordern eine gültige Eingabe', () async {
    final task = await create(
      capture: 'value',
      commitment: TaskValueCommitment.required,
      start: monday,
    );
    for (final invalid in [-1.0, double.infinity, 3.0]) {
      await expectLater(
        repository.setTaskEntryValue(
          task: task,
          scheduledDate: monday,
          valueType: TaskValueType.number,
          numberValue: invalid,
          timeMinutes: invalid == 3 ? 17 : null,
        ),
        throwsArgumentError,
      );
    }
    expect(await db.select(db.taskEntryValues).get(), isEmpty);
  });

  test(
    'Korrektur eines frühen Messwerts behält den Durchführungstag',
    () async {
      final task = await create(
        capture: 'value',
        commitment: TaskValueCommitment.required,
        start: monday,
      );
      await repository.setTaskEntryValue(
        task: task,
        scheduledDate: monday,
        valueType: TaskValueType.number,
        numberValue: 3,
      );
      final entry = await db.select(db.taskEntries).getSingle();
      clock = DateTime(2026, 3, 31);
      await expectLater(
        repository.writePastAnswer(
          expectedEntry: entry,
          numberValue: 8,
          performedOn: DateTime(2026, 3, 24),
        ),
        throwsArgumentError,
      );
      await repository.writePastAnswer(
        expectedEntry: entry,
        numberValue: 7,
        performedOn: today,
      );
      expect((await db.select(db.taskEntryValues).getSingle()).numberValue, 7);
      final corrected = await db.select(db.taskEntries).getSingle();
      expect(corrected.id, entry.id);
      expect(corrected.performedOn, today);
      expect(corrected.scheduledDate, monday);
    },
  );

  test('Reines Tracking ist keine vorziehbare Erledigung', () async {
    final task = await create(
      capture: 'value',
      commitment: TaskValueCommitment.pureTracking,
    );
    expect(task.allowEarlyCompletion, isFalse);
    expect(await repository.watchTasksByUrgency().first, isEmpty);
    await expectLater(
      repository.setTaskEntryValue(
        task: task,
        scheduledDate: monday,
        valueType: TaskValueType.number,
        numberValue: 1,
      ),
      throwsArgumentError,
    );
    expect(await db.select(db.taskEntries).get(), isEmpty);
  });

  test('Kein Vorarbeiten für zukünftige Einmaltermine und Habits', () async {
    await create(type: TaskTypes.habit, start: monday);
    await repository.createTask(
      name: 'Einmalig',
      beschreibung: '',
      erfassungsmodus: 'checkbox',
      taskType: TaskTypes.task,
      recurrence: HabitRecurrence.none,
      dueDate: monday,
      projectId: null,
      allowEarlyCompletion: true,
    );
    expect(await repository.watchTasksByUrgency().first, isEmpty);
    for (final task in await db.select(db.aufgaben).get()) {
      expect(task.allowEarlyCompletion, isFalse);
      await expectLater(
        repository.setTaskCompleted(
          taskId: task.id,
          scheduledDate: monday,
          isCompleted: true,
        ),
        throwsStateError,
      );
    }
    clock = monday;
    expect(
      (await repository.watchTasksByUrgency().first).single.task.name,
      'Einmalig',
    );
  });
}
