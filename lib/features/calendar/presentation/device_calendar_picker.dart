import 'package:flutter/material.dart';
import '../data/device_calendar.dart';

/// Opening this picker is always a conscious action in the calendar filters.
class DeviceCalendarPicker extends StatefulWidget {
  const DeviceCalendarPicker(this.device, {super.key});
  final DeviceCalendar device;
  @override
  State<DeviceCalendarPicker> createState() => _DeviceCalendarPickerState();
}

class _DeviceCalendarPickerState extends State<DeviceCalendarPicker>
    with WidgetsBindingObserver {
  List<DeviceCalendarSource>? sources;
  Set<String> selected = {};
  DeviceCalendarProblem? problem;
  bool busy = true;
  bool settingsOpened = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && settingsOpened) {
      settingsOpened = false;
      load();
    }
  }

  Future<void> load() async {
    setState(() {
      busy = true;
      problem = null;
    });
    try {
      selected = await widget.device.selected;
      final rows = await widget.device.calendars();
      sources = rows;
      selected = selected.intersection(rows.map((s) => s.id).toSet());
    } on DeviceCalendarProblem catch (error) {
      problem = error;
    } catch (_) {
      problem = const DeviceCalendarProblem(
        'Auswahl konnte nicht geladen werden.',
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> save(Set<String> ids) async {
    setState(() => busy = true);
    try {
      await widget.device.select(ids);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() {
          busy = false;
          problem = const DeviceCalendarProblem(
            'Die Auswahl konnte nicht gespeichert werden.',
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('Gerätekalender', style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          const Text(
            'Termine bleiben auf diesem Gerät. Tippe auf einen Termin, um ihn in deiner Kalender-App zu öffnen.',
          ),
          const SizedBox(height: 12),
          if (busy)
            const LinearProgressIndicator()
          else if (problem != null) ...[
            Text(problem!.message),
            if (problem!.denied)
              TextButton(
                onPressed: () async {
                  try {
                    settingsOpened = true;
                    await widget.device.settings();
                  } on DeviceCalendarProblem catch (e) {
                    if (mounted) setState(() => problem = e);
                  }
                },
                child: const Text('Geräteeinstellungen öffnen'),
              ),
            if (selected.isNotEmpty)
              OutlinedButton(
                onPressed: () => save({}),
                child: const Text('Kalender ausblenden'),
              ),
            TextButton(onPressed: load, child: const Text('Erneut versuchen')),
          ] else ...[
            if (sources!.isEmpty)
              const Text('Auf diesem Gerät sind keine Kalender eingerichtet.'),
            for (final s in sources!)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(s.name),
                secondary: Icon(
                  Icons.calendar_today_outlined,
                  color: Color(s.color).withAlpha(255),
                ),
                value: selected.contains(s.id),
                onChanged:
                    (v) => setState(() {
                      if (v == true) {
                        selected.add(s.id);
                      } else {
                        selected.remove(s.id);
                      }
                    }),
              ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () => save(selected),
              child: const Text('Auswahl speichern'),
            ),
          ],
        ],
      ),
    ),
  );
}
