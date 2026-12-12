import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_value_type.dart';
import 'package:momentum/features/aufgaben/presentation/task_value_bundle_create_screen.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';

void main() {
  for (final startWithSecond in [false, true]) {
    testWidgets(
      'Bündelrollen lassen sich vom ${startWithSecond ? 'zweiten' : 'ersten'} Tracking zuweisen',
      (tester) async {
        final db = AppDatabase.forTesting(NativeDatabase.memory());
        final repository = AufgabenRepository(db);
        for (final name in ['Erste Mahlzeit', 'Letzte Mahlzeit']) {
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
        final base = tasks[startWithSecond ? 1 : 0];
        await tester.pumpWidget(
          MaterialApp(
            home: TaskValueBundleCreateScreen(
              baseTask: base,
              repository: repository,
              projectRepository: ProjectRepository(db),
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
        await tester.scrollUntilVisible(find.text('Weiteres Tracking'), 300);
        await tester.tap(find.text('Weiteres Tracking'));
        await tester.pumpAndSettle();
        await tester.tap(
          find
              .text(startWithSecond ? 'Erste Mahlzeit' : 'Letzte Mahlzeit')
              .last,
        );
        await tester.pumpAndSettle();
        if (startWithSecond) {
          await tester.ensureVisible(find.text('Vertauschen'));
          await tester.tap(find.text('Vertauschen'));
          await tester.pumpAndSettle();
        }
        final saveButton = find.byKey(const ValueKey('create-bundle'));
        await tester.scrollUntilVisible(
          saveButton,
          300,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.tap(saveButton);
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 100)),
        );
        await tester.pumpAndSettle();
        final versions =
            (await tester.runAsync(
              () => db.select(db.taskValueBundleVersions).get(),
            ))!;
        expect(versions, hasLength(1));
        expect(versions.single.firstTaskId, tasks[0].id);
        expect(versions.single.secondTaskId, tasks[1].id);
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(db.close);
      },
    );
  }
}
