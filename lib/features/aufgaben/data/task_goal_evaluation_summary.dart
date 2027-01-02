import 'dart:math' as math;

import 'package:momentum/core/date/calendar_days.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/habit_recurrence.dart';
import 'package:momentum/features/aufgaben/data/task_analytics_summary.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';
import 'package:momentum/features/aufgaben/data/task_goal.dart';
import 'package:momentum/features/aufgaben/data/task_value_analytics_summary.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle.dart';
import 'package:momentum/features/aufgaben/data/task_value_bundle_analytics_summary.dart';
import 'package:momentum/features/aufgaben/data/task_value_type.dart';

abstract final class TaskGoalEvaluationState {
  static const noGoal = 'no_goal';
  static const unsupported = 'unsupported';
  static const noData = 'no_data';
  static const notEvaluated = 'not_evaluated';
  static const achieved = 'achieved';
  static const reachable = 'reachable';
  static const missed = 'missed';
}

class TaskGoalEvaluationSummary {
  const TaskGoalEvaluationSummary({
    required this.state,
    required this.goalType,
    required this.periodStart,
    required this.periodEnd,
    required this.windowDays,
    required this.requiredSuccessCount,
    required this.successCount,
    this.countedEntries = 0,
    required this.failureCount,
    required this.noEntryCount,
    required this.pendingCount,
    required this.totalInstanceCount,
    required this.message,
  });

  factory TaskGoalEvaluationSummary.noGoal({
    required DateTime today,
    required int windowDays,
  }) {
    final periodEnd = _dateOnly(today);
    final periodStart = calendarAddDays(periodEnd, 1 - windowDays);

    return TaskGoalEvaluationSummary(
      state: TaskGoalEvaluationState.noGoal,
      goalType: TaskGoalType.none,
      periodStart: periodStart,
      periodEnd: periodEnd,
      windowDays: windowDays,
      requiredSuccessCount: 0,
      successCount: 0,
      failureCount: 0,
      noEntryCount: 0,
      pendingCount: 0,
      totalInstanceCount: 0,
      message: 'Diese Aufgabe hat kein aktives Ziel.',
    );
  }

  factory TaskGoalEvaluationSummary.fromStatusSummary({
    required Aufgabe task,
    required TaskAnalyticsSummary summary,
    required DateTime today,
    TaskGoalPeriod? window,
  }) {
    final goalType = task.goalType;
    final period = window ?? TaskGoalPeriod.live(task, today);
    final windowDays = period.days;
    final periodEnd = period.end;
    final periodStart = period.start;

    if (goalType == TaskGoalType.none) {
      return TaskGoalEvaluationSummary.noGoal(
        today: today,
        windowDays: windowDays,
      );
    }

    if (!isSupportedStatusGoalForTask(task)) {
      return TaskGoalEvaluationSummary(
        state: TaskGoalEvaluationState.unsupported,
        goalType: goalType,
        periodStart: periodStart,
        periodEnd: periodEnd,
        windowDays: windowDays,
        requiredSuccessCount: 0,
        successCount: summary.successCount,
        failureCount: summary.failureCount,
        noEntryCount: summary.noEntryCount,
        pendingCount: summary.pendingCount,
        totalInstanceCount: summary.totalInstanceCount,
        message:
            'Dieser Zieltyp ist in der ersten Zielbewertung noch nicht umgesetzt.',
      );
    }

    final requiredSuccessCount = requiredSuccessesForTask(
      task,
      days: windowDays,
    );
    if (summary.totalInstanceCount == 0) {
      return TaskGoalEvaluationSummary(
        state: TaskGoalEvaluationState.noData,
        goalType: goalType,
        periodStart: periodStart,
        periodEnd: periodEnd,
        windowDays: windowDays,
        requiredSuccessCount: requiredSuccessCount,
        successCount: 0,
        failureCount: 0,
        noEntryCount: 0,
        pendingCount: 0,
        totalInstanceCount: 0,
        message: 'Noch keine Einträge im Zielzeitraum.',
      );
    }

    final counted = summary.goalCount(goalType);
    // Calendar periods may still have days ahead. Never read future answers.
    final remaining = period.remainingDays(task, today);
    final possibleSuccessCount = counted + summary.pendingCount + remaining;
    final state =
        counted >= requiredSuccessCount
            ? TaskGoalEvaluationState.achieved
            : possibleSuccessCount >= requiredSuccessCount
            ? TaskGoalEvaluationState.reachable
            : TaskGoalEvaluationState.missed;

    return TaskGoalEvaluationSummary(
      state: state,
      goalType: goalType,
      periodStart: periodStart,
      periodEnd: periodEnd,
      windowDays: windowDays,
      requiredSuccessCount: requiredSuccessCount,
      countedEntries: counted,
      successCount: summary.successCount,
      failureCount: summary.failureCount,
      noEntryCount: summary.noEntryCount,
      pendingCount: summary.pendingCount,
      totalInstanceCount: summary.totalInstanceCount,
      message: _messageForState(state),
    );
  }

