import 'package:flutter/material.dart';
import 'package:momentum/features/account/presentation/shared_access_screen.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'package:momentum/features/projekte/data/project_lifecycle_service.dart';
import 'package:momentum/features/projekte/presentation/project_edit_screen.dart';
import 'package:momentum/features/projekte/presentation/project_detail_screen.dart';
import 'project_activity_screen.dart';
import 'package:momentum/features/projekte/presentation/widgets/project_card.dart';

class ProjectsScreen extends StatelessWidget {
  const ProjectsScreen({
    required this.repository,
    required this.aufgabenRepository,
    super.key,
  });

  final ProjectRepository repository;
  final AufgabenRepository aufgabenRepository;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Aktiv'),
              Tab(text: 'Archiv'),
              Tab(text: 'Papierkorb'),
            ],
          ),
          Expanded(
            child: StreamBuilder<Map<String, bool>>(
              stream: repository.goals.watchEndedProjects(),
              builder:
                  (_, closed) => TabBarView(
                    children: [
                      _ProjectList(
                        repository: repository,
                        aufgabenRepository: aufgabenRepository,
                        closed: closed.data ?? const {},
                      ),
                      _ProjectList(
                        repository: repository,
                        aufgabenRepository: aufgabenRepository,
                        closed: closed.data ?? const {},
                        archived: true,
                      ),
                      _ProjectTrash(repository: repository),
                    ],
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProjectList extends StatelessWidget {
  const _ProjectList({
    required this.closed,
    required this.repository,
    required this.aufgabenRepository,
    this.archived = false,
  });

  final ProjectRepository repository;
  final AufgabenRepository aufgabenRepository;
  final bool archived;
  final Map<String, bool> closed;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Project>>(
      stream:
          archived
              ? repository.watchArchivedProjects()
              : repository.watchProjects(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const Center(
            child: Text(
              'Kategorien und Projekte konnten nicht geladen werden.',
            ),
          );
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final projects = snapshot.data!;
        return SharedDayBuilder(
          date: DateTime.now(),
          builder: (context, day) {
            final received =
                day.projects
                    .where((g) => (g['archived'] == true) == archived)
                    .toList();
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (day.notice != null) day.notice!,
                if (!archived && (projects.isNotEmpty || received.isNotEmpty))
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed:
                          () => Navigator.push(
                            context,
                            MaterialPageRoute<void>(
                              builder:
                                  (_) => ProjectActivityScreen(
                                    repo: repository,
                                    title: 'Alle Projekte',
                                    scope: day.scope,
                                  ),
                            ),
                          ),
                      icon: const Icon(Icons.bar_chart_outlined),
                      label: const Text('Gesamtstatistik'),
                    ),
                  ),
                if (projects.length > 1)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                    child: Text(
                      'Zum Sortieren eine Karte gedrückt halten und verschieben.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                if (projects.isEmpty && received.isEmpty)
                  Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          archived
                              ? 'Noch keine archivierten Kategorien oder Projekte.'
                              : 'Lege mit „Erstellen“ deine erste Kategorie oder dein erstes Projekt an.',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  )
                else
                  Expanded(
                    child: ReorderableListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 120),
                      buildDefaultDragHandles: false,
                      itemCount: projects.length + received.length,
                      onReorder: (oldIndex, newIndex) {
                        if (oldIndex >= projects.length) return;
                        newIndex = newIndex.clamp(0, projects.length);
                        if (newIndex > oldIndex) {
                          newIndex--;
                        }

                        final reorderedProjects = [...projects];
                        final project = reorderedProjects.removeAt(oldIndex);
                        reorderedProjects.insert(newIndex, project);

                        repository.reorderProjects(
                          reorderedProjects
                              .map((project) => project.id)
                              .toList(),
                        );
                      },
                      itemBuilder: (context, index) {
                        if (index >= projects.length) {
                          final grant = received[index - projects.length];
                          return Padding(
                            key: ValueKey(
                              'shared:${grant['grantId']}:${grant['objectId']}',
                            ),
                            padding: const EdgeInsets.only(bottom: 14),
                            child: day.projectCard(context, grant, repository),
                          );
                        }
                        final project = projects[index];

                        return Padding(
                          key: ValueKey(project.id),
                          padding: const EdgeInsets.only(bottom: 14),
                          child: ReorderableDelayedDragStartListener(
                            index: index,
                            child: ProjectCard(
                              project: project,
                              categoryName:
                                  projects
                                      .where((p) => p.id == project.categoryId)
                                      .firstOrNull
                                      ?.name,
                              closed: closed.containsKey(project.id),
                              aborted: closed[project.id] == true,
                              avatar: day.avatar(
                                day.recipients('project:${project.id}'),
                              ),
                              onOpen: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder:
                                        (context) => ProjectDetailScreen(
                                          projectId: project.id,
                                          repository: repository,
                                          aufgabenRepository:
                                              aufgabenRepository,
                                        ),
                                  ),
                                );
                              },
                              onEdit: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder:
                                        (context) => ProjectEditScreen(
                                          project: project,
                                          repository: repository,
                                        ),
                                  ),
                                );
                              },
                              onDelete: () {
                                _confirmDeleteProject(
                                  context: context,
                                  project: project,
                                  repository: repository,
                                );
                              },
                              onArchive: () async {
                                if (archived) {
                                  await repository.unarchiveProject(project.id);
                                } else {
                                  await repository.archiveProject(project.id);
                                }
                              },
                              archiveLabel:
                                  archived
                                      ? 'Aus Archiv holen'
                                      : project.isCategory
                                      ? 'Kategorie archivieren'
                                      : 'Projekt archivieren',
                            ),
                          ),
                        );
                      },
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _ProjectTrash extends StatelessWidget {
  const _ProjectTrash({required this.repository});
  final ProjectRepository repository;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Project>>(
      stream: repository.watchTrashedProjects(),
      builder: (context, snapshot) {
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final projects = snapshot.data!;
        if (projects.isEmpty) {
          return const Center(child: Text('Der Projekt-Papierkorb ist leer.'));
        }
        return ListView.separated(
          padding: const EdgeInsets.all(24),
          itemCount: projects.length,
          separatorBuilder: (_, _) => const Divider(),
          itemBuilder: (context, index) {
            final project = projects[index];
            return ListTile(
              title: Text(project.name),
              subtitle: Text(
                project.purgeAt == null
                    ? 'Im Papierkorb'
                    : 'Wiederherstellbar bis ${project.purgeAt}',
              ),
              trailing: PopupMenuButton<String>(
                onSelected: (action) async {
                  if (action == 'restore') {
                    final preview = await repository.previewProjectRestore(
                      project.id,
                    );
                    if (!context.mounted) return;
                    var withContents = false;
                    if (preview.restorableTaskIds.isNotEmpty ||
                        preview.restorableBundleIds.isNotEmpty) {
                      final choice = await showDialog<bool>(
                        context: context,
                        builder:
                            (dialogContext) => AlertDialog(
                              title: Text(
                                project.isCategory
                                    ? 'Kategorie wiederherstellen'
                                    : 'Projekt wiederherstellen',
                              ),
                              content: Text(
                                '${preview.restorableTaskIds.length} '
                                'Aufgaben/Habits und '
                                '${preview.restorableBundleIds.length} Bündel '
                                'gehören zu diesem Löschvorgang. '
                                '${preview.skippedCount} Inhalte werden '
                                'ausgelassen.',
                              ),
                              actions: [
                                TextButton(
                                  onPressed:
                                      () => Navigator.of(
                                        dialogContext,
                                      ).pop(false),
                                  child: Text(
                                    project.isCategory
                                        ? 'Nur Kategorie'
                                        : 'Nur Projekt',
                                  ),
                                ),
                                FilledButton(
                                  onPressed:
                                      () =>
                                          Navigator.of(dialogContext).pop(true),
                                  child: Text(
                                    project.isCategory
                                        ? 'Kategorie und Inhalte'
                                        : 'Projekt und Inhalte',
                                  ),
                                ),
                              ],
                            ),
                      );
                      if (choice == null) return;
                      withContents = choice;
                    }
                    await repository.restoreProject(
                      preview,
                      includeContents: withContents,
                    );
                  } else {
                    final confirmed = await showDialog<bool>(
                      context: context,
                      builder:
                          (dialogContext) => AlertDialog(
                            title: const Text('Endgültig löschen?'),
                            content: const Text(
                              'Der Name, die Beschreibung und die Farbe '
                              'werden dauerhaft entfernt.',
                            ),
                            actions: [
                              TextButton(
                                onPressed:
                                    () =>
                                        Navigator.of(dialogContext).pop(false),
                                child: const Text('Abbrechen'),
                              ),
                              FilledButton(
                                onPressed:
                                    () => Navigator.of(dialogContext).pop(true),
                                child: const Text('Endgültig löschen'),
                              ),
                            ],
                          ),
                    );
                    if (confirmed != true) return;
                    await repository.purgeProject(project.id);
                  }
                },
                itemBuilder:
                    (_) => const [
                      PopupMenuItem(
                        value: 'restore',
                        child: Text('Wiederherstellen'),
                      ),
                      PopupMenuItem(
                        value: 'purge',
                        child: Text('Endgültig löschen'),
                      ),
                    ],
              ),
            );
          },
        );
      },
    );
  }
}

