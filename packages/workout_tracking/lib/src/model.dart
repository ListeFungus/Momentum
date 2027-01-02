import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

part 'catalog.dart';
part 'compass_data.g.dart';

typedef Json = Map<String, dynamic>;
const _uuid = Uuid();
String newId() => _uuid.v4();
String dayKey(DateTime d) => d.toIso8601String().substring(0, 10);
int ageOf(String day, DateTime now) =>
    DateTime.parse(
      '${dayKey(now)}T00:00Z',
    ).difference(DateTime.parse('${day}T00:00Z')).inDays;
const movements = {
  'push': 'Drücken',
  'pull': 'Ziehen',
  'hinge': 'Heben',
  'squat': 'Beugen',
  'core': 'Core',
  'carry': 'Tragen',
  'grip': 'Greifen',
  'locomotion': 'Fortbewegen',
  'jump': 'Springen',
  'rotate': 'Drehen',
  'joint': 'Gelenkbewegung',
};

// Each stored code is one full path. The original codes stay valid on
// their own, also in older snapshots with no direction recorded.
const movementParts = {
  ...movements,
  'push.horizontal': 'Horizontal',
  'push.vertical': 'Vertikal',
  'push.diagonal': 'Schräg',
  'pull.horizontal': 'Horizontal',
  'pull.vertical': 'Vertikal',
  'pull.diagonal': 'Schräg',
  'hinge.hip': 'Hüftknick',
  'squat.squat': 'Kniebeuge',
  'squat.step': 'Stufe',
  'squat.lunge': 'Ausfallschritt',
  'core.move': 'Bewegen',
  'core.move.flexion': 'Beugung',
  'core.move.extension': 'Streckung',
  'core.move.lateral': 'Seitneigung',
  'core.move.rotation': 'Rotation',
  'core.resist': 'Stabilisieren',
  'core.resist.flexion': 'Gegen Beugung',
  'core.resist.extension': 'Gegen Streckung',
  'core.resist.lateral': 'Gegen Seitneigung',
  'core.resist.rotation': 'Antirotation',
};

String movementRoot(String code) => code.split('.').first;
Iterable<String> movementPath(String code) sync* {
  final parts = code.split('.');
  for (int n = 1; n <= parts.length; n++) {
    yield parts.take(n).join('.');
  }
}

String movementLabel(String code) =>
    movementPath(code).map((part) => movementParts[part]!).join(' › ');
bool underMovement(String code, String parent) =>
    parent.isEmpty || code == parent || code.startsWith('$parent.');

Iterable<String> movementChildren(String parent) => movementParts.keys.where(
  (code) =>
      code.startsWith('$parent.') && code.lastIndexOf('.') == parent.length,
);

// '?' is a filter for a missing refinement, never a storable code.
bool movementMatches(String code, String filter) =>
    filter.endsWith('?')
        ? code == filter.substring(0, filter.length - 1)
        : underMovement(code, filter);

List<String> _moveCodes(dynamic value) {
  final codes = _codes(value, movementParts);
  for (final code in codes) {
    check(!codes.any((other) => other != code && underMovement(other, code)));
  }
  return codes;
}

String _searchText(String text) =>
    text
        .toLowerCase()
        .replaceAll('ä', 'ae')
        .replaceAll('ö', 'oe')
        .replaceAll('ü', 'ue')
        .replaceAll('ß', 'ss')
        .replaceAll(RegExp(r'[\s›→·,./–-]+'), ' ')
        .trim();

final _movementWords = movementParts.values.map(_searchText).toSet();
const muscles = {
  'chest': 'Brust',
  'back': 'Rücken',
  'shoulders': 'Schultern',
  'biceps': 'Bizeps',
  'triceps': 'Trizeps',
  'forearms': 'Unterarme',
  'abs': 'Bauch',
  'glutes': 'Gesäß',
  'quads': 'Oberschenkel vorn',
  'hams': 'Oberschenkel hinten',
  'calves': 'Waden',
  'hips': 'Hüfte',
  'neck': 'Nacken',
  'feet': 'Füße',
  'adductors': 'Adduktoren',
  'shins': 'Schienbein',
};
const kinds = {
  'strength': 'Kraft',
  'stretch': 'Dehnen',
  'endurance': 'Ausdauer',
  'mobility': 'Mobility',
  'balance': 'Gleichgewicht',
  'stability': 'Stabilität',
  'technique': 'Koordination',
  'sprint': 'Sprint',
  'jumps': 'Sprünge',
  'agility': 'Agilität',
  'sports': 'Sport & Alltag',
  'other': 'Sonstiges',
};
const executions = {'uni': 'Unilateral', 'bi': 'Bilateral'};
const sides = {
  '': 'Offen',
  'left': 'Links',
  'right': 'Rechts',
  'both': 'Beide',
};
const modes = {
  'load': 'Gewicht & Wiederholungen',
  'count': 'Wiederholungen',
  'time': 'Zeit',
  'distance': 'Strecke & Zeit',
  'done': 'Nur durchgeführt',
};

