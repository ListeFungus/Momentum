import 'dart:async';

import 'package:drift/drift.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';
import 'package:momentum/features/aufgaben/data/missed_policy.dart';
import 'package:momentum/features/aufgaben/data/post_buffer_behavior.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';
import 'package:momentum/features/aufgaben/data/task_definition_version_writer.dart';
import 'package:momentum/features/aufgaben/data/task_definition_resolver.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';
import 'package:momentum/features/aufgaben/data/task_entries_tabelle.dart';
import 'package:momentum/features/aufgaben/data/task_lifecycle_service.dart';
import 'package:momentum/features/aufgaben/data/task_occurrence_identity.dart';
import 'package:momentum/features/aufgaben/data/task_work.dart';
import 'package:momentum/features/auszeiten/data/time_off.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';
import 'package:momentum/features/aufgaben/data/task_value_commitment.dart';

class TaskInstanceScheduler {
  TaskInstanceScheduler(this._database, {DateTime Function()? now})
    : _definitionVersionWriter = TaskDefinitionVersionWriter(_database),
      _definitionResolver = TaskDefinitionResolver(_database),
      _lifecycleService = TaskLifecycleService(_database, now: now),
      _now = now ?? DateTime.now;

  final AppDatabase _database;
  final TaskDefinitionVersionWriter _definitionVersionWriter;
  final TaskDefinitionResolver _definitionResolver;
  final TaskLifecycleService _lifecycleService;
  final DateTime Function() _now;
  Future<void>? _pendingEnsure;
  Zone? _pendingZone;
  DateTime? _lastPreparedDate;
  String? _lastPreparedTaskType;
  int? _lastDatabaseChangeCount;

  Future<int> ensureEntriesForDate({required DateTime date, String? taskType}) {
    // Widget tests can cross from fake async into runAsync. Await only work
    // started in the same zone; the database still serializes transactions.
    final preceding =
        identical(_pendingZone, Zone.current) ? _pendingEnsure : null;
    final operation = _ensureEntriesForDateAfter(
      preceding,
      date: date,
      taskType: taskType,
    );
    _pendingEnsure = operation.then<void>((_) {}, onError: (Object _) {});
    _pendingZone = Zone.current;
    return operation;
  }

  Future<int> _ensureEntriesForDateAfter(
    Future<void>? preceding, {
    required DateTime date,
    required String? taskType,
  }) async {
    if (preceding != null) await preceding;
    final selectedDate = _dateOnly(date);
    // total_changes() is constant-time and invalidates the prepared day after
    // every write through this database connection, including backup restore.
    final currentChangeCount = await _databaseChangeCount();
    if (_lastPreparedDate == selectedDate &&
        (_lastPreparedTaskType == null || _lastPreparedTaskType == taskType) &&
        _lastDatabaseChangeCount == currentChangeCount) {
      return 0;
    }
    final rangeStart = await _earliestRelevantDate(
      selectedDate: selectedDate,
      taskType: taskType,
    );

    final created = await ensureEntriesInRange(
      from: rangeStart,
      to: selectedDate,
      taskType: taskType,
    );
    _lastPreparedDate = selectedDate;
    _lastPreparedTaskType = taskType;
    _lastDatabaseChangeCount = await _databaseChangeCount();
    return created;
  }

  Future<int> _databaseChangeCount() async => (await _database
          .customSelect('SELECT total_changes() AS changes')
          .getSingle())
      .read<int>('changes');

