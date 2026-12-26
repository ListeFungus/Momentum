part of 'shared_access_screen.dart';

class _SharedTaskRow extends StatefulWidget {
  const _SharedTaskRow({required this.item, required this.day, super.key});
  final SharedRow item;
  final SharedDay day;
  @override
  State<_SharedTaskRow> createState() => _SharedTaskRowState();
}

class _SharedTaskRowState extends State<_SharedTaskRow> {
  bool _expanded = false;
  bool _saving = false;
  SharedRow get item => widget.item;
  SharingScope get scope => widget.day.scope!;
  bool get _boolean =>
      item['mode'] == 'three_state' ||
      item['mode'] == 'checkbox' && item['taskType'] == 'habit';
  String get _access =>
      item['status'] == 'pending' ? 'recording' : 'correction';
  bool get _waiting => item['pendingSync'] == true;
  DateTime get _date => DateTime.parse(item['day']);
  bool get _allowed =>
      item['${_access}Path'] != null && item['${_access}Version'] != null;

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
    if (!mounted || _saving || _waiting || !_allowed) {
      if (measured != null) {
        throw StateError(
          'Bitte prüfe den aktuellen Zugriff auf diesen Eintrag.',
        );
      }
      return;
    }
    final current = item;
    final date = _date;
    final sync = scope.sync;
    final path = _access;
    setState(() => _saving = true);
    try {
      final performed =
          answer != null || measured != null
              ? await selectPerformedOnForPastEntry(context, date)
              : date;
      if (performed == null) {
        if (measured != null) {
          throw StateError('Der Wert wurde nicht gespeichert.');
        }
        return;
      }
      if (!mounted ||
          sync != scope.sync ||
          current['revision'] != item['revision'] ||
          current['${path}Path'] != item['${_access}Path'] ||
          current['${path}Version'] != item['${_access}Version'] ||
          _waiting) {
        throw StateError('Der Eintrag hat sich geändert. Bitte erneut prüfen.');
      }
      final op = const Uuid().v4();
      await sync.queueSharingRequest(op, {
        'operation': op,
        'owner': item['owner'],
        'taskId': item['taskId'],
        'entryId': item['entry'],
        'action':
            measured != null
                ? 'recordValue'
                : _boolean
                ? 'recordBoolean'
                : 'recordCheckbox',
        'grantId': item['${path}Path'],
        'grantVersion': item['${path}Version'],
        'baseRevision': item['revision'],
        'performedOn': dayKey(performed),
        if (measured != null) ...{
          'value': {
            'numberValue': measured.numberValue,
            'durationSeconds': measured.durationSeconds,
            'timeMinutes': measured.timeMinutes,
            'dayOffset': measured.dayOffset,
          },
          if (sync.calibratedCaptureTime() case final capture?)
            'captureAt': capture,
          if (item['virtual'] == true) ...{
            'virtual': true,
            'scheduledDay': dayKey(date),
          },
        } else if (_boolean)
          'answer': answer
        else
          'completed': answer == true,
      });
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

  Widget _control(MinimalChecklistColors colors) {
    if (item['kind'] == 'bundle') {
      return IconButton(
        tooltip: 'Bündel öffnen',
        onPressed: _open,
        icon: const Icon(Icons.chevron_right),
      );
    }
    if (_waiting || _saving && item['mode'] != 'value') {
      return const SizedBox.square(
        dimension: 48,
        child: Tooltip(
          message: 'Abgleich ausstehend',
          child: Icon(Icons.schedule),
        ),
      );
    }
    if (!_allowed) {
      return IconButton(
        tooltip:
            item['status'] == 'pending' ? 'Nur ansehen' : 'Eintrag ansehen',
        onPressed: _open,
        icon: const Icon(Icons.visibility_outlined, size: 20),
      );
    }
    if (_boolean) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final yes in [false, true]) ...[
            if (yes) const SizedBox(width: 8),
            TaskAnswerButton(
              yes: yes,
              selected: item['answer'] == (yes ? 1 : 0),
              successful: yes == (item['successValue'] == 1),
              palette: colors,
              onPressed:
                  () => _save(
                    answer: item['answer'] == (yes ? 1 : 0) ? null : yes,
                  ),
            ),
          ],
        ],
      );
    }
    if (item['mode'] == 'checkbox') {
      return SizedBox.square(
        dimension: 48,
        child: Checkbox(
          value: item['status'] == 'success',
          semanticLabel: '${item['title']} erledigt',
          onChanged: (v) => _save(answer: v == true ? true : null),
        ),
      );
    }
    if (item['mode'] == 'value' &&
        item['task'] != null &&
        item['record'] != null) {
      final db = scope.sync.database;
      final task = TaskForDate(
        task: db.aufgaben.map(
          transferAccountRow('aufgaben', _map(item['task']), upload: false)!,
        ),
        entry: db.taskEntries.map(
          transferAccountRow(
            'task_entries',
            _map(item['record']),
            upload: false,
          )!,
        ),
        entryValue:
            item['value'] == null
                ? null
                : db.taskEntryValues.map(_map(item['value'])),
        project: null,
      );
      return ValueTaskInput(
        task: task,
        scheduledDate: _date,
        compact: true,
        showDayOffset: _expanded,
        draftNamespace: 'shared:${item['owner']}:',
        onSave: (input) => _save(measured: input),
      );
    }
    return IconButton(
      tooltip: 'Details öffnen',
      onPressed: _open,
      icon: const Icon(Icons.chevron_right),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = MinimalChecklistColors.of(context);
    final completed = item['status'] != null && item['status'] != 'pending';
    final readOnly = !_allowed && item['kind'] != 'bundle';
    final meta = [
      if (!DateUtils.isSameDay(_date, widget.day.date))
        MaterialLocalizations.of(context).formatMediumDate(_date),
      if (_waiting) 'Abgleich ausstehend',
      if (completed && readOnly && !_waiting)
        if (item['mode'] == 'value' && item['value'] != null)
          _measurementLabel(
            context,
            scope.sync.database.taskEntryValues.map(_map(item['value'])),
          )
        else if (_boolean && item['answer'] != null)
          item['answer'] == 1 ? 'Ja' : 'Nein'
        else if (item['status'] == 'success')
          'Erledigt'
        else
          'Kein Eintrag',
    ];
    return ValueListenableBuilder<bool>(
      valueListenable: ChecklistDensity.instance,
      builder:
          (context, compact, _) => TaskChecklistRow(
            projectColor:
                item['projectColor'] == null
                    ? colors.outline
                    : colorFromHex(item['projectColor']),
            veryCompact: compact,
            avatar: widget.day.avatar([item]),
            control: _control(colors),
            minInlineWidth:
                !_allowed
                    ? 0
                    : _boolean
                    ? 345
                    : item['mode'] == 'value'
                    ? 395
                    : 0,
            title: InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          item['title'],
                          style: TextStyle(
                            color: colors.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                        Icon(
                          _expanded
                              ? Icons.keyboard_arrow_up
                              : Icons.keyboard_arrow_down,
                          size: 17,
                          color: colors.muted,
                        ),
                      ],
                    ),
                    if (meta.isNotEmpty)
                      Text(
                        meta.join(' · '),
                        style: TextStyle(fontSize: 11, color: colors.muted),
                      ),
                  ],
                ),
              ),
            ),
            details:
                _expanded
                    ? [
                      Divider(color: colors.line, height: 16),
                      if (item['projectName'] case final String name)
                        Text(name),
                      if (readOnly)
                        Text(
                          completed
                              ? 'Du kannst diesen Eintrag nicht korrigieren.'
                              : 'Du kannst diesen Eintrag nur ansehen.',
                        ),
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        children: [
                          TextButton(
                            onPressed: _open,
                            child: const Text('Details öffnen'),
                          ),
                          if (item['editPath'] != null)
                            TextButton.icon(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              label: const Text('Bearbeiten'),
                              onPressed:
                                  () => _modifyShared(
                                    context,
                                    scope,
                                    item['taskId'],
                                    item['title'],
                                    item,
                                    'edit',
                                  ),
                            ),
                        ],
                      ),
                    ]
                    : const [],
          ),
    );
  }
}
