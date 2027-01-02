import 'dart:async';
import 'package:flutter/gestures.dart';
import 'package:momentum/features/aufgaben/presentation/widgets/minimal_checklist_theme.dart';
import 'calendar_time_controls.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../data/calendar_clock.dart';
import '../data/calendar_planning.dart';
import '../data/calendar_projection.dart';
import 'calendar_status_label.dart';
import 'calendar_planning_field.dart';

typedef CalendarChange =
    Future<void> Function(CalendarOccurrence, DateTime, CalendarPlanning);

/// Greedy overlap lanes; one common lane count per connected overlap group.
Map<CalendarOccurrence, (int, int)> calendarLanes(
  List<CalendarOccurrence> input,
) {
  final items = [...input]
    ..sort((a, b) => a.visibleStart!.compareTo(b.visibleStart!));
  final result = <CalendarOccurrence, (int, int)>{};
  var group = <CalendarOccurrence>[];
  var groupEnd = -1;
  void flush() {
    final ends = <int>[];
    final lanes = <CalendarOccurrence, int>{};
    for (final item in group) {
      var lane = ends.indexWhere((end) => end <= item.visibleStart!);
      if (lane < 0) {
        lane = ends.length;
        ends.add(0);
      }
      ends[lane] = item.visibleStart! + item.planning.durationMinutes!;
      lanes[item] = lane;
    }
    for (final item in group) {
      result[item] = (lanes[item]!, ends.length);
    }
  }

  for (final item in items) {
    if (item.visibleStart! >= groupEnd) {
      flush();
      group = [];
      groupEnd = -1;
    }
    group.add(item);
    groupEnd = math.max(
      groupEnd,
      item.visibleStart! + item.planning.durationMinutes!,
    );
  }
  flush();
  return result;
}

typedef _Preview =
    ({CalendarOccurrence? item, DateTime day, CalendarPlanning plan});

class CalendarTimeline extends StatefulWidget {
  const CalendarTimeline({
    super.key,
    required this.start,
    required this.days,
    required this.range,
    required this.onDetails,
    required this.onChange,
    this.focused,
    this.now,
    this.onCreate,
    this.onDay,
    this.onUntimed,
  });
  final DateTime start;
  final int days;
  final CalendarRange range;
  final ValueChanged<CalendarOccurrence> onDetails;
  final CalendarChange onChange;
  final CalendarOccurrence? focused;
  final DateTime Function()? now;
  final void Function(DateTime, int, [int?])? onCreate;

  final ValueChanged<DateTime>? onDay;
  final void Function(DateTime, List<CalendarOccurrence>)? onUntimed;

  @override
  State<CalendarTimeline> createState() => _TimelineState();
}

class _TimelineState extends State<CalendarTimeline> {
  static const short = ['Mo', 'Di', 'Mi', 'Do', 'Fr', 'Sa', 'So'];
  final preview = ValueNotifier<_Preview?>(null);
  final vertical = ScrollController();
  final horizontal = ScrollController();
  double anchor = 0;
  int? drawingFrom;
  void drawSlot(DateTime day, double y) {
    final origin = drawingFrom;
    if (origin == null) return;
    final end = snapMinutes(y / unit).clamp(0, 1440);
    preview.value = (
      day: day,
      item: null,
      plan: CalendarPlanning(
        startMinute: math.min(origin, end),
        durationMinutes: math.max(15, (end - origin).abs()),
      ),
    );
  }

  void finishSlot() {
    final slot = preview.value;
    drawingFrom = null;
    clear();
    if (slot != null && slot.item == null) {
      widget.onCreate?.call(
        slot.day,
        slot.plan.startMinute!,
        slot.plan.durationMinutes,
      );
    }
  }

