import 'package:flutter/material.dart';
import 'package:drift/drift.dart' hide Column, Table;
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/features/account/presentation/shared_access_screen.dart';
import 'package:momentum/features/aufgaben/data/task_work.dart';
import 'package:momentum/features/projekte/data/project_goal_repository.dart';
import 'package:momentum/features/projekte/data/project_goals.dart';
import 'package:momentum/features/projekte/data/project_timeline.dart';
import 'package:uuid/uuid.dart';
import '../data/time_off.dart';

Future<void> restoreTimeOffDay(
  BuildContext context,
  AppDatabase db,
  TimeOffIndex index,
  String taskId,
  DateTime day,
) async {
  final periods = index.periods.where((p) => p.covers(taskId, day)).toList();
  if (periods.isEmpty) return;
  if (periods.length > 1 || periods.first.shared.contains(taskId)) {
    final end = periods
        .map((p) => p.through)
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final reason =
        periods.length > 1
            ? 'Mehrere Auszeiten gelten'
            : 'Gemeinsam ausgesetzt';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$reason bis ${MaterialLocalizations.of(context).formatMediumDate(end)}. Bitte prüfe die Auszeiten.',
        ),
      ),
    );
    return;
  }
  final p = periods.single;
  try {
    await db.transaction(() async {
      final current =
          (await TimeOffIndex.load(
            db,
          )).periods.where((it) => it.id == p.id).firstOrNull;
      if (current == null || current.shared.contains(taskId)) {
        throw StateError('Auszeit wurde geändert.');
      }
      await current
          .copy(keep: {...current.keep, '$taskId/${offKey(day)}'})
          .write(db);
    });
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Die Auszeit wurde geändert. Bitte versuche es erneut.',
          ),
        ),
      );
    }
  }
}

Future<void> showTimeOff(
  BuildContext context,
  AppDatabase db, {
  String? projectId,
  DateTime? day,
}) async {
  final date = offDay(day ?? DateTime.now());
  await Navigator.push<void>(
    context,
    MaterialPageRoute(
      builder:
          (_) => SharedDayBuilder(
            date: offDay(DateTime.now()),
            builder:
                (context, shared) => _TimeOffPage(
                  db: db,
                  day: date,
                  project: projectId,
                  shared: shared,
                ),
          ),
    ),
  );
}

class _TimeOffPage extends StatefulWidget {
  const _TimeOffPage({
    required this.db,
    required this.day,
    required this.project,
    required this.shared,
  });
  final AppDatabase db;
  final DateTime day;
  final String? project;
  final SharedDay shared;
  @override
  State<_TimeOffPage> createState() => _TimeOffState();
}

class _TimeOffState extends State<_TimeOffPage> {
  late final db = widget.db;
  late final goals = ProjectGoalRepository(db);
  late final now = offDay(DateTime.now());
  late DateTime from = widget.day, through = widget.day;
  String id = const Uuid().v4();
  String? template;
  bool ready = false, busy = false;
  String? error;
  Map<String, Project> projects = {};
  Map<String, Aufgabe> tasks = {};
  Map<String, TimeOffSelection> templates = {};
  TimeOffSelection selection = TimeOffSelection();
  List<TimeOffPeriod> periods = [];
  final pauses = <String>{}, joint = <String>{};
  Map<String, List<ProjectEndPreview>> previews = {};
  Set<String> get selected => {
    for (final t in tasks.values)
      if (isRoutine(t) && selection.has(t, projects)) t.id,
    for (final id in selection.include)
      if (id.startsWith('shared:')) id,
  };
  Map<String, Aufgabe> get received => {
    for (final i in widget.shared.items)
      if (i['kind'] != 'bundle' && isRoutine(widget.shared.projectTask(i).task))
        'shared:${i['owner']}:${i['taskId']}':
            widget.shared.projectTask(i).task,
  };
  List<Map<String, dynamic>> recipients(Aufgabe t) {
    final p = projects[t.projectId];
    if (t.isPrivate || p?.isPrivate == true) return [];
    return [
      ...widget.shared.recipients('task:${t.id}', p?.id),
      if (p?.categoryId != null)
        ...widget.shared.recipients('project:${p!.categoryId}'),
    ];
  }

