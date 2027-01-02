import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_definition_resolver.dart';

void main() {
  final d = DateTime(2027, 1, 7);
  late AppDatabase db;
  late AufgabenRepository repo;
  late String id;
  late DateTime clock;
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    clock = d;
    repo = AufgabenRepository(db, now: () => clock);
    await repo.createTask(
      name: 'Buch',
      beschreibung: '',
      erfassungsmodus: 'checkbox',
      projectId: null,
      taskType: 'task',
    );
    id = (await db.select(db.aufgaben).getSingle()).id;
  });
  tearDown(() => db.close());
  Future<void> change() => repo.updateTask(
    taskId: id,
    name: 'Seiten',
    description: 'neu',
    taskType: 'task',
    captureMode: 'three_state',
    projectId: null,
    startDate: d,
    dueDate: null,
    questionText: 'Gelesen?',
    successValue: true,
    activeWeekdays: {1, 2, 3, 4, 5, 6, 7},
    recurrence: 'daily',
  );
  Future<Aufgabe> resolved(TaskEntry e) async =>
      TaskDefinitionResolver(db).taskForEntry(await repo.currentTask(id), e);
  test('Ersten Termin unberührt verschieben, kein doppelter Start', () async {
    Future<void> start(DateTime day) => repo.updateTask(
      taskId: id,
      name: 'Buch',
      description: '',
      taskType: 'task',
      captureMode: 'checkbox',
      projectId: null,
      startDate: day,
      dueDate: null,
      questionText: '',
      successValue: true,
      activeWeekdays: {1, 2, 3, 4, 5, 6, 7},
      recurrence: 'daily',
    );
    await start(DateTime(2027, 1, 11));
    await repo.ensureTaskInstancesUpToDate();
    expect(
      (await db.select(db.taskEntries).getSingle()).scheduledDate,
      DateTime(2027, 1, 11),
    );
    await start(d);
    await repo.ensureTaskInstancesUpToDate();
    expect((await db.select(db.taskEntries).getSingle()).scheduledDate, d);
    await repo.setTaskCompleted(
      taskId: id,
      scheduledDate: d,
      isCompleted: true,
    );
    await expectLater(start(DateTime(2027, 1, 10)), throwsStateError);
    expect((await db.select(db.taskEntries).getSingle()).status, 'success');
  });
  test('editing changes an untouched occurrence right away', () async {
    await change();
    expect(
      (await resolved(
        await db.select(db.taskEntries).getSingle(),
      )).erfassungsmodus,
      'three_state',
    );
  });
  test('keeps done today and past answers, then uses new version', () async {
    await repo.setTaskCompleted(
      taskId: id,
      scheduledDate: d,
      isCompleted: true,
    );
    await change();
    final old = await db.select(db.taskEntries).getSingle();
    expect((await resolved(old)).name, 'Buch');
    clock = DateTime(2027, 1, 8);
    await repo.ensureTaskInstancesUpToDate();
    final entries = await db.select(db.taskEntries).get();
    expect(entries.length, 2);
    expect(
      (await resolved(entries.firstWhere((e) => e.id != old.id))).name,
      'Seiten',
    );
    expect((await resolved(old)).erfassungsmodus, 'checkbox');
  });
}
