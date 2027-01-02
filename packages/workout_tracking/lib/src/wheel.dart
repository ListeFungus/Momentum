part of '../workout_tracking.dart';

const _night = Color(0xff111413),
    _ink = Color(0xfff3f5ef),
    _muted = Color(0xffb1b8b2),
    _lime = Color(0xffcefc55),
    _onLime = Color(0xff18200d),
    _edge = Color(0xff343935);
const _display = TextStyle(
  fontFamily: 'packages/workout_tracking/BarlowCondensed',
  fontWeight: FontWeight.w700,
  color: _ink,
  height: 1,
);
// The Android renderer here needs the variable Manrope axis explicitly.
const _medium = [FontVariation('wght', 600)];
const _bold = [FontVariation('wght', 700)];
const _strong = [FontVariation('wght', 800)];
const _turn = 2 * math.pi;
const _degree = math.pi / 180;

// Clockwise from twelve o'clock. Hit testing and paint use the same 380-unit dial.
Offset _point(double angle, double r) =>
    Offset(math.sin(angle) * r, -math.cos(angle) * r);

typedef _Sector = ({String key, String name, String value, int? rank});

const _wheelLime = Color(0xffd2fa62);

class _WheelFace extends CustomPainter {
  const _WheelFace(this.sectors, this.focus, this.selected, this.shift);
  final List<_Sector> sectors;
  final int focus, selected;
  final double shift;

  Path _plate(double start, double end) {
    const inner = 73.0, outer = 153.0, corner = 4.0;
    const inset = corner / inner, outset = corner / outer;
    final path = Path();
    void line(double a, double r) {
      final p = _point(a, r);
      path.lineTo(p.dx, p.dy);
    }

    void curve(double a, double r, double b, double s) {
      final p = _point(a, r), q = _point(b, s);
      path.quadraticBezierTo(p.dx, p.dy, q.dx, q.dy);
    }

    final first = _point(start, inner + corner);
    path.moveTo(first.dx, first.dy);
    line(start, outer - corner);
    curve(start, outer, start + outset, outer);
    path.arcTo(
      Rect.fromCircle(center: Offset.zero, radius: outer),
      start + outset - math.pi / 2,
      end - start - 2 * outset,
      false,
    );
    curve(end, outer, end, outer - corner);
    line(end, inner + corner);
    curve(end, inner, end - inset, inner);
    path.arcTo(
      Rect.fromCircle(center: Offset.zero, radius: inner),
      end - inset - math.pi / 2,
      start - end + 2 * inset,
      false,
    );
    curve(start, inner, start, inner + corner);
    return path..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    final pen =
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .85
          ..color = const Color(0xff4e5852);
    canvas.drawCircle(Offset.zero, 156, pen);
    pen
      ..strokeWidth = 1
      ..color = const Color(0xff49564e);
    canvas.drawCircle(Offset.zero, 68, pen);
    void tick(double angle, double r, double end, Color color, double width) {
      pen
        ..color = color
        ..strokeWidth = width;
      canvas.drawLine(_point(angle, r), _point(angle, end), pen);
    }

    for (var i = 0; i < 120; i++) {
      final major = i % 5 == 0;
      tick(
        i * _turn / 120,
        major ? 176 : 180,
        186,
        major ? const Color(0xffa7b3a9) : const Color(0xff46554e),
        major ? 1.6 : 1,
      );
    }
    if (sectors.isEmpty) return;

    // Only the length of the graduations encodes rank. A missing observation
    // has no rank. Equal observations always receive the same length.
    final ranks = sectors.map((e) => e.rank).whereType<int>().toList()..sort();
    final step = _turn / sectors.length;
    final ticks = (step / (2.65 * _degree)).floor();
    final gap = (sectors.length == 1 ? .06 : .82) * _degree;
    for (final (i, sector) in sectors.indexed) {
      final rank = sector.rank;
      final scale =
          rank == null
              ? 0.0
              : ranks.first == ranks.last
              ? .5
              : ranks.first >= 0
              ? rank / ranks.last
              : (rank - ranks.first) / (ranks.last - ranks.first);
      final chosen = i == selected;
      final hint = selected < 0 && i == focus && rank != null;
      final lit = chosen || hint;
      final start = (i - .5) * step + gap, end = (i + .5) * step - gap;
      final offset = _point(i * step, shift);
      canvas.save();
      canvas.translate(offset.dx, offset.dy);
      final plate = _plate(start, end);
      pen
        ..style = PaintingStyle.fill
        ..color =
            chosen
                ? _wheelLime
                : hint
                ? const Color(0xff263620)
                : const Color(0xff1b221f);
      canvas.drawPath(plate, pen);
      pen
        ..style = PaintingStyle.stroke
        ..color = hint ? _wheelLime : const Color(0xff34423b)
        ..strokeWidth = lit ? 1.7 : .65;
      canvas.drawPath(plate, pen);
      if (lit) {
        pen
          ..color = _wheelLime
          ..strokeWidth = 2.2;
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: 70),
          start + 1.5 * _degree - math.pi / 2,
          end - start - 3 * _degree,
          false,
          pen,
        );
      }
      final color =
          lit
              ? _wheelLime
              : rank == null
              ? const Color(0xff374139)
              : const Color(0xff90a49a);
      for (var j = 0; j < ticks; j++) {
        tick(
          start +
              1.6 * _degree +
              j * (end - start - 3.2 * _degree) / (ticks - 1),
          160,
          163 + 10 * scale,
          color,
          2.45,
        );
      }
      canvas.restore();
    }
    // A check at the inner edge marks a deliberate selection even when no
    // value is known. A ranking hint only receives an outline.
    if (selected >= 0) {
      final mark = _point(selected * step, 74 + shift);
      pen
        ..color = _wheelLime
        ..style = PaintingStyle.fill;
      canvas.drawCircle(mark, 8.5, pen);
      pen
        ..color = _night
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7;
      canvas.drawCircle(mark, 8.5, pen);
      pen
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 1.9;
      canvas.drawPath(
        Path()
          ..moveTo(mark.dx - 3.3, mark.dy)
          ..relativeLineTo(2.2, 2.2)
          ..relativeLineTo(4.5, -4.5),
        pen,
      );
    }
  }

  @override
  bool shouldRepaint(_WheelFace old) =>
      old.shift != shift ||
      old.focus != focus ||
      old.selected != selected ||
      old.sectors.length != sectors.length ||
      sectors.indexed.any((e) => old.sectors[e.$1].rank != e.$2.rank);
}

