import 'dart:async';
import 'package:flutter/material.dart';
import 'src/model.dart';
export 'src/model.dart';
part 'src/overview.dart';
part 'src/exercises.dart';
part 'src/movement_picker.dart';
part 'src/session.dart';
part 'src/backup.dart';

extension _Styles on BuildContext {
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get fonts => Theme.of(this).textTheme;
}

const _insets = EdgeInsets.fromLTRB(20, 12, 20, 24);
const _gap = SizedBox(height: 16);
const _sm = SizedBox(height: 8);
Widget _narrow(Widget child) => Align(
  alignment: Alignment.topCenter,
  child: ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 680),
    child: child,
  ),
);
Widget _footer(Widget child) => Padding(
  padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
  child: SizedBox(width: double.infinity, child: child),
);
Widget _title(BuildContext context, String label) => Padding(
  padding: const EdgeInsets.only(top: 18, bottom: 10),
  child: Text(label, style: context.fonts.titleMedium),
);
Widget _detail(BuildContext context, String label) => Text(
  label,
  style: context.fonts.bodyMedium?.copyWith(
    color: context.colors.onSurfaceVariant,
    height: 1.45,
  ),
);
String _date(BuildContext context, String day) =>
    MaterialLocalizations.of(context).formatMediumDate(DateTime.parse(day));
String _age(String day, DateTime now) {
  final age = ageOf(day, now);
  return switch (age) {
    0 => 'Heute',
    1 => 'Gestern',
    < 0 => 'Datum prüfen',
    _ => 'Vor $age Tagen',
  };
}

void _message(BuildContext context, String text, {VoidCallback? undo}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(text),
        action:
            undo == null
                ? null
                : SnackBarAction(label: 'Rückgängig', onPressed: undo),
      ),
    );
}

bool _persist(BuildContext context, VoidCallback change) {
  try {
    change();
    return true;
  } catch (_) {
    _message(
      context,
      'Speichern fehlgeschlagen. Prüfe den freien Speicher und versuche es erneut.',
    );
    return false;
  }
}

Future<T?> _open<T>(BuildContext context, Widget screen) =>
    Navigator.push<T>(context, MaterialPageRoute<T>(builder: (_) => screen));
