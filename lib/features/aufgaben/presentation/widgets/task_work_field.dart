part of 'task_work_widgets.dart';

class WorkField extends StatelessWidget {
  const WorkField({
    super.key,
    required this.service,
    required this.allowSteps,
    required this.onChanged,
    this.draft,
    this.taskId,
    this.entryId,
    this.enabled = true,
    this.canLink = true,
  });
  final TaskWorkService service;
  final bool allowSteps;
  final bool canLink;
  final ValueChanged<TaskWorkDraft> onChanged;
  final TaskWorkDraft? draft;
  final String? taskId;
  final String? entryId;
  final bool enabled;

  Future<void> _open(BuildContext context) async {
    final initial =
        draft ??
        (taskId == null
            ? const TaskWorkDraft()
            : await service.draft(taskId!, entryId: entryId));
    if (!context.mounted) return;
    final value = await Navigator.push<TaskWorkDraft>(
      context,
      MaterialPageRoute(
        builder:
            (_) => _WorkEditor(
              service: service,
              initial: initial,
              allowSteps: allowSteps,
              canLink: canLink && (taskId == null || initial.entryId != null),
            ),
      ),
    );
    if (context.mounted && value != null) onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final details = [
      if (draft?.steps.isNotEmpty == true) '${draft!.steps.length} Schritte',
      if (draft?.requires.isNotEmpty == true)
        '${draft!.requires.length} verknüpft',
      if (draft?.trackTime == true) 'Timer & Minuten',
    ];
    return ListTile(
      leading: const Icon(Icons.checklist_rounded),
      trailing: const Icon(Icons.chevron_right),
      title: Text(
        allowSteps
            ? 'Schritte, Voraussetzungen & Zeit'
            : 'Voraussetzungen & Zeit',
      ),
      subtitle: details.isEmpty ? null : Text(details.join(' · ')),
      contentPadding: EdgeInsets.zero,
      onTap: enabled ? () => _perform(context, () => _open(context)) : null,
    );
  }
}

class _WorkEditor extends StatefulWidget {
  const _WorkEditor({
    required this.service,
    required this.initial,
    required this.allowSteps,
    required this.canLink,
  });
  final TaskWorkService service;
  final TaskWorkDraft initial;
  final bool allowSteps;
  final bool canLink;
  @override
  State<_WorkEditor> createState() => _WorkEditorState();
}

class _WorkEditorState extends State<_WorkEditor> {
  late final steps = widget.initial.steps.toList();
  late bool track = widget.initial.trackTime;
  late Set<String> requires = widget.initial.requires;
  final field = TextEditingController();
  @override
  void dispose() {
    field.dispose();
    super.dispose();
  }