class _Wheel extends StatefulWidget {
  const _Wheel({
    required this.items,
    required this.focus,
    required this.selected,
    required this.onTap,
    required this.center,
    required this.onCenter,
    required this.centerHint,
    required this.ring,
    required this.depth,
    required this.counts,
  });
  final List<_Sector> items;
  final String? focus;
  final String selected, centerHint, ring;
  final int depth;
  final bool counts;
  final ValueChanged<String> onTap;
  final Widget center;
  final VoidCallback onCenter;
  @override
  State<_Wheel> createState() => _WheelState();
}

class _WheelState extends State<_Wheel> with SingleTickerProviderStateMixin {
  late final _animation = AnimationController(vsync: this, value: 1);
  int direction = 0;

  @override
  void didUpdateWidget(_Wheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ring != oldWidget.ring) {
      direction = widget.depth < oldWidget.depth ? -1 : 1;
    } else if (widget.selected != oldWidget.selected ||
        widget.counts != oldWidget.counts) {
      direction = 0;
    } else {
      return;
    }
    _animation.duration = Duration(milliseconds: direction == 0 ? 105 : 210);
    _animation.forward(from: 0);
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  void _tap(TapUpDetails event) {
    final p = event.localPosition - const Offset(190, 190);
    if (widget.items.isEmpty || p.distance <= 68) {
      widget.onCenter();
    } else if (p.distance <= 187) {
      final n = widget.items.length;
      final angle = math.atan2(p.dx, -p.dy);
      widget.onTap(widget.items[(angle * n / _turn).round() % n].key);
    }
  }