void check(bool valid) {
  if (!valid) throw const FormatException('Ungültiger Eintrag');
}

String _text(dynamic value, int max, {bool empty = false}) {
  check(
    value is String &&
        value.length <= max &&
        (empty || value.trim().isNotEmpty),
  );
  return value as String;
}

String _id(dynamic value) {
  final s = _text(value, 100);
  check(RegExp(r'^[a-zA-Z0-9._-]+$').hasMatch(s));
  return s;
}

List<String> _codes(dynamic values, Map<String, String> labels) {
  final list = (values as List).cast<String>().toList();
  check(list.every(labels.containsKey) && list.toSet().length == list.length);
  return list;
}

void _fields(Json m, String keys) {
  final names = keys.split(' ');
  check(m.length == names.length && names.every(m.containsKey));
}

class Exercise {
  final String id, name, mode, note, execution;
  final List<String> moves, areas, types, details;
  late final catalogKeys = Set<String>.unmodifiable(
    compassCatalog.evidence(this),
  );
  final int revision;
  Exercise(
    this.id,
    this.name, {
    this.mode = 'done',
    this.execution = '',
    this.note = '',
    List<String> moves = const [],
    List<String> areas = const [],
    List<String> types = const [],
    List<String> details = const [],
    this.revision = 1,
  }) : moves = List.unmodifiable(moves),
       areas = List.unmodifiable(areas),
       types = List.unmodifiable(types),
       details = List.unmodifiable(details) {
    check(
      details.toSet().length == details.length &&
          details.every(compassCatalog.selectable),
    );
    check(
      !details.any(
        (k) =>
            CompassCatalog.legacyExec.containsKey(k) &&
            CompassCatalog.legacyExec[k] != execution,
      ),
    );
    check(
      !details.any(
        (k) =>
            kinds.containsKey(k) ||
            muscles.containsKey(k) ||
            CompassCatalog.legacyMoves.containsKey(k),
      ),
    );
  }
  Json toJson() => {
    'id': id,
    'name': name,
    if (execution.isNotEmpty) 'execution': execution,
    'mode': mode,
    'note': note,
    'moves': moves,
    'areas': areas,
    'types': types,
    if (details.isNotEmpty) 'classificationV1': details,
    'revision': revision,
  };
  factory Exercise.read(Json j) {
    _fields(
      j,
      'id name mode note moves areas types revision${j.containsKey("execution") ? " execution" : ""}${j.containsKey("classificationV1") ? " classificationV1" : ""}',
    );
    if (j.containsKey('execution')) {
      check(executions.containsKey(j['execution']));
    }
    check(modes.containsKey(j['mode']) && (j['revision'] as int) > 0);
    return Exercise(
      _id(j['id']),
      _text(j['name'], 100),
      mode: j['mode'],
      execution: j['execution'] ?? '',
      note: _text(j['note'], 1000, empty: true),
      moves: _moveCodes(j['moves']),
      areas: _codes(j['areas'], muscles),
      types: _codes(j['types'], kinds),
      details:
          j.containsKey('classificationV1')
              ? (j['classificationV1'] as List).cast<String>()
              : const [],
      revision: j['revision'],
    );
  }
  // Match direction and family on the same path even for mixed exercises.
  bool matchesSearch(String query, {String movement = ''}) {
    final paths = moves.where((code) => movementMatches(code, movement));
    if (movement.isNotEmpty && paths.isEmpty) return false;
    final text = _searchText(query);
    if (text.isEmpty) return true;
    final common = _searchText(
      [
        name,
        note,
        if (execution.isNotEmpty) executions[execution]!,
        ...types.map((k) => kinds[k]!),
        ...areas.map((k) => muscles[k]!),
        ...details.map(compassCatalog.path),
      ].join(' '),
    );
    final words = text.split(RegExp(r'\s+'));
    final labels = paths.isEmpty ? [''] : paths.map(movementLabel);
    final paired = words.where(_movementWords.contains).toSet().length >= 2;
    return labels.any((label) {
      final path = _searchText(label);
      return words.every((word) {
        if (paired && _movementWords.contains(word)) {
          return path.split(' ').contains(word);
        }
        return common.contains(word) || path.contains(word);
      });
    });
  }