Future<void> _confirmDeleteProject({
  required BuildContext context,
  required Project project,
  required ProjectRepository repository,
}) async {
  final preview = await repository.previewProjectDeletion(project.id);
  if (!context.mounted) return;
  final choice = await showDialog<_ProjectDeleteChoice>(
    context: context,
    builder: (context) {
      return AlertDialog(
        title: Text('„${project.name}“ löschen?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              project.isCategory
                  ? 'Projekte bleiben mit ihren Inhalten erhalten. Was soll mit den direkt zugeordneten Inhalten passieren?'
                  : 'Was soll mit den zugeordneten Inhalten passieren?',
            ),
            const SizedBox(height: 8),
            Text(
              '${preview.tasks.length} Aufgaben/Habits und '
              '${preview.bundles.length} Bündel sind aktuell zugeordnet. '
              'Wiederherstellbar bis ${preview.purgeAt}.',
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed:
                  () => Navigator.of(
                    context,
                  ).pop(_ProjectDeleteChoice.projectOnly),
              icon: const Icon(Icons.folder_delete_outlined),
              label: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        project.isCategory
                            ? 'Nur Kategorie löschen'
                            : 'Nur Projekt löschen',
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Aufgaben, Habits und Bündel bleiben erhalten und sind '
                        'danach ohne Zuordnung.',
                        style: TextStyle(fontWeight: FontWeight.normal),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed:
                  () => Navigator.of(
                    context,
                  ).pop(_ProjectDeleteChoice.projectAndTasks),
              icon: const Icon(Icons.delete_forever_outlined),
              style: OutlinedButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.error,
              ),
              label: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        project.isCategory
                            ? 'Kategorie und direkte Inhalte löschen'
                            : 'Projekt und Inhalte löschen',
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Alle aktuell zugeordneten Aufgaben, Habits und Bündel '
                        'kommen ebenfalls in den Papierkorb.',
                        style: TextStyle(fontWeight: FontWeight.normal),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Abbrechen'),
          ),
        ],
      );
    },
  );

  if (choice != null && context.mounted) {
    await repository.confirmProjectDeletion(
      preview,
      choice == _ProjectDeleteChoice.projectOnly
          ? ProjectDeletionChoice.projectOnly
          : ProjectDeletionChoice.projectAndContents,
    );
  }
}

enum _ProjectDeleteChoice { projectOnly, projectAndTasks }
