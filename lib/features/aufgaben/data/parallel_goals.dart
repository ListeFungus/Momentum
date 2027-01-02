import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/date/calendar_days.dart';
import 'task_configuration.dart';
import 'task_configuration_validator.dart';
import 'task_goal.dart';
import 'task_value_type.dart';

/// The original task goal lives in task definition versions. Extra goals,
/// their state and the display choice share one dated revision per change.
enum GoalState { active, paused, archived }

class GoalRule {
  static const original = 'original';
  const GoalRule({
    required this.id,
    required this.type,
    required this.value,
    this.days = 7,
    this.period = GoalPeriod.week,
    this.alignment = GoalPeriodAlignment.calendar,
    this.rollingPercentage = false,
    this.state = GoalState.active,
  });
  final String id, type, period, alignment;
  final int value, days;
  final GoalState state;
  final bool rollingPercentage;
  bool get rollingDays =>
      rollingPercentage &&
      TaskGoalType.base(type) == TaskGoalType.percentage &&
      period == GoalPeriod.days;
  bool get active => state == GoalState.active;

  factory GoalRule.fromTask(Aufgabe task) => GoalRule(
    id: original,
    type: task.goalType,
    value: task.goalValue,
    days: task.goalWindowDays ?? 7,
    period: task.goalPeriod,
    alignment: task.goalPeriodAlignment,
  );
  factory GoalRule.read(Map m) => GoalRule(
    id: m['id'],
    type: m['type'],
    value: m['value'],
    days: m['days'],
    period: m['period'],
    alignment: m['alignment'],
    rollingPercentage: m['rollingPercentage'] == true,
    state: GoalState.values.byName(m['state']),
  );

  GoalRule copy({
    String? id,
    String? type,
    int? value,
    int? days,
    String? period,
    String? alignment,
    bool? rollingPercentage,
    GoalState? state,
  }) => GoalRule(
    id: id ?? this.id,
    type: type ?? this.type,
    value: value ?? this.value,
    days: days ?? this.days,
    period: period ?? this.period,
    alignment: alignment ?? this.alignment,
    rollingPercentage: rollingPercentage ?? this.rollingPercentage,
    state: state ?? this.state,
  );
  Map<String, Object> toJson() => {
    'id': id,
    'type': type,
    'value': value,
    'days': days,
    'period': period,
    'alignment': alignment,
    if (rollingPercentage) 'rollingPercentage': true,
    'state': state.name,
  };

  Aufgabe apply(Aufgabe task) => task.copyWith(
    goalType: type,
    goalValue: value,
    goalWindowDays: Value(
      TaskGoalType.usesWindowDays(type, period) ? days : null,
    ),
    goalPeriod: period,
    goalPeriodAlignment: alignment,
  );

  String? problem(TaskConfiguration task) {
    if (type == TaskGoalType.none) return 'Wähle ein Ziel aus.';
    final result = TaskConfigurationValidator.validate(
      TaskConfiguration(
        taskType: task.taskType,
        captureMode: task.captureMode,
        recurrence: task.recurrence,
        startDate: task.startDate,
        missedPolicy: task.missedPolicy,
        valueType: task.valueType,
        valueCommitment: task.valueCommitment,
        valueUnitKey: task.valueUnitKey,
        valueUnitLabel: task.valueUnitLabel,
        goalType: type,
        goalValue: value,
        goalWindowDays: days,
        goalPeriod: period,
        goalPeriodAlignment: alignment,
      ),
    );
    return result.issues
        .where((e) => e.code.contains('goal'))
        .firstOrNull
        ?.message;
  }

  String title({String unit = ''}) {
    final window =
        TaskGoalType.usesWindowDays(type, period)
            ? (days == 1
                ? '1 Tag'
                : rollingDays
                ? 'letzte $days Tage'
                : '$days Tage')
            : (period == GoalPeriod.month ? 'Monat' : 'Woche');
    final name = switch (TaskGoalType.mode(type)) {
      GoalCountMode.success => 'Erfolg',
      GoalCountMode.active => 'Eingaben',
      GoalCountMode.negative => 'Nein',
    };
    final count = name == 'Erfolg' && value != 1 ? 'Erfolge' : name;
    final target = switch (TaskGoalType.base(type)) {
      TaskGoalType.maxFailures => 'Max. $value Fehlschläge',
      TaskGoalType.percentage => '$value % $name',
      TaskGoalType.valueSumMin => 'Summe ≥ $value $unit',
      TaskGoalType.valueAverageMax => 'Ø ≤ $value $unit',
      TaskGoalType.valueAverageMin => 'Ø ≥ $value $unit',
      _ => '$value $count',
    };
    return '${target.trim()} · $window';
  }
}

