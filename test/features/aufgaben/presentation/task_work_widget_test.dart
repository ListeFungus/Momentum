import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_work.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_work_widgets.dart';

void main() {
  testWidgets('Schritte, eigene Notiz und Zeiterfassung bei wenig Platz', (
    tester,
  ) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final repo = AufgabenRepository(database);
    late TaskEntry entry;
    late TaskWork saved;
    await tester.runAsync(() async {
      await repo.createTask(
        name: 'Bad putzen',
        beschreibung: '',
        erfassungsmodus: 'checkbox',
        projectId: null,
        taskType: 'task',
        recurrence: 'choose_next',
        plannedDurationMinutes: 45,
        onInitialEntry: (_, e) => entry = e,
        workDraft: const TaskWorkDraft(
          steps: [WorkStep('1', 'Wanne'), WorkStep('2', 'Spiegel')],
          trackTime: true,
        ),
      );
      await repo.work.setStep(
        entry.id,
        '1',
        done: true,
        note: 'Fugen kontrollieren',
      );
      saved = await repo.work.read(entry.id);
    });
    bool? completed;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 280,
            child: ListView(
              children: [
                WorkDetails(
                  service: repo.work,
                  state: saved,
                  onComplete: (value) => completed = value,
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Fugen kontrollieren'), findsOneWidget);
    expect(find.textContaining('45 Min.'), findsOneWidget);
    await tester.tap(find.text('Spiegel'));
    expect(completed, isTrue);
    // The next-date dialog may be cancelled. No answer is persisted in that case.
    await tester.runAsync(() async {
      final cancelled = await repo.work.read(entry.id);
      expect(cancelled.checked, {'1'});
      expect(cancelled.notes['1'], 'Fugen kontrollieren');
      expect(cancelled.entry.status, 'pending');
    });
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.runAsync(database.close);
  });
  testWidgets('Neue Schritte in der Vorlage sind nur nach Übernehmen aktiv', (
    tester,
  ) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    final service = TaskWorkService(database);
    TaskWorkDraft? draft;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: WorkField(
            service: service,
            allowSteps: true,
            onChanged: (v) => draft = v,
          ),
        ),
      ),
    );
    await tester.tap(find.text('Schritte, Voraussetzungen & Zeit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('step-name')), 'Dusche');
    await tester.tap(find.byTooltip('Schritt hinzufügen'));
    await tester.pumpAndSettle();
    expect(draft, isNull);
    await tester.tap(find.text('Übernehmen'));
    await tester.pumpAndSettle();
    expect(draft?.steps.single.name, 'Dusche');
    await tester.runAsync(database.close);
  });
}
