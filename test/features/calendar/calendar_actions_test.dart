import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';

void main() {
  test('today pure tracking creates an entry only on explicit save', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final today = DateTime(2026, 12, 12);
    final repository = AufgabenRepository(db, now: () => today);
    await repository.createTask(
      name: 'Wert',
      beschreibung: '',
      erfassungsmodus: TaskCaptureMode.value,
      projectId: null,
      valueType: 'number',
      valueCommitment: 'pure_tracking',
      startDate: today,
    );
    final task = await db.select(db.aufgaben).getSingle();
    expect(await db.select(db.taskEntries).get(), isEmpty);
    await repository.writeCalendarOccurrence(
      expectedTask: task,
      expectedEntry: null,
      date: today,
      numberValue: 12,
      performedOn: today,
    );
    expect(await db.select(db.taskEntries).get(), hasLength(1));
    expect((await db.select(db.taskEntryValues).getSingle()).numberValue, 12);
    await db.close();
  });
  test(
    'calendar action writes one selected instance and rejects stale retry',
    () async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final today = DateTime(2026, 12, 12);
      final repository = AufgabenRepository(db, now: () => today);
      await repository.createTask(
        name: 'Kalenderaufgabe',
        beschreibung: '',
        erfassungsmodus: TaskCaptureMode.checkbox,
        projectId: null,
        taskType: 'task',
        recurrence: 'none',
        startDate: today,
        dueDate: today,
      );
      final task = await db.select(db.aufgaben).getSingle();
      final entry = await db.select(db.taskEntries).getSingle();
      final deletionPreview = await repository.previewTaskDeletion(task.id);
      await repository.writeCalendarOccurrence(
        expectedTask: task,
        expectedEntry: entry,
        date: today,
        performedOn: today,
      );
      await expectLater(
        repository.writeCalendarOccurrence(
          expectedTask: task,
          expectedEntry: entry,
          date: today,
          performedOn: today,
        ),
        throwsStateError,
      );
      await expectLater(
        repository.moveCalendarSingleToTrash(
          expectedTask: task,
          expectedEntry: entry,
          preview: deletionPreview,
        ),
        throwsStateError,
      );
      final entries = await db.select(db.taskEntries).get();
      expect(entries, hasLength(1));
      expect(entries.single.status, 'success');
      final tomorrow = DateTime(2026, 12, 13);
      await repository.createTask(
        name: 'Zukunft',
        beschreibung: '',
        erfassungsmodus: TaskCaptureMode.checkbox,
        projectId: null,
        taskType: 'task',
        recurrence: 'none',
        startDate: today,
        dueDate: tomorrow,
      );
      final futureTask = (await db.select(db.aufgaben).get()).singleWhere(
        (task) => task.name == 'Zukunft',
      );
      final futureEntry = (await db.select(db.taskEntries).get()).singleWhere(
        (entry) => entry.taskId == futureTask.id,
      );
      await expectLater(
        repository.writeCalendarOccurrence(
          expectedTask: futureTask,
          expectedEntry: futureEntry,
          date: tomorrow,
        ),
        throwsStateError,
      );
      expect(
        (await db.select(db.taskEntries).get())
            .singleWhere((entry) => entry.taskId == futureTask.id)
            .status,
        'pending',
      );
      await db.close();
    },
  );
}
