import 'package:drift/drift.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/date/calendar_days.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';
import 'package:momentum/features/aufgaben/data/task_project_assignment_changes_table.dart';
import 'package:momentum/features/auszeiten/data/time_off.dart';
import 'project_goals.dart';

class ContributionEvent {
  const ContributionEvent({
    required this.id,
    required this.due,
    this.performed,
    this.actor,
    this.projectId,
    this.revision,
    this.knownDone = false,
    this.planned = true,
  });
  final String id;
  final DateTime due;
  final DateTime? performed;
  final String? actor, projectId;
  final int? revision;
  final bool knownDone;
  final bool planned;
  bool get done => performed != null || knownDone;
  ContributionEvent attributed(String? member) => ContributionEvent(
    id: id,
    due: due,
    performed: performed,
    actor: member,
    projectId: projectId,
    revision: revision,
    knownDone: knownDone,
    planned: planned,
  );
}

class ContributionSummary {
  const ContributionSummary._(
    this.due,
    this.doneByDue,
    this.completed,
    this.days,
    this.contributions,
    this.late,
    this.early,
    this.maxLateDays,
    this.maxEarlyDays,
  );
  final int due, doneByDue, completed, days, late, early;
  final int maxLateDays, maxEarlyDays;
  final Map<String?, int> contributions;
  double? get quota => due == 0 ? null : doneByDue / due;
  double get average => completed / days;
  Map<String?, double> get shares =>
      completed == 0
          ? {}
          : contributions.map((k, v) => MapEntry(k, v / completed));

  factory ContributionSummary.from(
    Iterable<ContributionEvent> events, {
    required DateTime from,
    required DateTime through,
  }) {
    final days = calendarDaysBetween(from, through) + 1;
    if (days <= 0) throw const GoalProblem('Prüfe den Zeitraum.');
    bool includes(DateTime day) =>
        !day.isBefore(calendarDay(from)) &&
        day.isBefore(calendarAddDays(through, 1));
    var total = 0, done = 0, performed = 0, late = 0, early = 0;
    var maxLate = 0, maxEarly = 0;
    final counts = <String?, int>{};
    final seen = <String>{};
    for (final event in events) {
      if (!seen.add(event.id)) continue;
      final date = event.performed;
      if (event.planned && includes(event.due)) {
        total++;
        if (event.done) done++;
        if (date != null) {
          final delta = calendarDaysBetween(event.due, date);
          if (delta > 0) late++;
          if (delta < 0) early++;
          if (delta > maxLate) maxLate = delta;
          if (-delta > maxEarly) maxEarly = -delta;
        }
      }
      if (date == null || !includes(date)) continue;
      performed++;
      counts[event.actor] = (counts[event.actor] ?? 0) + 1;
    }
    return ContributionSummary._(
      total,
      done,
      performed,
      days,
      Map.unmodifiable(counts),
      late,
      early,
      maxLate,
      maxEarly,
    );
  }
}

typedef SharedStatsReader =
    Future<Map<String, dynamic>> Function(Map<String, Object?>);

class ProjectActivity {
  ProjectActivity(this.summary, this.names, {this.partial = false});
  final ContributionSummary summary;
  final Map<String, String> names;
  final bool partial;
}

class ProjectContributions {
  ProjectContributions(this._db);
  final AppDatabase _db;
  Future<ContributionSummary> local({
    required DateTime from,
    required DateTime through,
    String? projectId,
  }) async =>
      (await load(from: from, through: through, projectId: projectId)).summary;

