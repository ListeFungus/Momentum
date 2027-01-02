import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'day_budget.dart';
import 'local_preferences.dart';
import 'package:momentum/core/settings/card_display_repository.dart';
import 'package:momentum/core/settings/card_display_scope.dart';
import 'package:momentum/core/settings/checklist_density.dart';
import 'package:momentum/core/settings/theme_preference.dart';

class OptionsScreen extends StatelessWidget {
  const OptionsScreen({this.preferences, super.key});
  final LocalPreferences? preferences;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Optionen')),
    body: ListView(
      children: [
        ValueListenableBuilder<bool>(
          valueListenable: ThemePreference.instance,
          builder:
              (context, dark, _) => SwitchListTile(
                title: const Text('Dunkles Design'),
                value: dark,
                onChanged: (next) async {
                  try {
                    await ThemePreference.instance.configure(next);
                  } catch (_) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Design konnte nicht gespeichert werden.',
                          ),
                        ),
                      );
                    }
                  }
                },
              ),
        ),
        if (preferences case final prefs?)
          ListTile(
            leading: const Icon(Icons.event_available_outlined),
            title: const Text('Tageslimit'),
            subtitle: const Text('Aufgaben und geplante Minuten'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => editDayBudget(context, prefs),
          ),
        ListTile(
          leading: const Icon(Icons.view_agenda_outlined),
          title: const Text('Kartenanzeige'),
          subtitle: const Text('Startansicht und Aufklappen'),
          trailing: const Icon(Icons.chevron_right),
          onTap:
              () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const CardDisplayOptionsScreen(),
                ),
              ),
        ),
        const Divider(),
        const _AppVersionTile(),
      ],
    ),
  );
}

class _AppVersionTile extends StatefulWidget {
  const _AppVersionTile();

  @override
  State<_AppVersionTile> createState() => _AppVersionTileState();
}

class _AppVersionTileState extends State<_AppVersionTile> {
  late final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  String _label(AsyncSnapshot<PackageInfo> snapshot) {
    if (snapshot.connectionState != ConnectionState.done) return '…';
    final version = snapshot.data?.version.trim() ?? '';
    final buildNumber = snapshot.data?.buildNumber.trim() ?? '';
    if (version.isEmpty) {
      return buildNumber.isEmpty ? 'Nicht verfügbar' : 'Build $buildNumber';
    }
    return buildNumber.isEmpty ? version : '$version ($buildNumber)';
  }

  @override
  Widget build(BuildContext context) => ListTile(
    leading: const Icon(Icons.info_outline),
    title: const Text('App-Version'),
    subtitle: FutureBuilder<PackageInfo>(
      future: _packageInfo,
      builder: (context, snapshot) => Text(_label(snapshot)),
    ),
  );
}

class CardDisplayOptionsScreen extends StatefulWidget {
  const CardDisplayOptionsScreen({super.key});

  @override
  State<CardDisplayOptionsScreen> createState() =>
      _CardDisplayOptionsScreenState();
}

class _CardDisplayOptionsScreenState extends State<CardDisplayOptionsScreen> {
  bool _saving = false;

  Future<void> _save({CardDisplayMode? mode, bool? singleOpen}) async {
    final repository = CardDisplayScope.maybeOf(context)!.repository;
    setState(() => _saving = true);
    try {
      await repository.configure(mode: mode, singleOpen: singleOpen);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Einstellung konnte nicht gespeichert werden. Bitte erneut versuchen.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = CardDisplayScope.maybeOf(context)!.preferences;
    return Scaffold(
      appBar: AppBar(title: const Text('Kartenanzeige')),
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: 16),
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Gilt für Aufgaben, Habits, Tracker und Bündel – auch bei abgeschlossenen Aufgaben.',
            ),
          ),
          const SizedBox(height: 12),
          ValueListenableBuilder<bool>(
            valueListenable: ChecklistDensity.instance,
            builder:
                (context, veryCompact, _) => SwitchListTile(
                  title: const Text('Sehr kompakte Listen'),
                  subtitle: const Text(
                    'Sieben Tage Verlauf erst nach dem Aufklappen zeigen.',
                  ),
                  value: veryCompact,
                  onChanged:
                      _saving
                          ? null
                          : (next) async {
                            setState(() => _saving = true);
                            try {
                              await ChecklistDensity.instance.configure(next);
                            } catch (_) {
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'Anzeigeeinstellung konnte nicht gespeichert werden.',
                                    ),
                                  ),
                                );
                              }
                            } finally {
                              if (mounted) setState(() => _saving = false);
                            }
                          },
                ),
          ),
          const Divider(),
          for (final mode in CardDisplayMode.values)
            RadioListTile<CardDisplayMode>(
              title: Text(switch (mode) {
                CardDisplayMode.compact => 'Kompakt starten',
                CardDisplayMode.expanded => 'Aufgeklappt starten',
                CardDisplayMode.remember => 'Letzten Zustand merken',
              }),
              subtitle: Text(switch (mode) {
                CardDisplayMode.compact =>
                  'Beim Öffnen der Ansicht und beim Datumswechsel sind Karten eingeklappt.',
                CardDisplayMode.expanded =>
                  'Beim Öffnen der Ansicht und beim Datumswechsel sind alle Karten aufgeklappt.',
                CardDisplayMode.remember =>
                  'Je Aufgabe oder Bündel merken – auch für andere Tage und nach einem Neustart.',
              }),
              value: mode,
              groupValue: settings.mode,
              onChanged: _saving ? null : (value) => _save(mode: value),
            ),
          const Divider(),
          SwitchListTile(
            title: const Text('Nur eine Karte gleichzeitig aufklappen'),
            subtitle: Text(
              settings.mode == CardDisplayMode.expanded
                  ? 'Bei „Aufgeklappt starten“ nicht anwendbar. Deine Auswahl bleibt für die anderen Modi gespeichert.'
                  : 'Beim Öffnen einer Karte schließt die vorherige. Ausgeschaltet können mehrere Karten offen bleiben.',
            ),
            value: settings.singleOpen,
            onChanged:
                _saving || settings.mode == CardDisplayMode.expanded
                    ? null
                    : (value) => _save(singleOpen: value),
          ),
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Du kannst Karten in jedem Modus manuell öffnen und schließen. Einstellungen und gemerkte Zustände werden mitgesichert.',
            ),
          ),
        ],
      ),
    );
  }
}
