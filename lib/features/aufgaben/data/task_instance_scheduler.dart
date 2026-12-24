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
      final existingRows =
          await (_database.selectOnly(_database.taskEntries)
                ..addColumns([
                  _database.taskEntries.taskId,
                  _database.taskEntries.scheduledDate,
                ])
                ..where(
                  _database.taskEntries.scheduledDate.isBiggerOrEqualValue(
                        rangeStart,
                      ) &
                      _database.taskEntries.scheduledDate.isSmallerOrEqualValue(
                        rangeEnd,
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
      final firstVersionRows =
          await _database
              .customSelect(
                'SELECT task_id, MIN(valid_from) AS first_day '
                'FROM task_definition_versions WHERE superseded_at IS NULL '
                'GROUP BY task_id',
              )
              .get();
      final firstVersionDays = {
        for (final row in firstVersionRows)
          row.read<String>('task_id'): DateTime.fromMillisecondsSinceEpoch(
            row.read<int>('first_day') * 1000,
          ),
      };
      final interruptions =
          await _database.select(_database.taskPlanningInterruptions).get();
      final interruptionsByTask = <String, List<TaskPlanningInterruption>>{};
      for (final interruption in interruptions) {
        interruptionsByTask
            .putIfAbsent(interruption.taskId, () => [])
            .add(interruption);
      }
      var date = rangeStart;
      while (!date.isAfter(rangeEnd)) {
        if (relevantPolicies.contains(MissedPolicy.direct)) {
          await _applyDirectMissedConsequences(
            referenceDate: date,
            taskType: taskType,
          );
        }
        if (relevantPolicies.contains(MissedPolicy.buffer)) {
          await _applyBufferMissedConsequences(
            referenceDate: date,
            taskType: taskType,
          );
        }
        createdCount += await _ensureEntriesForSingleDate(
          date: date,
          taskType: taskType,
          activeTasks: activeTasks,
          versionsByTask: versionsByTask,
          existingEntryDays: existingEntryDays,
          firstVersionDays: firstVersionDays,
          interruptionsByTask: interruptionsByTask,
        );
        if (relevantPolicies.contains(MissedPolicy.carryover)) {
          await _applyCarryoverLimits(referenceDate: date, taskType: taskType);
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

  Future<int> _applyDirectMissedConsequences({
    required DateTime referenceDate,
    required String? taskType,
  }) async {
    final cutoffDate = _dateOnly(referenceDate);
    final rows = await _pendingEntriesForPolicy(
      cutoffDate: cutoffDate,
      policy: MissedPolicy.direct,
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
      final effectiveAt = _addLocalDays(entry.scheduledDate, 1);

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
    required DateTime referenceDate,
    required String? taskType,
  }) async {
    final cutoffDate = _dateOnly(referenceDate);
    final rows = await _pendingEntriesForPolicy(
      cutoffDate: cutoffDate,
      policy: MissedPolicy.buffer,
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

      final effectiveAt = _addLocalDays(
        entry.scheduledDate,
        task.missedBufferDays + 1,
      );

      if (effectiveAt.isAfter(cutoffDate)) {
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
    required DateTime referenceDate,
    required String? taskType,
  }) async {
    final cutoffDate = _dateOnly(referenceDate);
    final rows = await _pendingEntriesForPolicy(
      cutoffDate: cutoffDate,
      policy: MissedPolicy.carryover,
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
    return query.get();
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
      return _isAfterCompletionDue(task, selectedDate, 7);
    }

    if (HabitRecurrence.isCustomAfterCompletion(task.recurrence)) {
      return _isAfterCompletionDue(
        task,
        selectedDate,
        HabitRecurrence.customAfterCompletionDays(task.recurrence),
      );
    }

    if (task.recurrence == HabitRecurrence.weeklyFixedDays) {
      return _isActiveOnWeekday(task, selectedDate.weekday);
    }

    if (task.recurrence == HabitRecurrence.monthlyFixedDays) {
      return _isActiveOnMonthDay(task, selectedDate);
    }

    if (task.recurrence == HabitRecurrence.none) {
      return false;
    }

    return true;
  }

  Future<int> _ensureEntriesForSingleDate({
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
      final isDue = await _isResolvedTaskDueOnDate(
        effectiveTask,
        date,
        trackingStart: task.startDate,
      );
      if (isDue) {
        dueTasks.add(effectiveTask);
      }
    }

    var createdCount = 0;
    final now = _now();

    for (final task in dueTasks) {
      if (_isPureTrackingTask(task)) {
        continue;
      }

      if (existingEntryDays[task.id]?.contains(dateKey) ?? false) {
        continue;
      }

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
  ) async {
    final openEntry =
        await (_database.select(_database.taskEntries)
              ..where(
                (entry) =>
                    entry.taskId.equals(task.id) &
                    entry.status.isIn({
                      TaskEntryStatus.pending,
                      TaskEntryStatus.noEntry,
                    }) &
                    entry.scheduledDate.isSmallerOrEqualValue(date),
              )
              ..orderBy([(entry) => OrderingTerm.asc(entry.scheduledDate)])
              ..limit(1))
            .getSingleOrNull();

    if (openEntry != null) {
      return _dateOnly(openEntry.scheduledDate) == date;
    }

    final lastFinalEntry =
        await (_database.select(_database.taskEntries)
              ..where(
                (entry) =>
                    entry.taskId.equals(task.id) &
                    entry.status.isIn(TaskEntryStatus.finalValues) &
                    entry.scheduledDate.isSmallerThanValue(date),
              )
              ..orderBy([
                (entry) => OrderingTerm.desc(entry.effectiveAt),
                (entry) => OrderingTerm.desc(entry.scheduledDate),
              ])
              ..limit(1))
            .getSingleOrNull();

    final lastEffectiveDate =
        lastFinalEntry?.effectiveAt ?? lastFinalEntry?.finalizedAt;

    if (lastEffectiveDate == null) {
      return true;
    }

    return !date.isBefore(_addLocalDays(lastEffectiveDate, intervalDays));
  }
}

bool _isPureTrackingTask(Aufgabe task) {
  return task.erfassungsmodus == TaskCaptureMode.value &&
      task.valueCommitment == TaskValueCommitment.pureTracking;
}

bool _isActiveOnWeekday(Aufgabe task, int weekday) {
  return task.activeWeekdays
      .split(',')
      .map(int.tryParse)
      .whereType<int>()
      .contains(weekday);
}

bool _isActiveOnMonthDay(Aufgabe task, DateTime date) {
  final selectedDays =
      task.activeWeekdays.split(',').map(int.tryParse).whereType<int>().toSet();

  return selectedDays.contains(date.day) ||
      (selectedDays.contains(_lastDayOfMonthValue) && _isLastDayOfMonth(date));
}

bool _isLastDayOfMonth(DateTime date) {
  final nextDay = _addLocalDays(date, 1);
  return nextDay.day == 1;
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

const _lastDayOfMonthValue = 32;

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

DateTime _addLocalDays(DateTime date, int days) =>
    DateTime(date.year, date.month, date.day + days);
