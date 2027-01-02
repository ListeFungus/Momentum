import 'package:momentum/core/date/calendar_days.dart';
import 'project_goal_evaluation.dart' show GoalSample;
import 'project_goals.dart';

class ProjectPhase {
  ProjectPhase({
    required this.id,
    required this.title,
    required DateTime from,
    required DateTime through,
  }) : from = calendarDay(from),
       through = calendarDay(through) {
    if (this.through.isBefore(this.from) ||
        title.trim().isEmpty ||
        title.length > 100) {
      throw const GoalProblem('Prüfe den Namen und das Ende der Phase.');
    }
  }
  final String id, title;
  final DateTime from, through;
  Map<String, Object> toJson() => {
    'id': id,
    'title': title,
    'from': goalDay(from),
    'through': goalDay(through),
  };
  factory ProjectPhase.fromJson(Map raw) => ProjectPhase(
    id: raw['id'],
    title: raw['title'],
    from: parseGoalDay(raw['from']),
    through: parseGoalDay(raw['through']),
  );
  ({double? before, double? during, double? after}) compare(
    List<GoalSample> values,
  ) {
    final sum = [0.0, 0.0, 0.0], count = [0, 0, 0];
    for (final sample in values) {
      final i =
          sample.date.isBefore(from)
              ? 0
              : sample.date.isAfter(through)
              ? 2
              : 1;
      sum[i] += sample.amount;
      count[i]++;
    }
    double? average(int i) => count[i] == 0 ? null : sum[i] / count[i];
    return (before: average(0), during: average(1), after: average(2));
  }
}

class ProjectRun {
  const ProjectRun({
    required this.result,
    required this.phases,
    required this.plan,
    required this.samples,
    required this.manualReadings,
    this.pauses = const [],
    this.start,
  });
  final ProjectGoalResult result;
  final ProjectGoalPlan plan;
  final List<ProjectPhase> phases;
  final DateTime? start;
  final Map<String, List<GoalSample>> samples;
  final List<ProjectPause> pauses;
  // Preserve direct inputs verbatim, including ID and insertion time. Source
  // tasks and their raw inputs continue to live in their own tables.
  final List<Map<String, dynamic>> manualReadings;
  Map<String, Object> toJson() => {
    'state': result,
    'plan': plan.encode(),
    'manualReadings': manualReadings,
    'pauses': [
      for (final p in pauses) [goalDay(p.from), goalDay(p.through)],
    ],
    'phases': phases,
    if (start != null) 'start': goalDay(start!),
    'samples': samples.map(
      (k, v) => MapEntry(k, [
        for (final s in v) [goalDay(s.date), s.amount],
      ]),
    ),
  };
  factory ProjectRun.fromJson(Map raw) => ProjectRun(
    result: ProjectGoalResult.fromJson(raw['state']),
    plan: ProjectGoalPlan.decode(raw['plan']),
    manualReadings: List<Map<String, dynamic>>.from(raw['manualReadings']),
    pauses: [
      for (final p in raw['pauses'] ?? const [])
        (from: parseGoalDay(p[0]), through: parseGoalDay(p[1])),
    ],
    phases: [for (final p in raw['phases']) ProjectPhase.fromJson(p)],
    start: raw['start'] == null ? null : parseGoalDay(raw['start']),
    samples: {
      for (final e in (raw['samples'] as Map).entries)
        e.key: [
          for (final s in e.value)
            (date: parseGoalDay(s[0]), amount: (s[1] as num).toDouble()),
        ],
    },
  );
}

typedef ProjectPause = ({DateTime from, DateTime through});
typedef ProjectEndPreview = ({String title, DateTime before, DateTime after});

/// History and personal labels never enter the public goal projection.
class ProjectTimeline {
  ProjectTimeline({
    this.start,
    this.history = const [],
    this.phases = const [],
    this.pauses = const {},
    this.priorEntries = const {},
    this.carriedEntries = const {},
    this.retiredTasks = const {},
  });
  final DateTime? start;
  final List<ProjectRun> history;
  final List<ProjectPhase> phases;
  final Map<String, ProjectPause> pauses;
  final Set<String> priorEntries, carriedEntries, retiredTasks;

  ProjectTimeline edit({
    List<ProjectPhase>? phases,
    Map<String, ProjectPause>? pauses,
  }) => ProjectTimeline(
    start: start,
    history: history,
    phases: phases ?? this.phases,
    pauses: pauses ?? this.pauses,
    priorEntries: priorEntries,
    carriedEntries: carriedEntries,
    retiredTasks: retiredTasks,
  );
  Map<String, Object> toJson() => {
    if (start != null) 'start': goalDay(start!),
    'phases': phases,
    'pauses': pauses.map(
      (k, v) => MapEntry(k, [goalDay(v.from), goalDay(v.through)]),
    ),
    'history': history,
    'priorEntries': priorEntries.toList(),
    'carriedEntries': carriedEntries.toList(),
    'retiredTasks': retiredTasks.toList(),
  };
  factory ProjectTimeline.fromJson(Map raw) => ProjectTimeline(
    start: raw['start'] == null ? null : parseGoalDay(raw['start']),
    history: [for (final v in raw['history']) ProjectRun.fromJson(v)],
    phases: [for (final p in raw['phases']) ProjectPhase.fromJson(p)],
    pauses: {
      for (final e in (raw['pauses'] as Map).entries)
        e.key: (
          from: parseGoalDay(e.value[0]),
          through: parseGoalDay(e.value[1]),
        ),
    },
    priorEntries: Set<String>.from(raw['priorEntries']),
    carriedEntries: Set<String>.from(raw['carriedEntries'] ?? const []),
    retiredTasks: Set<String>.from(raw['retiredTasks']),
  );

  // Count civil days once. An earlier pause may move the end far enough
  // that a second pause now intersects the extended period.
  ({int total, int done, DateTime end}) progress(
    ProjectGoal goal,
    DateTime today,
  ) {
    final start = goal.start!;
    var end = goal.end!;
    final total = calendarDaysBetween(start, end) + 1;
    var elapsed = calendarDaysBetween(start, today);
    if (!goal.fixedEnd) {
      final ordered =
          pauses.values.toList()..sort((a, b) => a.from.compareTo(b.from));
      var next = start;
      for (final p in ordered) {
        if (p.from.isAfter(end)) break;
        final begin = p.from.isBefore(next) ? next : p.from;
        if (p.through.isBefore(begin)) continue;
        final amount = calendarDaysBetween(begin, p.through) + 1;
        elapsed -= calendarDaysBetween(begin, today).clamp(0, amount);
        end = calendarAddDays(end, amount);
        next = calendarAddDays(p.through, 1);
      }
    }
    return (total: total, done: elapsed.clamp(0, total), end: end);
  }
}