  String get subtitle => [
    ...moves.map(movementLabel),
    if (execution.isNotEmpty) executions[execution]!,
    ...types.map((k) => kinds[k]!),
    ...areas.map((k) => muscles[k]!),
    ...details.map(compassCatalog.name),
  ].join(' · ');
}

Exercise _seed(
  String id,
  String name,
  String move,
  String area, [
  String mode = 'load',
  String type = 'strength',
]) => Exercise(
  'library.$id',
  name,
  mode: mode,
  moves: move.isEmpty ? [] : [move, if (id == 'tspine') 'joint'],
  execution: _defaults[id] ?? '',
  details: _classifications[id] ?? const [],
  revision:
      _classifications.containsKey(id)
          ? 4
          : _defaults.containsKey(id)
          ? 3
          : move.contains('.')
          ? 2
          : 1,
  areas: area.isEmpty ? [] : area.split(' '),
  types: [type],
);
// Only newly added library profiles get the extra descriptors. Historical
// snapshots and user overrides are read verbatim, even for the same ID.
final _classifications = <String, List<String>>{
  for (final id in [
    'bench',
    'row',
    'squat',
    'deadlift',
    'pushup',
    'pullup',
    'pulldown',
    'press',
    'lunge',
    'pulldown_uni',
    'row_uni',
    'press_uni',
  ])
    id: ['compound', 'multi', 'dyn'],
  'calf': ['iso', 'single', 'dyn', 'L09_1'],
  'triceps': ['iso', 'single', 'dyn', 'A07_1'],
  'curl': ['iso', 'single', 'dyn', 'A07_0'],
  'bridge': ['bridge_0', 'dyn'],
  'walk': ['travel_0'],
  'run': ['travel_1'],
  'cycle': ['travel_6'],
  'carry': ['carry_0'],
  'tspine': ['bws'],
  'plank': ['yield', 'hold'],
  'side': ['yield', 'hold'],
};
const _defaults = {
  'bench': 'bi',
  'press': 'bi',
  'squat': 'bi',
  'deadlift': 'bi',
  'row': 'bi',
  'pushup': 'bi',
  'pullup': 'bi',
  'pulldown': 'bi',
  'calf': 'bi',
  'bridge': 'bi',
  'plank': 'bi',
  'jump': 'bi',
  'side': 'uni',
  'lunge': 'uni',
  'row_uni': 'uni',
  'pulldown_uni': 'uni',
  'press_uni': 'uni',
};
final library = [
  _seed('bench', 'Bankdrücken', 'push.horizontal', 'chest shoulders triceps'),
  _seed('row', 'Rudern am Kabel', 'pull.horizontal', 'back biceps'),
  _seed('squat', 'Kniebeuge', 'squat.squat', 'quads glutes'),
  _seed('deadlift', 'Kreuzheben', 'hinge.hip', 'glutes hams back'),
  _seed(
    'pushup',
    'Liegestütz',
    'push.horizontal',
    'chest shoulders triceps',
    'count',
  ),
  _seed('pullup', 'Klimmzug', 'pull.vertical', 'back biceps', 'count'),
  _seed('pulldown', 'Latzug', 'pull.vertical', 'back biceps'),
  _seed('press', 'Schulterdrücken', 'push.vertical', 'shoulders triceps'),
  _seed('curl', 'Bizepscurl', 'joint', 'biceps'),
  _seed('triceps', 'Trizepsstrecken', 'joint', 'triceps'),
  _seed('lunge', 'Ausfallschritt', 'squat.lunge', 'quads glutes', 'count'),
  _seed('calf', 'Wadenheben', 'joint', 'calves'),
  _seed('bridge', 'Beckenheben', '', 'glutes hams', 'count'),
  _seed(
    'plank',
    'Unterarmstütz',
    'core.resist.extension',
    'abs',
    'time',
    'stability',
  ),
  _seed('side', 'Seitstütz', 'core.resist.lateral', 'abs', 'time', 'stability'),
  _seed('carry', 'Farmer’s Walk', 'carry', 'forearms', 'distance'),
  _seed('calfstretch', 'Wadendehnung', '', 'calves', 'time', 'stretch'),
  _seed('hipstretch', 'Hüftbeuger dehnen', '', 'hips', 'time', 'stretch'),
  _seed('cheststretch', 'Brust dehnen', '', 'chest', 'time', 'stretch'),
  _seed('hams', 'Oberschenkel hinten dehnen', '', 'hams', 'time', 'stretch'),
  _seed(
    'tspine',
    'BWS strecken',
    'core.move.extension',
    'back',
    'count',
    'mobility',
  ),
  _seed('walk', 'Gehen', 'locomotion', '', 'distance', 'endurance'),
  _seed('run', 'Laufen', 'locomotion', '', 'distance', 'endurance'),
  _seed('cycle', 'Radfahren', 'locomotion', '', 'distance', 'endurance'),
  _seed('jump', 'Strecksprung', 'jump', 'quads calves', 'count', 'jumps'),
  _seed('pulldown_uni', 'Latzug einarmig', 'pull.vertical', 'back biceps'),
  _seed('row_uni', 'Rudern einarmig', 'pull.horizontal', 'back biceps'),
  _seed(
    'press_uni',
    'Schulterdrücken einarmig',
    'push.vertical',
    'shoulders triceps',
  ),
];

