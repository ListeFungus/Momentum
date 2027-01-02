import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:momentum/features/aufgaben/data/aufgaben_repository.dart';
import 'package:momentum/features/calendar/presentation/calendar_screen.dart';
import 'package:momentum/features/projekte/data/project_repository.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momentum/core/database/app_database.dart';
import 'package:momentum/core/settings/local_preferences.dart';
import 'package:momentum/features/calendar/data/calendar_projection.dart';
import 'package:momentum/features/calendar/data/device_calendar.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('momentum/device-calendar');
  const empty = CalendarRange(
    occurrences: [],
    overdue: [],
    undated: [],
    unknown: [],
  );
  final monday = DateTime(2027, 7, 5);
  final tuesday = DateTime(2027, 7, 6);
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late AppDatabase db;
  late DeviceCalendar device;
  late List<MethodCall> calls;
  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory(), account: true);
    device = DeviceCalendar(LocalPreferences(db));
    calls = [];
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      if (call.method == 'calendars') {
        return [
          {'id': '42', 'name': 'Arbeit', 'color': 0xff448866},
        ];
      }
      if (call.method == 'events') {
        return [
          for (final id in ['42', '42', '19'])
            {
              'id': 'b',
              'calendarId': id,
              'calendarName': 'Arbeit',
              'color': 0xff448866,
              'title': 'Nachtzug',
              'start': DateTime(2027, 7, 5, 21, 30).millisecondsSinceEpoch,
              'end': DateTime(2027, 7, 6, 6, 30).millisecondsSinceEpoch,
              'allDay': false,
            },
          {
            'id': 'a',
            'calendarId': '42',
            'calendarName': 'Arbeit',
            'color': 0xff448866,
            'title': 'Feiertag',
            'start': monday.millisecondsSinceEpoch,
            'end': tuesday.millisecondsSinceEpoch,
            'allDay': true,
          },
        ];
      }
      return null;
    });
  });
  tearDown(() async {
    messenger.setMockMethodCallHandler(channel, null);
    await db.close();
  });
  testWidgets(
    'Kalenderfilter: Quelle auswählen, Termin anzeigen und im Gerät öffnen',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Future<void> settle() async {
        await tester.pump();
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 120)),
        );
        await tester.pumpAndSettle();
      }

      await tester.pumpWidget(
        MaterialApp(
          home: CalendarScreen(
            tasks: AufgabenRepository(db, now: () => monday),
            projects: ProjectRepository(db),
          ),
        ),
      );
      await settle();
      expect(calls, isEmpty);
      await tester.tap(find.byTooltip('Kalenderfilter'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Gerätekalender'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Arbeit'));
      await tester.tap(find.text('Auswahl speichern'));
      await settle();
      await tester.tap(find.byTooltip('Ansicht wählen'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Liste').last);
      await settle();
      expect(find.text('Nachtzug'), findsNWidgets(2));
      expect(find.text('Feiertag'), findsOneWidget);
      await tester.tap(find.text('Nachtzug').first);
      await tester.pumpAndSettle();
      expect(calls.last.method, 'open');
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    },
  );
  test(
    'Opt-in, lokale Quellenwahl und schreibfreie Projektion über Mitternacht',
    () async {
      expect(await device.load(monday, tuesday), isEmpty);
      expect(calls, isEmpty);
      final sources = await device.calendars();
      expect(sources.single.name, 'Arbeit');
      await device.select({'42'});
      final restored = DeviceCalendar(LocalPreferences(db));
      expect(await restored.selected, {'42'});
      final range = empty.withDeviceEvents(
        await restored.load(monday, tuesday),
        monday,
        tuesday,
      );
      expect(calls.last.arguments['ids'], ['42']);
      expect(
        calls.last.arguments['end'],
        DateTime(2027, 7, 7).millisecondsSinceEpoch,
      );
      expect(range.occurrences, hasLength(3));
      expect(range.onDay(monday).first.visibleStart, 1290);
      expect(range.onDay(monday).first.planning.durationMinutes, 150);
      expect(range.onDay(monday).last.deviceEvent!.allDay, isTrue);
      expect(range.onDay(tuesday).single.planning.durationMinutes, 390);
      expect(range.occurrences.every((e) => !e.canMove), isTrue);
      expect(range.onDay(tuesday).single.title, 'Nachtzug');
      await device.open(range.onDay(tuesday).single.deviceEvent!);
      expect(calls.last.method, 'open');
      expect(calls.last.arguments['id'], 'b');
      expect(await db.select(db.aufgaben).get(), isEmpty);
      expect(await db.select(db.taskEntries).get(), isEmpty);
      await device.select({});
      expect(await device.load(monday, tuesday), isEmpty);
      expect(calls.last.method, 'open');
    },
  );
  test('Entzogene Berechtigung stellt keine erneute Anfrage', () async {
    await device.select({'42'});
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      throw PlatformException(code: 'denied');
    });
    await expectLater(
      device.load(monday, tuesday),
      throwsA(
        isA<DeviceCalendarProblem>().having((v) => v.denied, 'denied', true),
      ),
    );
    expect(calls.single.method, 'events');
  });
}
