import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/date/calendar_days.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';
import 'package:momentum/features/aufgaben/data/task_entries_tabelle.dart';
import 'package:momentum/features/aufgaben/data/task_value_commitment.dart';
import 'package:momentum/features/aufgaben/data/task_value_type.dart';
import 'package:momentum/features/aufgaben/data/task_value_unit.dart';
import 'package:momentum/features/aufgaben/data/task_types.dart';

import 'project_goals.dart';
import 'project_timeline.dart';

bool isGoalTask(Aufgabe task) =>
    task.taskType == TaskTypes.task &&
    task.valueCommitment != TaskValueCommitment.pureTracking;

String _unit(String key, String label) => switch (key) {
  TaskValueUnitKey.none => '',
  TaskValueUnitKey.custom => label.trim(),
  _ => key,
};
String? goalSourceUnit(Aufgabe task) => switch (task.valueType) {
  TaskValueType.number => _unit(task.valueUnitKey, task.valueUnitLabel),
  TaskValueType.duration => 'min',
  _ => null,
};
bool acceptsGoalSource(ProjectGoalKind kind, Aufgabe task) =>
    task.trashedAt == null &&
    !task.isPrivate &&
    switch (kind) {
      ProjectGoalKind.tasks => isGoalTask(task),
      ProjectGoalKind.measure => goalSourceUnit(task) != null,
      ProjectGoalKind.regularity => true,
      ProjectGoalKind.period => false,
    };

typedef GoalEntry = ({TaskEntry entry, TaskEntryValue? value});
typedef GoalSample = ({DateTime date, double amount});

class ProjectGoalEvaluation {
  ProjectGoalEvaluation({
    required this.projectId,
    required this.today,
    required this.sources,
    required this.entries,
    required this.readings,
    ProjectTimeline? timeline,
    this.excluded,
    this.excludedForAll,
  }) : timeline = timeline ?? ProjectTimeline();
  final ProjectTimeline timeline;
  final bool Function(String, DateTime)? excluded, excludedForAll;
  final String projectId;
  final DateTime today;
  final Map<String, Aufgabe> sources;
  final Map<String, List<GoalEntry>> entries;
  final List<ProjectGoalReading> readings;

  String? sourceProblem(ProjectGoal goal) {
    for (final id in goal.sources) {
      final task = sources[id];
      if (task == null || !acceptsGoalSource(goal.kind, task)) {
        return 'Eine Quelle ist nicht mehr verfügbar. Wähle eine andere Quelle.';
      }
      if (goal.kind == ProjectGoalKind.measure &&
          goalSourceUnit(task) != goal.unit) {
        return 'Die Einheit hat sich geändert. Prüfe Quelle und Zielwert.';
      }
    }
    return null;
  }

  List<GoalEntry> _events(ProjectGoal g, String id) => [
    for (final e in entries[id] ?? const <GoalEntry>[])
      if (!(excluded?.call(id, calendarDay(e.entry.scheduledDate)) ?? false) &&
          g.includes(
            g.kind == ProjectGoalKind.tasks &&
                    timeline.carriedEntries.contains(e.entry.id)
                ? timeline.start!
                : calendarDay(e.entry.scheduledDate),
          ) &&
          !calendarDay(e.entry.scheduledDate).isAfter(today))
        e,
  ];

  /// Readings arrive in chronological order, including multiple same-day inputs.
  List<GoalSample> samples(ProjectGoal goal, {bool fullHistory = false}) {
    if (goal.direct) {
      return [
        for (final r in readings)
          if (r.goalId == goal.id &&
              (fullHistory || goal.includes(parseGoalDay(r.day))) &&
              r.day.compareTo(goalDay(today)) <= 0)
            (date: parseGoalDay(r.day), amount: r.amount),
      ];
    }
    final id = goal.sources.single;
    final task = sources[id]!;
    final result = <GoalSample>[];
    for (final event
        in fullHistory
            ? entries[id] ?? const <GoalEntry>[]
            : _events(goal, id)) {
      if (!TaskEntryStatus.isFinal(event.entry.status)) continue;
      final value = event.value;
      if (value == null || value.valueType != task.valueType) continue;
      // Do not mix earlier units or a former answer type with today's scale.
      final amount =
          value.valueType == TaskValueType.duration
              ? (value.durationSeconds == null
                  ? null
                  : value.durationSeconds! / 60)
              : (_unit(value.unitKey, value.unitLabel) == goal.unit
                  ? value.numberValue
                  : null);
      if (amount != null && amount.isFinite) {
        result.add((
          date: calendarDay(event.entry.scheduledDate),
          amount: amount,
        ));
      }
    }
    return result;
  }

