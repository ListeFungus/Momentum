import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/backup/backup_service.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/flexible_series.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';
import 'package:momentum/features/aufgaben/data/task_work.dart';
import 'package:momentum/features/auszeiten/data/time_off.dart';

void main() {
  test(
    'Auszeit, Schritte und Arbeitszeit überstehen die Sicherung und das Zurücknehmen eines Abschlusses',
    () async {
      final day = DateTime(2027, 5, 3);
      final next = DateTime(2027, 5, 10);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final restored = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      addTearDown(restored.close);
      final repo = AufgabenRepository(db, now: () => day);
      late TaskEntry bath;
      late TaskEntry kitchen;
      await repo.createTask(
        name: 'Bad putzen',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: null,
        taskType: 'task',
        recurrence: HabitRecurrence.chooseNext,
        workDraft: const TaskWorkDraft(
          steps: [WorkStep('1', 'Dusche'), WorkStep('2', 'Boden')],
          trackTime: true,
        ),
        onInitialEntry: (_, e) => bath = e,
      );
      await repo.createTask(
        name: 'Küche',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: null,
        taskType: 'task',
        onInitialEntry: (_, e) => kitchen = e,
      );
      await repo.work.setStep(bath.id, '1', done: true, note: 'Fugen');
      await repo.work.addMinutes(bath.id, 12);
      await repo.setTaskCompleted(
        taskId: bath.taskId,
        scheduledDate: day,
        isCompleted: true,
        next: NextOccurrence(next),
      );
      await TimeOffPeriod(
        id: 'trip',
        name: 'Urlaub',
        from: day,
        through: next,
        tasks: {kitchen.taskId},
      ).write(db);
      final backup = BackupService(restored);
      await backup.restore(
        await backup.prepare(await BackupService(db).export()),
      );
      final reopened = AufgabenRepository(restored, now: () => day);
      expect(
        (await TimeOffIndex.load(restored)).excludes(kitchen.taskId, next),
        isTrue,
      );
      expect((await reopened.work.read(bath.id)).checked, {'1', '2'});
      final successor = (await restored.select(restored.taskEntries).get())
          .singleWhere((e) => e.scheduledDate == next);
      expect((await reopened.work.read(successor.id)).checked, isEmpty);
      await reopened.setTaskCompleted(
        taskId: bath.taskId,
        scheduledDate: day,
        isCompleted: false,
      );
      final progress = await reopened.work.read(bath.id);
      expect(progress.checked, {'1'});
      expect(progress.notes['1'], 'Fugen');
      expect(progress.total(day).inMinutes, 12);
      expect(
        (await restored.select(restored.taskEntries).get()).map((e) => e.id),
        unorderedEquals([bath.id, kitchen.id]),
      );
    },
  );
}
