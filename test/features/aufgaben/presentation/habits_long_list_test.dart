import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/presentation/aufgaben_screen.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_card.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/value_draft_scope.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';

void main() {
  testWidgets('open yes/no habit precedes twenty time trackers', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final repo = AufgabenRepository(db);
    final drafts = ValueDraftStore();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    for (var index = 0; index < 20; index++) {
      await repo.createTask(
        name: 'A Tracking $index',
        beschreibung: '',
        erfassungsmodus: 'value',
        projectId: null,
        recurrence: 'daily',
        startDate: today,
        valueType: 'time_of_day',
        valueCommitment: 'pure_tracking',
        valueUnitKey: 'time_of_day',
      );
    }
    await repo.createTask(
      name: 'Z Habit',
      beschreibung: '',
      erfassungsmodus: 'three_state',
      projectId: null,
      recurrence: 'daily',
      startDate: today,
      questionText: 'Heute geschafft?',
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ValueDraftScope(
          store: drafts,
          child: Scaffold(
            body: AufgabenScreen(
              aufgabenRepository: repo,
              projectRepository: ProjectRepository(db),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Habits').first);
    await tester.pumpAndSettle();
    expect(find.text('Z Habit'), findsOneWidget);
    expect(find.textContaining('OFFEN ·'), findsOneWidget);
    expect(
      tester.widget<TaskCard>(find.byType(TaskCard).first).task.task.name,
      'Z Habit',
    );
    await tester.scrollUntilVisible(
      find.text('A Tracking 0'),
      120,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('A Tracking 0'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    drafts.dispose();
    final closing = db.close();
    await tester.pump(const Duration(seconds: 1));
    await closing;
  });
}
