part of 'model.dart';

/// Navigation and evidence are separate. A region never proves an individual
/// muscle. The generated lookup contains no exercise history.
final compassCatalog = CompassCatalog._();

class CompassCatalog {
  final Json _data = jsonDecode(_catalogJson) as Json;
  late final Map<String, Json> nodes = (_data['N'] as Map).cast<String, Json>();
  late final Map<String, List<String>> edges = _lists('edges');
  late final Map<String, List<String>> starts = _lists('typeStart');
  late final Map<String, List<String>> sections = _lists('categories');
  late final Map<String, List<String>> related = _lists('also');
  final paths = <String, List<String>>{};
  final parents = <String, Set<String>>{};
  Map<String, List<String>> _lists(String key) => {
    for (final x in (_data[key] as Json).entries)
      x.key: List<String>.unmodifiable(x.value as List),
  };
  final _terms = <String, String>{};
  CompassCatalog._() {
    void walk(String k, List<String> p) {
      if (paths.containsKey(k) && paths[k]!.length <= p.length) return;
      paths[k] = p;
      for (final v in children(k)) {
        if (axis(k) == axis(v) && k != 'all') (parents[v] ??= {}).add(k);
        walk(v, [...p, k]);
      }
    }

    for (final k in sections.values.expand((e) => e)) {
      walk(k, []);
    }
    for (final n in nodes.values) {
      final atlas = n['atlas'] as String?;
      if (atlas != null && !paths.containsKey(atlas)) walk(atlas, []);
    }
  }

  List<String> children(String k) => edges[k] ?? const [];
  String name(String k) => nodes[k]?['name'] ?? '';
  String axis(String k) => nodes[k]?['axis'] ?? '';
  String info(String k) => nodes[k]?['info'] ?? '';
  String? atlas(String k) => nodes[k]?['atlas'];
  List<String> links(String k, String field) =>
      ((nodes[k]?[field] as List?) ?? const []).cast<String>();
  String profile(String k) => _data['profile'][k][0];
  String path(String k) => [...?paths[k], k].map(name).join(' › ');
  bool isRoot(String id) => sections.values.any((e) => e.contains(id));
  bool selectable(String k) =>
      nodes.containsKey(k) &&
      !isRoot(k) &&
      k != 'all' &&
      nodes[k]!['guide'] != true;
  static const _aliases = {
    'oneArm': 'unilateral',
    'oneLeg': 'unilateral',
    'twoArms': 'bilateral',
    'twoLegs': 'bilateral',
    'hws': 'Halswirbelsäule',
    'bws': 'Brustwirbelsäule',
    'lws': 'Lendenwirbelsäule',
    'active_1': 'Strecken Extension',
    'active_0': 'Beugen Flexion',
    'resist_1': 'Antiextension',
    'resist_0': 'Antiflexion',
    'resist_2': 'Antilateralflexion',
    'pull': 'Zug',
    'push': 'Druck',
    'calves': 'Wadenmuskulatur Wade',
    'm2655': 'Wade',
  };
  String terms(String k) => _terms.putIfAbsent(
    k,
    () => _searchText(
      [
        path(k),
        _aliases[k] ?? '',
        info(k),
        nodes[k]?['position'] ?? '',
        for (final p in links(k, 'profiles')) '$p ${profile(p)}',
      ].join(' '),
    ),
  );
  List<String> search(String q) {
    final query = _searchText(q);
    final words = query.split(' ');
    final exact = <String>[], first = <String>[], other = <String>[];
    for (final k in nodes.keys) {
      final n = _searchText(name(k));
      if (n == query) {
        exact.add(k);
      } else if (n.contains(query) ||
          nodes[k]!['code']?.toString().toLowerCase() == query) {
        first.add(k);
      } else if (words.every(terms(k).contains)) {
        other.add(k);
      }
    }
    return [...exact, ...first, ...other];
  }

