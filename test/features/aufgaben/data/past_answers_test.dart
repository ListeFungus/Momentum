import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';
import 'package:momentum/features/aufgaben/data/missed_policy.dart';
import 'package:momentum/features/aufgaben/data/task_entry_correction_service.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';

void main() {
  late AppDatabase db;
  late AufgabenRepository repo;
  final today = DateTime(2026, 12, 14);
  final oldDay = DateTime(2026, 9, 29);
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = AufgabenRepository(db, now: () => today);
  });
  tearDown(() => db.close());

  Future<TaskEntry> entry(DateTime day) =>
      (db.select(db.taskEntries)
        ..where((e) => e.scheduledDate.equals(day))).getSingle();
  Future<List<Map<String, dynamic>>> exceptFor(DateTime day) async =>
      (await db.select(db.taskEntries).get())
          .where((e) => e.scheduledDate != day)
          .map((e) => e.toJson())
          .toList();

  test('#55 spätes Nein wird Ja, Auswertung folgt ohne Neustart', () async {
    await repo.createTask(
      name: 'Training',
      beschreibung: '',
      projectId: null,
      erfassungsmodus: 'three_state',
      startDate: oldDay,
      missedPolicy: MissedPolicy.buffer,
    );
    final task = await db.select(db.aufgaben).getSingle();
    await repo.setBooleanHabitValue(
      task: task,
      scheduledDate: oldDay,
      value: false,
    );
    await repo.ensureTaskInstancesUpToDate(date: today);
    await repo.setBooleanHabitValue(
      task: task,
      scheduledDate: today,
      value: false,
    );
    final otherEntries = await exceptFor(oldDay);
    final previous = await entry(oldDay);
    final stream = StreamIterator(
      repo.watchTaskAnalyticsSummary(
        taskId: task.id,
        today: today,
        from: oldDay,
        to: oldDay,
      ),
    );
    addTearDown(stream.cancel);
    expect(await stream.moveNext(), isTrue);
    expect(stream.current.negativeAnswerCount, 1);
    expect(stream.current.activeEntryCount, 1);
    await repo.writeCalendarOccurrence(
      expectedTask: task,
      expectedEntry: previous,
      date: oldDay,
      answer: true,
      performedOn: oldDay,
    );
    expect(await stream.moveNext().timeout(const Duration(seconds: 3)), isTrue);
    expect(stream.current.negativeAnswerCount, 0);
    expect(stream.current.successCount, 1);
    final corrected = await entry(oldDay);
    expect(corrected.id, previous.id);
    expect(corrected.taskDefinitionVersionId, previous.taskDefinitionVersionId);
    expect(corrected.status, TaskEntryStatus.success);
    expect(corrected.performedOn, oldDay);
    expect(await exceptFor(oldDay), otherEntries);
    await expectLater(
      repo.writeCalendarOccurrence(
        expectedTask: task,
        expectedEntry: previous,
        date: oldDay,
        answer: false,
      ),
      throwsStateError,
    );
    expect(await entry(oldDay), corrected);
  });

  test(
    '#55 einzelner Messwert nach Frist mit unverändertem Durchführungstag',
    () async {
      await repo.createTask(
        name: 'Wasser',
        beschreibung: '',
        projectId: null,
        startDate: oldDay,
        erfassungsmodus: 'value',
        valueType: 'number',
        valueCommitment: 'required',
        missedPolicy: MissedPolicy.direct,
      );
      await repo.ensureTaskInstancesUpToDate(date: today);
      final task = await db.select(db.aufgaben).getSingle();
      final otherEntries = await exceptFor(oldDay);
      final performed = DateTime(2026, 9, 30);
      await repo.writeCalendarOccurrence(
        expectedTask: task,
        expectedEntry: await entry(oldDay),
        date: oldDay,
        numberValue: 0,
        performedOn: performed,
      );
      final zero = await entry(oldDay);
      expect(zero.numberValue, 0);
      final summary = StreamIterator(
        repo.watchTaskValueAnalyticsSummaryForPeriodRange(
          task: task,
          from: oldDay,
          to: oldDay,
        ),
      );
      addTearDown(summary.cancel);
      expect(await summary.moveNext(), isTrue);
      expect(summary.current.recordedCount, 1);
      expect(summary.current.sum, 0);
      await repo.writeCalendarOccurrence(
        expectedTask: task,
        expectedEntry: zero,
        date: oldDay,
        numberValue: 2.5,
      );
      expect(
        await summary.moveNext().timeout(const Duration(seconds: 3)),
        isTrue,
      );
      expect(summary.current.recordedCount, 1);
      expect(summary.current.sum, 2.5);
      expect((await entry(oldDay)).performedOn, performed);
      expect(
        (await db.select(db.taskEntryValues).getSingle()).numberValue,
        2.5,
      );
      expect(await exceptFor(oldDay), otherEntries);
      expect(await repo.undoLatestTaskCorrection(task.id), isTrue);
      expect((await db.select(db.taskEntryValues).getSingle()).numberValue, 0);
      expect(await exceptFor(oldDay), otherEntries);
    },
  );

  test(
    '#55 Nachtrag erzeugt keinen weiteren Termin vor vorhandener Folgeinstanz',
    () async {
      final start = DateTime(2026, 12, 6);
      await repo.createTask(
        name: 'Filter',
        beschreibung: '',
        projectId: null,
        taskType: 'task',
        erfassungsmodus: 'checkbox',
        recurrence: HabitRecurrence.weeklyAfterCompletion,
        startDate: start,
        missedPolicy: MissedPolicy.direct,
      );
      await repo.ensureTaskInstancesUpToDate(date: today);
      final task = await db.select(db.aufgaben).getSingle();
      final before = await exceptFor(start);
      expect(before, hasLength(1));
      await repo.setTaskCompleted(
        taskId: task.id,
        scheduledDate: start,
        isCompleted: true,
        performedOn: start,
      );
      await repo.ensureTaskInstancesUpToDate(date: today);
      expect(await exceptFor(start), before);
    },
  );

  test(
    '#55 alte Erfolgsrichtung und Korrekturschutz bei geändertem Eintrag',
    () async {
      final old = DateTime(1999, 3, 5);
      await repo.createTask(
        name: 'Kein Zucker',
        beschreibung: '',
        projectId: null,
        erfassungsmodus: 'three_state',
        startDate: old,
        successValue: false,
      );
      final initial = await entry(old);
      // Simulate a later definition with the opposite success direction.
      await db
          .update(db.aufgaben)
          .write(const AufgabenCompanion(successValue: Value(true)));
      final operation = await repo.writePastAnswer(
        expectedEntry: initial,
        answer: false,
      );
      expect(operation, isNotNull);
      final corrected = await entry(old);
      expect(corrected.status, TaskEntryStatus.success);
      expect(corrected.checkboxValue, isFalse);
      expect(corrected.performedOn, old);
      await expectLater(
        repo.writePastAnswer(expectedEntry: initial, answer: true),
        throwsA(isA<TaskCorrectionException>()),
      );
      expect(await entry(old), corrected);
      await repo.setTaskEntryNote(
        taskId: initial.taskId,
        scheduledDate: old,
        note: 'Spätere Notiz',
      );
      await expectLater(
        repo.undoLatestTaskCorrection(
          initial.taskId,
          expectedOperationId: operation,
        ),
        throwsA(isA<TaskCorrectionException>()),
      );
      expect((await entry(old)).note, 'Spätere Notiz');
    },
  );

  test(
    '#55 leere Messtage nur einmal und mit passender Einheit befüllen',
    () async {
      await repo.createTask(
        name: 'Strecke',
        beschreibung: '',
        projectId: null,
        erfassungsmodus: 'value',
        valueType: 'number',
        valueCommitment: 'pure_tracking',
        startDate: oldDay,
      );
      final task = await db.select(db.aufgaben).getSingle();
      final target = await repo.pastAnswerTarget(task, oldDay);
      expect(target, isNotNull);
      expect(target!.entry, isNull);
      final tooEarly = DateTime(2026, 9, 28);
      expect(await repo.pastAnswerTarget(task, tooEarly), isNull);
      expect(await repo.pastAnswerTarget(task, today), isNull);
      expect(
        await repo.pastAnswerTarget(task.copyWith(valueUnitKey: 'km'), oldDay),
        isNull,
      );
      expect(await db.select(db.taskEntries).get(), isEmpty);
      Future<void> save(DateTime day, double value) => repo.setTaskEntryValue(
        task: target.task,
        scheduledDate: day,
        expectEmptyPastDay: true,
        valueType: 'number',
        numberValue: value,
        performedOn: day,
      );
      await expectLater(
        save(tooEarly, 1),
        throwsA(isA<TaskCorrectionException>()),
      );
      await save(oldDay, 0);
      await expectLater(
        save(oldDay, 2),
        throwsA(isA<TaskCorrectionException>()),
      );
      expect((await db.select(db.taskEntryValues).getSingle()).numberValue, 0);
      expect(
        (await db.select(db.taskEntries).getSingle()).scheduledDate,
        oldDay,
      );
    },
  );

  test('#55 kein Nachtrag für fremden Stand, heute oder Papierkorb', () async {
    final yesterday = DateTime(2026, 12, 13);
    await repo.createTask(
      name: 'Training',
      beschreibung: '',
      projectId: null,
      erfassungsmodus: 'three_state',
      startDate: yesterday,
    );
    await repo.ensureTaskInstancesUpToDate(date: today);
    final previous = await entry(yesterday);
    for (final target in [
      await entry(today),
      previous.copyWith(id: 'another'),
    ]) {
      await expectLater(
        repo.writePastAnswer(expectedEntry: target, answer: true),
        throwsA(isA<TaskCorrectionException>()),
      );
    }
    await repo.deleteTask(previous.taskId);
    await expectLater(
      repo.writePastAnswer(expectedEntry: previous, answer: true),
      throwsA(isA<TaskCorrectionException>()),
    );
    expect(await entry(yesterday), previous);
    expect((await entry(today)).status, TaskEntryStatus.pending);
  });
}
