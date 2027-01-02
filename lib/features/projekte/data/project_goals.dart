import 'dart:convert';

import 'package:momentum/core/date/calendar_days.dart';

enum ProjectGoalKind { measure, tasks, regularity, period }

enum GoalMeasure { latest, sum, increase, decrease }

enum GoalFrequency { count, percent, streak }

enum GoalRule { all, any, minimum, manual }

String goalDay(DateTime d) => calendarDay(d).toIso8601String().substring(0, 10);
DateTime parseGoalDay(String s) {
  final date = DateTime.tryParse(s);
  if (date == null || goalDay(date) != s) {
    throw const FormatException('Ungültiger Kalendertag.');
  }
  return date;
}

String displayGoalDay(DateTime d) => goalDay(d).split('-').reversed.join('.');
String goalNumber(num n) {
  if (n == 0) return '0';
  if (n.abs() < 0.000001 || n.abs() >= 1e21) {
    return n.toString().replaceFirst('.', ',');
  }
  return n
      .toStringAsFixed(6)
      .replaceFirst(RegExp(r'\.?0+$'), '')
      .replaceFirst('.', ',');
}

class GoalProblem implements Exception {
  const GoalProblem(this.message);
  final String message;
  @override
  String toString() => message;
}

/// An empty selection means direct readings for a measure or every current
/// project task for a checklist. Explicit references never move the source.
class ProjectGoal {
  const ProjectGoal({
    required this.id,
    required this.title,
    required this.kind,
    this.optional = false,
    this.sources = const [],
    this.start,
    this.end,
    this.target = 1,
    this.unit = '',
    this.measure = GoalMeasure.latest,
    this.atMost = false,
    this.frequency = GoalFrequency.count,
    this.fixedEnd = false,
  });
  final String id, title, unit;
  final ProjectGoalKind kind;
  final bool optional, atMost;
  final List<String> sources;
  final DateTime? start, end;
  final double target;
  final GoalMeasure measure;
  final GoalFrequency frequency;
  final bool fixedEnd;
  bool get direct => kind == ProjectGoalKind.measure && sources.isEmpty;
  bool get allTasks => kind == ProjectGoalKind.tasks && sources.isEmpty;
  bool includes(DateTime day) =>
      (start == null || !day.isBefore(start!)) &&
      (end == null || !day.isAfter(end!));

  void validate() {
    if (id.trim().isEmpty || title.trim().isEmpty || title.length > 100) {
      throw const GoalProblem(
        'Gib dem Ziel einen Namen mit bis zu 100 Zeichen.',
      );
    }
    if (!target.isFinite || unit.length > 24) {
      throw const GoalProblem('Prüfe Zielwert und Einheit.');
    }
    if (sources.toSet().length != sources.length ||
        sources.any((id) => id.trim().isEmpty)) {
      throw const GoalProblem('Prüfe die ausgewählten Quellen.');
    }
    if (start != null && end != null && end!.isBefore(start!)) {
      throw const GoalProblem('Das Ende liegt vor dem Start.');
    }
    switch (kind) {
      case ProjectGoalKind.measure:
        if (sources.length > 1) {
          throw const GoalProblem('Wähle eine Messquelle.');
        }
        if ((measure == GoalMeasure.decrease ||
                measure == GoalMeasure.increase) &&
            (target <= 0 || atMost)) {
          throw const GoalProblem(
            'Gib die gewünschte Veränderung als positive Zahl ein.',
          );
        }
      case ProjectGoalKind.regularity:
        if (sources.isEmpty) {
          throw const GoalProblem('Wähle ein Habit oder eine Aufgabe.');
        }
        if (target <= 0 ||
            (frequency == GoalFrequency.percent
                ? target > 100
                : target % 1 != 0)) {
          throw GoalProblem(
            frequency == GoalFrequency.percent
                ? 'Wähle einen Prozentsatz über 0 bis 100.'
                : 'Gib eine positive ganze Zahl ein.',
          );
        }
      case ProjectGoalKind.period:
        if (sources.isNotEmpty || start == null || end == null) {
          throw const GoalProblem('Lege Start und letzten Tag fest.');
        }
      case ProjectGoalKind.tasks:
        break;
    }
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'kind': kind.name,
    'optional': optional,
    'sources': sources,
    'target': target,
    'unit': unit,
    'measure': measure.name,
    'atMost': atMost,
    'frequency': frequency.name,
    if (fixedEnd) 'fixedEnd': true,
    if (start != null) 'start': goalDay(start!),
    if (end != null) 'end': goalDay(end!),
  };
  factory ProjectGoal.fromJson(Map m) => ProjectGoal(
    id: m['id'],
    title: m['title'],
    kind: ProjectGoalKind.values.byName(m['kind']),
    optional: m['optional'],
    sources: List<String>.from(m['sources']),
    target: (m['target'] as num).toDouble(),
    unit: m['unit'],
    measure: GoalMeasure.values.byName(m['measure']),
    atMost: m['atMost'],
    frequency: GoalFrequency.values.byName(m['frequency']),
    fixedEnd: m['fixedEnd'] == true,
    start: m['start'] == null ? null : parseGoalDay(m['start']),
    end: m['end'] == null ? null : parseGoalDay(m['end']),
  );
}

