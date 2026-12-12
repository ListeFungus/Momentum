import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_for_date.dart';
import 'package:momentum/features/aufgaben/data/task_value_type.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/task_modes/value_task_input.dart';

void main() {
  testWidgets(
    'historical time input shows reference day and previous civil day',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final repository = AufgabenRepository(db);
      await tester.runAsync(
        () => repository.createTask(
          name: 'Uhrzeit',
          beschreibung: '',
          erfassungsmodus: 'value',
          projectId: null,
          valueType: TaskValueType.timeOfDay,
          valueCommitment: 'pure_tracking',
          valueUnitKey: 'time_of_day',
          startDate: DateTime(2025, 1, 1),
        ),
      );
      final task =
          (await tester.runAsync(() => db.select(db.aufgaben).getSingle()))!;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueTaskInput(
              task: TaskForDate(
                task: task,
                entry: null,
                entryValue: null,
                project: null,
              ),
              scheduledDate: DateTime(2026, 1, 1),
              onSave: (_) async {},
            ),
          ),
        ),
      );
      expect(find.text('Bezugstag 01.01.2026'), findsOneWidget);
      await tester.tap(find.text('Heute'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gestern').last);
      await tester.pumpAndSettle();
      expect(find.text('Uhrzeit am 31.12.2025'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(db.close);
    },
  );
}
