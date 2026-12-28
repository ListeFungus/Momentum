import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workout_tracking/workout_tracking.dart';

class MemoryStore implements WorkoutStore {
  Journal saved = Journal();
  Journal? prior;
  bool fail = false;
  @override
  Journal load() => saved;
  @override
  void save(WorkoutRecord record) {
    if (fail) throw StateError('full');
    saved = Journal({...saved.records, record.key: record});
  }

  @override
  void replace(Journal data) {
    prior = saved;
    saved = data;
  }

  @override
  Journal? previous() => prior;
  @override
  bool get hasPrevious => prior != null;
  @override
  Future<bool> exportBytes(Uint8List bytes) async => true;
  @override
  Future<Uint8List?> importBytes() async => null;
}

void main() {
  final calf = library.firstWhere((e) => e.name == 'Wadendehnung');
  final lift = library.firstWhere((e) => e.name == 'Wadenheben');
  Activity act(Exercise e, String side) =>
      Activity(e, [Effort(side: side), Effort(side: side)]);
  test(
    'Keine Doppelzählung, Entwürfe, rechts gedehnt und rechts gekräftigt getrennt',
    () {
      final d = Diary(MemoryStore());
      for (final a in [
        Session(
          '2026-04-04',
          finished: true,
          entries: [act(calf, 'both'), act(calf, 'left')],
        ),
        Session('2026-04-04', finished: true, entries: [act(calf, 'left')]),
        Session('2026-04-19', finished: true, entries: [act(lift, 'right')]),
        Session(
          '2026-04-21',
          finished: true,
          entries: [act(calf, ''), act(lift, 'right')],
        ),
        Session('2026-04-25', entries: [act(calf, 'right')]),
      ]) {
        d.saveSession(a);
      }
      expect(recency(d.data, Group.area).single.days.length, 3);
      expect(
        recency(d.data, Group.area, type: 'stretch').single.hits.first.day,
        '2026-04-21',
      );
      expect(
        recency(d.data, Group.area, type: 'stretch', side: 'right').single.days,
        {'2026-04-04'},
      );
      expect(
        recency(
          d.data,
          Group.area,
          type: 'strength',
          side: 'right',
        ).single.days.length,
        2,
      );
      expect(recency(d.data, Group.kind).first.days.length, 2);
      expect(ageOf('2026-03-28', DateTime(2026, 3, 30)), 2);
    },
  );
  test(
    'Vorlagenänderung und Löschung ändern keine historische Durchführung',
    () {
      final d = Diary(MemoryStore());
      final e = Exercise(newId(), 'Sonderform', moves: ['pull']);
      d.saveExercise(e);
      final s = Session(
        '2026-04-02',
        entries: [act(e, 'left')],
        finished: true,
        note: 'ö✓',
      );
      d.saveSession(s);
      d.saveExercise(Exercise(e.id, 'Neue Form', revision: 2));
      d.removeExercise(e.id);
      final after = Journal.restore(d.data.backup());
      expect(after.exercises.any((x) => x.id == e.id), isFalse);
      expect(after.history.single.entries.single.exercise.name, 'Sonderform');
      expect(recency(after, Group.movement).single.label, 'Ziehen');
      expect(after.history.single.note, 'ö✓');
      expect(utf8.decode(after.backup()), utf8.decode(d.data.backup()));
      expect(after.records['e.${e.id}']!.revision, 3);
    },
  );
  test(
    'Abbruch bei fehlerhafter Sicherung, doppelten IDs und fehlerhafter Eingabe',
    () {
      final d = Diary(MemoryStore());
      d.saveSession(Session('2026-01-01'));
      final bytes = d.data.backup();
      bytes[20] ^= 1;
      expect(() => Journal.restore(bytes), throwsFormatException);
      expect(() => Journal.restore([1, 2]), throwsFormatException);
      final row = d.data.records.values.first.toJson();
      expect(() => Journal.fromRows([row, row]), throwsFormatException);
      expect(() => d.saveSession(Session('2026-02-02')), throwsFormatException);
      expect(
        () => d.saveSession(
          Session('2026-02-31', finished: true, entries: [act(calf, '')]),
        ),
        throwsFormatException,
      );
      expect(
        () => d.saveSession(Session('2026-03-01', finished: true)),
        throwsFormatException,
      );
      expect(
        () => d.saveSession(
          Session(
            '2026-03-01',
            finished: true,
            entries: [
              Activity(calf, [const Effort(reps: -2)]),
            ],
          ),
        ),
        throwsFormatException,
      );
    },
  );
  test('Fehler beim Schreiben lässt Speicher und Anzeige unverändert', () {
    final store = MemoryStore()..fail = true;
    final d = Diary(store);
    expect(() => d.saveExercise(calf), throwsStateError);
    expect(d.data.records, isEmpty);
    expect(store.load().records, isEmpty);
  });
  testWidgets(
    'Eingebettet ohne zweiten Navigator, Theme und Training mit Wiederholung',
    (t) async {
      final store = MemoryStore();
      final d = Diary(store);
      await t.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorSchemeSeed: Colors.orange),
          home: Scaffold(body: WorkoutTrackingView(diary: d)),
        ),
      );
      expect(find.byType(Navigator), findsOneWidget);
      expect(find.byType(Scaffold), findsOneWidget);
      expect(
        Theme.of(
          t.element(find.byType(WorkoutTrackingView)),
        ).colorScheme.primary,
        ThemeData(colorSchemeSeed: Colors.orange).colorScheme.primary,
      );
      await t.tap(find.byTooltip('Weitere Auswertungen'));
      await t.pumpAndSettle();
      await t.tap(find.text('Bankdrücken'));
      await t.pumpAndSettle();
      await t.tap(find.text('Eintragen'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).first, '42,5');
      await t.enterText(find.byType(TextFormField).last, '10');
      await t.tap(find.text('Eintrag bestätigen'));
      await t.pumpAndSettle();
      expect(Diary(store).data.draft!.entries.single.sets.single.kg, 42.5);
      await t.tap(find.text('Wie zuletzt'));
      await t.pumpAndSettle();
      expect(d.data.draft!.count, 2);
      await t.tap(find.text('Training abschließen'));
      await t.pumpAndSettle();
      expect(d.data.draft, isNull);
      expect(d.data.history.single.count, 2);
      expect(find.text('Drücken'), findsWidgets);
      await t.pumpWidget(const SizedBox());
    },
  );
}
