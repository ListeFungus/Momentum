import 'package:flutter/material.dart';
import 'package:momentum/core/date/calendar_days.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/data/task_capture_mode.dart';
import 'package:momentum/features/aufgaben/data/task_value_commitment.dart';
import 'package:momentum/features/aufgaben/data/task_value_type.dart';
import 'package:momentum/features/aufgaben/data/task_value_unit.dart';

enum _Capture {
  yesNo('Ja/Nein'),
  check('Abhaken'),
  number('Zahl / Wert', TaskValueType.number, TaskValueUnitKey.custom, 'Wert'),
  duration('Dauer', TaskValueType.duration, TaskValueUnitKey.minute, 'Minuten'),
  time(
    'Uhrzeit',
    TaskValueType.timeOfDay,
    TaskValueUnitKey.timeOfDay,
    'Uhrzeit',
  );

  const _Capture(
    this.label, [
    this.type = TaskValueType.none,
    this.unit = TaskValueUnitKey.none,
    this.unitLabel = '',
  ]);
  final String label, type, unit, unitLabel;
}

enum _Starter {
  simple('Einfaches Habit-Tracking', Icons.today_outlined, _Capture.yesNo),
  learning('Lernen', Icons.school_outlined, _Capture.duration),
  movement('Bewegung', Icons.directions_walk, _Capture.yesNo),
  sleep('Schlafenszeit', Icons.bedtime_outlined, _Capture.time),
  shopping('Einkaufen', Icons.shopping_cart_outlined),
  cleaning('Wohnung aufräumen', Icons.cleaning_services_outlined);

  const _Starter(this.title, this.icon, [this.capture]);
  final String title;
  final IconData icon;
  final _Capture? capture;
}

Future<bool?> chooseHabitCreation(BuildContext context) =>
    showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder:
          (context) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                ListTile(
                  leading: const Icon(Icons.edit_outlined),
                  title: const Text('Freie Aufgabe erstellen'),
                  subtitle: const Text('Alle Einstellungen selbst wählen'),
                  onTap: () => Navigator.pop(context, false),
                ),
                ListTile(
                  leading: const Icon(Icons.auto_awesome_motion_outlined),
                  title: const Text('Habitvorlagen'),
                  subtitle: const Text('Mit einer täglichen Routine starten'),
                  onTap: () => Navigator.pop(context, true),
                ),
              ],
            ),
          ),
    );

Future<void> showStarters(
  BuildContext context,
  AufgabenRepository repository, {
  bool habitsOnly = false,
}) async {
  final starter = await showModalBottomSheet<_Starter>(
    context: context,
    showDragHandle: true,
    builder:
        (context) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Text(
                  habitsOnly ? 'Habitvorlagen' : 'Aufgaben und Habits',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              for (final item in _Starter.values)
                if (!habitsOnly || item.capture != null)
                  ListTile(
                    leading: Icon(item.icon),
                    title: Text(item.title),
                    subtitle: Text(
                      item.capture == null
                          ? 'Einmalig · heute'
                          : item == _Starter.simple
                          ? 'Täglich · Erfassungsart wählen'
                          : 'Täglich · ${item.capture!.label}',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pop(context, item),
                  ),
            ],
          ),
        ),
  );
  if (starter != null && context.mounted) {
    await _showEditor(context, repository, starter);
  }
}

Future<void> showQuickTask(
  BuildContext context,
  AufgabenRepository repository,
) => _showEditor(context, repository, null);

Future<void> _showEditor(
  BuildContext context,
  AufgabenRepository repository,
  _Starter? starter,
) async {
  final message = await showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _QuickEditor(repository, starter),
  );
  if (message != null && context.mounted) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }
}

class _QuickEditor extends StatefulWidget {
  const _QuickEditor(this.repository, this.starter);
  final AufgabenRepository repository;
  final _Starter? starter;

  @override
  State<_QuickEditor> createState() => _QuickEditorState();
}

