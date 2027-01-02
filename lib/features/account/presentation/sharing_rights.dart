import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// The same permission vocabulary applies before and after acceptance.
/// All five keys are required on the wire, even for single items.
class SharingRights {
  SharingRights(this.kind, {this.withSources = false, Map? initial}) {
    values =
        initial == null
            ? preset(true)
            : {
              for (final key in preset(false).keys)
                key: labels.containsKey(key) && initial[key] == true,
            };
  }

  final String kind;
  bool withSources;
  late Map<String, bool> values;

  bool get _hasRecords => kind != 'bundle' || withSources;
  bool get _project => kind == 'project';
  Map<String, bool> preset(bool edit) => {
    'record': edit && _hasRecords,
    'correct': edit && _hasRecords,
    'edit': edit,
    'create': edit && _project,
    'removeOwn': false,
  };

  void includeSources(bool include) {
    final wasDefault = mapEquals(values, preset(true));
    withSources = include;
    if (wasDefault) values = preset(true);
    if (!include) {
      values['record'] = false;
      values['correct'] = false;
    }
  }

  Map<String, String> get labels => {
    if (_hasRecords) ...{
      'record': 'Erledigen und Werte erfassen',
      'correct': 'Einträge korrigieren',
    },
    'edit': 'Bearbeiten',
    if (_project) ...{
      'create': 'Neue Inhalte erstellen',
      'removeOwn': 'Eigene Inhalte entfernen',
    },
  };

  bool? get selected =>
      mapEquals(values, preset(true))
          ? true
          : !labels.keys.any((key) => values[key] == true)
          ? false
          : null;

  String get summary {
    final active = [
      for (final key in labels.keys)
        if (values[key] == true)
          switch (key) {
            'record' => 'Erfassen',
            'correct' => 'Korrigieren',
            'create' => 'Erstellen',
            _ => labels[key]!,
          },
    ];
    return active.isEmpty ? 'Nur ansehen' : active.join(', ');
  }

  factory SharingRights.fromRecord(Map record) => SharingRights(
    record['kind'],
    withSources: (record['sourceTitles'] as List?)?.isNotEmpty == true,
    initial: record['rights'],
  );
}

class SharingRightsEditor extends StatelessWidget {
  const SharingRightsEditor({
    required this.rights,
    required this.onChanged,
    super.key,
  });

  final SharingRights rights;
  final VoidCallback? onChanged;

  @override
  Widget build(BuildContext context) {
    final enabled = onChanged != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final edit in [true, false])
          RadioListTile<bool>(
            contentPadding: EdgeInsets.zero,
            value: edit,
            groupValue: rights.selected,
            title: Text(edit ? 'Gemeinsam bearbeiten' : 'Nur ansehen'),
            subtitle:
                edit && rights.selected == true ? Text(rights.summary) : null,
            onChanged:
                !enabled
                    ? null
                    : (_) {
                      rights.values = rights.preset(edit);
                      onChanged!();
                    },
          ),
        ExpansionTile(
          tilePadding: EdgeInsets.zero,
          title: const Text('Rechte anpassen'),
          subtitle: rights.selected == null ? Text(rights.summary) : null,
          initiallyExpanded: rights.selected == null,
          children: [
            for (final item in rights.labels.entries)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.value),
                value: rights.values[item.key] == true,
                subtitle:
                    item.key == 'correct' && rights.values['record'] != true
                        ? const Text('Erfordert das Recht zum Erfassen.')
                        : null,
                onChanged:
                    !enabled ||
                            item.key == 'correct' &&
                                rights.values['record'] != true
                        ? null
                        : (value) {
                          rights.values[item.key] = value;
                          if (item.key == 'record' && !value) {
                            rights.values['correct'] = false;
                          }
                          onChanged!();
                        },
              ),
          ],
        ),
      ],
    );
  }
}