class Effort {
  final double? kg, meters;
  final int? reps, seconds;
  final String side;
  final bool? counted;
  bool get isSet => counted ?? (reps != null || kg != null);
  const Effort({
    this.counted,
    this.kg,
    this.meters,
    this.reps,
    this.seconds,
    this.side = '',
  });
  Json toJson() => {
    'kg': kg,
    'meters': meters,
    'reps': reps,
    'seconds': seconds,
    'side': side,
    if (counted != null) 'counted': counted,
  };
  factory Effort.read(Json j) {
    _fields(
      j,
      'kg meters reps seconds side${j.containsKey("counted") ? " counted" : ""}',
    );
    if (j.containsKey('counted')) check(j['counted'] is bool);
    check(sides.containsKey(j['side']));
    for (final k in ['kg', 'meters', 'reps', 'seconds']) {
      final v = j[k];
      check(
        v == null ||
            v is num &&
                v.isFinite &&
                v >= 0 &&
                v <= 99999999 &&
                (k == 'kg' || v > 0),
      );
    }
    return Effort(
      kg: (j['kg'] as num?)?.toDouble(),
      meters: (j['meters'] as num?)?.toDouble(),
      reps: j['reps'],
      seconds: j['seconds'],
      side: j['side'],
      counted: j['counted'],
    );
  }
  String get label {
    final values = [
      if (kg != null) '${number(kg!)} kg',
      if (reps != null) '$reps Wdh.',
      if (meters != null) '${number(meters!)} m',
      if (seconds != null) durationText(seconds!),
    ];
    return [
      if (values.isEmpty) isSet ? '1 Satz' : 'Durchgeführt',
      ...values,
      if (side.isNotEmpty) sides[side]!,
    ].join(' · ');
  }
}

String number(num x) =>
    x.toString().replaceFirst(RegExp(r'\.0$'), '').replaceAll('.', ',');
String durationText(int s) =>
    s < 60
        ? '$s s'
        : s % 60 == 0
        ? '${s ~/ 60} min'
        : '${s ~/ 60} min ${s % 60} s';

class Activity {
  final Exercise exercise;
  final List<Effort> sets;
  final String id;
  Activity(this.exercise, List<Effort> items, {String? id})
    : sets = List.unmodifiable(items),
      id = id ?? newId();
  Activity withSets(List<Effort> items) => Activity(exercise, items, id: id);
  Json toJson() => {
    'id': id,
    'exercise': exercise.toJson(),
    'sets': sets.map((x) => x.toJson()).toList(),
  };
  factory Activity.read(Json j) {
    _fields(j, 'id exercise sets');
    return Activity(
      Exercise.read(j['exercise']),
      (j['sets'] as List).map((e) => Effort.read(e)).toList(),
      id: _id(j['id']),
    );
  }
}

