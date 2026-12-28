import 'package:flutter_test/flutter_test.dart';
import 'package:workout_tracking/model.dart';

void main() {
  test(
    'Vorlagen unterstützen Oberbegriff, Richtung und die Suche in beiden Wortfolgen',
    () {
      List<String> find(String move, [String query = '']) => [
        for (final e in library)
          if (e.matchesSearch(query, movement: move)) e.name,
      ];
      expect(find('push'), [
        'Bankdrücken',
        'Liegestütz',
        'Schulterdrücken',
        'Schulterdrücken einarmig',
      ]);
      expect(find('push.horizontal'), ['Bankdrücken', 'Liegestütz']);
      expect(find('push.vertical'), [
        'Schulterdrücken',
        'Schulterdrücken einarmig',
      ]);
      expect(find('pull.horizontal'), ['Rudern am Kabel', 'Rudern einarmig']);
      expect(find('pull.vertical'), ['Klimmzug', 'Latzug', 'Latzug einarmig']);
      expect(find('', 'vertikal ziehen'), find('pull.vertical'));
      expect(find('', 'Druecken horizontal'), find('push.horizontal'));
      expect(find('push', 'vertikal schulter'), find('push.vertical'));
      expect(find('core.resist'), ['Unterarmstütz', 'Seitstütz']);
      expect(find('core.move.extension'), ['BWS strecken']);
      expect(find('squat.lunge'), ['Ausfallschritt']);
      expect(find('hinge.hip'), ['Kreuzheben']);
      for (final e in library) {
        expect(Exercise.read(e.toJson()).moves, e.moves);
      }
    },
  );
  test(
    'Auswertungen zählen eine Einheit nur einmal und lassen grobe Altprofile offen',
    () {
      final old = Exercise('library.bench', 'Bankdrücken', moves: ['push']);
      final multi = Exercise(
        newId(),
        'Kombination',
        moves: ['push.vertical', 'pull.horizontal'],
      );
      final today = library.first;
      expect(multi.matchesSearch('horizontal drücken'), isFalse);
      expect(multi.matchesSearch('horizontal', movement: 'push'), isFalse);
      expect(multi.matchesSearch('horizontal ziehen'), isTrue);
      expect(old.matchesSearch('', movement: 'push.horizontal'), isFalse);
      expect(old.matchesSearch('', movement: 'push?'), isTrue);
      Activity entry(Exercise e, String side) =>
          Activity(e, [Effort(side: side)]);
      final first = Session(
        '2026-03-02',
        entries: [entry(old, 'right')],
        finished: true,
      );
      final second = Session(
        '2026-03-04',
        entries: [entry(multi, 'left'), entry(today, 'right')],
        finished: true,
      );
      final legacy = Journal().update('s.${first.id}', first);
      final data = Journal.restore(
        Journal.restore(
          legacy.backup(),
        ).update('s.${second.id}', second).backup(),
      );
      Set<String> days(String move, [String side = '']) =>
          recency(
            data,
            Group.movement,
            movement: move,
            side: side,
          ).where((r) => r.id == 'push').firstOrNull?.days ??
          {};
      expect(days('push'), {'2026-03-02', '2026-03-04'});
      expect(days('push?'), {'2026-03-02'});
      expect(days('push.horizontal'), {'2026-03-04'});
      expect(days('push.horizontal', 'left'), isEmpty);
      expect(days('push.vertical', 'right'), isEmpty);
      expect(
        recency(data, Group.movement).firstWhere((r) => r.id == 'push').hits,
        hasLength(2),
      );
      expect(data.history.last.entries.single.exercise.moves, ['push']);
      expect(data.exercises.first.moves, ['push.horizontal']);
    },
  );
  test(
    'Eigene Profile bleiben erhalten und widersprüchliche oder fremde Codes werden abgewiesen',
    () {
      final old = Exercise('library.bench', 'Eigene Version', moves: ['push']);
      final data = Journal.restore(
        Journal().update('e.${old.id}', old).backup(),
      );
      expect(data.exercises.first.moves, ['push']);
      for (final moves in [
        ['push', 'push.vertical'],
        ['push?'],
        ['undeclared'],
        ['pull', 'pull'],
      ]) {
        expect(
          () => Journal().update('e.x', Exercise('x', 'Test', moves: moves)),
          throwsFormatException,
        );
      }
    },
  );
}
