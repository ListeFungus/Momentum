import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_work.dart';

void main() {
  late AppDatabase db;
  late AufgabenRepository repo;
  late TaskWorkService work;
  late DateTime now;
  const steps = [WorkStep('1', 'Boden'), WorkStep('2', 'Bad')];

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    now = DateTime(2027, 5, 7, 9);
    repo = AufgabenRepository(db, now: () => now);
    work = repo.work;
  });
  tearDown(() => db.close());

  Future<TaskEntry> create(
    String name, {
    String recurrence = 'none',
    String missed = 'direct',
    TaskWorkDraft? draft,
  }) async {
    late TaskEntry entry;
    await repo.createTask(
      name: name,
      beschreibung: '',
      erfassungsmodus: 'checkbox',
      projectId: null,
      taskType: 'task',
      recurrence: recurrence,
      missedPolicy: missed,
      plannedDurationMinutes: 45,
      onInitialEntry: (_, e) => entry = e,
      workDraft: draft,
    );
    return entry;
  }

  Future<void> complete(TaskEntry entry, [bool done = true]) =>
      repo.setTaskCompleted(
        taskId: entry.taskId,
        scheduledDate: entry.scheduledDate,
        isCompleted: done,
        performedOn: now,
      );

  Future<TaskEntry> load(TaskEntry entry) =>
      (db.select(db.taskEntries)
        ..where((t) => t.id.equals(entry.id))).getSingle();

  Future<void> switchCapture(TaskEntry entry) async {
    final old = await repo.currentTask(entry.taskId);
    await repo.updateTask(
      taskId: old.id,
      name: old.name,
      description: '',
      taskType: 'task',
      projectId: null,
      captureMode: 'three_state',
      startDate: old.startDate,
      dueDate: old.dueDate,
      questionText: 'Fertig?',
      successValue: true,
      recurrence: old.recurrence,
      activeWeekdays: {},
    );
  }

  test(
    'Erfassungswechsel bewahrt laufende und erledigte Checklisten',
    () async {
      final task = await create(
        'Putzen',
        recurrence: 'daily',
        draft: const TaskWorkDraft(steps: steps, trackTime: true),
      );
      await work.setStep(task.id, '1', done: true, note: 'Eimer');
      await switchCapture(task);
      expect((await work.read(task.id)).checked, {'1'});
      expect((await work.read(task.id)).steps, hasLength(2));
      await complete(task);
      now = DateTime(2027, 5, 8, 7);
      await repo.ensureTaskInstancesUpToDate();
      final next = (await db.select(db.taskEntries).get()).singleWhere(
        (e) => e.id != task.id,
      );
      final future = await work.read(next.id);
      expect(future.steps, isEmpty);
      expect(future.trackTime, isTrue);
      expect((await work.read(task.id)).notes['1'], 'Eimer');
    },
  );

  test(
    'Einmalige laufende Checkliste darf ergänzt, aber nicht überschrieben werden',
    () async {
      final task = await create(
        'Abgabe',
        draft: const TaskWorkDraft(steps: steps),
      );
      await work.setStep(task.id, '1', done: true);
      await expectLater(switchCapture(task), throwsA(isA<StateError>()));
      final old = await repo.currentTask(task.taskId);
      expect(old.erfassungsmodus, 'checkbox');
      await work.configure(
        old,
        const TaskWorkDraft(steps: [...steps, WorkStep('3', 'Fenster')]),
      );
      final after = await work.read(task.id);
      expect(after.steps, hasLength(3));
      expect(after.checked, {'1'});
    },
  );

  test(
    'Verknüpfung am ersten richtigen Wochentag statt am Anlagetag',
    () async {
      final source = await create('Material kaufen');
      late TaskEntry entry;
      await repo.createTask(
        name: 'Streichen',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        taskType: 'task',
        projectId: null,
        recurrence: 'weekly_fixed_days',
        activeWeekdays: {1},
        onInitialEntry: (_, e) => entry = e,
        workDraft: TaskWorkDraft(requires: {source.id}),
      );
      expect(entry.scheduledDate, DateTime(2027, 5, 10));
      expect((await work.watch(entry.id).first).blocked, isTrue);
    },
  );

  test('Timer wechseln pausiert, Fortsetzen zählt die Pause nicht', () async {
    final a = await create('A', draft: const TaskWorkDraft(trackTime: true));
    final b = await create('B', draft: const TaskWorkDraft(trackTime: true));
    await work.start(a.id);
    now = now.add(const Duration(minutes: 10));
    await work.start(b.id, pauseRunningId: a.id);
    now = now.add(const Duration(minutes: 8));
    await work.start(a.id, pauseRunningId: b.id);
    now = now.add(const Duration(minutes: 4));
    await work.stop(a.id);
    expect((await work.read(a.id)).total(now).inMinutes, 14);
    expect((await work.read(b.id)).total(now).inMinutes, 8);
  });

  test(
    'Schritte, Notizen und Rücknahme gehören zum jeweiligen Termin',
    () async {
      final entry = await create(
        'Bad',
        recurrence: 'daily',
        draft: const TaskWorkDraft(steps: steps),
      );
      await work.setStep(entry.id, '1', done: true, note: 'Fugen');
      expect((await load(entry)).status, 'pending');
      expect((await work.read(entry.id)).checked, {'1'});
      await complete(entry);
      expect((await work.read(entry.id)).checked, {'1', '2'});
      await complete(entry, false);
      expect((await work.read(entry.id)).checked, {'1'});
      expect((await work.read(entry.id)).notes['1'], 'Fugen');
      await complete(entry);
      now = DateTime(2027, 5, 8, 7);
      await repo.ensureTaskInstancesUpToDate();
      final next = (await db.select(db.taskEntries).get()).singleWhere(
        (e) => e.id != entry.id,
      );
      expect((await work.read(next.id)).checked, isEmpty);
      expect((await work.read(next.id)).notes, isEmpty);
      expect((await work.read(next.id)).steps, hasLength(2));
    },
  );

  test(
    'Abhängigkeit bleibt überfällig und verhindert Abschluss bis zur Freigabe',
    () async {
      final prerequisite = await create('Lieferung', missed: 'none');
      final task = await create(
        'Regal',
        draft: TaskWorkDraft(requires: {prerequisite.id}),
      );
      expect((await work.read(task.id)).missing.values, ['Lieferung']);
      await expectLater(complete(task), throwsA(isA<StateError>()));
      await expectLater(
        work.link(prerequisite.id, {task.id}),
        throwsA(isA<StateError>()),
      );
      now = DateTime(2027, 5, 8, 9);
      await repo.ensureTaskInstancesUpToDate();
      expect((await load(task)).status, 'pending');
      final visible = await repo.watchTasksForDate(now, taskType: 'task').first;
      expect(visible.any((item) => item.entry?.id == task.id), isTrue);
      await complete(prerequisite);
      await repo.ensureTaskInstancesUpToDate();
      expect((await load(task)).status, 'pending');
      expect((await work.read(task.id)).missing, isEmpty);
      await complete(task);
      expect((await load(task)).scheduledDate, DateTime(2027, 5, 7));
      expect((await load(task)).performedOn, DateTime(2027, 5, 8));
      await complete(prerequisite, false);
      expect((await load(task)).status, 'success');
    },
  );

  test('Mehrere Voraussetzungen und indirekter Zyklus', () async {
    final a = await create('A');
    final b = await create('B');
    final c = await create('C');
    await work.link(b.id, {a.id});
    await work.link(c.id, {a.id, b.id});
    expect(await work.hasLinks(a.id), isTrue);
    expect(await work.hasLinks(c.id), isTrue);
    await expectLater(work.link(a.id, {c.id}), throwsA(isA<StateError>()));
    await complete(a);
    expect((await work.read(c.id)).missing.keys, [b.id]);
    await work.link(c.id, {});
    expect(await work.hasLinks(c.id), isFalse);
    expect((await work.read(c.id)).missing, isEmpty);
    await complete(c);
  });

  test(
    'Fremde Antwort hebt Sperre auf, Freigabetag bleibt ohne Folge',
    () async {
      final source = await create('A', missed: 'none');
      final target = await create(
        'B',
        draft: TaskWorkDraft(requires: {source.id}),
      );
      now = DateTime(2027, 5, 10, 9);
      await repo.ensureTaskInstancesUpToDate();
      await db
          .update(db.taskEntries)
          .replace(source.copyWith(status: 'success'));
      await work.refreshLinks();
      expect(await work.isBlocked(target.id), isFalse);
      expect(
        (await db.select(db.featureRecords).get()).where(
          (e) => e.kind == 'taskBlocked',
        ),
        isEmpty,
      );
      await repo.ensureTaskInstancesUpToDate();
      expect((await load(target)).status, 'pending');
      now = DateTime(2027, 5, 11, 9);
      await repo.ensureTaskInstancesUpToDate();
      expect((await load(target)).status, isNot('pending'));
    },
  );

  test(
    'Papierkorb pausiert den Timer, endgültiges Löschen entfernt Sitzungen und Notizen',
    () async {
      final task = await create(
        'A',
        draft: const TaskWorkDraft(steps: steps, trackTime: true),
      );
      await work.setStep(task.id, '1', note: 'Privat');
      await work.start(task.id);
      now = now.add(const Duration(minutes: 7));
      await repo.moveTaskToTrash(await repo.previewTaskDeletion(task.taskId));
      now = now.add(const Duration(minutes: 19));
      await repo.restoreTask(task.taskId);
      expect((await work.read(task.id)).total(now).inMinutes, 7);
      expect(await work.running(), isNull);
      await repo.moveTaskToTrash(await repo.previewTaskDeletion(task.taskId));
      await repo.permanentlyDeleteTask(task.taskId);
      expect(
        (await db.select(db.featureRecords).get()).where(
          (e) => e.entityId == task.id || e.entityId == task.taskId,
        ),
        isEmpty,
      );
    },
  );

  test('Fristpause wirkt pro Termin und erhält die Pufferzeit', () async {
    final entry = await create('Rückruf', missed: 'buffer');
    final status = await work.createStatus(
      'Warte auf Antwort',
      0xff116644,
      true,
    );
    await work.assign(entry.id, status);
    now = DateTime(2027, 5, 11, 11);
    await repo.ensureTaskInstancesUpToDate();
    expect((await load(entry)).status, 'pending');
    await work.assign(entry.id, null);
    now = DateTime(2027, 5, 12, 16);
    await repo.ensureTaskInstancesUpToDate();
    expect((await load(entry)).status, 'pending');
    now = DateTime(2027, 5, 13, 16);
    await repo.ensureTaskInstancesUpToDate();
    expect((await load(entry)).status, 'failure');
  });

  test(
    'Zeit bleibt über Neustart und Korrekturen unabhängig vom Abschluss',
    () async {
      final task = await create(
        'Bad',
        draft: const TaskWorkDraft(trackTime: true),
      );
      final other = await create(
        'Wäsche',
        draft: const TaskWorkDraft(trackTime: true),
      );
      await work.start(task.id);
      await expectLater(work.start(other.id), throwsA(isA<StateError>()));
      now = now.add(const Duration(minutes: 20));
      final resumed = TaskWorkService(db, now: () => now);
      await resumed.stop(task.id);
      await resumed.addMinutes(task.id, 12);
      final state = await work.read(task.id);
      expect(state.total(now).inMinutes, 32);
      await work.editMinutes(task.id, state.sessions.last.id, 10);
      expect((await work.read(task.id)).total(now).inMinutes, 30);
      await work.removeSession(task.id, state.sessions.last.id);
      expect((await work.read(task.id)).total(now).inMinutes, 20);
      expect((await load(task)).status, 'pending');
      expect((await load(task)).plannedDurationMinutes, 45);
    },
  );
}
