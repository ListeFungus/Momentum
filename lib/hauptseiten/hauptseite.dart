import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:momentum/features/account/presentation/people_screen.dart';
import 'package:momentum/features/account/presentation/shared_access_screen.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/value_draft_scope.dart';
import 'package:momentum/features/calendar/presentation/calendar_screen.dart';
import 'package:momentum/core/settings/options_screen.dart';
import 'package:momentum/core/backup/backup_service.dart';
import 'package:momentum/core/backup/backup_screen.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/aufgaben/presentation/aufgabe_hinzufuegen_screen.dart';
import 'package:momentum/features/aufgaben/presentation/aufgaben_screen.dart';
import 'package:momentum/features/aufgaben/presentation/completed_one_time_tasks_screen.dart';
import 'package:momentum/features/aufgaben/presentation/one_time_task_collection_analytics_screen.dart';
import 'package:momentum/features/aufgaben/presentation/task_lifecycle_screen.dart';
import 'package:momentum/features/aufgaben/presentation/task_creation_mode.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'package:momentum/features/projekte/presentation/project_create_screen.dart';
import 'package:momentum/features/projekte/presentation/projects_screen.dart';

enum _TaskLibraryAction { completed, analytics, pausedAndTrash }

class Hauptseite extends StatefulWidget {
  const Hauptseite({
    required this.aufgabenRepository,
    required this.projectRepository,
    required this.backupService,
    required this.onRestore,
    this.accountScreen,
    this.accountUid,
    super.key,
  });

  final AufgabenRepository aufgabenRepository;
  final ProjectRepository projectRepository;
  final BackupService backupService;
  final Future<void> Function(PreparedBackup) onRestore;
  final WidgetBuilder? accountScreen;
  final String? accountUid;
  bool get accountActive => accountUid != null;

  @override
  State<Hauptseite> createState() => _HauptseiteState();
}

class _HauptseiteState extends State<Hauptseite> {
  final _drafts = ValueDraftStore();
  @override
  void dispose() {
    _drafts.dispose();
    super.dispose();
  }

  int _selectedIndex = 0;
  final Set<int> _visitedPages = {0};
  bool _backupOpen = false;
  int _taskViewSession = 0;

  void _selectPage(int index) async {
    if (!await _drafts.confirm(context) || !mounted) return;
    setState(() {
      if (index != _selectedIndex) _taskViewSession++;
      _selectedIndex = index;
      _visitedPages.add(index);
    });
  }

