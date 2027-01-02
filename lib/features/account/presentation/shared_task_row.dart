part of 'shared_access_screen.dart';

class _SharedTaskBinding extends StatefulWidget {
  const _SharedTaskBinding({
    required this.item,
    required this.day,
    required this.task,
    this.metaLabel,
    super.key,
  });
  final TaskForDate? task;
  final String? metaLabel;
  final SharedRow item;
  final SharedDay day;
  @override
  State<_SharedTaskBinding> createState() => _SharedTaskBindingState();
}

class _SharedTaskBindingState extends State<_SharedTaskBinding> {
  bool _saving = false;
  SharedRow get item => widget.item;
  SharingScope get scope => widget.day.scope!;
  bool get _boolean =>
      item['mode'] == 'three_state' ||
      item['mode'] == 'checkbox' && item['taskType'] == 'habit';
  String get _access => _answerAccess(item);
  bool get _waiting => item['pendingSync'] == true || item['waiting'] == true;
  DateTime get _date => DateTime.parse(item['day']);
  bool get _allowed => SharedDay.canAnswer(item);

  Future<void> _open() async {
    if (!await ValueDraftScope.confirm(context) || !mounted) return;
    final page =
        item['kind'] == 'bundle'
            ? _SharedBundleScreen(
              scope: scope,
              grant: item,
              bundleId: item['bundleId'],
              initialDate: widget.day.date,
            )
            : _SharedContentScreen(
              scope: scope,
              grant: item,
              taskId: item['taskId'],
              date: _date,
            );
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _save({bool? answer, TaskValueInput? measured}) async {
    if (!mounted || _saving || !_allowed) {
      if (measured != null) {
        throw StateError(
          'Bitte prüfe den aktuellen Zugriff auf diesen Eintrag.',
        );
      }
      return;
    }
    final current = item;
    final sync = scope.sync;
    final path = _access;
    setState(() => _saving = true);
    try {
      final choice = await _sharedAnswerDay(
        context,
        sync: sync,
        owner: current['owner'],
        grantId: current['grantId'],
        task: _map(current['task']),
        initial: current,
        boolean: _boolean,
        answer: answer,
        measured: measured,
      );
      if (choice == null) {
        if (measured != null) {
          throw StateError('Der Wert wurde nicht gespeichert.');
        }
        return;
      }
      if (!mounted ||
          sync != scope.sync ||
          current['owner'] != item['owner'] ||
          current['entry'] != item['entry'] ||
          current['revision'] != item['revision'] ||
          current['${path}Path'] != item['${_access}Path'] ||
          current['${path}Version'] != item['${_access}Version'] ||
          !_allowed) {
        throw StateError('Der Eintrag hat sich geändert. Bitte erneut prüfen.');
      }
      final op = const Uuid().v4();
      await sync.queueSharingRequest(op, {
        'operation': op,
        'owner': item['owner'],
        ...choice.target.fields,
        'performedOn': dayKey(choice.performedOn),
        'action':
            measured != null
                ? 'recordValue'
                : _boolean
                ? 'recordBoolean'
                : 'recordCheckbox',
        if (measured != null) ...{
          'value': {
            'numberValue': measured.numberValue,
            'durationSeconds': measured.durationSeconds,
            'timeMinutes': measured.timeMinutes,
            'dayOffset': measured.dayOffset,
          },
          if (sync.calibratedCaptureTime() case final capture?)
            'captureAt': capture,
        } else if (_boolean)
          'answer': answer
        else
          'completed': answer == true,
      });
      if (dayKey(choice.day) != current['day']) {
        measured?.savedOnAnotherDay();
      }
    } catch (_) {
      if (measured != null) {
        throw StateError(
          'Der Wert konnte nicht gespeichert werden. Bitte prüfe den Eintrag.',
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Der Eintrag konnte nicht gespeichert werden. Bitte erneut versuchen.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final avatar = widget.day.avatar([item]);
    if (task == null) {
      return ValueListenableBuilder<bool>(
        valueListenable: ChecklistDensity.instance,
        builder:
            (context, compact, _) => TaskChecklistRow(
              projectColor:
                  item['projectColor'] == null
                      ? MinimalChecklistColors.of(context).outline
                      : colorFromHex(item['projectColor']),
              veryCompact: compact,
              title: InkWell(onTap: _open, child: Text(item['title'])),
              avatar: avatar,
              control: IconButton(
                tooltip: 'Bündel öffnen',
                onPressed: _open,
                icon: const Icon(Icons.chevron_right),
              ),
              minInlineWidth: 0,
              details: const [],
            ),
      );
    }
    final completed = task.isAnswered;
    final meta = [
      if (item['ownerOnly'] case final String reason) reason,
      if (widget.metaLabel != null)
        widget.metaLabel!
      else if (!DateUtils.isSameDay(_date, widget.day.date))
        MaterialLocalizations.of(context).formatMediumDate(_date),
      if (_waiting) 'Abgleich ausstehend',
      if (completed && !_allowed && !_waiting)
        if (task.entryValue case final value?)
          _measurementLabel(context, value)
        else if (_boolean && task.booleanValue != null)
          task.booleanValue! ? 'Ja' : 'Nein'
        else if (task.isCompleted)
          'Erledigt'
        else
          'Kein Eintrag',
    ];
    Widget? override;
    if (_waiting || _saving && item['mode'] != 'value') {
      override = const SizedBox.square(
        dimension: 48,
        child: Tooltip(
          message: 'Abgleich ausstehend',
          child: Icon(Icons.schedule),
        ),
      );
    } else if (!_allowed) {
      override = IconButton(
        tooltip: completed ? 'Eintrag ansehen' : 'Nur ansehen',
        onPressed: _open,
        icon: const Icon(Icons.visibility_outlined, size: 20),
      );
    }
    return TaskCard(
      task: task,
      scheduledDate: _date,
      historyDate: widget.day.date,
      recentEntries: [task.entry!],
      sharedHistory:
          (item['historyStatuses'] as Map? ?? const {}).cast<String, String>(),
      sharedInputs: {
        for (final e in (item['historyInputs'] as Map? ?? const {}).entries)
          if (e.value case {
            'origin': final String origin,
            'negative': final bool negative,
          })
            e.key as String: (origin: origin, negative: negative),
        if (_waiting && completed)
          item['day'] as String: (
            origin: 'manual',
            negative: task.booleanValue == false,
          ),
      },
      sharedOwner: item['owner'],
      metaLabel: meta.isEmpty ? null : meta.join(' · '),
      avatar: avatar,
      controlOverride: override,
      accessHint:
          item['ownerOnly'] is String
              ? item['ownerOnly']
              : _allowed
              ? null
              : completed
              ? 'Du kannst diesen Eintrag nicht korrigieren.'
              : 'Du kannst diesen Eintrag nur ansehen.',
      onCompletedChanged: (checked) => _save(answer: checked ? true : null),
      onBooleanValueChanged: (answer) => _save(answer: answer),
      onValueSaved: (value) => _save(measured: value),
      onOpenDetails: _open,
      onEdit:
          item['editPath'] != null && item['editVersion'] != null
              ? () => _modifyShared(
                context,
                scope,
                item['taskId'],
                item['title'],
                item,
                'edit',
              )
              : null,
      onEditNote: null,
      onDelete: null,
      onConfigureCardMetric: null,
    );
  }
}
