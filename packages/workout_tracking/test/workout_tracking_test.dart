import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workout_tracking/workout_tracking.dart';

void main() {
  testWidgets('Nutzt das lokale Theme ohne eigenen Navigator', (tester) async {
    final theme = ThemeData(
      colorSchemeSeed: Colors.orange,
      textTheme: const TextTheme(headlineSmall: TextStyle(fontSize: 31)),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Theme(data: theme, child: const WorkoutTrackingView()),
        ),
      ),
    );

    expect(find.byType(Navigator), findsOneWidget);
    expect(find.byType(Scaffold), findsOneWidget);
    final icon = tester.widget<Icon>(find.byIcon(Icons.fitness_center));
    expect(icon.color, theme.colorScheme.primary);
    expect(
      tester.widget<Text>(find.text('Workout-Tracking')).style?.fontSize,
      31,
    );
  });
}
