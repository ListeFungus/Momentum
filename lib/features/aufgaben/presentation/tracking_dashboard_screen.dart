import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';

class TrackingDashboardScreen extends StatefulWidget {
  const TrackingDashboardScreen({
    super.key,
    required this.repository,
    this.projectId,
  });
  final AufgabenRepository repository;
  final String? projectId;
  @override
  State<TrackingDashboardScreen> createState() => _DashboardState();
}

class _DashboardState extends State<TrackingDashboardScreen> {
  AufgabenRepository get repo => widget.repository;
  String get pref => 'dashboard:${widget.projectId ?? "all"}';
  late final until = repo.measurementDay;
  DateTime get from => DateUtils.addDaysToDate(until, 1 - days);
  int days = 30;
  late List<MeasurementSource> sources;
  List<String> selected = [];
  late Future<List<MeasurementSeries>> data = init();
  bool ready = false;
  Future<List<MeasurementSeries>> init() async {
    sources = await repo.measurementSources(widget.projectId);
    final config = await repo.preferences.read(pref);
    if (config != null) {
      days = config['days'];
      final available = sources.map((s) => s.id).toSet();
      selected =
          (config['selected'] as List)
              .cast<String>()
              .where(available.contains)
              .toList();
    }
    ready = true;
    return query();
  }