  // Available horizontal space within a wedge depends on its angle.
  static const _widths = <int, List<double>>{
    3: [128, 89, 89],
    4: [122, 70, 122, 70],
    5: [112, 73, 82, 82, 73],
    6: [102, 77, 77, 102, 77, 77],
    7: [86, 66, 68, 66, 66, 68, 66],
    8: [80, 65, 68, 65, 80, 65, 68, 65],
    9: [72, 60, 65, 60, 62, 62, 60, 65, 60],
  };

  Widget _label(int i, double shift) {
    final n = widget.items.length, item = widget.items[i];
    final selected = item.key == widget.selected;
    final hint =
        widget.selected.isEmpty &&
        item.key == widget.focus &&
        item.rank != null;
    final width = _widths[n]?[i] ?? 136;
    final radius = n <= 2 ? 113.0 : 114.0;
    final p = _point(i * _turn / n, radius + shift);
    final title = _wrap(item.name, width);
    final tall = title.contains('\n');
    return Positioned(
      left: 190 + p.dx - width / 2,
      top: 190 + p.dy - 25,
      width: width,
      height: 50,
      child: Semantics(
        key: ValueKey('compass.segment.${item.key}'),
        button: true,
        excludeSemantics: true,
        selected: selected,
        label: compassCatalog.name(item.key),
        value:
            item.value == '–'
                ? 'Keine Angabe'
                : item.value.replaceAll('\n', ', '),
        onTap: () => widget.onTap(item.key),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Keep the metric legible even for long anatomical names.
                // Full names remain accessible by semantics and comparison.
                SizedBox(
                  width: width,
                  height:
                      tall
                          ? 28
                          : n > 6
                          ? 16
                          : 18,
                  child: FittedBox(
                    fit: BoxFit.fill,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minWidth: width),
                      child: Text(
                        title,
                        textAlign: TextAlign.center,
                        softWrap: false,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: _display.copyWith(
                          color:
                              selected
                                  ? _onLime
                                  : hint
                                  ? _wheelLime
                                  : const Color(0xfffcfff8),
                          fontSize:
                              tall
                                  ? 13
                                  : n > 6
                                  ? 15.6
                                  : 17.2,
                          height: 1.06,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  item.value,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    height: 1.14,
                    fontSize: 12.8,
                    color:
                        selected
                            ? _onLime
                            : hint
                            ? _wheelLime
                            : const Color(0xffc3cabe),
                    fontVariations: _bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _wrap(String label, double width) {
    final title = label.toUpperCase();
    if (title.length <= width / 7.3) return title;
    final parts = title.split(' ');
    if (parts.length == 1) return title;
    var at = 1;
    for (var i = 2; i < parts.length; i++) {
      if ((parts.take(i).join(' ').length - title.length / 2).abs() <
          (parts.take(at).join(' ').length - title.length / 2).abs()) {
        at = i;
      }
    }
    return '${parts.take(at).join(' ')}\n${parts.skip(at).join(' ')}';
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.disableAnimationsOf(context);
    final focus = widget.items.indexWhere((e) => e.key == widget.focus);
    final selected = widget.items.indexWhere((e) => e.key == widget.selected);
    return Center(
      child: SizedBox.square(
        dimension: 380,
        child: FittedBox(
          child: SizedBox.square(
            dimension: 380,
            child: GestureDetector(
              excludeFromSemantics: true,
              behavior: HitTestBehavior.opaque,
              onTapUp: _tap,
              child: AnimatedBuilder(
                animation: _animation,
                builder: (context, center) {
                  final t =
                      reduce
                          ? 1.0
                          : const Cubic(
                            .16,
                            .76,
                            .27,
                            1,
                          ).transform(_animation.value);
                  final shift = direction * (t - 1) * 9;
                  return Opacity(
                    opacity: 1 - (direction == 0 ? .19 : .82) * (1 - t),
                    child: CustomPaint(
                      painter: _WheelFace(widget.items, focus, selected, shift),
                      child: Stack(
                        children: [
                          for (var i = 0; i < widget.items.length; i++)
                            _label(i, shift),
                          Center(child: center),
                        ],
                      ),
                    ),
                  );
                },
                child: Semantics(
                  key: const ValueKey('compass.center'),
                  button: true,
                  hint: widget.centerHint,
                  onTap: widget.onCenter,
                  child: SizedBox.square(
                    dimension: 112,
                    child: Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: widget.center,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
