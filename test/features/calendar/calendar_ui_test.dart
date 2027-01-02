import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/calendar/data/calendar_planning.dart';
import 'package:momentum/features/calendar/data/calendar_projection.dart';
import 'package:momentum/features/calendar/presentation/calendar_screen.dart';
import 'package:momentum/features/calendar/presentation/calendar_timeline.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';

Future<void> switchView(WidgetTester tester, String label) async {
  await tester.tap(find.byTooltip('Ansicht wählen'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('calendar value draft asks before leaving', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final today = DateTime.now();
    final tasks = AufgabenRepository(db, now: () => today);
    await tester.runAsync(
      () => tasks.createTask(
        name: 'Kalenderwert',
        beschreibung: '',
        erfassungsmodus: 'value',
        projectId: null,
        valueType: 'number',
        valueCommitment: 'pure_tracking',
        startDate: today,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: CalendarScreen(tasks: tasks, projects: ProjectRepository(db)),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kalenderfilter'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tracker'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Auswahl übernehmen'));
    await tester.pumpAndSettle();
    await switchView(tester, 'Liste');
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kalenderwert').first);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '12');
    await tester.tap(find.text('Schließen'));
    await tester.pumpAndSettle();
    expect(find.text('Eingabe verwerfen?'), findsOneWidget);
    await tester.tap(find.text('Weiter bearbeiten'));
    await tester.pumpAndSettle();
    expect(find.text('12'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Verwerfen'));
    await tester.pumpAndSettle();
    expect(
      await tester.runAsync(() => db.select(db.taskEntryValues).get()),
      isEmpty,
    );
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(db.close);
  });
  testWidgets('Tag zu Monat aktualisiert die Ansicht sofort', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final today = DateTime(2026, 10, 21);
    final tasks = AufgabenRepository(db, now: () => today);
    addTearDown(db.close);
    await tester.runAsync(
      () => tasks.createTask(
        name: 'Monatstermin',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: null,
        taskType: 'task',
        recurrence: 'none',
        dueDate: DateTime(2026, 10, 22),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: CalendarScreen(tasks: tasks, projects: ProjectRepository(db)),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    await switchView(tester, 'Tag');
    await switchView(tester, 'Monat');
    expect(find.text('Monat'), findsOneWidget);
    expect(find.text('Oktober 2026'), findsOneWidget);
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsLabel(RegExp('22.10.2026, 1 Termine')),
      findsOneWidget,
    );
    await tester.tap(find.text('22').first);
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Monatstermin'), findsOneWidget);
    expect(find.text('1 Eintrag'), findsOneWidget);
  });

  testWidgets(
    'Kalender zeigt fünf Ansichten, persistente Filter und schreibfreie Details',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final today = DateTime(2026, 10, 21);
      final tasks = AufgabenRepository(db, now: () => today);
      await tester.runAsync(
        () => tasks.createTask(
          name: 'Kalendertest',
          beschreibung: 'Details vollständig',
          erfassungsmodus: 'checkbox',
          projectId: null,
          taskType: 'task',
          recurrence: 'none',
          dueDate: today,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: CalendarScreen(tasks: tasks, projects: ProjectRepository(db)),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ansicht wählen'));
      await tester.pumpAndSettle();
      expect(find.text('3 Tage'), findsOneWidget);
      expect(find.text('Tag'), findsOneWidget);
      expect(find.text('Woche'), findsWidgets);
      expect(find.text('Monat'), findsOneWidget);
      expect(find.text('Liste'), findsOneWidget);
      await tester.tap(find.text('Liste'));
      await tester.pumpAndSettle();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kalendertest'));
      await tester.pumpAndSettle();
      expect(find.text('Details vollständig'), findsOneWidget);
      final entries = await tester.runAsync(
        () => db.select(db.taskEntries).get(),
      );
      expect(entries!.length, 1);
      expect(entries.single.status, 'pending');
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Erledigen'));
      await tester.pumpAndSettle();
      if (find
          .text('Für welchen Tag soll die Antwort gespeichert werden?')
          .evaluate()
          .isNotEmpty) {
        await tester.tap(find.text('Speichern'));
      }
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      final completed = await tester.runAsync(
        () => db.select(db.taskEntries).getSingle(),
      );
      expect(completed!.status, 'success');
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(db.close);
    },
  );

  testWidgets(
    'Zeitblock Drag und Resize nutzen 15-Minuten-Raster; Serie gesperrt',
    (tester) async {
      final today = DateTime(2026, 10, 21);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final task =
          (await tester.runAsync(() async {
            await AufgabenRepository(db, now: () => today).createTask(
              name: 'Zeitblock',
              beschreibung: '',
              erfassungsmodus: 'checkbox',
              projectId: null,
              taskType: 'task',
              recurrence: 'none',
            );
            final task = await db.select(db.aufgaben).getSingle();
            await db.close();
            return task;
          }))!;
      CalendarOccurrence occurrence({bool locked = false}) =>
          CalendarOccurrence(
            task: task,
            currentTask: task,
            day: today,
            entry: null,
            planning: const CalendarPlanning(
              startMinute: 60,
              durationMinutes: 45,
            ),
            lockReason: locked ? 'Serie' : null,
          );
      final changes = <CalendarPlanning>[];
      Widget screen(CalendarOccurrence item, {int days = 1}) => MaterialApp(
        home: Scaffold(
          body: CalendarTimeline(
            start: today,
            days: days,
            range: CalendarRange(
              occurrences: [item],
              overdue: [],
              undated: [],
              unknown: [],
            ),
            onDetails: (_) {},
            onChange: (item, day, planning) async {
              changes.add(planning);
            },
          ),
        ),
      );
      await tester.pumpWidget(screen(occurrence()));
      final gesture = await tester.startGesture(
        tester.getCenter(find.textContaining('Zeitblock').first),
      );
      await tester.pump(const Duration(milliseconds: 600));
      await gesture.moveBy(const Offset(0, 30));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();
      expect(changes, isNotEmpty);
      expect(changes.last.startMinute! % 15, 0);
      changes.clear();
      await tester.drag(find.byIcon(Icons.drag_handle), const Offset(0, 30));
      await tester.pumpAndSettle();
      expect(changes.single.durationMinutes! % 15, 0);
      await tester.pumpWidget(screen(occurrence(locked: true), days: 7));
      expect(find.byType(Draggable<CalendarOccurrence>), findsNothing);
      expect(find.byIcon(Icons.drag_handle), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('Überlappende Termine passen in schmale Wochenblöcke', (
    tester,
  ) async {
    final today = DateTime(2026, 10, 21);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final task =
        (await tester.runAsync(() async {
          await AufgabenRepository(db, now: () => today).createTask(
            name: 'Zeitblock',
            beschreibung: '',
            erfassungsmodus: 'checkbox',
            projectId: null,
            taskType: 'task',
            recurrence: 'none',
          );
          return db.select(db.aufgaben).getSingle();
        }))!;
    final occurrences = List.generate(
      7,
      (_) => CalendarOccurrence(
        task: task,
        currentTask: task,
        day: today,
        entry: null,
        planning: const CalendarPlanning(startMinute: 60, durationMinutes: 45),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarTimeline(
            start: today,
            days: 7,
            range: CalendarRange(
              occurrences: occurrences,
              overdue: [],
              undated: [],
              unknown: [],
            ),
            onDetails: (_) {},
            onChange: (_, _, _) async {},
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