  final String state;
  final String goalType;
  final DateTime periodStart;
  final DateTime periodEnd;
  final int windowDays;
  final int requiredSuccessCount;
  final int successCount;
  final int countedEntries;
  GoalCountMode get countMode => TaskGoalType.mode(goalType);
  final int failureCount;
  final int noEntryCount;
  final int pendingCount;
  final int totalInstanceCount;
  final String message;

  bool get hasGoal => state != TaskGoalEvaluationState.noGoal;

  bool get isSupported => state != TaskGoalEvaluationState.unsupported;

  bool get hasData => state != TaskGoalEvaluationState.noData;

  int get warningCount =>
      noEntryCount + (countMode == GoalCountMode.success ? failureCount : 0);
  bool get hasDataQualityWarning => warningCount > 0;

  double? get successProgress {
    if (requiredSuccessCount == 0) {
      return null;
    }

    return (countedEntries / requiredSuccessCount).clamp(0, 1).toDouble();
  }
}

class TaskValueGoalEvaluationSummary {
  const TaskValueGoalEvaluationSummary({
    required this.state,
    required this.goalType,
    required this.periodStart,
    required this.periodEnd,
    required this.windowDays,
    required this.targetValue,
    required this.actualValue,
    required this.recordedCount,
    required this.missingOrOpenCount,
    required this.valueType,
    required this.unitLabel,
    required this.message,
  });

