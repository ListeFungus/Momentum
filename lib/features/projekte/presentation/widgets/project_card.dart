import 'package:flutter/material.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/theme/hex_color.dart';

class ProjectCard extends StatelessWidget {
  const ProjectCard({
    required this.project,
    required this.onOpen,
    this.onEdit,
    this.onDelete,
    this.avatar,
    this.onArchive,
    this.categoryName,
    this.closed = false,
    this.aborted = false,
    this.archiveLabel = 'Projekt archivieren',
    super.key,
  });

  final Project project;
  final bool closed;
  final bool aborted;
  final String? categoryName;
  final VoidCallback onOpen;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final Widget? avatar;
  final VoidCallback? onArchive;
  final String archiveLabel;

  @override
  Widget build(BuildContext context) {
    final type = project.isCategory ? 'Kategorie' : 'Projekt';
    final hasDescription = project.description.trim().isNotEmpty;
    final projectColor = colorFromHex(project.colorHex);
    final luminance = projectColor.computeLuminance();
    final blackContrast = (luminance + 0.05) / 0.05;
    final whiteContrast = 1.05 / (luminance + 0.05);
    final foregroundColor =
        blackContrast >= whiteContrast ? Colors.black : Colors.white;

    return Semantics(
      button: true,
      label: '$type ${project.name} öffnen',
      child: Material(
        color: projectColor,
        elevation: 3,
        shadowColor: projectColor.withValues(alpha: 0.24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: projectColor.withValues(alpha: 0.8)),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        project.name,
                        style: Theme.of(
                          context,
                        ).textTheme.titleMedium?.copyWith(
                          color: foregroundColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    if (project.isPrivate)
                      Icon(
                        Icons.lock_outline,
                        color: foregroundColor,
                        semanticLabel: 'Privat',
                      )
                    else if (avatar != null)
                      avatar!,
                    if (onEdit != null || onDelete != null || onArchive != null)
                      PopupMenuButton<_ProjectAction>(
                        tooltip:
                            project.isCategory
                                ? 'Kategorieoptionen'
                                : 'Projektoptionen',
                        onSelected: (action) {
                          switch (action) {
                            case _ProjectAction.edit:
                              onEdit?.call();
                            case _ProjectAction.delete:
                              onDelete?.call();
                            case _ProjectAction.archive:
                              onArchive?.call();
                          }
                        },
                        itemBuilder:
                            (context) => [
                              if (onArchive != null)
                                PopupMenuItem(
                                  value: _ProjectAction.archive,
                                  child: Row(
                                    children: [
                                      const Icon(Icons.archive_outlined),
                                      const SizedBox(width: 12),
                                      Text(archiveLabel),
                                    ],
                                  ),
                                ),
                              if (onEdit != null)
                                PopupMenuItem(
                                  value: _ProjectAction.edit,
                                  child: Row(
                                    children: [
                                      Icon(Icons.edit_outlined),
                                      SizedBox(width: 12),
                                      Text('$type bearbeiten'),
                                    ],
                                  ),
                                ),
                              if (onDelete != null)
                                PopupMenuItem(
                                  value: _ProjectAction.delete,
                                  child: Row(
                                    children: [
                                      Icon(Icons.delete_outline),
                                      SizedBox(width: 12),
                                      Text('In Papierkorb'),
                                    ],
                                  ),
                                ),
                            ],
                        icon: Icon(Icons.more_vert, color: foregroundColor),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                      ),
                  ],
                ),
                if (categoryName != null)
                  Text(
                    categoryName!,
                    style: Theme.of(
                      context,
                    ).textTheme.labelMedium?.copyWith(color: foregroundColor),
                  ),
                if (hasDescription) ...[
                  const SizedBox(height: 8),
                  Text(
                    project.description,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: foregroundColor,
                      height: 1.45,
                    ),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Icon(
                      aborted
                          ? Icons.stop_circle_outlined
                          : closed
                          ? Icons.check_circle_outline
                          : project.isCategory
                          ? Icons.folder_open
                          : Icons.flag_outlined,
                      color: foregroundColor,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      aborted
                          ? 'Abgebrochen'
                          : closed
                          ? 'Abgeschlossen'
                          : '$type öffnen',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: foregroundColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _ProjectAction { edit, archive, delete }
