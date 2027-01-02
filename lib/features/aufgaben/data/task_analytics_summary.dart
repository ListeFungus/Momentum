import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/missed_policy.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';
import 'package:momentum/features/aufgaben/data/task_goal.dart';

class TaskAnalyticsSummary {
  const TaskAnalyticsSummary({
    required this.dueCount,
    required this.totalInstanceCount,
    required this.successCount,
    this.recordedCount = 0,
    this.negativeAnswerCount = 0,
    this.activeEntryCount = 0,
    required this.failureCount,
    required this.noEntryCount,
    required this.pendingCount,
    this.overdueEntryCount = 0,
    this.overdueDays = 0,
    this.bufferCompletionCount = 0,
    this.manualResolutionCount = 0,
    this.automaticResolutionCount = 0,
  });

  factory TaskAnalyticsSummary.fromEntries({
    required List<TaskEntry> entries,
    DateTime? today,
  }) {
    final referenceDate = _dateOnly(today ?? DateTime.now());

    var successCount = 0;
    var recordedCount = 0;
    var failureCount = 0;
    var noEntryCount = 0;
    var pendingCount = 0;
    var dueCount = 0;
    var overdueEntryCount = 0;
    var overdueDays = 0;
    var bufferCompletionCount = 0;
    var manualResolutionCount = 0;
    var automaticResolutionCount = 0;
    var negativeAnswerCount = 0;
    var activeEntryCount = 0;

    for (final entry in entries) {
      final scheduledDate = _dateOnly(entry.scheduledDate);
      switch (entry.status) {
        case TaskEntryStatus.success:
          successCount++;
          break;
        case TaskEntryStatus.recorded:
          recordedCount++;
          break;
        case TaskEntryStatus.failure:
          failureCount++;
          break;
        case TaskEntryStatus.noEntry:
          noEntryCount++;
          break;
        case TaskEntryStatus.pending:
          pendingCount++;
          break;
      }

      if (TaskEntryStatus.isResolved(entry.status) &&
          !scheduledDate.isAfter(referenceDate)) {
        dueCount++;
      }

      if (TaskEntryStatus.isResolved(entry.status)) {
        if (entry.resolutionOrigin == TaskEntryResolutionOrigin.manual) {
          manualResolutionCount++;
          // Manual no_entry is neutral. Only actual answers and values count.
          if (TaskEntryStatus.isFinal(entry.status)) {
            activeEntryCount++;
            if (entry.checkboxValue == false) negativeAnswerCount++;
          }
        } else if (entry.resolutionOrigin ==
            TaskEntryResolutionOrigin.automatic) {
          automaticResolutionCount++;
        }

        if (entry.appliedMissedPolicy == MissedPolicy.buffer &&
            entry.resolutionOrigin == TaskEntryResolutionOrigin.manual) {
          bufferCompletionCount++;
        }
      }

      if (entry.status == TaskEntryStatus.pending &&
          scheduledDate.isBefore(referenceDate)) {
        overdueEntryCount++;
        overdueDays += referenceDate.difference(scheduledDate).inDays;
      }
    }

    return TaskAnalyticsSummary(
      negativeAnswerCount: negativeAnswerCount,
      activeEntryCount: activeEntryCount,
      dueCount: dueCount,
      totalInstanceCount: entries.length,
      successCount: successCount,
      recordedCount: recordedCount,
      failureCount: failureCount,
      noEntryCount: noEntryCount,
      pendingCount: pendingCount,
      overdueEntryCount: overdueEntryCount,
      overdueDays: overdueDays,
      bufferCompletionCount: bufferCompletionCount,
      manualResolutionCount: manualResolutionCount,
      automaticResolutionCount: automaticResolutionCount,
    );
  }

  final int dueCount;
  final int totalInstanceCount;
  final int successCount;
  final int recordedCount;
  final int negativeAnswerCount;
  final int activeEntryCount;

  int goalCount(String goalType) => switch (TaskGoalType.mode(goalType)) {
    GoalCountMode.success => successCount,
    GoalCountMode.negative => negativeAnswerCount,
    GoalCountMode.active => activeEntryCount,
  };

  final int failureCount;
  final int noEntryCount;
  final int pendingCount;
  final int overdueEntryCount;
  final int overdueDays;
  final int bufferCompletionCount;
  final int manualResolutionCount;
  final int automaticResolutionCount;

  int get positiveCompletionCount => successCount + recordedCount;

  int get answeredCount => successCount + failureCount;

  int get resolvedCount =>
      successCount + recordedCount + failureCount + noEntryCount;

  double? get strictSuccessRate {
    if (dueCount == 0) {
      return null;
    }

    return successCount / dueCount;
  }

  double? get valuedSuccessRate {
    if (answeredCount == 0) {
      return null;
    }

    return successCount / answeredCount;
  }

  double? get completionRate {
    if (totalInstanceCount == 0) {
      return null;
    }

    return resolvedCount / totalInstanceCount;
  }

  double? get averageOverdueDays {
    if (overdueEntryCount == 0) {
      return null;
    }

    return overdueDays / overdueEntryCount;
  }
}

class OneTimeTaskAnalyticsSummary {
  const OneTimeTaskAnalyticsSummary({
    required this.totalCount,
    required this.successCount,
    this.recordedCount = 0,
    required this.failureCount,
    required this.noEntryCount,
    required this.pendingCount,
    required this.beforeDueCount,
    required this.onDueCount,
    required this.afterDueCount,
    required this.manualResolutionCount,
    required this.automaticResolutionCount,
    required this.totalDaysToCompletion,
    required this.completedWithDurationCount,
    required this.totalDueDeviationDays,
    required this.completedWithDueDateCount,
    required this.totalCurrentOverdueDays,
    required this.currentOverdueCount,
  });

  final int totalCount;
  final int successCount;
  final int recordedCount;
  final int failureCount;
  final int noEntryCount;
  final int pendingCount;
  final int beforeDueCount;
  final int onDueCount;
  final int afterDueCount;
  final int manualResolutionCount;
  final int automaticResolutionCount;
  final int totalDaysToCompletion;
  final int completedWithDurationCount;
  final int totalDueDeviationDays;
  final int completedWithDueDateCount;
  final int totalCurrentOverdueDays;
  final int currentOverdueCount;

  int get resolvedCount =>
      successCount + recordedCount + failureCount + noEntryCount;

  int get onTimeCount => beforeDueCount + onDueCount;

  double? get onTimeRate {
    if (completedWithDueDateCount == 0) {
      return null;
    }

    return onTimeCount / completedWithDueDateCount;
  }

  double? get averageDaysToCompletion {
    if (completedWithDurationCount == 0) {
      return null;
    }

    return totalDaysToCompletion / completedWithDurationCount;
  }

  double? get averageDueDeviationDays {
    if (completedWithDueDateCount == 0) {
      return null;
    }

    return totalDueDeviationDays / completedWithDueDateCount;
  }

  double? get averageCurrentOverdueDays {
    if (currentOverdueCount == 0) {
      return null;
    }

    return totalCurrentOverdueDays / currentOverdueCount;
  }
}

DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);
