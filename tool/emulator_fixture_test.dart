// Run with:
//   $env:MOMENTUM_FIXTURE_DATE='2026-12-10'
//   flutter test tool/emulator_fixture_test.dart --reporter expanded
// The generated database lives in build/emulator_fixture/momentum.sqlite.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/settings/card_display_repository.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';
import 'package:momentum/features/aufgaben/data/task_analytics_period.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';
import 'package:momentum/features/aufgaben/data/task_instance_scheduler.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle.dart';
import 'package:momentum/features/aufgaben/data/task_value_commitment.dart';
import 'package:momentum/features/aufgaben/data/task_value_type.dart';
import 'package:momentum/features/aufgaben/data/task_value_unit.dart';

DateTime _day(DateTime date, int offset) =>
    DateTime(date.year, date.month, date.day + offset);

void main() {
  test('erzeugt eine reproduzierbare Emulator-Testdatenbank', () async {
    final dateText = Platform.environment['MOMENTUM_FIXTURE_DATE'];
    if (dateText == null) {
      throw StateError('MOMENTUM_FIXTURE_DATE muss YYYY-MM-DD enthalten.');
    }
    final today = DateTime.parse(dateText);
    final output = File(
      Platform.environment['MOMENTUM_FIXTURE_OUTPUT'] ??
          'build/emulator_fixture/momentum.sqlite',
    );
    final longList = Platform.environment['MOMENTUM_FIXTURE_LONG_LIST'] == '1';
    await output.parent.create(recursive: true);
    for (final suffix in ['', '-wal', '-shm', '-journal']) {
      final old = File('${output.path}$suffix');
      if (await old.exists()) await old.delete();
    }

    final database = AppDatabase.withExecutor(NativeDatabase(output));
    final repository = AufgabenRepository(database, now: () => today);
    final yesterday = _day(today, -1);
    try {
      await repository.createTask(
        name: 'Test-Habit: Tagesantwort',
        beschreibung: '90 Tage Verlauf; heute per Ja oder Nein beantworten.',
        erfassungsmodus: TaskCaptureMode.threeState,
        projectId: null,
        taskType: TaskTypes.habit,
        recurrence: HabitRecurrence.daily,
        startDate: _day(today, -89),
        questionText: 'Heute erledigt?',
      );
      await repository.createTask(
        name: 'Test-Aufgabe: heute',
        beschreibung: longList
            ? 'Siehe (https://example.org/a(b)?x=1#anker).\n'
                'www.example.org/test, http://example.org'
            : 'Kalender und Abhaken prüfen.',
        erfassungsmodus: TaskCaptureMode.checkbox,
        projectId: null,
        taskType: TaskTypes.task,
        recurrence: HabitRecurrence.none,
        startDate: today,
        dueDate: today,
        plannedStartMinute: 16 * 60,
        plannedDurationMinutes: 45,
      );
      await repository.createTask(
        name: 'Test-Aufgabe: morgen',
        beschreibung: 'Im Kalender erst am Folgetag sichtbar.',
        erfassungsmodus: TaskCaptureMode.checkbox,
        projectId: null,
        taskType: TaskTypes.task,
        recurrence: HabitRecurrence.none,
        startDate: today,
        dueDate: _day(today, 1),
      );
      await repository.createTask(
        name: 'Test-Aufgabe: nächster Monat',
        beschreibung: 'Monatswechsel im Kalender prüfen.',
        erfassungsmodus: TaskCaptureMode.checkbox,
        projectId: null,
        taskType: TaskTypes.task,
        recurrence: HabitRecurrence.none,
        startDate: today,
        dueDate: DateTime(today.year, today.month + 1, 2),
      );

      for (final name in [
        'Test-Fasten: letzte Mahlzeit',
        'Test-Fasten: erste Mahlzeit',
        'Test-Schlaf: Bettzeit',
        'Test-Schlaf: Aufstehzeit',
      ]) {
        await repository.createTask(
          name: name,
          beschreibung: 'Synthetisches Zeit-Tracking für den Emulator.',
          erfassungsmodus: TaskCaptureMode.value,
          projectId: null,
          taskType: TaskTypes.habit,
          recurrence: HabitRecurrence.daily,
          startDate: _day(today, -2),
          valueType: TaskValueType.timeOfDay,
          valueCommitment: TaskValueCommitment.pureTracking,
          valueUnitKey: TaskValueUnitKey.timeOfDay,
        );
      }

      if (longList) {
        for (var index = 1; index <= 16; index++) {
          await repository.createTask(
            name: 'A Tracker ${index.toString().padLeft(2, '0')}',
            beschreibung: 'Synthetisches Tracking für einen langen Habit-Tab.',
            erfassungsmodus: TaskCaptureMode.value,
            projectId: null,
            taskType: TaskTypes.habit,
            recurrence: HabitRecurrence.daily,
            startDate: _day(today, -2),
            valueType: TaskValueType.timeOfDay,
            valueCommitment: TaskValueCommitment.pureTracking,
            valueUnitKey: TaskValueUnitKey.timeOfDay,
          );
        }
      }

      final tasks = await database.select(database.aufgaben).get();
      Aufgabe named(String name) => tasks.singleWhere((task) => task.name == name);
      final daily = named('Test-Habit: Tagesantwort');
      final lastMeal = named('Test-Fasten: letzte Mahlzeit');
      final firstMeal = named('Test-Fasten: erste Mahlzeit');
      final bedtime = named('Test-Schlaf: Bettzeit');
      final wakeTime = named('Test-Schlaf: Aufstehzeit');

      await TaskInstanceScheduler(
        database,
        now: () => today,
      ).ensureEntriesForDate(date: today);
      for (var age = 89; age >= 1; age--) {
        if (age % 3 == 0) continue; // Einige alte Instanzen bleiben offen.
        await repository.setBooleanHabitValue(
          task: daily,
          scheduledDate: _day(today, -age),
          value: age % 5 != 0,
        );
      }

      await repository.createValueBundle(
        name: 'Test-Fasten: Zuordnung korrigieren',
        description: 'Vorher teilweise; nach Korrektur zweimal 16 Stunden.',
        bundleType: TaskValueBundleType.timeInterval,
        firstTaskId: lastMeal.id,
        secondTaskId: firstMeal.id,
        validFrom: yesterday,
      );
      await repository.setTaskEntryValue(
        task: lastMeal,
        scheduledDate: _day(today, -2),
        valueType: TaskValueType.timeOfDay,
        timeMinutes: 20 * 60,
      );
      await repository.setTaskEntryValue(
        task: firstMeal,
        scheduledDate: yesterday,
        valueType: TaskValueType.timeOfDay,
        timeMinutes: 12 * 60,
      );
      await repository.setTaskEntryValue(
        task: lastMeal,
        scheduledDate: yesterday,
        valueType: TaskValueType.timeOfDay,
        timeMinutes: 19 * 60 + 30,
      );
      await repository.setTaskEntryValue(
        task: firstMeal,
        scheduledDate: today,
        valueType: TaskValueType.timeOfDay,
        timeMinutes: 11 * 60 + 30,
      );

      final sleepBundleId = await repository.createValueBundle(
        name: 'Test-Schlaf: Nacht',
        bundleType: TaskValueBundleType.timeInterval,
        firstTaskId: bedtime.id,
        secondTaskId: wakeTime.id,
        firstTaskDayOffset: -1,
        displayMode: TaskValueBundleDisplayMode.linkedCards,
        validFrom: today,
      );
      await repository.setTaskEntryValue(
        task: bedtime,
        scheduledDate: yesterday,
        valueType: TaskValueType.timeOfDay,
        timeMinutes: 23 * 60,
      );
      await repository.setTaskEntryValue(
        task: wakeTime,
        scheduledDate: today,
        valueType: TaskValueType.timeOfDay,
        timeMinutes: 7 * 60,
      );

      final bundles = await repository.getValueBundlesForDate(today);
      expect(bundles, hasLength(1)); // Verknüpfte Karten liegen bei den Quellen.
      final fasting = bundles.single;
      final fastingSummary = await repository
          .getTaskValueBundleAnalyticsSummaryForPeriod(
            version: fasting.version,
            period: TaskAnalyticsPeriod.sinceStart,
            today: today,
          );
      expect(fastingSummary.partialCount, 1);
      expect(fastingSummary.completeCount, 1);
      final sleepVersion =
          (await (database.select(database.taskValueBundleVersions)
                ..where((row) => row.bundleId.equals(sleepBundleId)))
              .getSingle());
      final sleepSummary = await repository
          .getTaskValueBundleAnalyticsSummaryForPeriod(
            version: sleepVersion,
            period: TaskAnalyticsPeriod.sinceStart,
            today: today,
          );
      expect(sleepSummary.average, 8 * 60 * 60);
      expect(
        await database.select(database.aufgaben).get(),
        hasLength(longList ? 24 : 8),
      );
      expect(
        (await database.select(database.taskEntries).get()).length,
        greaterThanOrEqualTo(90),
      );
      if (longList) {
        await CardDisplayRepository(
          database,
        ).configure(mode: CardDisplayMode.expanded);
      }
      await database.customSelect('PRAGMA wal_checkpoint(TRUNCATE)').get();
    } finally {
      await database.close();
    }
    expect(await output.exists(), isTrue);
    // ignore: avoid_print
    print('Fixture: ${output.absolute.path}; Datum: $dateText');
  }, timeout: const Timeout(Duration(minutes: 2)));
}
