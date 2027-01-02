import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/backup/backup_service.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/presentation/quick_creation.dart';
import 'package:momentum/features/calendar/data/calendar_planning.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'package:momentum/hauptseiten/hauptseite.dart';

void main() {
  late AppDatabase db;
  late AufgabenRepository repo;
  final today = DateUtils.dateOnly(DateTime.now());
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = AufgabenRepository(db);
    await db.select(db.aufgaben).get();
  });
  testWidgets(
    'Schnellaufgabe wechselt den Tag und merkt sich die Beschreibung',
    (t) async {
      final day = DateTime(2026, 12, 31);
      repo = AufgabenRepository(db, now: () => day);
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => TextButton(
                    onPressed: () => showQuickTask(context, repo),
                    child: const Text('Neu'),
                  ),
            ),
          ),
        ),
      );
      Future<void> tap(Finder finder) async {
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      await tap(find.text('Neu'));
      expect(t.testTextInput.isVisible, isTrue);
      expect(find.text('Heute'), findsOneWidget);
      await t.enterText(find.byType(TextField).first, 'Müll rausbringen');
      await t.enterText(find.byType(TextField).last, '  Gelbe Tonne  ');
      await tap(find.byTooltip('Vorheriger Tag'));
      expect(find.text('Gestern'), findsOneWidget);
      await tap(find.byTooltip('Nächster Tag'));
      await tap(find.byTooltip('Nächster Tag'));
      expect(find.text('Morgen'), findsOneWidget);
      await tap(find.byTooltip('Nächster Tag'));
      await tap(find.byTooltip('Fälligkeitsdatum auswählen'));
      expect(
        t.widget<DatePickerDialog>(find.byType(DatePickerDialog)).initialDate,
        DateTime(2027, 1, 2),
      );
      await tap(find.text('5'));
      await tap(find.text('OK'));
      await tap(find.text('Speichern'));
      final task = await t.runAsync(() => db.select(db.aufgaben).getSingle());
      final entry = await t.runAsync(
        () => db.select(db.taskEntries).getSingle(),
      );
      expect(task!.name, 'Müll rausbringen');
      expect(task.beschreibung, 'Gelbe Tonne');
      expect(task.dueDate, DateTime(2027, 1, 5));
      expect(entry!.scheduledDate, task.dueDate);
      expect(task.goalType, 'none');
      expect(task.missedPolicy, 'none');
      expect(entry.status, 'pending');
      await t.pumpWidget(const SizedBox.shrink());
      await db.close();
    },
  );
  test('Eine überfällige Schnellaufgabe bleibt genau einmal offen', () async {
    addTearDown(db.close);
    final now = DateTime(2026, 3, 30, 8);
    repo = AufgabenRepository(db, now: () => now);
    await repo.createQuickTask('Anruf', dueDate: DateTime(2026, 3, 28, 17));
    await repo.ensureTaskInstancesUpToDate();
    final entry = await db.select(db.taskEntries).getSingle();
    expect(entry.scheduledDate, DateTime(2026, 3, 28));
    expect(entry.status, 'pending');
    expect(entry.plannedStartMinute, isNull);
    expect(entry.appliedMissedConsequence, isNull);
  });

  testWidgets('Schnellaufgabe und tägliche Habits über Plus', (t) async {
    await t.pumpWidget(
      MaterialApp(
        home: Hauptseite(
          aufgabenRepository: repo,
          projectRepository: ProjectRepository(db),
          backupService: BackupService(db),
          onRestore: BackupService(db).restore,
        ),
      ),
    );
    await t.pumpAndSettle();
    Future<void> tap(Finder f) async {
      await t.tap(f);
      await t.pumpAndSettle();
    }

    await tap(find.byTooltip('Schnellaufgabe'));
    await tap(find.text('Speichern'));
    expect(find.text('Bitte gib einen Titel ein.'), findsOneWidget);
    await tap(find.text('Abbrechen'));
    await tap(find.byTooltip('Schnellaufgabe'));
    await t.enterText(find.byType(TextField).first, '  Paket  ');
    await tap(find.text('Speichern'));
    expect(find.text('Paket'), findsOneWidget);
    final task = await t.runAsync(() => db.select(db.aufgaben).getSingle());
    expect(task!.dueDate, today);
    expect(task.recurrence, 'none');
    expect(task.plannedStartMinute, isNull);

    await tap(find.text('Habits').first);
    await tap(find.byIcon(Icons.add));
    expect(find.text('Freie Aufgabe erstellen'), findsOneWidget);
    await tap(find.text('Habitvorlagen'));
    await tap(find.text('Einfaches Habit-Tracking'));
    await t.enterText(find.byType(TextField).first, 'Check-in');
    await tap(find.text('Speichern'));
    expect(find.text('Check-in'), findsOneWidget);
    final habit = await t.runAsync(
      () async => (await db.select(db.aufgaben).get()).singleWhere(
        (e) => e.name == 'Check-in',
      ),
    );
    expect(habit!.erfassungsmodus, 'three_state');
    await tap(find.byIcon(Icons.add));
    await tap(find.text('Habitvorlagen'));
    await tap(find.text('Einfaches Habit-Tracking'));
    await t.enterText(find.byType(TextField).first, 'Messung');
    await tap(find.text('Ja/Nein').last);
    await tap(find.text('Zahl / Wert').last);
    await tap(find.text('Speichern'));
    final measurement = await t.runAsync(
      () async => (await db.select(db.aufgaben).get()).singleWhere(
        (e) => e.name == 'Messung',
      ),
    );
    expect(measurement!.valueType, 'number');
    expect(measurement.valueCommitment, 'required');
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 1));
    await db.close();
  });
  testWidgets(
    'Heute sortiert nach Beginn und reagiert auf die Kalenderänderung',
    (t) async {
      await t.runAsync(() async {
        for (final (name, start, duration) in [
          ('A', null, 10),
          ('B', null, null),
          ('C', 600, 15),
          ('D', 480, 60),
        ]) {
          await repo.createTask(
            name: name,
            beschreibung: '',
            erfassungsmodus: 'checkbox',
            projectId: null,
            taskType: 'task',
            recurrence: 'none',
            dueDate: today,
            plannedStartMinute: start,
            plannedDurationMinutes: duration,
          );
        }
      });
      await t.pumpWidget(
        MaterialApp(
          home: Hauptseite(
            aufgabenRepository: repo,
            projectRepository: ProjectRepository(db),
            backupService: BackupService(db),
            onRestore: BackupService(db).restore,
          ),
        ),
      );
      await t.pumpAndSettle();
      double y(String name) => t.getCenter(find.text(name).first).dy;
      expect(y('D'), lessThan(y('C')));
      expect(y('C'), lessThan(y('A')));
      expect(y('A'), lessThan(y('B')));
      await t.runAsync(() async {
        final task =
            await (db.select(db.aufgaben)
              ..where((t) => t.name.equals('C'))).getSingle();
        final entry =
            await (db.select(db.taskEntries)
              ..where((e) => e.taskId.equals(task.id))).getSingle();
        await repo.calendarCommands.change(
          expectedTask: task,
          expectedEntry: entry,
          day: today,
          planning: const CalendarPlanning(
            startMinute: 450,
            durationMinutes: 15,
          ),
        );
      });
      await t.pumpAndSettle();
      expect(y('C'), lessThan(y('D')));
      await t.pumpWidget(const SizedBox.shrink());
      await t.pump(const Duration(seconds: 1));
      await db.close();
    },
  );
  test('Tageswechsel erhält offene Einträge und explizites Nein', () async {
    addTearDown(db.close);
    await repo.createTask(
      name: 'Check-in',
      beschreibung: '',
      erfassungsmodus: 'three_state',
      projectId: null,
    );
    final habit = await db.select(db.aufgaben).getSingle();
    expect(habit.erfassungsmodus, 'three_state');
    final nextDay = DateUtils.addDaysToDate(today, 1);
    await repo.ensureTaskInstancesUpToDate(date: nextDay);
    final entries = (await db.select(db.taskEntries).get()).where(
      (e) => e.taskId == habit.id,
    );
    expect(entries, hasLength(2));
    expect(entries.every((e) => e.status == 'pending'), isTrue);
    await repo.setBooleanHabitValue(
      task: habit,
      scheduledDate: today,
      value: false,
    );
    expect(
      (await repo.taskForDateIncludingPause(
        taskId: habit.id,
        date: today,
      ))!.booleanValue,
      isFalse,
    );
  });
}