  void _add() {
    final name = field.text.trim();
    if (name.isEmpty) return;
    setState(() => steps.add(WorkStep.create(name)));
    field.clear();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Aufgabe einrichten')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 30),
          children: [
            if (widget.allowSteps) ...[
              Text('Checkliste', style: theme.textTheme.titleMedium),
              const SizedBox(height: 6),
              const Text(
                'Der letzte Haken erledigt die Aufgabe. Bei jeder Wiederholung beginnt die Liste von vorn.',
              ),
              const SizedBox(height: 14),
              for (final step in steps)
                ListTile(
                  key: ValueKey(step.id),
                  contentPadding: EdgeInsets.zero,
                  title: Text(step.name),
                  onTap: () async {
                    final title = await _input(
                      context,
                      'Schritt ändern',
                      'Bezeichnung',
                      value: step.name,
                    );
                    if (title == null || title.isEmpty || !mounted) return;
                    setState(
                      () =>
                          steps[steps.indexOf(step)] = WorkStep(step.id, title),
                    );
                  },
                  trailing: IconButton(
                    tooltip: 'Schritt entfernen',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => steps.remove(step)),
                  ),
                ),
              TextField(
                key: const ValueKey('step-name'),
                controller: field,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _add(),
                maxLength: 150,
                decoration: InputDecoration(
                  labelText: 'Neuer Schritt',
                  hintText: 'Zum Beispiel Spiegel putzen',
                  counterText: '',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    tooltip: 'Schritt hinzufügen',
                    onPressed: _add,
                    icon: const Icon(Icons.add),
                  ),
                ),
              ),
              const SizedBox(height: 18),
            ] else if (steps.isNotEmpty)
              const Text(
                'Die bisherigen Schritte bleiben am gespeicherten Termin erhalten.',
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: track,
              onChanged: (value) => setState(() => track = value),
              title: const Text('Arbeitszeit erfassen'),
              subtitle: const Text('Timer starten oder Minuten eintragen.'),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(
                requires.isEmpty
                    ? 'Voraussetzungen'
                    : 'Voraussetzungen · ${requires.length}',
              ),
              trailing: const Icon(Icons.chevron_right),
              subtitle: Text(
                widget.canLink
                    ? 'Nur für diesen Termin. Die Frist läuft weiter.'
                    : 'Am geplanten Termin auf der Aufgabenkarte auswählbar.',
              ),
              onTap:
                  !widget.canLink
                      ? null
                      : () => _perform(context, () async {
                        final value = await _choosePrerequisites(
                          context,
                          widget.service,
                          requires,
                          widget.initial.entryId,
                        );
                        if (value != null && mounted) {
                          setState(() => requires = value);
                        }
                      }),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(14),
        child: FilledButton(
          onPressed: () {
            _add();
            Navigator.pop(
              context,
              TaskWorkDraft(
                steps: widget.allowSteps ? steps : const [],
                trackTime: track,
                requires: requires,
                entryId: widget.initial.entryId,
              ),
            );
          },
          child: const Text('Übernehmen'),
        ),
      ),
    );
  }
}

Future<Set<String>?> _choosePrerequisites(
  BuildContext context,
  TaskWorkService service,
  Set<String> initial,
  String? id,
) async {
  final selected = initial.toSet();
  final options = await service.candidates(except: id);
  final existing =
      initial.isEmpty
          ? <WorkCandidate>[]
          : await service.candidates(ids: initial);
  final choices = <String, String>{
    for (final source in initial) source: 'Termin nicht mehr verfügbar',
    for (final source in [...existing, ...options])
      source.entry.id: source.label,
  };
  if (!context.mounted) return null;
  var search = '';
  return Navigator.push<Set<String>>(
    context,
    MaterialPageRoute(
      builder:
          (_) => StatefulBuilder(
            builder: (ctx, refresh) {
              final results =
                  choices.entries
                      .where((e) => e.value.toLowerCase().contains(search))
                      .toList();
              return Scaffold(
                appBar: AppBar(title: const Text('Voraussetzungen')),
                body: SafeArea(
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(18, 8, 18, 14),
                        child: Column(
                          children: [
                            const Text(
                              'Erst wenn alle ausgewählten Aufgaben erledigt sind, kannst du diesen Termin abhaken.',
                            ),
                            const SizedBox(height: 12),
                            TextField(
                              decoration: const InputDecoration(
                                labelText: 'Aufgabe suchen',
                                prefixIcon: Icon(Icons.search),
                              ),
                              onChanged:
                                  (v) => refresh(
                                    () => search = v.trim().toLowerCase(),
                                  ),
                            ),
                          ],
                        ),
                      ),
                      if (results.isEmpty)
                        const Flexible(
                          child: Center(
                            child: Text('Keine passenden offenen Termine.'),
                          ),
                        )
                      else
                        Expanded(
                          child: ListView.builder(
                            itemCount: results.length,
                            itemBuilder: (_, index) {
                              final choice = results[index];
                              return CheckboxListTile(
                                value: selected.contains(choice.key),
                                title: Text(choice.value),
                                onChanged:
                                    (value) => refresh(() {
                                      if (value == true) {
                                        selected.add(choice.key);
                                      } else {
                                        selected.remove(choice.key);
                                      }
                                    }),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
                bottomNavigationBar: SafeArea(
                  minimum: const EdgeInsets.all(14),
                  child: FilledButton(
                    onPressed: () => Navigator.pop(ctx, selected),
                    child: Text('Übernehmen · ${selected.length}'),
                  ),
                ),
              );
            },
          ),
    ),
  );
}
