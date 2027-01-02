import 'package:flutter/material.dart';
import 'package:momentum/core/settings/local_preferences.dart';

Future<void> editDayBudget(
  BuildContext context,
  LocalPreferences preferences,
) async {
  final old = await preferences.budget;
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (_) => _BudgetDialog(preferences, old),
  );
}

class _BudgetDialog extends StatefulWidget {
  const _BudgetDialog(this.preferences, this.old);
  final LocalPreferences preferences;
  final DayBudget old;
  @override
  State<_BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<_BudgetDialog> {
  late final count = TextEditingController(text: widget.old.tasks?.toString());
  late final minutes = TextEditingController(
    text: widget.old.minutes?.toString(),
  );
  String? error;
  bool busy = false;

  @override
  void dispose() {
    count.dispose();
    minutes.dispose();
    super.dispose();
  }

  Future<void> save() async {
    int? number(TextEditingController c) => int.tryParse(c.text.trim());
    if ([
      count,
      minutes,
    ].any((c) => c.text.trim().isNotEmpty && (number(c) ?? 0) <= 0)) {
      setState(
        () =>
            error =
                'Bitte positive ganze Zahlen eingeben oder das Feld leeren.',
      );
      return;
    }
    setState(() => busy = true);
    try {
      await widget.preferences.put('budget', {
        'tasks': number(count),
        'minutes': number(minutes),
      });
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          error = 'Speichern fehlgeschlagen.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Tageslimit'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'Du erhältst einen Hinweis, wenn du mehr einplanst. Leere Felder deaktivieren das jeweilige Limit.',
        ),
        TextField(
          controller: count,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Aufgaben pro Tag'),
        ),
        TextField(
          controller: minutes,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Geplante Minuten pro Tag',
          ),
        ),
        const SizedBox(height: 12),
        const Text(
          'Gezählt werden eigene Aufgaben am Fälligkeitstag, auch nach dem Abhaken. Nur bekannte Dauern zählen zur Zeit. Habits, reine Trackings und Rückstände bleiben außen vor.',
        ),
        if (error != null)
          Text(
            error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context),
        child: const Text('Abbrechen'),
      ),
      FilledButton(
        onPressed: busy ? null : save,
        child: const Text('Speichern'),
      ),
    ],
  );
}

class DayBudgetNotice extends StatefulWidget {
  const DayBudgetNotice({
    required this.preferences,
    required this.durations,
    this.onCalendar,
    super.key,
  });
  final LocalPreferences preferences;
  final Iterable<int?> durations;
  final VoidCallback? onCalendar;
  @override
  State<DayBudgetNotice> createState() => _DayBudgetNoticeState();
}

class _DayBudgetNoticeState extends State<DayBudgetNotice> {
  DayBudget? budget;
  void load() async {
    final prefs = widget.preferences;
    final result = await prefs.budget;
    if (mounted && widget.preferences == prefs) setState(() => budget = result);
  }

  @override
  void initState() {
    super.initState();
    widget.preferences.addListener(load);
    load();
  }

  @override
  void didUpdateWidget(DayBudgetNotice oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.preferences != oldWidget.preferences) {
      oldWidget.preferences.removeListener(load);
      widget.preferences.addListener(load);
      budget = null;
      load();
    }
  }

  @override
  void dispose() {
    widget.preferences.removeListener(load);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final message = budget?.warning(widget.durations);
    if (message == null) return const SizedBox.shrink();
    return Material(
      color: Theme.of(context).colorScheme.secondaryContainer,
      child: InkWell(
        onTap:
            widget.onCalendar ??
            () => editDayBudget(context, widget.preferences),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              const Icon(Icons.event_busy_outlined, size: 18),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '$message · ${widget.onCalendar == null ? "Limit ändern" : "Im Kalender umplanen"}',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const Icon(Icons.chevron_right, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}
