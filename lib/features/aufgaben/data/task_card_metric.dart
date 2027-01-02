import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';
import 'package:momentum/features/aufgaben/data/task_goal.dart';
import 'package:momentum/features/aufgaben/data/task_goal_evaluation_summary.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';

abstract final class TaskCardMetricTone {
  static const neutral = 'neutral';
  static const good = 'good';
  static const warning = 'warning';
  static const bad = 'bad';
}

class TaskCardMetric {
  const TaskCardMetric({
    required this.label,
    required this.value,
    required this.tone,
    this.detail,
    this.week,
    this.implicitStatus = false,
  });

  final String label;
  final String value;
  final String tone;
  final String? detail;
  final TaskCardWeek? week;
  final bool implicitStatus;
}

/// Selected week and effective goal definition. A shared card may only know
/// its target when the authorized history is incomplete.
class TaskCardWeek {
  const TaskCardWeek._(this.task, this.period, this.target, this.summary);

  final Aufgabe task;
  final TaskGoalPeriod period;
  final int target;
  final TaskGoalEvaluationSummary? summary;

  /// Missing days and older cached rows without a manual/automatic origin
  /// cannot establish the count for a goal that depends on active answers.
  int? sharedCount(
    Iterable<({String? status, String? origin, bool negative})> days,
  ) {
    final mode = TaskGoalType.mode(task.goalType);
    var count = 0;
    for (final day in days) {
      final status = day.status;
      if (status == null) return null;
      if (!TaskEntryStatus.isFinal(status)) continue;
      if (mode == GoalCountMode.success) {
        if (status == TaskEntryStatus.success) count++;
        continue;
      }
      if (day.origin == null) return null;
      if (day.origin == TaskEntryResolutionOrigin.manual &&
          (mode == GoalCountMode.active || day.negative)) {
        count++;
      }
    }
    return count;
  }

  static TaskCardWeek? forDay(
    Aufgabe task,
    DateTime day, {
    TaskGoalEvaluationSummary? summary,
  }) {
    final type = TaskGoalType.base(task.goalType);
    if (task.taskType != TaskTypes.habit ||
        task.goalPeriod != GoalPeriod.week ||
        (type != TaskGoalType.countPerPeriod &&
            type != TaskGoalType.percentage) ||
        !isSupportedStatusGoalForTask(task)) {
      return null;
    }
    final period =
        summary == null
            ? TaskGoalPeriod.live(task, day)
            : TaskGoalPeriod(summary.periodStart, summary.periodEnd);
    return TaskCardWeek._(
      task,
      period,
      summary?.requiredSuccessCount ??
          requiredSuccessesForTask(task, days: period.days),
      summary,
    );
  }
}
