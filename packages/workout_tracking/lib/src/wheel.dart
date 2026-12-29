part of '../workout_tracking.dart';

const _night = Color(0xff191925),
    _lime = Color(0xffd7fd67),
    _lavender = Color(0xffc7c5d8),
    _edge = Color(0xff393946);
const _panel = Color(0xff2a293c);
const _sectorColors = [Color(0xff393750), Color(0xff454361), Color(0xff565375)];
double _rotation(int count) => count == 4 ? math.pi / 4 : 0;
Offset _point(double angle, double r) =>
    Offset(math.sin(angle) * r, -math.cos(angle) * r);

class _WheelFace extends CustomPainter {
  const _WheelFace(this.levels, this.selected);
  final List<int> levels;
  final int selected;
  int get n => levels.length;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 320);
    final brush = Paint();
    for (int i = 0; i < 100; i++) {
      final a = i * math.pi / 50;
      brush.color =
          i % 5 == 0 ? const Color(0xffaaa8c4) : const Color(0xff65657a);
      brush.strokeWidth = 1.3;
      canvas.drawLine(_point(a, i % 5 == 0 ? 148 : 152), _point(a, 155), brush);
    }
    final step = math.pi * 2 / n;
    brush.style = PaintingStyle.stroke;
    for (int i = 0; i < n; i++) {
      final a = _rotation(n) + step * (i - .5) - math.pi / 2;
      final gap = n == 1 ? 0.0 : .012;
      final level = levels[i];
      final outer = level < 0 ? 134.0 : 134.0 + level * 5.5;
      brush
        ..color = level < 0 ? const Color(0xff2b2a3c) : _sectorColors[level]
        ..strokeWidth = outer - 76;
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: (outer + 76) / 2),
        a + gap,
        step - gap * 2,
        false,
        brush,
      );
      if (level == 2) {
        brush
          ..color = const Color(0xffb7cc76)
          ..strokeWidth = 1.6;
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: outer - 1),
          a + gap * 2,
          step - gap * 4,
          false,
          brush,
        );
      }
      brush
        ..color = i == selected ? _lime : const Color(0xff65657a)
        ..strokeWidth = 1.5;
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: 73),
        a + gap * 2,
        step - gap * 4,
        false,
        brush,
      );
    }
  }

  @override
  bool shouldRepaint(_WheelFace old) =>
      old.selected != selected ||
      old.n != n ||
      Iterable<int>.generate(n).any((i) => levels[i] != old.levels[i]);
}

class _Wheel extends StatelessWidget {
  const _Wheel({
    required this.items,
    required this.selected,
    required this.onTap,
    required this.center,
    this.back,
  });
  final List<({String key, String name, String value, int? rank})> items;
  final String selected;
  final ValueChanged<String> onTap;
  final Widget center;
  final VoidCallback? back;

  @override
  Widget build(BuildContext context) {
    final n = items.length;
    final known = items.map((e) => e.rank).whereType<int>().toList()..sort();
    final levels = [
      for (final item in items)
        item.rank == null
            ? -1
            : known.first == known.last
            ? 1
            : item.rank == known.last
            ? 2
            : item.rank == known.first
            ? 0
            : 1,
    ];
    final index = items.indexWhere((e) => e.key == selected);
    final diameter = math.min(292.0, MediaQuery.sizeOf(context).height * .342);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: math.max(238, diameter)),
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (c, box) {
              final size = box.maxWidth;
              final radius = size / 2;
              final step = 2 * math.pi / n;
              void tap(TapUpDetails event) {
                final p = event.localPosition - Offset(radius, radius);
                final r = p.distance * 320 / size;
                if (r < 74) {
                  back?.call();
                  return;
                }
                if (r > 153) return;
                final angle = math.atan2(p.dx, -p.dy) - _rotation(n);
                onTap(items[(angle / step).round() % n].key);
              }

              Widget label(int i) {
                final item = items[i];
                final pos = _point(
                  n == 3 && i != 0
                      ? (i == 1 ? 138 : 222) * math.pi / 180
                      : _rotation(n) + i * step,
                  (105 + math.max(0, levels[i]) * 2.75) * size / 320,
                );
                final width =
                    size *
                    (n == 2 || n == 1 || i == 0 && n == 3
                        ? 0.42
                        : n == 4
                        ? 0.265
                        : n == 3
                        ? 0.25
                        : .208);
                final ink = levels[i] < 0 ? _lavender : Colors.white;
                final name =
                    n == 4 ? item.name.replaceFirst(' ', '\n') : item.name;
                return Positioned(
                  left: radius + pos.dx - width / 2,
                  top: radius + pos.dy - 23,
                  width: width,
                  height: 46,
                  child: Semantics(
                    button: true,
                    selected: i == index,
                    label: '${item.name}, ${item.value}',
                    onTap: () => onTap(item.key),
                    child: ExcludeSemantics(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              name,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                height: 1.04,
                                fontSize: n <= 2 ? 15 : 13,
                                fontWeight: FontWeight.w700,
                                color: ink,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              item.value,
                              style: TextStyle(
                                height: 1,
                                fontSize: 12,
                                color: ink,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }

              return GestureDetector(
                onTapUp: tap,
                excludeFromSemantics: true,
                behavior: HitTestBehavior.opaque,
                child: CustomPaint(
                  painter: _WheelFace(levels, index),
                  child: Stack(
                    children: [
                      for (int i = 0; i < n; i++) label(i),
                      Center(
                        child: SizedBox.square(
                          dimension: size * .431,
                          child:
                              back == null
                                  ? center
                                  : Material(
                                    color: _panel,
                                    shape: const CircleBorder(
                                      side: BorderSide(
                                        color: Color(0xff55516a),
                                      ),
                                    ),
                                    child: InkWell(
                                      customBorder: const CircleBorder(),
                                      onTap: back,
                                      child: Padding(
                                        padding: const EdgeInsets.all(9),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              center,
                                              const SizedBox(height: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 10,
                                                      vertical: 5,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: _lime,
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                                child: const Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: [
                                                    Icon(
                                                      Icons.arrow_back_rounded,
                                                      color: _night,
                                                      size: 16,
                                                    ),
                                                    SizedBox(width: 4),
                                                    Text(
                                                      'Zurück',
                                                      style: TextStyle(
                                                        color: _night,
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.bold,
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
