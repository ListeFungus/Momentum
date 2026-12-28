import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' hide Session;
import 'package:tracking_app/local_store.dart';
import 'package:tracking_app/main.dart';
import 'package:workout_tracking/workout_tracking.dart';

void main() {
  testWidgets('Große Schrift, Filter, Übungen und Verlauf mit 320 dp', (
    t,
  ) async {
    t.view.physicalSize = const Size(320, 680);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final platform = t.binding.platformDispatcher;
    platform.textScaleFactorTestValue = 1.5;
    addTearDown(platform.clearTextScaleFactorTestValue);
    final store = LocalStore(sqlite3.openInMemory());
    addTearDown(store.db.dispose);
    final d = Diary(store);
    for (int i = 1; i <= 5; i++) {
      final s = Session(
        dayKey(DateTime.now().subtract(Duration(days: i))),
        finished: true,
        entries: [
          Activity(library[i], [const Effort(reps: 12, kg: 45)]),
          Activity(library.firstWhere((e) => e.name == 'Wadendehnung'), [
            const Effort(seconds: 30, side: 'left'),
          ]),
        ],
      );
      d.saveSession(s);
    }
    await t.pumpWidget(TrackingApp(open: () async => store));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Weitere Auswertungen'));
    await t.pumpAndSettle();
    expect(find.text('Am längsten her'), findsOneWidget);
    await t.tap(find.text('Muskeln'));
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Filtern'));
    await t.pumpAndSettle();
    await t.tap(find.text('Links'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Dehnen'));
    await t.pumpAndSettle();
    await t.tap(find.text('Dehnen'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Anzeigen'));
    await t.pumpAndSettle();
    await t.tap(find.text('Anzeigen'));
    await t.pumpAndSettle();
    expect(find.text('Dehnen · Links'), findsOneWidget);
    await t.drag(find.byType(CustomScrollView).first, const Offset(0, -370));
    await t.pumpAndSettle();
    expect(find.text('Waden'), findsOneWidget);
    await t.tap(find.text('Waden'));
    await t.pumpAndSettle();
    expect(find.text('Wadendehnung'), findsWidgets);
    expect(find.textContaining('Rudern am Kabel'), findsNothing);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.text('Verlauf').last);
    await t.pumpAndSettle();
    await t.tap(find.byType(ListTile).first);
    await t.pumpAndSettle();
    expect(find.text('Training bearbeiten'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await t.tap(find.text('Übungen').last);
    await t.pumpAndSettle();
    await t.tap(find.byTooltip('Datensicherung'));
    await t.pumpAndSettle();
    expect(find.text('Auf diesem Gerät'), findsOneWidget);
    await t.scrollUntilVisible(
      find.text('Sicherung speichern'),
      240,
      scrollable: find.byType(Scrollable).first,
    );
    await t.pumpAndSettle();
    expect(find.text('Sicherung speichern'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });
  test('Änderungen bauen auf der aktuellen Vorlagenrevision auf', () {
    final store = LocalStore(sqlite3.openInMemory());
    addTearDown(store.db.dispose);
    final d = Diary(store);
    final first = library.first;
    d.saveExercise(Exercise(first.id, 'Bankdrücken eng'));
    expect(d.data.exercises.first.revision, first.revision + 1);
    d.saveExercise(Exercise(first.id, 'Bankdrücken breit'));
    expect(store.load().exercises.first.revision, first.revision + 2);
    d.removeExercise(first.id);
    expect(store.load().exercises.first.id, isNot(first.id));
  });
}
