import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/projekte/data/project_goals.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'package:momentum/features/projekte/presentation/project_goals_panel.dart';
import 'package:momentum/features/projekte/presentation/project_activity_screen.dart';

void main() {
  late AppDatabase db;
  late ProjectRepository repo;
  late Project project;
  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = ProjectRepository(db);
    await db.customStatement(
      "INSERT INTO projects(id,name) VALUES ('p','Reise')",
    );
    project = await db.select(db.projects).getSingle();
    await repo.goals.save(
      'p',
      const ProjectGoalPlan(
        goals: [
          ProjectGoal(
            id: 'weight',
            title: 'Gewicht',
            kind: ProjectGoalKind.measure,
            unit: 'kg',
          ),
        ],
      ),
      revision: 0,
    );
  });
  tearDown(
    () => TestWidgetsFlutterBinding.ensureInitialized().runAsync(db.close),
  );
  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 4; i++) {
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
    final target = find.text(label).last;
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await settle(t);
  }

  Future<void> open(WidgetTester t, Widget home) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const Size(320, 800);
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    await t.pumpWidget(
      MaterialApp(
        builder:
            (c, child) => MediaQuery(
              data: MediaQuery.of(
                c,
              ).copyWith(textScaler: TextScaler.linear(1.3)),
              child: child!,
            ),
        home: Scaffold(body: home),
      ),
    );
    await settle(t);
  }

  testWidgets(
    'Abort and restart from project goals preserve the previous run on a small display',
    (t) async {
      await open(t, ProjectGoalsPanel(project: project, repository: repo));
      await tap(t, 'Projekt abbrechen');
      await tap(t, 'Abbrechen und sichern');
      expect(find.text('Abgebrochen'), findsOneWidget);
      await tap(t, 'Neuen Durchlauf starten');
      await tap(t, 'Neu starten');
      await tap(t, 'Verlauf und Phasen');
      expect(find.textContaining('Abgebrochen'), findsWidgets);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );
  testWidgets('Activity on narrow screen supports ranges and empty periods', (
    t,
  ) async {
    await open(
      t,
      ProjectActivityScreen(repo: repo, title: 'Reise', projectId: 'p'),
    );
    expect(find.text('Keine Fälligkeiten'), findsOneWidget);
    await tap(t, '7 Tage');
    expect(find.text('Keine Fälligkeiten'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
  testWidgets(
    'A break from project goals previews the date and requires explicit activation',
    (t) async {
      final today = repo.goals.today;
      final last = DateTime(today.year, today.month, today.day + 41);
      await t.runAsync(
        () => repo.goals.save(
          'p',
          ProjectGoalPlan(
            goals: [
              ProjectGoal(
                id: 'weeks',
                title: 'Sechs Wochen',
                kind: ProjectGoalKind.period,
                start: today,
                end: last,
              ),
            ],
          ),
          revision: 1,
        ),
      );
      await open(t, ProjectGoalsPanel(project: project, repository: repo));
      await tap(t, 'Auszeit planen');
      final selector = find.byType(CheckboxListTile);
      expect(t.widget<CheckboxListTile>(selector).value, isFalse);
      expect(find.textContaining('→'), findsWidgets);
      await tap(t, 'Reise · Laufzeit ebenfalls pausieren');
      await tap(t, 'Urlaub einplanen');
      await tap(t, 'Einplanen');
      final updated = await t.runAsync(() => repo.goals.load('p'));
      expect(updated!.timeline.pauses, hasLength(1));
      expect(
        updated.result.scores.single.detail,
        contains(displayGoalDay(DateTime(last.year, last.month, last.day + 1))),
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pumpAndSettle();
    },
  );
}