  factory TaskValueGoalEvaluationSummary.fromValueSummary({
    required Aufgabe task,
    required TaskValueAnalyticsSummary summary,
    required DateTime today,
  }) {
    final windowDays = goalWindowDaysForTask(task);
    final periodEnd = _dateOnly(today);
    final periodStart = calendarAddDays(periodEnd, 1 - windowDays);
    final targetValue = valueGoalTargetForTask(task);

    if (task.goalType == TaskGoalType.none) {
      return TaskValueGoalEvaluationSummary(
        state: TaskGoalEvaluationState.noGoal,
        goalType: task.goalType,
        periodStart: periodStart,
        periodEnd: periodEnd,
        windowDays: windowDays,
        targetValue: targetValue,
        actualValue: null,
        recordedCount: summary.recordedCount,
        missingOrOpenCount: summary.missingOrOpenCount,
        valueType: summary.valueType,
        unitLabel: summary.unitLabel,
        message: 'Diese Aufgabe hat kein aktives Wertziel.',
      );
    }

    if (!isSupportedValueGoalForTask(task)) {
      return TaskValueGoalEvaluationSummary(
        state: TaskGoalEvaluationState.unsupported,
        goalType: task.goalType,
        periodStart: periodStart,
        periodEnd: periodEnd,
        windowDays: windowDays,
        targetValue: targetValue,
        actualValue: null,
        recordedCount: summary.recordedCount,
        missingOrOpenCount: summary.missingOrOpenCount,
        valueType: summary.valueType,
        unitLabel: summary.unitLabel,
        message:
            task.valueType == TaskValueType.timeOfDay
                ? 'Uhrzeiten können in dieser Version nur getrackt werden.'
                : 'Dieser Wertzieltyp wird noch nicht unterstützt.',
      );
    }

    final actualValue = switch (task.goalType) {
      TaskGoalType.valueSumMin => summary.sum,
      TaskGoalType.valueAverageMin ||
      TaskGoalType.valueAverageMax => summary.average,
      _ => null,
    };

    if (actualValue == null || summary.recordedCount == 0) {
      return TaskValueGoalEvaluationSummary(
        state: TaskGoalEvaluationState.noData,
        goalType: task.goalType,
        periodStart: periodStart,
        periodEnd: periodEnd,
        windowDays: windowDays,
        targetValue: targetValue,
        actualValue: actualValue,
        recordedCount: summary.recordedCount,
        missingOrOpenCount: summary.missingOrOpenCount,
        valueType: summary.valueType,
        unitLabel: summary.unitLabel,
        message: 'Noch keine berechenbaren Werte im Zielzeitraum.',
      );
    }

    final achieved = switch (task.goalType) {
      TaskGoalType.valueAverageMax => actualValue <= targetValue,
      _ => actualValue >= targetValue,
    };
    final hasWarning = summary.missingOrOpenCount > 0;
    final state =
        achieved
            ? hasWarning
                ? TaskGoalEvaluationState.reachable
                : TaskGoalEvaluationState.achieved
            : TaskGoalEvaluationState.missed;

    return TaskValueGoalEvaluationSummary(
      state: state,
      goalType: task.goalType,
      periodStart: periodStart,
      periodEnd: periodEnd,
      windowDays: windowDays,
      targetValue: targetValue,
      actualValue: actualValue,
      recordedCount: summary.recordedCount,
      missingOrOpenCount: summary.missingOrOpenCount,
      valueType: summary.valueType,
      unitLabel: summary.unitLabel,
      message: switch (state) {
        TaskGoalEvaluationState.achieved => 'Wertziel erreicht.',
        TaskGoalEvaluationState.reachable =>
          'Wertziel rechnerisch erreicht, aber die Datenbasis ist unvollständig.',
        TaskGoalEvaluationState.missed => 'Wertziel nicht erreicht.',
        _ => 'Keine Wertzielbewertung verfügbar.',
      },
    );
  }

