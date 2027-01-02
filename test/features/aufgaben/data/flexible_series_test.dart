import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/flexible_series.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';

void main() {
  final start = DateTime(2027, 5, 3);
  late DateTime clock;
  late AppDatabase db;
  late AufgabenRepository repo;
  late String id;
  setUp(() async {
    clock = start;
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = AufgabenRepository(db, now: () => clock);
    await repo.createTask(
      name: 'Öl wechseln',
      beschreibung: '',
      erfassungsmodus: 'checkbox',
      projectId: null,
      taskType: 'task',
      recurrence: HabitRecurrence.chooseNext,
    );
    id = (await db.select(db.aufgaben).getSingle()).id;
  });
  tearDown(() => db.close());
  Future<List<TaskEntry>> entries() => db.select(db.taskEntries).get();
  test('Erst endgültiges Löschen entfernt Folgetermin-Verknüpfungen', () async {
    await repo.setTaskCompleted(
      taskId: id,
      scheduledDate: start,
      isCompleted: true,
      next: NextOccurrence(DateTime(2027, 5, 4)),
    );
    Future<Iterable<FeatureRecord>> links() async =>
        (await db.select(db.featureRecords).get()).where(
          (r) => r.kind == 'nextOccurrence',
        );
    await repo.moveTaskToTrash(await repo.previewTaskDeletion(id));
    expect(await links(), hasLength(1));
    await repo.permanentlyDeleteTask(id);
    expect(await links(), isEmpty);
  });
  test('no invented dates, cancellation and atomic undo', () async {
    clock = DateTime(2027, 5, 6);
    await repo.ensureTaskInstancesUpToDate();
    final initial = (await entries()).single;
    await expectLater(
      repo.setTaskCompleted(
        taskId: id,
        scheduledDate: start,
        isCompleted: true,
      ),
      throwsA(anything),
    );
    expect((await entries()).single.status, TaskEntryStatus.pending);
    final op = await repo.writePastAnswer(
      expectedEntry: initial,
      answer: true,
      performedOn: DateTime(2027, 5, 4),
      next: NextOccurrence(DateTime(2027, 5, 11), minute: 450, duration: 25),
    );
    final next = (await entries()).singleWhere((e) => e.status == 'pending');
    expect(next.scheduledDate, DateTime(2027, 5, 11));
    expect(next.plannedStartMinute, 450);
    expect(next.plannedDurationMinutes, 25);
    await repo.flexible.move(next, NextOccurrence(DateTime(2027, 5, 12)));
    expect(
      (await entries()).singleWhere((e) => e.status == 'pending').scheduledDate,
      DateTime(2027, 5, 12),
    );
    expect(
      await repo.undoLatestTaskCorrection(id, expectedOperationId: op),
      isTrue,
    );
    expect((await entries()).single.status, 'pending');
  });
  test(
    'Rückgängig erhält einen als Voraussetzung verknüpften Folgetermin',
    () async {
      await repo.setTaskCompleted(
        taskId: id,
        scheduledDate: start,
        isCompleted: true,
        next: NextOccurrence(DateTime(2027, 5, 4)),
      );
      final next = (await entries()).singleWhere((e) => e.status == 'pending');
      await repo.createTask(
        name: 'Ölstand prüfen',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: null,
        taskType: 'task',
        recurrence: HabitRecurrence.none,
      );
      final check = (await entries()).singleWhere((e) => e.taskId != id);
      await repo.work.link(check.id, {next.id});
      Future<void> undo() => repo.setTaskCompleted(
        taskId: id,
        scheduledDate: start,
        isCompleted: false,
      );
      await expectLater(undo(), throwsA(isA<StateError>()));
      expect((await entries()).any((e) => e.id == next.id), isTrue);
      await repo.work.link(check.id, {});
      await undo();
      expect((await entries()).any((e) => e.id == next.id), isFalse);
    },
  );
  test('next chosen again, no duplicate, edited successor protected', () async {
    final day = DateTime(2027, 5, 4);
    Future<void> answer() => repo.setTaskCompleted(
      taskId: id,
      scheduledDate: start,
      isCompleted: true,
      next: NextOccurrence(day),
    );
    await answer();
    await expectLater(answer(), throwsA(anything));
    clock = day;
    await repo.setTaskCompleted(
      taskId: id,
      scheduledDate: day,
      isCompleted: true,
      next: const NextOccurrence.end(),
    );
    await expectLater(
      repo.setTaskCompleted(
        taskId: id,
        scheduledDate: start,
        isCompleted: false,
      ),
      throwsA(anything),
    );
    clock = DateTime(2027, 6, 1);
    await repo.ensureTaskInstancesUpToDate();
    expect((await entries()).map((e) => e.status), ['success', 'success']);
  });
}
