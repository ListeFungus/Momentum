import 'model.dart';

/// All constraints refer to the same activity, including its historical profile.
class WorkoutFilter {
  const WorkoutFilter({
    this.move = '',
    this.execution = '',
    this.area = '',
    this.kind = '',
    this.criteria = const [],
  });
  final String move, execution, area, kind;
  final List<String> criteria;
  bool _profile(Exercise e) =>
      (move.isEmpty || e.moves.any((v) => movementMatches(v, move))) &&
      (execution.isEmpty ||
          (execution == '?'
              ? e.execution.isEmpty
              : e.execution == execution)) &&
      (area.isEmpty || e.catalogKeys.contains(area)) &&
      (kind.isEmpty || e.types.contains(kind)) &&
      criteria.every(
        (k) =>
            CompassCatalog.sideCodes.containsKey(k) ||
            e.catalogKeys.contains(k),
      );

  bool matches(Exercise e) =>
      _profile(e) && criteria.every(e.catalogKeys.contains);
  bool _side(Exercise e, Effort effort) {
    for (final k in criteria) {
      final side = CompassCatalog.sideCodes[k];
      if (side == null) continue;
      if (effort.side.isEmpty) {
        if (!e.catalogKeys.contains(k)) return false;
      } else if (effort.side != side && effort.side != 'both') {
        return false;
      }
    }
    return true;
  }

  Iterable<Effort> matchingEfforts(Activity a) =>
      _profile(a.exercise)
          ? a.sets.where((s) => _side(a.exercise, s))
          : const <Effort>[];

  bool matchesActivity(Activity a) =>
      _profile(a.exercise) && a.sets.any((s) => _side(a.exercise, s));

  WorkoutStats evaluate(
    Journal data,
    DateTime today, {
    int days = 30,
    int recentDays = 0,
  }) {
    final result = WorkoutStats();
    for (final session in data.history) {
      final age = ageOf(session.day, today);
      if (age < 0) continue;
      var hit = false;
      for (final a in session.entries) {
        for (final effort in matchingEfforts(a)) {
          hit = true;
          if (effort.isSet) result.hasSetHistory = true;
          if (days != 0 && age >= days) continue;
          if (effort.isSet) {
            result.sets++;
            result.perDay.update(age, (n) => n + 1, ifAbsent: () => 1);
          } else {
            result.other++;
          }
        }
      }
      if (!hit) continue;
      result.last ??= age;
      if (recentDays == 0 || age < recentDays) result.recent.add(session);
      if (days == 0 || age < days) result.period.add(session);
    }
    return result;
  }
}

class WorkoutStats {
  int sets = 0, other = 0;
  bool hasSetHistory = false;
  int? last;
  final Map<int, int> perDay = {};
  final List<Session> recent = [], period = [];
  bool get noSets => sets == 0 && (other > 0 || !hasSetHistory);
  String get setLabel =>
      noSets
          ? '–'
          : sets == 1
          ? '1 Satz'
          : '$sets Sätze';
}

class CompassPath {
  const CompassPath({
    this.tab = 'move',
    this.ring = 'move',
    this.keys = const [],
    this.selected = '',
  });
  final String tab, ring, selected;
  final List<String> keys;
  String? get type => last('type');
  String? last(String axis) =>
      keys.where((id) => compassCatalog.axis(id) == axis).lastOrNull;
  List<String> get base => [
    for (final id in keys)
      if (id != selected) id,
  ];
  String get current => keys.lastOrNull ?? ring;
  WorkoutFilter get filter => WorkoutFilter(criteria: keys);
  WorkoutFilter option(String k) =>
      WorkoutFilter(criteria: [...base, if (k != 'all') k]);