  Future<int> ensureEntriesInRange({
    required DateTime from,
    required DateTime to,
    String? taskType,
  }) async {
    final start = _dateOnly(from);
    final end = _dateOnly(to);
    final rangeStart = start.isAfter(end) ? end : start;
    final rangeEnd = start.isAfter(end) ? start : end;
    var createdCount = 0;

    await _database.transaction(() async {
      await _definitionResolver.applyDueChanges(rangeEnd);
      final policyRows =
          await _database
              .customSelect(
                'SELECT missed_policy FROM aufgaben '
                'UNION SELECT missed_policy FROM task_definition_versions',
              )
              .get();
      final relevantPolicies =
          policyRows.map((row) => row.read<String>('missed_policy')).toSet();
      // Replaying older dates can still create missing occurrences. Until
      // that happens, no policy can act before its first open occurrence.
      final firstPending =
          relevantPolicies.any((p) => p != MissedPolicy.none)
              ? await _earliestPendingWithPolicy()
              : null;
      final activeTasks =
          await (_database.select(_database.aufgaben)..where(
            (task) => task.isActive.equals(true) & task.trashedAt.isNull(),
          )).get();
      // Replaying history still checks every day, but its definitions and
      // existing entry keys can be read once for the whole transaction.
      final activeTaskIds = activeTasks.map((task) => task.id).toSet();
      final versions =
          await (_database.select(_database.taskDefinitionVersions)
                ..where(
                  (version) =>
                      version.supersededAt.isNull() &
                      version.taskId.isIn(activeTaskIds),
                )
                ..orderBy([
                  (version) => OrderingTerm.asc(version.validFrom),
                  (version) => OrderingTerm.asc(version.versionNumber),
                ]))
              .get();
      final versionsByTask = <String, List<TaskDefinitionVersion>>{};
      for (final version in versions) {
        versionsByTask.putIfAbsent(version.taskId, () => []).add(version);
      }
      // Include adjacent dates even for a single-day run. A legacy midnight
      // timestamp can fall outside the queried day after a timezone change.
      final existingRows =
          await (_database.selectOnly(_database.taskEntries)
                ..addColumns([
                  _database.taskEntries.taskId,
                  _database.taskEntries.scheduledDate,
                ])
                ..where(
                  _database.taskEntries.scheduledDate.isBiggerOrEqualValue(
                        _addLocalDays(rangeStart, -2),
                      ) &
                      _database.taskEntries.scheduledDate.isSmallerOrEqualValue(
                        _addLocalDays(rangeEnd, 3),
                      ) &
                      _database.taskEntries.taskId.isIn(activeTaskIds),
                ))
              .get();
      final existingEntryDays = <String, Set<String>>{};
      for (final row in existingRows) {
        final taskId = row.read(_database.taskEntries.taskId)!;
        final date = row.read(_database.taskEntries.scheduledDate)!;
        existingEntryDays
            .putIfAbsent(taskId, () => <String>{})
            .add(dayKey(date));
      }
      final firstVersionDays = {
        for (final item in versionsByTask.entries)
          item.key: item.value.first.validFrom,
      };
      final interruptions =
          await _database.select(_database.taskPlanningInterruptions).get();
      final interruptionsByTask = <String, List<TaskPlanningInterruption>>{};
      for (final interruption in interruptions) {
        interruptionsByTask
            .putIfAbsent(interruption.taskId, () => [])
            .add(interruption);
      }
      final holds = await TaskWorkService(_database, now: _now).holds();
      final timeOff = await TimeOffIndex.load(_database);
      var date = rangeStart;
      while (!date.isAfter(rangeEnd)) {
        final checkPending =
            createdCount > 0 ||
            (firstPending != null && !date.isBefore(firstPending));
        if (checkPending && relevantPolicies.contains(MissedPolicy.direct)) {
          await _applyDirectMissedConsequences(
            timeOff: timeOff,
            holds: holds,
            referenceDate: date,
            taskType: taskType,
          );
        }
        if (checkPending && relevantPolicies.contains(MissedPolicy.buffer)) {
          await _applyBufferMissedConsequences(
            timeOff: timeOff,
            holds: holds,
            referenceDate: date,
            taskType: taskType,
          );
        }
        createdCount += await _ensureEntriesForSingleDate(
          timeOff: timeOff,
          date: date,
          taskType: taskType,
          activeTasks: activeTasks,
          versionsByTask: versionsByTask,
          existingEntryDays: existingEntryDays,
          firstVersionDays: firstVersionDays,
          interruptionsByTask: interruptionsByTask,
        );
        if ((checkPending || createdCount > 0) &&
            relevantPolicies.contains(MissedPolicy.carryover)) {
          await _applyCarryoverLimits(
            timeOff: timeOff,
            referenceDate: date,
            taskType: taskType,
            holds: holds,
          );
        }
        date = _addLocalDays(date, 1);
      }
    });

    return createdCount;
  }

