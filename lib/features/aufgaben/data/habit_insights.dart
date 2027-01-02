part of 'aufgaben_repository.dart';

class HabitStreak {
  const HabitStreak(this.current, this.longest, this.breaks, this.lastBreak);
  final int current, longest, breaks;
  final DateTime? lastBreak;

  factory HabitStreak.fromEntries(Iterable<TaskEntry> entries, DateTime today) {
    var current = 0, longest = 0, breaks = 0;
    DateTime? lastBreak;
    final ordered =
        entries.toList()
          ..sort((a, b) => a.scheduledDate.compareTo(b.scheduledDate));
    for (final entry in ordered) {
      if (entry.scheduledDate.isAfter(today)) break;
      if (entry.status == TaskEntryStatus.success) {
        current++;
        if (current > longest) longest = current;
      } else if (entry.status != TaskEntryStatus.pending ||
          entry.scheduledDate.isBefore(today)) {
        if (current > 0) {
          breaks++;
          lastBreak = entry.scheduledDate;
        }
        current = 0;
      }
    }
    return HabitStreak(current, longest, breaks, lastBreak);
  }
}

extension HabitInsights on AufgabenRepository {
  Stream<HabitStreak> watchStreak(String taskId) =>
      _watchWithCardMetricDependencies(
        (_database.select(_database.taskEntries)
          ..where((t) => t.taskId.equals(taskId))).watch(),
        (entries) async => HabitStreak.fromEntries(
          await _ratedEntries(entries),
          _dateOnly(_now()),
        ),
      );

  Future<List<String>> customUnits() async {
    final t = _database.aufgaben;
    final rows =
        await (_database.selectOnly(t, distinct: true)
              ..addColumns([t.valueUnitLabel])
              ..where(
                t.valueUnitKey.equals(TaskValueUnitKey.custom) &
                    t.trashedAt.isNull(),
              ))
            .get();
    return rows
        .map((r) => r.read(t.valueUnitLabel)!.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
  }

  Future<Map<String, int>> reminderIntervals() async =>
      Map<String, int>.from(await preferences.read('trackingIntervals') ?? {});

  Future<void> setReminderInterval(String id, int? days) async {
    final task = await currentTask(id);
    if (task.valueCommitment != TaskValueCommitment.pureTracking ||
        task.trashedAt != null ||
        (days != null && (days < 1 || days > 3650))) {
      throw ArgumentError(
        'Bitte ein reines Tracking und 1 bis 3650 Tage wählen.',
      );
    }
    final values = await reminderIntervals();
    if (days == null) {
      values.remove(id);
    } else {
      values[id] = days;
    }
    await preferences.put('trackingIntervals', values);
  }

  Stream<List<String>> dueMeasurements(DateTime day) async* {
    final intervals = await reminderIntervals();
    if (intervals.isEmpty) {
      yield const [];
      return;
    }
    final t = _database.aufgaben,
        e = _database.taskEntries,
        v = _database.taskEntryValues;
    final last = e.scheduledDate.max();
    // Require a stored value. A zero is a measurement, a blank day is not.
    final query =
        _database.selectOnly(t).join([
            leftOuterJoin(
              e,
              e.taskId.equalsExp(t.id) &
                  e.scheduledDate.isSmallerOrEqualValue(day) &
                  e.id.isInQuery(
                    _database.selectOnly(v)..addColumns([v.entryId]),
                  ),
              useColumns: false,
            ),
          ])
          ..addColumns([t.id, t.name, t.startDate, last])
          ..where(
            t.id.isIn(intervals.keys) &
                t.trashedAt.isNull() &
                t.isActive.equals(true) &
                t.valueCommitment.equals(TaskValueCommitment.pureTracking) &
                (t.endDate.isNull() | t.endDate.isBiggerOrEqualValue(day)),
          )
          ..groupBy([t.id]);
    yield* _watchWithCardMetricDependencies(query.watch(), (rows) async {
      final timeOff = await TimeOffIndex.load(_database);
      return [
        for (final row in rows)
          if (!timeOff.excludes(row.read(t.id)!, day) &&
              _reminderDue(
                row.read(last) ?? row.read(t.startDate)!,
                intervals[row.read(t.id)]!,
                day,
              ))
            row.read(t.name)!,
      ];
    });
  }
}

bool _reminderDue(DateTime base, int interval, DateTime day) =>
    !DateTime(base.year, base.month, base.day + interval).isAfter(day);