  /// The personal database is authoritative for local assignments and current
  /// answers. The server contributes only attribution and authorized incoming
  /// project occurrences, never private descriptions or notes.
  Future<ProjectActivity> load({
    required DateTime from,
    required DateTime through,
    String? projectId,
    String? owner,
    SharedStatsReader? shared,
  }) async {
    final local =
        owner == null
            ? await _events(from, through, projectId)
            : <String, ContributionEvent>{};
    final names = <String, String>{'self': 'Du'};
    final events = <ContributionEvent>[];
    if (shared == null) {
      if (owner != null) {
        throw const GoalProblem('Öffne das geteilte Projekt mit deinem Konto.');
      }
      events.addAll(local.values);
      return ProjectActivity(
        ContributionSummary.from(events, from: from, through: through),
        names,
      );
    }
    var partial = false;
    try {
      final result = await shared({
        'from': goalDay(from),
        'through': goalDay(through),
        'own': [
          for (final e in local.values)
            if (e.done) e.id,
        ],
        'revisions': {
          for (final e in local.values)
            if (e.done) e.id: e.revision,
        },
        'includeReceived': owner != null || projectId == null,
        if (owner != null) 'owner': owner,
        if (projectId != null) 'projectId': projectId,
      });
      names.addAll(Map<String, String>.from(result['names']));
      final actors = Map<String, String?>.from(result['actors']);
      for (final entry in local.values) {
        events.add(entry.attributed(actors[entry.id]));
      }
      for (final e in result['received']) {
        events.add(
          ContributionEvent(
            id: e['id'],
            due: parseGoalDay(e['due']),
            performed:
                e['performed'] == null ? null : parseGoalDay(e['performed']),
            actor: e['actor'],
            knownDone: e['done'] == true,
            planned: e['planned'] != false,
          ),
        );
      }
      partial = result['partial'] == true;
    } catch (e) {
      if (owner != null) {
        throw const GoalProblem(
          'Die gemeinsame Statistik konnte nicht geladen werden. Prüfe Verbindung und Freigabe.',
        );
      }
      // Never guess that an offline completion was the signed-in person.
      events
        ..clear()
        ..addAll(local.values.map((e) => e.attributed(null)));
      partial = true;
    }
    return ProjectActivity(
      ContributionSummary.from(events, from: from, through: through),
      names,
      partial: partial,
    );
  }

  Future<Map<String, ContributionEvent>> _events(
    DateTime from,
    DateTime through,
    String? projectId,
  ) => _db.transaction(() async {
    final projects =
        await (_db.select(_db.projects)
          ..where((p) => p.deletedAt.isNull() & p.trashedAt.isNull())).get();
    final selected = {
      for (final p in projects)
        if (projectId == null || p.id == projectId || p.categoryId == projectId)
          p.id,
    };
    final index = await TimeOffIndex.load(_db);
    final e = _db.taskEntries, t = _db.aufgaben, v = _db.taskDefinitionVersions;
    final start = calendarDay(from), end = calendarAddDays(through, 1);
    final rows =
        await (_db.select(e).join([
          innerJoin(t, t.id.equalsExp(e.taskId)),
          leftOuterJoin(v, v.id.equalsExp(e.taskDefinitionVersionId)),
        ])..where(
          t.trashedAt.isNull() &
              ((e.scheduledDate.isBiggerOrEqualValue(start) &
                      e.scheduledDate.isSmallerThanValue(end)) |
                  (e.performedOn.isBiggerOrEqualValue(start) &
                      e.performedOn.isSmallerThanValue(end))),
        )).get();
    final changes =
        await (_db.select(_db.taskProjectAssignmentChanges)
              ..where(
                (a) =>
                    a.taskId.isNotNull() &
                    a.state.isIn({
                      TaskProjectAssignmentState.applied,
                      TaskProjectAssignmentState.pending,
                    }),
              )
              ..orderBy([(a) => OrderingTerm.asc(a.sequence)]))
            .get();
    final byTask = <String, List<TaskProjectAssignmentChange>>{};
    for (final c in changes) {
      (byTask[c.taskId!] ??= []).add(c);
    }
    final events = <String, ContributionEvent>{};
    for (final row in rows) {
      final task = row.readTable(t),
          entry = row.readTable(e),
          version = row.readTableOrNull(v);
      if ((version?.taskType ?? task.taskType) != 'task' ||
          (version?.valueCommitment ?? task.valueCommitment) ==
              'pure_tracking') {
        continue;
      }
      final due = calendarDay(entry.scheduledDate);
      String? assigned = version == null ? task.projectId : version.projectId;
      for (final c
          in byTask[task.id] ?? const <TaskProjectAssignmentChange>[]) {
        if (c.scope == TaskProjectAssignmentScope.allHistory ||
            !calendarDay(c.effectiveDate).isAfter(due)) {
          assigned = c.targetProjectId;
        }
      }
      if (assigned == null ||
          !selected.contains(assigned) ||
          (index.excludes(task.id, due) && !index.personalOnly(task.id, due))) {
        continue;
      }
      final done =
          TaskEntryStatus.isPositiveCompletion(entry.status) &&
          entry.resolutionOrigin != TaskEntryResolutionOrigin.automatic;
      events[entry.id] = ContributionEvent(
        id: entry.id,
        due: due,
        projectId: assigned,
        revision: entry.revision,
        performed:
            done && entry.performedOn != null
                ? calendarDay(entry.performedOn!)
                : null,
        actor: entry.resolutionOrigin == 'manual' ? 'self' : null,
        knownDone: done,
        planned: entry.planningOrigin == 'planned',
      );
    }
    return events;
  });
}
