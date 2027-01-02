import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/date/calendar_days.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/auszeiten/data/time_off.dart';
import 'package:uuid/uuid.dart';

import 'project_goal_evaluation.dart';
import 'project_goals.dart';
import 'project_timeline.dart';
part 'project_runs.dart';

class ProjectGoalState {
  const ProjectGoalState(this.plan, this.revision, this.result, this.data);
  final ProjectGoalPlan plan;
  final int revision;
  final ProjectGoalResult result;
  final ProjectGoalEvaluation data;
  ProjectTimeline get timeline => data.timeline;
  List<ProjectGoalReading> readingsFor(String id) =>
      data.readings.where((r) => r.goalId == id).toList();

  /// Only dated measurements for configured goals. Indices refer to the
  /// public score list. Never include a task, entry id, note or source name.
  Map<String, Object?> sharedProjection() {
    // A personal task must never appear in a shared total. Do not infer a
    // public completion from the private subset.
    final visible = data.sources.map((key, value) => MapEntry(key, value))
      ..removeWhere((_, task) => task.isPrivate);
    final publicData = ProjectGoalEvaluation(
      projectId: data.projectId,
      today: data.today,
      sources: visible,
      entries: data.entries,
      readings: data.readings,
      timeline: data.timeline,
      excluded: data.excludedForAll,
    );
    final sharedScores = <GoalScore>[];
    final history = <String, List<Map<String, Object>>>{};
    for (final (index, goal) in plan.goals.indexed) {
      if (goal.sources.any((id) => data.sources[id]?.isPrivate == true)) {
        sharedScores.add(
          GoalScore(
            goal.title,
            goal.optional,
            'Kein gemeinsamer Wert',
            'Quelle prüfen',
            0,
            blocked: true,
          ),
        );
        continue;
      }
      if (goal.allTasks &&
          data.sources.values.any(
            (t) => t.projectId == data.projectId && t.isPrivate,
          )) {
        final score = publicData.evaluate(goal);
        sharedScores.add(
          result.closed
              ? GoalScore(
                goal.title,
                goal.optional,
                'Abgeschlossen',
                'Stand beim Abschluss',
                0,
                blocked: true,
              )
              : GoalScore(
                score.title,
                score.optional,
                score.value,
                'Geteilte Projektaufgaben',
                score.fraction,
              ),
        );
      } else if (!result.closed && data.excludedForAll != null) {
        sharedScores.add(publicData.evaluate(goal));
      } else {
        sharedScores.add(result.scores[index]);
      }
      if (goal.kind != ProjectGoalKind.measure ||
          data.sourceProblem(goal) != null) {
        continue;
      }
      final samples = publicData.samples(goal);
      final entries = [
        for (final sample in samples)
          if (result.closedOn == null || !sample.date.isAfter(result.closedOn!))
            {
              'day': goalDay(sample.date),
              'value': '${goalNumber(sample.amount)} ${goal.unit}'.trim(),
            },
      ];
      if (entries.isNotEmpty) history['$index'] = entries;
    }
    final encoded = history.isEmpty ? null : jsonEncode(history);
    // Never truncate an input series or let an oversized derived archive
    // block the private row sync and the current shared goal status.
    final tooLarge = encoded != null && utf8.encode(encoded).length > 900000;
    return {
      'result':
          result.scores.isEmpty && !result.closed
              ? null
              : jsonEncode(
                ProjectGoalResult(
                  sharedScores,
                  result.needed,
                  closedOn: result.closedOn,
                  aborted: result.aborted,
                ),
              ),
      'history': tooLarge ? null : encoded,
      'historyTooLarge': tooLarge,
    };
  }
}

class ProjectGoalRepository {
  ProjectGoalRepository(this._db, {DateTime Function()? now})
    : _now = now ?? DateTime.now;
  final AppDatabase _db;
  final DateTime Function() _now;
  DateTime get today => calendarDay(_now());

  Stream<Set<String>> watchClosedProjects() => (_db.select(_db.projectGoalPlans)
    ..where(
      (p) => p.completion.isNotNull(),
    )).watch().map((rows) => rows.map((r) => r.projectId).toSet());

  Stream<Map<String, bool>> watchEndedProjects() =>
      (_db.select(_db.projectGoalPlans)
        ..where((p) => p.completion.isNotNull())).watch().map(
        (rows) => {
          for (final row in rows)
            row.projectId: jsonDecode(row.completion!)['aborted'] == true,
        },
      );

  Stream<ProjectGoalState> watch(String projectId) => _db
      .customSelect(
        // Drift caches streams by SQL. Keep this query distinct from project detail,
        // whose dependencies do not include readings or goal configuration.
        'SELECT 1 AS project_goal_change',
        readsFrom: {
          _db.projects,
          _db.projectGoalPlans,
          _db.projectGoalReadings,
          _db.featureRecords,
          _db.aufgaben,
          _db.taskEntries,
          _db.taskEntryValues,
        },
      )
      .watch()
      .asyncMap((_) => load(projectId));

