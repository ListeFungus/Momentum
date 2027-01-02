import 'package:flutter/material.dart';
import 'package:drift/drift.dart' show BooleanExpressionOperators;
import 'package:momentum/core/database/app_database.dart';
import '../../data/flexible_series.dart';
import '../../data/aufgaben_repository.dart';

Future<NextOccurrence?> chooseNextOccurrence(
  BuildContext context,
  DateTime performed, {
  TaskEntry? moving,
}) => showModalBottomSheet<NextOccurrence>(
  context: context,
  useSafeArea: true,
  isScrollControlled: true,
  showDragHandle: true,
  builder:
      (context) =>
          _NextSheet(anchor: DateUtils.dateOnly(performed), moving: moving),
);

class _NextSheet extends StatefulWidget {
  const _NextSheet({required this.anchor, this.moving});
  final DateTime anchor;
  final TaskEntry? moving;
  @override
  State<_NextSheet> createState() => _NextSheetState();
}

class _NextSheetState extends State<_NextSheet> {
  DateTime? day;
  TimeOfDay? time;
  late final TextEditingController minutes;
  DateTime plus(int d) =>
      DateTime(widget.anchor.year, widget.anchor.month, widget.anchor.day + d);
  @override
  void initState() {
    super.initState();
    day = widget.moving?.scheduledDate;
    final n = widget.moving?.plannedStartMinute;
    if (n != null) time = TimeOfDay(hour: n ~/ 60, minute: n % 60);
    minutes = TextEditingController(
      text: widget.moving?.plannedDurationMinutes?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    minutes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final format = MaterialLocalizations.of(context).formatMediumDate;
    final moving = widget.moving != null;
    final min = plus(moving ? 0 : 1);
    final minute = time == null ? null : time!.hour * 60 + time!.minute;
    final duration = int.tryParse(minutes.text.trim());
    final valid =
        (minutes.text.trim().isEmpty && time == null) ||
        (duration != null && duration > 0 && (minute ?? 0) + duration <= 1440);
    final selected = day != null && !day!.isBefore(min);
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          0,
          20,
          16 + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              moving ? 'Termin verschieben' : 'Wann wieder?',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 6),
            Text(
              moving
                  ? 'Bisher am ${format(widget.moving!.scheduledDate)}'
                  : 'Ab Erledigung am ${format(widget.anchor)}',
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [
                for (final entry
                    in (moving
                            ? {0: 'Heute', 1: 'Morgen', 7: 'In 1 Woche'}
                            : {
                              1: 'Morgen',
                              5: 'In 5 Tagen',
                              7: 'In 1 Woche',
                              14: 'In 2 Wochen',
                            })
                        .entries)
                  ChoiceChip(
                    label: Text(
                      entry.key == 1 &&
                              !moving &&
                              !DateUtils.isSameDay(
                                widget.anchor,
                                DateTime.now(),
                              )
                          ? 'Am Folgetag'
                          : entry.value,
                    ),
                    selected: day == plus(entry.key),
                    onSelected: (_) => setState(() => day = plus(entry.key)),
                  ),
              ],
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_today_outlined),
              title: Text(selected ? format(day!) : 'Datum wählen'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final result = await showDatePicker(
                  context: context,
                  initialDate: selected ? day : min,
                  firstDate: min,
                  lastDate: DateTime(min.year + 100, 12, 31),
                );
                if (result != null && mounted) setState(() => day = result);
              },
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () async {
                      if (time != null) {
                        setState(() => time = null);
                        return;
                      }
                      final t = await showTimePicker(
                        context: context,
                        initialTime: const TimeOfDay(hour: 9, minute: 0),
                      );
                      if (t != null && mounted) {
                        setState(() {
                          time = t;
                          if (minutes.text.trim().isEmpty) minutes.text = '30';
                        });
                      }
                    },
                    child: Text(
                      time == null ? 'Uhrzeit' : '${time!.format(context)} ×',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: minutes,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Dauer',
                      suffixText: 'Min.',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            if (!valid)
              Text(
                'Wähle eine Dauer, die noch in diesen Tag passt.',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const SizedBox(height: 18),
            FilledButton(
              onPressed:
                  selected && valid
                      ? () => Navigator.pop(
                        context,
                        NextOccurrence(
                          day!,
                          minute: minute,
                          duration: duration,
                        ),
                      )
                      : null,
              child: Text(
                moving ? 'Termin verschieben' : 'Erledigen und einplanen',
              ),
            ),
            if (!moving)
              TextButton(
                onPressed:
                    () => Navigator.pop(context, const NextOccurrence.end()),
                child: const Text('Ohne Folgetermin abschließen'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Abbrechen'),
            ),
          ],
        ),
      ),
    );
  }
}

class MoveFlexibleDate extends StatelessWidget {
  const MoveFlexibleDate({super.key, required this.repo, required this.taskId});
  final AufgabenRepository repo;
  final String taskId;
  @override
  Widget build(BuildContext context) {
    final db = repo.database;
    return StreamBuilder<List<TaskEntry>>(
      stream:
          (db.select(db.taskEntries)..where(
            (e) => e.taskId.equals(taskId) & e.status.equals('pending'),
          )).watch(),
      builder: (context, snapshot) {
        final entry = snapshot.data?.firstOrNull;
        if (entry == null) return const SizedBox.shrink();
        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Offenen Termin verschieben'),
          subtitle: Text(
            MaterialLocalizations.of(
              context,
            ).formatMediumDate(entry.scheduledDate),
          ),
          trailing: const Icon(Icons.edit_calendar_outlined),
          onTap: () async {
            final choice = await chooseNextOccurrence(
              context,
              repo.today,
              moving: entry,
            );
            if (choice == null || !context.mounted) return;
            try {
              await repo.flexible.move(entry, choice);
            } catch (error) {
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      error is StateError
                          ? error.message
                          : 'Bitte prüfe Datum und Uhrzeit.',
                    ),
                  ),
                );
              }
            }
          },
        );
      },
    );
  }
}
