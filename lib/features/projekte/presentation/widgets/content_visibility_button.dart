import 'package:flutter/material.dart';
import '../../data/project_goals.dart';

class ContentVisibilityButton extends StatelessWidget {
  const ContentVisibilityButton({
    required this.name,
    required this.hidden,
    required this.onChanged,
    super.key,
  });
  final String name;
  final bool hidden;
  final Future<void> Function(bool value) onChanged;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    style: TextButton.styleFrom(
      foregroundColor:
          hidden
              ? Theme.of(context).colorScheme.primary
              : Theme.of(context).colorScheme.onSurfaceVariant,
    ),
    icon: Icon(
      hidden ? Icons.lock_outline : Icons.lock_open_outlined,
      size: 16,
    ),
    label: Text(hidden ? 'Privat' : 'Sichtbarkeit'),
    onPressed:
        () => changeContentVisibility(
          context,
          name: name,
          hidden: hidden,
          onChanged: onChanged,
        ),
  );
}

Future<void> changeContentVisibility(
  BuildContext context, {
  required String name,
  required bool hidden,
  required Future<void> Function(bool) onChanged,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder:
        (ctx) => AlertDialog(
          scrollable: true,
          title: Text(hidden ? 'Privat aufheben?' : 'Nur für mich behalten?'),
          content: Text(
            hidden
                ? '„$name“ folgt wieder den Freigaben des Projekts oder der Kategorie. Frühere Einzelfreigaben werden wieder aktiv, je nach Berechtigung auch mit Verlauf.'
                : '„$name“ ist nach der Synchronisierung nur für dich sichtbar. Auch Einzelfreigaben ruhen. Bereits gesehene oder kopierte Inhalte lassen sich nicht zurückholen.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Abbrechen'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(hidden ? 'Freigaben übernehmen' : 'Privat machen'),
            ),
          ],
        ),
  );
  if (ok != true || !context.mounted) return;
  try {
    await onChanged(!hidden);
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is GoalProblem
                ? e.message
                : 'Sichtbarkeit konnte nicht geändert werden.',
          ),
        ),
      );
    }
  }
}

class PrivateContentSwitch extends StatelessWidget {
  const PrivateContentSwitch({
    required this.value,
    required this.onChanged,
    super.key,
  });
  final bool value;
  final ValueChanged<bool>? onChanged;
  @override
  Widget build(BuildContext context) => SwitchListTile.adaptive(
    contentPadding: EdgeInsets.zero,
    secondary: Icon(value ? Icons.lock_outline : Icons.lock_open_outlined),
    title: const Text('Privat'),
    value: value,
    onChanged: onChanged,
    subtitle: Text(
      value
          ? 'Nur du siehst diesen Inhalt.'
          : 'Wenn du die Kategorie oder das Projekt teilst, teilst du diesen Inhalt mit.',
    ),
  );
}
