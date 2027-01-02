import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:momentum/core/theme/hex_color.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/minimal_checklist_theme.dart';
import '../data/calendar_planning.dart';
import '../data/calendar_projection.dart';
import 'calendar_planning_field.dart';

enum TimeGrip { start, move, end }

int snapMinutes(double minutes) => (minutes / 15).round() * 15;

CalendarPlanning adjustBlock(CalendarPlanning plan, TimeGrip grip, int delta) {
  final start = plan.startMinute!;
  final length = plan.durationMinutes!;
  final end = start + length;
  final minLength = math.min(length, 15);
  switch (grip) {
    case TimeGrip.start:
      final next = (start + delta).clamp(0, end - minLength);
      return CalendarPlanning(startMinute: next, durationMinutes: end - next);
    case TimeGrip.end:
      return CalendarPlanning(
        startMinute: start,
        durationMinutes: (length + delta).clamp(minLength, 1440 - start),
      );
    case TimeGrip.move:
      return CalendarPlanning(
        startMinute: (start + delta).clamp(0, 1440 - length),
        durationMinutes: length,
      );
  }
}

String timeSpan(CalendarPlanning p) =>
    p.startMinute == null
        ? 'Ohne Uhrzeit'
        : '${calendarTime(p.startMinute!)} – ${calendarTime(p.startMinute! + p.durationMinutes!)}';
String durationText(int n) =>
    n < 60
        ? '$n Min.'
        : n % 60 == 0
        ? '${n ~/ 60} Std.'
        : '${n ~/ 60} Std. ${n % 60} Min.';

bool hasConflict(
  Iterable<CalendarOccurrence> events,
  DateTime day,
  CalendarPlanning p,
  String? except,
) {
  final t = p.startMinute;
  if (t == null) return false;
  return events.any(
    (e) =>
        e.day == day &&
        (e.deviceEvent != null || e.taskId != except) &&
        e.visibleStart != null &&
        e.visibleStart! < t + p.durationMinutes! &&
        e.visibleStart! + e.planning.durationMinutes! > t,
  );
}

Color eventColor(CalendarOccurrence e) =>
    e.deviceEvent != null
        ? Color(e.deviceEvent!.color).withAlpha(255)
        : e.project == null
        ? const Color(0xff288562)
        : colorFromHex(e.project!.colorHex);

class CalendarTimeControls extends StatefulWidget {
  const CalendarTimeControls({
    super.key,
    required this.item,
    required this.onEdit,
    required this.onClose,
    required this.onDetails,
    required this.onSave,
    required this.events,
  });
  final CalendarOccurrence item;
  final VoidCallback onEdit, onDetails, onClose;
  final ValueChanged<CalendarPlanning> onSave;
  final List<CalendarOccurrence> events;
  @override
  State<CalendarTimeControls> createState() => _ControlsState();
}

class _ControlsState extends State<CalendarTimeControls> {
  CalendarPlanning? draft;
  double shift = 0;
  TimeGrip grip = TimeGrip.move;
  CalendarPlanning get base => widget.item.planning;
  @override
  void didUpdateWidget(CalendarTimeControls old) {
    super.didUpdateWidget(old);
    if (old.item.task.id != widget.item.task.id ||
        old.item.entry?.revision != widget.item.entry?.revision ||
        old.item.day != widget.item.day) {
      draft = null;
    }
  }

