import 'dart:convert';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workout_tracking/workout_tracking.dart';

void main() {
  final now = DateTime(2026, 4, 10);
  final vertical = library.firstWhere((e) => e.id == 'library.pulldown_uni');
  final both = library.firstWhere((e) => e.id == 'library.pullup');
  const set = Effort(reps: 8);
  final uni = WorkoutFilter(move: 'pull.vertical', execution: 'uni');
  Journal record(
    Journal data,
    int days,
    List<Activity> items, {
    bool done = true,
  }) {
    final s = Session(
      dayKey(DateTime(now.year, now.month, now.day - days)),
      finished: done,
      entries: items,
    );
    return data.update('s.${s.id}', s);
  }

  test(
    '30 Kalendertage inklusive heute, Entwurf und Zukunft ausgeschlossen',
    () {
      var data = Journal();
      for (final d in [-1, 0, 29, 30, 47]) {
        data = record(data, d, [
          Activity(vertical, [set, set]),
        ]);
      }
      data = record(data, 0, [
        Activity(vertical, [set]),
      ], done: false);
      final stats = uni.evaluate(data, now);
      expect(stats.last, 0);
      expect(stats.sets, 4);
      expect(stats.perDay, {0: 2, 29: 2});
      expect(stats.recent.length, 4);
      expect(stats.period.length, 2);
      expect(uni.evaluate(data, now, days: 90).sets, 8);
    },
  );
  test('Ausführung und Richtung müssen zur gleichen Übung gehören', () {
    final row = library.firstWhere((e) => e.id == 'library.row_uni');
    final data = record(Journal(), 1, [
      Activity(row, [set]),
      Activity(both, [set, set]),
      Activity(Exercise('alt', 'Latzug', moves: ['pull.vertical']), [set]),
    ]);
    expect(uni.evaluate(data, now).sets, 0);
    expect(WorkoutFilter(move: 'pull.vertical').evaluate(data, now).sets, 3);
    expect(
      WorkoutFilter(
        move: 'pull.vertical',
        execution: 'bi',
      ).evaluate(data, now).sets,
      2,
    );
    expect(WorkoutFilter(move: 'pull').evaluate(data, now).recent.length, 1);
  });
  test('Leere Bestätigung, mehrfach zugeordnete Übung und Backup', () {
    final mixed = Exercise(
      'x',
      'Zug',
      moves: ['pull.vertical', 'pull.horizontal'],
      execution: 'uni',
    );
    final data = record(Journal(), 47, [
      Activity(mixed, [const Effort()]),
    ]);
    expect(uni.evaluate(data, now).last, 47);
    expect(uni.evaluate(data, now).sets, 0);
    expect(uni.evaluate(data, now, days: 90).noSets, true);
    final next = record(data, 0, [
      Activity(mixed, [
        const Effort(counted: true),
        const Effort(counted: false, reps: 5),
      ]),
    ]);
    final saved = Journal.restore(next.backup());
    expect(WorkoutFilter(move: 'pull').evaluate(saved, now).sets, 1);
    expect(uni.evaluate(saved, now).sets, 1);
    expect(Exercise.read(Exercise('x', 'Alt').toJson()).execution, isEmpty);
  });

  test(
    'Alte Sicherung bleibt nach erneutem Export ohne Ausführungsannahme lesbar',
    () {
      final data = record(Journal(), 0, [
        Activity(
          Exercise('library.pulldown', 'Latzug', moves: ['pull.vertical']),
          [set],
        ),
      ]);
      final payload = jsonEncode({
        'format': 'momentum.workout',
        'version': 1,
        'records': data.records.values.map((r) => r.toJson()).toList(),
      });
      final restored = Journal.restore(
        utf8.encode(
          jsonEncode({
            'payload': payload,
            'sha256': sha256.convert(utf8.encode(payload)).toString(),
          }),
        ),
      );
      final saved = Journal.restore(restored.backup());
      expect(saved.history.single.entries.single.exercise.execution, isEmpty);
      expect(WorkoutFilter(move: 'pull.vertical').evaluate(saved, now).sets, 1);
      expect(uni.evaluate(saved, now).sets, 0);
      expect(
        WorkoutFilter(
          move: 'pull.vertical',
          execution: 'bi',
        ).evaluate(saved, now).sets,
        0,
      );
    },
  );
}
