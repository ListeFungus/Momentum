import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:momentum/features/aufgaben/data/task_entry_status.dart';
import 'package:momentum/features/aufgaben/data/task_work.dart';

part 'task_work_field.dart';
part 'task_work_sessions.dart';

Future<void> _perform(
  BuildContext context,
  Future<void> Function() action,
) async {
  try {
    await action();
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error is StateError
              ? error.message
              : 'Änderung nicht gespeichert. Bitte erneut versuchen.',
        ),
      ),
    );
  }
}

Future<String?> _input(
  BuildContext context,
  String title,
  String label, {
  String value = '',
  bool minutes = false,
  bool multiline = false,
}) => showDialog<String>(
  context: context,
  builder: (ctx) {
    var current = value;
    return AlertDialog(
      title: Text(title),
      scrollable: true,
      content: TextFormField(
        initialValue: value,
        autofocus: true,
        maxLines: multiline ? 4 : 1,
        maxLength:
            minutes
                ? 6
                : multiline
                ? 2000
                : 150,
        inputFormatters:
            minutes ? [FilteringTextInputFormatter.digitsOnly] : null,
        keyboardType:
            minutes
                ? TextInputType.number
                : multiline
                ? TextInputType.multiline
                : TextInputType.text,
        decoration: InputDecoration(labelText: label),
        onChanged: (v) => current = v,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Abbrechen'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(ctx, current.trim()),
          child: const Text('Speichern'),
        ),
      ],
    );
  },
);

class WorkSummary extends StatelessWidget {
  const WorkSummary({super.key, required this.state});
  final TaskWork state;
  @override
  Widget build(BuildContext context) {
    final status = state.status;
    final active = state.current;
    final textStyle = Theme.of(context).textTheme.labelMedium;
    final children = <Widget>[
      if (state.steps.isNotEmpty)
        Text('${state.checked.length}/${state.steps.length} Schritte'),
      if (status != null)
        Text.rich(
          TextSpan(
            children: [
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Icon(Icons.circle, size: 10, color: Color(status.color)),
              ),
              TextSpan(
                text:
                    '  ${status.name}${status.pause && state.entry.status == TaskEntryStatus.pending ? ' · Frist pausiert' : ''}',
              ),
            ],
          ),
        ),
      if (active != null)
        Text(active.runningSince == null ? 'Timer pausiert' : 'Timer läuft'),
      if (state.blocked)
        Text('Gesperrt · ${state.missing.values.join(', ')} fehlt'),
    ];
    if (children.isEmpty) return const SizedBox.shrink();
    return DefaultTextStyle.merge(
      style: textStyle,
      child: Wrap(spacing: 10, runSpacing: 2, children: children),
    );
  }
}

class WorkDetails extends StatelessWidget {
  const WorkDetails({
    super.key,
    required this.service,
    required this.state,
    required this.onComplete,
  });
  final TaskWorkService service;
  final TaskWork state;
  final ValueChanged<bool> onComplete;
  String get id => state.entry.id;