class GoalSet {
  const GoalSet({this.additional = const [], this.main = GoalRule.original});
  static const kind = 'taskGoals';
  final List<GoalRule> additional;
  final String main;
  GoalSet copy({List<GoalRule>? additional, String? main}) => GoalSet(
    additional: additional ?? this.additional,
    main: main ?? this.main,
  );
  List<GoalRule> withOriginal(GoalRule original) => [
    if (original.type != TaskGoalType.none) original,
    ...additional,
  ];
  String? displayId(GoalRule original) {
    final list = withOriginal(original).where((g) => g.active);
    return list.any((g) => g.id == main) ? main : list.firstOrNull?.id;
  }

  Map<String, Object> toJson() => {'main': main, 'additional': additional};

  static Future<List<Map>> _history(AppDatabase db, String id) async {
    final row =
        await (db.select(db.featureRecords)..where(
          (r) => r.kind.equals(kind) & r.entityId.equals(id),
        )).getSingleOrNull();
    return row == null
        ? []
        : (jsonDecode(row.payload) as List).cast<Map>().toList(growable: true);
  }

  static Future<GoalSet> load(AppDatabase db, String id, {DateTime? on}) async {
    return _on(await _history(db, id), on);
  }

  /// Read the sparse goal histories once for the whole feed. A task without
  /// additional goals does not need its own table query.
  static Future<Map<String, GoalSet>> loadMany(
    AppDatabase db,
    Set<String> ids,
    DateTime on,
  ) async {
    if (ids.isEmpty) return const {};
    final rows =
        await (db.select(db.featureRecords)
          ..where((r) => r.kind.equals(kind))).get();
    return {
      for (final row in rows)
        if (ids.contains(row.entityId))
          row.entityId: _on((jsonDecode(row.payload) as List).cast<Map>(), on),
    };
  }

  static GoalSet _on(List<Map> list, DateTime? on) {
    final day = on == null ? null : calendarDay(on);
    final row =
        list
            .where(
              (r) => day == null || !DateTime.parse(r['from']).isAfter(day),
            )
            .lastOrNull;
    return row == null
        ? const GoalSet()
        : GoalSet(
          main: row['main'],
          additional: [
            for (final data in row['additional']) GoalRule.read(data),
          ],
        );
  }

  Future<void> save(AppDatabase db, Aufgabe task, DateTime from) =>
      db.transaction(() async {
        final ids = {GoalRule.original};
        for (final goal in additional) {
          if (goal.id.isEmpty || !ids.add(goal.id)) {
            throw StateError('Ungültige Zielzuordnung.');
          }
          if (goal.active) {
            final issue = goal.problem(
              TaskConfiguration(
                taskType: task.taskType,
                captureMode: task.erfassungsmodus,
                recurrence: task.recurrence,
                startDate: task.startDate,
                missedPolicy: task.missedPolicy,
                valueType: task.valueType,
                valueCommitment: task.valueCommitment,
                valueUnitKey: task.valueUnitKey,
                valueUnitLabel: task.valueUnitLabel,
              ),
            );
            if (issue != null) throw StateError('Weiteres Ziel · $issue');
          }
        }
        final history = await _history(db, task.id);
        if (history.isEmpty && additional.isEmpty) return;
        final date = calendarDay(from).toIso8601String();
        if (history.isNotEmpty &&
            (history.last['from'] as String).compareTo(date) > 0) {
          throw StateError(
            'Für diese Aufgabe ist schon eine spätere Zieländerung vorgemerkt.',
          );
        }
        final item = {'from': date, ...toJson()};
        if (history.isNotEmpty && history.last['from'] == date) {
          history.removeLast();
        }
        history.add(item);
        await db
            .into(db.featureRecords)
            .insertOnConflictUpdate(
              FeatureRecordsCompanion.insert(
                kind: kind,
                entityId: task.id,
                payload: jsonEncode(history),
                updatedAt: Value(DateTime.now().toUtc()),
              ),
            );
      });
}

class GoalProgress {
  const GoalProgress(
    this.rule,
    this.result, {
    required this.isMain,
    this.achieved = false,
  });
  final GoalRule rule;
  final bool achieved, isMain;
  final String result;
  static String unit(Aufgabe task) =>
      task.valueType == TaskValueType.duration ? 'Min.' : task.valueUnitLabel;
}
