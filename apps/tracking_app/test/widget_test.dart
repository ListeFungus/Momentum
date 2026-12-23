import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tracking_app/main.dart';
import 'package:workout_tracking/workout_tracking.dart';

void main() {
  testWidgets('Startet das eingebundene Modul und folgt dem Systemtheme', (
    tester,
  ) async {
    final platform = tester.binding.platformDispatcher;
    addTearDown(platform.clearPlatformBrightnessTestValue);
    platform.platformBrightnessTestValue = Brightness.light;
    await tester.pumpWidget(const TrackingApp());
    final view = find.byType(WorkoutTrackingView);
    expect(view, findsOneWidget);
    expect(Theme.of(tester.element(view)).brightness, Brightness.light);

    platform.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(view)).brightness, Brightness.dark);
  });
}