Future<bool> _ask(
  BuildContext context,
  String title,
  String body,
  String action,
) async =>
    await showDialog<bool>(
      context: context,
      builder:
          (c) => AlertDialog(
            title: Text(title),
            content: Text(body),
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
String _count(int n, String one, String many) => '$n ${n == 1 ? one : many}';
IconData _exerciseIcon(Exercise e) => switch (e.types.firstOrNull) {
  'stretch' || 'mobility' => Icons.self_improvement_rounded,
  'endurance' => Icons.directions_run_rounded,
  'stability' || 'balance' => Icons.balance_rounded,
  'jumps' => Icons.sports_gymnastics_rounded,
  'strength' => Icons.fitness_center_rounded,
  _ => Icons.sports_rounded,
};

class _Mark extends StatelessWidget {
  const _Mark(this.icon);
  final IconData icon;
  @override
  Widget build(BuildContext context) => Container(
    width: 42,
    height: 42,
    decoration: BoxDecoration(
      color: context.colors.primaryContainer,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Icon(icon, color: context.colors.primary, size: 22),
  );
}

class WorkoutTrackingView extends StatefulWidget {
  const WorkoutTrackingView({super.key, required this.diary});
  final Diary diary;
  @override
  State<WorkoutTrackingView> createState() => _WorkoutTrackingViewState();
}

// Scaffold consumes viewInsets before they reach its body. Read the
// native view so the search also works inside the training route.
mixin _KeyboardAware<T extends StatefulWidget>
    on State<T>, WidgetsBindingObserver {
  bool keyboardVisible = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    keyboardVisible = View.of(context).viewInsets.bottom > 0;
  }

  @override
  void didChangeMetrics() {
    final visible = View.of(context).viewInsets.bottom > 0;
    if (visible != keyboardVisible) setState(() => keyboardVisible = visible);
  }
}

class _WorkoutTrackingViewState extends State<WorkoutTrackingView>
    with WidgetsBindingObserver, _KeyboardAware<WorkoutTrackingView> {
  int page = 0;
  final libraryKey = GlobalKey<_LibraryState>();
  Diary get diary => widget.diary;
  Timer? timer;
  void tick() {
    if (mounted) setState(() {});
    final now = DateTime.now();
    timer?.cancel();
    timer = Timer(
      DateTime(now.year, now.month, now.day + 1).difference(now),
      tick,
    );
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    tick();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) tick();
  }

  @override
  void dispose() {
    timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> start([Exercise? exercise]) async {
    var s = diary.data.draft ?? Session(dayKey(DateTime.now()));
    if (exercise != null) {
      s = s.change(entries: [...s.entries, Activity(exercise, [])]);
    }
    if ((exercise != null || diary.data.draft == null) &&
        !_persist(context, () => diary.saveSession(s))) {
      return;
    }
    await _open<void>(context, _SessionPage(diary, s.id));
    if (mounted) setState(() => page = 0);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: diary,
    builder: (context, _) {
      final d = diary.data;
      final keyboard = keyboardVisible;
      return Column(
        children: [
          Expanded(
            child: _narrow(
              Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 10, 2),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            ['Überblick', 'Übungen', 'Verlauf'][page],
                            style: context.fonts.headlineMedium,
                          ),
                        ),
                        if (page == 1)
                          IconButton(
                            icon: const Icon(Icons.add_rounded),
                            tooltip: 'Übung erstellen',
                            onPressed: () => libraryKey.currentState?.create(),
                          ),
                        IconButton(
                          onPressed: () => _open(context, _BackupPage(diary)),
                          tooltip: 'Datensicherung',
                          icon: const Icon(Icons.folder_copy_outlined),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: page,
                      children: [
                        _Overview(diary, start),
                        _Library(
                          diary,
                          key: libraryKey,
                          onSelected:
                              (e) => _open(
                                context,
                                _ExerciseDetail(diary, e.id, start),
                              ),
                        ),
                        _History(diary),
                      ],
                    ),
                  ),
                  if (!keyboard)
                    _footer(
                      FilledButton.icon(
                        onPressed: () => start(),
                        icon: Icon(
                          d.draft == null
                              ? Icons.add
                              : Icons.play_arrow_rounded,
                        ),
                        label: Text(
                          d.draft == null
                              ? 'Training starten'
                              : 'Training fortsetzen',
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          if (!keyboard)
            NavigationBar(
              selectedIndex: page,
              onDestinationSelected: (p) {
                FocusScope.of(context).unfocus();
                setState(() => page = p);
              },
              destinations: const [
                NavigationDestination(
                  icon: Icon(Icons.space_dashboard_outlined),
                  selectedIcon: Icon(Icons.space_dashboard_rounded),
                  label: 'Überblick',
                ),
                NavigationDestination(
                  icon: Icon(Icons.fitness_center_rounded),
                  label: 'Übungen',
                ),
                NavigationDestination(
                  icon: Icon(Icons.history_rounded),
                  label: 'Verlauf',
                ),
              ],
            ),
        ],
      );
    },
  );
}

class _History extends StatelessWidget {
  const _History(this.diary, {this.only, this.match, this.header});
  final bool Function(Activity)? match;
  final Widget? header;
  final Diary diary;
  final List<Session>? only;
  @override
  Widget build(BuildContext context) {
    final list = only ?? diary.data.history;
    if (list.isEmpty) {
      return ListView(
        padding: _insets,
        children: [
          if (header != null) ...[
            header!,
            _gap,
            _detail(context, 'Keine Trainingstage für diese Auswahl.'),
          ] else ...[
            _title(context, 'Dein Trainingstagebuch'),
            _detail(
              context,
              'Sobald du ein Training abschließt, kannst du hier Übungen, Sätze und das Datum nachträglich ändern.',
            ),
          ],
        ],
      );
    }
    return ListView.separated(
      padding: _insets,
      itemCount: list.length + (header == null ? 0 : 1),
      separatorBuilder: (_, i) => const Divider(height: 22),
      itemBuilder: (context, i) {
        if (header != null && i == 0) return header!;
        final s = list[header == null ? i : i - 1];
        return ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            MaterialLocalizations.of(
              context,
            ).formatFullDate(DateTime.parse(s.day)),
            style: context.fonts.titleMedium,
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              [
                s.entries
                    .where((a) => match?.call(a) ?? true)
                    .map((a) => a.exercise.name)
                    .join(' · '),
                if (s.note.isNotEmpty) s.note,
              ].join('\n'),
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          trailing: const Icon(Icons.chevron_right),
          onTap: () => _open(context, _SessionPage(diary, s.id)),
        );
      },
    );
  }
}