  CompassPath home(String tab) => CompassPath(
    tab: tab,
    ring: tab,
    keys: [if (type != null && tab != 'type') type!],
  );
  CompassPath removeType() => CompassPath(
    tab: tab,
    ring: ring,
    keys: keys.where((e) => e != type).toList(),
    selected: selected,
  );
  CompassPath pick(String k) {
    final c = compassCatalog;
    final axis = c.axis(k);
    if (axis == 'type') {
      final child = CompassNavigation.branches[k];
      return CompassPath(
        tab: 'type',
        ring: child ?? ring,
        keys: [...base.where((key) => c.axis(key) != 'type'), k],
        selected: child == null ? k : '',
      );
    }
    final next = option(k).criteria;
    bool has(String axis) => next.any((v) => c.axis(v) == axis);
    final move = next.where((v) => c.axis(v) == 'move').lastOrNull;
    final atlas = c.atlas(k);
    String? opening() {
      if (k == 'local') return 'site';
      if (c.children(k).isNotEmpty) return k;
      if (axis == 'arms' && (move == 'pull' || move == 'push')) return move;
      if ((k.startsWith('push_') || k.startsWith('pull_')) && !has('arms')) {
        return 'arms';
      }
      if (['hinge', 'squat', 'bridge', 'press'].contains(k) && !has('legs')) {
        return 'legs';
      }
      if (k == 'oneLeg' && !has('help')) return 'help';
      if ((k.startsWith('active_') || k.startsWith('resist_')) &&
          !has('spine') &&
          !has('site')) {
        return 'spine';
      }
      if (axis == 'spine' && (move == null || move == 'coreMove')) {
        return 'coreMove';
      }
      if (atlas != null) {
        if (['biceps', 'triceps'].contains(k) &&
            (type == null || type == 'strength') &&
            !has('role')) {
          return 'role';
        }
        return atlas;
      }
      if ([
        'accel',
        'brake',
        'change',
        'jump',
        'land',
        'throw',
        'catch',
        'grip_2',
      ].contains(k)) {
        return c.related[k]?.firstOrNull;
      }
      return null;
    }

    final r = opening();
    return CompassPath(
      tab: tab,
      keys: next.toSet().toList(),
      ring: r ?? ring,
      selected: r == null ? k : '',
    );
  }

  CompassPath compare(String id) {
    final c = compassCatalog;
    final a = c.axis(id);
    final keep = keys.toList();

    if (['pull', 'push', 'coreMove'].contains(id)) {
      keep.removeWhere((k) => c.axis(k) == 'move');
    }
    if (c.isRoot(id) || a == 'anatomy') keep.removeWhere((k) => c.axis(k) == a);
    if (id == 'body') keep.removeWhere((k) => c.axis(k) == 'anatomy');
    if ([
          'pull',
          'push',
          'coreMove',
          'active',
          'resist',
          'travel',
          'speed',
          'flight',
          'grip_2',
          'own',
        ].contains(id) &&
        !keep.contains(id)) {
      keep.add(id);
    }
    return CompassPath(tab: tab, keys: keep, ring: id);
  }

  CompassPath jump(String k) {
    final c = compassCatalog;
    final axis = c.axis(k);
    final t =
        ['region', 'spine', 'site', 'body', 'anatomy'].contains(axis)
            ? 'body'
            : axis == 'type'
            ? 'type'
            : 'move';
    final parents = c.paths[k] ?? [];
    final prefix = [
      if (type != null && axis != 'type') type!,
      for (final p in parents)
        if (!c.isRoot(p) && p != 'all') p,
    ];
    final path = CompassPath(
      tab: t,
      ring: parents.lastOrNull ?? k,
      keys: prefix,
    );
    return parents.isEmpty ? path : path.pick(k);
  }

  CompassPath course(String k) {
    final c = compassCatalog;
    final tags = c.links(k, 'shortcut');
    return CompassPath(
      ring: c.paths[tags.last]!.last,
      selected: tags.last,
      keys: [
        if (type != null) type!,
        ...c.paths[tags.first]!.where((v) => !c.isRoot(v)),
        ...tags,
      ],
    );
  }

  List<String> get options {
    final c = compassCatalog,
        body = last('body'),
        move = last('move'),
        kind = type;
    final atlas = body == null ? null : c.atlas(body);
    final all = <String>{
      ring,
      if (atlas != null) ...[
        atlas,
        if (kind == 'stretch') ...['method', 'side'],
        if (kind == null || kind == 'strength') ...['role', 'joints'],
        if (['back', 'neck', 'lumbar'].contains(body)) 'spine',
        if (kind == null) 'type',
      ],
      if (ring == 'goal_0') ...['work', 'role', 'intent'],
      if (['upper', 'lower', 'regionCore'].contains(ring)) ...[
        'role',
        'joints',
      ],
      if (ring == 'regionCore') ...['coreMove', 'spine'],
      if (move == 'push' || move == 'pull') ...['arms', move!, 'work'],
      ...?c.related[current],
      if (move != null && ['pull', 'push'].contains(move.split('_').first)) ...[
        'arms',
        'work',
      ],
      if ([
        'active',
        'resist',
        'coreMove',
      ].contains(move?.split('_').first)) ...[
        'spine',
        'direction',
      ],
      if (c.axis(current) == 'site') ...['when', 'side'],
      if (c.axis(current) == 'anatomy') ...[
        'side',
        'muscleTask',
        'contraction',
      ],
      if (kind != null)
        ...c.starts[kind]!.where((k) => k != 'body' && k != 'move'),
      if (ring == 'type') 'moreType',
      if (ring == 'moreType') 'type',
    };
    return all
        .where(
          (id) =>
              c.children(id).isNotEmpty &&
              (id == ring ||
                  !keys.contains(id) ||
                  ['pull', 'push'].contains(id)),
        )
        .toList();
  }
}

