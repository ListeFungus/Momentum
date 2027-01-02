import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_for_date.dart';
import 'package:momentum/features/aufgaben/data/task_goal.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/minimal_checklist_theme.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_card.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';

void main() {
  setUpAll(() async {
    for (final (family, path) in [
      ('Roboto', 'test/assets/Roboto-Regular.ttf'),
      ('MaterialIcons', 'test/assets/materialicons-regular.otf'),
    ]) {
      final bytes = await File(path).readAsBytes();
      await (FontLoader(family)
        ..addFont(Future.value(ByteData.view(bytes.buffer)))).load();
    }
  });

  final day = DateTime(2024, 2, 10); // Saturday
  late AppDatabase db;
  late AufgabenRepository repo;
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = AufgabenRepository(db, now: () => day);
  });
  tearDown(() => db.close());

  Future<String> project(String name, String color) async {
    await ProjectRepository(
      db,
      now: () => day,
    ).createProject(name: name, description: '', colorHex: color, taskIds: {});
    return (await db.select(db.projects).get())
        .singleWhere((p) => p.name == name)
        .id;
  }

  Future<void> seed(String goal) async {
    await repo.createTask(
      name: 'Spaziergang',
      beschreibung: 'Mindestens 20 Minuten an die frische Luft.',
      erfassungsmodus: 'three_state',
      projectId: await project('Gesundheit', '#9472cb'),
      startDate: DateTime(2024, 2, 5),
      goalType: goal,
      goalValue: 6,
      missedPolicy: 'direct',
    );
    final habit = await db.select(db.aufgaben).getSingle();
    for (var d = 5; d <= 9; d++) {
      await repo.setBooleanHabitValue(
        task: habit,
        scheduledDate: DateTime(2024, 2, d),
        value: d != 7 && (d != 8 || goal != TaskGoalType.negativePerPeriod),
      );
    }
  }

  for (final (goal, label, count) in [
    (TaskGoalType.countPerPeriod, '„Ja“ zählt', 4),
    (TaskGoalType.activePerPeriod, 'Ja und Nein zählen', 5),
    (TaskGoalType.negativePerPeriod, '„Nein“ zählt', 1),
  ]) {
    testWidgets('Wochenkarte · $goal', (tester) async {
      await seed(goal);
      final automatic = goal == TaskGoalType.negativePerPeriod;
      if (automatic) {
        await (db.update(db.taskEntries)..where(
          (row) => row.scheduledDate.equals(DateTime(2024, 2, 7)),
        )).write(
          const TaskEntriesCompanion(resolutionOrigin: Value('automatic')),
        );
      }
      final list =
          (await tester.runAsync(() => repo.watchTaskListForDate(day).first))!;
      final habit = list.tasks.single;
      expect(habit.cardMetric?.week?.summary?.countedEntries, count);
      await repo.createTask(
        name: 'Paket abholen',
        beschreibung: 'Abholung in der Filiale am Markt.',
        erfassungsmodus: 'checkbox',
        projectId: await project('Erledigungen', '#478cbc'),
        taskType: 'task',
        recurrence: 'none',
        startDate: day,
        dueDate: day,
        plannedStartMinute: 1050,
        plannedDurationMinutes: 30,
      );
      final item = (await db.select(db.aufgaben).get()).singleWhere(
        (t) => t.taskType == 'task',
      );

      await repo.setTaskEntryNote(
        taskId: item.id,
        scheduledDate: day,
        note: 'Abholcode in der E-Mail. Ausweis mitnehmen.',
      );
      final single =
          (await tester.runAsync(
            () => repo.watchTaskListForDate(day, taskType: 'task').first,
          ))!.tasks.single;
      int notes = 0, details = 0;
      final boundary = GlobalKey();
      Widget card(TaskForDate value) => TaskCard(
        task: value,
        scheduledDate: day,
        historyDate: day,
        recentEntries: list.recentEntries[value.task.id] ?? const [],
        onCompletedChanged: (_) {},
        onBooleanValueChanged: (_) {},
        onValueSaved: (_) {},
        onEditNote: () => notes++,
        onOpenDetails: () => details++,
        onEdit: () {},
        onDelete: () {},
        onConfigureCardMetric: () {},
      );
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      Future<void> pump(double width, bool dark, double scale) async {
        tester.view.physicalSize = Size(width, 1300);
        tester.view.devicePixelRatio = 1;
        await tester.pumpWidget(
          MaterialApp(
            theme: dark ? MomentumTheme.dark() : MomentumTheme.light(),
            home: Builder(
              builder: (context) {
                final palette = MinimalChecklistColors.of(context);
                return Scaffold(
                  body: MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.linear(scale)),
                    child: SingleChildScrollView(
                      child: RepaintBoundary(
                        key: boundary,
                        child: ColoredBox(
                          color: palette.background,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              spacing: 14,
                              children: [
                                for (final t in [habit, single])
                                  Material(
                                    color: palette.open,
                                    borderRadius: BorderRadius.circular(14),
                                    child: card(t),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      await pump(390, false, 1);
      expect(find.text('Mo'), findsNothing);
      final before = tester.getCenter(find.byTooltip('Ja'));
      await tester.tap(find.text('Spaziergang'));
      await tester.pumpAndSettle();
      expect(tester.getCenter(find.byTooltip('Ja')), before);
      expect(find.text('Wochenziel · $label'), findsOneWidget);
      expect(find.text('$count von 6'), findsOneWidget);
      if (automatic) {
        expect(
          find.byTooltip(
            'Mittwoch, 7.2.2024 · Automatischer Misserfolg · keine eigene Antwort',
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining('Automatische Fehlschläge zählen nicht.'),
          findsOneWidget,
        );
      } else {
        expect(
          find.byTooltip('Mittwoch, 7.2.2024 · Misserfolg'),
          findsOneWidget,
        );
      }
      expect(
        find.byTooltip('Sonntag, 11.2.2024 · Nach dem Stichtag'),
        findsOneWidget,
      );
      await tester.tap(find.text('Paket abholen'));
      await tester.pumpAndSettle();
      expect(find.text('Mo'), findsOneWidget);
      expect(find.text('Gesundheit · Täglich'), findsOneWidget);
      expect(find.text('Erledigungen'), findsOneWidget);
      expect(find.textContaining('17:30'), findsOneWidget);
      expect(
        find.text('Abholcode in der E-Mail. Ausweis mitnehmen.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Notiz ändern'));
      await tester.tap(find.text('Auswertung'));
      expect((notes, details), (1, 1));
      for (final (width, dark, scale) in [
        (390.0, false, 1.0),
        (390.0, true, 1.0),
        (320.0, true, 1.5),
      ]) {
        await pump(width, dark, scale);
        expect(tester.takeException(), isNull);
        expect(find.text('$count von 6'), findsOneWidget);
        const dir = String.fromEnvironment('CARD_CAPTURE');
        if (dir.isNotEmpty && goal == TaskGoalType.countPerPeriod) {
          await tester.runAsync(() async {
            await Directory(dir).create(recursive: true);
            final image = await (boundary.currentContext!.findRenderObject()!
                    as RenderRepaintBoundary)
                .toImage(pixelRatio: 2);
            final bytes = await image.toByteData(
              format: ui.ImageByteFormat.png,
            );
            await File(
              '$dir/week-${width.toInt()}-${dark ? 'dark' : 'light'}.png',
            ).writeAsBytes(bytes!.buffer.asUint8List());
            image.dispose();
          });
        }
      }
      await tester.pumpWidget(const SizedBox());
    });
  }

  testWidgets('Freigegebene Eingaben zählen nur bei manueller Antwort', (
    tester,
  ) async {
    await seed(TaskGoalType.negativePerPeriod);
    final list =
        (await tester.runAsync(() => repo.watchTaskListForDate(day).first))!;
    final habit = list.tasks.single;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TaskCard(
            task: habit,
            scheduledDate: day,
            sharedOwner: 'other',
            sharedHistory: const {
              '2024-02-05': 'success',
              '2024-02-06': 'no_entry',
              '2024-02-07': 'failure',
              '2024-02-08': 'failure',
              '2024-02-09': 'pending',
              '2024-02-10': 'pending',
            },
            sharedInputs: const {
              '2024-02-05': (origin: 'manual', negative: false),
              '2024-02-07': (origin: 'automatic', negative: true),
              '2024-02-08': (origin: 'manual', negative: true),
            },
            controlOverride: const Icon(Icons.visibility_outlined),
            onCompletedChanged: (_) {},
            onBooleanValueChanged: (_) {},
            onValueSaved: (_) {},
            onEditNote: null,
            onOpenDetails: () {},
            onEdit: null,
            onDelete: null,
            onConfigureCardMetric: null,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Spaziergang'));
    await tester.pumpAndSettle();
    expect(find.text('1 von 6'), findsOneWidget);
    expect(
      find.textContaining('Wochenziel nicht mehr erreichbar.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Automatische Fehlschläge zählen nicht.'),
      findsOneWidget,
    );
  });

  testWidgets('Freigabe ohne vollständige Historie erfindet keine Quote', (
    tester,
  ) async {
    await seed(TaskGoalType.negativePerPeriod);
    final list =
        (await tester.runAsync(() => repo.watchTaskListForDate(day).first))!;
    final habit = list.tasks.single;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TaskCard(
            task: habit,
            scheduledDate: day,
            sharedOwner: 'other',
            sharedHistory: const {'2024-02-07': 'failure'},
            controlOverride: const Icon(Icons.visibility_outlined),
            accessHint: 'Nur ansehen',
            onCompletedChanged: (_) {},
            onBooleanValueChanged: (_) {},
            onValueSaved: (_) {},
            onEditNote: null,
            onOpenDetails: () {},
            onEdit: null,
            onDelete: null,
            onConfigureCardMetric: null,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Spaziergang'));
    await tester.pumpAndSettle();
    expect(find.text('Nur freigegebene Angaben sichtbar.'), findsOneWidget);
    expect(find.textContaining('von 6'), findsNothing);
    expect(find.text('Notiz'), findsNothing);
    expect(find.byTooltip('Aufgabenoptionen'), findsNothing);
    expect(find.text('Details'), findsOneWidget);
  });
}