  Future<DateTime> _earliestRelevantDate({
    required DateTime selectedDate,
    required String? taskType,
  }) async {
    final taskQuery = _database.select(_database.aufgaben)
      ..where((task) => task.isActive.equals(true) & task.trashedAt.isNull());

    final activeTasks = await taskQuery.get();
    DateTime? earliestDate;

    for (final task in activeTasks) {
      final relevantDate =
          task.taskType == TaskTypes.task &&
                  task.recurrence == HabitRecurrence.none
              ? task.dueDate
              : task.startDate;

      if (relevantDate == null) {
        continue;
      }

      final normalizedDate = _dateOnly(relevantDate);
      if (normalizedDate.isAfter(selectedDate)) {
        continue;
      }

      if (earliestDate == null || normalizedDate.isBefore(earliestDate)) {
        earliestDate = normalizedDate;
      }
    }

    return earliestDate ?? selectedDate;
  }

  Future<DateTime?> _earliestPendingWithPolicy() async {
    final entries = _database.taskEntries;
    final versions = _database.taskDefinitionVersions;
    final first = entries.scheduledDate.min();
    final query =
        _database.selectOnly(entries)
          ..addColumns([first])
          ..join([
            leftOuterJoin(
              versions,
              versions.id.equalsExp(entries.taskDefinitionVersionId),
              useColumns: false,
            ),
          ])
          ..where(
            entries.status.equals(TaskEntryStatus.pending) &
                (versions.id.isNull() |
                    versions.missedPolicy.equals(MissedPolicy.none).not()),
          );
    return (await query.getSingle()).read(first);
  }

  Future<int> _applyDirectMissedConsequences({
    required TimeOffIndex timeOff,
    required Map<String, WorkHold> holds,
    required DateTime referenceDate,
    required String? taskType,
  }) async {
    final cutoffDate = _dateOnly(referenceDate);
    final rows = await _pendingEntriesForPolicy(
      cutoffDate: cutoffDate,
      policy: MissedPolicy.direct,
      timeOff: timeOff,
    );
    if (rows.isEmpty) {
      return 0;
    }

    final now = _now();
    var updatedCount = 0;

    for (final row in rows) {
      final currentTask = row.readTable(_database.aufgaben);
      final entry = row.readTable(_database.taskEntries);
      final task = await _definitionResolver.taskForEntry(currentTask, entry);
      if (taskType != null && task.taskType != taskType) continue;
      if (task.missedPolicy != MissedPolicy.direct) {
        continue;
      }
      final status =
          task.missedConsequence == MissedConsequence.keepNeutral
              ? TaskEntryStatus.noEntry
              : TaskEntryStatus.failure;
      final hold = holds[entry.id];
      final effectiveAt =
          hold == null
              ? _addLocalDays(entry.scheduledDate, 1)
              : hold.effectiveDate(entry.scheduledDate, 1);
      if (effectiveAt == null || effectiveAt.isAfter(cutoffDate)) continue;

      await (_database.update(_database.taskEntries)
        ..where((candidate) => candidate.id.equals(entry.id))).write(
        TaskEntriesCompanion(
          status: Value(status),
          updatedAt: Value(now),
          respondedAt: const Value(null),
          finalizedAt: Value(now),
          effectiveAt: Value(effectiveAt),
          resolutionOrigin: const Value(TaskEntryResolutionOrigin.automatic),
          appliedMissedPolicy: const Value(MissedPolicy.direct),
          appliedMissedConsequence: Value(task.missedConsequence),
          checkboxValue: const Value(null),
          revision: Value(entry.revision + 1),
        ),
      );
      updatedCount++;
    }

    return updatedCount;
  }

