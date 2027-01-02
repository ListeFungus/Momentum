import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/missed_policy.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';
import 'package:momentum/features/aufgaben/presentation/aufgaben_screen.dart';
import 'package:momentum/features/aufgaben/presentation/completed_one_time_tasks_screen.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_card.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/value_draft_scope.dart';
import 'package:momentum/features/calendar/data/calendar_projection.dart';
import 'package:momentum/features/calendar/presentation/calendar_screen.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';

void main() {
  final today = DateTime(2026, 12, 14);
  final yesterday = DateUtils.addDaysToDate(today, -1);
  late AppDatabase db;
  late AufgabenRepository repo;
  late ValueDraftStore drafts;
  void openDatabase() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = AufgabenRepository(db, now: () => today);
    drafts = ValueDraftStore();
  }

  Future<TaskEntry> entry(DateTime day) =>
      (db.select(db.taskEntries)
        ..where((e) => e.scheduledDate.equals(day))).getSingle();

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> openYesterday(WidgetTester t, {bool habits = true}) async {
    await t.pumpWidget(
      MaterialApp(
        home: ValueDraftScope(
          store: drafts,
          child: Scaffold(
            body: AufgabenScreen(
              aufgabenRepository: repo,
              projectRepository: ProjectRepository(db),
            ),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    if (habits) await tap(t, find.text('Habits').first);
    await tap(t, find.byTooltip('Vorheriger Tag'));
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 1));
    drafts.dispose();
    final closing = db.close();
    await t.pump(const Duration(seconds: 1));
    await closing;
  }

  testWidgets('#55 Kein Eintrag gestern und Ja vorgestern neu beantworten', (
    t,
  ) async {
    openDatabase();
    final earlier = DateUtils.addDaysToDate(today, -2);
    await repo.createTask(
      name: 'Lesen',
      beschreibung: '',
      erfassungsmodus: 'three_state',
      projectId: null,
      startDate: earlier,
      missedPolicy: MissedPolicy.direct,
      missedConsequence: MissedConsequence.keepNeutral,
    );
    await repo.ensureTaskInstancesUpToDate(date: today);
    final task = await db.select(db.aufgaben).getSingle();
    await repo.setBooleanHabitValue(
      task: task,
      scheduledDate: earlier,
      value: true,
    );
    await repo.setBooleanHabitValue(
      task: task,
      scheduledDate: today,
      value: false,
    );
    final todayBefore = await entry(today);
    expect((await entry(yesterday)).status, TaskEntryStatus.noEntry);
    await openYesterday(t);
    expect(find.text('Lesen'), findsOneWidget);
    expect(find.text('ZUM NACHTRAGEN · 1'), findsOneWidget);
    expect(find.text('13.12.'), findsOneWidget);
    await tap(t, find.byTooltip('Ja'));
    expect(
      find.text('Für welchen Tag soll die Antwort gespeichert werden?'),
      findsOneWidget,
    );
    await tap(t, find.text('Speichern'));
    expect((await entry(yesterday)).checkboxValue, isTrue);
    expect(find.text('ZUM NACHTRAGEN · 1'), findsNothing);
    await tap(t, find.byTooltip('Vorheriger Tag'));
    await tap(t, find.byTooltip('Nein'));
    expect(
      find.text('Für welchen Tag soll die Antwort gespeichert werden?'),
      findsOneWidget,
    );
    await tap(t, find.text('Speichern'));
    expect((await entry(earlier)).checkboxValue, isFalse);
    await tap(t, find.byTooltip('Nächster Tag'));
    expect(t.widget<TaskCard>(find.byType(TaskCard)).task.booleanValue, isTrue);
    expect((await entry(yesterday)).checkboxValue, isTrue);
    await tap(t, find.byTooltip('Vorheriger Tag'));
    expect(
      t.widget<TaskCard>(find.byType(TaskCard)).task.booleanValue,
      isFalse,
    );
    expect((await entry(earlier)).checkboxValue, isFalse);
    final before = await entry(earlier);
    await tap(t, find.byTooltip('Nein'));
    expect(find.text('Lesen · Wieder öffnen'), findsOneWidget);
    await tap(t, find.text('Abbrechen'));
    expect(await entry(earlier), before);
    expect(await entry(today), todayBefore);
    await close(t);
  });

  testWidgets('#55 Manuelles Kein Eintrag einer Aufgabe bleibt änderbar', (
    t,
  ) async {
    openDatabase();
    await repo.createTask(
      name: 'Post',
      beschreibung: '',
      erfassungsmodus: 'three_state',
      taskType: 'task',
      projectId: null,
      startDate: yesterday,
      recurrence: 'daily',
    );
    await repo.ensureTaskInstancesUpToDate(date: today);
    final task = await db.select(db.aufgaben).getSingle();
    await repo.setTaskEntryNoEntry(
      task: task,
      scheduledDate: yesterday,
      reason: 'Unterwegs',
    );
    final todayBefore = await entry(today);
    expect((await entry(yesterday)).status, TaskEntryStatus.noEntry);
    await openYesterday(t, habits: false);
    expect(find.text('ZUM NACHTRAGEN · 1'), findsOneWidget);
    await tap(t, find.text('Post'));
    expect(find.textContaining('Kein Eintrag'), findsWidgets);
    await tap(t, find.byTooltip('Nein'));
    expect((await entry(yesterday)).status, TaskEntryStatus.noEntry);
    expect(
      find.text('Für welchen Tag soll die Antwort gespeichert werden?'),
      findsOneWidget,
    );
    await tap(t, find.text('Speichern'));
    expect((await entry(yesterday)).checkboxValue, isFalse);
    expect(await entry(today), todayBefore);
    await close(t);
  });

  testWidgets('#55 Tag wechseln, abbrechen und nur den gewählten Tag ändern', (
    t,
  ) async {
    openDatabase();
    final earlier = DateUtils.addDaysToDate(today, -2);
    await repo.createTask(
      name: 'Lesen',
      beschreibung: '',
      erfassungsmodus: 'three_state',
      projectId: null,
      startDate: earlier,
    );
    await repo.ensureTaskInstancesUpToDate(date: today);
    final task = await db.select(db.aufgaben).getSingle();
    await repo.setBooleanHabitValue(
      task: task,
      scheduledDate: earlier,
      value: true,
    );
    final original = await entry(yesterday);
    final old = await entry(earlier);
    final now = await entry(today);
    await openYesterday(t);
    await tap(t, find.byTooltip('Nein'));
    expect(find.text('Gestern'), findsOneWidget);
    expect(
      t
          .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.chevron_right).last,
          )
          .onPressed,
      isNull,
    );
    await tap(t, find.byTooltip('Vorheriger Antworttag'));
    expect(find.text('Bisher · Ja'), findsOneWidget);
    await tap(t, find.byTooltip('Vorheriger Antworttag'));
    expect(find.textContaining('keine passende Eingabe'), findsOneWidget);
    expect(
      t
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Speichern'))
          .onPressed,
      isNull,
    );
    await tap(t, find.text('Abbrechen'));
    expect(await entry(earlier), old);
    await tap(t, find.byTooltip('Nein'));
    await tap(t, find.byTooltip('Antworttag ändern'));
    expect(find.byType(DatePickerDialog), findsOneWidget);
    await tap(t, find.text('${earlier.day}').last);
    await tap(t, find.text('OK'));
    expect(find.text('Vorgestern'), findsOneWidget);
    await tap(t, find.text('Speichern'));
    final changed = await entry(earlier);
    expect(changed.id, old.id);
    expect(changed.checkboxValue, isFalse);
    expect(await entry(yesterday), original);
    expect(await entry(today), now);
    expect(await db.select(db.taskEntries).get(), hasLength(3));
    await tap(t, find.text('Rückgängig'));
    expect((await entry(earlier)).checkboxValue, isTrue);
    expect(await entry(yesterday), original);
    await close(t);
  });

  testWidgets('#55 Abweichender Messwert aktualisiert nur den Zieltag', (
    t,
  ) async {
    openDatabase();
    final earlier = DateUtils.addDaysToDate(today, -2);
    await repo.createTask(
      name: 'Wasser',
      beschreibung: '',
      erfassungsmodus: 'value',
      projectId: null,
      startDate: earlier,
      valueType: 'number',
      valueCommitment: 'required',
    );
    await repo.ensureTaskInstancesUpToDate(date: today);
    final task = await db.select(db.aufgaben).getSingle();
    await repo.setTaskEntryValue(
      task: task,
      scheduledDate: earlier,
      valueType: 'number',
      numberValue: 1,
      performedOn: yesterday,
    );
    final original = await entry(yesterday);
    final now = await entry(today);
    await openYesterday(t);
    await t.enterText(find.byType(TextField), '0');
    await tap(t, find.byTooltip('Wert speichern'));
    await tap(t, find.byTooltip('Vorheriger Antworttag'));
    expect(find.textContaining('Bisher · 1'), findsOneWidget);
    await tap(t, find.text('Abbrechen'));
    expect(t.widget<TextField>(find.byType(TextField)).controller!.text, '0');
    expect(drafts.drafts, hasLength(1));
    await tap(t, find.byTooltip('Wert speichern'));
    await tap(t, find.byTooltip('Vorheriger Antworttag'));
    await tap(t, find.text('Speichern'));
    expect(
      t.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
    expect(drafts.drafts, isEmpty);
    expect((await entry(earlier)).numberValue, 0);
    expect((await entry(earlier)).performedOn, yesterday);
    expect(await entry(yesterday), original);
    expect(await entry(today), now);
    await close(t);
  });

  for (final policy in [MissedPolicy.none, MissedPolicy.direct]) {
    testWidgets('#55 Ja für gestern trotz Tageswechsel ($policy)', (t) async {
      openDatabase();
      await repo.createTask(
        name: 'Lesen',
        beschreibung: '',
        erfassungsmodus: 'three_state',
        projectId: null,
        startDate: yesterday,
        missedPolicy: policy,
      );
      await repo.ensureTaskInstancesUpToDate(date: today);
      final task = await db.select(db.aufgaben).getSingle();
      await repo.setBooleanHabitValue(
        task: task,
        scheduledDate: today,
        value: false,
      );
      final todayBefore = await entry(today);
      final previous = await entry(yesterday);
      expect(
        previous.status,
        policy == MissedPolicy.none
            ? TaskEntryStatus.pending
            : TaskEntryStatus.failure,
      );
      await openYesterday(t);
      expect(find.text('Lesen'), findsOneWidget);
      await tap(t, find.byTooltip('Ja'));
      await tap(t, find.text('Speichern'));
      final answer = await entry(yesterday);
      expect(answer.id, previous.id);
      expect(answer.status, TaskEntryStatus.success);
      expect(answer.performedOn, yesterday);
      expect(answer.resolutionOrigin, TaskEntryResolutionOrigin.manual);
      expect((await entry(today)).toJson(), todayBefore.toJson());
      await tap(t, find.text('Rückgängig'));
      final restored = await entry(yesterday);
      expect(restored.status, previous.status);
      expect(restored.resolutionOrigin, previous.resolutionOrigin);
      expect(restored.appliedMissedPolicy, previous.appliedMissedPolicy);
      expect((await entry(today)).toJson(), todayBefore.toJson());
      await tap(t, find.byTooltip('Nein'));
      await tap(t, find.text('Speichern'));
      expect((await entry(yesterday)).checkboxValue, isFalse);
      await tap(t, find.byTooltip('Ja'));
      await tap(t, find.text('Speichern'));
      expect((await entry(yesterday)).checkboxValue, isTrue);
      expect((await entry(today)).toJson(), todayBefore.toJson());
      await close(t);
    });
  }
  testWidgets('#55 Wert für gestern nachtragen und 0 korrigieren', (t) async {
    openDatabase();
    await repo.createTask(
      name: 'Wasser',
      beschreibung: '',
      erfassungsmodus: 'value',
      projectId: null,
      startDate: yesterday,
      valueType: 'number',
      valueCommitment: 'required',
      missedPolicy: MissedPolicy.direct,
      missedConsequence: MissedConsequence.keepNeutral,
    );
    await repo.ensureTaskInstancesUpToDate(date: today);
    final task = await db.select(db.aufgaben).getSingle();
    await repo.setTaskEntryValue(
      task: task,
      scheduledDate: today,
      valueType: 'number',
      numberValue: 5,
    );
    final todayBefore = await entry(today);
    final previous = await entry(yesterday);
    expect(previous.status, TaskEntryStatus.noEntry);
    await openYesterday(t);
    await t.enterText(find.byType(TextField), '0');
    await tap(t, find.byTooltip('Wert speichern'));
    await tap(t, find.text('Speichern'));
    final zero = await entry(yesterday);
    expect(zero.numberValue, 0);
    expect(zero.performedOn, yesterday);
    await t.enterText(find.byType(TextField), '2,5');
    await tap(t, find.byTooltip('Wert ändern'));
    await tap(t, find.text('Speichern'));
    final answer = await entry(yesterday);
    expect(answer.id, previous.id);
    expect(answer.numberValue, 2.5);
    expect(answer.performedOn, yesterday);
    expect(answer.resolutionOrigin, TaskEntryResolutionOrigin.manual);
    expect((await entry(today)).toJson(), todayBefore.toJson());
    await close(t);
  });

  testWidgets('#55 Checkbox nach Frist direkt auf nicht erledigt setzen', (
    t,
  ) async {
    openDatabase();
    await repo.createTask(
      name: 'Paket',
      beschreibung: '',
      projectId: null,
      taskType: 'task',
      recurrence: 'none',
      startDate: yesterday,
      dueDate: yesterday,
      erfassungsmodus: 'checkbox',
      missedPolicy: MissedPolicy.direct,
    );
    await repo.ensureTaskInstancesUpToDate(date: today);
    await openYesterday(t, habits: false);
    await tap(t, find.byType(Checkbox));
    await tap(t, find.text('Speichern'));
    final success = await entry(yesterday);
    expect(success.status, TaskEntryStatus.success);
    await tap(t, find.byType(Checkbox));
    await tap(t, find.text('Wieder öffnen'));
    expect(find.text('Paket · Wieder öffnen'), findsOneWidget);
    expect(await entry(yesterday), success);
    await tap(t, find.text('Speichern'));
    expect(
      find.textContaining('Die Frist dieses Eintrags ist bereits abgelaufen.'),
      findsOneWidget,
    );
    expect(await entry(yesterday), success);
    await tap(t, find.byType(Checkbox));
    await tap(t, find.text('Nicht erledigt'));
    await tap(t, find.text('Speichern'));
    final failure = await entry(yesterday);
    expect(failure.status, TaskEntryStatus.failure);
    expect(failure.resolutionOrigin, TaskEntryResolutionOrigin.manual);
    expect(failure.performedOn, isNull);
    await close(t);
  });

  testWidgets('#55 Kalender erlaubt die Korrektur von Nein zu Ja', (t) async {
    openDatabase();
    await repo.createTask(
      name: 'Post',
      beschreibung: '',
      projectId: null,
      taskType: 'task',
      recurrence: 'none',
      startDate: yesterday,
      dueDate: yesterday,
      erfassungsmodus: 'three_state',
      missedPolicy: MissedPolicy.direct,
    );
    final task = await db.select(db.aufgaben).getSingle();
    await repo.setBooleanHabitValue(
      task: task,
      scheduledDate: yesterday,
      value: false,
    );
    await repo.calendarRepository.saveSettings(
      const CalendarFilter(),
      'agenda',
    );
    await t.pumpWidget(
      MaterialApp(
        home: CalendarScreen(tasks: repo, projects: ProjectRepository(db)),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Vorheriger Zeitraum'));
    await tap(t, find.text('Post'));
    await tap(t, find.text('Ja'));
    await tap(t, find.text('Speichern'));
    expect((await entry(yesterday)).status, TaskEntryStatus.success);
    expect(await db.select(db.taskEntries).get(), hasLength(1));
    await close(t);
  });

  testWidgets('#55 Kalender speichert nur den geänderten Antworttag', (
    t,
  ) async {
    openDatabase();
    final earlier = DateUtils.addDaysToDate(today, -2);
    await repo.createTask(
      name: 'Papierkorb leeren',
      beschreibung: '',
      projectId: null,
      taskType: 'task',
      recurrence: 'daily',
      startDate: earlier,
      erfassungsmodus: 'three_state',
      missedPolicy: MissedPolicy.direct,
    );
    await repo.ensureTaskInstancesUpToDate(date: today);
    final before = await entry(yesterday);
    final current = await entry(today);
    await repo.calendarRepository.saveSettings(
      const CalendarFilter(),
      'agenda',
    );
    await t.pumpWidget(
      MaterialApp(
        home: CalendarScreen(tasks: repo, projects: ProjectRepository(db)),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.byTooltip('Vorheriger Zeitraum'));
    // Sunday is the last of the two occurrences in the previous week.
    await tap(t, find.text('Papierkorb leeren').last);
    await tap(t, find.text('Ja'));
    expect(find.text('Gestern'), findsOneWidget);
    await tap(t, find.byTooltip('Vorheriger Antworttag'));
    expect(find.text('Vorgestern'), findsOneWidget);
    await tap(t, find.text('Speichern'));
    final changed = await entry(earlier);
    expect(changed.checkboxValue, isTrue);
    expect(changed.performedOn, earlier);
    expect(await entry(yesterday), before);
    expect(await entry(today), current);
    await close(t);
  });

  testWidgets('#55 Aufgabe auch unter Abgeschlossene Aufgaben korrigieren', (
    t,
  ) async {
    openDatabase();
    await repo.createTask(
      name: 'Post',
      beschreibung: '',
      projectId: null,
      taskType: 'task',
      recurrence: 'none',
      startDate: yesterday,
      dueDate: yesterday,
      erfassungsmodus: 'checkbox',
      missedPolicy: MissedPolicy.direct,
    );
    await repo.ensureTaskInstancesUpToDate(date: today);
    await t.pumpWidget(
      MaterialApp(
        home: CompletedOneTimeTasksScreen(
          repository: repo,
          projectRepository: ProjectRepository(db),
        ),
      ),
    );
    await t.pumpAndSettle();
    await tap(t, find.byType(Checkbox));
    await tap(t, find.text('Speichern'));
    expect((await entry(yesterday)).status, TaskEntryStatus.success);
    expect((await entry(yesterday)).performedOn, yesterday);
    await close(t);
  });
}
