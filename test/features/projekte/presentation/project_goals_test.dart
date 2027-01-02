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
import 'package:momentum/features/projekte/data/project_goals.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'package:momentum/features/projekte/presentation/project_create_screen.dart';
import 'package:momentum/features/projekte/presentation/project_detail_screen.dart';
import 'package:momentum/features/projekte/presentation/project_goals_panel.dart';

void main() {
  setUpAll(() async {
    for (final (family, path) in [
      ('Roboto', 'test/assets/Roboto-Regular.ttf'),
      ('MaterialIcons', 'test/assets/materialicons-regular.otf'),
    ]) {
      final data = await File(path).readAsBytes();
      await (FontLoader(family)
        ..addFont(Future.value(ByteData.view(data.buffer)))).load();
    }
  });
  late AppDatabase db;
  late ProjectRepository repo;
  late GlobalKey boundary;
  final day = DateTime(2026, 12, 30);
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = ProjectRepository(db, now: () => day);
    boundary = GlobalKey();
    await db.customStatement(
      "INSERT INTO projects(id,name) VALUES ('p','Fit für den Frühling')",
    );
  });
  tearDown(
    () => TestWidgetsFlutterBinding.ensureInitialized().runAsync(db.close),
  );
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 3; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 35)),
      );
      await t.pump(const Duration(milliseconds: 150));
    }
    await t.pumpAndSettle(
      const Duration(milliseconds: 100),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 5),
    );
  }

  Future<void> tap(WidgetTester t, String label) async {
    final match = find.text(label).last;
    await t.ensureVisible(match);
    await t.pumpAndSettle();
    await t.tap(match);
    await settle(t);
  }

  Future<void> show(
    WidgetTester t, {
    bool create = false,
    bool narrow = false,
  }) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = Size(narrow ? 320 : 390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        theme: narrow ? MomentumTheme.light() : MomentumTheme.dark(),
        builder:
            (ctx, child) => MediaQuery(
              data: MediaQuery.of(
                ctx,
              ).copyWith(textScaler: TextScaler.linear(narrow ? 1.3 : 1)),
              child: RepaintBoundary(key: boundary, child: child),
            ),
        home:
            create
                ? Builder(
                  builder:
                      (ctx) => Scaffold(
                        body: TextButton(
                          onPressed:
                              () => Navigator.push(
                                ctx,
                                MaterialPageRoute(
                                  builder:
                                      (_) =>
                                          ProjectCreateScreen(repository: repo),
                                ),
                              ),
                          child: const Text('Neu'),
                        ),
                      ),
                )
                : ProjectDetailScreen(
                  projectId: 'p',
                  repository: repo,
                  aufgabenRepository: AufgabenRepository(db),
                ),
      ),
    );
    await settle(t);
    await tap(t, create ? 'Neu' : 'Ziele');
  }

  Future<void> capture(WidgetTester t, String name) async {
    const path = String.fromEnvironment('GOAL_CAPTURE');
    if (path.isEmpty) return;
    await t.runAsync(() async {
      await Directory(path).create(recursive: true);
      final image = await (boundary.currentContext!.findRenderObject()!
              as RenderRepaintBoundary)
          .toImage(pixelRatio: 1.5);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      await File('$path/$name.png').writeAsBytes(data!.buffer.asUint8List());
      image.dispose();
    });
  }

  testWidgets(
    'Create a project with an optional goal plan, decimal input and no automatic completion',
    (t) async {
      await show(t, create: true);
      await t.enterText(find.byType(TextFormField).first, 'Neue Reise');
      await tap(t, 'Projektziele');
      await tap(t, 'Ziel hinzufügen');
      await capture(t, 'types');
      await tap(t, 'Messwert');
      await t.enterText(find.byType(TextField).first, 'Wandern');
      await t.enterText(find.byType(TextField).at(1), '12,5');
      await t.enterText(find.byType(TextField).at(2), 'km');
      await tap(t, 'Ziel übernehmen');
      await tap(t, 'Ziele übernehmen');
      await tap(t, 'Projekt speichern');
      expect(find.text('Neu'), findsOneWidget);
      final project = await t.runAsync(
        () async => (await db.select(db.projects).get()).firstWhere(
          (p) => p.name == 'Neue Reise',
        ),
      );
      final state = await t.runAsync(() => repo.goals.load(project!.id));
      expect(state!.plan.goals.single.target, 12.5);
      expect(state.result.closed, isFalse);
    },
  );

  testWidgets(
    'Owner records a measurement, confirms completion and reopens without losing it',
    (t) async {
      await t.runAsync(
        () => repo.goals.save(
          'p',
          const ProjectGoalPlan(
            goals: [
              ProjectGoal(
                id: 'g',
                title: 'Wandern',
                kind: ProjectGoalKind.measure,
                unit: 'km',
                target: 5,
              ),
            ],
          ),
          revision: 0,
        ),
      );
      await show(t);
      expect(find.text('Projekt abschließen'), findsNothing);
      await tap(t, 'Messwert eintragen');
      await t.enterText(find.byType(TextField).last, '5,5');
      await settle(t);
      await capture(t, 'input');
      await tap(t, 'Speichern');
      final saved = await t.runAsync(() => repo.goals.load('p'));
      expect(saved!.result.scores.first.value, '5,5 km');
      await capture(t, 'recorded');
      expect(find.text('5,5 km'), findsOneWidget);
      await tap(t, 'Projekt abschließen');
      await tap(t, 'Projekt abschließen');
      expect(find.text('Abgeschlossen'), findsOneWidget);
      await capture(t, 'closed');
      expect(find.text('Messwert eintragen'), findsNothing);
      await tap(t, 'Projekt wieder öffnen');
      await tap(t, 'Wieder öffnen');
      expect(find.text('5,5 km'), findsOneWidget);
      expect(find.text('Messwert eintragen'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
      await settle(t);
    },
  );

  testWidgets('Minimum rule uses the full count in both states', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(390, 844);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    const scores = [
      GoalScore('Lesen', false, '2 von 2', 'Termine', 1),
      GoalScore('Schreiben', false, '1 von 2', 'Termine', .5),
      GoalScore('Lernen', false, '1 von 3', 'Termine', .33),
    ];
    for (final needed in [2, 1]) {
      await t.pumpWidget(
        MaterialApp(
          theme: MomentumTheme.dark(),
          home: RepaintBoundary(
            key: boundary,
            child: Scaffold(
              body: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  GoalProgressView(result: ProjectGoalResult(scores, needed)),
                ],
              ),
            ),
          ),
        ),
      );
      await t.pumpAndSettle();
      expect(
        find.textContaining('1 von 3 Pflichtzielen erreicht'),
        findsOneWidget,
      );
      expect(
        find.text('Erfolgsregel erfüllt'),
        needed == 1 ? findsOneWidget : findsNothing,
      );
      expect(find.text('Pflichtziele erreicht'), findsNothing);
      await capture(t, 'minimum-$needed');
    }
  });

  for (final narrow in [false, true]) {
    testWidgets(
      'Readable goal progress in ${narrow ? "320dp at 130%" : "390dp dark"} and read-only view',
      (t) async {
        await t.runAsync(() async {
          final plan = ProjectGoalPlan(
            goals: [
              const ProjectGoal(
                id: 'g',
                title: '100 km wandern',
                kind: ProjectGoalKind.measure,
                unit: 'km',
                measure: GoalMeasure.sum,
                target: 100,
              ),
              ProjectGoal(
                id: 'time',
                title: 'Sechs Wochen dranbleiben',
                kind: ProjectGoalKind.period,
                start: DateTime(2026, 11, 15),
                end: DateTime(2026, 12, 26),
              ),
              const ProjectGoal(
                id: 's',
                title: 'Ausrüstung vorbereiten',
                kind: ProjectGoalKind.tasks,
                optional: true,
              ),
            ],
          );
          await repo.goals.save('p', plan, revision: 0);
          await repo.goals.record(
            'p',
            'g',
            revision: 1,
            date: DateTime(2026, 12, 10),
            amount: 58,
          );
          await repo.goals.record(
            'p',
            'g',
            revision: 2,
            date: day,
            amount: 6.5,
          );
        });
        await show(t, narrow: narrow);
        expect(find.text('64,5 km'), findsOneWidget);
        await capture(t, narrow ? 'light-320' : 'dark-390');
        if (find.text('Ziele bearbeiten').evaluate().isEmpty) {
          await t.drag(find.text('64,5 km'), const Offset(0, -360));
          await settle(t);
        }
        await tap(t, 'Ziele bearbeiten');
        await capture(t, narrow ? 'edit-320' : 'edit-390');
        await tap(t, '100 km wandern');
        await capture(t, narrow ? 'measure-320' : 'measure-390');
        expect(t.takeException(), isNull);
        final state = await t.runAsync(() => repo.goals.load('p'));
        await t.pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: Scaffold(
              body: ListView(
                children: [
                  GoalProgressView(
                    result: ProjectGoalResult.fromJson(state!.result.toJson()),
                  ),
                ],
              ),
            ),
          ),
        );
        await settle(t);
        expect(find.text('64,5 km'), findsOneWidget);
        expect(find.text('Messwert eintragen'), findsNothing);
        expect(find.text('Ziele bearbeiten'), findsNothing);
      },
    );
  }
}
