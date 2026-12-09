import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_instance_scheduler.dart';

void main() {
  test('diagnostic: bereits vorbereiteter Tag mit 90 Tagen Historie', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final today = DateTime(2026, 12, 9);
    final repository = AufgabenRepository(db, now: () => today);
    await repository.createTask(
      name: 'Täglicher Habit',
      beschreibung: '',
      erfassungsmodus: 'three_state',
      projectId: null,
      startDate: DateTime(2026, 9, 10),
    );
    final scheduler = TaskInstanceScheduler(db, now: () => today);
    final first = Stopwatch()..start();
    final created = await scheduler.ensureEntriesForDate(date: today);
    first.stop();
    final second = Stopwatch()..start();
    final createdAgain = await scheduler.ensureEntriesForDate(date: today);
    second.stop();
    expect(created, greaterThan(0));
    expect(createdAgain, 0);
    expect(second.elapsedMilliseconds, lessThan(1000));
    // ignore: avoid_print
    print(
      'scheduler first=${first.elapsedMilliseconds}ms second=${second.elapsedMilliseconds}ms',
    );
  });
}
