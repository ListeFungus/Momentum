import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' hide Session;
import 'package:tracking_app/local_store.dart';
import 'package:tracking_app/main.dart';
import 'package:workout_tracking/workout_tracking.dart';

void main() {
  Future<void> tap(WidgetTester t, String label) async {
    final target = find.text(label).first;
    await t.ensureVisible(target);
    await t.pumpAndSettle();
    await t.tap(target);
    await t.pumpAndSettle();
  }

  Future<LocalStore> init(
    WidgetTester t, {
    double width = 390,
    double scale = 1,
  }) async {
    t.view.physicalSize = Size(width, width < 350 ? 680 : 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final platform = t.binding.platformDispatcher;
    platform.textScaleFactorTestValue = scale;
    addTearDown(platform.clearTextScaleFactorTestValue);
    final store = LocalStore(sqlite3.openInMemory());
    addTearDown(store.db.dispose);
    final d = Diary(store);
    final now = DateTime.now();
    for (final x in [
      ('pulldown_uni', 47, 2),
      ('pulldown', 26, 4),
      ('row', 18, 3),
    ]) {
      d.saveSession(
        Session(
          dayKey(DateTime(now.year, now.month, now.day - x.$2)),
          finished: true,
          entries: [
            Activity(
              library.firstWhere((e) => e.id == 'library.${x.$1}'),
              List.filled(x.$3, const Effort(reps: 8)),
            ),
          ],
        ),
      );
    }
    await t.pumpWidget(TrackingApp(open: () async => store));
    await t.pumpAndSettle();
    return store;
  }

  testWidgets(
    'Ziehen → Vertikal → Unilateral öffnet exakt gefilterte Übungen und aktualisiert die Satzsumme',
    (t) async {
      final store = await init(t);
      await tap(t, 'Ziehen');
      await tap(t, 'Vertikal');
      expect(find.text('47 Tage'), findsOneWidget);
      expect(find.text('Übungen anzeigen'), findsNothing);
      await tap(t, 'Unilateral');
      await tap(t, 'Häufigkeit');
      expect(find.text('0 Sätze'), findsWidgets);
      expect(find.text('4 Sätze'), findsWidgets);
      expect(find.text('Übungen anzeigen').hitTestable(), findsOneWidget);
      await tap(t, 'Übungen anzeigen');
      expect(find.text('Klimmzug'), findsNothing);
      await tap(t, 'Latzug einarmig');
      await tap(t, 'Eintragen');
      await tap(t, 'Eintrag bestätigen');
      await tap(t, 'Wie zuletzt');
      await tap(t, 'Wie zuletzt');
      await tap(t, 'Training abschließen');
      expect(store.load().history.first.count, 3);
      expect(find.text('3 Sätze'), findsWidgets);
      expect(find.text('7 Sätze'), findsWidgets);
      await tap(t, 'Zurück');
      expect(find.text('Horizontal'), findsWidgets);
      await tap(t, 'Zurück');
      expect(find.text('Drücken'), findsWidgets);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Schmaler Kompass, Zeitraum und Filter übernehmen die Ausführung',
    (t) async {
      final store = await init(t, width: 320, scale: 1.5);
      await tap(t, 'Häufigkeit');
      await tap(t, 'Ziehen');
      await tap(t, 'Vertikal');
      await tap(t, 'Unilateral');
      await tap(t, '30 Tage ⌄');
      await tap(t, 'Letzte 90 Tage');
      expect(find.text('2 Sätze'), findsWidgets);
      await tap(t, 'Zuletzt');
      expect(find.text('47 Tage'), findsOneWidget);
      await tap(t, 'Übungen anzeigen');
      await t.tap(find.byTooltip('Übung erstellen'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).first, 'Zug links');
      await tap(t, 'Übung speichern');
      expect(store.load().exercises.last.execution, 'uni');
      expect(store.load().exercises.last.moves, ['pull.vertical']);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets('Bildauswahl und kombinierte Filter', (t) async {
    await init(t);
    await tap(t, 'Übungen');
    await t.tap(find.byTooltip('Bildauswahl'));
    await t.pumpAndSettle();
    await tap(t, 'Ziehen');
    await tap(t, 'Vertikal');
    await t.tap(find.byTooltip('Alle Filter'));
    await t.pumpAndSettle();
    await tap(t, 'Unilateral');
    await tap(t, 'Rücken');
    await tap(t, '1 Übung anzeigen');
    expect(find.text('Latzug einarmig'), findsOneWidget);
    expect(find.text('Klimmzug'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
  testWidgets('Sätze ohne weitere Messwerte direkt erfassen', (t) async {
    final store = await init(t);
    await tap(t, 'Ziehen');
    await tap(t, 'Vertikal');
    await tap(t, 'Unilateral');
    await tap(t, 'Übungen anzeigen');
    await tap(t, 'Latzug einarmig');
    for (int i = 0; i < 3; i++) {
      final target = find.byTooltip('Satz ohne Messwerte hinzufügen');
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.tap(target);
      await t.pumpAndSettle();
    }
    expect(
      store.load().draft!.entries.single.sets.where((e) => e.isSet).length,
      3,
    );
    await tap(t, 'Training abschließen');
    await tap(t, 'Häufigkeit');
    expect(find.text('3 Sätze'), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Direktwahl und freie Reihenfolge führen zum einarmigen Latzug', (
    t,
  ) async {
    await init(t);
    await tap(t, 'Ziehen › Vertikal · Einarmig');
    expect(find.text('Latzug einarmig'), findsOneWidget);
    expect(find.text('Klimmzug'), findsNothing);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await tap(t, 'Ziehen');
    await tap(t, 'Nach Armzahl');
    await tap(t, 'Unilateral');
    await tap(t, 'Vertikal');
    await tap(t, 'Übungen anzeigen');
    expect(find.text('Latzug einarmig'), findsOneWidget);
    expect(find.text('Klimmzug'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
}
