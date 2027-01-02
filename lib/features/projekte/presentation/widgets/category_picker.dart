import 'package:flutter/material.dart';
import 'package:momentum/core/database/app_database.dart';
import '../../data/project_repository.dart';

class CategoryPicker extends StatelessWidget {
  const CategoryPicker({
    required this.repository,
    required this.value,
    required this.isPrivate,
    required this.onChanged,
    required this.onPrivate,
    required this.enabled,
    super.key,
  });
  final ProjectRepository repository;
  final String? value;
  final bool isPrivate, enabled;
  final ValueChanged<String?> onChanged;
  final ValueChanged<bool> onPrivate;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      StreamBuilder<List<Project>>(
        stream: repository.watchProjectChoices(),
        builder: (context, snapshot) {
          final categories = (snapshot.data ?? const <Project>[]).where(
            (p) => p.isCategory && (p.archivedAt == null || p.id == value),
          );
          if (categories.isEmpty && value == null) {
            return const SizedBox.shrink();
          }
          return DropdownButtonFormField<String>(
            isExpanded: true,
            value: value ?? '',
            decoration: const InputDecoration(
              labelText: 'Kategorie',
              prefixIcon: Icon(Icons.folder_outlined),
              border: OutlineInputBorder(),
            ),
            items: [
              const DropdownMenuItem(value: '', child: Text('Ohne Kategorie')),
              if (value != null && !categories.any((p) => p.id == value))
                DropdownMenuItem(
                  value: value,
                  enabled: false,
                  child: const Text('Aktuelle Kategorie'),
                ),
              for (final p in categories)
                DropdownMenuItem(
                  value: p.id,
                  child: Text(p.name, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: enabled ? (id) => onChanged(id == '' ? null : id) : null,
          );
        },
      ),
      SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        secondary: Icon(
          isPrivate ? Icons.lock_outline : Icons.lock_open_outlined,
        ),
        title: const Text('Privates Projekt'),
        subtitle: Text(
          isPrivate
              ? 'Nur du siehst das Projekt und alle Inhalte. Bestehende Freigaben ruhen nach der Synchronisierung.'
              : value == null
              ? 'Bestehende Einzelfreigaben gelten.'
              : 'Wer Zugriff auf die Kategorie hat, sieht auch dieses Projekt und seine Inhalte ohne Schloss.',
        ),
        value: isPrivate,
        onChanged: enabled ? onPrivate : null,
      ),
    ],
  );
}
