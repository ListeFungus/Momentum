import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/settings/checklist_density.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/presentation/aufgaben_screen.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_card.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/value_draft_scope.dart';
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

  testWidgets('Minimal Checklist renders at reference and narrow widths', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final repo = AufgabenRepository(db);
    final projects = ProjectRepository(db);
    final drafts = ValueDraftStore();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start = DateTime(today.year, today.month, today.day - 8);
    for (final (name, description, mode, valueType) in [
      (
        'Kein Zucker',
        'Heute keine zugesetzten Zucker essen.',
        'three_state',
        'none',
      ),
      ('10.000 Schritte', '', 'three_state', 'none'),
      ('20 Minuten lesen', '', 'three_state', 'none'),
      ('Wasser trinken', '', 'value', 'number'),
      ('Schlafenszeit', '', 'value', 'time_of_day'),
      ('Meditieren', '', 'three_state', 'none'),
      ('Handy im Bett benutzt?', '', 'three_state', 'none'),
      ('Dehnen', '', 'three_state', 'none'),
    ]) {
      await repo.createTask(
        name: name,
        beschreibung: description,
        erfassungsmodus: mode,
        projectId: null,
        startDate:
            name == 'Dehnen'
                ? DateTime(today.year, today.month, today.day - 3)
                : start,
        recurrence: 'daily',
        valueType: valueType,
        valueCommitment: mode == 'value' ? 'pure_tracking' : 'none',
        valueUnitKey: valueType == 'number' ? 'custom' : valueType,
        valueUnitLabel: valueType == 'number' ? 'l' : '',
        successValue: name != 'Handy im Bett benutzt?',
      );
    }
    await repo.createTask(
      name: 'Einkaufen',
      beschreibung: '',
      erfassungsmodus: 'checkbox',
      projectId: null,
      taskType: 'task',
      recurrence: 'none',
      startDate: today,
      dueDate: today,
    );
    final tasks = await db.select(db.aufgaben).get();
    final byName = {for (final item in tasks) item.name: item};
    for (final (offset, value) in [
      (-6, true),
      (-5, true),
      (-4, false),
      (-3, true),
      (-1, true),
    ]) {
      await repo.setBooleanHabitValue(
        task: byName['Kein Zucker']!,
        scheduledDate: DateTime(today.year, today.month, today.day + offset),
        value: value,
      );
    }
    final pauseDay = DateTime(today.year, today.month, today.day - 4);
    final resumeDay = DateTime(today.year, today.month, today.day - 3);
    await db
        .into(db.taskPlanningInterruptions)
        .insert(
          TaskPlanningInterruptionsCompanion.insert(
            id: 'visual-tracker-pause',
            taskId: byName['Wasser trinken']!.id,
            reason: 'pause',
            fromDay: pauseDay.toIso8601String().substring(0, 10),
            untilDayExclusive: Value(
              resumeDay.toIso8601String().substring(0, 10),
            ),
          ),
        );
    await repo.setTaskEntryNoEntry(
      task: byName['Kein Zucker']!,
      scheduledDate: DateTime(today.year, today.month, today.day - 2),
      reason: 'Keine Angabe',
    );
    for (final (offset, value) in [
      (-6, 1.4),
      (-5, 1.7),
      (-3, 1.8),
      (-2, 1.6),
      (-1, 2.0),
    ]) {
      await repo.setTaskEntryValue(
        task: byName['Wasser trinken']!,
        scheduledDate: DateTime(today.year, today.month, today.day + offset),
        valueType: 'number',
        numberValue: value,
      );
    }
    for (final (name, color, names) in [
      (
        'Gesundheit',
        '#B78BE4',
        ['Kein Zucker', 'Wasser trinken', 'Handy im Bett benutzt?'],
      ),
      ('Bewegung', '#79ADD6', ['10.000 Schritte', 'Dehnen']),
      (
        'Freizeit',
        '#E9B475',
        ['20 Minuten lesen', 'Meditieren', 'Schlafenszeit'],
      ),
    ]) {
      await projects.createProject(
        name: name,
        description: '',
        colorHex: color,
        taskIds: {for (final taskName in names) byName[taskName]!.id},
      );
    }
    for (final (name, answer) in [
      ('Meditieren', true),
      ('Handy im Bett benutzt?', false),
      ('Dehnen', false),
    ]) {
      await repo.setBooleanHabitValue(
        task: byName[name]!,
        scheduledDate: today,
        value: answer,
      );
    }

    final boundary = GlobalKey();
    Future<void> pumpScreen({
      required double width,
      required bool dark,
      double textScale = 1,
    }) async {
      tester.view.physicalSize = Size(width, 844);
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        MaterialApp(
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
          theme: MomentumTheme.light(),
          darkTheme: MomentumTheme.dark(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          home: RepaintBoundary(
            key: boundary,
            child: ValueDraftScope(
              store: drafts,
              child: Scaffold(
                appBar: AppBar(title: const Text('Momentum')),
                body: AufgabenScreen(
                  aufgabenRepository: repo,
                  projectRepository: projects,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> capture(String name) async {
      await tester.runAsync(() async {
        final image = await (boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary)
            .toImage(pixelRatio: 2);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        final directory = Directory(
          const String.fromEnvironment(
            'CARD_CAPTURE',
            defaultValue: 'docs/uiux/minimal-checklist-verification',
          ),
        );
        await directory.create(recursive: true);
        await File(
          '${directory.path}/$name.png',
        ).writeAsBytes(data!.buffer.asUint8List(), flush: true);
        image.dispose();
      });
    }

    await pumpScreen(width: 390, dark: true);
    await tester.tap(find.text('Habits').first);
    await tester.pumpAndSettle();
    expect(find.text('Kein Zucker'), findsOneWidget);
    expect(find.textContaining('OFFEN ·'), findsOneWidget);
    await capture('dark-390');
    String historyLabel(int offset, String status) {
      final day = DateTime(today.year, today.month, today.day + offset);
      return '${day.day}.${day.month}.${day.year}: $status';
    }

    for (final (offset, status) in [
      (-6, 'Erfolg'),
      (-4, 'Misserfolg'),
      (-2, 'Kein Eintrag'),
      (-1, 'Wert erfasst'),
      (0, 'Offen'),
      (-4, 'Nicht vorgesehen'),
    ]) {
      expect(find.byTooltip(historyLabel(offset, status)), findsWidgets);
    }
    expect(tester.takeException(), isNull, reason: 'dark-390');

    await tester.tap(find.text('Wasser trinken'));
    await tester.pumpAndSettle();
    await capture('tracker-390');
    expect(tester.takeException(), isNull, reason: 'tracker-390');
    await tester.tap(find.text('Wasser trinken'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Kein Zucker'));
    await tester.pumpAndSettle();
    await capture('details-dark-390');
    expect(tester.takeException(), isNull, reason: 'details-dark-390');
    await tester.tap(find.text('Kein Zucker'));
    await tester.pumpAndSettle();

    await pumpScreen(width: 390, dark: false);
    await capture('light-390');
    expect(tester.takeException(), isNull, reason: 'light-390');
    await pumpScreen(width: 360, dark: true);
    await capture('dark-360');
    expect(tester.takeException(), isNull, reason: 'dark-360');
    await pumpScreen(width: 320, dark: true);
    await capture('dark-320');
    expect(tester.takeException(), isNull, reason: 'dark-320');

    await pumpScreen(width: 320, dark: true, textScale: 1.5);
    await capture('large-text-320');
    expect(tester.takeException(), isNull, reason: 'large-text-320');

    ChecklistDensity.instance.value = true;
    await pumpScreen(width: 390, dark: true);
    await capture('very-compact-390');
    ChecklistDensity.instance.value = false;

    await tester.tap(find.text('Heute').first);
    await tester.pumpAndSettle();
    await capture('tasks-390');

    await tester.tap(find.text('Habits').first);
    await tester.pumpAndSettle();
    final sugarRow = find.ancestor(
      of: find.text('Kein Zucker'),
      matching: find.byType(TaskCard),
    );
    await tester.tap(
      find.descendant(of: sugarRow, matching: find.byTooltip('Nein')),
    );
    await tester.pumpAndSettle();
    expect(find.text('4/8 erfasst'), findsOneWidget);
    await tester.tap(
      find.descendant(of: sugarRow, matching: find.byTooltip('Nein')),
    );
    await tester.pumpAndSettle();
    expect(find.text('3/8 erfasst'), findsOneWidget);

    await tester.tap(find.text('Alle Bereiche'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gesundheit').last);
    await tester.pumpAndSettle();
    expect(find.text('1/3 erfasst'), findsOneWidget);
    expect(find.text('10.000 Schritte'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    drafts.dispose();
    await db.close();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
