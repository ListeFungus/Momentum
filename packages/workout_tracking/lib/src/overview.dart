part of '../workout_tracking.dart';

const _groups = ['Bewegung', 'Muskeln', 'Übung', 'Trainingsart'];

class _Overview extends StatefulWidget {
  const _Overview(this.diary, this.start);
  final Diary diary;
  final void Function(Exercise) start;
  @override
  State<_Overview> createState() => _OverviewState();
}

class _OverviewState extends State<_Overview> {
  Group group = Group.movement;
  String side = '', type = '';
  Future<void> filter() async {
    var s = side, t = type;
    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder:
          (c) => StatefulBuilder(
            builder:
                (c, update) => SafeArea(
                  child: SingleChildScrollView(
                    padding: _insets,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text('Ansicht filtern', style: c.fonts.titleLarge),
                        _title(c, 'Körperseite'),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final k in ['', 'left', 'right'])
                              ChoiceChip(
                                label: Text(k.isEmpty ? 'Alle' : sides[k]!),
                                selected: s == k,
                                onSelected: (_) => update(() => s = k),
                              ),
                          ],
                        ),
                        _detail(
                          c,
                          'Bei links oder rechts zählen beidseitige Einträge mit. Offene Seiten bleiben außen vor.',
                        ),
                        if (group != Group.kind) ...[
                          _title(c, 'Trainingsart'),
                          Wrap(
                            spacing: 8,
                            children: [
                              for (final k in ['', ...kinds.keys])
                                ChoiceChip(
                                  label: Text(k.isEmpty ? 'Alle' : kinds[k]!),
                                  selected: t == k,
                                  onSelected: (_) => update(() => t = k),
                                ),
                            ],
                          ),
                        ],
                        _gap,
                        FilledButton(
                          onPressed: () => Navigator.pop(c, true),
                          child: const Text('Anzeigen'),
                        ),
                        TextButton(
                          onPressed: () {
                            s = '';
                            t = '';
                            Navigator.pop(c, true);
                          },
                          child: const Text('Zurücksetzen'),
                        ),
                      ],
                    ),
                  ),
                ),
          ),
    );
    if (ok == true && mounted) {
      setState(() {
        side = s;
        type = t;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final journal = widget.diary.data;
    final now = DateTime.now();
    final items = recency(journal, group, type: type, side: side);
    final history = journal.history;
    final days = history.map((s) => s.day).toSet();
    final active = side.isNotEmpty || type.isNotEmpty;
    if (history.isEmpty) {
      return ListView(
        padding: _insets,
        children: [
          _Week(days, now),
          _gap,
          const _Welcome(),
          _gap,
          _title(
            context,
            journal.draft == null
                ? 'Schnelleinstieg'
                : 'Zum Training hinzufügen',
          ),
          for (final e in journal.exercises.take(3))
            _ExerciseTile(e, () => widget.start(e), add: true),
          if (journal.exercises.isEmpty)
            _detail(context, 'Lege unter Übungen deine erste eigene Übung an.'),
        ],
      );
    }
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Week(days, now),
                _gap,
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Am längsten her',
                        style: context.fonts.titleLarge,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Filtern',
                      onPressed: filter,
                      icon: Icon(
                        Icons.tune_rounded,
                        color: active ? context.colors.primary : null,
                      ),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final g in Group.values)
                      ChoiceChip(
                        labelPadding: const EdgeInsets.symmetric(horizontal: 3),
                        showCheckmark: false,
                        selected: group == g,
                        label: Text(_groups[g.index]),
                        onSelected:
                            (_) => setState(() {
                              group = g;
                              if (g == Group.kind) type = '';
                            }),
                      ),
                  ],
                ),
                if (active)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: InputChip(
                      label: Text(
                        [
                          if (type != '') kinds[type],
                          if (side != '') sides[side],
                        ].join(' · '),
                      ),
                      onPressed: filter,
                      onDeleted:
                          () => setState(() {
                            type = '';
                            side = '';
                          }),
                    ),
                  ),
                _sm,
                _detail(
                  context,
                  'Trainingstage der letzten 14 Tage · heute rechts',
                ),
                _sm,
                if (items.isEmpty) ...[
                  _title(context, 'Keine passenden Einträge'),
                  if (!active && group != Group.exercise)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() => group = Group.exercise),
                        child: const Text('Erfasste Übungen zeigen'),
                      ),
                    ),
                  _detail(
                    context,
                    'Für diese Auswahl fehlen Angaben im Verlauf.',
                  ),
                  if (active)
                    TextButton(
                      onPressed:
                          () => setState(() {
                            type = '';
                            side = '';
                          }),
                      child: const Text('Filter entfernen'),
                    ),
                ],
              ],
            ),
          ),
        ),
        SliverList.builder(
          itemCount: items.length,
          itemBuilder: (context, i) {
            final item = items[i];
            final age = _age(item.hits.first.day, now);
            return ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 5,
              ),
              title: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: 10,
                children: [
                  Text(item.label, style: context.fonts.titleMedium),
                  Text(
                    age,
                    style: context.fonts.titleMedium?.copyWith(
                      color: context.colors.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Semantics(
                  label:
                      '${_count(item.days.length, "Trainingstag", "Trainingstage")} insgesamt',
                  child: Row(
                    children: [
                      for (int n = 13; n >= 0; n--)
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.only(right: n == 7 ? 10 : 4),
                            child: Container(
                              height: 10,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(3),
                                color:
                                    item.days.contains(
                                          dayKey(
                                            DateTime(
                                              now.year,
                                              now.month,
                                              now.day - n,
                                            ),
                                          ),
                                        )
                                        ? context.colors.primary
                                        : context
                                            .colors
                                            .surfaceContainerHighest,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap:
                  () => _open(
                    context,
                    _Matches(
                      widget.diary,
                      item.id,
                      group,
                      side,
                      type,
                      item.label,
                    ),
                  ),
            );
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 18)),
      ],
    );
  }
}

class _Matches extends StatefulWidget {
  const _Matches(
    this.diary,
    this.id,
    this.group,
    this.side,
    this.type,
    this.label,
  );
  final Diary diary;
  final String id, side, type, label;
  final Group group;
  @override
  State<_Matches> createState() => _MatchesState();
}

class _MatchesState extends State<_Matches> {
  late String movement = widget.group == Group.movement ? widget.id : '';
  @override
  Widget build(BuildContext context) {
    final w = widget;
    return Scaffold(
      appBar: AppBar(title: Text(w.label)),
      body: SafeArea(
        child: _narrow(
          ListenableBuilder(
            listenable: w.diary,
            builder: (c, _) {
              final hits =
                  recency(
                    w.diary.data,
                    w.group,
                    type: w.type,
                    side: w.side,
                    movement: movement,
                  ).where((e) => e.id == w.id).firstOrNull;
              return _History(
                w.diary,
                only: hits?.hits ?? const [],
                match:
                    (a) => matchingLabels(
                      a,
                      w.group,
                      type: w.type,
                      side: w.side,
                      movement: movement,
                    ).containsKey(w.id),
                header: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (movement.isNotEmpty &&
                        movementChildren(w.id).isNotEmpty) ...[
                      _MovementLevels(
                        movement,
                        (v) => setState(() => movement = v),
                        filter: true,
                        includeOpen:
                            (k) =>
                                movement == '$k?' ||
                                w.diary.data.history.any(
                                  (s) => s.entries.any(
                                    (a) => matchingLabels(
                                      a,
                                      w.group,
                                      type: w.type,
                                      side: w.side,
                                      movement: '$k?',
                                    ).containsKey(w.id),
                                  ),
                                ),
                      ),
                      _gap,
                    ],
                    _detail(
                      c,
                      [
                        if (w.type != '') kinds[w.type]!,
                        if (w.side != '') sides[w.side]!,
                        _count(
                          hits?.days.length ?? 0,
                          'Trainingstag',
                          'Trainingstage',
                        ),
                        if (hits != null)
                          _age(hits.hits.first.day, DateTime.now()),
                      ].join(' · '),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Week extends StatelessWidget {
  const _Week(this.days, this.now);
  final Set<String> days;
  final DateTime now;
  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      container: true,
      child: Row(
        children: [
          for (int offset = 6; offset >= 0; offset--)
            Expanded(
              child: Builder(
                builder: (c) {
                  final date = DateTime(now.year, now.month, now.day - offset);
                  final active = days.contains(dayKey(date));
                  final today = offset == 0;
                  final ink =
                      today
                          ? colors.onPrimary
                          : active
                          ? colors.primary
                          : colors.onSurface;
                  return Semantics(
                    label:
                        '${MaterialLocalizations.of(context).formatFullDate(date)}, ${active ? "Training" : "kein Eintrag"}',
                    excludeSemantics: true,
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      decoration: BoxDecoration(
                        color:
                            today
                                ? colors.primary
                                : active
                                ? colors.primaryContainer
                                : null,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Column(
                        children: [
                          Text(
                            const [
                              'Mo',
                              'Di',
                              'Mi',
                              'Do',
                              'Fr',
                              'Sa',
                              'So',
                            ][date.weekday - 1],
                            style: c.fonts.labelMedium?.copyWith(
                              color: today ? ink : colors.onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 4),
                          FittedBox(
                            child: Text(
                              '${date.day}',
                              style: c.fonts.titleMedium?.copyWith(
                                color: ink,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            height: 5,
                            width: 5,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: active ? ink : Colors.transparent,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _Welcome extends StatelessWidget {
  const _Welcome();
  @override
  Widget build(BuildContext context) {
    final c = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: c.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Was liegt lange zurück?',
                    style: context.fonts.headlineMedium?.copyWith(
                      color: c.onPrimaryContainer,
                      height: 1.13,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                CustomPaint(
                  size: const Size(74, 76),
                  painter: _Plates(
                    c.primary,
                    c.onPrimaryContainer,
                    c.surfaceContainerLowest,
                  ),
                ),
              ],
            ),
            _gap,
            Text(
              'Nach deinem ersten Training siehst du hier, welche Bewegungen, Muskeln und Übungen am längsten zurückliegen.',
              style: context.fonts.bodyMedium?.copyWith(
                height: 1.45,
                color: c.onPrimaryContainer,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Side view of a bar with two pairs of plates. The same geometry marks the launcher.
class _Plates extends CustomPainter {
  const _Plates(this.bar, this.ink, this.light);
  final Color bar, ink, light;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.rotate(-.64);
    void block(double x, double y, double w, double h, Color color) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(x, y), width: w, height: h),
          const Radius.circular(4),
        ),
        Paint()..color = color,
      );
    }

    block(0, 0, 81, 8, ink);
    for (final d in [-1.0, 1.0]) {
      block(d * 20, 0, 13, 51, bar);
      block(d * 32, 0, 8, 34, ink);
      block(d * 20, -15, 6, 12, light);
    }
  }

  @override
  bool shouldRepaint(_Plates old) =>
      bar != old.bar || ink != old.ink || light != old.light;
}
