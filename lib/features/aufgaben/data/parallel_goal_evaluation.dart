part of 'aufgaben_repository.dart';

extension ParallelGoalEvaluation on AufgabenRepository {
  /// Use the goal definitions effective on the selected day. A historical
  /// answer correction updates the result, never the rule that evaluated it.
  Future<List<GoalProgress>> parallelGoals(
    Aufgabe task,
    DateTime on, {
    GoalSet? loaded,
  }) async {
    final day = _dateOnly(on);
    final set = loaded ?? await GoalSet.load(_database, task.id, on: day);
    if (set.additional.isEmpty &&
        task.goalType == TaskGoalType.none &&
        !day.isBefore(_dateOnly(_now()))) {
      return const [];
    }
    final base = await _taskWithGoalDefinitionForDate(task, day);
    final original = GoalRule.fromTask(base);
    final goals = set.withOriginal(original);
    if (goals.isEmpty) return const [];
    final selected = set.displayId(original);
    final gaps = await _interruptionsForTask(task.id);
    final rows = <GoalProgress>[];
    for (final rule in goals) {
      if (rule.state == GoalState.archived) continue;
      final current = rule.apply(base);
      final period =
          rule.rollingDays
              ? TaskGoalPeriod(calendarAddDays(day, 1 - rule.days), day)
              : TaskGoalPeriod.live(current, day);
      GoalProgress row(String result, [bool achieved = false]) => GoalProgress(
        rule,
        result,
        isMain: selected == rule.id,
        achieved: achieved,
      );
      if (!rule.active) {
        rows.add(row('Pausiert'));
      } else if (_interruptionsIntersect(gaps, period.start, period.end)) {
        rows.add(row('Ohne Wertung · Auszeit'));
      } else if (isSupportedValueGoalForTask(current)) {
        final summary = await getTaskValueAnalyticsSummaryForPeriodRange(
          task: current,
          from: period.start,
          to: day,
          today: day,
        );
        final evaluation = TaskValueGoalEvaluationSummary.fromValueSummary(
          task: current,
          summary: summary,
          today: day,
        );
        final raw = evaluation.actualValue;
        final amount =
            raw == null
                ? null
                : current.valueType == TaskValueType.duration
                ? raw / 60
                : raw;
        final text = amount
            ?.toStringAsFixed(2)
            .replaceFirst(RegExp(r'\.?0+$'), '')
            .replaceFirst('.', ',');
        rows.add(
          row(
            text == null
                ? 'Noch keine Messung'
                : '$text ${GoalProgress.unit(current)}'.trim(),
            evaluation.state == TaskGoalEvaluationState.achieved,
          ),
        );
      } else if (isSupportedStatusGoalForTask(current) ||
          rule.type == TaskGoalType.maxFailures) {
        final summary = await getTaskAnalyticsSummary(
          taskId: task.id,
          from: period.start,
          to: day,
          today: day,
        );
        if (summary.totalInstanceCount == 0) {
          rows.add(row('Noch keine Einträge'));
        } else if (rule.type == TaskGoalType.maxFailures) {
          rows.add(
            row(
              '${summary.failureCount} von max. ${rule.value}',
              summary.failureCount <= rule.value && summary.pendingCount == 0,
            ),
          );
        } else {
          final evaluation = TaskGoalEvaluationSummary.fromStatusSummary(
            task: current,
            summary: summary,
            today: day,
            window: period,
          );
          final count = evaluation.countedEntries;
          final value =
              TaskGoalType.base(rule.type) == TaskGoalType.percentage
                  ? '${(100 * count / period.days).toStringAsFixed(1).replaceFirst(RegExp(r"\.0$"), "").replaceFirst(".", ",")} %'
                  : '$count von ${evaluation.requiredSuccessCount}';
          rows.add(
            row(value, evaluation.state == TaskGoalEvaluationState.achieved),
          );
        }
      } else {
        rows.add(row('Ziel prüfen'));
      }
    }
    return rows;
  }
}