  Future<int> _applyBufferMissedConsequences({
    required TimeOffIndex timeOff,
    required Map<String, WorkHold> holds,
    required DateTime referenceDate,
    required String? taskType,
  }) async {
    final cutoffDate = _dateOnly(referenceDate);
    final rows = await _pendingEntriesForPolicy(
      cutoffDate: cutoffDate,
      policy: MissedPolicy.buffer,
      timeOff: timeOff,
    );
    if (rows.isEmpty) {
      return 0;
    }

    final now = _now();
    var updatedCount = 0;

    for (final row in rows) {
      final currentTask = row.readTable(_database.aufgaben);
      final entry = row.readTable(_database.taskEntries);
      final task = await _definitionResolver.taskForEntry(currentTask, entry);
      if (taskType != null && task.taskType != taskType) continue;
      if (task.missedPolicy != MissedPolicy.buffer) {
        continue;
      }
      final postBufferStatus = _statusForPostBufferBehavior(
        task.postBufferBehavior,
      );

      if (postBufferStatus == null) {
        continue;
      }

      final hold = holds[entry.id];
      final effectiveAt =
          hold == null
              ? _addLocalDays(entry.scheduledDate, task.missedBufferDays + 1)
              : hold.effectiveDate(
                entry.scheduledDate,
                task.missedBufferDays + 1,
              );
      if (effectiveAt == null || effectiveAt.isAfter(cutoffDate)) {
        continue;
      }

      await (_database.update(_database.taskEntries)
        ..where((candidate) => candidate.id.equals(entry.id))).write(
        TaskEntriesCompanion(
          status: Value(postBufferStatus),
          updatedAt: Value(now),
          respondedAt: const Value(null),
          finalizedAt: Value(now),
          effectiveAt: Value(effectiveAt),
          resolutionOrigin: const Value(TaskEntryResolutionOrigin.automatic),
          appliedMissedPolicy: const Value(MissedPolicy.buffer),
          appliedMissedConsequence: Value(task.postBufferBehavior),
          checkboxValue: const Value(null),
          revision: Value(entry.revision + 1),
        ),
      );
      updatedCount++;
    }

    return updatedCount;
  }

  Future<int> _applyCarryoverLimits({
    required TimeOffIndex timeOff,
    required Map<String, WorkHold> holds,
    required DateTime referenceDate,
    required String? taskType,
  }) async {
    final cutoffDate = _dateOnly(referenceDate);
    final rows = await _pendingEntriesForPolicy(
      cutoffDate: cutoffDate,
      policy: MissedPolicy.carryover,
      timeOff: timeOff,
      includeCutoff: true,
      plannedOnly: true,
    );
    var updatedCount = 0;
    final groups = <String, List<(TaskEntry, Aufgabe)>>{};
    for (final row in rows) {
      final task = row.readTable(_database.aufgaben);
      final entry = row.readTable(_database.taskEntries);
      final historicalTask = await _definitionResolver.taskForEntry(
        task,
        entry,
      );
      if (historicalTask.missedPolicy != MissedPolicy.carryover) continue;
      final key =
          '${task.id}:${historicalTask.maxCarryoverCount}:'
          '${historicalTask.missedConsequence}';
      groups.putIfAbsent(key, () => <(TaskEntry, Aufgabe)>[]).add((
        entry,
        historicalTask,
      ));
    }

    for (final group in groups.values) {
      final rule = group.first.$2;
      final overflowCount = group.length - rule.maxCarryoverCount;
      if (overflowCount <= 0) {
        continue;
      }
      final now = _now();
      final status =
          rule.missedConsequence == MissedConsequence.keepNeutral
              ? TaskEntryStatus.noEntry
              : TaskEntryStatus.failure;

      for (final pair in group.take(overflowCount)) {
        if (taskType != null && pair.$2.taskType != taskType) continue;
        final entry = pair.$1;
        if (holds[entry.id]?.activeThrough(cutoffDate) == true) continue;
        await (_database.update(_database.taskEntries)
          ..where((candidate) => candidate.id.equals(entry.id))).write(
          TaskEntriesCompanion(
            status: Value(status),
            updatedAt: Value(now),
            respondedAt: const Value(null),
            finalizedAt: Value(now),
            effectiveAt: Value(cutoffDate),
            resolutionOrigin: const Value(TaskEntryResolutionOrigin.automatic),
            appliedMissedPolicy: const Value(MissedPolicy.carryover),
            appliedMissedConsequence: Value(rule.missedConsequence),
            checkboxValue: const Value(null),
            revision: Value(entry.revision + 1),
          ),
        );
        updatedCount++;
      }
    }

    return updatedCount;
  }

