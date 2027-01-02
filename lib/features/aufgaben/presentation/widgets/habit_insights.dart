import 'package:flutter/material.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';

Future<void> editTrackingInterval(
  BuildContext context,
  AufgabenRepository repo,
  String id,
) async {
  final prior = (await repo.reminderIntervals())[id];
  if (!context.mounted) return;
  final form = GlobalKey<FormState>();
  String text = prior?.toString() ?? '10';
  final value = await showDialog<int>(
    context: context,
    builder:
        (context) => AlertDialog(
          title: const Text('Messung in der App erinnern'),
          scrollable: true,
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Der Hinweis erscheint in „Habits“ ab der letzten Messung oder dem Trackingstart. Es entstehen keine Pflichttermine.',
                ),
                const SizedBox(height: 12),
                TextFormField(
                  initialValue: text,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Abstand in Tagen',
                  ),
                  onChanged: (s) => text = s,
                  validator: (s) {
                    final n = int.tryParse(s ?? '') ?? 0;
                    return n < 1 || n > 3650
                        ? 'Bitte 1 bis 3650 Tage wählen.'
                        : null;
                  },
                ),
              ],
            ),
          ),
          actions: [
            if (prior != null)
              TextButton(
                onPressed: () => Navigator.pop(context, 0),
                child: const Text('Deaktivieren'),
              ),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) {
                  Navigator.pop(context, int.parse(text));
                }
              },
              child: const Text('Speichern'),
            ),
          ],
        ),
  );
  if (value == null || !context.mounted) return;
  try {
    await repo.setReminderInterval(id, value == 0 ? null : value);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            value == 0
                ? 'Hinweis deaktiviert.'
                : 'Hinweis nach $value Tagen gespeichert.',
          ),
        ),
      );
    }
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hinweis konnte nicht gespeichert werden.'),
        ),
      );
    }
  }
}

class MeasurementNotice extends StatelessWidget {
  const MeasurementNotice(this.repo, this.day, {super.key});
  final AufgabenRepository repo;
  final DateTime day;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: repo.preferences,
    builder:
        (_, _) => StreamBuilder<List<String>>(
          stream: repo.dueMeasurements(day),
          builder: (_, snapshot) {
            final names = snapshot.data ?? const [];
            if (names.isEmpty) return const SizedBox.shrink();
            return ListTile(
              leading: const Icon(Icons.notifications_none),
              title: const Text('Zeit für eine Messung?'),
              subtitle: Text(names.join(' · ')),
            );
          },
        ),
  );
}

class StreakCard extends StatelessWidget {
  const StreakCard(this.repo, this.id, {super.key});
  final AufgabenRepository repo;
  final String id;
  @override
  Widget build(BuildContext context) => StreamBuilder<HabitStreak>(
    stream: repo.watchStreak(id),
    builder: (_, snapshot) {
      final streak = snapshot.data;
      if (streak == null) return const SizedBox.shrink();
      final last = streak.lastBreak;
      return Card(
        child: ExpansionTile(
          title: const Text('Erfolgsserie seit Beginn'),
          subtitle: Text(
            'Aktuell ${streak.current} · Längste ${streak.longest} · Unterbrechungen ${streak.breaks}',
          ),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          children: [
            Text(
              '${last == null ? "" : "Zuletzt unterbrochen am ${last.day}.${last.month}.${last.year}. "}Gezählt werden aufeinanderfolgende erfolgreiche Fälligkeiten. Ausfälle und frühere offene Termine unterbrechen die Serie. Ein heute noch offener Termin bleibt neutral. Nachträge aktualisieren die Serie.',
            ),
          ],
        ),
      );
    },
  );
}
