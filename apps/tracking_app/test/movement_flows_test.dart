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
    double scale = 1,
    bool history = false,
  }) async {
    t.view.physicalSize = Size(scale > 1 ? 320 : 412, 860);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    final platform = t.binding.platformDispatcher;
    platform.textScaleFactorTestValue = scale;
    addTearDown(platform.clearTextScaleFactorTestValue);
    final store = LocalStore(sqlite3.openInMemory());
    addTearDown(store.db.dispose);
    if (history) {
      final d = Diary(store);
      d.saveSession(
        Session(
          dayKey(DateTime.now()),
          finished: true,
          entries: [
            for (final e in [
              library.first,
              library.firstWhere((e) => e.name == 'Schulterdrücken'),
              Exercise(newId(), 'Alte Übung', moves: ['push']),
            ])
              Activity(e, [const Effort(reps: 12, kg: 15)]),
          ],
        ),
      );
    }
    await t.pumpWidget(TrackingApp(open: () async => store));
    await t.pumpAndSettle();
    return store;
  }

  testWidgets(
    'Im Training vertikal ziehen, eigene Übung mit Filter anlegen und sofort erfassen',
    (t) async {
      final store = await init(t);
      await tap(t, 'Training');
      await tap(t, 'Übung hinzufügen');
      await tap(t, 'Ziehen');
      expect(find.text('Vertikal'), findsOneWidget);
      await tap(t, 'Vertikal');
      expect(find.text('Latzug'), findsOneWidget);
      expect(find.text('Klimmzug'), findsOneWidget);
      expect(find.text('Rudern am Kabel'), findsNothing);
      await tap(t, 'Eigene Übung erstellen');
      await t.enterText(find.byType(TextFormField).first, 'Zug am Band');
      await tap(t, 'Übung speichern');
      expect(store.load().exercises.last.moves, ['pull.vertical']);
      await tap(t, 'Eintrag bestätigen');
      expect(store.load().draft!.entries.single.exercise.moves, [
        'pull.vertical',
      ]);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Bibliothek, Filterwechsel und Toolbar-Plus übernehmen die richtige Richtung',
    (t) async {
      final store = await init(t);
      await tap(t, 'Übungen');
      await tap(t, 'Drücken');
      await tap(t, 'Horizontal');
      expect(find.text('Bankdrücken'), findsOneWidget);
      expect(find.text('Schulterdrücken'), findsNothing);
      await tap(t, 'Alle');
      expect(find.text('Schulterdrücken'), findsOneWidget);
      await tap(t, 'Vertikal');
      await t.tap(find.byTooltip('Übung erstellen'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).first, 'Kombination');
      await tap(t, 'Weitere Bewegung');
      await tap(t, 'Ziehen');
      await t.tap(find.text('Horizontal').last);
      await t.pumpAndSettle();
      await tap(t, 'Übung speichern');
      expect(store.load().exercises.last.moves, [
        'push.vertical',
        'pull.horizontal',
      ]);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Überblick trennt Richtungen und offene Übungen im selben Training',
    (t) async {
      await init(t, history: true);
      await t.tap(find.byTooltip('Weitere Auswertungen'));
      await t.pumpAndSettle();
      await tap(t, 'Drücken');
      await tap(t, 'Horizontal');
      expect(find.text('Bankdrücken'), findsOneWidget);
      expect(find.textContaining('Alte Übung'), findsNothing);
      await tap(t, 'Offen');
      expect(find.text('Alte Übung'), findsOneWidget);
      await tap(t, 'Vertikal');
      expect(find.text('Schulterdrücken'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Schmaler Bildschirm mit großer Schrift und neue Übung ohne Vorgaben',
    (t) async {
      final store = await init(t, scale: 2);
      await tap(t, 'Übungen');
      await tap(t, 'Ziehen');
      await tap(t, 'Vertikal');
      await tap(t, 'Ziehen');
      await t.tap(find.byTooltip('Übung erstellen'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).first, 'Wanddrücken');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      await tap(t, 'Drücken');
      await tap(t, 'Horizontal');
      await tap(t, 'Übung speichern');
      expect(store.load().exercises.last.moves, ['push.horizontal']);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Mit Tastatur sind passende Treffer sichtbar und nach dem Leeren bleibt die Auswahl',
    (t) async {
      await init(t);
      await tap(t, 'Übungen');
      await tap(t, 'Ziehen');
      await tap(t, 'Vertikal');
      t.view.viewInsets = const FakeViewPadding(bottom: 320);
      addTearDown(t.view.resetViewInsets);
      await t.enterText(find.byType(TextField).first, 'rücken');
      await t.pumpAndSettle();
      expect(find.text('Klimmzug').hitTestable(), findsOneWidget);
      expect(find.text('Latzug').hitTestable(), findsOneWidget);
      expect(find.text('Rudern am Kabel'), findsNothing);
      await t.tap(find.byTooltip('Suche löschen'));
      t.view.resetViewInsets();
      await t.pumpAndSettle();
      expect(find.text('Vertikal'), findsOneWidget);
      expect(find.text('Klimmzug'), findsOneWidget);
      expect(find.text('Rudern am Kabel'), findsNothing);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Core lässt sich bis zur Antirotation präzisieren, nur der Name bleibt möglich',
    (t) async {
      final store = await init(t);
      await tap(t, 'Übungen');
      await t.tap(find.byTooltip('Übung erstellen'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).first, 'Pallof Press');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      await tap(t, 'Core');
      await tap(t, 'Stabilisieren');
      await tap(t, 'Antirotation');
      await tap(t, 'Übung speichern');
      expect(store.load().exercises.last.moves, ['core.resist.rotation']);
      await t.tap(find.byTooltip('Übung erstellen'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).first, 'Freie Variante');
      await tap(t, 'Übung speichern');
      expect(store.load().exercises.last.moves, isEmpty);
      await t.pumpWidget(const SizedBox());
    },
  );
}