  factory TaskValueGoalEvaluationSummary.fromBundleSummary({
    required TaskValueBundleAnalyticsSummary summary,
    required DateTime today,
  }) {
    final version = summary.version;
    final windowDays = goalWindowDaysForBundle(version);
    final periodEnd = _dateOnly(today);
    final periodStart = calendarAddDays(periodEnd, 1 - windowDays);
    final targetValue = valueGoalTargetForBundle(version);
    final valueView = _bundleValueView(summary);

    if (version.goalType == TaskGoalType.none) {
      return TaskValueGoalEvaluationSummary(
        state: TaskGoalEvaluationState.noGoal,
        goalType: version.goalType,
        periodStart: periodStart,
        periodEnd: periodEnd,
        windowDays: windowDays,
        targetValue: targetValue,
        actualValue: null,
        recordedCount: summary.completeCount,
        missingOrOpenCount: _bundleMissingOrOpenCount(summary),
        valueType: valueView.valueType,
        unitLabel: valueView.unitLabel,
        message: 'Dieses Bündel hat kein aktives Wertziel.',
      );
    }

    if (!isSupportedValueGoalForBundle(version)) {
      return TaskValueGoalEvaluationSummary(
        state: TaskGoalEvaluationState.unsupported,
        goalType: version.goalType,
        periodStart: periodStart,
        periodEnd: periodEnd,
        windowDays: windowDays,
        targetValue: targetValue,
        actualValue: null,
        recordedCount: summary.completeCount,
        missingOrOpenCount: _bundleMissingOrOpenCount(summary),
        valueType: valueView.valueType,
        unitLabel: valueView.unitLabel,
        message: 'Dieser Bündel-Zieltyp wird nicht unterstützt.',
      );
    }

    final actualValue = switch (version.goalType) {
      TaskGoalType.valueSumMin => summary.sum,
      TaskGoalType.valueAverageMin ||
      TaskGoalType.valueAverageMax => summary.average,
      _ => null,
    };

    if (actualValue == null || summary.completeCount == 0) {
      return TaskValueGoalEvaluationSummary(
        state: TaskGoalEvaluationState.noData,
        goalType: version.goalType,
        periodStart: periodStart,
        periodEnd: periodEnd,
        windowDays: windowDays,
        targetValue: targetValue,
        actualValue: actualValue,
        recordedCount: summary.completeCount,
        missingOrOpenCount: _bundleMissingOrOpenCount(summary),
        valueType: valueView.valueType,
        unitLabel: valueView.unitLabel,
        message: 'Noch keine berechenbaren Bündelwerte im Zielzeitraum.',
      );
    }

    final achieved = switch (version.goalType) {
      TaskGoalType.valueAverageMax => actualValue <= targetValue,
      _ => actualValue >= targetValue,
    };
    final hasWarning = _bundleMissingOrOpenCount(summary) > 0;
    final state =
        achieved
            ? hasWarning
                ? TaskGoalEvaluationState.reachable
                : TaskGoalEvaluationState.achieved
            : TaskGoalEvaluationState.missed;

    return TaskValueGoalEvaluationSummary(
      state: state,
      goalType: version.goalType,
      periodStart: periodStart,
      periodEnd: periodEnd,
      windowDays: windowDays,
      targetValue: targetValue,
      actualValue: actualValue,
      recordedCount: summary.completeCount,
      missingOrOpenCount: _bundleMissingOrOpenCount(summary),
      valueType: valueView.valueType,
      unitLabel: valueView.unitLabel,
      message: switch (state) {
        TaskGoalEvaluationState.achieved => 'Bündel-Wertziel erreicht.',
        TaskGoalEvaluationState.reachable =>
          'Bündel-Wertziel rechnerisch erreicht, aber die Datenbasis ist unvollständig.',
        TaskGoalEvaluationState.missed => 'Bündel-Wertziel nicht erreicht.',
        _ => 'Keine Bündel-Wertzielbewertung verfügbar.',
      },
    );
  }

  final String state;
  final String goalType;
  final DateTime periodStart;
  final DateTime periodEnd;
  final int windowDays;
  final double targetValue;
  final double? actualValue;
  final int recordedCount;
  final int missingOrOpenCount;
  final String valueType;
  final String unitLabel;
  final String message;

  bool get hasGoal => state != TaskGoalEvaluationState.noGoal;

  bool get isSupported => state != TaskGoalEvaluationState.unsupported;

  bool get hasData => state != TaskGoalEvaluationState.noData;

  bool get hasDataQualityWarning => missingOrOpenCount > 0;
}

class TaskGoalPlannedChange {
  const TaskGoalPlannedChange({
    required this.validFrom,
    required this.goalType,
    required this.goalValue,
    required this.goalWindowDays,
    required this.goalPeriod,
    required this.goalPeriodAlignment,
  });

  final DateTime validFrom;
  final String goalType;
  final int goalValue;
  final int? goalWindowDays;
  final String goalPeriod;
  final String goalPeriodAlignment;
}

class TaskGoalHistorySummary {
  const TaskGoalHistorySummary({
    required this.hasGoal,
    required this.isSupported,
    required this.windowDays,
    required this.requiredSuccessCount,
    required this.blocks,
  });

