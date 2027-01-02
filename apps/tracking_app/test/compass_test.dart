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

  testWidgets('Kaltstart mit zunächst unbekannter Bildschirmgröße', (t) async {
    final store = LocalStore(sqlite3.openInMemory());
    addTearDown(store.db.dispose);
    final d = Diary(store);
    Widget screen(Size size) => MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(size: size),
        child: Scaffold(body: WorkoutTrackingView(diary: d)),
      ),
    );
    await t.pumpWidget(screen(Size.zero));
    expect(t.takeException(), isNull);
    await t.pumpWidget(screen(const Size(411, 914)));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.byKey(const ValueKey('compass.center')), findsOneWidget);
  });

  testWidgets(
    'Die Mitte öffnet den ältesten Bereich und führt je eine Ebene zurück',
    (t) async {
      await init(t);
      final hub = find.byKey(const ValueKey('compass.center'));
      Finder inHub(String value) =>
          find.descendant(of: hub, matching: find.text(value));
      expect(inHub('Ziehen'), findsOneWidget);
      expect(inHub('18'), findsOneWidget);
      await t.tap(hub);
      await t.pumpAndSettle();
      expect(inHub('Vertikal'), findsOneWidget);
      expect(inHub('26'), findsOneWidget);
      await tap(t, 'VERTIKAL');
      expect(inHub('Einarmig'), findsOneWidget);
      expect(inHub('47'), findsOneWidget);
      await tap(t, 'BEIDARMIG');
      expect(inHub('Beidarmig'), findsOneWidget);
      await tap(t, 'Sätze');
      expect(inHub('4'), findsOneWidget);
      await t.tap(hub);
      await t.pumpAndSettle();
      expect(find.text('BEIDARMIG'), findsOneWidget);
      await tap(t, 'Zurück');
      expect(find.text('HORIZONTAL'), findsOneWidget);
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('DRÜCKEN'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Gleiche Satzsummen haben keinen Favoriten, fehlende Angaben bleiben offen',
    (t) async {
      await init(t);
      await tap(t, 'ZIEHEN');
      await tap(t, 'VERTIKAL');
      await tap(t, 'Sätze');
      await tap(t, '30 Tage');
      await tap(t, 'Letzte 7 Tage');
      expect(find.text('Gleichauf'), findsOneWidget);
      expect(find.text('Gleiche Werte'), findsOneWidget);
      await tap(t, 'Zurück');
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('compass.segment.pull_1')),
          matching: find.text('–'),
        ),
        findsOneWidget,
      );
      await tap(t, 'Zuletzt');
      expect(find.text('Gesamt'), findsWidgets);
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets(
    'Ziehen → Vertikal → Einarmig öffnet exakt gefilterte Übungen und aktualisiert die Satzsumme',
    (t) async {
      final store = await init(t);
      await tap(t, 'ZIEHEN');
      await tap(t, 'VERTIKAL');
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('compass.segment.oneArm')),
          matching: find.text('47 Tage'),
        ),
        findsOneWidget,
      );
      expect(find.byTooltip('Übungen anzeigen').hitTestable(), findsOneWidget);
      await tap(t, 'EINARMIG');
      await tap(t, 'Sätze');
      expect(find.text('0 Sätze'), findsWidgets);
      expect(find.text('4 Sätze'), findsWidgets);
      expect(find.byTooltip('Übungen anzeigen').hitTestable(), findsOneWidget);
      await t.tap(find.byTooltip('Übungen anzeigen'));
      await t.pumpAndSettle();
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
      expect(find.text('EINARMIG'), findsOneWidget);
      await tap(t, 'Zurück');
      expect(find.text('HORIZONTAL'), findsWidgets);
      await tap(t, 'Zurück');
      expect(find.text('DRÜCKEN'), findsWidgets);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Schmaler Kompass, Zeitraum und Filter übernehmen die Ausführung',
    (t) async {
      final store = await init(t, width: 320, scale: 1.5);
      await tap(t, 'Sätze');
      await tap(t, 'ZIEHEN');
      await tap(t, 'VERTIKAL');
      await tap(t, 'EINARMIG');
      await tap(t, '30 Tage');
      await tap(t, 'Letzte 90 Tage');
      expect(find.text('2 Sätze'), findsWidgets);
      await tap(t, 'Zuletzt');
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('compass.segment.oneArm')),
          matching: find.text('47 Tage'),
        ),
        findsOneWidget,
      );
      await t.tap(find.byTooltip('Übungen anzeigen'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Übung erstellen'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).first, 'Zug links');
      await tap(t, 'Übung speichern');
      expect(store.load().exercises.last.execution, 'uni');
      expect(store.load().exercises.last.moves, ['pull.vertical']);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Muskelvergleich übernimmt die Gruppe des Rings, auch bei großer Schrift',
    (t) async {
      await init(t, width: 320, scale: 1.5);
      await tap(t, 'Muskeln');
      final hub = find.byKey(const ValueKey('compass.center'));
      final label = find.descendant(of: hub, matching: find.byType(Text)).first;
      final muscle = t.widget<Text>(label).data!;
      expect(muscle, 'Oberkörper');
      await tap(t, 'Liste');
      await tap(t, muscle);
      expect(find.text('BRUST'), findsOneWidget);
      await tap(t, 'Zurück');
      await tap(t, 'UNTERKÖRPER');
      for (final k in compassCatalog.children('lower')) {
        expect(find.byKey(ValueKey('compass.segment.$k')), findsOneWidget);
      }
      await t.pumpWidget(const SizedBox());
    },
  );

  testWidgets('Kraft und Ziehen bleiben beim Tabwechsel aktiv', (t) async {
    await init(t);
    await tap(t, 'ZIEHEN');
    await tap(t, 'Trainingsart');
    await tap(t, 'KRAFT');
    expect(
      find.byKey(const ValueKey('compass.segment.expower')),
      findsOneWidget,
    );
    await tap(t, 'Muskeln');
    await tap(t, 'OBERKÖRPER');
    await tap(t, 'RÜCKEN');
    for (final key in [
      'move.pull',
      'body.upper',
      'body.back',
      'type.strength',
    ]) {
      expect(find.byKey(ValueKey('compass.path.$key')), findsOneWidget);
    }
    await tap(t, 'Trainingsart');
    await tap(t, 'EXPLOSIVKRAFT');
    expect(find.text('Keine eindeutige Zuordnung'), findsOneWidget);
    expect(find.textContaining('Übrige Filter'), findsNothing);
    await t.tap(find.byTooltip('Trainingsart zurücksetzen'));
    await t.pumpAndSettle();
    for (final key in ['move.pull', 'body.upper', 'body.back', 'type.all']) {
      expect(find.byKey(ValueKey('compass.path.$key')), findsOneWidget);
    }
    await t.tap(find.byTooltip('Alle Filter zurücksetzen'));
    await t.pumpAndSettle();
    await tap(t, 'Trainingsart');
    await tap(t, 'AUSDAUER');
    await tap(t, 'INTERVALLE');
    expect(
      find.byKey(const ValueKey('compass.segment.shortInt')),
      findsOneWidget,
    );
    await t.pumpWidget(const SizedBox());
  });
  testWidgets(
    'Pfad verkuerzen behaelt alle anderen Filter und unterscheidet fehlende Ziele',
    (t) async {
      await init(t);
      await tap(t, 'Trainingsart');
      await tap(t, 'KRAFT');
      expect(find.text('Kraftziel nicht erfasst'), findsOneWidget);
      expect(find.text('3 Übungen im Verlauf'), findsOneWidget);
      await tap(t, 'HYPERTROPHIE');
      await tap(t, 'Muskeln');
      await tap(t, 'OBERKÖRPER');
      expect(
        find.byKey(const ValueKey('compass.path.type.goal_0_4')),
        findsOneWidget,
      );
      await t.tap(find.byKey(const ValueKey('compass.path.type.strength')));
      await t.pumpAndSettle();
      expect(
        find.byKey(const ValueKey('compass.path.type.goal_0_4')),
        findsNothing,
      );
      expect(
        find.byKey(const ValueKey('compass.path.body.upper')),
        findsOneWidget,
      );
      expect(find.text('KRAFTZIELE'), findsOneWidget);
      expect(find.text('Kraftziel nicht erfasst'), findsOneWidget);
      await tap(t, '3 Übungen im Verlauf');
      expect(find.text('Latzug einarmig'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    },
  );
  testWidgets(
    'Schultern und Hypertrophie zeigen nur belegte Sätze und die Abdeckung der Kraftziele',
    (t) async {
      final store = LocalStore(sqlite3.openInMemory());
      addTearDown(store.db.dispose);
      t.view.physicalSize = const Size(411, 915);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final d = Diary(store);
      final now = DateTime.now();
      for (final x in [
        ('Belegt', 5, 3, true),
        ('Nur Kraft', 10, 4, false),
        ('Alt', 40, 2, false),
      ]) {
        d.saveSession(
          Session(
            dayKey(DateTime(now.year, now.month, now.day - x.$2)),
            finished: true,
            entries: [
              Activity(
                Exercise(
                  x.$1.toLowerCase().replaceAll(' ', ''),
                  x.$1,
                  areas: ['shoulders'],
                  types: ['strength'],
                  details: [if (x.$4) 'goal_0_4'],
                ),
                List.filled(x.$3, const Effort(counted: true)),
              ),
            ],
          ),
        );
      }
      await t.pumpWidget(TrackingApp(open: () async => store));
      await t.pumpAndSettle();
      for (final step in [
        'Muskeln',
        'OBERKÖRPER',
        'SCHULTERN',
        'Trainingsart',
        'KRAFT',
        'HYPERTROPHIE',
      ]) {
        await tap(t, step);
      }
      expect(find.text('1 von 3 Einträgen mit Kraftziel'), findsOneWidget);
      expect(find.text('1 Übung im Verlauf'), findsOneWidget);
      await tap(t, 'Sätze');
      expect(
        find.descendant(
          of: find.byKey(const ValueKey('compass.center')),
          matching: find.text('3'),
        ),
        findsOneWidget,
      );
      await tap(t, '1 von 2 Einträgen mit Kraftziel');
      expect(find.text('Nur Kraft'), findsOneWidget);
      expect(find.text('Alt'), findsNothing);
      expect(find.text('Belegt'), findsNothing);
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
    await tap(t, 'ZIEHEN');
    await tap(t, 'VERTIKAL');
    await tap(t, 'EINARMIG');
    await t.tap(find.byTooltip('Übungen anzeigen'));
    await t.pumpAndSettle();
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
    await tap(t, 'Sätze');
    expect(find.text('3 Sätze'), findsWidgets);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('Direktwahl und freie Reihenfolge führen zum einarmigen Latzug', (
    t,
  ) async {
    await init(t);
    await tap(t, 'Vertikal ziehen · Einarmig');
    expect(find.text('Latzug einarmig'), findsOneWidget);
    expect(find.text('Klimmzug'), findsNothing);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    await tap(t, 'ZIEHEN');
    await tap(t, 'Arme');
    await tap(t, 'EINARMIG');
    await tap(t, 'VERTIKAL');
    await t.tap(find.byTooltip('Übungen anzeigen'));
    await t.pumpAndSettle();
    expect(find.text('Latzug einarmig'), findsOneWidget);
    expect(find.text('Klimmzug'), findsNothing);
    await t.pumpWidget(const SizedBox());
  });
}