  void commit(CalendarPlanning next) {
    if (next.startMinute != base.startMinute ||
        next.durationMinutes != base.durationMinutes) {
      widget.onSave(next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = MinimalChecklistColors.of(context);
    final plan = draft ?? base, item = widget.item;
    final length = plan.durationMinutes!;
    final window = math.min(
      1440,
      math.max(240, ((base.durationMinutes! + 120) / 60).ceil() * 60),
    );
    final center = base.startMinute! + base.durationMinutes! ~/ 2;
    final from = ((center - window ~/ 2) ~/ 60 * 60)
        .clamp(0, 1440 - window)
        .clamp(plan.startMinute! + length - window, plan.startMinute!);
    final busy = hasConflict(widget.events, item.day!, plan, item.task.id);
    Widget step(int delta) {
      final next = adjustBlock(base, TimeGrip.end, delta);
      return IconButton(
        tooltip: delta > 0 ? '15 Minuten länger' : '15 Minuten kürzer',
        onPressed:
            next.durationMinutes == base.durationMinutes
                ? null
                : () => commit(next),
        icon: Icon(delta > 0 ? Icons.add : Icons.remove, size: 20),
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.open,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(13, 2, 9, 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: widget.onDetails,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.task.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: p.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${timeSpan(plan)} · $length Min.',
                            style: TextStyle(fontSize: 13, color: p.muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                step(-15),
                step(15),
                IconButton(
                  tooltip: 'Termin ändern',
                  onPressed: widget.onEdit,
                  icon: Icon(Icons.edit_outlined, color: p.accent, size: 20),
                ),
                IconButton(
                  tooltip: 'Zeitregler schließen',
                  onPressed: widget.onClose,
                  icon: Icon(Icons.close, color: p.muted, size: 19),
                ),
              ],
            ),
            if (busy)
              Text(
                'Überschneidung mit anderem Termin',
                style: TextStyle(color: p.failureOutline, fontSize: 12),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: LayoutBuilder(
                builder: (context, c) {
                  final w = c.maxWidth,
                      unit = w / window,
                      x = (plan.startMinute! - from) * unit;
                  final width = length * unit;
                  return Semantics(
                    label: 'Zeitregler, ${timeSpan(plan)}',
                    onTap: widget.onEdit,
                    child: GestureDetector(
                      key: const ValueKey('calendar-rail'),
                      behavior: HitTestBehavior.opaque,
                      dragStartBehavior: DragStartBehavior.down,
                      onHorizontalDragStart: (d) {
                        final dx = d.localPosition.dx;
                        final left = (dx - x).abs(),
                            right = (dx - x - width).abs();
                        grip =
                            math.min(left, right) <
                                    math.min(21.0, width * .27 + 3)
                                ? (left < right ? TimeGrip.start : TimeGrip.end)
                                : TimeGrip.move;
                        shift = 0;
                        draft = base;
                      },
                      onHorizontalDragUpdate: (d) {
                        if (draft == null) return;
                        shift += d.delta.dx;
                        final value = adjustBlock(
                          base,
                          grip,
                          snapMinutes(shift / unit),
                        );
                        if (value.durationMinutes! <= window) {
                          setState(() => draft = value);
                        }
                      },
                      onHorizontalDragEnd: (_) {
                        final next = draft;
                        setState(() => draft = null);
                        if (next != null) commit(next);
                      },
                      onHorizontalDragCancel:
                          () => setState(() => draft = null),
                      onTap: widget.onEdit,
                      child: SizedBox(
                        height: 61,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Positioned.fill(
                              bottom: 21,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: p.control,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                              ),
                            ),
                            for (
                              int i = 0;
                              i <= window;
                              i += window > 480 ? 60 : 15
                            ) ...[
                              Positioned(
                                left: i * unit,
                                bottom: 21,
                                child: ColoredBox(
                                  color: p.outline.withValues(alpha: .45),
                                  child: SizedBox(
                                    width: 1,
                                    height: i % 60 == 0 ? 40 : 8,
                                  ),
                                ),
                              ),
                              if (i %
                                      (60 *
                                          math.max(
                                            1,
                                            (window / 60 * 34 / w).ceil(),
                                          )) ==
                                  0)
                                Positioned(
                                  left: i * unit - 12,
                                  top: 41,
                                  width: 24,
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: Text(
                                      calendarTime(from + i).substring(0, 2),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: p.muted,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                            Positioned(
                              left: x,
                              top: 0,
                              height: 40,
                              width: width,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: p.accent,
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Stack(
                                  children: [
                                    if (width > 50)
                                      Center(
                                        child: Icon(
                                          Icons.swap_horiz,
                                          color: p.open,
                                          size: 20,
                                        ),
                                      ),
                                    for (final left in [true, false])
                                      Align(
                                        alignment: Alignment(
                                          left ? -.83 : .83,
                                          0,
                                        ),
                                        child: Container(
                                          width: 3,
                                          height: 16,
                                          decoration: BoxDecoration(
                                            color: p.open,
                                            borderRadius: BorderRadius.circular(
                                              3,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