class Session {
  final String id, day, note;
  final bool finished;
  final List<Activity> entries;
  Session(
    this.day, {
    String? id,
    this.note = '',
    this.finished = false,
    List<Activity> entries = const [],
  }) : id = id ?? newId(),
       entries = List.unmodifiable(entries);
  Session change({
    String? day,
    String? note,
    bool? finished,
    List<Activity>? entries,
  }) => Session(
    day ?? this.day,
    id: id,
    note: note ?? this.note,
    finished: finished ?? this.finished,
    entries: entries ?? this.entries,
  );
  Json toJson() => {
    'id': id,
    'day': day,
    'note': note,
    'finished': finished,
    'entries': entries.map((x) => x.toJson()).toList(),
  };
  factory Session.read(Json j) {
    _fields(j, 'id day note finished entries');
    final day = _text(j['day'], 10);
    check(
      day.length == 10 &&
          dayKey(DateTime.parse(day)) == day &&
          day.compareTo('1900-01-01') >= 0,
    );
    final a = (j['entries'] as List).map((e) => Activity.read(e)).toList();
    check(a.map((e) => e.id).toSet().length == a.length);
    check(
      !(j['finished'] as bool) ||
          a.isNotEmpty && a.every((e) => e.sets.isNotEmpty),
    );
    return Session(
      day,
      id: _id(j['id']),
      note: _text(j['note'], 1000, empty: true),
      finished: j['finished'],
      entries: a,
    );
  }
  int get count => entries.fold(0, (n, e) => n + e.sets.length);
}

// Stable record IDs, immutable exercise snapshots and tombstones. A future
// account adapter must explicitly claim local records before sending anything.
class WorkoutRecord {
  final String key, changed;
  final int revision;
  final Object? value;
  WorkoutRecord(this.key, this.revision, this.changed, this.value);
  Json toJson() => {
    'key': key,
    'revision': revision,
    'changed': changed,
    'data': switch (value) {
      Exercise e => e.toJson(),
      Session s => s.toJson(),
      _ => null,
    },
  };
  factory WorkoutRecord.read(Json j) {
    _fields(j, 'key revision changed data');
    final key = _id(j['key']);
    final changed = _text(j['changed'], 40);
    check(DateTime.parse(changed).isUtc && (j['revision'] as int) > 0);
    final exercise = key.startsWith('e.');
    check(exercise || key.startsWith('s.'));
    _id(key.substring(2));
    final data = j['data'];
    final value =
        data == null
            ? null
            : exercise
            ? Exercise.read(data)
            : Session.read(data);
    if (value is Exercise) {
      check(value.id == key.substring(2) && value.revision == j['revision']);
    }
    if (value is Session) check(value.id == key.substring(2));
    return WorkoutRecord(key, j['revision'], changed, value);
  }
}

class Journal {
  final Map<String, WorkoutRecord> records;
  Journal([Map<String, WorkoutRecord> data = const {}])
    : records = Map.unmodifiable(data) {
    check(sessions.where((s) => !s.finished).length <= 1);
  }
  List<Exercise> get exercises {
    final map = {for (final e in library) e.id: e};
    for (final r in records.values.where((r) => r.key.startsWith('e.'))) {
      if (r.value == null) {
        map.remove(r.key.substring(2));
      } else {
        map[r.key.substring(2)] = r.value as Exercise;
      }
    }
    return map.values.toList();
  }

  late final List<Session> _sortedSessions =
      records.values.map((r) => r.value).whereType<Session>().toList()
        ..sort((a, b) {
          final c = b.day.compareTo(a.day);
          return c != 0
              ? c
              : records['s.${b.id}']!.changed.compareTo(
                records['s.${a.id}']!.changed,
              );
        });
  List<Session> get sessions => List.unmodifiable(_sortedSessions);
  Session? get draft => sessions.where((s) => !s.finished).firstOrNull;
  List<Session> get history => sessions.where((s) => s.finished).toList();
  Journal update(String key, Object? value) {
    final base =
        key.startsWith('e.library.')
            ? library.where((e) => 'e.${e.id}' == key).firstOrNull?.revision
            : null;
    final revision = (records[key]?.revision ?? base ?? 0) + 1;
    if (value is Exercise) {
      value = Exercise.read({...value.toJson(), 'revision': revision});
    }
    final next = WorkoutRecord(
      key,
      revision,
      DateTime.now().toUtc().toIso8601String(),
      value,
    );
    return Journal({...records, key: WorkoutRecord.read(next.toJson())});
  }