/// The three navigation stacks contain only local choices. Rebuild the query
/// each time so going back can never restore an old filter from another tab.
class CompassNavigation {
  static const tabs = ['move', 'body', 'type'];
  static const branches = {
    'strength': 'goal_0',
    'stretch': 'method',
    'mobility': 'site',
    'endurance': 'endMethod',
    'sprint': 'pace',
    'jumps': 'react',
    'agility': 'signal',
    'balance': 'stand',
    'technique': 'order',
  };
  final _stacks = {
    for (final t in tabs) t: [CompassPath(tab: t, ring: t)],
  };
  String tab = 'move';
  CompassPath at(String t) => _stacks[t]!.last;
  CompassPath get local => at(tab);
  List<CompassPath> get trail =>
      _stacks[tab]!.sublist(0, _stacks[tab]!.length - 1);
  List<String> keys({String? except, bool peers = false}) =>
      <String>{
        for (final t in tabs)
          if (t != except) ...(peers && t == tab ? at(t).base : at(t).keys),
      }.toList();
  WorkoutFilter get filter => WorkoutFilter(criteria: keys());
  WorkoutFilter option(String k) => WorkoutFilter(
    criteria: {...keys(peers: true), if (k != 'all') k}.toList(),
  );
  void clear(String t) => _stacks[t]!.length = 1;
  void reset() {
    for (final t in tabs) {
      clear(t);
    }
  }

  void back([int? index]) {
    final stack = _stacks[tab]!;
    if (stack.length > 1) {
      stack.length = index == null ? stack.length - 1 : index + 1;
    }
  }

  void push(CompassPath next) {
    tab = next.tab;
    _stacks[tab]!.add(next);
  }

  void pick(String k) {
    if (k == local.selected) {
      back();
      return;
    }
    // A detail selected on its own (e.g. stance) may already occupy an
    // independent path. On an explicit choice in the matching type ring,
    // move that standalone comparison here instead of keeping two copies.
    if (tab == 'type' && branches[local.type] == local.ring) {
      final other = owner(k);
      final keys = at(other).keys;
      if (other != tab &&
          keys.isNotEmpty &&
          keys.every((key) => compassCatalog.axis(key) == local.ring)) {
        clear(other);
      }
    }
    final next = local.pick(k);
    if (local.selected.isNotEmpty) back();
    push(next);
  }

  static String owner(String key) => switch (compassCatalog.axis(key)) {
    'type' ||
    'goal' ||
    'method' ||
    'endMethod' ||
    'purpose' ||
    'intent' => 'type',
    'body' ||
    'anatomy' ||
    'region' ||
    'spine' ||
    'site' ||
    'muscleTask' ||
    'target' ||
    'role' ||
    'contraction' => 'body',
    _ => 'move',
  };
  void pivot(String k) {
    if (tabs.contains(k)) {
      tab = k;
      return;
    }
    if (['moreMove', 'moreType', 'course', 'anatomy'].contains(k)) {
      jump(k);
      return;
    }
    if (local.ring != k) push(local.compare(k));
  }

  void jump(String k) {
    final route = [...?compassCatalog.paths[k], k];
    // Kraftziele, Dehnmethoden und Ausdauerformen have their own fixed
    // parent. Other details (e.g. a joint or stance) are shared. Route them
    // through the current training type only if that type was chosen.
    final active = at('type').type;
    for (final branch in branches.entries) {
      if (branch.key != active &&
          !const ['strength', 'endurance', 'stretch'].contains(branch.key)) {
        continue;
      }
      final i = route.indexOf(branch.value);
      if (i < 0) continue;
      // Preserve the complete return path, including "Weitere Trainingsarten".
      jump(branch.key);
      for (final step in route.skip(i + 1)) {
        pick(step);
      }
      return;
    }
    tab = owner(k);
    clear(tab);
    if (route.first != tab) push(CompassPath(tab: tab, ring: route.first));
    for (final step in route.skip(1)) {
      if (!compassCatalog.children(local.ring).contains(step)) {
        push(
          CompassPath(
            tab: tab,
            ring: compassCatalog.paths[step]!.last,
            keys: local.keys,
          ),
        );
      }
      pick(step);
    }
  }

  void example(String which) {
    reset();
    switch (which) {
      case 'shoulders':
        jump('shoulders');
        tab = 'type';
      case 'strength':
        jump('strength');
        tab = 'body';
      case 'pull':
        jump('pull');
        tab = 'type';
      case 'endurance':
        jump('endurance');
      default:
        tab = 'move';
    }
  }
}
