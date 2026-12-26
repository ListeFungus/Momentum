part of '../workout_tracking.dart';

// The same inline path is used in the exercise editor, both library views
// and the drill-down for a previously recorded movement.
class _MovementFamilies extends StatefulWidget {
  const _MovementFamilies(this.select);
  final ValueChanged<String> select;
  @override
  State<_MovementFamilies> createState() => _MovementFamiliesState();
}

class _MovementFamiliesState extends State<_MovementFamilies> {
  bool more = false;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final entry in movements.entries.take(more ? movements.length : 5))
        ActionChip(
          label: Text(entry.value),
          onPressed: () => widget.select(entry.key),
        ),
      TextButton(
        onPressed: () => setState(() => more = !more),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(more ? 'Weniger' : 'Weitere'),
            Icon(more ? Icons.expand_less : Icons.expand_more, size: 20),
          ],
        ),
      ),
    ],
  );
}

class _MovementLevels extends StatelessWidget {
  const _MovementLevels(
    this.code,
    this.select, {
    this.filter = false,
    this.includeOpen,
  });
  final String code;
  final ValueChanged<String> select;
  final bool filter;
  final bool Function(String)? includeOpen;

  @override
  Widget build(BuildContext context) {
    final path = movementPath(code.replaceAll('?', '')).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final parent in path)
          if (movementChildren(parent).isNotEmpty) _level(context, parent),
      ],
    );
  }

  Widget _level(BuildContext context, String parent) {
    final direction = parent == 'push' || parent == 'pull';
    final label = switch (parent) {
      'push' || 'pull' => 'Richtung relativ zum Rumpf',
      'core' => 'Aufgabe des Rumpfs',
      'core.resist' => 'Wogegen stabilisierst du?',
      'core.move' => 'Rumpfbewegung',
      _ => 'Bewegungsmuster',
    };
    final options = {
      if (filter) parent: 'Alle',
      for (final k in movementChildren(parent)) k: movementParts[k]!,
      if (filter && (includeOpen?.call(parent) ?? false)) '$parent?': 'Offen',
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sm,
        Text(
          label,
          style: context.fonts.labelLarge?.copyWith(
            color: context.colors.onSurfaceVariant,
          ),
        ),
        Wrap(
          spacing: 6,
          children: [
            for (final entry in options.entries)
              Builder(
                builder: (c) {
                  final key = entry.key;
                  final chosen =
                      key == parent
                          ? code == parent
                          : code == key ||
                              underMovement(code.replaceAll('?', ''), key);
                  return ChoiceChip(
                    showCheckmark: false,
                    selected: chosen,
                    labelPadding: const EdgeInsets.symmetric(horizontal: 3),
                    label: Text(entry.value),
                    onSelected: (_) => select(chosen ? parent : key),
                  );
                },
              ),
          ],
        ),
        if (direction && !filter && code == parent)
          _detail(
            context,
            parent == 'push'
                ? 'Bankdrücken ist horizontal, Schulterdrücken vertikal.'
                : 'Rudern ist horizontal, ein Klimmzug vertikal.',
          ),
        if (code == '$parent?')
          _detail(context, 'Hier ist nur die Oberkategorie eingetragen.'),
      ],
    );
  }
}

class _MovementEditor extends StatefulWidget {
  const _MovementEditor(this.codes, this.onChanged);
  final List<String> codes;
  final ValueChanged<List<String>> onChanged;
  @override
  State<_MovementEditor> createState() => _MovementEditorState();
}

class _MovementEditorState extends State<_MovementEditor> {
  bool adding = false;
  String pending = '';
  void change(int index, String code) {
    final next = widget.codes.toList();
    if (index < next.length) next.removeAt(index);
    if (code.isNotEmpty) {
      if (next.any((k) => underMovement(k, code))) {
        _message(context, 'Diese Bewegung ist schon ausgewählt.');
        return;
      }
      next.removeWhere((k) => underMovement(code, k));
      next.insert(index.clamp(0, next.length), code);
    }
    setState(() {
      adding = false;
      pending = '';
    });
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final codes = widget.codes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _title(context, 'Bewegung'),
        for (final (i, code) in codes.indexed) ...[
          if (i > 0) const Divider(height: 24),
          _SelectedMovement(code, () => change(i, '')),
          _MovementLevels(code, (v) => change(i, v)),
        ],
        if (codes.isNotEmpty)
          TextButton.icon(
            icon: Icon(adding ? Icons.close : Icons.add),
            onPressed:
                () => setState(() {
                  adding = !adding;
                  pending = '';
                }),
            label: Text(adding ? 'Abbrechen' : 'Weitere Bewegung'),
          ),
        if (codes.isEmpty || adding)
          if (pending.isEmpty)
            _MovementFamilies((k) {
              if (codes.any((v) => underMovement(v, k)) &&
                  movementChildren(k).isNotEmpty) {
                setState(() => pending = k);
              } else {
                change(codes.length, k);
              }
            })
          else ...[
            _SelectedMovement(pending, () => setState(() => pending = '')),
            _MovementLevels(pending, (k) {
              if (codes.any((v) => underMovement(v, k)) &&
                  movementChildren(k).isNotEmpty) {
                setState(() => pending = k);
              } else {
                change(codes.length, k);
              }
            }),
          ],
      ],
    );
  }
}

class _SelectedMovement extends StatelessWidget {
  const _SelectedMovement(this.code, this.remove);
  final String code;
  final VoidCallback remove;
  @override
  Widget build(BuildContext context) {
    final label = movements[movementRoot(code.replaceAll('?', ''))]!;
    return InputChip(
      selected: true,
      showCheckmark: false,
      label: Text(label),
      onPressed: remove,
      deleteButtonTooltipMessage: '$label entfernen',
      onDeleted: remove,
    );
  }
}
