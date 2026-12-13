import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle_for_date.dart';
import 'package:momentum/features/aufgaben/presentation/aufgaben_screen.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/value_draft_scope.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';

void main() {
  testWidgets('Tabwechsel zeigt keine Aufgaben aus dem vorherigen Stream', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final drafts = ValueDraftStore();
    final today = DateTime.now();
    final repo = _SlowHabitsRepository(db);
    await repo.createTask(
      name: 'Nur heute sichtbar',
      beschreibung: '',
      erfassungsmodus: 'checkbox',
      projectId: null,
      taskType: TaskTypes.task,
      recurrence: 'none',
      startDate: today,
      dueDate: today,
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
    expect(find.text('Nur heute sichtbar'), findsOneWidget);

    await tester.tap(find.text('Habits').first);
    await tester.pump();
    expect(find.text('Nur heute sichtbar'), findsNothing);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    drafts.dispose();
    final closing = db.close();
    await tester.pump(const Duration(seconds: 1));
    await closing;
  });

  testWidgets('empty Today explains creation after data loads', (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final drafts = ValueDraftStore();
    final tasks = AufgabenRepository(db);
    await tester.pumpWidget(
      MaterialApp(
        home: ValueDraftScope(
          store: drafts,
          child: Scaffold(
            body: AufgabenScreen(
              aufgabenRepository: tasks,
              projectRepository: ProjectRepository(db),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Mit dem Plus-Knopf legst du'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    drafts.dispose();
    final closing = db.close();
    await tester.pump(const Duration(seconds: 1));
    await closing;
  });

  testWidgets('Gruppenwechsel abonniert Tagesstream nicht erneut', (
    tester,
  ) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final drafts = ValueDraftStore();
    await tester.pumpWidget(
      MaterialApp(
        home: ValueDraftScope(
          store: drafts,
          child: Scaffold(
            body: AufgabenScreen(
              aufgabenRepository: AufgabenRepository(db),
              projectRepository: ProjectRepository(db),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final destination in ['Heute', 'Habits', 'Heute']) {
      await tester.tap(find.text('Gruppen').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(destination).first);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(find.textContaining('Mit dem Plus-Knopf legst du'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    drafts.dispose();
    final closing = db.close();
    await tester.pump(const Duration(seconds: 1));
    await closing;
  });
}

class _SlowHabitsRepository extends AufgabenRepository {
  _SlowHabitsRepository(super.database);

  @override
  Stream<TaskListForDate> watchTaskListForDate(
    DateTime date, {
    String taskType = TaskTypes.habit,
  }) {
    final result = super.watchTaskListForDate(date, taskType: taskType);
    if (taskType != TaskTypes.habit) return result;
    return result.asyncMap((value) async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      return value;
    });
  }
}
