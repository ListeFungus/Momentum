import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';
import 'package:momentum/features/aufgaben/presentation/aufgabe_hinzufuegen_screen.dart';
import 'package:momentum/features/aufgaben/presentation/task_creation_mode.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'package:momentum/features/projekte/presentation/project_detail_screen.dart';

void main() {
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