  GoalScore evaluate(ProjectGoal goal) {
    GoalScore blocked(String why) => GoalScore(
      goal.title,
      goal.optional,
      'Quelle prüfen',
      why,
      0,
      blocked: true,
    );
    final problem = sourceProblem(goal);
    if (problem != null) return blocked(problem);
    switch (goal.kind) {
      case ProjectGoalKind.period:
        final progress = timeline.progress(goal, today);
        final days = progress.total;
        final done = progress.done;
        return GoalScore(
          goal.title,
          goal.optional,
          '$done von $days Tagen',
          '${displayGoalDay(goal.start!)} – ${displayGoalDay(progress.end)}',
          done / days,
        );
      case ProjectGoalKind.tasks:
        final ids =
            goal.allTasks
                ? sources.values
                    .where(
                      (t) =>
                          t.projectId == projectId &&
                          isGoalTask(t) &&
                          t.trashedAt == null,
                    )
                    .map((t) => t.id)
                    .toList()
                : goal.sources;
        var done = 0;
        for (final id in ids) {
          final planned = _events(goal, id).where(_planned);
          if (planned.isNotEmpty && planned.every(_positive)) done++;
        }
        return GoalScore(
          goal.title,
          goal.optional,
          ids.isEmpty
              ? 'Noch keine Aufgaben'
              : '$done von ${ids.length} erledigt',
          goal.allTasks ? 'Alle Projektaufgaben' : 'Ausgewählte Aufgaben',
          ids.isEmpty ? 0 : done / ids.length,
        );
      case ProjectGoalKind.regularity:
        final events = goal.sources.expand((id) => _events(goal, id));
        final successes = events.where(_positive);
        final target = goalNumber(goal.target);
        switch (goal.frequency) {
          case GoalFrequency.count:
            final count = successes.length;
            return GoalScore(
              goal.title,
              goal.optional,
              '$count von $target',
              'Erfolgreiche Einträge',
              _ratio(count, goal.target),
            );
          case GoalFrequency.percent:
            final planned = events.where(_planned);
            final total = planned.length;
            final done = planned.where(_positive).length;
            final percent = total == 0 ? 0.0 : 100 * done / total;
            return GoalScore(
              goal.title,
              goal.optional,
              total == 0
                  ? 'Noch keine Termine'
                  : '$done von $total · ${goalNumber((percent * 100).floor() / 100)} %',
              'Mindestens $target % der geplanten Termine',
              _ratio(percent, goal.target),
            );
          case GoalFrequency.streak:
            final days =
                successes
                    .map((e) => calendarDay(e.entry.scheduledDate))
                    .toSet()
                    .toList()
                  ..sort();
            var longest = 0, run = 0;
            DateTime? previous;
            for (final day in days) {
              run =
                  previous != null && _consecutive(previous, day, goal.sources)
                      ? run + 1
                      : 1;
              if (run > longest) longest = run;
              previous = day;
            }
            return GoalScore(
              goal.title,
              goal.optional,
              '$longest von $target Tagen',
              'Längste Serie in Folge',
              _ratio(longest, goal.target),
            );
        }
      case ProjectGoalKind.measure:
        return _measure(goal, samples(goal));
    }
  }

  bool _consecutive(DateTime previous, DateTime day, List<String> sources) {
    for (
      var gap = calendarAddDays(previous, 1);
      gap.isBefore(day);
      gap = calendarAddDays(gap, 1)
    ) {
      if (excluded == null || !sources.every((id) => excluded!(id, gap))) {
        return false;
      }
    }
    return true;
  }

  bool _planned(GoalEntry e) =>
      e.entry.planningOrigin == TaskEntryPlanningOrigin.planned;
  bool _positive(GoalEntry e) =>
      TaskEntryStatus.isPositiveCompletion(e.entry.status);

  double _ratio(num value, num goal) => (value / goal).clamp(0.0, 1.0);

  GoalScore _measure(ProjectGoal g, List<GoalSample> series) {
    String format(double value) => '${goalNumber(value)} ${g.unit}'.trim();
    final target = format(g.target);
    final bound = g.atMost ? 'Höchstens' : 'Mindestens';
    final label = switch (g.measure) {
      GoalMeasure.latest => '$bound $target',
      GoalMeasure.sum => '$bound $target insgesamt',
      GoalMeasure.increase => 'Um $target erhöhen',
      GoalMeasure.decrease => 'Um $target verringern',
    };
    if (series.isEmpty) {
      return GoalScore(g.title, g.optional, 'Noch kein Messwert', label, 0);
    }
    final first = series.first.amount, last = series.last.amount;
    final change =
        g.measure == GoalMeasure.increase || g.measure == GoalMeasure.decrease;
    if (change && series.length == 1) {
      return GoalScore(
        g.title,
        g.optional,
        'Start bei ${format(first)}',
        label,
        0,
      );
    }
    final value = switch (g.measure) {
      GoalMeasure.latest => last,
      GoalMeasure.sum => series.fold<double>(0, (sum, s) => sum + s.amount),
      GoalMeasure.increase => last - first,
      GoalMeasure.decrease => first - last,
    };
    if (!value.isFinite) {
      return GoalScore(
        g.title,
        g.optional,
        'Messwerte prüfen',
        label,
        0,
        blocked: true,
      );
    }
    // Decimal inputs can differ by one rounding step after summation.
    final equal = (value - g.target).abs() <= g.target.abs() * 1e-12;
    final reached = equal || (g.atMost ? value <= g.target : value >= g.target);
    final fraction =
        reached
            ? 1.0
            : !g.atMost && g.target > 0
            ? _ratio(value, g.target)
            : g.atMost && first > g.target
            ? _ratio(first - value, first - g.target)
            : 0.0;
    final detail = switch (g.measure) {
      GoalMeasure.latest => label,
      GoalMeasure.sum => '$label · Zuletzt ${format(last)}',
      _ => '$label · Start ${format(first)}',
    };
    return GoalScore(
      g.title,
      g.optional,
      format(change ? last : value),
      detail,
      fraction,
    );
  }
}