  factory TaskGoalHistorySummary.fromEntries({
    required Aufgabe task,
    required List<TaskEntry> entries,
    required DateTime today,
  }) {
    final windowDays = TaskGoalPeriod.live(task, today).days;
    final requiredSuccessCount = requiredSuccessesForTask(
      task,
      days: windowDays,
    );

    if (task.goalType == TaskGoalType.none) {
      return TaskGoalHistorySummary(
        hasGoal: false,
        isSupported: false,
        windowDays: windowDays,
        requiredSuccessCount: requiredSuccessCount,
        blocks: const [],
      );
    }

    if (!isSupportedStatusGoalForTask(task)) {
      return TaskGoalHistorySummary(
        hasGoal: true,
        isSupported: false,
        windowDays: windowDays,
        requiredSuccessCount: requiredSuccessCount,
        blocks: const [],
      );
    }

    final referenceDate = _dateOnly(today);
    var blockStart = _dateOnly(task.startDate);
    final sortedEntries = [...entries]..sort((first, second) {
      return first.scheduledDate.compareTo(second.scheduledDate);
    });
    final blocks = <TaskGoalHistoryBlock>[];

    while (true) {
      final period = TaskGoalPeriod.block(task, blockStart);
      final blockEnd = period.end;
      if (!blockEnd.isBefore(referenceDate)) {
        break;
      }

      final blockEntries =
          sortedEntries.where((entry) {
            final date = _dateOnly(entry.scheduledDate);
            return !date.isBefore(blockStart) && !date.isAfter(blockEnd);
          }).toList();

      blocks.add(
        TaskGoalHistoryBlock.fromEntries(
          periodStart: blockStart,
          periodEnd: blockEnd,
          goalType: task.goalType,
          requiredSuccessCount: requiredSuccessesForTask(
            task,
            days: period.days,
          ),
          forceNotEvaluated: blockStart.isAfter(period.start),
          notEvaluatedMessage: partialPeriodMessage,
          entries: blockEntries,
        ),
      );

      blockStart = calendarAddDays(blockEnd, 1);
    }

    return TaskGoalHistorySummary(
      hasGoal: true,
      isSupported: true,
      windowDays: windowDays,
      requiredSuccessCount: requiredSuccessCount,
      blocks: blocks.reversed.toList(growable: false),
    );
  }

  final bool hasGoal;
  final bool isSupported;
  final int windowDays;
  final int requiredSuccessCount;
  final List<TaskGoalHistoryBlock> blocks;

  int get evaluatedBlockCount =>
      blocks.where((block) => block.isEvaluated).length;

  int get achievedBlockCount =>
      blocks
          .where((block) => block.state == TaskGoalEvaluationState.achieved)
          .length;

  double? get achievedRate {
    final evaluated = evaluatedBlockCount;
    if (evaluated == 0) {
      return null;
    }

    return achievedBlockCount / evaluated;
  }
}

class TaskGoalHistoryBlock {
  const TaskGoalHistoryBlock({
    required this.goalType,
    required this.countedEntries,
    required this.state,
    required this.periodStart,
    required this.periodEnd,
    required this.requiredSuccessCount,
    required this.successCount,
    required this.failureCount,
    required this.noEntryCount,
    required this.pendingCount,
    required this.totalInstanceCount,
    required this.message,
  });

  final String goalType;
  final int countedEntries;

  factory TaskGoalHistoryBlock.fromEntries({
    required String goalType,
    required DateTime periodStart,
    required DateTime periodEnd,
    required int requiredSuccessCount,
    required List<TaskEntry> entries,
    bool forceNotEvaluated = false,
    String? notEvaluatedMessage,
  }) {
    final summary = TaskAnalyticsSummary.fromEntries(
      entries: entries,
      today: periodEnd,
    );
    final counted = summary.goalCount(goalType);
    final (state, message) = switch (summary) {
      _ when forceNotEvaluated => (
        TaskGoalEvaluationState.notEvaluated,
        notEvaluatedMessage ??
            'Nicht gewertet, weil der Zielblock nicht eindeutig bewertbar ist.',
      ),
      TaskAnalyticsSummary(totalInstanceCount: 0) => (
        TaskGoalEvaluationState.noData,
        'Nicht gewertet, weil im Zielblock keine Einträge liegen.',
      ),
      TaskAnalyticsSummary(pendingCount: > 0) => (
        TaskGoalEvaluationState.notEvaluated,
        'Nicht gewertet, weil im abgeschlossenen Zielblock noch offene Einträge liegen.',
      ),
      _ when counted >= requiredSuccessCount => (
        TaskGoalEvaluationState.achieved,
        'Zielblock erreicht.',
      ),
      _ => (TaskGoalEvaluationState.missed, 'Zielblock nicht erreicht.'),
    };
    return TaskGoalHistoryBlock(
      goalType: goalType,
      countedEntries: counted,
      state: state,
      periodStart: periodStart,
      periodEnd: periodEnd,
      requiredSuccessCount: requiredSuccessCount,
      successCount: summary.successCount,
      failureCount: summary.failureCount,
      noEntryCount: summary.noEntryCount,
      pendingCount: summary.pendingCount,
      totalInstanceCount: entries.length,
      message: message,
    );
  }