  Future<List<TypedResult>> _pendingEntriesForPolicy({
    required TimeOffIndex timeOff,
    required DateTime cutoffDate,
    required String policy,
    bool includeCutoff = false,
    bool plannedOnly = false,
  }) {
    final entries = _database.taskEntries;
    final versions = _database.taskDefinitionVersions;
    final query = _database.select(entries).join([
      innerJoin(
        _database.aufgaben,
        _database.aufgaben.id.equalsExp(entries.taskId),
      ),
      leftOuterJoin(
        versions,
        versions.id.equalsExp(entries.taskDefinitionVersionId),
      ),
    ])..where(
      _database.aufgaben.isActive.equals(true) &
          _database.aufgaben.trashedAt.isNull() &
          entries.status.equals(TaskEntryStatus.pending) &
          (includeCutoff
              ? entries.scheduledDate.isSmallerOrEqualValue(cutoffDate)
              : entries.scheduledDate.isSmallerThanValue(cutoffDate)) &
          (versions.missedPolicy.equals(policy) | versions.id.isNull()) &
          (plannedOnly
              ? entries.planningOrigin.equals(TaskEntryPlanningOrigin.planned)
              : const Constant(true)),
    );
    if (includeCutoff) {
      query.orderBy([OrderingTerm.asc(entries.scheduledDate)]);
    }
    if (timeOff.isEmpty) return query.get();
    return query.get().then(
      (rows) =>
          rows.where((row) {
            final entry = row.readTable(entries);
            return !_suspended(timeOff, entry.taskId, entry.scheduledDate);
          }).toList(),
    );
  }

  Future<bool> isDueOnDate(
    Aufgabe task,
    DateTime date, {
    DateTime? trackingStart,
  }) async {
    final selectedDate = _dateOnly(date);
    if (task.trashedAt != null ||
        await _lifecycleService.isTaskExcludedOnDay(task.id, selectedDate)) {
      return false;
    }
    final effectiveTask = await _definitionResolver.taskForDate(
      task,
      selectedDate,
    );
    return _isResolvedTaskDueOnDate(
      effectiveTask,
      selectedDate,
      trackingStart: trackingStart,
    );
  }

  Future<bool> _isResolvedTaskDueOnDate(
    Aufgabe task,
    DateTime selectedDate, {
    TimeOffIndex? timeOff,
    DateTime? trackingStart,
  }) async {
    if (_isPureTrackingTask(task)) {
      final currentStart =
          trackingStart ??
          (await (_database.select(_database.aufgaben)
                ..where((t) => t.id.equals(task.id))).getSingle())
              .startDate;
      task = task.copyWith(startDate: _dateOnly(currentStart));
      if (selectedDate.isBefore(task.startDate)) return false;
    }

    if (task.taskType == TaskTypes.task &&
        task.recurrence == HabitRecurrence.none) {
      final dueDate = task.dueDate;

      if (dueDate == null) {
        return false;
      }

      return _dateOnly(dueDate) == selectedDate;
    }

    if (task.startDate.isAfter(selectedDate)) {
      return false;
    }

    final endDate = task.endDate;
    if (endDate != null && endDate.isBefore(selectedDate)) {
      return false;
    }

    if (task.recurrence == HabitRecurrence.weeklyAfterCompletion) {
      return _isAfterCompletionDue(task, selectedDate, 7, timeOff);
    }

    if (HabitRecurrence.isCustomAfterCompletion(task.recurrence)) {
      return _isAfterCompletionDue(
        task,
        selectedDate,
        HabitRecurrence.customAfterCompletionDays(task.recurrence),
        timeOff,
      );
    }

    return HabitRecurrence.matchesCalendarDay(
      task.recurrence,
      task.activeWeekdays,
      selectedDate,
    );
  }

