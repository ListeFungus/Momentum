import 'dart:async';
import 'package:drift/drift.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/task_definition_resolver.dart';
import 'calendar_clock.dart';
import 'calendar_projection.dart';
import 'package:momentum/features/auszeiten/data/time_off.dart';

class CalendarRepository {
  CalendarRepository(this.database, {CalendarClock? clock})
    : clock = clock ?? CalendarClock();
  final AppDatabase database;
  final CalendarClock clock;

  Future<CalendarSetting?> settings() =>
      database.select(database.calendarSettings).getSingleOrNull();
  Future<void> saveSettings(CalendarFilter filter, String view) => database
      .into(database.calendarSettings)
      .insertOnConflictUpdate(
        CalendarSettingsCompanion.insert(
          id: const Value(1),
          showTasks: Value(filter.tasks),
          showHabits: Value(filter.habits),
          showTrackers: Value(filter.trackers),
          view: Value(view),
        ),
      );

  Future<CalendarRange> loadRange(
    DateTime from,
    DateTime to,
    CalendarFilter filter,
  ) async {
    from = calendarDay(from);
    to = calendarDay(to);
    if (to.isBefore(from) || to.difference(from).inDays > 42) {
      throw ArgumentError('Kalenderbereich maximal 43 Tage.');
    }
    return (await _snapshot(from, to)).project(from, to, filter);
  }

  Future<List<CalendarOccurrence>> loadPriorities({String? taskId}) async {
    final day = calendarDay(clock.now());
    final projection = await _snapshot(
      day,
      day,
      priorities: true,
      taskId: taskId,
    );
    return projection.priorities(day);
  }

  Future<CalendarProjection> _snapshot(
    DateTime from,
    DateTime to, {
    bool priorities = false,
    String? taskId,
  }) {
    return database.transaction(() async {
      final taskQuery = database.select(database.aufgaben)
        ..where((t) => t.trashedAt.isNull());
      if (priorities) taskQuery.where((t) => t.isActive);
      if (taskId != null) taskQuery.where((t) => t.id.equals(taskId));
      final tasks = await taskQuery.get();
      final dependentIds =
          tasks
              .where(
                (t) =>
                    t.recurrence == 'none' ||
                    t.recurrence.contains('after_completion'),
              )
              .map((t) => t.id)
              .toList();
      final entryQuery = database.select(database.taskEntries)..where(
        (e) =>
            (e.scheduledDate.isBiggerOrEqualValue(from) &
                e.scheduledDate.isSmallerThanValue(calendarAddDays(to, 1))) |
            e.status.isIn(['pending', 'no_entry']) |
            e.taskId.isIn(dependentIds) |
            (priorities
                ? e.scheduledDate.isBiggerThanValue(to)
                : const Constant(false)),
      );
      if (taskId != null) entryQuery.where((e) => e.taskId.equals(taskId));
      return CalendarProjection(
        timeOff: await TimeOffIndex.load(database),
        tasks: tasks,
        entries: await entryQuery.get(),
        versions: await database.select(database.taskDefinitionVersions).get(),
        pending:
            await (database.select(database.taskPendingDefinitionChanges)
              ..where((p) => p.state.equals('pending'))).get(),
        interruptions:
            await database.select(database.taskPlanningInterruptions).get(),
        assignments:
            await database.select(database.taskProjectAssignmentChanges).get(),
        bundleVersions:
            await database.select(database.taskValueBundleVersions).get(),
        projects: await database.select(database.projects).get(),
        applyVersion: TaskDefinitionResolver(database).taskFromVersion,
        clock: clock,
      );
    });
  }

  Stream<CalendarRange> watchRange(
    DateTime from,
    DateTime to,
    CalendarFilter filter,
  ) => _watch(() => loadRange(from, to, filter));

  Stream<List<CalendarOccurrence>> watchPriorities() =>
      _watch(() => loadPriorities());

  Stream<T> _watch<T>(Future<T> Function() load) {
    late StreamController<T> controller;
    StreamSubscription? updates;
    Timer? midnight;
    var generation = 0;
    var closed = false;
    Future<void> refresh() async {
      final request = ++generation;
      try {
        final result = await load();
        if (!closed && request == generation) controller.add(result);
      } catch (error, stack) {
        if (!closed && request == generation) controller.addError(error, stack);
      }
    }

    void scheduleMidnight() {
      final now = clock.now();
      midnight = Timer(calendarAddDays(now, 1).difference(now), () {
        refresh();
        scheduleMidnight();
      });
    }

    controller = StreamController<T>(
      onListen: () {
        updates = database.tableUpdates().listen((_) => refresh());
        scheduleMidnight();
        refresh();
      },
      onCancel: () async {
        closed = true;
        midnight?.cancel();
        await updates?.cancel();
      },
    );
    return controller.stream;
  }
}