  Set<String> expand(Iterable<String> ids) {
    final all = <String>{};
    void visit(String k) {
      if (!all.add(k)) return;
      for (final p in parents[k] ?? const <String>{}) {
        visit(p);
      }
    }

    for (final k in ids) {
      visit(k);
    }
    return all;
  }

  // Old codes keep their exact granularity, including parent-only records.
  static const legacyMoves = {
    'pull': 'pull',
    'pull_0': 'pull.vertical',
    'pull_1': 'pull.diagonal',
    'pull_2': 'pull.horizontal',
    'push': 'push',
    'push_0': 'push.vertical',
    'push_1': 'push.diagonal',
    'push_2': 'push.horizontal',
    'hinge': 'hinge',
    'hingeForm_0': 'hinge.hip',
    'bend': 'squat',
    'squat': 'squat.squat',
    'lunge': 'squat.lunge',
    'stair': 'squat.step',
    'coreMove': 'core',
    'active': 'core.move',
    'active_0': 'core.move.flexion',
    'active_1': 'core.move.extension',
    'active_2': 'core.move.lateral',
    'active_3': 'core.move.rotation',
    'resist': 'core.resist',
    'resist_0': 'core.resist.flexion',
    'resist_1': 'core.resist.extension',
    'resist_2': 'core.resist.lateral',
    'resist_3': 'core.resist.rotation',
    'carry': 'carry',
    'grip': 'grip',
    'travel': 'locomotion',
    'jump': 'jump',
    'local': 'joint',
  };
  static final _reverse = {for (final e in legacyMoves.entries) e.value: e.key};
  static const legacyExec = {
    'oneArm': 'uni',
    'oneLeg': 'uni',
    'twoArms': 'bi',
    'twoLegs': 'bi',
  };
  static const sideCodes = {
    'side_0': 'left',
    'side_1': 'right',
    'side_2': 'both',
  };
  Set<String> evidence(Exercise e) {
    final raw = <String>{...e.areas, ...e.types, ...e.details};
    for (final path in e.moves) {
      for (final part in movementPath(path)) {
        final id = _reverse[part];
        if (id != null) raw.add(id);
      }
    }
    if (e.areas.contains('triceps')) raw.add('m2471');
    if (e.areas.contains('biceps')) raw.add('m2464');
    if (e.execution.isNotEmpty) {
      final one = e.execution == 'uni';
      if (raw.contains('pull') || raw.contains('push')) {
        raw.add(one ? 'oneArm' : 'twoArms');
      }
      if (raw.contains('bend') ||
          raw.contains('hinge') ||
          raw.contains('bridge') ||
          raw.contains('press')) {
        raw.add(one ? 'oneLeg' : 'twoLegs');
      }
    }
    final result = expand(raw);
    if (result.contains('side_2')) result.addAll(['side_0', 'side_1']);
    for (final pair
        in const {'hws': 'R09', 'bws': 'R12', 'lws': 'R13'}.entries) {
      if (result.contains(pair.key) || result.contains(pair.value)) {
        result.addAll(expand([pair.key, pair.value]));
        for (final action in ['active', 'resist']) {
          if (result.contains(action)) {
            result.add('${pair.value}_${action == 'active' ? 0 : 1}');
          }
        }
      }
    }
    for (final entry in nodesForAreas.entries) {
      if (result.contains(entry.key)) result.addAll(expand([entry.value]));
    }
    return result;
  }

  static const nodesForAreas = {
    'm2471': 'triceps',
    'm2464': 'biceps',
    'm2655': 'calves',
    'm2452': 'shoulders',
    'm2301': 'chest',
    'm2305': 'chest',
    'm2597': 'glutes',
    'm2609': 'quads',
    'm2637': 'hams',
    'm2669': 'feet',
    'm2254': 'back',
    'm2231': 'back',
  };
  List<String> compact(Iterable<String> ids) {
    final keys = ids.where(selectable).toSet();
    final inherited = <String>{};
    for (final k in keys) {
      inherited.addAll(expand([k])..remove(k));
    }
    return keys.difference(inherited).toList();
  }
}