  Future<int> _ensureEntriesForSingleDate({
    required TimeOffIndex timeOff,
    required DateTime date,
    required String? taskType,
    required List<Aufgabe> activeTasks,
    required Map<String, List<TaskDefinitionVersion>> versionsByTask,
    required Map<String, Set<String>> existingEntryDays,
    required Map<String, DateTime> firstVersionDays,
    required Map<String, List<TaskPlanningInterruption>> interruptionsByTask,
  }) async {
    final dueTasks = <Aufgabe>[];
    final dateKey = dayKey(date);

    for (final task in activeTasks) {
      final existing = existingEntryDays[task.id];
      if (existing != null &&
          (existing.contains(dateKey) ||
              task.recurrence == HabitRecurrence.none &&
                  (versionsByTask[task.id]?.every(
                        (v) => v.recurrence == HabitRecurrence.none,
                      ) ??
                      true))) {
        continue;
      }
      final firstVersionDay = firstVersionDays[task.id];
      // Before both the tracking start and its first definition, no historical
      // occurrence can exist. Avoid resolving each future tracking every day.
      if (_isPureTrackingTask(task) &&
          date.isBefore(_dateOnly(task.startDate)) &&
          (firstVersionDay == null ||
              date.isBefore(_dateOnly(firstVersionDay)))) {
        continue;
      }
      if ((interruptionsByTask[task.id] ?? const <TaskPlanningInterruption>[])
          .any(
            (item) =>
                item.fromDay.compareTo(dateKey) <= 0 &&
                (item.untilDayExclusive == null ||
                    dateKey.compareTo(item.untilDayExclusive!) < 0),
          )) {
        continue;
      }
      final effectiveTask = _taskForDateFromVersions(
        task,
        date,
        versionsByTask[task.id],
      );
      if (taskType != null && effectiveTask.taskType != taskType) continue;
      if (_isPureTrackingTask(effectiveTask)) continue;
      final isDue = await _isResolvedTaskDueOnDate(
        effectiveTask,
        date,
        timeOff: timeOff,
        trackingStart: task.startDate,
      );
      if (isDue) {
        dueTasks.add(effectiveTask);
      }
    }

    var createdCount = 0;
    final now = _now();

    for (final task in dueTasks) {
      await _database
          .into(_database.taskEntries)
          .insert(
            TaskEntriesCompanion.insert(
              id: newTaskOccurrenceId(
                task.id,
                date,
                synchronized: _database.isAccountDatabase,
              ),
              taskId: task.id,
              taskDefinitionVersionId: Value(
                await _definitionVersionWriter.versionIdForScheduledDate(
                  task.id,
                  date,
                ),
              ),
              scheduledDate: date,
              plannedStartMinute: Value(task.plannedStartMinute),
              plannedDurationMinutes: Value(task.plannedDurationMinutes),
              createdAt: Value(now),
              updatedAt: now,
            ),
            mode: InsertMode.insertOrIgnore,
          );
      existingEntryDays.putIfAbsent(task.id, () => <String>{}).add(dateKey);
      createdCount++;
    }

    return createdCount;
  }

