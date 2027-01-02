import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';
import 'package:momentum/features/aufgaben/data/missed_policy.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';
import 'package:momentum/features/aufgaben/data/task_goal.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';
import 'package:momentum/features/aufgaben/presentation/aufgabe_hinzufuegen_screen.dart';
import 'package:momentum/features/aufgaben/presentation/aufgaben_screen.dart';
import 'package:momentum/features/aufgaben/presentation/task_creation_mode.dart';
import 'package:momentum/features/aufgaben/presentation/task_edit_screen.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'package:momentum/features/projekte/presentation/project_detail_screen.dart';

void main() {
  Future<void> tapLabel(WidgetTester tester, String label) async {
    final target = find.text(label).last;
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets('Vorarbeiten einschalten und beim Bearbeiten wieder abwählen', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await _openCreate(tester, db);
    Future<void> tap(String label) => tapLabel(tester, label);
    await tester.enterText(
      find.byKey(const ValueKey('create-task-name')),
      'Berichte',
    );
    await tap('Zeit & Wiederholung');
    expect(find.text('Vorarbeiten erlauben'), findsNothing);
    await tap('Kein / Einmalig');
    await tap('Täglich');
    final toggle = find.widgetWithText(SwitchListTile, 'Vorarbeiten erlauben');
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    await tap('Vorarbeiten erlauben');
    await tester.tap(find.byKey(const ValueKey('create-task-save')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    final task = await db.select(db.aufgaben).getSingle();
    expect(task.allowEarlyCompletion, isTrue);
    await tester.pumpWidget(
      MaterialApp(
        home: TaskEditScreen(
          task: task,
          repository: AufgabenRepository(db),
          projectRepository: ProjectRepository(db),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    await tap('Vorarbeiten erlauben');
    await tap('Änderungen speichern');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(
      (await db.select(db.aufgaben).getSingle()).allowEarlyCompletion,
      isFalse,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('Priorität erledigt das nächste feste Vorkommen, nicht heute', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final repo = AufgabenRepository(db);
    final today = repo.today;
    final target = DateTime(today.year, today.month, today.day + 5);
    for (final enabled in [true, false]) {
      await tester.runAsync(
        () => repo.createTask(
          name: enabled ? 'Berichte' : 'Gesperrt',
          beschreibung: '',
          projectId: null,
          taskType: TaskTypes.task,
          erfassungsmodus: TaskCaptureMode.checkbox,
          recurrence: HabitRecurrence.weeklyFixedDays,
          activeWeekdays: {target.weekday},
          allowEarlyCompletion: enabled,
        ),
      );
    }
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: AufgabenScreen(
            aufgabenRepository: repo,
            projectRepository: ProjectRepository(db),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Priorität'));
    await tester.pumpAndSettle();
    expect(find.text('Vorarbeiten'), findsOneWidget);
    expect(find.text('Berichte'), findsOneWidget);
    expect(find.text('Gesperrt'), findsNothing);
    expect(find.text('In 5 Tagen'), findsOneWidget);
    expect(
      await tester.runAsync(() => db.select(db.taskEntries).get()),
      isEmpty,
    );
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    expect(find.text('Berichte'), findsNothing);
    final entry =
        (await tester.runAsync(() => db.select(db.taskEntries).getSingle()))!;
    expect(entry.scheduledDate, target);
    expect(entry.performedOn, today);
    expect(entry.status, 'success');
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.runAsync(db.close);
  });

  testWidgets('Wöchentlich startet leer und behält Mo und Do beim Bearbeiten', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await _openCreate(tester, db);
    Future<void> tap(String label) => tapLabel(tester, label);
    Iterable<String?> selection() => tester
        .widgetList<FilterChip>(find.byType(FilterChip))
        .where((chip) => chip.selected)
        .map((chip) => (chip.label as Text).data);

    await tester.enterText(
      find.byKey(const ValueKey('create-task-name')),
      'Training',
    );
    await tap('Zeit & Wiederholung');
    await tap('Kein / Einmalig');
    await tap('Wöchentlich');
    expect(find.byType(FilterChip), findsNWidgets(7));
    expect(selection(), isEmpty);
    await tester.tap(find.byKey(const ValueKey('create-task-save')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('mindestens einen gültigen Wochentag'),
      findsOneWidget,
    );
    expect(selection(), isEmpty);
    await tap('Mo');
    await tap('Do');
    await tap('Wöchentlich');
    await tap('Täglich');
    await tap('Täglich');
    await tap('Wöchentlich');
    expect(selection(), ['Mo', 'Do']);
    await tester.tap(find.byKey(const ValueKey('create-task-save')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    final task = await db.select(db.aufgaben).getSingle();
    expect(task.activeWeekdays, '1,4');

    await tester.pumpWidget(
      MaterialApp(
        home: TaskEditScreen(
          task: task,
          repository: AufgabenRepository(db),
          projectRepository: ProjectRepository(db),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(selection(), ['Mo', 'Do']);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('Prozentziel mit eigener Tagesanzahl erstellen und bearbeiten', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await _openCreate(tester, db);
    Future<void> tap(String label) => tapLabel(tester, label);
    final days = find.widgetWithText(TextFormField, 'Tage pro Zeitraum');
    await tester.enterText(
      find.byKey(const ValueKey('create-task-name')),
      'Lesen',
    );
    await tap('Zeit & Wiederholung');
    await tap('Kein / Einmalig');
    await tap('Täglich');
    await tap('Weitere Angaben');
    await tap('Kein Ziel');
    await tap('Prozentziel');
    await tap('Pro Woche');
    await tap('Anzahl Tage');
    expect(find.text('Zeitraum-Ausrichtung'), findsNothing);
    for (final invalid in ['', '0', '-5', '2,5']) {
      await tester.enterText(days, invalid);
      await tester.tap(find.byKey(const ValueKey('create-task-save')));
      await tester.pumpAndSettle();
      expect(find.text('Bitte gib eine Zahl ab 1 ein.'), findsOneWidget);
    }
    await tester.enterText(days, '10');
    await tester.pumpAndSettle();
    expect(find.textContaining('8 von 10 Tagen'), findsOneWidget);
    await tap('Nichts automatisch ändern');
    await tap('Direkte Konsequenz');
    await tester.tap(find.byKey(const ValueKey('create-task-save')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    final task = await db.select(db.aufgaben).getSingle();
    expect(task.goalType, TaskGoalType.percentage);
    expect(task.goalValue, 80);
    expect(task.goalPeriod, GoalPeriod.days);
    expect(task.goalPeriodAlignment, GoalPeriodAlignment.fromStartDate);
    expect(task.goalWindowDays, 10);

    await tester.pumpWidget(
      MaterialApp(
        home: TaskEditScreen(
          task: task,
          repository: AufgabenRepository(db),
          projectRepository: ProjectRepository(db),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('10'), findsOneWidget);
    await tap('Anzahl Tage');
    await tap('Pro Monat');
    expect(days, findsNothing);
    expect(find.text('Zeitraum-Ausrichtung'), findsOneWidget);
    await tap('Änderungen speichern');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    final edited = await db.select(db.aufgaben).getSingle();
    expect(edited.goalPeriod, GoalPeriod.month);
    expect(edited.goalWindowDays, isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgets('Ziel einer täglichen Aufgabe auswählen und wechseln', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(411, 914);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await _openCreate(tester, db);
    Future<void> tap(String label) => tapLabel(tester, label);
    await tester.enterText(
      find.byKey(const ValueKey('create-task-name')),
      'Lesen',
    );

    await tap('Zeit & Wiederholung');
    await tap('Kein / Einmalig');
    await tap('Täglich');
    await tap('Weitere Angaben');
    await tap('Kein Ziel');
    await tap('Anzahl pro Zeitraum');
    expect(find.text('Pro Woche'), findsOneWidget);
    await tap('Anzahl pro Zeitraum');
    await tap('Anzahl in den letzten X Tagen');
    expect(find.text('Rollierendes Fenster in Tagen'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextFormField, 'Erfolge'), '4');
    await tester.pumpAndSettle();
    await tap('Erfolgreiche Eingaben');
    expect(find.text('Negative Eingaben'), findsNothing);
    await tap('Alle aktiven Eingaben');
    await tap('Weitere Angaben');
    await tap('Weitere Angaben');
    expect(find.text('4'), findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);
    await tap('Regeln bei ausbleibender Antwort');
    await tap('Nichts automatisch ändern');
    await tap('Direkte Konsequenz');
    await tester.tap(find.byKey(const ValueKey('create-task-save')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    final created =
        (await tester.runAsync(() => db.select(db.aufgaben).getSingle()))!;
    expect(created.goalType, TaskGoalType.rollingActiveCount);
    expect(created.goalValue, 4);
    expect(created.goalWindowDays, 10);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await db.close();
  });

  testWidgets('Ein Ja/Nein-Habit behält sechs Nein-Antworten als Wochenziel', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await _openCreate(tester, db);
    Future<void> tap(String label) => tapLabel(tester, label);
    await tester.tap(find.text('Habit').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('create-task-name')),
      'Süßigkeiten gegessen?',
    );
    await tap('Weitere Angaben');
    await tap('Kein Ziel');
    await tap('Anzahl pro Zeitraum');
    await tester.enterText(find.widgetWithText(TextFormField, 'Anzahl'), '6');
    await tester.pumpAndSettle();
    await tap('Erfolgreiche Eingaben');
    expect(find.text('Alle aktiven Eingaben'), findsOneWidget);
    await tap('Negative Eingaben');
    expect(find.text('6'), findsOneWidget);
    expect(find.text('Pro Woche'), findsOneWidget);
    expect(find.textContaining('bewusstes „Nein“'), findsOneWidget);
    await tap('Regeln bei ausbleibender Antwort');
    await tap('Nichts automatisch ändern');
    await tap('Direkte Konsequenz');
    await tester.tap(find.byKey(const ValueKey('create-task-save')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    final task =
        (await tester.runAsync(() => db.select(db.aufgaben).getSingle()))!;
    expect(task.goalType, TaskGoalType.negativePerPeriod);
    expect(task.goalValue, 6);
    expect(task.goalPeriod, GoalPeriod.week);
    expect(task.successValue, isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });

  testWidgets('Beim Bearbeiten wechselt nur die Zählweise des Prozentziels', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = AufgabenRepository(db);
    await repo.createTask(
      name: 'Bewegung',
      beschreibung: '',
      projectId: null,
      erfassungsmodus: TaskCaptureMode.threeState,
      missedPolicy: MissedPolicy.direct,
      goalType: TaskGoalType.negativePercentage,
      goalPeriod: GoalPeriod.month,
      goalPeriodAlignment: GoalPeriodAlignment.fromStartDate,
      goalValue: 75,
    );
    final task = await db.select(db.aufgaben).getSingle();
    await tester.pumpWidget(
      MaterialApp(
        home: TaskEditScreen(
          task: task,
          repository: repo,
          projectRepository: ProjectRepository(db),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tapLabel(tester, 'Negative Eingaben');
    await tapLabel(tester, 'Alle aktiven Eingaben');
    expect(find.text('75'), findsOneWidget);
    await tapLabel(tester, 'Änderungen speichern');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    final saved = await db.select(db.aufgaben).getSingle();
    expect(saved.goalType, TaskGoalType.activePercentage);
    expect(saved.goalPeriod, GoalPeriod.month);
    expect(saved.goalPeriodAlignment, GoalPeriodAlignment.fromStartDate);
    expect(saved.goalValue, 75);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Zahlenfelder in Zeit und Regeln lassen sich einblenden', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await _openCreate(tester, db);
    Future<void> tap(String label) => tapLabel(tester, label);
    await tap('Zeit & Wiederholung');
    await tap('Kein / Einmalig');
    await tap('Benutzerdefiniert');
    expect(find.text('Tage nach Erledigung'), findsOneWidget);
    await tap('Benutzerdefiniert');
    await tap('Täglich');
    await tap('Regeln bei ausbleibender Antwort');
    await tap('Nichts automatisch ändern');
    await tap('Puffer');
    expect(find.text('Puffer in Tagen'), findsOneWidget);
    expect(find.byType(ErrorWidget), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await db.close();
  });

  testWidgets('Aufgabe lässt sich ohne Scrollen mit Namen erstellen', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await _openCreate(tester, db);

    expect(find.text('Was möchtest du erstellen?'), findsOneWidget);
    expect(find.text('Zeit & Wiederholung'), findsOneWidget);
    expect(find.text('Einmalig · ohne Fälligkeit'), findsOneWidget);
    final save = find.byKey(const ValueKey('create-task-save'));
    expect(save, findsOneWidget);
    expect(tester.getBottomLeft(save).dy, lessThan(600));

    await tester.enterText(find.byType(TextFormField).first, 'Einkauf');
    await tester.tap(save);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    final tasks = (await tester.runAsync(() => db.select(db.aufgaben).get()))!;
    expect(tasks, hasLength(1));
    expect(tasks.single.name, 'Einkauf');
    expect(tasks.single.taskType, TaskTypes.task);
    expect(tasks.single.recurrence, HabitRecurrence.none);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });

  testWidgets('Typwechsel wählt sinnvolle Habit-Standards', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await _openCreate(tester, db);

    await tester.tap(find.text('Habit').first);
    await tester.pumpAndSettle();
    expect(find.text('Täglich · ab heute'), findsOneWidget);
    expect(find.text('Ja / Nein'), findsOneWidget);
    expect(find.text('Habit speichern'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, 'Bewegung');
    await tester.tap(find.byKey(const ValueKey('create-task-save')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    final tasks = (await tester.runAsync(() => db.select(db.aufgaben).get()))!;
    expect(tasks, hasLength(1));
    expect(tasks.single.taskType, TaskTypes.habit);
    expect(tasks.single.recurrence, HabitRecurrence.daily);
    expect(tasks.single.erfassungsmodus, TaskCaptureMode.threeState);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });

  testWidgets('Zurück fragt bei ungespeicherten Eingaben nach', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await _openCreate(tester, db);
    await tester.enterText(
      find.byKey(const ValueKey('create-task-name')),
      'Entwurf',
    );
    await tester.pumpAndSettle();
    expect(find.text('Was möchtest du erstellen?'), findsOneWidget);
    final popScope = find.byKey(const ValueKey('create-task-pop'));
    expect(tester.widget<PopScope>(popScope).canPop, isFalse);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('Eingaben verwerfen?'), findsOneWidget);
    await tester.tap(find.text('Weiter bearbeiten'));
    await tester.pumpAndSettle();
    expect(find.text('Entwurf'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verwerfen'));
    await tester.pumpAndSettle();
    expect(find.text('Was möchtest du erstellen?'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await db.close();
  });

  testWidgets('schmale Ansicht mit großer Schrift behält Speichern sichtbar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      tester.view.resetViewInsets();
    });
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await _openCreate(tester, db, textScale: 1.5);
    expect(tester.takeException(), isNull);
    final save = find.byKey(const ValueKey('create-task-save'));
    expect(tester.getBottomLeft(save).dy, lessThan(700));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.getBottomLeft(save).dy, lessThan(400));
    await tester.tap(find.text('Habit').first);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await db.close();
  });

  testWidgets('Eingaben starten den Projekt-Stream nicht erneut', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final projects = _CountingProjectRepository(db);
    await _openCreate(tester, db, projectRepository: projects);
    await tester.enterText(
      find.byKey(const ValueKey('create-task-name')),
      'Lesen',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Habit').first);
    await tester.pumpAndSettle();
    expect(projects.watchCalls, 1);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await db.close();
  });

  testWidgets('bewusst gewählter Erfassungsmodus bleibt beim Typwechsel', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await _openCreate(tester, db);
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wert erfassen').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Habit').first);
    await tester.pumpAndSettle();
    expect(find.text('Wert erfassen'), findsOneWidget);
    expect(find.text('Täglich · ab heute'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await db.close();
  });

  testWidgets('Beschreibung bleibt nach Auf- und Zuklappen erhalten', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    await _openCreate(tester, db);
    final details = find.text('Weitere Angaben');
    await tester.ensureVisible(details);
    await tester.tap(details);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('create-task-description')),
      'Treffpunkt am Bahnhof',
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(details);
    await tester.tap(details);
    await tester.pumpAndSettle();
    await tester.tap(details);
    await tester.pumpAndSettle();
    expect(find.text('Treffpunkt am Bahnhof'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await db.close();
  });

  testWidgets('aus einem Projekt lässt sich ein Habit mit Zuordnung anlegen', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final projects = ProjectRepository(db);
    final tasks = AufgabenRepository(db);
    await tester.runAsync(
      () => projects.createProject(
        name: 'Gesundheit',
        description: '',
        colorHex: '#5B67D6',
        taskIds: {},
      ),
    );
    final projectId =
        (await tester.runAsync(() => db.select(db.projects).getSingle()))!.id;
    await tester.pumpWidget(
      MaterialApp(
        home: ProjectDetailScreen(
          projectId: projectId,
          repository: projects,
          aufgabenRepository: tasks,
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Inhalt hinzufügen'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Aufgabe oder Habit erstellen'));
    await tester.pumpAndSettle();
    expect(find.text('Was möchtest du erstellen?'), findsOneWidget);
    expect(find.textContaining('Projekt vorausgewählt'), findsOneWidget);
    await tester.tap(find.text('Habit').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('create-task-name')),
      'Spaziergang',
    );
    await tester.tap(find.byKey(const ValueKey('create-task-save')));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    final created =
        (await tester.runAsync(() => db.select(db.aufgaben).get()))!;
    expect(created, hasLength(1));
    expect(created.single.taskType, TaskTypes.habit);
    expect(created.single.projectId, projectId);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await db.close();
  });
}

Future<void> _openCreate(
  WidgetTester tester,
  AppDatabase db, {
  double textScale = 1,
  ProjectRepository? projectRepository,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      builder:
          (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: TextScaler.linear(textScale)),
            child: child!,
          ),
      home: Builder(
        builder:
            (context) => Scaffold(
              body: Center(
                child: TextButton(
                  onPressed:
                      () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder:
                              (_) => AufgabeHinzufuegenScreen(
                                aufgabenRepository: AufgabenRepository(db),
                                projectRepository:
                                    projectRepository ?? ProjectRepository(db),
                                creationMode: TaskCreationMode.advanced,
                              ),
                        ),
                      ),
                  child: const Text('Öffnen'),
                ),
              ),
            ),
      ),
    ),
  );
  await tester.tap(find.text('Öffnen'));
  await tester.pumpAndSettle();
}

class _CountingProjectRepository extends ProjectRepository {
  _CountingProjectRepository(super.database);

  int watchCalls = 0;

  @override
  Stream<List<Project>> watchProjectChoices() {
    watchCalls++;
    return super.watchProjectChoices();
  }
}