  Future<void> _openBackup() async {
    if (!await _drafts.confirm(context) || !mounted) return;
    Navigator.pop(context);
    setState(() => _backupOpen = true);
    // Dispose the task views (including pending undo controls) while replacing
    // the data. They are recreated against the restored snapshot afterwards.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (_) => BackupScreen(
              service: widget.backupService,
              onRestore: widget.onRestore,
              canReplace: !widget.accountActive,
            ),
      ),
    );
    if (mounted) setState(() => _backupOpen = false);
  }

  void _openTaskCreateScreen() async {
    if (!await _drafts.confirm(context) || !mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (context) => AufgabeHinzufuegenScreen(
              aufgabenRepository: widget.aufgabenRepository,
              projectRepository: widget.projectRepository,
              creationMode: TaskCreationMode.advanced,
            ),
      ),
    );
  }

  void _openProjectCreateScreen() async {
    if (!await _drafts.confirm(context) || !mounted) return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder:
            (context) =>
                ProjectCreateScreen(repository: widget.projectRepository),
      ),
    );
  }

  Future<void> _openTaskLibrary(_TaskLibraryAction action) async {
    if (!await _drafts.confirm(context) || !mounted) return;
    final page = switch (action) {
      _TaskLibraryAction.completed => CompletedOneTimeTasksScreen(
        repository: widget.aufgabenRepository,
        projectRepository: widget.projectRepository,
      ),
      _TaskLibraryAction.analytics => OneTimeTaskCollectionAnalyticsScreen(
        repository: widget.aufgabenRepository,
      ),
      _TaskLibraryAction.pausedAndTrash => TaskLifecycleScreen(
        repository: widget.aufgabenRepository,
        projectRepository: widget.projectRepository,
      ),
    };
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  @override
  Widget build(BuildContext context) {
    final isProjectPage = _selectedIndex == 2;
    final compactTaskCreate =
        _selectedIndex == 0 &&
        (MediaQuery.sizeOf(context).width < 400 ||
            MediaQuery.textScalerOf(context).scale(1) > 1.25);
    final pages = [
      AufgabenScreen(
        displaySession: _taskViewSession,
        aufgabenRepository: widget.aufgabenRepository,
        projectRepository: widget.projectRepository,
      ),
      if (_visitedPages.contains(1))
        CalendarScreen(
          tasks: widget.aufgabenRepository,
          projects: widget.projectRepository,
          embedded: true,
        )
      else
        const SizedBox.shrink(),
      if (_visitedPages.contains(2))
        ProjectsScreen(
          repository: widget.projectRepository,
          aufgabenRepository: widget.aufgabenRepository,
        )
      else
        const SizedBox.shrink(),
    ];

    return ValueDraftScope(
      store: _drafts,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) async {
          if (didPop) return;
          if (await _drafts.confirm(context) && context.mounted) {
            final navigator = Navigator.of(context);
            if (navigator.canPop()) {
              navigator.pop(result);
            } else {
              SystemNavigator.pop();
            }
          }
        },
        child: Scaffold(
          appBar: AppBar(
            title: Text(switch (_selectedIndex) {
              0
                  when MediaQuery.sizeOf(context).width < 400 ||
                      MediaQuery.textScalerOf(context).scale(1) > 1.25 =>
                'Aufgaben',
              0 => 'Aufgaben und Habits',
              1 => 'Kalender',
              _ => 'Projekte',
            }),
            actions: [
              if (compactTaskCreate)
                IconButton(
                  tooltip: 'Aufgabe oder Habit hinzufügen',
                  onPressed: _openTaskCreateScreen,
                  icon: const Icon(Icons.add),
                ),
              if (_selectedIndex == 0)
                PopupMenuButton<_TaskLibraryAction>(
                  tooltip: 'Weitere Aufgabenbereiche',
                  icon: const Icon(Icons.more_vert),
                  onSelected: _openTaskLibrary,
                  itemBuilder:
                      (_) => const [
                        PopupMenuItem(
                          value: _TaskLibraryAction.completed,
                          child: Text('Abgeschlossene Aufgaben'),
                        ),
                        PopupMenuItem(
                          value: _TaskLibraryAction.analytics,
                          child: Text('Auswertung einmaliger Aufgaben'),
                        ),
                        PopupMenuItem(
                          value: _TaskLibraryAction.pausedAndTrash,
                          child: Text('Pausierte & Papierkorb'),
                        ),
                      ],
                ),
            ],
          ),
          drawer: Drawer(
            child: SafeArea(
              child: ListView(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Momentum',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (widget.accountActive)
                    for (final view in PeopleView.values)
                      ListTile(
                        leading: Icon(view.icon),
                        title: Text(view.label),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          if (!await _drafts.confirm(context) ||
                              !context.mounted) {
                            return;
                          }
                          Navigator.pop(context);
                          await Navigator.of(context).push(
                            MaterialPageRoute<void>(
                              builder:
                                  (_) => PeopleScreen(
                                    view: view,
                                    accountUid: widget.accountUid!,
                                  ),
                            ),
                          );
                        },
                      ),
                  if (widget.accountActive)
                    ListTile(
                      leading: const Icon(Icons.group_work_outlined),
                      title: const Text('Gemeinsame Inhalte'),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        if (!await _drafts.confirm(context) ||
                            !context.mounted) {
                          return;
                        }
                        Navigator.pop(context);
                        await Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const SharedAccessScreen(),
                          ),
                        );
                      },
                    ),
                  if (widget.accountScreen case final accountScreen?)
                    ListTile(
                      leading: const Icon(Icons.account_circle_outlined),
                      title: const Text('Konto & Synchronisierung'),
                      subtitle: Text(
                        widget.accountActive
                            ? 'Kontobestand'
                            : 'Lokaler Bestand',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () async {
                        if (!await _drafts.confirm(context) ||
                            !context.mounted) {
                          return;
                        }
                        Navigator.pop(context);
                        await Navigator.of(
                          context,
                        ).push(MaterialPageRoute<void>(builder: accountScreen));
                      },
                    ),
                  const Divider(),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(24, 16, 24, 8),
                    child: Text(
                      'Einstellungen & Daten',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.settings_outlined),
                    title: const Text('Optionen'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      if (!await _drafts.confirm(context) || !context.mounted) {
                        return;
                      }
                      Navigator.pop(context);
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const OptionsScreen(),
                        ),
                      );
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.save_outlined),
                    title: const Text('Import & Export'),
                    subtitle: const Text('Datensicherung'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: _openBackup,
                  ),
                ],
              ),
            ),
          ),
          body: SafeArea(
            child:
                _backupOpen
                    ? const SizedBox.shrink()
                    : IndexedStack(index: _selectedIndex, children: pages),
          ),
          floatingActionButton:
              _selectedIndex == 1 ||
                      compactTaskCreate ||
                      MediaQuery.viewInsetsOf(context).bottom > 0
                  ? null
                  : FloatingActionButton.extended(
                    heroTag: 'main-create-$_selectedIndex',
                    tooltip:
                        isProjectPage
                            ? 'Projekt hinzufügen'
                            : 'Aufgabe oder Habit hinzufügen',
                    onPressed:
                        isProjectPage
                            ? _openProjectCreateScreen
                            : _openTaskCreateScreen,
                    icon: Icon(
                      isProjectPage
                          ? Icons.create_new_folder_outlined
                          : Icons.add,
                    ),
                    label: Text(isProjectPage ? 'Projekt' : 'Erstellen'),
                  ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _selectedIndex,
            onDestinationSelected: _selectPage,
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.check_circle_outline),
                selectedIcon: Icon(Icons.check_circle),
                label: 'Aufgaben',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month),
                label: 'Kalender',
              ),
              NavigationDestination(
                icon: Icon(Icons.folder_outlined),
                selectedIcon: Icon(Icons.folder),
                label: 'Projekte',
              ),
            ],
          ),
        ),
      ),
    );
  }
}
