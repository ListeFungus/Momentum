import 'package:flutter/material.dart';
import 'package:workout_tracking/workout_tracking.dart';

void main() => runApp(const TrackingApp());

class TrackingApp extends StatelessWidget {
  const TrackingApp({super.key});

  @override
  Widget build(BuildContext context) {
    ThemeData theme(Brightness brightness) =>
        ThemeData(colorSchemeSeed: Colors.deepPurple, brightness: brightness);

    return MaterialApp(
      title: 'Workout-Tracking',
      debugShowCheckedModeBanner: false,
      theme: theme(Brightness.light),
      darkTheme: theme(Brightness.dark),
      home: const Scaffold(body: SafeArea(child: WorkoutTrackingView())),
    );
  }
}
