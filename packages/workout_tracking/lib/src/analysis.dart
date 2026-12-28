import 'model.dart';

/// All constraints refer to the same activity, including its historical profile.
class WorkoutFilter {
  const WorkoutFilter({
    this.move = '',
    this.execution = '',
    this.area = '',
    this.kind = '',
  });
  final String move, execution, area, kind;
  bool matches(Exercise e) =>
      (move.isEmpty || e.moves.any((v) => movementMatches(v, move))) &&
      (execution.isEmpty ||
          (execution == '?'
              ? e.execution.isEmpty
              : e.execution == execution)) &&
      (area.isEmpty || e.areas.contains(area)) &&
      (kind.isEmpty || e.types.contains(kind));

  WorkoutStats evaluate(
    Journal data,
    DateTime today, {
    int days = 30,
    int recentDays = 0,
  }) {
    final result = WorkoutStats();
    for (final session in data.history) {
      final age = ageOf(session.day, today);
      if (age < 0) continue;
      var hit = false;
      for (final a in session.entries) {
        if (!matches(a.exercise)) continue;
        hit = true;
        if (days != 0 && age >= days) continue;
        for (final effort in a.sets) {
          if (effort.isSet) {
            result.sets++;
            result.perDay.update(age, (n) => n + 1, ifAbsent: () => 1);
          } else {
            result.other++;
          }
        }
      }
      if (!hit) continue;
      result.last ??= age;
      if (recentDays == 0 || age < recentDays) result.recent.add(session);
      if (days == 0 || age < days) result.period.add(session);
    }
    return result;
  }
}

class WorkoutStats {
  int sets = 0, other = 0;
  int? last;
  final Map<int, int> perDay = {};
  final List<Session> recent = [], period = [];
  bool get noSets => sets == 0 && other > 0;
  String get setLabel =>
      noSets
          ? '–'
          : sets == 1
          ? '1 Satz'
          : '$sets Sätze';
}
