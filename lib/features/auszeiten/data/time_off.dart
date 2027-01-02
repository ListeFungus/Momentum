import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';

DateTime offDay(DateTime d) => DateTime(d.year, d.month, d.day);
String offKey(DateTime d) => offDay(d).toIso8601String().substring(0, 10);
Set<String> _ids(Object? v) => (v as List? ?? []).cast<String>().toSet();
const _period = 'timeOff', _template = 'timeOffTemplate';

/// Templates contain rules. Periods snapshot their members, including the
/// explicit scope for other people. Historical days never follow later edits.
class TimeOffSelection {
  TimeOffSelection({
    this.name = 'Urlaub',
    Set<String>? groups,
    Set<String>? include,
    Set<String>? except,
  }) : groups = groups ?? {},
       include = include ?? {},
       except = except ?? {};
  String name;
  final Set<String> groups, include, except;
  bool inherited(Aufgabe task, Map<String, Project> projects) =>
      groups.contains(task.projectId) ||
      groups.contains(projects[task.projectId]?.categoryId);
  bool has(Aufgabe task, Map<String, Project> projects) =>
      !except.contains(task.id) &&
      (include.contains(task.id) || inherited(task, projects));
  void set(String id, bool enabled) {
    if (enabled) {
      include.add(id);
      except.remove(id);
    } else {
      include.remove(id);
      except.add(id);
    }
  }

  Map<String, dynamic> toJson() => {
    'name': name,
    'groups': groups.toList(),
    'include': include.toList(),
    'except': except.toList(),
  };
  factory TimeOffSelection.from(Map m) => TimeOffSelection(
    name: m['name'],
    groups: _ids(m['groups']),
    include: _ids(m['include']),
    except: _ids(m['except']),
  );
  TimeOffSelection copy() => TimeOffSelection.from(toJson());
  Future<void> save(AppDatabase db, String id) =>
      _put(db, _template, id, jsonEncode(toJson()));
  static Future<void> delete(AppDatabase db, String id) =>
      _remove(db, _template, id);
  static Future<Map<String, TimeOffSelection>> load(AppDatabase db) async => {
    for (final r
        in await (db.select(db.featureRecords)
          ..where((r) => r.kind.equals(_template))).get())
      r.entityId: TimeOffSelection.from(jsonDecode(r.payload)),
  };
}

Future<void> _put(
  AppDatabase db,
  String kind,
  String id,
  String payload,
) async {
  await db
      .into(db.featureRecords)
      .insertOnConflictUpdate(
        FeatureRecordsCompanion.insert(
          kind: kind,
          entityId: id,
          payload: payload,
          updatedAt: Value(DateTime.now()),
        ),
      );
}

Future<void> _remove(AppDatabase db, String kind, String id) async {
  await (db.delete(db.featureRecords)
    ..where((r) => r.kind.equals(kind) & r.entityId.equals(id))).go();
}

bool isRoutine(Aufgabe t) =>
    t.recurrence != HabitRecurrence.none &&
    t.recurrence != HabitRecurrence.chooseNext &&
    t.dueDate == null;

