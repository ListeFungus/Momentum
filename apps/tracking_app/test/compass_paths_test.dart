import 'package:flutter_test/flutter_test.dart';
import 'package:workout_tracking/workout_tracking.dart';

void main() {
  const shared = [
    'mobility',
    'sprint',
    'jumps',
    'agility',
    'balance',
    'technique',
  ];
  final c = compassCatalog;

  test('Alle 21 gemeinsamen Einstiege teilen sich einen Auswahlpfad', () {
    var checked = 0;
    for (final type in shared) {
      final ring = CompassNavigation.branches[type]!;
      for (final id in c.children(ring)) {
        final nav =
            CompassNavigation()
              ..jump('pull')
              ..jump('shoulders')
              ..jump(type)
              ..pick(id);
        final expected = ['pull', 'upper', 'shoulders', type, id];
        expect(nav.keys(), expected, reason: id);
        nav.jump(id);
        expect(nav.tab, 'type', reason: id);
        expect(nav.at('body').keys, ['upper', 'shoulders']);
        expect(nav.at('move').keys, ['pull']);
        expect(nav.at('type').keys, [type, id]);
        nav.back();
        expect(nav.local.ring, ring);
        expect(nav.keys(), ['pull', 'upper', 'shoulders', type]);
        nav.jump(id);
        expect(nav.keys(), expected);
        nav.clear('type');
        expect(nav.keys(), ['pull', 'upper', 'shoulders']);
        checked++;
      }
    }
    expect(checked, 21);
  });

  test('Die Suche allein erfindet keine Trainingsart', () {
    for (final type in shared) {
      final ring = CompassNavigation.branches[type]!;
      for (final id in c.children(ring)) {
        final nav = CompassNavigation()..jump(id);
        expect(nav.at('type').keys, isEmpty, reason: id);
        expect(nav.keys(), [id]);
        nav.jump(type);
        nav.pick(id);
        expect(nav.at('type').keys, [type, id]);
        nav.clear('type');
        expect(nav.keys(), isEmpty, reason: id);
      }
    }
  });

  test('Verschachtelter Sprung behält den Rückweg bis zur Trainingsart', () {
    final nav =
        CompassNavigation()
          ..jump('shoulders')
          ..jump('balance')
          ..jump('stand_1_0');
    expect(nav.at('type').keys, ['balance', 'stand_1', 'stand_1_0']);
    nav.back();
    expect(nav.local.ring, 'stand_1');
    nav.back();
    expect(nav.local.ring, 'stand');
    nav.back();
    expect(nav.local.ring, 'moreType');
    expect(nav.at('body').keys, ['upper', 'shoulders']);
  });
}
