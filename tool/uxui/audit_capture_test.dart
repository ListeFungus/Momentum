import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/theme/momentum_theme.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/presentation/aufgaben_screen.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/value_draft_scope.dart';
import 'package:momentum/features/calendar/presentation/calendar_screen.dart';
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

  testWidgets('captures the revised calendar and task states', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final tasks = AufgabenRepository(db, now: () => today);
    final projects = ProjectRepository(db);
    final drafts = ValueDraftStore();
    await tasks.createTask(
      name: 'Wichtige Aufgabe',
      beschreibung: '',
      erfassungsmodus: 'checkbox',
      projectId: null,
      taskType: 'task',
      recurrence: 'none',
      startDate: yesterday,
      dueDate: yesterday,
    );
    await tasks.displayGroups.store.create('Morgenroutine');

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    final boundary = GlobalKey();

    Future<void> capture(String name) async {
      await tester.runAsync(() async {
        final image = await (boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary)
            .toImage(pixelRatio: 2);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final directory = Directory('docs/uiux/uxui-audit-2026-12-13');
        await directory.create(recursive: true);
        await File(
          '${directory.path}/$name.png',
        ).writeAsBytes(bytes!.buffer.asUint8List(), flush: true);
        image.dispose();
      });
    }

    await tester.pumpWidget(
      MaterialApp(
        theme: MomentumTheme.light(),
        home: RepaintBoundary(
          key: boundary,
          child: Scaffold(
            appBar: AppBar(title: const Text('Kalender')),
            body: CalendarScreen(
              tasks: tasks,
              projects: projects,
              embedded: true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Monat'));
    await tester.pumpAndSettle();
    expect(find.text('Mo'), findsOneWidget);
    expect(find.text(' Termine · '), findsOneWidget);
    final semantics = tester.ensureSemantics();
    final todayCard = find.bySemanticsLabel(
      '${calendarDate(today)}, 0 Termine, 0 erledigt',
    );
    expect(
      tester
          .getSemantics(todayCard)
          .getSemanticsData()
          .hasAction(ui.SemanticsAction.tap),
      isTrue,
    );
    semantics.dispose();
    await capture('calendar-month-after');
    tester.view.physicalSize = const Size(320, 800);
    await tester.pumpAndSettle();
    await capture('calendar-month-narrow-after');
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(360, 800);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tag'));
    await tester.pumpAndSettle();
    await capture('calendar-day-after');
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      MaterialApp(
        theme: MomentumTheme.light(),
        builder: (_, child) => RepaintBoundary(key: boundary, child: child!),
        home: ValueDraftScope(
          store: drafts,
          child: Scaffold(
            appBar: AppBar(title: const Text('Aufgaben & Habits')),
            body: AufgabenScreen(
              aufgabenRepository: tasks,
              projectRepository: projects,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gruppen'));
    await tester.pumpAndSettle();
    expect(find.text('Einträge hinzufügen'), findsOneWidget);
    await capture('groups-after');
    await tester.tap(find.text('Einträge hinzufügen'));
    await tester.pumpAndSettle();
    expect(find.text('Gruppe löschen'), findsOneWidget);
    await capture('group-editor-after');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Priorität'));
    await tester.pumpAndSettle();
    expect(find.text('Seit gestern überfällig'), findsOneWidget);
    await capture('priority-after');
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    drafts.dispose();
    await db.close();
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}