  final String state;
  final DateTime periodStart;
  final DateTime periodEnd;
  final int requiredSuccessCount;
  final int successCount;
  final int failureCount;
  final int noEntryCount;
  final int pendingCount;
  final int totalInstanceCount;
  final String message;

  bool get isEvaluated =>
      state == TaskGoalEvaluationState.achieved ||
      state == TaskGoalEvaluationState.missed;
}

const partialPeriodMessage =
    'Dieser Zeitraum war beim Start schon angebrochen und zählt nicht zur Zielquote.';

class TaskGoalPeriod {
  const TaskGoalPeriod(this.start, this.end);

  final DateTime start;
  final DateTime end;
  int get days => calendarDaysBetween(start, end) + 1;

  int remainingDays(Aufgabe task, DateTime today) {
    if (task.recurrence == HabitRecurrence.daily) {
      final tomorrow = calendarAddDays(today, 1);
      final first =
          task.startDate.isAfter(tomorrow) ? task.startDate : tomorrow;
      final last = task.endDate?.isBefore(end) == true ? task.endDate! : end;
      return math.max(0, calendarDaysBetween(first, last) + 1);
    }
    var count = 0;
    for (
      var day = calendarAddDays(today, 1);
      !day.isAfter(end);
      day = calendarAddDays(day, 1)
    ) {
      if (task.endDate != null && day.isAfter(task.endDate!)) break;
      if (day.isBefore(_dateOnly(task.startDate))) continue;
      if (HabitRecurrence.matchesCalendarDay(
        task.recurrence,
        task.activeWeekdays,
        day,
      )) {
        count++;
      }
    }
    return count;
  }

  static bool _usesPeriod(Aufgabe task) {
    final type = TaskGoalType.base(task.goalType);
    return type == TaskGoalType.countPerPeriod ||
        type == TaskGoalType.percentage;
  }

  /// Rolling goals look back from today. Period goals use the same boundaries
  /// for live progress, history and scheduled edits.
  factory TaskGoalPeriod.live(Aufgabe task, DateTime today) {
    if (_usesPeriod(task)) return TaskGoalPeriod.block(task, today);
    final end = _dateOnly(today);
    return TaskGoalPeriod(calendarAddDays(end, 1 - _fixedDays(task)), end);
  }

  factory TaskGoalPeriod.block(Aufgabe task, DateTime date) {
    final origin = _dateOnly(task.startDate);
    final day = _dateOnly(date);
    final calendar = task.goalPeriodAlignment == GoalPeriodAlignment.calendar;
    if (_usesPeriod(task)) {
      if (task.goalPeriod == GoalPeriod.month) {
        // Always use the original anchor, including after a short February.
        final anchor = calendar ? 1 : origin.day;
        DateTime boundary(int offset) {
          final month = day.month + offset;
          final last = DateTime(day.year, month + 1, 0).day;
          return DateTime(day.year, month, math.min(anchor, last));
        }

        final offset = day.isBefore(boundary(0)) ? -1 : 0;
        return TaskGoalPeriod(
          boundary(offset),
          calendarAddDays(boundary(offset + 1), -1),
        );
      }
      if (calendar && task.goalPeriod == GoalPeriod.week) {
        final start = calendarAddDays(day, DateTime.monday - day.weekday);
        return TaskGoalPeriod(start, calendarAddDays(start, 6));
      }
    }
    final length = _fixedDays(task);
    final elapsed = math.max(0, calendarDaysBetween(origin, day));
    final start = calendarAddDays(origin, (elapsed ~/ length) * length);
    return TaskGoalPeriod(start, calendarAddDays(start, length - 1));
  }

  static int _fixedDays(Aufgabe task) {
    if (TaskGoalType.usesWindowDays(task.goalType, task.goalPeriod)) {
      final days = task.goalWindowDays ?? 7;
      return days < 1 ? 7 : days;
    }
    return 7;
  }
}