  Future<StoredProjectGoals?> _row(String id) =>
      (_db.select(_db.projectGoalPlans)
        ..where((p) => p.projectId.equals(id))).getSingleOrNull();

  Future<ProjectGoalState> load(String id) => _db.transaction(() async {
    final row = await _row(id);
    final plan =
        row == null
            ? const ProjectGoalPlan()
            : ProjectGoalPlan.decode(row.configuration);
    final data = await _data(id, plan);
    final result =
        row?.completion == null
            ? ProjectGoalResult(
              plan.goals.map(data.evaluate).toList(),
              plan.needed,
            )
            : ProjectGoalResult.completion(row!.completion!, plan);
    return ProjectGoalState(plan, row?.revision ?? 0, result, data);
  });

  Future<ProjectGoalEvaluation> _data(
    String id,
    ProjectGoalPlan plan, {
    bool setup = false,
  }) async {
    final timeline = await _timeline(id);
    final ids = plan.goals.expand((g) => g.sources).toSet();
    final all = plan.goals.any((g) => g.allTasks);
    final tasks = <String, Aufgabe>{};
    if (ids.isNotEmpty || all) {
      final selected =
          await (_db.select(_db.aufgaben)..where(
            (t) =>
                t.trashedAt.isNull() &
                (t.id.isIn(ids) |
                    (all ? t.projectId.equals(id) : const Constant(false))),
          )).get();
      final privateProjects =
          await (_db.select(_db.projects)
            ..where((p) => p.isPrivate & p.id.equals(id).not())).get();
      final hidden = privateProjects.map((p) => p.id).toSet();
      for (final t in selected) {
        if (ids.contains(t.id) ||
            (isGoalTask(t) && !timeline.retiredTasks.contains(t.id))) {
          tasks[t.id] =
              hidden.contains(t.projectId) ? t.copyWith(isPrivate: true) : t;
        }
      }
    }
    final day = today;
    final entries = <String, List<GoalEntry>>{};
    if (tasks.isNotEmpty && !setup) {
      final e = _db.taskEntries, v = _db.taskEntryValues;
      final rows =
          await (_db.select(e).join([
                  leftOuterJoin(v, v.entryId.equalsExp(e.id)),
                ])
                ..where(
                  e.taskId.isIn(tasks.keys) &
                      e.scheduledDate.isSmallerThanValue(
                        calendarAddDays(day, 1),
                      ),
                )
                ..orderBy([OrderingTerm.asc(e.scheduledDate)]))
              .get();
      for (final row in rows) {
        final entry = row.readTable(e);
        if (timeline.priorEntries.contains(entry.id) ||
            (timeline.start != null &&
                !timeline.carriedEntries.contains(entry.id) &&
                calendarDay(entry.scheduledDate).isBefore(timeline.start!))) {
          continue;
        }
        (entries[entry.taskId] ??= []).add((
          entry: entry,
          value: row.readTableOrNull(v),
        ));
      }
    }
    final readings =
        plan.goals.any((g) => g.direct) && !setup
            ? await (_db.select(_db.projectGoalReadings)
                  ..where((r) => r.projectId.equals(id))
                  ..orderBy([
                    (r) => OrderingTerm.asc(r.day),
                    (r) => OrderingTerm.asc(r.createdAt),
                    (r) => OrderingTerm.asc(r.id),
                  ]))
                .get()
            : <ProjectGoalReading>[];
    final timeOff = await TimeOffIndex.load(_db);
    return ProjectGoalEvaluation(
      timeline: timeline,
      excluded:
          timeOff.isEmpty
              ? null
              : (id, date) =>
                  timeOff.excludes(id, date) && !timeOff.personalOnly(id, date),
      excludedForAll:
          timeOff.isEmpty
              ? null
              : (id, date) => timeOff.excludes(id, date, shared: true),
      projectId: id,
      today: day,
      sources: tasks,
      entries: entries,
      readings: readings,
    );
  }

  Future<StoredProjectGoals?> _check(
    String id,
    int revision, {
    bool reopen = false,
  }) async {
    final p =
        await (_db.select(_db.projects)
          ..where((p) => p.id.equals(id))).getSingleOrNull();
    if (p?.isCategory == true) {
      throw const GoalProblem(
        'Lege für dieses Ziel ein Projekt in der Kategorie an.',
      );
    }
    if (p == null ||
        p.deletedAt != null ||
        p.trashedAt != null ||
        p.archivedAt != null) {
      throw const GoalProblem(
        'Nur aktive Projekte lassen sich ändern. Stelle das Projekt zuerst wieder her.',
      );
    }
    final row = await _row(id);
    if ((row?.revision ?? 0) != revision ||
        (row?.completion != null) != reopen) {
      throw const GoalProblem(
        'Der Projektstand hat sich geändert. Öffne die Ziele erneut.',
      );
    }
    return row;
  }

