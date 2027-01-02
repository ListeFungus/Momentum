part of 'project_goal_repository.dart';

extension ProjectRuns on ProjectGoalRepository {
  Future<ProjectTimeline> _timeline(String project) async {
    final row =
        await (_db.select(_db.featureRecords)..where(
          (r) => r.kind.equals('projectTimeline') & r.entityId.equals(project),
        )).getSingleOrNull();
    return row == null
        ? ProjectTimeline()
        : ProjectTimeline.fromJson(jsonDecode(row.payload));
  }

  Future<void> _writeTimeline(String project, ProjectTimeline next) async {
    final encoded = jsonEncode(next);
    if (utf8.encode(encoded).length > 750000) {
      throw const GoalProblem(
        'Der Verlauf ist zu groß. Lege für weitere Durchläufe ein neues Projekt an. Deine bisherigen Daten bleiben erhalten.',
      );
    }
    await _db
        .into(_db.featureRecords)
        .insertOnConflictUpdate(
          FeatureRecord(
            kind: 'projectTimeline',
            entityId: project,
            payload: encoded,
            updatedAt: _now().toUtc(),
          ),
        );
  }

  Future<void> _replaceState(
    String project,
    int revision,
    ProjectGoalPlan plan, {
    String? completion,
  }) async {
    plan.validate();
    await _db
        .into(_db.projectGoalPlans)
        .insertOnConflictUpdate(
          ProjectGoalPlansCompanion.insert(
            projectId: project,
            configuration: plan.encode(),
            revision: revision + 1,
            completion: Value(completion),
          ),
        );
  }

  Future<void> savePhase(
    String id, {
    required int revision,
    required String title,
    required DateTime from,
    required DateTime through,
    String? phaseId,
  }) => _db.transaction(() async {
    final state = await load(id);
    final persisted = await _check(id, revision, reopen: state.result.closed);
    final phases = state.timeline.phases;
    final start = state.timeline.start;
    final end = state.result.closedOn;
    if ((start != null && calendarDay(from).isBefore(start)) ||
        (end != null && calendarDay(through).isAfter(end))) {
      throw const GoalProblem('Wähle die Phase innerhalb dieses Durchlaufs.');
    }
    if (phaseId != null && !phases.any((p) => p.id == phaseId)) {
      throw const GoalProblem('Diese Phase ist nicht mehr verfügbar.');
    }
    final phase = ProjectPhase(
      id: phaseId ?? const Uuid().v7(),
      title: title.trim(),
      from: from,
      through: through,
    );
    final next = [
      for (final entry in phases)
        if (entry.id != phase.id) entry,
      phase,
    ]..sort((a, b) => a.from.compareTo(b.from));
    await _writeTimeline(id, state.timeline.edit(phases: next));
    await _replaceState(
      id,
      revision,
      state.plan,
      completion: persisted?.completion,
    );
  });

  Future<void> removePhase(
    String id,
    String phaseId, {
    required int revision,
  }) => _db.transaction(() async {
    final state = await load(id);
    final persisted = await _check(id, revision, reopen: state.result.closed);
    await _writeTimeline(
      id,
      state.timeline.edit(
        phases: [
          for (final p in state.timeline.phases)
            if (p.id != phaseId) p,
        ],
      ),
    );
    await _replaceState(
      id,
      revision,
      state.plan,
      completion: persisted?.completion,
    );
  });

  Future<List<ProjectEndPreview>> previewPause(
    String id, {
    required String pauseId,
    required DateTime from,
    required DateTime through,
  }) => _db.transaction(() async {
    final state = await load(id);
    if (state.result.closed || from.isAfter(through)) return [];
    final updated = state.timeline.edit(
      pauses: {
        ...state.timeline.pauses,
        pauseId: (from: calendarDay(from), through: calendarDay(through)),
      },
    );
    final dates = [
      for (final g in state.plan.goals)
        if (g.kind == ProjectGoalKind.period && !g.fixedEnd)
          (
            title: g.title,
            before: state.timeline.progress(g, today).end,
            after: updated.progress(g, today).end,
          ),
    ];
    return dates.where((d) => d.before != d.after).toList();
  });