  bool get offline =>
      db.isAccountDatabase &&
      (!widget.shared.ready ||
          widget.shared.scope == null ||
          widget.shared.notice != null);
  bool commonProject(String id) =>
      db.isAccountDatabase &&
      (offline ||
          widget.shared
              .recipients('project:$id', projects[id]?.categoryId)
              .isNotEmpty);
  String date(DateTime day) =>
      MaterialLocalizations.of(context).formatMediumDate(day);
  String range(DateTime start, DateTime end) =>
      start == end ? date(start) : '${date(start)} – ${date(end)}';
  @override
  void initState() {
    super.initState();
    load(initial: true);
  }

  Future<void> load({bool initial = false}) async {
    try {
      final ps = await db.select(db.projects).get();
      projects = {
        for (final p in ps)
          if (p.archivedAt == null &&
              p.deletedAt == null &&
              p.trashedAt == null)
            p.id: p,
      };
      tasks = {
        for (final t in await db.select(db.aufgaben).get())
          if (t.isActive && t.trashedAt == null) t.id: t,
      };
      templates = await TimeOffSelection.load(db);
      periods = (await TimeOffIndex.load(db)).periods;
      if (initial) {
        if (widget.project != null) {
          selection.groups.add(widget.project!);
        } else if (templates.isNotEmpty) {
          template = templates.keys.first;
          selection = templates[template]!.copy();
        }
      }
      await refreshPreviews();
      if (mounted) setState(() => ready = true);
    } catch (e) {
      if (mounted) {
        setState(
          () =>
              error =
                  'Auszeiten konnten nicht geladen werden. Bitte erneut öffnen.',
        );
      }
    }
  }

  int generation = 0;
  Future<void> refreshPreviews() async {
    final token = ++generation;
    final updated = <String, List<ProjectEndPreview>>{};
    for (final p in projects.values.where(
      (p) => !p.isCategory && selection.groups.contains(p.id),
    )) {
      final preview = await goals.previewPause(
        p.id,
        pauseId: id,
        from: from,
        through: through,
      );
      if (preview.isNotEmpty) updated[p.id] = preview;
    }
    if (mounted && generation == token) {
      setState(() {
        previews = updated;
        pauses.retainAll(updated.keys);
      });
    }
  }