  Future<void> save(
    String id,
    ProjectGoalPlan plan, {
    required int revision,
    Set<String> discardReadings = const {},
  }) => _db.transaction(() async {
    final old = await _check(id, revision);
    plan.validate();
    final data = await _data(id, plan, setup: true);
    for (final goal in plan.goals) {
      final problem = data.sourceProblem(goal);
      if (problem != null) throw GoalProblem('${goal.title} · $problem');
    }
    if (old != null) {
      final previous = ProjectGoalPlan.decode(old.configuration);
      final keep = {
        for (final g in plan.goals)
          if (g.direct) g.id: g.unit,
      };
      for (final g in previous.goals.where(
        (g) => g.direct && keep[g.id] != g.unit,
      )) {
        final matches =
            _db.select(_db.projectGoalReadings)
              ..where((r) => r.projectId.equals(id) & r.goalId.equals(g.id))
              ..limit(1);
        if (await matches.getSingleOrNull() == null) continue;
        if (!discardReadings.contains(g.id)) {
          throw const GoalProblem(
            'Für dieses Ziel gibt es Messwerte. Lösche sie zuerst oder behalte die Quelle und die Einheit bei.',
          );
        }
        await (_db.delete(_db.projectGoalReadings)
          ..where((r) => r.projectId.equals(id) & r.goalId.equals(g.id))).go();
      }
    }
    await _db
        .into(_db.projectGoalPlans)
        .insertOnConflictUpdate(
          StoredProjectGoals(
            projectId: id,
            configuration: plan.encode(),
            revision: revision + 1,
          ),
        );
  });

  Future<void> record(
    String id,
    String goalId, {
    required int revision,
    required DateTime date,
    required double amount,
    String? readingId,
  }) => _changeReading(
    id,
    goalId,
    revision,
    readingId,
    date: date,
    amount: amount,
  );

  Future<void> removeReading(
    String id,
    String goalId,
    String readingId, {
    required int revision,
  }) => _changeReading(id, goalId, revision, readingId);

  Future<void> _changeReading(
    String id,
    String goalId,
    int revision,
    String? readingId, {
    DateTime? date,
    double? amount,
  }) => _db.transaction(() async {
    final row = await _check(id, revision);
    if (row == null) {
      throw const GoalProblem('Dieses Ziel existiert nicht mehr.');
    }
    final goal =
        ProjectGoalPlan.decode(
          row.configuration,
        ).goals.where((g) => g.id == goalId).firstOrNull;
    if (goal == null || !goal.direct) {
      throw const GoalProblem('Dieses Ziel hat keine direkte Eingabe.');
    }
    final r = _db.projectGoalReadings;
    ProjectGoalReading? existing;
    if (readingId != null) {
      existing =
          await (_db.select(r)..where(
            (v) =>
                v.projectId.equals(id) &
                v.goalId.equals(goalId) &
                v.id.equals(readingId),
          )).getSingleOrNull();
      if (existing == null) {
        throw const GoalProblem('Dieser Messwert existiert nicht mehr.');
      }
    }
    if (amount == null) {
      await (_db.delete(r)..where((v) => v.id.equals(existing!.id))).go();
    } else {
      final day = calendarDay(date!);
      final runStart = (await _timeline(id)).start;
      if (!amount.isFinite ||
          day.isAfter(today) ||
          !goal.includes(day) ||
          (runStart != null && day.isBefore(runStart))) {
        throw const GoalProblem(
          'Gib einen gültigen Messwert für einen bisherigen Tag im Zielzeitraum ein.',
        );
      }
      final reading = ProjectGoalReading(
        id: existing?.id ?? const Uuid().v7(),
        projectId: id,
        goalId: goalId,
        day: goalDay(day),
        amount: amount,
        createdAt: existing?.createdAt ?? _now().toUtc(),
      );
      if (existing == null) {
        await _db.into(r).insert(reading);
      } else {
        await _db.update(r).replace(reading);
      }
    }
    await (_db.update(_db.projectGoalPlans)..where(
      (p) => p.projectId.equals(id),
    )).write(ProjectGoalPlansCompanion(revision: Value(revision + 1)));
  });

  /// Re-read all sources inside the transaction. A newly assigned task may
  /// invalidate the success that was visible when the dialog opened.
  Future<void> setClosed(
    String id, {
    required int revision,
    required bool closed,
  }) => _db.transaction(() async {
    final row = await _check(id, revision, reopen: !closed);
    if (row == null) {
      throw const GoalProblem('Lege zuerst ein Projektziel fest.');
    }
    String? snapshot;
    if (closed) {
      final current = await load(id);
      if (!current.result.canClose) {
        throw const GoalProblem('Die Pflichtziele sind noch nicht erreicht.');
      }
      snapshot = jsonEncode(
        ProjectGoalResult(
          current.result.scores,
          current.plan.needed,
          closedOn: today,
        ),
      );
    }
    await (_db.update(_db.projectGoalPlans)
      ..where((p) => p.projectId.equals(id))).write(
      ProjectGoalPlansCompanion(
        completion: Value(snapshot),
        revision: Value(revision + 1),
      ),
    );
  });
}
