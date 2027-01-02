import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/settings/card_display_repository.dart';
import 'package:momentum/core/settings/card_display_scope.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_value_type.dart';
import 'package:momentum/features/aufgaben/presentation/aufgaben_screen.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/value_draft_scope.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';

void main() {
  testWidgets(
    '#33 Ja/Nein bleibt vor 20 Trackings, der Uhrzeitentwurf übersteht Ja, Nein und Rücknahme',
    (t) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      final day = DateTime(2026, 12, 14);
      final repo = AufgabenRepository(db, now: () => day);
      final drafts = ValueDraftStore();
      t.view.devicePixelRatio = 1;
      t.view.physicalSize = const Size(360, 800);
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);

      for (var i = 0; i < 20; i++) {
        await repo.createTask(
          name: 'A Messung ${i.toString().padLeft(2, '0')}',
          beschreibung: '',
          projectId: null,
          startDate: day,
          erfassungsmodus: 'value',
          valueCommitment: 'pure_tracking',
          valueType: i < 4 ? TaskValueType.timeOfDay : TaskValueType.number,
        );
      }
      await repo.createTask(
        name: 'Zähne putzen',
        beschreibung: '',
        projectId: null,
        startDate: day,
        erfassungsmodus: 'three_state',
      );
      await t.pumpWidget(
        MaterialApp(
          home: CardDisplayScope(
            repository: CardDisplayRepository(db),
            preferences: const CardDisplayPreferences(
              mode: CardDisplayMode.expanded,
            ),
            child: ValueDraftScope(
              store: drafts,
              child: Scaffold(
                body: AufgabenScreen(
                  aufgabenRepository: repo,
                  projectRepository: ProjectRepository(db),
                ),
              ),
            ),
          ),
        ),
      );
      Future<void> tap(Finder finder) async {
        await t.tap(finder);
        await t.pumpAndSettle();
      }

      await t.pumpAndSettle();
      await tap(find.text('Habits').first);
      final yes = find.byTooltip('Ja');
      final no = find.byTooltip('Nein');
      expect(yes.hitTestable(), findsOneWidget);
      expect(no.hitTestable(), findsOneWidget);
      expect(
        t.getCenter(yes).dy,
        lessThan(t.getTopLeft(find.text('A Messung 00')).dy),
      );
      final time =
          find
              .byWidgetPredicate(
                (w) =>
                    w is TextField && w.keyboardType == TextInputType.datetime,
              )
              .first;
      await t.enterText(time, '07:30');
      await t.pumpAndSettle();
      await t.ensureVisible(yes);
      await t.pumpAndSettle();
      for (final (button, expected) in [(yes, true), (no, false)]) {
        await tap(button);
        expect(
          (await db.select(db.taskEntries).getSingle()).checkboxValue,
          expected,
        );
        expect(t.widget<TextField>(time).controller!.text, '07:30');
        await tap(find.text('Rückgängig'));
        expect(
          (await db.select(db.taskEntries).getSingle()).checkboxValue,
          isNull,
        );
        expect(drafts.drafts.values.single.text, '07:30');
        expect(await db.select(db.taskEntryValues).get(), isEmpty);
      }
      t.view.physicalSize = const Size(320, 720);
      t.platformDispatcher.textScaleFactorTestValue = 1.5;
      await t.pumpAndSettle();
      await t.ensureVisible(yes);
      await t.pumpAndSettle();
      expect(yes.hitTestable(), findsOneWidget);
      expect(no.hitTestable(), findsOneWidget);
      expect(find.text('Zähne putzen'), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
      drafts.dispose();
      final close = db.close();
      await t.pump(const Duration(seconds: 1));
      await close;
    },
  );
}
