import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle.dart';
import 'package:momentum/features/aufgaben/data/task_value_type.dart';
import 'package:momentum/features/aufgaben/presentation/task_value_bundle_detail_screen.dart';

void main() {
  testWidgets(
    'Bestehendes Fasten-Bündel kann seine Tageszuordnung korrigieren',
    (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final today = DateTime(2026, 11, 3);
      final repository = AufgabenRepository(db, now: () => today);
      for (final name in ['Letzte Mahlzeit', 'Erste Mahlzeit']) {
        await tester.runAsync(
          () => repository.createTask(
            name: name,
            beschreibung: '',
            erfassungsmodus: 'value',
            projectId: null,
            valueType: TaskValueType.timeOfDay,
            valueCommitment: 'pure_tracking',
            valueUnitKey: 'time_of_day',
            startDate: DateTime(2026, 11, 2),
          ),
        );
      }
      final tasks =
          (await tester.runAsync(() => db.select(db.aufgaben).get()))!;
      await tester.runAsync(
        () => repository.createValueBundle(
          name: 'Fastendauer',
          bundleType: TaskValueBundleType.timeInterval,
          firstTaskId: tasks.first.id,
          secondTaskId: tasks.last.id,
          validFrom: today,
        ),
      );
      final bundles =
          (await tester.runAsync(
            () => repository.getValueBundlesForDate(today),
          ))!;
      await tester.pumpWidget(
        MaterialApp(
          home: TaskValueBundleDetailScreen(
            bundle: bundles.single,
            repository: repository,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'Über das Menü oben rechts kannst du die Tageszuordnung korrigieren.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.byTooltip('Bündelaktionen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tageszuordnung korrigieren'));
      await tester.pumpAndSettle();
      expect(find.textContaining('gesamte Bündelhistorie'), findsOneWidget);
      await tester.tap(find.text('Zuordnung korrigieren'));
      await tester.pumpAndSettle();

      final version =
          (await tester.runAsync(
            () => db.select(db.taskValueBundleVersions).getSingle(),
          ))!;
      expect(version.firstTaskDayOffset, -1);
      expect(version.displayMode, TaskValueBundleDisplayMode.linkedCards);
      expect(
        await tester.runAsync(
          () => repository.canCorrectTimeIntervalToPreviousDay(
            bundles.single.bundle.id,
            version.id,
          ),
        ),
        isFalse,
      );
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(milliseconds: 1));
      await tester.runAsync(db.close);
    },
  );
}