  Aufgabe _taskForDateFromVersions(
    Aufgabe current,
    DateTime date,
    List<TaskDefinitionVersion>? versions,
  ) {
    if (versions == null || versions.isEmpty) return current;
    final endExclusive = _addLocalDays(_dateOnly(date), 1);
    var low = 0;
    var high = versions.length;
    while (low < high) {
      final middle = low + ((high - low) ~/ 2);
      if (versions[middle].validFrom.isBefore(endExclusive)) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    final version =
        low > 0
            ? versions[low - 1]
            : _isPureTrackingTask(current)
            ? versions.first
            : null;
    return version == null
        ? current
        : _definitionResolver.taskFromVersion(current, version);
  }

  Future<bool> _isAfterCompletionDue(
    Aufgabe task,
    DateTime date,
    int intervalDays,
    TimeOffIndex? timeOff,
  ) async {
    final breaks = timeOff ?? await TimeOffIndex.load(_database);
    final duringBreak = _suspended(breaks, task.id, date);
    final openQuery =
        _database.select(_database.taskEntries)
          ..where(
            (entry) =>
                entry.taskId.equals(task.id) &
                entry.status.isIn({
                  TaskEntryStatus.pending,
                  TaskEntryStatus.noEntry,
                }) &
                entry.scheduledDate.isSmallerOrEqualValue(date),
          )
          ..orderBy([(entry) => OrderingTerm.asc(entry.scheduledDate)]);
    if (breaks.isEmpty) openQuery.limit(1);
    final openEntry =
        (await openQuery.get())
            .where(
              (e) =>
                  !_suspended(breaks, task.id, e.scheduledDate) ||
                  (duringBreak &&
                      breaks.periods.any(
                        (p) =>
                            p.covers(task.id, e.scheduledDate) &&
                            p.covers(task.id, date),
                      )),
            )
            .firstOrNull;

    if (openEntry != null) {
      return _dateOnly(openEntry.scheduledDate) == date;
    }

    final lastQuery =
        _database.select(_database.taskEntries)
          ..where(
            (entry) =>
                entry.taskId.equals(task.id) &
                entry.status.isIn(TaskEntryStatus.finalValues) &
                entry.scheduledDate.isSmallerThanValue(date),
          )
          ..orderBy([(entry) => OrderingTerm.desc(entry.scheduledDate)]);
    if (breaks.isEmpty) lastQuery.limit(1);
    final lastFinalEntry =
        (await lastQuery.get())
            .where((e) => !_suspended(breaks, task.id, e.scheduledDate))
            .firstOrNull;

    final lastEffectiveDate =
        lastFinalEntry == null ? null : recurrenceAnchor(lastFinalEntry);

    if (lastEffectiveDate == null) {
      return true;
    }

    if (date.isBefore(_addLocalDays(lastEffectiveDate, intervalDays))) {
      return false;
    }
    // A correction can move the predecessor's effective day earlier. A
    // successor that was already scheduled still owns this interval.
    final successor =
        await (_database.select(_database.taskEntries)
              ..where(
                (entry) =>
                    entry.taskId.equals(task.id) &
                    entry.scheduledDate.isBiggerThanValue(date),
              )
              ..limit(1))
            .getSingleOrNull();
    return successor == null;
  }
}

// A personal break on shared content affects the owner's own statistics,
// never another person's deadline or successor.
bool _suspended(TimeOffIndex index, String taskId, DateTime day) =>
    index.excludes(taskId, day) && !index.personalOnly(taskId, day);

bool _isPureTrackingTask(Aufgabe task) {
  return task.erfassungsmodus == TaskCaptureMode.value &&
      task.valueCommitment == TaskValueCommitment.pureTracking;
}

String? _statusForPostBufferBehavior(String behavior) {
  if (behavior == PostBufferBehavior.markAsFailure) {
    return TaskEntryStatus.failure;
  }
  if (behavior == PostBufferBehavior.markAsNoEntry) {
    return TaskEntryStatus.noEntry;
  }
  return null;
}

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

DateTime _addLocalDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);