  factory Journal.fromRows(Iterable<Json> rows) {
    final result = <String, WorkoutRecord>{};
    for (final row in rows) {
      final r = WorkoutRecord.read(row);
      check(!result.containsKey(r.key));
      result[r.key] = r;
    }
    return Journal(result);
  }
  Uint8List backup() {
    final payload = jsonEncode({
      'format': 'momentum.workout',
      'version': 3,
      'records': records.values.map((r) => r.toJson()).toList(),
    });
    return Uint8List.fromList(
      utf8.encode(
        jsonEncode({
          'payload': payload,
          'sha256': sha256.convert(utf8.encode(payload)).toString(),
        }),
      ),
    );
  }

  factory Journal.restore(List<int> bytes) {
    try {
      final envelope = jsonDecode(utf8.decode(bytes)) as Json;
      final payload = envelope['payload'] as String;
      check(
        sha256.convert(utf8.encode(payload)).toString() == envelope['sha256'],
      );
      final j = jsonDecode(payload) as Json;
      _fields(j, 'format version records');
      check(
        j['format'] == 'momentum.workout' &&
            (j['version'] == 1 || j['version'] == 2 || j['version'] == 3),
      );
      final journal = Journal.fromRows((j['records'] as List).cast<Json>());
      if (j['version'] != 3) {
        for (final record in journal.records.values) {
          final value = record.value;
          if (value is Exercise) check(value.details.isEmpty);
          if (value is Session) {
            check(value.entries.every((a) => a.exercise.details.isEmpty));
          }
        }
      }
      return journal;
    } catch (_) {
      throw const FormatException(
        'Sicherung beschädigt oder Version nicht unterstützt.',
      );
    }
  }
}

enum Group { movement, area, exercise, kind }

class Recency {
  final String id, label;
  final List<Session> hits;
  final Set<String> days;
  Recency(this.id, this.label, this.hits)
    : days = hits.map((s) => s.day).toSet();
}

Map<String, String> matchingLabels(
  Activity a,
  Group group, {
  String type = '',
  String side = '',
  String movement = '',
}) {
  final e = a.exercise;
  if (type.isNotEmpty && !e.types.contains(type)) return {};
  if (side.isNotEmpty &&
      !a.sets.any((v) => v.side == side || v.side == 'both')) {
    return {};
  }
  return switch (group) {
    Group.exercise => {e.id: e.name},
    Group.movement => {
      for (final k in e.moves)
        if (movementMatches(k, movement))
          movementRoot(k): movements[movementRoot(k)]!,
    },
    Group.area => {for (final k in e.areas) k: muscles[k]!},
    Group.kind => {for (final k in e.types) k: kinds[k]!},
  };
}

List<Recency> recency(
  Journal data,
  Group group, {
  String type = '',
  String side = '',
  String movement = '',
}) {
  final hits = <String, List<Session>>{};
  final names = <String, String>{};
  for (final s in data.history) {
    final seen = <String>{};
    for (final a in s.entries) {
      final tags = matchingLabels(
        a,
        group,
        side: side,
        type: type,
        movement: movement,
      );
      for (final t in tags.entries) {
        if (seen.add(t.key)) {
          names.putIfAbsent(t.key, () => t.value);
          hits.putIfAbsent(t.key, () => []).add(s);
        }
      }
    }
  }
  return [for (final key in hits.keys) Recency(key, names[key]!, hits[key]!)]
    ..sort((a, b) {
      final c = a.hits.first.day.compareTo(b.hits.first.day);
      return c != 0 ? c : a.label.compareTo(b.label);
    });
}

abstract interface class WorkoutStore {
  Journal load();
  void save(WorkoutRecord record);
  void replace(Journal data);
  bool get hasPrevious;
  Journal? previous();
  Future<bool> exportBytes(Uint8List bytes);
  Future<Uint8List?> importBytes();
}

class Diary extends ChangeNotifier {
  final WorkoutStore store;
  Journal data;
  Diary(this.store) : data = store.load();
  void _save(String key, Object? value) {
    final next = data.update(key, value);
    store.save(next.records[key]!);
    data = next;
    notifyListeners();
  }

  void saveSession(Session session) => _save('s.${session.id}', session);
  void saveExercise(Exercise e) => _save('e.${e.id}', e);
  void removeSession(String id) => _save('s.$id', null);
  void removeExercise(String id) => _save('e.$id', null);
  void restore(Journal next) {
    store.replace(next);
    data = next;
    notifyListeners();
  }
}
