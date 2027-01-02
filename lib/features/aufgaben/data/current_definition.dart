part of 'aufgaben_repository.dart';

extension _CurrentDefinition on AufgabenRepository {
  /// In a form save the capture mode is explicit, so the open occurrence can
  /// be versioned atomically. Legacy callers can still schedule future changes.
  Future<void> _saveCurrentDefinition(
    Aufgabe old,
    Aufgabe task,
    TaskWorkDraft? draft,
  ) async {
    final db = _database;
    final id = old.id;
    final oneTime = old.recurrence == HabitRecurrence.none;
    final once = task.recurrence == HabitRecurrence.none;
    final flexible = task.recurrence == HabitRecurrence.chooseNext;
    final mode = task.erfassungsmodus;
    if (task.taskType != old.taskType) {
      throw StateError('Bitte wechsle die Art über „Art ändern“.');
    }
    if (!TaskCaptureMode.values.contains(mode) || task.name.isEmpty) {
      throw StateError('Bitte prüfe Name und Erfassung.');
    }
    if (flexible &&
        (mode != TaskCaptureMode.checkbox || task.taskType != TaskTypes.task)) {
      throw StateError('Diese Wiederholung braucht eine Aufgabe zum Abhaken.');
    }
    final measurement =
        old.erfassungsmodus != mode ||
        old.valueType != task.valueType ||
        old.valueUnitKey != task.valueUnitKey ||
        old.valueUnitLabel != task.valueUnitLabel ||
        old.valueCommitment != task.valueCommitment;
    if (measurement) {
      final bundle =
          await (db.select(db.taskValueBundleVersions)
                ..where(
                  (v) =>
                      (v.firstTaskId.equals(id) | v.secondTaskId.equals(id)) &
                      v.cancelledAt.isNull() &
                      v.validTo.isNull(),
                )
                ..limit(1))
              .getSingleOrNull();
      if (bundle != null) {
        throw StateError(
          'Diese Messung gehört zu einem Wertebündel. Löse zuerst die Verknüpfung.',
        );
      }
      if (old.erfassungsmodus == TaskCaptureMode.value) {
        await visibility.checkSources([id]);
      }
    }
    _checkGoalMode(task.goalType, task.taskType, mode);
    _checkDayPeriod(
      task.goalType,
      task.goalPeriod,
      task.goalWindowDays,
      task.startDate,
    );
    final changeStart = _dateOnly(old.startDate) != task.startDate;
    final replan = changeStart && !TrackingStartPolicy.isPure(old);
    if (changeStart) {
      final reason = await editStartBlockedReason(id);
      if (reason != null) throw StateError(reason);
      if (replan && task.startDate.isBefore(today)) {
        throw StateError('Bitte wähle für den Beginn heute oder später.');
      }
      if (!replan &&
          !TrackingStartPolicy.safeSchedule(
            task.recurrence,
            task.missedPolicy,
          )) {
        throw StateError('Bitte ändere den Beginn unabhängig vom Rhythmus.');
      }
    }
    if (task.dueDate != null &&
        (!once || task.dueDate!.isBefore(task.startDate))) {
      throw StateError('Bitte prüfe die Fälligkeit.');
    }
    final timeChanged =
        task.plannedStartMinute != old.plannedStartMinute ||
        task.plannedDurationMinutes != old.plannedDurationMinutes;
    final scheduleChanged =
        replan ||
        task.recurrence != old.recurrence ||
        task.activeWeekdays != old.activeWeekdays;
    if (timeChanged) {
      CalendarClock(now: _now).validate(
        task.dueDate ?? today,
        CalendarPlanning(
          startMinute: task.plannedStartMinute,
          durationMinutes: task.plannedDurationMinutes,
        ),
      );
    }
    final entries =
        await (db.select(db.taskEntries)
              ..where((e) => e.taskId.equals(id))
              ..orderBy([(e) => OrderingTerm.desc(e.scheduledDate)]))
            .get();
    final pending =
        entries.where((e) => e.status == TaskEntryStatus.pending).toList();
    final protected = <String>{};
    for (final e in pending) {
      if (e.note.trim().isNotEmpty ||
          e.respondedAt != null ||
          await work.hasProgress(e.id) ||
          await work.isProtected(e.id)) {
        protected.add(e.id);
      }
    }
    final dueChanged = old.dueDate != task.dueDate;
    if (once &&
        dueChanged &&
        task.dueDate != null &&
        task.dueDate!.isBefore(today)) {
      throw StateError('Bitte wähle für den neuen Termin heute oder später.');
    }
    if (oneTime &&
        once &&
        dueChanged &&
        pending.isEmpty &&
        entries.isNotEmpty) {
      throw StateError('Die erledigte Aufgabe behält ihren Termin.');
    }
    if (!oneTime && once && pending.length > 1) {
      throw StateError(
        'Mehrere Termine sind offen. Schließe zuerst die früheren Termine ab.',
      );
    }
    if (!oneTime && once && pending.any((e) => protected.contains(e.id))) {
      throw StateError(
        'Beende den begonnenen Termin, bevor du die Serie beendest.',
      );
    }
    if (old.recurrence == HabitRecurrence.chooseNext &&
        scheduleChanged &&
        pending.any((e) => protected.contains(e.id))) {
      throw StateError('Bitte beende erst den begonnenen flexiblen Termin.');
    }
    final changedAt = _now().toUtc();
    if (task.projectId != old.projectId) {
      await _projectAssignmentService.assignFromDate(
        taskId: id,
        targetProjectId: task.projectId,
        effectiveDate: today,
      );
    }
    if (old.erfassungsmodus == TaskCaptureMode.checkbox &&
        mode != TaskCaptureMode.checkbox &&
        old.taskType == TaskTypes.task) {
      final previous = draft ?? await work.draft(id);
      if (previous.steps.isNotEmpty) draft = previous.forCapture(mode);
    }
    if (draft != null) await work.configure(task, draft, wasOneTime: oneTime);
    if (task == old) return;
    for (final group in [
      if (scheduleChanged || task.missedPolicy != old.missedPolicy)
        TaskPendingDefinitionChangeGroup.schedule,
      if (timeChanged) TaskPendingDefinitionChangeGroup.calendar,
      if (measurement ||
          task.goalType != old.goalType ||
          task.goalValue != old.goalValue)
        TaskPendingDefinitionChangeGroup.goal,
    ]) {
      await _definitionResolver.cancelPendingChange(id, group);
    }
    task = task.copyWith(updatedAt: Value(changedAt));
    await db.update(db.aufgaben).replace(task);
    final lockedToday = entries.any(
      (e) =>
          _dateOnly(e.scheduledDate) == today &&
          (e.status != TaskEntryStatus.pending ||
              (!oneTime && protected.contains(e.id))),
    );
    final from = lockedToday ? _nextLocalDay(today) : today;
    if (replan) {
      await (db.update(db.taskDefinitionVersions)..where(
        (v) => v.taskId.equals(id) & v.supersededAt.isNull(),
      )).write(TaskDefinitionVersionsCompanion(supersededAt: Value(changedAt)));
    }
    final version = await _definitionVersionWriter.createVersion(
      task,
      validFrom: from.isBefore(task.startDate) ? task.startDate : from,
      createdAt: changedAt,
    );
    var kept = false;
    for (final entry in pending) {
      final day = _dateOnly(entry.scheduledDate);
      final started = protected.contains(entry.id);
      if (!oneTime && (day.isBefore(today) || started)) {
        kept = true;
        continue;
      }
      final firstDay = replan ? task.startDate : day;
      final matches = HabitRecurrence.matchesCalendarDay(
        task.recurrence,
        task.activeWeekdays,
        firstDay,
      );
      final remove =
          (!once && !flexible && scheduleChanged && !matches) ||
          _isPureTrackingTask(task);
      if (remove && !started) {
        if (await work.hasLinks(entry.id)) {
          throw StateError(
            'Der Termin ist mit anderen Aufgaben verknüpft. Löse zuerst die Abhängigkeiten.',
          );
        }
        await (db.delete(db.taskEntries)
          ..where((e) => e.id.equals(entry.id))).go();
        continue;
      }
      final target = once && task.dueDate != null ? task.dueDate! : firstDay;
      if (target != day &&
          entries.any(
            (e) => e.id != entry.id && _dateOnly(e.scheduledDate) == target,
          )) {
        throw StateError('An diesem Tag gibt es bereits einen Eintrag.');
      }
      await (db.update(db.taskEntries)
        ..where((e) => e.id.equals(entry.id))).write(
        TaskEntriesCompanion(
          taskDefinitionVersionId: Value(version),
          scheduledDate: Value(target),
          originalScheduledDate:
              target == day || replan
                  ? const Value.absent()
                  : Value(entry.originalScheduledDate ?? day),
          plannedStartMinute:
              timeChanged
                  ? Value(task.plannedStartMinute)
                  : const Value.absent(),
          plannedDurationMinutes:
              timeChanged
                  ? Value(task.plannedDurationMinutes)
                  : const Value.absent(),
          updatedAt: Value(changedAt),
          revision: Value(entry.revision + 1),
        ),
      );
      if (target != day) await work.rescheduled(entry);
      kept = true;
    }
    if (!kept &&
        !_isPureTrackingTask(task) &&
        (once || flexible) &&
        scheduleChanged) {
      final day =
          task.dueDate ??
          (task.startDate.isAfter(from) ? task.startDate : from);
      if (day.isBefore(from)) {
        throw StateError('Bitte wähle den nächsten freien Tag.');
      }
      await db
          .into(db.taskEntries)
          .insert(
            TaskEntriesCompanion.insert(
              id: newTaskOccurrenceId(
                id,
                day,
                synchronized: db.isAccountDatabase,
              ),
              taskId: id,
              taskDefinitionVersionId: Value(version),
              scheduledDate: day,
              createdAt: Value(changedAt),
              updatedAt: changedAt,
              plannedStartMinute: Value(task.plannedStartMinute),
              plannedDurationMinutes: Value(task.plannedDurationMinutes),
            ),
          );
    }
    if (!lockedToday && !once && !flexible) {
      await _taskInstanceScheduler.ensureEntriesInRange(from: today, to: today);
    }
  }
}