  Future<void> setPause(
    String id, {
    required String pauseId,
    required DateTime from,
    required DateTime through,
  }) => _db.transaction(() async {
    if (pauseId.trim().isEmpty ||
        calendarDay(from).isAfter(calendarDay(through))) {
      throw const GoalProblem('Prüfe den Zeitraum der Auszeit.');
    }
    final state = await load(id);
    final existing = state.timeline.pauses.containsKey(pauseId);
    // An absence from an archived run can still be shortened or extended.
    // Changing it must never move the dates of a new run.
    if (!existing &&
        state.timeline.history.isNotEmpty &&
        (await TimeOffIndex.load(_db)).periods.any(
          (p) => p.id == pauseId && p.pausedProjects.contains(id),
        )) {
      return;
    }
    final stored = await _check(
      id,
      state.revision,
      reopen: existing && state.result.closed,
    );
    if (!existing &&
        !state.plan.goals.any(
          (g) => g.kind == ProjectGoalKind.period && !g.fixedEnd,
        )) {
      throw const GoalProblem(
        'Dieses Projekt hat kein verschiebbares Dauerziel.',
      );
    }
    final updated = state.timeline.edit(
      pauses: {
        ...state.timeline.pauses,
        pauseId: (from: calendarDay(from), through: calendarDay(through)),
      },
    );
    await _writeTimeline(id, updated);
    await _replaceState(
      id,
      state.revision,
      state.plan,
      completion: stored?.completion,
    );
  });

  Future<void> removePause(String id, {required String pauseId}) =>
      _db.transaction(() async {
        final state = await load(id);
        if (!state.timeline.pauses.containsKey(pauseId)) {
          return;
        }
        final stored = await _check(
          id,
          state.revision,
          reopen: state.result.closed,
        );
        final next = {...state.timeline.pauses}..remove(pauseId);
        await _writeTimeline(id, state.timeline.edit(pauses: next));
        await _replaceState(
          id,
          state.revision,
          state.plan,
          completion: stored?.completion,
        );
      });

  Future<void> abort(String id, {required int revision}) =>
      _db.transaction(() async {
        await _check(id, revision);
        final state = await load(id);
        final frozen = ProjectGoalResult(
          state.result.scores,
          state.plan.needed,
          closedOn: today,
          aborted: true,
        );
        await _replaceState(
          id,
          revision,
          state.plan,
          completion: jsonEncode(frozen),
        );
      });

