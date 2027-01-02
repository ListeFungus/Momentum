import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/features/aufgaben/data/parallel_goals.dart';
import 'package:momentum/features/aufgaben/data/task_configuration.dart';
import 'package:momentum/features/aufgaben/data/task_goal.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/parallel_goal_field.dart';

void main() {
  testWidgets(
    'Ziel anlegen, Hauptziel wechseln und Ziel pausieren bei 320 Pixeln',
    (tester) async {
      tester.view.physicalSize = const Size(320, 680);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      var value = const GoalSet();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder:
                  (context, update) => SingleChildScrollView(
                    child: ParallelGoalField(
                      config: TaskConfiguration(
                        taskType: 'habit',
                        captureMode: 'checkbox',
                        recurrence: 'daily',
                        startDate: DateTime(2027),
                        goalType: TaskGoalType.countPerPeriod,
                        goalValue: 5,
                        missedPolicy: 'direct',
                      ),
                      goals: value,
                      enabled: true,
                      onChanged:
                          (next, {bool clearOriginal = false}) =>
                              update(() => value = next),
                    ),
                  ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Weiteres Ziel'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Ziel übernehmen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ziel übernehmen'));
      await tester.pumpAndSettle();
      expect(value.additional, hasLength(1));
      expect(value.additional.single.rollingPercentage, isTrue);
      await tester.tap(find.byTooltip('Als Hauptziel anzeigen'));
      await tester.pumpAndSettle();
      expect(value.main, value.additional.single.id);
      await tester.tap(find.byTooltip('Ziel bearbeiten').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pausieren'));
      await tester.pumpAndSettle();
      expect(value.additional.single.state, GoalState.paused);
      expect(value.main, GoalRule.original);
      expect(tester.takeException(), isNull);
    },
  );
}
