import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/flexible_series.dart';
import 'package:momentum/features/aufgaben/presentation/aufgaben_screen.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/next_occurrence_sheet.dart';
import 'package:momentum/features/auszeiten/data/time_off.dart';
import 'package:momentum/features/auszeiten/presentation/auszeiten.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';

Future<void> settle(WidgetTester tester) async {
  for (int i = 0; i < 4; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 35)),
    );
    await tester.pump(const Duration(milliseconds: 150));
  }
  await tester.pumpAndSettle(
    const Duration(milliseconds: 100),
    EnginePhase.sendSemanticsUpdate,
    const Duration(seconds: 5),
  );
}

void main() {
  testWidgets(
    'Urlaub aus Vorlage aktivieren und einzelnen Termin zurückholen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 740);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(() => tester.runAsync(db.close));
      final repo = AufgabenRepository(db);
      late String id;
      await tester.runAsync(() async {
        await repo.createTask(
          name: 'Küche',
          beschreibung: '',
          erfassungsmodus: 'checkbox',
          taskType: 'task',
          projectId: null,
        );
        id = (await db.select(db.aufgaben).getSingle()).id;
        await TimeOffSelection(include: {id}).save(db, 'v');
      });
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder:
                  (c) => TextButton(
                    onPressed: () => showTimeOff(c, db),
                    child: const Text('Öffnen'),
                  ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Öffnen'));
      await settle(tester);
      expect(find.text('Urlaub · 1 ohne Wertung'), findsOneWidget);
      await tester.ensureVisible(find.text('Urlaub einplanen'));
      await tester.tap(find.text('Urlaub einplanen'));
      await settle(tester);
      expect(
        (await tester.runAsync(
          () => TimeOffIndex.load(db),
        ))!.excludes(id, repo.today),
        isTrue,
      );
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
      await settle(tester);
      final toggle = find.textContaining('HEUTE OHNE WERTUNG');
      expect(toggle, findsOneWidget);
      expect(find.text('Küche'), findsNothing);
      await tester.ensureVisible(toggle);
      await tester.tap(toggle);
      await settle(tester);
      expect(find.text('Küche'), findsOneWidget);
      final restore = find.text('Diesen Termin wieder werten');
      await tester.ensureVisible(restore);
      await tester.tap(restore);
      await settle(tester);
      expect(
        (await tester.runAsync(
          () => TimeOffIndex.load(db),
        ))!.excludes(id, repo.today),
        isFalse,
      );
      expect(toggle, findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
    },
  );
  testWidgets(
    'flexibles Intervall über Zeitumstellung, Abbrechen bleibt ohne Auswahl',
    (tester) async {
      NextOccurrence? result;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder:
                  (c) => TextButton(
                    onPressed: () async {
                      result = await chooseNextOccurrence(
                        c,
                        DateTime(2027, 3, 26),
                      );
                    },
                    child: const Text('Abhaken'),
                  ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Abhaken'));
      await settle(tester);
      await tester.tap(find.text('Abbrechen'));
      await settle(tester);
      expect(result, isNull);
      await tester.tap(find.text('Abhaken'));
      await settle(tester);
      await tester.tap(find.text('In 5 Tagen'));
      await settle(tester);
      await tester.tap(find.text('Erledigen und einplanen'));
      await settle(tester);
      expect(result?.day, DateTime(2027, 3, 31));
    },
  );
}