class _QuickEditorState extends State<_QuickEditor> {
  late final _name = TextEditingController(
    text: widget.starter == _Starter.simple ? '' : widget.starter?.title ?? '',
  );
  final _description = TextEditingController();
  late DateTime _dueDate = widget.repository.today;
  late _Capture? _capture = widget.starter?.capture;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving) return;
    if (_name.text.trim().isEmpty) {
      setState(
        () =>
            _error =
                _capture == null
                    ? 'Bitte gib einen Titel ein.'
                    : 'Bitte gib einen Namen ein.',
      );
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final capture = _capture;
      if (capture == null) {
        await widget.repository.createQuickTask(
          _name.text,
          description: _description.text,
          dueDate: _dueDate,
        );
      } else {
        await widget.repository.createTask(
          name: _name.text,
          beschreibung: _description.text,
          projectId: null,
          erfassungsmodus: switch (capture) {
            _Capture.yesNo => TaskCaptureMode.threeState,
            _Capture.check => TaskCaptureMode.checkbox,
            _ => TaskCaptureMode.value,
          },
          valueType: capture.type,
          valueUnitKey: capture.unit,
          valueUnitLabel: capture.unitLabel,
          valueCommitment:
              capture.type == TaskValueType.none
                  ? TaskValueCommitment.none
                  : TaskValueCommitment.required,
        );
      }
      if (!mounted) return;
      final date = MaterialLocalizations.of(
        context,
      ).formatCompactDate(_dueDate);
      Navigator.pop(
        context,
        capture != null
            ? 'Tägliches Habit erstellt.'
            : _dueDate == widget.repository.today
            ? 'Aufgabe für heute erstellt.'
            : 'Aufgabe erstellt · fällig am $date',
      );
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'Speichern fehlgeschlagen. Bitte versuche es erneut.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final habit = _capture != null;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        title: Text(habit ? 'Tägliches Habit' : 'Schnellaufgabe'),
        scrollable: true,
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (habit) ...[
              const Text(
                'Ab heute jeden Tag. Fehlende Einträge bleiben offen.',
              ),
              const SizedBox(height: 16),
            ],
            TextField(
              controller: _name,
              autofocus: true,
              enabled: !_saving,
              decoration: InputDecoration(labelText: habit ? 'Name' : 'Titel'),
              textInputAction:
                  habit ? TextInputAction.next : TextInputAction.done,
              onSubmitted: habit ? null : (_) => _save(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _description,
              enabled: !_saving,
              maxLines: 3,
              minLines: 1,
              decoration: const InputDecoration(
                labelText: 'Beschreibung',
                hintText: 'Optional',
                floatingLabelBehavior: FloatingLabelBehavior.always,
              ),
            ),
            const SizedBox(height: 12),
            if (habit)
              DropdownButtonFormField<_Capture>(
                value: _capture,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Erfassungsart'),
                items: [
                  for (final item in _Capture.values)
                    DropdownMenuItem(value: item, child: Text(item.label)),
                ],
                onChanged:
                    _saving
                        ? null
                        : (value) => setState(() => _capture = value!),
              )
            else
              _QuickDueDate(
                day: _dueDate,
                today: widget.repository.today,
                onChanged:
                    _saving ? null : (day) => setState(() => _dueDate = day),
              ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Abbrechen'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('Speichern'),
          ),
        ],
      ),
    );
  }
}

class _QuickDueDate extends StatelessWidget {
  const _QuickDueDate({
    required this.day,
    required this.today,
    required this.onChanged,
  });

  final DateTime day, today;
  final ValueChanged<DateTime>? onChanged;

  @override
  Widget build(BuildContext context) {
    final first = DateTime(1900);
    final last = DateTime(2100, 12, 31);
    final date = MaterialLocalizations.of(context).formatCompactDate(day);
    final label = switch (calendarDaysBetween(today, day)) {
      -1 => 'Gestern',
      0 => 'Heute',
      1 => 'Morgen',
      2 => 'Übermorgen',
      _ => date,
    };
    return Row(
      children: [
        IconButton(
          tooltip: 'Vorheriger Tag',
          onPressed:
              onChanged != null && day.isAfter(first)
                  ? () => onChanged!(calendarAddDays(day, -1))
                  : null,
          icon: const Icon(Icons.chevron_left),
        ),
        Expanded(
          child: Tooltip(
            message: 'Fälligkeitsdatum auswählen',
            child: TextButton.icon(
              onPressed:
                  onChanged == null
                      ? null
                      : () async {
                        final selected = await showDatePicker(
                          context: context,
                          initialDate: day,
                          currentDate: today,
                          firstDate: first,
                          lastDate: last,
                          helpText: 'Fälligkeit auswählen',
                        );
                        if (context.mounted && selected != null) {
                          onChanged!(selected);
                        }
                      },
              style: TextButton.styleFrom(padding: EdgeInsets.zero),
              icon: const Icon(Icons.calendar_month_outlined, size: 20),
              label: Text(label, semanticsLabel: 'Fällig am $date'),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Nächster Tag',
          onPressed:
              onChanged != null && day.isBefore(last)
                  ? () => onChanged!(calendarAddDays(day, 1))
                  : null,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}
