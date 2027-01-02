import 'package:flutter/services.dart';
import 'package:momentum/core/settings/local_preferences.dart';
import 'calendar_clock.dart';

/// The provider is only queried after explicit selection. Only opaque calendar
/// identifiers go into per-profile device preferences. Event data stays in RAM.
class DeviceCalendar {
  DeviceCalendar(this.preferences);
  static const _channel = MethodChannel('momentum/device-calendar');
  static const _key = 'deviceCalendarIds';
  final LocalPreferences preferences;

  Future<Set<String>> get selected async {
    final ids = await preferences.read(_key);
    return ids is List ? ids.whereType<String>().toSet() : <String>{};
  }

  Future<void> select(Set<String> ids) => preferences.put(_key, ids.toList());

  Future<T?> _invoke<T>(String method, [Map<String, dynamic>? args]) async {
    try {
      return await _channel.invokeMethod<T>(method, args);
    } on MissingPluginException {
      throw const DeviceCalendarProblem(
        'Auf diesem Gerät ist kein Kalenderzugriff verfügbar.',
      );
    } on PlatformException catch (error) {
      if (error.code == 'denied') {
        throw const DeviceCalendarProblem(
          'Der Kalenderzugriff ist deaktiviert. Du kannst ihn in den Geräteeinstellungen erlauben.',
          denied: true,
        );
      }
      throw DeviceCalendarProblem(
        method == 'open'
            ? 'Der Termin lässt sich auf diesem Gerät nicht öffnen.'
            : 'Gerätekalender konnten nicht geladen werden. Bitte versuche es erneut.',
      );
    }
  }

  // This is the only method that may request permission.
  Future<List<DeviceCalendarSource>> calendars() async => [
    for (final raw
        in (await _invoke<List>('calendars') ?? const []).whereType<Map>())
      DeviceCalendarSource(
        raw['id'] as String,
        raw['name'] as String,
        raw['color'] as int,
      ),
  ];

  /// Inclusive range, like CalendarRepository. Platform APIs take a half-open
  /// interval and supply real occurrences including recurring events.
  Future<List<DeviceCalendarEvent>> load(DateTime from, DateTime to) async {
    final ids = await selected;
    if (ids.isEmpty) return [];
    final data = await _invoke<List>('events', {
      'ids': ids.toList(),
      'start': calendarDay(from).millisecondsSinceEpoch,
      'end': calendarAddDays(to, 1).millisecondsSinceEpoch,
    });
    final seen = <(String, String, int)>{};
    return [
      for (final row in (data ?? const []).whereType<Map>())
        if (ids.contains(row['calendarId']) &&
            seen.add((
              row['calendarId'] as String,
              row['id'] as String,
              row['start'] as int,
            )))
          DeviceCalendarEvent(row),
    ];
  }

  Future<void> open(DeviceCalendarEvent event) => _invoke<void>('open', {
    'id': event.id,
    'start': event.start.millisecondsSinceEpoch,
    'end': event.end.millisecondsSinceEpoch,
    'allDay': event.allDay,
  });
  Future<void> settings() => _invoke<void>('settings');
}

class DeviceCalendarSource {
  const DeviceCalendarSource(this.id, this.name, this.color);
  final String id, name;
  final int color;
}

class DeviceCalendarEvent {
  DeviceCalendarEvent(Map<dynamic, dynamic> row)
    : id = row['id'] as String,
      calendar = row['calendarName'] as String,
      color = row['color'] as int,
      title =
          (row['title'] as String?)?.trim().isNotEmpty == true
              ? row['title'] as String
              : 'Termin ohne Titel',
      start = DateTime.fromMillisecondsSinceEpoch(row['start'] as int),
      end = DateTime.fromMillisecondsSinceEpoch(row['end'] as int),
      allDay = row['allDay'] == true;
  final String id, calendar, title;
  final int color;
  final DateTime start, end;
  final bool allDay;
}

class DeviceCalendarProblem implements Exception {
  const DeviceCalendarProblem(this.message, {this.denied = false});
  final String message;
  final bool denied;
}
