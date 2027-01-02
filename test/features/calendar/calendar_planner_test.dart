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
import 'package:momentum/features/projekte/data/project_repository.dart';

import 'package:momentum/features/calendar/data/calendar_planning.dart';
import 'package:momentum/features/calendar/presentation/calendar_screen.dart';
import 'package:momentum/features/calendar/presentation/calendar_time_controls.dart';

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

  final day = DateTime(2027, 1, 12);
  late AppDatabase db;
  late AufgabenRepository repo;
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = AufgabenRepository(
      db,
      now: () => day.add(const Duration(hours: 9, minutes: 15)),
    );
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

  Future<void> seed() async {
    final work = await project('Arbeit', '#29875e');
    final org = await project('Organisation', '#4883c2');
    final life = await project('Privat', '#8a65cf');
    final shop = await project('Erledigungen', '#de8b31');
    for (final (name, d, t, l, id) in [
      ('Teamrunde', 0, 480, 60, org),
      ('Entwurf überarbeiten', 0, 585, 90, work),
      ('Paket abholen', 0, 705, 45, shop),
      ('Essen mit Lea', 0, 780, 60, life),
      ('Rechnung senden', 0, null, 30, org),
      ('Angebot prüfen', 1, 510, 90, work),
      ('Zahnarzt', 1, 660, 60, life),
      ('Workshop', 1, 780, 90, org),
      ('Bibliothek', 2, 570, 60, shop),
      ('Mittagspause', 2, 720, 75, life),
      ('Präsentation', 2, 840, 120, work),
    ]) {
      await repo.createTask(
        name: name,
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: id,
        recurrence: name == 'Teamrunde' ? 'weekly_fixed_days' : 'none',
        activeWeekdays: {2, 4},
        taskType: 'task',
        dueDate: name == 'Teamrunde' ? null : DateTime(2027, 1, 12 + d),
        plannedStartMinute: t,
        plannedDurationMinutes: l,
      );
    }
  }

  Future<void> settle(WidgetTester t) async {
    await t.pump();
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 110)),
    );
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  }

  Future<void> capture(WidgetTester t, GlobalKey key, String name) async {
    const dir = String.fromEnvironment('CALENDAR_CAPTURE');
    if (dir.isEmpty) return;
    await t.runAsync(() async {
      await Directory(dir).create(recursive: true);
      final img = await (key.currentContext!.findRenderObject()!
              as RenderRepaintBoundary)
          .toImage(pixelRatio: 1.6);
      final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
      await File('$dir/$name.png').writeAsBytes(bytes!.buffer.asUint8List());
      img.dispose();
    });
  }

  Future<void> select(WidgetTester t, String label) async {
    await t.tap(find.byTooltip('Ansicht wählen'));
    await t.pumpAndSettle();
    await t.tap(find.text(label).last);
    await settle(t);
  }

  Future<void> mount(
    WidgetTester t,
    GlobalKey key,
    double width,
    bool dark,
  ) async {
    t.view.physicalSize = Size(width, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.runAsync(seed);
    await t.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: dark ? MomentumTheme.dark() : MomentumTheme.light(),
          builder:
              (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(width < 350 ? 1.35 : 1),
                ),
                child: child!,
              ),
          home: CalendarScreen(tasks: repo, projects: ProjectRepository(db)),
        ),
      ),
    );
    await settle(t);
  }

  for (final w in [390.0, 320.0]) {
    testWidgets('Kalendermodi, Regler, Rückgängig und neue Aufgabe bei $w', (
      t,
    ) async {
      final key = GlobalKey();
      await mount(t, key, w, w == 320);
      await select(t, 'Tag');
      await t.tap(find.text('Entwurf überarbeiten').first);
      await settle(t);
      expect(find.byType(CalendarTimeControls), findsOneWidget);
      await capture(t, key, 'Tag-${w.toInt()}');
      await t.tap(find.byTooltip('15 Minuten länger'));
      await settle(t);
      expect(find.textContaining('105 Min.'), findsOneWidget);
      await t.tap(find.text('Rückgängig'));
      await settle(t);
      expect(find.textContaining('90 Min.'), findsOneWidget);
      await select(t, '3 Tage');
      await t.tap(find.text('Entwurf überarbeiten').first);
      await settle(t);
      await capture(t, key, 'Drei-${w.toInt()}');
      await select(t, 'Monat');
      if (w < 350) {
        await t.ensureVisible(find.text('Entwurf überarbeiten').first);
      }
      await t.tap(find.text('Entwurf überarbeiten').first);
      await settle(t);
      await capture(t, key, 'Monat-${w.toInt()}');
      await t.tap(find.byTooltip('Aufgabe planen'));
      await settle(t);
      await t.enterText(find.byType(TextField).first, 'Abholung');
      await t.enterText(find.byType(TextField).last, '1440');
      await t.pump();
      expect(find.textContaining('Der Block muss'), findsOneWidget);
      await t.enterText(find.byType(TextField).last, '30');
      await settle(t);
      expect(find.text('10:30'), findsOneWidget);
      await capture(t, key, 'Erstellen-${w.toInt()}');
      await t.ensureVisible(find.text('Aufgabe erstellen'));
      await t.tap(find.text('Aufgabe erstellen'));
      await settle(t);
      Future<List<Aufgabe>> saved() async =>
          (await db.select(db.aufgaben).get())
              .where((e) => e.name == 'Abholung' && e.trashedAt == null)
              .toList();
      final list = (await t.runAsync(saved))!;
      expect(list.single.plannedDurationMinutes, 30);
      expect(list.single.dueDate, day);
      await t.tap(find.text('Rückgängig'));
      await settle(t);
      expect(await t.runAsync(saved), isEmpty);
      await t.pumpWidget(const SizedBox());
    });
  }
  for (final untimed in [false, true]) {
    testWidgets(
      'Offene Aufgabe ziehen und zurücknehmen, ohne Dauer = $untimed',
      (t) async {
        if (untimed) await t.runAsync(() => repo.createQuickTask('Anruf'));
        await mount(t, GlobalKey(), 390, false);
        await select(t, 'Tag');
        final before =
            untimed ? '2 Aufgaben ohne Startzeit' : '1 Aufgabe ohne Startzeit';
        expect(find.text(before), findsOneWidget);
        final name = untimed ? 'Anruf' : 'Rechnung senden';
        final title = find.text(name).first;
        final origin = t.getCenter(title);
        final goal = Offset(
          origin.dx,
          t.getCenter(find.text('09:15').first).dy,
        );
        final move = await t.startGesture(origin);
        await move.moveBy(const Offset(0, 25));
        await t.pump();
        await move.moveTo(goal);
        await t.pump();
        await move.up();
        await settle(t);
        expect(
          find.text(
            untimed ? '1 Aufgabe ohne Startzeit' : '0 Aufgaben ohne Startzeit',
          ),
          findsOneWidget,
        );
        final entry = await t.runAsync(() async {
          final task =
              await (db.select(db.aufgaben)
                ..where((t) => t.name.equals(name))).getSingle();
          return (db.select(db.taskEntries)
            ..where((e) => e.taskId.equals(task.id))).getSingle();
        });
        expect(entry!.plannedStartMinute, 555);
        expect(entry.plannedDurationMinutes, 30);
        expect(entry.status, 'pending');
        await t.tap(find.text('Rückgängig'));
        await settle(t);
        expect(find.text(before), findsOneWidget);
        await t.pumpWidget(const SizedBox.shrink());
        await t.pumpAndSettle();
      },
    );
  }

  testWidgets('Zeitregler verschiebt den Anfang und das Ende im Raster', (
    t,
  ) async {
    await mount(t, GlobalKey(), 390, true);
    await select(t, '3 Tage');
    await t.tap(find.text('Entwurf überarbeiten').first);
    await settle(t);
    final rail = find.byKey(const ValueKey('calendar-rail'));
    final bounds = t.getRect(rail);
    final offset = bounds.width / 240;
    await t.dragFrom(
      bounds.topLeft + Offset(offset * 150, 20),
      Offset(offset * 30, 0),
    );
    await settle(t);
    expect(find.textContaining('10:15 – 11:45 · 90 Min.'), findsOneWidget);
    await t.tap(find.text('Rückgängig'));
    await settle(t);
    await t.dragFrom(
      bounds.topLeft + Offset(offset * 195, 20),
      Offset(offset * 30, 0),
    );
    await settle(t);
    expect(find.textContaining('09:45 – 11:45 · 120 Min.'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Direktes Ziehen einer neu erstellten Aufgabe lässt das Raster stehen',
    (t) async {
      await mount(t, GlobalKey(), 390, false);
      await select(t, 'Tag');
      final clock = find.text('09:15').first;
      final y = t.getCenter(clock).dy;
      await t.tapAt(Offset(180, y));
      await settle(t);
      await t.enterText(find.byType(TextField).first, 'Kurztermin');
      await t.enterText(find.byType(TextField).last, '30');
      await t.pump();
      await t.ensureVisible(find.text('Aufgabe erstellen'));
      await t.tap(find.text('Aufgabe erstellen'));
      await settle(t);

      Future<int?> startMinute() => t.runAsync(
        () async =>
            (await db.select(db.aufgaben).get())
                .singleWhere((e) => e.name == 'Kurztermin')
                .plannedStartMinute!,
      );
      expect(await startMinute(), 555);
      // Simulate an immediate swipe on the new block, without a long press.
      await t.drag(find.text('Kurztermin').first, const Offset(0, -22));
      await settle(t);
      expect(await startMinute(), 540);
      expect(t.getCenter(clock).dy, closeTo(y, 1));

      final block =
          find
              .ancestor(
                of: find.text('Kurztermin').first,
                matching: find.byType(InkWell),
              )
              .first;
      final handle = find.descendant(
        of: block,
        matching: find.byIcon(Icons.drag_indicator),
      );
      await t.drag(handle, const Offset(0, 22));
      await settle(t);
      expect(await startMinute(), 555);
      expect(t.getCenter(clock).dy, closeTo(y, 1));

      // The hour gutter stays available for scrolling, even on a full day.
      await t.dragFrom(Offset(22, y), const Offset(0, -80));
      await settle(t);
      expect(t.getCenter(clock).dy, lessThan(y - 40));
      expect(await startMinute(), 555);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'In der Woche zieht die Aufgabe mit, die Tagesköpfe bleiben stehen',
    (t) async {
      await mount(t, GlobalKey(), 390, false);
      final tuesday = find.text('Di');
      final wednesday = find.text('Mi');
      final x = t.getCenter(tuesday).dx;
      final dx = t.getCenter(wednesday).dx - x;
      await t.drag(find.text('Entwurf überarbeiten').first, Offset(dx, 0));
      await settle(t);
      expect(t.getCenter(tuesday).dx, closeTo(x, 1));
      final task = await t.runAsync(
        () async => (await db.select(db.aufgaben).get()).singleWhere(
          (e) => e.name == 'Entwurf überarbeiten',
        ),
      );
      expect(task!.dueDate, DateTime(2027, 1, 13));
      expect(task.plannedStartMinute, 585);
      expect(task.plannedDurationMinutes, 90);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Tagübergreifend verschieben und freies Zeitfenster aufziehen', (
    t,
  ) async {
    await mount(t, GlobalKey(), 390, true);
    await select(t, '3 Tage');
    final source = find.text('Entwurf überarbeiten').first;
    final pos = t.getCenter(source);
    final g = await t.startGesture(pos);
    await g.moveBy(const Offset(113, 33));
    await t.pump();
    await g.up();
    await settle(t);
    final task = await t.runAsync(
      () async => (await db.select(db.aufgaben).get()).singleWhere(
        (e) => e.name == 'Entwurf überarbeiten',
      ),
    );
    expect(task!.dueDate, DateTime(2027, 1, 13));
    expect(task.plannedStartMinute, 615);
    await t.tap(find.text('Rückgängig'));
    await settle(t);
    await select(t, 'Tag');
    final start = t.getCenter(find.text('09:15').first);
    final draw = await t.startGesture(Offset(180, start.dy));
    await t.pump(const Duration(milliseconds: 600));
    await draw.moveBy(const Offset(0, 44));
    await t.pump();
    await draw.up();
    await settle(t);
    expect(find.text('09:15 – 09:45'), findsOneWidget);
    await t.tap(find.byTooltip('Schließen'));
    await settle(t);
    await t.pumpWidget(const SizedBox());
  });
  test('Grenzen bei Mitternacht und kurze Termine', () {
    const start = CalendarPlanning(startMinute: 1380, durationMinutes: 60);
    expect(adjustBlock(start, TimeGrip.end, 15).durationMinutes, 60);
    expect(adjustBlock(start, TimeGrip.move, 30).startMinute, 1380);
    expect(adjustBlock(start, TimeGrip.start, 120).startMinute, 1425);
  });
}
