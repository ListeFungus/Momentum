import 'package:flutter/material.dart';
import 'package:momentum/core/database/app_database.dart';

class ProjectDropdownField extends StatelessWidget {
  const ProjectDropdownField({
    required this.projects,
    required this.selectedProjectId,
    required this.onChanged,
    required this.enabled,
    super.key,
  });

  final List<Project> projects;
  final String selectedProjectId;
  final ValueChanged<String?> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      isExpanded: true,
      value: selectedProjectId,
      decoration: const InputDecoration(
        labelText: 'Kategorie oder Projekt',
        border: OutlineInputBorder(),
      ),
      items: [
        const DropdownMenuItem(value: '', child: Text('Ohne Zuordnung')),
        if (selectedProjectId.isNotEmpty &&
            !projects.any((project) => project.id == selectedProjectId))
          DropdownMenuItem(
            value: selectedProjectId,
            enabled: false,
            child: const Text('Aktuelle Zuordnung'),
          ),
        ...projects
            .where(
              (project) =>
                  project.archivedAt == null || project.id == selectedProjectId,
            )
            .map((project) {
              final archived = project.archivedAt != null;
              final isCurrent = project.id == selectedProjectId;
              final parent =
                  projects.where((p) => p.id == project.categoryId).firstOrNull;
              return DropdownMenuItem(
                value: project.id,
                enabled: !archived || isCurrent,
                child: Row(
                  children: [
                    Icon(
                      project.isPrivate
                          ? Icons.lock_outline
                          : project.isCategory
                          ? Icons.folder_outlined
                          : Icons.flag_outlined,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${parent == null ? '' : '${parent.name} › '}${project.name}${archived ? ' (archiviert)' : ''}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            }),
      ],
      onChanged: enabled ? onChanged : null,
    );
  }
}