  Future<bool> confirm(String title, String message, String action) async =>
      await showDialog<bool>(
        context: context,
        builder:
            (c) => AlertDialog(
              title: Text(title),
              content: SingleChildScrollView(child: Text(message)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(c, false),
                  child: const Text('Abbrechen'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(c, true),
                  child: Text(action),
                ),
              ],
            ),
      ) ??
      false;
  void notify(String message) {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> guard(Future<void> Function() action) async {
    if (busy) return;
    setState(() => busy = true);
    try {
      await action();
    } catch (e) {
      notify(
        e is StateError
            ? e.message
            : e is GoalProblem
            ? e.message
            : 'Speichern nicht möglich. Prüfe deine Auswahl.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<DateTimeRange?> pick(DateTime start, DateTime end) =>
      showDateRangePicker(
        context: context,
        firstDate: DateTime(
          (start.year < now.year ? start.year : now.year) - 20,
        ),
        lastDate: DateTime(
          (end.year > now.year ? end.year : now.year) + 20,
          12,
          31,
        ),
        initialDateRange: DateTimeRange(start: start, end: end),
        helpText: 'Erster und letzter Tag',
        saveText: 'Übernehmen',
      );
  Future<void> editChoice({
    bool saveTemplate = false,
    bool copy = false,
    bool fresh = false,
  }) async {
    final proposal = await Navigator.push<TimeOffSelection>(
      context,
      MaterialPageRoute(
        builder:
            (_) => _SelectionPage(
              initial: fresh ? TimeOffSelection() : selection.copy(),
              projects: projects,
              tasks: tasks,
              received: received,
              saveTemplate: saveTemplate,
            ),
      ),
    );
    if (proposal == null || !mounted) return;
    if (saveTemplate) {
      final key =
          fresh || copy || template == null ? const Uuid().v4() : template!;
      await proposal.save(db, key);
      templates[key] = proposal.copy();
      template = key;
    }
    if (!mounted) return;
    setState(() {
      selection = proposal;
      if (fresh) pauses.clear();
      joint.clear();
    });
    await refreshPreviews();
  }

  Future<void> changePeriod(
    TimeOffPeriod p, {
    bool back = false,
    bool extend = false,
  }) async {
    DateTime? end;
    if (extend) {
      end = await showDatePicker(
        context: context,
        firstDate: p.through,
        lastDate: DateTime(p.through.year + 10),
        initialDate: p.through,
      );
      if (end == null || end == p.through || !mounted) return;
    } else if (back && p.from.isBefore(now)) {
      end = DateTime(now.year, now.month, now.day - 1);
    }
    if (p.shared.isNotEmpty && offline) {
      throw StateError('Gemeinsame Termine lassen sich erst online ändern.');
    }
    final info = <String>[];
    final formatter = MaterialLocalizations.of(context).formatMediumDate;
    final keep = {...p.keep};
    if (extend && end != null) {
      final extra = await protectedDates(
        p.tasks,
        DateTime(p.through.year, p.through.month, p.through.day + 1),
        end,
      );
      keep.addAll(extra);
      if (extra.isNotEmpty) {
        info.add(
          '${extra.length} bearbeitete oder verknüpfte Termine bleiben aktiv.',
        );
      }
    }
    for (final key in p.pausedProjects) {
      final state = await goals.load(key);
      if (!state.timeline.pauses.containsKey(p.id)) continue;
      final updated = state.timeline.edit(
        pauses: {...state.timeline.pauses}..remove(p.id),
      );
      final preview =
          end == null
              ? <ProjectEndPreview>[
                for (final g in state.plan.goals)
                  if (g.kind == ProjectGoalKind.period && !g.fixedEnd)
                    (
                      title: g.title,
                      before: state.timeline.progress(g, now).end,
                      after: updated.progress(g, now).end,
                    ),
              ]
              : await goals.previewPause(
                key,
                pauseId: p.id,
                from: p.from,
                through: end,
              );
      for (final target in preview) {
        if (target.before != target.after) {
          info.add(
            '${target.title} · ${formatter(target.before)} → ${formatter(target.after)}',
          );
        }
      }
    }
    if (!mounted) return;
    if (back) {
      for (final other in periods.where(
        (o) => o.id != p.id && o.contains(now),
      )) {
        if (other.tasks.any(
          (id) => p.covers(id, now) && other.covers(id, now),
        )) {
          info.add(
            'Weitere Auszeit „${other.name}“ bis ${date(other.through)} bleibt aktiv.',
          );
        }
      }
    }
    final title =
        end == null
            ? 'Auszeit absagen?'
            : extend
            ? 'Auszeit verlängern?'
            : 'Ab heute zurück?';
    final detail =
        end == null
            ? 'Die markierten Termine werden wieder regulär gewertet.'
            : extend
            ? 'Neuer letzter Tag: ${date(end)}.'
            : 'Die Auszeit endet mit dem gestrigen Tag. Frühere Tage bleiben unverändert.';
    if (!await confirm(
      title,
      [
        detail,
        ...info,
        if (p.shared.isNotEmpty)
          'Für alle Beteiligten ändern sich ${p.shared.length} gemeinsame Routinen.',
      ].join('\n\n'),
      p.shared.isEmpty ? 'Bestätigen' : 'Für alle ändern',
    )) {
      return;
    }
    if (p.shared.isNotEmpty || p.pausedProjects.isNotEmpty) await checkAccess();
    await persist(p, end == null ? null : p.copy(end: end, keep: keep));
    await load();
  }

  Future<void> checkAccess() async {
    if (!db.isAccountDatabase) return;
    if (offline) {
      throw StateError('Bitte warte, bis die Freigaben geladen sind.');
    }
    final day = widget.shared;
    final sync = day.scope!.sync;
    final grants = await sync.readSharedContent('listGrants', {});
    if (!mounted) throw StateError('Bitte öffne die Auszeiten erneut.');
    final current = {
      for (final g in (grants['results'] as List).cast<Map>())
        if (g['incoming'] == false && g['status'] == 'accepted')
          (g['grantId'], g['version']),
    };
    final shown = {for (final g in day.outgoing) (g['grantId'], g['version'])};
    if (shown.length != current.length || !shown.containsAll(current)) {
      throw StateError(
        'Die Freigaben haben sich geändert. Bitte öffne die Auszeiten erneut.',
      );
    }
  }

  Future<void> persist(TimeOffPeriod? before, TimeOffPeriod? after) =>
      db.transaction(() async {
        final old =
            (await TimeOffIndex.load(
              db,
            )).periods.where((p) => p.id == (before ?? after)!.id).firstOrNull;
        if (old?.toJson().toString() != before?.toJson().toString()) {
          throw StateError(
            'Die Auszeit wurde geändert. Bitte öffne sie erneut.',
          );
        }
        if (after != null) {
          for (final project in after.pausedProjects) {
            if (commonProject(project)) {
              throw StateError(
                'Die gemeinsame Projektlaufzeit bleibt unverändert.',
              );
            }
            await goals.setPause(
              project,
              pauseId: after.id,
              from: after.from,
              through: after.through,
            );
          }
          await after.write(db);
        } else if (before != null) {
          for (final project in before.pausedProjects) {
            await goals.removePause(project, pauseId: before.id);
          }
          await before.remove(db);
        }
      });
  Future<Set<String>> protectedDates(
    Set<String> ids,
    DateTime from,
    DateTime through,
  ) async {
    final keep = <String>{};
    final work = TaskWorkService(db);
    final entries =
        await (db.select(db.taskEntries)
          ..where((e) => e.scheduledDate.isBetweenValues(from, through))).get();
    for (final e in entries.where((e) => ids.contains(e.taskId))) {
      if (await work.isProtected(e.id) ||
          await work.hasProgress(e.id) ||
          await work.hasLinks(e.id) ||
          (!e.scheduledDate.isBefore(now) &&
              (e.status != 'pending' ||
                  e.respondedAt != null ||
                  e.note.trim().isNotEmpty))) {
        keep.add('${e.taskId}/${offKey(e.scheduledDate)}');
      }
    }
    return keep;
  }

  Future<void> schedule() async {
    final ids = selected;
    final all = joint.intersection(ids);
    if (ids.isEmpty && pauses.isEmpty) {
      throw StateError(
        'Wähle mindestens eine Routine oder eine Projektlaufzeit.',
      );
    }
    if (all.isNotEmpty &&
        (offline ||
            from.isBefore(now) ||
            all.any(
              (k) => tasks[k] == null || recipients(tasks[k]!).isEmpty,
            ))) {
      throw StateError(
        'Für alle ist nur bei aktuellen Freigaben ab heute möglich.',
      );
    }
    final keep = await protectedDates(ids, from, through);
    if (!mounted) return;
    final lines = [
      '${range(from, through)} · ${ids.length} Routinen',
      if (keep.isNotEmpty)
        '${keep.length} bereits bearbeitete oder geschützte Termine bleiben aktiv.',
      if (from.isBefore(now))
        'Die persönliche Auswertung vergangener Tage wird angepasst. Gespeicherte Antworten bleiben erhalten.',
      for (final k in all)
        '${tasks[k]!.name} · für dich und ${recipients(tasks[k]!).map((r) => r['person'] ?? 'Mitglied').toSet().join(', ')}',
      for (final k in pauses)
        for (final p in previews[k] ?? <ProjectEndPreview>[])
          '${p.title}: ${date(p.before)} → ${date(p.after)}',
    ];
    if ((lines.length > 1 || all.isNotEmpty) &&
        !await confirm(
          'Auszeit einplanen?',
          lines.join('\n\n'),
          all.isEmpty ? 'Einplanen' : 'Für alle aussetzen',
        )) {
      return;
    }
    if (!mounted) return;
    if (all.isNotEmpty || pauses.isNotEmpty) await checkAccess();
    if (!mounted) return;
    final period = TimeOffPeriod(
      id: id,
      templateId: template,
      name: selection.name,
      from: from,
      through: through,
      tasks: ids,
      shared: all,
      sharedGroups: {
        for (final p in projects.values)
          if (commonProject(p.id)) p.id,
      },
      personal: {
        for (final task in tasks.values)
          if (ids.contains(task.id) && (offline || recipients(task).isNotEmpty))
            task.id,
      },
      pausedProjects: pauses,
      keep: keep,
      rules: selection.copy(),
    );
    await persist(null, period);
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          '${period.name} · ${range(from, through)} · ${ids.length} ohne Wertung',
        ),
        action: SnackBarAction(
          label: 'Rückgängig',
          onPressed: () async {
            try {
              await persist(period, null);
            } catch (_) {
              if (messenger.mounted) {
                messenger.showSnackBar(
                  const SnackBar(
                    content: Text('Die Auszeit wurde inzwischen geändert.'),
                  ),
                );
              }
            }
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ids = selected;
    final active = periods.where((p) => !p.through.isBefore(now));
    final deadlines = tasks.values.where(
      (t) =>
          t.dueDate != null &&
          !t.dueDate!.isBefore(from) &&
          !t.dueDate!.isAfter(through),
    );
    final shared = tasks.values.where(
      (t) => ids.contains(t.id) && recipients(t).isNotEmpty,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Auszeiten')),
      body:
          !ready
              ? Center(
                child:
                    error == null
                        ? const CircularProgressIndicator()
                        : Text(error!),
              )
              : SafeArea(
                child: AbsorbPointer(
                  absorbing: busy,
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
                    children: [
                      if (busy) const LinearProgressIndicator(),
                      if (active.isNotEmpty) ...[
                        Text(
                          'Aktiv und geplant',
                          style: theme.textTheme.titleMedium,
                        ),
                        for (final p in active)
                          Card(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ListTile(
                                  leading: const Icon(
                                    Icons.pause_circle_outline,
                                  ),
                                  title: Text(p.name),
                                  subtitle: Text(
                                    '${range(p.from, p.through)} · ${p.tasks.length} Routinen',
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  child: Wrap(
                                    children: [
                                      TextButton(
                                        onPressed:
                                            () => guard(
                                              () =>
                                                  changePeriod(p, extend: true),
                                            ),
                                        child: const Text('Verlängern'),
                                      ),
                                      TextButton(
                                        onPressed:
                                            () => guard(
                                              () => changePeriod(
                                                p,
                                                back: !p.from.isAfter(now),
                                              ),
                                            ),
                                        child: Text(
                                          p.from.isAfter(now)
                                              ? 'Absagen'
                                              : 'Ab heute zurück',
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 18),
                      ],
                      Text('Auszeit planen', style: theme.textTheme.titleLarge),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        children: [
                          for (final e in templates.entries)
                            ChoiceChip(
                              label: Text(e.value.name),
                              selected: template == e.key,
                              onSelected: (_) {
                                setState(() {
                                  template = e.key;
                                  selection = e.value.copy();
                                  joint.clear();
                                  pauses.clear();
                                });
                                refreshPreviews();
                              },
                            ),
                          ActionChip(
                            avatar: const Icon(Icons.add, size: 18),
                            label: const Text('Neue Vorlage'),
                            onPressed:
                                () =>
                                    editChoice(saveTemplate: true, fresh: true),
                          ),
                        ],
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.date_range_outlined),
                        title: Text(range(from, through)),
                        subtitle: Text(
                          'Ab ${date(DateTime(through.year, through.month, through.day + 1))} wieder wie gewohnt',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          final value = await pick(from, through);
                          if (value == null || !mounted) return;
                          setState(() {
                            from = value.start;
                            through = value.end;
                            if (from.isBefore(now)) joint.clear();
                          });
                          await refreshPreviews();
                        },
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.checklist),
                        title: Text(
                          '${selection.name} · ${ids.length} ohne Wertung',
                        ),
                        subtitle: Text(
                          ids.isEmpty
                              ? 'Kategorien, Projekte und Routinen wählen'
                              : 'Auswahl nur diesmal ändern',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => editChoice(),
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          TextButton(
                            onPressed: () => editChoice(saveTemplate: true),
                            child: Text(
                              template == null
                                  ? 'Als Vorlage speichern'
                                  : 'Vorlage bearbeiten',
                            ),
                          ),
                          if (template != null)
                            PopupMenuButton<String>(
                              tooltip: 'Vorlage verwalten',
                              onSelected: (action) async {
                                if (action == 'copy') {
                                  await editChoice(
                                    saveTemplate: true,
                                    copy: true,
                                  );
                                  return;
                                }
                                if (!await confirm(
                                      'Vorlage löschen?',
                                      'Gespeicherte Auszeiten bleiben erhalten.',
                                      'Löschen',
                                    ) ||
                                    !mounted) {
                                  return;
                                }
                                await TimeOffSelection.delete(db, template!);
                                if (mounted) {
                                  setState(() {
                                    templates.remove(template);
                                    template = null;
                                  });
                                }
                              },
                              itemBuilder:
                                  (_) => const [
                                    PopupMenuItem(
                                      value: 'copy',
                                      child: Text('Kopieren'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Löschen'),
                                    ),
                                  ],
                            ),
                        ],
                      ),
                      if (offline)
                        const Text(
                          'Solange Freigaben nicht verfügbar sind, kannst du nur für dich aussetzen.',
                        ),
                      if (shared.isNotEmpty && !offline && !from.isBefore(now))
                        ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: Text(
                            joint.isEmpty
                                ? 'Nur für mich'
                                : 'Für alle · ${joint.length}',
                          ),
                          subtitle: const Text(
                            'Gemeinsame Routinen einzeln auswählen',
                          ),
                          children: [
                            for (final t in shared)
                              CheckboxListTile(
                                value: joint.contains(t.id),
                                onChanged:
                                    (v) => setState(() {
                                      if (v == true) {
                                        joint.add(t.id);
                                      } else {
                                        joint.remove(t.id);
                                      }
                                    }),
                                title: Text(t.name),
                                subtitle: Text(
                                  'Auch für ${recipients(t).map((r) => r['person'] ?? 'Mitglied').toSet().join(', ')} aussetzen',
                                ),
                              ),
                          ],
                        ),
                      for (final e in previews.entries)
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${projects[e.key]!.name} · Laufzeit ebenfalls pausieren',
                          ),
                          subtitle: Text(
                            commonProject(e.key)
                                ? 'Gemeinsame Laufzeiten bleiben erhalten.'
                                : e.value
                                    .map(
                                      (x) =>
                                          '${x.title} · ${date(x.before)} → ${date(x.after)}',
                                    )
                                    .join('\n'),
                          ),
                          value: pauses.contains(e.key),
                          onChanged:
                              commonProject(e.key)
                                  ? null
                                  : (v) => setState(() {
                                    if (v == true) {
                                      pauses.add(e.key);
                                    } else {
                                      pauses.remove(e.key);
                                    }
                                  }),
                        ),
                      if (deadlines.isNotEmpty)
                        ExpansionTile(
                          title: Text('Bleiben fällig · ${deadlines.length}'),
                          tilePadding: EdgeInsets.zero,
                          children: [
                            for (final t in deadlines)
                              ListTile(
                                title: Text(t.name),
                                subtitle: Text(date(t.dueDate!)),
                              ),
                          ],
                        ),
                      const SizedBox(height: 8),
                      const Text(
                        'Keine versäumten Routinen oder Nachholpflichten. Feste Fristen bleiben aktiv.',
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        onPressed:
                            ids.isEmpty && pauses.isEmpty
                                ? null
                                : () => guard(schedule),
                        child: Text('${selection.name} einplanen'),
                      ),
                      if (periods.any((p) => p.through.isBefore(now)))
                        ExpansionTile(
                          title: const Text('Vergangene Auszeiten'),
                          children: [
                            for (final p in periods.where(
                              (p) => p.through.isBefore(now),
                            ))
                              ListTile(
                                title: Text(p.name),
                                subtitle: Text(range(p.from, p.through)),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
              ),
    );
  }
}

class _SelectionPage extends StatefulWidget {
  const _SelectionPage({
    required this.initial,
    required this.tasks,
    required this.received,
    required this.projects,
    required this.saveTemplate,
  });
  final TimeOffSelection initial;
  final Map<String, Aufgabe> tasks, received;
  final Map<String, Project> projects;
  final bool saveTemplate;
  @override
  State<_SelectionPage> createState() => _SelectionState();
}

class _SelectionState extends State<_SelectionPage> {
  late final rule = widget.initial;
  String query = '';
  @override
  Widget build(BuildContext context) {
    final tasks = widget.tasks.values.where(isRoutine);
    bool matches(String text) => text.toLowerCase().contains(query);
    bool belongs(Aufgabe t, String id) =>
        t.projectId == id || widget.projects[t.projectId]?.categoryId == id;
    Widget row(Aufgabe t, {String? key}) => CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      value:
          key == null
              ? rule.has(t, widget.projects)
              : rule.include.contains(key),
      title: Text(t.name),
      subtitle: key == null ? null : const Text('Geteilt · nur für mich'),
      onChanged: (v) => setState(() => rule.set(key ?? t.id, v == true)),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.saveTemplate ? 'Vorlage bearbeiten' : 'Nur diesmal'),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: FilledButton(
            onPressed:
                rule.name.trim().isEmpty
                    ? null
                    : () {
                      rule.name = rule.name.trim();
                      Navigator.pop(context, rule);
                    },
            child: Text(
              widget.saveTemplate ? 'Vorlage speichern' : 'Auswahl übernehmen',
            ),
          ),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        children: [
          if (widget.saveTemplate)
            TextFormField(
              initialValue: rule.name,
              decoration: const InputDecoration(labelText: 'Name der Auszeit'),
              onChanged: (v) => setState(() => rule.name = v),
            ),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text(
              'Neue Routinen in ausgewählten Kategorien und Projekten kommen automatisch dazu. Einzelne Ausnahmen kannst du abwählen.',
            ),
          ),
          TextField(
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Suchen',
            ),
            onChanged: (v) => setState(() => query = v.trim().toLowerCase()),
          ),
          for (final p in widget.projects.values.where((p) => matches(p.name)))
            Builder(
              builder: (_) {
                final members = tasks.where((t) => belongs(t, p.id));
                final picked =
                    members.where((t) => rule.has(t, widget.projects)).length;
                final active = rule.groups.contains(p.id);
                return ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  leading: Checkbox(
                    tristate: true,
                    value:
                        active
                            ? picked == members.length
                                ? true
                                : null
                            : false,
                    onChanged:
                        (_) => setState(() {
                          if (active) {
                            rule.groups.remove(p.id);
                          } else {
                            rule.groups.add(p.id);
                          }
                          for (final t in members) {
                            rule.except.remove(t.id);
                            rule.include.remove(t.id);
                          }
                        }),
                  ),
                  title: Text(p.name),
                  subtitle: Text(
                    '${p.isCategory ? 'Kategorie' : 'Projekt'} · $picked von ${members.length} Routinen',
                  ),
                  children: [for (final t in members) row(t)],
                );
              },
            ),
          const SizedBox(height: 12),
          Text(
            'Einzelne Routinen',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          for (final t in tasks.where(
            (t) =>
                matches(t.name) &&
                (query.isNotEmpty || !rule.inherited(t, widget.projects)),
          ))
            row(t),
          for (final e in widget.received.entries.where(
            (e) => matches(e.value.name),
          ))
            row(e.value, key: e.key),
          if (tasks.isEmpty && widget.received.isEmpty)
            const Text(
              'Hier erscheinen wiederkehrende Aufgaben und Habits ohne feste Frist.',
            ),
        ],
      ),
    );
  }
}