  double get unit => widget.days == 1 ? 1.46 : 1.10;
  DateTime get now => widget.now?.call() ?? DateTime.now();
  Timer? ticker;
  @override
  void initState() {
    super.initState();
    ticker = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !vertical.hasClients) return;
      final earliest = widget.range.occurrences
          .where(
            (e) =>
                e.visibleStart != null &&
                !e.day!.isBefore(widget.start) &&
                e.day!.isBefore(calendarAddDays(widget.start, widget.days)),
          )
          .map((e) => e.visibleStart!)
          .fold<int>(1440, math.min);
      final minute =
          calendarDay(now) == widget.start ? now.hour * 60 + now.minute : 480;
      final initial =
          earliest == 1440
              ? minute - 45
              : math.min(
                earliest - 20,
                minute < 480 && minute > 240 ? minute - 15 : 460,
              );
      final focus = widget.focused?.visibleStart;
      vertical.jumpTo(
        ((focus == null ? initial : focus - 45) * unit).clamp(
          0,
          vertical.position.maxScrollExtent,
        ),
      );
      if (horizontal.hasClients && widget.days == 7) {
        final diff = calendarDaysBetween(widget.start, calendarDay(now));
        if (diff > 1 && diff < 7) {
          horizontal.jumpTo(
            (horizontal.position.maxScrollExtent * (diff - 1) / 4).clamp(
              0,
              horizontal.position.maxScrollExtent,
            ),
          );
        }
      }
    });
  }

  @override
  void didUpdateWidget(CalendarTimeline old) {
    super.didUpdateWidget(old);
    final item = widget.focused;
    if (item == null || old.focused == item) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !vertical.hasClients || widget.focused != item) return;
      final y = item.visibleStart! * unit;
      final bottom = y + item.planning.durationMinutes! * unit;
      final height = vertical.position.viewportDimension;
      if (y < vertical.offset || bottom > vertical.offset + height) {
        final target =
            (y < vertical.offset || bottom - y > height)
                ? y - 18
                : bottom - height + 18;
        vertical.jumpTo(target.clamp(0, vertical.position.maxScrollExtent));
      }
    });
  }

  @override
  void dispose() {
    ticker?.cancel();
    preview.dispose();
    vertical.dispose();
    horizontal.dispose();
    super.dispose();
  }

  MinimalChecklistColors get p => MinimalChecklistColors.of(context);
  void clear() {
    if (mounted) preview.value = null;
  }

  Future<void> drop(CalendarOccurrence e, DateTime d, int? t) async {
    clear();
    if (!e.canMove) return;
    final length = e.planning.durationMinutes ?? (t == null ? null : 30);
    await widget.onChange(
      e,
      d,
      CalendarPlanning(startMinute: t, durationMinutes: length),
    );
  }

  Widget drag(CalendarOccurrence e, Widget child) {
    if (!e.canMove) return child;
    return Listener(
      onPointerDown:
          (d) => anchor = e.visibleStart == null ? 0 : d.localPosition.dy,
      // Claim a drag before the surrounding vertical and horizontal scroll views.
      // Taps still go to the block, and blank grid space remains scrollable.
      child: Draggable<CalendarOccurrence>(
        data: e,
        affinity: e.visibleStart == null ? Axis.vertical : null,
        maxSimultaneousDrags: 1,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        onDragEnd: (_) => clear(),
        feedback: Transform.translate(
          offset: const Offset(-85, -64),
          child: Material(
            elevation: 4,
            color: p.accent,
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              width: 170,
              child: Padding(
                padding: const EdgeInsets.all(8),
                child: ValueListenableBuilder<_Preview?>(
                  valueListenable: preview,
                  builder:
                      (context, v, _) => Text(
                        v == null
                            ? e.task.name
                            : '${short[v.day.weekday - 1]} ${v.day.day}. · ${timeSpan(v.plan)}${hasConflict(widget.range.occurrences, v.day, v.plan, e.task.id) ? '\nÜberschneidung' : ''}',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: p.open,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                ),
              ),
            ),
          ),
        ),
        childWhenDragging: Opacity(opacity: .28, child: child),
        child: child,
      ),
    );
  }

  Widget target(DateTime d, Widget child, {bool untime = false}) =>
      DragTarget<CalendarOccurrence>(
        onWillAcceptWithDetails: (details) => accepts(details.data, d),
        onMove:
            (details) =>
                preview.value = (
                  item: details.data,
                  day: d,
                  plan:
                      untime
                          ? CalendarPlanning(
                            durationMinutes:
                                details.data.planning.durationMinutes,
                          )
                          : details.data.planning,
                ),
        onLeave: (_) => clear(),
        onAcceptWithDetails:
            (a) => drop(a.data, d, untime ? null : a.data.planning.startMinute),
        builder:
            (_, c, _) => ColoredBox(
              color: c.isEmpty ? Colors.transparent : p.recorded,
              child: child,
            ),
      );
  Widget dateCell(DateTime d) {
    final today = d == calendarDay(now),
        active = widget.days == 1 ? d == widget.start : today;
    final entries = widget.range.onDay(d);
    final unknown = widget.range.unknown.where((e) => e.earliest == d).length;
    return target(
      d,
      InkWell(
        onTap: () => widget.onDay?.call(d),
        child: Semantics(
          label: '${d.day}.${d.month}., ${entries.length} Termine',
          child: SizedBox(
            height: math.max(
              66.0,
              47 + MediaQuery.textScalerOf(context).scale(12) * 1.5,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    short[d.weekday - 1],
                    style: TextStyle(
                      color: active ? p.accent : p.muted,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: active ? p.accent : null,
                    border: today ? Border.all(color: p.accent) : null,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${d.day}',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: active ? p.open : p.text,
                      ),
                    ),
                  ),
                ),
                SizedBox(
                  height: 12,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (widget.range.timeOff.label(d) != null)
                          Icon(Icons.pause, size: 13, color: p.accent),
                        for (final e in entries.take(3))
                          Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(
                              color: eventColor(e),
                              shape: BoxShape.circle,
                            ),
                          ),
                        if (unknown > 0)
                          Text(
                            '+$unknown?',
                            style: TextStyle(fontSize: 10, color: p.muted),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget untimed(DateTime d) {
    final items =
        widget.range.onDay(d).where((e) => e.visibleStart == null).toList();
    void open() => widget.onUntimed?.call(d, items);
    if (widget.days != 1) {
      return target(
        d,
        InkWell(
          onTap: open,
          child: SizedBox(
            height: 44,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  '${items.length} ohne Zeit',
                  style: TextStyle(color: p.muted, fontSize: 12),
                ),
              ),
            ),
          ),
        ),
        untime: true,
      );
    }
    final openItems =
        items
            .where((e) => e.entry == null || e.entry!.status == 'pending')
            .toList();
    final count = openItems.length;
    return target(
      d,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: open,
            child: SizedBox(
              height: 40,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '$count ${count == 1 ? "Aufgabe" : "Aufgaben"} ohne Startzeit',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: p.text,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    if (items.length != count)
                      Text(
                        'Alle (${items.length})',
                        style: TextStyle(color: p.muted),
                      ),
                    Icon(Icons.expand_more, color: p.muted),
                  ],
                ),
              ),
            ),
          ),
          if (count > 0)
            SizedBox(
              height: 52,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                itemCount: count,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, index) {
                  final item = openItems[index];
                  final duration = item.planning.durationMinutes;
                  return drag(
                    item,
                    Material(
                      color: p.recorded,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => widget.onDetails(item),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 44,
                              height: 46,
                              child: Icon(
                                item.deviceEvent != null
                                    ? Icons.calendar_today_outlined
                                    : item.canMove
                                    ? Icons.drag_indicator
                                    : Icons.lock_outline,
                                semanticLabel:
                                    item.canMove
                                        ? 'Auf die Uhrzeit ziehen'
                                        : item.lockReason,
                                color: eventColor(item),
                                size: 20,
                              ),
                            ),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 175),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 1,
                                    style: TextStyle(
                                      color: p.text,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (MediaQuery.textScalerOf(
                                        context,
                                      ).scale(12) <=
                                      16)
                                    Text(
                                      item.deviceEvent?.allDay == true
                                          ? 'Ganztägig'
                                          : duration == null
                                          ? (item.canMove
                                              ? '30 Min. anpassbar'
                                              : 'Ohne Dauer')
                                          : '$duration Min.',
                                      style: TextStyle(
                                        color: p.muted,
                                        fontSize: 11,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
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
      untime: true,
    );
  }

  bool accepts(CalendarOccurrence e, DateTime day) =>
      e.canMove && (e.currentTask.recurrence == 'none' || day == e.day);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final single = widget.days == 1;
      final gutter = single ? 54.0 : 44.0;
      final width = math.max(
        widget.days == 7 ? 106.0 : 70.0,
        (c.maxWidth - gutter - 6) / widget.days,
      );
      final start = widget.start;
      final clock = now;
      final minute = clock.hour * 60 + clock.minute;
      final showNow =
          calendarDaysBetween(start, calendarDay(clock)) >= 0 &&
          calendarDaysBetween(start, calendarDay(clock)) < widget.days;
      final nowColor =
          p.dark ? const Color(0xffff9a8b) : const Color(0xffbb382d);
      final header = Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (single)
            Row(
              children: [
                for (int i = 1; i <= 7; i++)
                  Expanded(
                    child: dateCell(calendarAddDays(start, i - start.weekday)),
                  ),
              ],
            )
          else
            Row(
              children: [
                SizedBox(width: gutter),
                for (int i = 0; i < widget.days; i++)
                  SizedBox(
                    width: width,
                    child: dateCell(calendarAddDays(start, i)),
                  ),
              ],
            ),
          Divider(height: 1, color: p.line),
          if (single)
            untimed(start)
          else
            Row(
              children: [
                SizedBox(width: gutter),
                for (int i = 0; i < widget.days; i++)
                  SizedBox(
                    width: width,
                    child: untimed(calendarAddDays(start, i)),
                  ),
              ],
            ),
          Divider(height: 1, color: p.line),
        ],
      );
      return SingleChildScrollView(
        controller: horizontal,
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: gutter + width * widget.days + 6,
          child: Column(
            children: [
              if (c.maxHeight > 240) header,
              Expanded(
                child: SingleChildScrollView(
                  controller: vertical,
                  child: Column(
                    children: [
                      if (c.maxHeight <= 240) header,
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: gutter,
                            height: 1440 * unit,
                            child: Stack(
                              children: [
                                for (int h = 0; h < 24; h++)
                                  if (!showNow ||
                                      (minute - 60 * h).abs() * unit > 14)
                                    Positioned(
                                      top: math.max(0, h * 60 * unit - 8),
                                      left: 0,
                                      right: 4,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          calendarTime(h * 60),
                                          style: TextStyle(
                                            color: p.muted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ),
                                if (showNow)
                                  Positioned(
                                    top: (minute * unit - 8).clamp(
                                      0,
                                      1440 * unit - 18,
                                    ),
                                    left: 0,
                                    right: 4,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        calendarTime(minute),
                                        style: TextStyle(
                                          color: nowColor,
                                          fontSize: 12,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          for (int i = 0; i < widget.days; i++)
                            column(
                              calendarAddDays(start, i),
                              width,
                              minute,
                              nowColor,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
  Widget column(DateTime d, double width, int minute, Color nowColor) {
    final events =
        widget.range.onDay(d).where((e) => e.visibleStart != null).toList();
    final lanes = calendarLanes(events);
    return SizedBox(
      width: width,
      height: 1440 * unit,
      child: Builder(
        builder: (ctx) {
          int position(DragTargetDetails<CalendarOccurrence> a) {
            final y =
                (ctx.findRenderObject()! as RenderBox)
                    .globalToLocal(a.offset)
                    .dy -
                anchor;
            return snapMinutes(
              y / unit,
            ).clamp(0, 1440 - (a.data.planning.durationMinutes ?? 30));
          }

          return DragTarget<CalendarOccurrence>(
            onWillAcceptWithDetails: (a) => accepts(a.data, d),
            onMove:
                (a) =>
                    preview.value = (
                      item: a.data,
                      day: d,
                      plan: CalendarPlanning(
                        startMinute: position(a),
                        durationMinutes: a.data.planning.durationMinutes ?? 30,
                      ),
                    ),
            onLeave: (_) => clear(),
            onAcceptWithDetails: (a) => drop(a.data, d, position(a)),
            builder:
                (context, _, _) => Stack(
                  children: [
                    Positioned.fill(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onLongPressStart: (a) {
                          drawingFrom = snapMinutes(
                            a.localPosition.dy / unit,
                          ).clamp(0, 1425);
                          drawSlot(d, a.localPosition.dy);
                        },
                        onLongPressMoveUpdate:
                            (a) => drawSlot(d, a.localPosition.dy),
                        onLongPressEnd: (_) => finishSlot(),
                        onLongPressCancel: () {
                          if (drawingFrom != null) {
                            drawingFrom = null;
                            clear();
                          }
                        },
                        onTapUp:
                            (a) => widget.onCreate?.call(
                              d,
                              snapMinutes(
                                a.localPosition.dy / unit,
                              ).clamp(0, 1425),
                            ),
                        child: CustomPaint(
                          painter: _Hours(unit, p.line, widget.days > 1),
                        ),
                      ),
                    ),
                    for (final e in events) block(e, width, lanes[e]!),
                    if (calendarDay(now) == d)
                      Positioned(
                        top: minute * unit - 3,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                          child: Row(
                            children: [
                              Icon(Icons.circle, color: nowColor, size: 7),
                              Expanded(
                                child: ColoredBox(
                                  color: nowColor,
                                  child: const SizedBox(height: 1.5),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: ValueListenableBuilder<_Preview?>(
                          valueListenable: preview,
                          builder: (context, v, _) {
                            if (v == null ||
                                v.day != d ||
                                v.plan.startMinute == null) {
                              return const SizedBox.shrink();
                            }
                            final conflict = hasConflict(
                              widget.range.occurrences,
                              d,
                              v.plan,
                              v.item?.task.id,
                            );
                            final color =
                                conflict ? p.failureOutline : p.accent;
                            return Stack(
                              children: [
                                Positioned(
                                  top: v.plan.startMinute! * unit,
                                  left: 2,
                                  right: 2,
                                  height: v.plan.durationMinutes! * unit,
                                  child: Container(
                                    decoration: BoxDecoration(
                                      color: Color.alphaBlend(
                                        color.withValues(alpha: .16),
                                        p.open,
                                      ),
                                      border: Border.all(
                                        width: 2,
                                        color: color,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    alignment: Alignment.center,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        timeSpan(v.plan),
                                        style: TextStyle(
                                          color: color,
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
          );
        },
      ),
    );
  }

  Widget block(CalendarOccurrence e, double width, (int, int) lane) {
    final w = math.max(1.0, width / lane.$2 - 4);
    final h = math.max(12.0, e.planning.durationMinutes! * unit - 4);
    final selected = widget.focused == e;
    final dark = p.dark;
    final base = eventColor(e);
    final accent =
        Color.lerp(
          base,
          dark ? Colors.white : Colors.black,
          dark ? 0.44 : .26,
        )!;
    final bg =
        selected && dark
            ? accent
            : Color.alphaBlend(
              base.withValues(alpha: dark ? 0.32 : .16),
              p.open,
            );
    final ink =
        selected && dark
            ? Colors.black
            : Color.lerp(
              base,
              dark ? Colors.white : Colors.black,
              dark ? 0.75 : .54,
            )!;
    final short = w < 160;
    final font = short ? 12.5 : 15.0;
    final scaled = MediaQuery.textScalerOf(context).scale(font);
    final showTime = h > scaled * 2.7 && w > 55;
    final showHandle =
        e.canMove && (selected || widget.focused == null) && w >= 45 && h > 16;
    final status =
        e.deviceEvent?.calendar ?? calendarStatusLabel(e.entry?.status);
    final closed = e.entry != null && e.entry!.status != 'pending';
    final movable = e.canMove;
    final hint =
        closed
            ? status
            : [
              timeSpan(e.planning),
              if (w > 280 && scaled <= 17)
                durationText(e.planning.durationMinutes!),
            ].join('   ·   ');
    final name = Text(
      e.title,
      maxLines: h > scaled * 4.3 && (w > 115 || e.title.contains(' ')) ? 2 : 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: font,
        height: 1.12,
        fontWeight: FontWeight.bold,
        color: ink,
        decoration:
            e.entry?.status == 'success' ? TextDecoration.lineThrough : null,
      ),
    );
    final content = Material(
      color: bg,
      borderRadius: BorderRadius.circular(short ? 9 : 12),
      child: InkWell(
        onTap: () => widget.onDetails(e),
        child: Semantics(
          label:
              '${e.title}, ${timeSpan(e.planning)}, $status, ${e.deviceEvent != null
                  ? 'in Kalender-App öffnen'
                  : movable
                  ? 'verschiebbar'
                  : 'gesperrt'}',
          excludeSemantics: true,
          button: true,
          onTap: () => widget.onDetails(e),
          child: Container(
            alignment: Alignment.centerLeft,
            padding: EdgeInsets.symmetric(
              horizontal:
                  w > 225
                      ? 13
                      : w > 42
                      ? 6
                      : 1,
            ),
            decoration: BoxDecoration(
              border: selected ? Border.all(color: accent, width: 2) : null,
              borderRadius: BorderRadius.circular(short ? 9 : 12),
            ),
            child:
                w < 29
                    ? const SizedBox()
                    : Row(
                      children: [
                        if (e.deviceEvent != null && w > 28) ...[
                          Icon(
                            Icons.calendar_today_outlined,
                            size: w < 60 ? 12 : 16,
                            color: ink,
                          ),
                          const SizedBox(width: 3),
                        ] else if (w > 245 && h >= 32) ...[
                          Icon(
                            e.task.taskType == 'habit'
                                ? Icons.repeat
                                : Icons.description_outlined,
                            color: ink,
                            size: 21,
                          ),
                          const SizedBox(width: 10),
                        ],
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Flexible(child: name),
                              if (showTime) ...[
                                const SizedBox(height: 3),
                                Text(
                                  short && !closed
                                      ? calendarTime(e.visibleStart!)
                                      : hint,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: short ? 11 : 13,
                                    height: 1.1,
                                    color: ink,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (!short && h > 28)
                          Icon(
                            e.deviceEvent != null
                                ? Icons.open_in_new
                                : movable
                                ? Icons.drag_indicator
                                : Icons.lock_outline,
                            color: ink,
                            size: 17,
                          ),
                      ],
                    ),
          ),
        ),
      ),
    );
    return Positioned(
      top: e.visibleStart! * unit + 1,
      left: lane.$1 * width / lane.$2 + 2,
      width: w,
      height: h,
      child: Stack(
        children: [
          Positioned.fill(child: drag(e, content)),
          if (short && w >= 60 && h > 32 && !movable && e.deviceEvent == null)
            Positioned(
              right: 4,
              bottom: 3,
              child: IgnorePointer(
                child: Icon(Icons.lock_outline, size: 13, color: ink),
              ),
            ),
          if (showHandle) ...[
            if (selected) grip(e, true, accent, w, h),
            grip(e, false, accent, w, h),
          ],
        ],
      ),
    );
  }

  Widget grip(CalendarOccurrence e, bool top, Color color, double w, double h) {
    final size = math.min(w * .32, 41.0);
    return Positioned(
      left: top ? 0 : null,
      right: top ? null : 0,
      top: top ? 0 : null,
      bottom: top ? null : 0,
      width: size,
      // Leave the move indicator in the middle usable on short blocks.
      height: math.min(26, h * .4),
      child: _Resize(
        top: top,
        unit: unit,
        item: e,
        color: color,
        selected: widget.focused == e,
        update: (value) => preview.value = (item: e, day: e.day!, plan: value),
        end: (value) {
          clear();
          if (value != null &&
              (value.startMinute != e.planning.startMinute ||
                  value.durationMinutes != e.planning.durationMinutes)) {
            widget.onChange(e, e.day!, value);
          }
        },
      ),
    );
  }
}

class _Resize extends StatefulWidget {
  const _Resize({
    required this.item,
    required this.unit,
    required this.top,
    required this.color,
    required this.selected,
    required this.update,
    required this.end,
  });
  final CalendarOccurrence item;
  final double unit;
  final bool top, selected;
  final Color color;
  final ValueChanged<CalendarPlanning> update;
  final ValueChanged<CalendarPlanning?> end;
  @override
  State<_Resize> createState() => _ResizeState();
}

class _ResizeState extends State<_Resize> {
  double delta = 0;
  CalendarPlanning? next;
  @override
  Widget build(BuildContext context) => GestureDetector(
    key: ValueKey('${widget.top ? 'start' : 'end'}-${widget.item.task.id}'),
    behavior: HitTestBehavior.opaque,
    dragStartBehavior: DragStartBehavior.down,
    onVerticalDragStart: (_) {
      delta = 0;
      next = null;
    },
    onVerticalDragUpdate: (a) {
      delta += a.delta.dy;
      next = adjustBlock(
        widget.item.planning,
        widget.top ? TimeGrip.start : TimeGrip.end,
        snapMinutes(delta / widget.unit),
      );
      widget.update(next!);
    },
    onVerticalDragEnd: (_) => widget.end(next),
    onVerticalDragCancel: () => widget.end(null),
    child: Align(
      alignment: widget.top ? Alignment.topCenter : Alignment.bottomCenter,
      child:
          widget.selected
              ? Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: widget.color,
                  border: Border.all(
                    color: MinimalChecklistColors.of(context).open,
                    width: 2,
                  ),
                ),
              )
              : Icon(Icons.drag_handle, size: 15, color: widget.color),
    ),
  );
}

class _Hours extends CustomPainter {
  const _Hours(this.unit, this.color, this.divided);
  final double unit;
  final Color color;
  final bool divided;
  @override
  void paint(Canvas canvas, Size size) {
    final pen =
        Paint()
          ..color = color
          ..strokeWidth = .8;
    if (divided) canvas.drawLine(Offset.zero, Offset(0, size.height), pen);
    for (int i = 0; i < 24; i++) {
      final y = i * 60 * unit;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), pen);
      for (double x = 2; x < size.width; x += 9) {
        canvas.drawLine(
          Offset(x, y + 30 * unit),
          Offset(x + 3, y + 30 * unit),
          pen,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Hours old) =>
      unit != old.unit || color != old.color || divided != old.divided;
}
