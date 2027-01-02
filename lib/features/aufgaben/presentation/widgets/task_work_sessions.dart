part of 'task_work_widgets.dart';

class _WorkSessions extends StatefulWidget {
  const _WorkSessions({required this.service, required this.state});
  final TaskWorkService service;
  final TaskWork state;
  @override
  State<_WorkSessions> createState() => _WorkSessionsState();
}

class _WorkSessionsState extends State<_WorkSessions> {
  Timer? _timer;
  TaskWorkService get service => widget.service;
  TaskWork get work => widget.state;
  String get id => work.entry.id;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_WorkSessions oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (work.current?.runningSince != null) {
      _timer ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => setState(() {}),
      );
    } else {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  String _duration(Duration duration) {
    String two(int n) => n.toString().padLeft(2, '0');
    return [
      two(duration.inHours),
      two(duration.inMinutes % 60),
      two(duration.inSeconds % 60),
    ].join(':');
  }

  Future<void> _start() async {
    final active = await service.running();
    if (active != null && active.entry.id != id) {
      if (!mounted) return;
      final yes = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: const Text('Timer wechseln?'),
              scrollable: true,
              content: Text('„${active.label}“ pausieren und hier starten?'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: const Text('Abbrechen'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Wechseln'),
                ),
              ],
            ),
      );
      if (yes != true) return;
    }
    await service.start(id, pauseRunningId: active?.entry.id);
  }

  Future<void> _edit([WorkSession? session]) async {
    final minutes = await _input(
      context,
      session == null ? 'Zeit hinzufügen' : 'Zeit bearbeiten',
      'Minuten',
      minutes: true,
      value: session == null ? '' : (session.seconds / 60).ceil().toString(),
    );
    if (minutes == null) return;
    await service.editMinutes(id, session?.id, int.tryParse(minutes) ?? 0);
  }

  Future<void> _delete(WorkSession session) async {
    final yes = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Sitzung löschen?'),
            scrollable: true,
            content: Text(
              'Die Dauer von ${_duration(session.duration(service.now()))} wird von der Gesamtzeit abgezogen.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Abbrechen'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Löschen'),
              ),
            ],
          ),
    );
    if (yes == true) await service.removeSession(id, session.id);
  }

  @override
  Widget build(BuildContext context) {
    final current = work.current;
    final planned = work.entry.plannedDurationMinutes;
    final theme = Theme.of(context);
    final now = service.now();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Arbeitszeit', style: theme.textTheme.titleSmall),
            if (planned != null)
              Text('Geplant · $planned Min.', style: theme.textTheme.bodySmall),
          ],
        ),
        const SizedBox(height: 6),
        Semantics(
          label: 'Erfasste Zeit',
          child: Text(
            _duration(work.total(now)),
            style: theme.textTheme.titleLarge?.copyWith(
              fontFeatures: [const FontFeature.tabularFigures()],
            ),
          ),
        ),
        Wrap(
          spacing: 6,
          children: [
            if (work.trackTime)
              if (current?.runningSince != null)
                TextButton.icon(
                  onPressed: () => _perform(context, () => service.pause(id)),
                  icon: const Icon(Icons.pause),
                  label: const Text('Pause'),
                )
              else
                TextButton.icon(
                  onPressed:
                      work.blocked ? null : () => _perform(context, _start),
                  icon: const Icon(Icons.play_arrow),
                  label: Text(current == null ? 'Start' : 'Weiter'),
                ),
            if (current != null)
              TextButton.icon(
                onPressed: () => _perform(context, () => service.stop(id)),
                icon: const Icon(Icons.stop),
                label: const Text('Stopp'),
              ),
            if (work.trackTime)
              TextButton.icon(
                onPressed: work.blocked ? null : () => _perform(context, _edit),
                icon: const Icon(Icons.add),
                label: const Text('Minuten'),
              ),
          ],
        ),
        for (final session in work.sessions.reversed)
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${session.manual ? 'Manuell' : 'Timer'} · ${_duration(session.duration(now))}',
                      style: theme.textTheme.bodyMedium,
                    ),
                    Text(
                      [
                        MaterialLocalizations.of(
                          context,
                        ).formatShortDate(session.started.toLocal()),
                        if (!session.finished)
                          session.runningSince != null ? 'läuft' : 'pausiert',
                      ].join(' · '),
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              if (session.finished)
                PopupMenuButton<String>(
                  tooltip: 'Sitzung bearbeiten',
                  onSelected:
                      (action) => _perform(
                        context,
                        () =>
                            action == 'edit'
                                ? _edit(session)
                                : _delete(session),
                      ),
                  itemBuilder:
                      (_) => const [
                        PopupMenuItem(
                          value: 'edit',
                          child: Text('Dauer ändern'),
                        ),
                        PopupMenuItem(
                          value: 'delete',
                          child: Text('Sitzung löschen'),
                        ),
                      ],
                ),
            ],
          ),
      ],
    );
  }
}