class ProjectGoalPlan {
  const ProjectGoalPlan({
    this.goals = const [],
    this.rule = GoalRule.all,
    this.minimum = 1,
  });
  final List<ProjectGoal> goals;
  final GoalRule rule;
  final int minimum;
  int get requiredCount => goals.where((g) => !g.optional).length;
  int get needed =>
      requiredCount == 0
          ? 0
          : switch (rule) {
            GoalRule.manual => 0,
            GoalRule.any => 1,
            GoalRule.minimum => minimum,
            GoalRule.all => requiredCount,
          };
  void validate() {
    if (rule == GoalRule.minimum && (minimum < 1 || minimum > requiredCount)) {
      throw const GoalProblem(
        'Das Minimum muss zur Anzahl der Pflichtziele passen.',
      );
    }
    if (goals.map((g) => g.id).toSet().length != goals.length) {
      throw const GoalProblem('Dieses Ziel gibt es bereits.');
    }
    for (final g in goals) {
      g.validate();
    }
    // Keep room for the completion snapshot in the same private sync row.
    if (utf8.encode(encode()).length > 300000) {
      throw const GoalProblem(
        'Dieser Zielplan ist zu groß. Teile umfangreiche Ziele auf mehrere Projekte auf.',
      );
    }
  }

  String encode() => jsonEncode({
    'v': 1,
    'rule': rule.name,
    'minimum': minimum,
    'goals': goals,
  });
  factory ProjectGoalPlan.decode(String text) {
    final m = jsonDecode(text) as Map;
    if (m['v'] != 1) throw const FormatException('Unbekannter Zielplan.');
    return ProjectGoalPlan(
      rule: GoalRule.values.byName(m['rule']),
      minimum: m['minimum'],
      goals: [for (final g in m['goals']) ProjectGoal.fromJson(g)],
    )..validate();
  }
}

/// A display snapshot deliberately contains no source identifiers, notes,
/// assignment information or unrelated input fields.
class GoalScore {
  const GoalScore(
    this.title,
    this.optional,
    this.value,
    this.detail,
    this.fraction, {
    this.blocked = false,
  });
  final String title, value, detail;
  final bool optional, blocked;
  final double fraction;
  bool get reached => !blocked && fraction >= 1;
  Map<String, Object> toJson() => {
    'title': title,
    'optional': optional,
    'value': value,
    'detail': detail,
    'fraction': fraction,
    'blocked': blocked,
  };
  factory GoalScore.fromJson(Map m) {
    final f = (m['fraction'] as num).toDouble();
    if (!f.isFinite || f < 0 || f > 1) throw const FormatException();
    return GoalScore(
      m['title'],
      m['optional'],
      m['value'],
      m['detail'],
      f,
      blocked: m['blocked'],
    );
  }
}

class ProjectGoalResult {
  const ProjectGoalResult(
    this.scores,
    this.needed, {
    this.closedOn,
    this.aborted = false,
  });
  final List<GoalScore> scores;
  final int needed;
  final bool aborted;
  final DateTime? closedOn;
  int get achieved => scores.where((s) => !s.optional && s.reached).length;
  int get total => scores.where((s) => !s.optional).length;
  bool get ready => needed > 0 && achieved >= needed;
  bool get closed => closedOn != null;
  bool get canClose => !closed && scores.isNotEmpty && (ready || needed == 0);
  Map<String, Object> toJson() => {
    'scores': [for (final s in scores) s.toJson()],
    'needed': needed,
    if (closed) 'closedOn': goalDay(closedOn!),
    if (aborted) 'aborted': true,
  };
  factory ProjectGoalResult.fromJson(Map m) {
    final result = ProjectGoalResult(
      [for (final s in m['scores']) GoalScore.fromJson(s)],
      m['needed'],
      closedOn: m['closedOn'] == null ? null : parseGoalDay(m['closedOn']),
      aborted: m['aborted'] == true,
    );
    if ((result.aborted && !result.closed) ||
        result.needed < 0 ||
        result.needed > result.total) {
      throw const FormatException();
    }
    return result;
  }

  factory ProjectGoalResult.completion(String text, ProjectGoalPlan plan) {
    final result = ProjectGoalResult.fromJson(jsonDecode(text));
    if (!result.closed ||
        result.needed != plan.needed ||
        result.scores.length != plan.goals.length ||
        (!result.aborted &&
            (result.scores.isEmpty || (result.needed > 0 && !result.ready)))) {
      throw const FormatException();
    }
    for (final (i, score) in result.scores.indexed) {
      if (score.title != plan.goals[i].title ||
          score.optional != plan.goals[i].optional) {
        throw const FormatException();
      }
    }
    return result;
  }
}
