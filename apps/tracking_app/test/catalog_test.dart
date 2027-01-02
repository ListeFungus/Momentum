import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' hide Session;
import 'package:tracking_app/local_store.dart';
import 'package:tracking_app/main.dart';
import 'package:workout_tracking/workout_tracking.dart';

void main() {
  final c = compassCatalog;
  const start = CompassPath();
  test(
    'Alle sechs Reihenfolgen filtern dieselbe Durchführung und zählen mehrfach markierte Sätze einmal',
    () {
      final record = Exercise(
        'rowX',
        'Rudern',
        moves: ['pull.horizontal'],
        areas: ['shoulders'],
        types: ['strength'],
        details: ['expower', 'goal_0_1'],
      );
      final now = DateTime(2026, 12, 31);
      final s = Session(
        dayKey(now),
        finished: true,
        entries: [
          Activity(record, [const Effort(counted: true)]),
          Activity(
            Exercise(
              'other',
              'Rudern',
              moves: ['pull.horizontal'],
              types: ['strength'],
              details: ['expower'],
            ),
            [const Effort(counted: true)],
          ),
          Activity(
            Exercise(
              'other2',
              'Kreisen',
              areas: ['shoulders'],
              types: ['mobility'],
            ),
            [const Effort(counted: true)],
          ),
        ],
      );
      final data = Journal().update('s.${s.id}', s);
      for (final a in CompassNavigation.tabs) {
        for (final b in CompassNavigation.tabs.where((v) => v != a)) {
          final nav = CompassNavigation();
          for (final tab in [
            a,
            b,
            CompassNavigation.tabs.singleWhere((v) => v != a && v != b),
          ]) {
            nav.tab = tab;
            switch (tab) {
              case 'body':
                nav.pick('upper');
                nav.pick('shoulders');
              case 'move':
                nav.pick('pull');
              case 'type':
                nav.pick('strength');
                nav.pick('expower');
            }
          }
          expect(nav.keys(), [
            'pull',
            'upper',
            'shoulders',
            'strength',
            'expower',
          ]);
          expect(nav.filter.evaluate(data, now).sets, 1);
          nav.tab = 'type';
          nav.back();
          expect(nav.local.ring, 'goal_0');
          expect(nav.filter.evaluate(data, now).sets, 1);
          nav.clear('body');
          expect(nav.filter.evaluate(data, now).sets, 2);
          nav.back();
          expect(nav.keys(), ['pull']);
          nav.jump('shortInt');
          expect(nav.keys(), ['pull', 'endurance', 'interval', 'shortInt']);
          expect(nav.filter.evaluate(data, now).last, isNull);
        }
      }
    },
  );
  test('Suchsprünge und Rückweg behalten die anderen Filter', () {
    final nav =
        CompassNavigation()
          ..jump('shoulders')
          ..jump('goal_0_3');
    expect(nav.keys(), ['upper', 'shoulders', 'strength', 'goal_0_3']);
    nav.back();
    expect(nav.at('type').ring, 'goal_0');
    nav.back();
    expect(nav.keys(), ['upper', 'shoulders']);
    for (final k in c.nodes.keys) {
      nav.jump(k);
      final children = c.children(nav.local.ring);
      if (children.isEmpty ||
          nav.local.selected.isNotEmpty &&
              !children.contains(nav.local.selected)) {
        fail('Ungültiger Sprung $k');
      }
    }
  });
  Exercise seed(String id) => library.firstWhere((e) => e.id == 'library.$id');
  test(
    'Alle Katalogpfade sind durchsuchbar und enden auf bedienbaren Ringen',
    () {
      expect(c.nodes.length, 1535);
      expect(c.edges.length, 426);
      expect(c.paths.keys.toSet(), c.nodes.keys.toSet());
      expect(c.search('soleus'), contains('m2660'));
      expect(c.search('WA02'), contains('m2660'));
      expect(c.search('BWS'), contains('R12'));
      for (final k in c.nodes.keys) {
        final p = start.jump(k);
        final items = c.children(p.ring);
        if (items.isEmpty || items.length > 8) fail('Ungültiger Ring für $k');
        if (p.selected.isNotEmpty && !items.contains(p.selected)) {
          fail('Auswahl $k fehlt');
        }
        for (final id in items) {
          final next = p.pick(id);
          if (c.children(next.ring).isEmpty) fail('Sackgasse $k → $id');
        }
      }
      for (final id in c.starts.keys) {
        final t = start.home('type').pick(id);
        expect(t.home('body').type, id);
        expect(t.home('move').type, id);
        expect(t.removeType().type, isNull);
      }
      for (final k in c.nodes.keys.where((id) => id.startsWith('kurs'))) {
        final p = start.course(k);
        expect(c.children(p.ring), contains(p.selected));
      }
    },
  );
  test('Trainingsart, BWS und Kraftaufgabe sind unabhängig', () {
    final body = start
        .home('type')
        .pick('stretch')
        .pick('lower')
        .pick('calves');
    expect(body.filter.matches(seed('calfstretch')), isTrue);
    expect(body.filter.matches(seed('calf')), isFalse);
    expect(
      body.pick('m2656').pick('m2660').filter.matches(seed('calfstretch')),
      isFalse,
    );
    final triceps = start
        .home('type')
        .pick('strength')
        .home('body')
        .pick('upper')
        .pick('triceps');
    expect(triceps.ring, 'role');
    expect(triceps.pick('iso').filter.matches(seed('triceps')), isTrue);
    expect(
      triceps
          .pick('compound')
          .compare('joints')
          .pick('multi')
          .filter
          .matches(seed('bench')),
      isTrue,
    );
    expect(triceps.pick('iso').filter.matches(seed('bench')), isFalse);
    final bws = seed('tspine');
    expect(
      start
          .pick('coreMove')
          .pick('active')
          .pick('active_1')
          .pick('bws')
          .filter
          .matches(bws),
      isTrue,
    );
    expect(
      start
          .home('type')
          .pick('mobility')
          .pick('shaft')
          .pick('spineSites')
          .pick('R12')
          .pick('R12_0')
          .pick('active_1')
          .filter
          .matches(bws),
      isTrue,
    );
    expect(
      start
          .pick('coreMove')
          .pick('resist')
          .pick('resist_1')
          .filter
          .matches(bws),
      isFalse,
    );
    final pull = start.pick('pull');
    final fromCourse = start.course('kurs10').filter;
    final other = pull.compare('arms').pick('oneArm').pick('pull_0').filter;
    expect(library.where(fromCourse.matches), [seed('pulldown_uni')]);
    expect(library.where(other.matches), [seed('pulldown_uni')]);
    expect(pull.compare('work').pick('static').pick('over').ring, 'over');
  });
  test('Satzseite, anatomische Tiefe und echte Altdaten bleiben getrennt', () {
    final old = Exercise(
      'library.triceps',
      'Trizepsstrecken',
      areas: ['triceps'],
    );
    final exact = Exercise('exact', 'Wade', details: ['m2660', 'yield']);
    final session = Session(
      '2026-12-29',
      finished: true,
      entries: [
        Activity(old, [const Effort(reps: 12)]),
        Activity(exact, [
          const Effort(counted: true, side: 'left'),
          const Effort(counted: true, side: 'right'),
        ]),
      ],
    );
    final saved = Journal().update('s.${session.id}', session);
    final loaded = Journal.restore(saved.backup());
    final now = DateTime(2026, 12, 29);
    int sets(List<String> keys) =>
        WorkoutFilter(criteria: keys).evaluate(loaded, now).sets;
    expect(sets(['calves', 'm2656']), 2);
    expect(sets(['calves', 'm2657']), 0);
    expect(sets(['m2660', 'static', 'side_0']), 1);
    expect(sets(['triceps', 'iso']), 0);
    expect(sets(['triceps']), 1);
    expect(loaded.backup(), saved.backup());
    final payload = jsonDecode(
      jsonDecode(utf8.decode(saved.backup()))['payload'],
    );
    expect(payload['version'], 3);
    expect(
      () => Exercise.read({
        ...old.toJson(),
        'classificationV1': ['bad'],
      }),
      throwsFormatException,
    );
    expect(() => Exercise('x', 'X', details: ['body']), throwsFormatException);
  });
  testWidgets(
    'Dehnen bis Soleus, leere Trefferliste und neue Übung mit exakten Filtern',
    (t) async {
      t.view.physicalSize = const Size(360, 820);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      final store = LocalStore(sqlite3.openInMemory());
      addTearDown(store.db.dispose);
      await t.pumpWidget(TrackingApp(open: () async => store));
      await t.pumpAndSettle();
      Future<void> tap(String text) async {
        final f = find.text(text).first;
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      for (final label in [
        'Trainingsart',
        'DEHNEN',
        'Muskeln',
        'UNTERKÖRPER',
        'WADEN',
        'WADENTRIZEPS',
        'SOLEUS',
      ]) {
        await tap(label);
      }
      expect(find.text('Kein gemeinsamer Eintrag'), findsOneWidget);
      await t.tap(find.byTooltip('Übungen anzeigen'));
      await t.pumpAndSettle();
      expect(find.text('Wadendehnung'), findsNothing);
      await t.tap(find.byTooltip('Übung erstellen'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField).first, 'Meine Dehnung');
      await tap('Übung speichern');
      final e = store.load().exercises.last;
      expect(e.types, ['stretch']);
      expect(e.areas, ['calves']);
      expect(e.details, ['m2660']);
      expect(store.load().draft!.entries.single.exercise.details, ['m2660']);
      await t.pumpWidget(const SizedBox());
    },
  );
}
