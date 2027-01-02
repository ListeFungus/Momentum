part of 'aufgaben_repository.dart';

class MeasurementSource {
  const MeasurementSource(this.id, this.name, {this.task, this.bundle});
  final String id, name;
  final Aufgabe? task;
  final TaskValueBundleVersion? bundle;
}

class MeasurementSeries {
  const MeasurementSeries(this.source, this.unit, this.points, {this.reason});
  final MeasurementSource source;
  final String unit;
  final Map<DateTime, double> points;
  final String? reason;

  String format(double value) {
    if (unit == 'Uhrzeit') {
      final minutes = value.round();
      final offset = (minutes / 1440).floor();
      return '${(minutes % 1440 ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}${offset == 0
          ? ""
          : offset < 0
          ? " (Vortag)"
          : " (Folgetag)"}';
    }
    final number = value
        .toStringAsFixed(3)
        .replaceFirst(RegExp(r'\.?0+$'), '')
        .replaceFirst('.', ',');
    return '$number $unit'.trim();
  }
}

extension TrackingDashboard on AufgabenRepository {
  Future<List<MeasurementSource>> measurementSources(String? project) async {
    final today = _dateOnly(_now());
    final tasks =
        await (_database.select(_database.aufgaben)..where(
          (t) => t.trashedAt.isNull() & t.erfassungsmodus.equals('value'),
        )).get();
    final bundles =
        await (_database.select(_database.taskValueBundles)
          ..where((b) => b.trashedAt.isNull() & b.isActive.equals(true))).get();
    final versions =
        await (_database.select(_database.taskValueBundleVersions)..where(
          (v) =>
              v.cancelledAt.isNull() &
              v.validFrom.isSmallerOrEqualValue(today) &
              (v.validTo.isNull() | v.validTo.isBiggerThanValue(today)),
        )).get();
    final active = {for (final b in bundles) b.id: b};
    return [
      for (final t in tasks)
        if (project == null || t.projectId == project)
          MeasurementSource('task:${t.id}', t.name, task: t),
      for (final v in versions)
        if (active.containsKey(v.bundleId) &&
            (project == null || active[v.bundleId]!.projectId == project))
          MeasurementSource('bundle:${v.bundleId}', v.name, bundle: v),
    ]..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }

  Future<List<MeasurementSeries>> measurements(
    List<MeasurementSource> sources,
    DateTime from,
    DateTime to, {
    String? project,
  }) async {
    final assignments =
        project == null
            ? <TaskProjectAssignmentChange>[]
            : await (_database.select(_database.taskProjectAssignmentChanges)
                  ..where((c) => c.state.isIn(['applied', 'pending']))
                  ..orderBy([(c) => OrderingTerm.asc(c.sequence)]))
                .get();
    bool included(MeasurementSource source, DateTime day, String? initial) {
      if (project == null) return true;
      for (final change in assignments) {
        if (source.task != null
            ? change.taskId != source.task!.id
            : change.bundleId != source.bundle!.bundleId) {
          continue;
        }
        if (change.scope == 'all_history' ||
            !change.effectiveDate.isAfter(day)) {
          initial = change.targetProjectId;
        }
      }
      return project == initial;
    }

    final result = <MeasurementSeries>[];
    for (final source in sources) {
      final points = <DateTime, double>{};
      String? reason;
      var unit = '';
      if (source.task case final task?) {
        final summary = await getTaskValueAnalyticsSummaryForPeriodRange(
          task: task,
          from: from,
          to: to,
        );
        unit = switch (summary.valueType) {
          'duration' => 'Min.',
          'time_of_day' => 'Uhrzeit',
          _ => summary.unitLabel,
        };
        if (!summary.isAggregateAvailable) {
          reason = summary.aggregateUnavailableReason;
        } else {
          final versions =
              project == null
                  ? <TaskDefinitionVersion>[]
                  : await (_database.select(_database.taskDefinitionVersions)
                    ..where((v) => v.taskId.equals(task.id))).get();
          final byId = {for (final v in versions) v.id: v};
          for (final p in summary.points) {
            final version = byId[p.entry?.taskDefinitionVersionId];
            if (p.value != null &&
                included(
                  source,
                  p.scheduledDate,
                  version == null ? task.projectId : version.projectId,
                )) {
              points[p.scheduledDate] =
                  p.value! / (summary.valueType == 'duration' ? 60 : 1);
            }
          }
        }
      } else {
        final version = source.bundle!;
        final summary = await getTaskValueBundleAnalyticsSummaryForPeriodRange(
          version: version,
          from: version.validFrom.isAfter(from) ? version.validFrom : from,
          to: to,
        );
        if (!summary.isAvailable) reason = summary.unavailableReason;
        for (final p in summary.points) {
          final calc = p.bundleForDate.calculation;
          if (!summary.isAvailable ||
              p.value == null ||
              calc == null ||
              !included(source, p.scheduledDate, project)) {
            continue;
          }
          final duration = calc.valueType == TaskValueType.duration;
          unit = duration ? 'Min.' : calc.unitLabel;
          points[p.scheduledDate] = p.value! / (duration ? 60 : 1);
        }
      }
      result.add(MeasurementSeries(source, unit, points, reason: reason));
    }
    return result;
  }

  DateTime get measurementDay => _dateOnly(_now());
}