  Future<void> _status(BuildContext context) async {
    final statuses = await service.statuses();
    if (!context.mounted) return;
    final choice = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder:
          (ctx) => SafeArea(
            child: ListView(
              shrinkWrap: true,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                  child: Text(
                    'Bearbeitungsstatus',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                ),
                for (final s in statuses)
                  ListTile(
                    leading: Icon(
                      Icons.circle,
                      color: Color(s.color),
                      size: 18,
                    ),
                    title: Text(s.name),
                    subtitle: Text(
                      s.pause ? 'Frist pausiert' : 'Frist läuft weiter',
                    ),
                    selected: s.id == state.status?.id,
                    onTap: () => Navigator.pop(ctx, s.id),
                  ),
                if (state.status != null)
                  ListTile(
                    leading: const Icon(Icons.clear),
                    title: const Text('Status entfernen'),
                    onTap: () => Navigator.pop(ctx, 'clear'),
                  ),
                ListTile(
                  leading: const Icon(Icons.add),
                  title: const Text('Neuer Status'),
                  onTap: () => Navigator.pop(ctx, 'add'),
                ),
              ],
            ),
          ),
    );
    if (choice == null || !context.mounted) return;
    if (choice == 'add') {
      final result = await showDialog<({String name, int color, bool pause})>(
        context: context,
        builder: (_) => const _StatusDialog(),
      );
      if (result == null) return;
      final status = await service.createStatus(
        result.name,
        result.color,
        result.pause,
      );
      await service.assign(id, status);
      return;
    }
    await service.assign(
      id,
      choice == 'clear' ? null : statuses.firstWhere((s) => s.id == choice),
    );
  }

  Future<void> _requirements(BuildContext context) async {
    final selected = await _choosePrerequisites(
      context,
      service,
      state.requires,
      id,
    );
    if (selected != null) await service.link(id, selected);
  }

  @override
  Widget build(BuildContext context) {
    final open = state.entry.status == TaskEntryStatus.pending;
    final checked = state.checked;
    final notes = state.notes;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.steps.isNotEmpty) ...[
          for (final step in state.steps)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(step.name, style: theme.textTheme.bodyMedium),
                    subtitle:
                        notes[step.id] != null ? Text(notes[step.id]!) : null,
                    value: checked.contains(step.id),
                    onChanged:
                        !open || state.blocked
                            ? null
                            : (value) {
                              if (value == true &&
                                  checked.length + 1 == state.steps.length) {
                                // The regular answer flow can ask for a day or next date.
                                // Cancelling leaves the previous checkmarks intact.
                                onComplete(true);
                              } else {
                                _perform(
                                  context,
                                  () =>
                                      service.setStep(id, step.id, done: value),
                                );
                              }
                            },
                  ),
                ),
                if (open)
                  IconButton(
                    tooltip: 'Notiz für ${step.name}',
                    icon: Icon(
                      notes[step.id] == null
                          ? Icons.note_add_outlined
                          : Icons.edit_note_outlined,
                      size: 19,
                    ),
                    onPressed:
                        () => _perform(context, () async {
                          final note = await _input(
                            context,
                            step.name,
                            'Notiz',
                            value: notes[step.id] ?? '',
                            multiline: true,
                          );
                          if (note != null) {
                            await service.setStep(id, step.id, note: note);
                          }
                        }),
                  ),
              ],
            ),
        ],
        if (open)
          Wrap(
            spacing: 10,
            children: [
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                onPressed: () => _perform(context, () => _status(context)),
                icon: const Icon(Icons.sell_outlined, size: 18),
                label: Text(state.status == null ? 'Status' : 'Status ändern'),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
                onPressed:
                    () => _perform(context, () => _requirements(context)),
                icon: const Icon(Icons.link, size: 18),
                label: Text(
                  state.requires.isEmpty
                      ? 'Voraussetzungen'
                      : '${state.requires.length} verknüpft',
                ),
              ),
            ],
          ),
        if (state.trackTime || state.sessions.isNotEmpty)
          _WorkSessions(service: service, state: state),
      ],
    );
  }
}

class _StatusDialog extends StatefulWidget {
  const _StatusDialog();
  @override
  State<_StatusDialog> createState() => _StatusDialogState();
}

class _StatusDialogState extends State<_StatusDialog> {
  static const colors = {
    0xff187254: 'Grün',
    0xff2368a1: 'Blau',
    0xffc47518: 'Orange',
    0xffae3448: 'Rot',
    0xff8858a3: 'Violett',
    0xff65696b: 'Grau',
  };
  String name = '';
  int color = colors.keys.first;
  bool pause = false;
  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Neuer Status'),
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          maxLength: 50,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Name',
            hintText: 'Warte auf Antwort',
          ),
          onChanged: (v) => setState(() => name = v.trim()),
        ),
        Wrap(
          children: [
            for (final option in colors.entries)
              IconButton(
                tooltip: option.value,
                isSelected: option.key == color,
                onPressed: () => setState(() => color = option.key),
                icon: Icon(
                  option.key == color ? Icons.check_circle : Icons.circle,
                  color: Color(option.key),
                  size: 30,
                ),
              ),
          ],
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Frist pausieren'),
          value: pause,
          subtitle: Text(
            pause ? 'Die Restzeit bleibt erhalten.' : 'Die Frist läuft weiter.',
          ),
          onChanged: (value) => setState(() => pause = value),
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Abbrechen'),
      ),
      FilledButton(
        onPressed:
            name.isEmpty
                ? null
                : () => Navigator.pop(context, (
                  name: name,
                  color: color,
                  pause: pause,
                )),
        child: const Text('Übernehmen'),
      ),
    ],
  );
}