  Future<List<MeasurementSeries>> query() => repo.measurements(
    [for (final key in selected) sources.firstWhere((s) => s.id == key)],
    from,
    until,
    project: widget.projectId,
  );
  Future<void> change(List<String> next, int length) async {
    try {
      await repo.preferences.put(pref, {'days': length, 'selected': next});
      if (!mounted) return;
      setState(() {
        days = length;
        selected = next;
        data = query();
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Auswahl konnte nicht gespeichert werden.'),
          ),
        );
      }
    }
  }

  Future<void> configure() async {
    final selection = [...selected];
    final result = await showModalBottomSheet<List<String>>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      isScrollControlled: true,
      builder:
          (context) => StatefulBuilder(
            builder: (context, update) {
              final ordered = [
                for (final id in selection)
                  sources.firstWhere((s) => s.id == id),
                ...sources.where((s) => !selection.contains(s.id)),
              ];
              return SafeArea(
                child: SizedBox(
                  height: MediaQuery.sizeOf(context).height * .72,
                  child: Column(
                    children: [
                      Text(
                        'Messreihen auswählen',
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      const Padding(
                        padding: EdgeInsets.all(12),
                        child: Text(
                          'Die Reihenfolge gilt für Diagramm und Karten auf diesem Gerät.',
                        ),
                      ),
                      Expanded(
                        child: ListView.builder(
                          itemCount: ordered.length,
                          itemBuilder: (_, index) {
                            final source = ordered[index];
                            final chosen = selection.contains(source.id);
                            return CheckboxListTile(
                              value: chosen,
                              controlAffinity: ListTileControlAffinity.leading,
                              title: Text(source.name),
                              subtitle: Text(
                                source.bundle != null
                                    ? 'Bündel'
                                    : source.task!.valueUnitLabel.isEmpty
                                    ? 'Tracking'
                                    : source.task!.valueUnitLabel,
                              ),
                              secondary:
                                  chosen && index > 0
                                      ? IconButton(
                                        tooltip: 'Nach oben',
                                        icon: const Icon(Icons.arrow_upward),
                                        onPressed:
                                            () => update(() {
                                              selection.insert(
                                                index - 1,
                                                selection.removeAt(index),
                                              );
                                            }),
                                      )
                                      : null,
                              onChanged:
                                  (_) => update(() {
                                    if (chosen) {
                                      selection.remove(source.id);
                                    } else {
                                      selection.add(source.id);
                                    }
                                  }),
                            );
                          },
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.all(12),
                        child: FilledButton(
                          onPressed: () => Navigator.pop(context, selection),
                          child: const Text('Übernehmen'),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
    );
    if (result != null && mounted) await change(result, days);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.projectId == null
            ? 'Messwerte vergleichen'
            : 'Projekt-Dashboard',
      ),
    ),
    body: FutureBuilder<List<MeasurementSeries>>(
      future: data,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () => setState(() => data = init()),
              child: const Text('Laden fehlgeschlagen · Erneut versuchen'),
            ),
          );
        }
        if (!ready || snapshot.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final series = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 36),
          children: [
            if (sources.isEmpty)
              const Text(
                'Noch keine Messreihen vorhanden. Lege ein Tracking oder ein Bündel an.',
              )
            else ...[
              OutlinedButton.icon(
                onPressed: configure,
                icon: const Icon(Icons.tune),
                label: const Text('Messreihen und Reihenfolge'),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final d in [7, 30, 90])
                    ChoiceChip(
                      label: Text('$d Tage'),
                      selected: days == d,
                      onSelected: (_) => change(selected, d),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (series.isEmpty)
                const Text(
                  'Wähle die Messwerte und Bündelergebnisse aus, die du hier vergleichen möchtest.',
                ),
              if (series.length > 1)
                _TrendCard(
                  key: ValueKey(('combined', days, selected)),
                  series: series,
                  from: from,
                  days: days,
                ),
              for (final item in series)
                _TrendCard(
                  key: ValueKey((item.source.id, days)),
                  series: [item],
                  from: from,
                  days: days,
                ),
              if (series.any((s) => s.source.bundle != null))
                const Text(
                  'Bündel werden ab Beginn ihrer aktuellen Berechnungsregel gezeigt.',
                ),
            ],
          ],
        );
      },
    ),
  );
}

String _date(DateTime day) => '${day.day}.${day.month}.';

class _TrendCard extends StatefulWidget {
  const _TrendCard({
    super.key,
    required this.series,
    required this.from,
    required this.days,
  });
  final List<MeasurementSeries> series;
  final DateTime from;
  final int days;
  @override
  State<_TrendCard> createState() => _TrendState();
}

class _TrendState extends State<_TrendCard> {
  int? index;
  DateTime at(int i) => DateUtils.addDaysToDate(widget.from, i);
  @override
  Widget build(BuildContext context) {
    final palette = Theme.of(context).colorScheme;
    final curves = [
      for (final (i, s) in widget.series.indexed)
        _Curve(
          [for (var d = 0; d < widget.days; d++) s.points[at(d)]],
          HSLColor.fromAHSL(
            1,
            (165 + i * 137.5) % 360,
            .64,
            palette.brightness == Brightness.dark ? .7 : .35,
          ).toColor(),
        ),
    ];
    final combined = curves.length > 1;
    final day = at(index ?? widget.days - 1);
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              combined
                  ? 'Verlauf im Vergleich'
                  : widget.series.single.source.name,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (combined)
              const Text(
                'Jede Reihe hat ihre eigene Skala vom kleinsten bis zum größten Wert. Lücken sind fehlende Messungen.',
              ),
            if (curves.any((c) => c.low != null)) ...[
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, box) {
                  void pick(double x) => setState(
                    () =>
                        index = (x / box.maxWidth * (widget.days - 1))
                            .round()
                            .clamp(0, widget.days - 1),
                  );
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (e) => pick(e.localPosition.dx),
                    onHorizontalDragUpdate: (e) => pick(e.localPosition.dx),
                    child: CustomPaint(
                      size: Size(box.maxWidth, 126),
                      painter: _Plot(
                        curves,
                        palette.outlineVariant,
                        index ?? widget.days - 1,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(_date(widget.from)),
                  Text(_date(at(widget.days - 1))),
                ],
              ),
              Slider(
                value: (index ?? widget.days - 1).toDouble(),
                min: 0,
                max: widget.days - 1.0,
                divisions: widget.days - 1,
                semanticFormatterCallback: (n) => _date(at(n.round())),
                onChanged: (v) => setState(() => index = v.round()),
              ),
              Text(
                'Werte am ${_date(day)}',
                style: Theme.of(context).textTheme.labelLarge,
              ),
            ],
            for (final (i, s) in widget.series.indexed)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.circle, size: 14, color: curves[i].color),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (combined)
                            Text(
                              s.source.name,
                              style: Theme.of(context).textTheme.labelLarge,
                            ),
                          if (curves[i].low == null)
                            Text(s.reason ?? 'Keine Messung im Zeitraum.')
                          else ...[
                            Text(
                              s.points[day] == null
                                  ? 'Keine Messung'
                                  : s.format(s.points[day]!),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            Text(
                              'Min. ${s.format(curves[i].low!)} · Max. ${s.format(curves[i].high!)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _Curve {
  _Curve(this.values, this.color);
  final List<double?> values;
  final Color color;
  late final data = values.whereType<double>().toList();
  late final double? low = data.isEmpty ? null : data.reduce(math.min);
  late final double? high = data.isEmpty ? null : data.reduce(math.max);
}

class _Plot extends CustomPainter {
  _Plot(this.curves, this.grid, this.index);
  final List<_Curve> curves;
  final Color grid;
  final int index;
  @override
  void paint(Canvas canvas, Size size) {
    final marker =
        Paint()
          ..color = grid
          ..strokeWidth = 1;
    for (final y in [0.0, size.height / 2, size.height]) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), marker);
    }
    final step = size.width / (curves.first.values.length - 1);
    canvas.drawLine(
      Offset(index * step, 0),
      Offset(index * step, size.height),
      marker,
    );
    for (final curve in curves) {
      if (curve.low == null) continue;
      final range = curve.high! - curve.low!;
      final pen =
          Paint()
            ..color = curve.color
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round;
      Offset? last;
      for (final (i, v) in curve.values.indexed) {
        if (v == null) {
          last = null;
          continue;
        }
        final y = range == 0 ? .5 : (v - curve.low!) / range;
        final point = Offset(step * i, (1 - y) * size.height);
        if (last != null) canvas.drawLine(last, point, pen);
        canvas.drawCircle(point, i == index ? 4 : 2, pen);
        last = point;
      }
    }
  }

  @override
  bool shouldRepaint(_Plot oldDelegate) =>
      oldDelegate.curves != curves || index != oldDelegate.index;
}