int goalWindowDaysForTask(Aufgabe task, {DateTime? date}) =>
    TaskGoalPeriod.live(task, date ?? task.startDate).days;

int goalWindowDaysForBundle(TaskValueBundleVersion version) {
  if (!isValueGoalType(version.goalType)) {
    return 7;
  }

  return math.max(1, version.goalWindowDays ?? 7);
}

int requiredSuccessesForTask(Aufgabe task, {required int days}) {
  if (TaskGoalType.base(task.goalType) == TaskGoalType.percentage) {
    return math.max(1, GoalPeriod.requiredDays(task.goalValue, days));
  }

  return math.max(1, task.goalValue);
}

double valueGoalTargetForTask(Aufgabe task) {
  if (task.valueType == TaskValueType.duration) {
    return task.goalValue * 60;
  }

  return task.goalValue.toDouble();
}

double valueGoalTargetForBundle(TaskValueBundleVersion version) {
  if (version.bundleType == TaskValueBundleType.timeInterval) {
    return version.goalValue * 60;
  }

  return version.goalValue.toDouble();
}

bool isValueGoalType(String goalType) {
  return goalType == TaskGoalType.valueSumMin ||
      goalType == TaskGoalType.valueAverageMin ||
      goalType == TaskGoalType.valueAverageMax;
}

DateTime currentGoalBlockStartForTask(Aufgabe task, DateTime date) =>
    TaskGoalPeriod.block(task, date).start;

DateTime nextGoalBlockStartForTask(Aufgabe task, DateTime date) =>
    calendarAddDays(TaskGoalPeriod.block(task, date).end, 1);

bool isSupportedStatusGoalForTask(Aufgabe task) =>
    TaskGoalType.isCountGoal(task.goalType) &&
    TaskGoalType.allowsMode(task.goalType, task.taskType, task.erfassungsmodus);

bool isSupportedValueGoalForTask(Aufgabe task) {
  if (!isValueGoalType(task.goalType)) {
    return false;
  }

  return task.erfassungsmodus == TaskCaptureMode.value &&
      (task.valueType == TaskValueType.number ||
          task.valueType == TaskValueType.duration);
}

bool isSupportedValueGoalForBundle(TaskValueBundleVersion version) {
  if (!isValueGoalType(version.goalType)) {
    return false;
  }

  if (version.goalType == TaskGoalType.valueSumMin &&
      version.bundleType == TaskValueBundleType.timeInterval) {
    return false;
  }

  return version.bundleType == TaskValueBundleType.timeInterval ||
      version.bundleType == TaskValueBundleType.difference ||
      version.bundleType == TaskValueBundleType.sum;
}

int _bundleMissingOrOpenCount(TaskValueBundleAnalyticsSummary summary) {
  return summary.partialCount +
      summary.missingCount +
      summary.notCalculableCount;
}

_BundleValueView _bundleValueView(TaskValueBundleAnalyticsSummary summary) {
  for (final point in summary.points) {
    final calculation = point.bundleForDate.calculation;
    if (calculation != null) {
      return _BundleValueView(
        valueType: calculation.valueType,
        unitLabel: calculation.unitLabel,
      );
    }
  }

  if (summary.version.bundleType == TaskValueBundleType.timeInterval) {
    return const _BundleValueView(valueType: TaskValueType.duration);
  }

  return const _BundleValueView(valueType: TaskValueType.number);
}

class _BundleValueView {
  const _BundleValueView({required this.valueType, this.unitLabel = ''});

  final String valueType;
  final String unitLabel;
}

String _messageForState(String state) {
  return switch (state) {
    TaskGoalEvaluationState.achieved => 'Ziel im aktuellen Fenster erreicht.',
    TaskGoalEvaluationState.reachable => 'Du kannst dein Ziel noch erreichen.',
    TaskGoalEvaluationState.missed =>
      'Ziel im aktuellen Fenster nicht mehr erreichbar.',
    _ => 'Keine Zielbewertung verfügbar.',
  };
}

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);