  /// A new run owns its own direct inputs. Archive those and the score
  /// snapshot before clearing active rows in the same transaction. Source
  /// histories stay in place and the new run evaluates them from today.
  Future<void> restart(
    String id, {
    required int revision,
  }) => _db.transaction(() async {
    await _check(id, revision, reopen: true);
    final state = await load(id);
    final start = today;
    final run = ProjectRun(
      start: state.timeline.start,
      result: state.result,
      plan: state.plan,
      phases: state.timeline.phases,
      pauses: state.timeline.pauses.values.toList(),
      manualReadings: [for (final row in state.data.readings) row.toJson()],
      samples: {
        for (final goal in state.plan.goals)
          if (goal.kind == ProjectGoalKind.measure &&
              state.data.sourceProblem(goal) == null)
            goal.id:
                state.data
                    .samples(goal, fullHistory: true)
                    .where(
                      (sample) => !sample.date.isAfter(state.result.closedOn!),
                    )
                    .toList(),
      },
    );
    // Separate same-day completions, including work finished before its
    // planned date, from the new run. An open one-off stays actionable
    // under its original deadline even if it is already overdue.
    final e = _db.taskEntries, t = _db.aufgaben;
    final rows =
        await (_db.select(e).join([innerJoin(t, t.id.equalsExp(e.taskId))])
          ..where(
            (t.projectId.equals(id) | t.id.isIn(state.data.sources.keys)) &
                ((e.status.equals('pending').not() &
                        e.scheduledDate.isBiggerOrEqualValue(start)) |
                    (t.recurrence.equals('none') &
                        t.taskType.equals('task') &
                        e.status.equals('pending') &
                        e.scheduledDate.isSmallerThanValue(start))),
          )).get();
    final oldEntries = <String>{}, carry = <String>{};
    for (final row in rows) {
      final entry = row.readTable(e);
      if (entry.status == 'pending') {
        carry.add(entry.id);
      } else {
        oldEntries.add(entry.id);
      }
    }
    final copies = await _repeatPreparation(state);
    final earlier =
        state.plan.goals.map((g) => g.start).whereType<DateTime>().toList()
          ..sort();
    final offset =
        earlier.isEmpty ? 0 : calendarDaysBetween(earlier.first, start);
    final template = ProjectGoalPlan(
      rule: state.plan.rule,
      minimum: state.plan.minimum,
      goals: [
        for (final goal in state.plan.goals)
          ProjectGoal.fromJson({
            ...goal.toJson(),
            'sources': [
              for (final source in goal.sources) copies[source] ?? source,
            ],
            'start': goalDay(
              goal.start == null ? start : calendarAddDays(goal.start!, offset),
            ),
            if (goal.end != null)
              'end': goalDay(
                goal.start == null && goal.end!.isBefore(start)
                    ? start
                    : calendarAddDays(goal.end!, offset),
              ),
          }),
      ],
    );
    await _writeTimeline(
      id,
      ProjectTimeline(
        start: start,
        priorEntries: oldEntries,
        carriedEntries: carry,
        retiredTasks: {...state.timeline.retiredTasks, ...copies.keys},
        history: [run, ...state.timeline.history],
      ),
    );
    await (_db.delete(_db.projectGoalReadings)
      ..where((r) => r.projectId.equals(id))).go();
    await _replaceState(id, revision, template);
  });

  // One-off preparations are the sole activities needing a new definition.
  // Never clone a source owned by another project or a still-open task.
  Future<Map<String, String>> _repeatPreparation(ProjectGoalState state) async {
    final project = state.data.projectId;
    final tasks =
        await (_db.select(_db.aufgaben)..where(
          (t) =>
              t.projectId.equals(project) &
              t.taskType.equals('task') &
              t.recurrence.equals('none') &
              t.trashedAt.isNull() &
              t.isActive,
        )).get();
    final old = state.timeline.retiredTasks;
    final result = <String, String>{};
    final repo = AufgabenRepository(_db, now: _now);
    for (final task in tasks) {
      if (old.contains(task.id) || !isGoalTask(task)) continue;
      final rows =
          await (_db.select(_db.taskEntries)
            ..where((e) => e.taskId.equals(task.id))).get();
      if (rows.isEmpty || rows.any((e) => e.status == 'pending')) continue;
      await repo.createTask(
        workDraft: await repo.work.draft(task.id),
        taskType: task.taskType,
        name: task.name,
        beschreibung: task.beschreibung,
        projectId: project,
        erfassungsmodus: task.erfassungsmodus,
        questionText: task.questionText,
        recurrence: task.recurrence,
        successValue: task.successValue,
        goalType: task.goalType,
        goalValue: task.goalValue,
        goalWindowDays: task.goalWindowDays,
        goalPeriod: task.goalPeriod,
        goalPeriodAlignment: task.goalPeriodAlignment,
        startDate: today,
        dueDate: task.dueDate == null ? null : today,
        missedPolicy: task.missedPolicy,
        missedConsequence: task.missedConsequence,
        missedBufferDays: task.missedBufferDays,
        postBufferBehavior: task.postBufferBehavior,
        maxCarryoverCount: task.maxCarryoverCount,
        allowEarlyCompletion: task.allowEarlyCompletion,
        valueType: task.valueType,
        valueUnitKey: task.valueUnitKey,
        valueUnitLabel: task.valueUnitLabel,
        valueCommitment: task.valueCommitment,
        isPrivate: task.isPrivate,
        plannedDurationMinutes: task.plannedDurationMinutes,
        plannedStartMinute: task.plannedStartMinute,
        onInitialEntry: (copy, entry) => result[task.id] = copy.id,
      );
    }
    return result;
  }
}