class TimeOffPeriod {
  TimeOffPeriod({
    required this.id,
    required this.name,
    required this.from,
    required this.through,
    required this.tasks,
    this.templateId,
    this.sharedGroups = const {},
    this.shared = const {},
    this.personal = const {},
    this.pausedProjects = const {},
    this.keep = const {},
    this.rules,
    this.starts = const {},
  });
  final String id, name;
  final String? templateId;
  final Set<String> sharedGroups;
  final DateTime from, through;
  final Set<String> tasks, shared, personal, pausedProjects, keep;
  final TimeOffSelection? rules;
  final Map<String, String> starts;
  bool contains(DateTime d) =>
      !offDay(d).isBefore(from) && !offDay(d).isAfter(through);
  bool covers(String key, DateTime day, {bool forAll = false}) =>
      contains(day) &&
      (forAll ? shared : tasks).contains(key) &&
      (starts[key] ?? '').compareTo(offKey(day)) <= 0 &&
      !keep.contains('$key/${offKey(day)}');
  factory TimeOffPeriod.read(FeatureRecord r) {
    final m = jsonDecode(r.payload) as Map;
    return TimeOffPeriod(
      id: r.entityId,
      templateId: m['templateId'],
      sharedGroups: _ids(m['sharedGroups']),
      name: m['name'],
      from: DateTime.parse(m['from']),
      through: DateTime.parse(m['through']),
      tasks: _ids(m['tasks']),
      shared: _ids(m['shared']),
      personal: _ids(m['personal']),
      pausedProjects: _ids(m['projects']),
      keep: _ids(m['keep']),
      rules: m['rules'] == null ? null : TimeOffSelection.from(m['rules']),
      starts: Map<String, String>.from(m['starts'] ?? {}),
    );
  }
  Map<String, dynamic> toJson() => {
    'name': name,
    'templateId': templateId,
    'sharedGroups': sharedGroups.toList(),
    'from': offKey(from),
    'through': offKey(through),
    'tasks': tasks.toList(),
    'shared': shared.toList(),
    'personal': personal.toList(),
    'projects': pausedProjects.toList(),
    'keep': keep.toList(),
    'rules': rules?.toJson(),
    'starts': starts,
  };
  TimeOffPeriod copy({
    DateTime? end,
    Set<String>? personal,
    Set<String>? keep,
    Set<String>? tasks,
    Map<String, String>? starts,
  }) => TimeOffPeriod(
    id: id,
    templateId: templateId,
    sharedGroups: sharedGroups,
    name: name,
    from: from,
    through: end ?? through,
    tasks: tasks ?? this.tasks,
    shared: shared,
    personal: personal ?? this.personal,
    pausedProjects: pausedProjects,
    keep: keep ?? this.keep,
    rules: rules,
    starts: starts ?? this.starts,
  );
  Future<void> write(AppDatabase db) => db.transaction(() async {
    if (through.isBefore(from) ||
        !tasks.containsAll(shared) ||
        name.trim().isEmpty) {
      throw ArgumentError('Bitte prüfe Zeitraum und Auswahl.');
    }
    final before =
        await (db.select(db.featureRecords)..where(
          (r) => r.kind.equals(_period) & r.entityId.equals(id),
        )).getSingleOrNull();
    await _put(db, _period, id, jsonEncode(toJson()));
    await _syncShared(db, {
      ...shared,
      if (before != null) ...TimeOffPeriod.read(before).shared,
    });
  });
  Future<void> remove(AppDatabase db) => db.transaction(() async {
    await _remove(db, _period, id);
    await _syncShared(db, shared);
  });
  static Future<void> _syncShared(AppDatabase db, Set<String> ids) async {
    if (ids.isEmpty) return;
    final index = await TimeOffIndex.load(db);
    for (final id in ids) {
      final dates = <String>{};
      for (final period in index.periods.where((p) => p.shared.contains(id))) {
        for (
          var d = period.from;
          !d.isAfter(period.through);
          d = DateTime(d.year, d.month, d.day + 1)
        ) {
          if (period.covers(id, d, forAll: true)) dates.add(offKey(d));
        }
      }
      await _put(db, 'timeOffShared', id, jsonEncode(dates.toList()..sort()));
    }
  }
}

class TimeOffIndex {
  const TimeOffIndex(this.periods);
  final List<TimeOffPeriod> periods;
  bool get isEmpty => periods.isEmpty;
  bool personalOnly(String taskId, DateTime day) =>
      !excludes(taskId, day, shared: true) &&
      periods.any((p) => p.personal.contains(taskId) && p.covers(taskId, day));
  bool excludes(String taskId, DateTime day, {bool shared = false}) =>
      periods.any((p) => p.covers(taskId, day, forAll: shared));
  String? label(DateTime day) {
    final names =
        periods.where((p) => p.contains(day)).map((p) => p.name).toSet();
    return names.isEmpty ? null : names.join(' · ');
  }

  String? reason(String id, DateTime day) =>
      periods.where((p) => p.covers(id, day)).firstOrNull?.name;
  static TimeOffIndex _parse(List<FeatureRecord> records) => TimeOffIndex(
    records.map(TimeOffPeriod.read).toList()
      ..sort((a, b) => a.from.compareTo(b.from)),
  );
  static Future<TimeOffIndex> load(AppDatabase db) async => _parse(
    await (db.select(db.featureRecords)
      ..where((r) => r.kind.equals(_period))).get(),
  );
  static Stream<TimeOffIndex> watch(AppDatabase db) =>
      (db.select(db.featureRecords)
        ..where((r) => r.kind.equals(_period))).watch().map(_parse);
  static Future<void> applyChoices(
    AppDatabase db,
    String taskId,
    Map<String, bool> changes,
  ) async {
    if (changes.isEmpty) return;
    final templates = await TimeOffSelection.load(db);
    for (final e in changes.entries) {
      final template = templates[e.key];
      if (template == null) {
        throw StateError('Die Auszeitvorlage wurde inzwischen gelöscht.');
      }
      template.set(taskId, e.value);
      await template.save(db, e.key);
    }
  }

  static Future<void> attachNew(
    AppDatabase db,
    Aufgabe task,
    DateTime today, {
    Map<String, bool> changes = const {},
  }) async {
    if (!isRoutine(task)) return;
    final index = await load(db);
    if (index.isEmpty) return;
    final projects = {
      for (final p in await db.select(db.projects).get()) p.id: p,
    };
    for (final p in index.periods) {
      if (p.through.isBefore(today) ||
          p.tasks.contains(task.id) ||
          p.rules?.has(task, projects) != true) {
        continue;
      }
      if (changes[p.templateId] == false) continue;
      final group = projects[task.projectId];
      final personal =
          !task.isPrivate &&
          group?.isPrivate != true &&
          (p.sharedGroups.contains(task.projectId) ||
              p.sharedGroups.contains(group?.categoryId));
      final added = p.copy(
        personal: {...p.personal, if (personal) task.id},
        tasks: {...p.tasks, task.id},
        starts: {...p.starts, task.id: offKey(today)},
      );
      await _put(db, _period, p.id, jsonEncode(added.toJson()));
    }
  }
}
