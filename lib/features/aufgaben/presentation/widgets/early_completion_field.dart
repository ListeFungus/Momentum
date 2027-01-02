import 'package:flutter/material.dart';

class EarlyCompletionField extends StatelessWidget {
  const EarlyCompletionField({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: const Text('Vorarbeiten erlauben'),
    subtitle: const Text(
      'Unter „Priorität“ kannst du den nächsten festen Termin schon heute erledigen.',
    ),
    value: value,
    onChanged: onChanged,
  );
}
