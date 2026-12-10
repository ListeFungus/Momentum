# Emulator-Testdaten und Funktionsprüfung (10.12.2026)

## Wiederholbarer Testbestand

`tool/emulator_fixture_test.dart` erzeugt über die echten Repositories und das aktuelle Drift-Schema (`26`) die Datei `build/emulator_fixture/momentum.sqlite`. Aufruf in PowerShell:

```powershell
$env:MOMENTUM_FIXTURE_DATE='2026-12-10'
flutter test tool/emulator_fixture_test.dart --reporter expanded
sqlite3 build\emulator_fixture\momentum.sqlite 'PRAGMA quick_check;'
```

Der Bestand enthält acht Aufgaben/Trackings, 99 Instanzen, sechs Uhrzeitwerte und zwei Bündelversionen: 90 Tage Habit-Historie, drei einmalige Kalenderaufgaben, ein bewusst falsch konfiguriertes Fasten-Bündel und ein korrektes tagesübergreifendes Schlaf-Bündel. Nach der Erzeugung bestand `PRAGMA quick_check` mit `ok`.

**Zeitzone:** Die Testdaten wurden unter `Europe/Berlin` erzeugt. Vor der Installation im Emulator muss `adb -s emulator-5554 shell cmd alarm set-timezone Europe/Berlin` ausgeführt werden. Der Emulator stand zunächst auf `GMT`; dadurch wurden lokale Mitternachtsdaten beim Einlesen um einen Tag verschoben und der Scheduler schrieb zusätzliche, falsche Testinstanzen. Nach Rücksetzen auf die unveränderte Fixture bei bereits angeglichener Zeitzone war die Zuordnung korrekt. Das ist ein Befund zur Portabilität von Datumsfeldern, keine Bestätigung der ursprünglichen Kalenderfehlermeldung.

Die vorherige Emulator-Datenbank liegt als `cache/momentum-before-fixture-20261210.sqlite` im App-Sandbox-Verzeichnis. Die Fixture wurde mit `adb push` nach `/data/local/tmp/momentum-fixture.sqlite` übertragen und bei gestoppter App mit `run-as com.example.momentum cp` nach `app_flutter/momentum.sqlite` kopiert. Zum Rücksetzen auf die ursprüngliche Emulator-Datenbank muss die App gestoppt und diese Sicherung zurückkopiert werden. Der aktuelle Emulator enthält wieder die **ursprünglichen fachlichen Testdaten**; die unten beschriebenen Antworten und die Fasten-Korrektur wurden nach dem Test zurückgesetzt. Nur die Kalender-Anzeigepräferenz steht nach der Prüfung auf `month`.

## Geprüfte Abläufe

| Ablauf | Beobachtung |
| --- | --- |
| Kaltstart mit Testdaten | Android `am start -W` meldete nach Zeitzonenabgleich zweimal rund 2,4 Sekunden. Das umfasst den Activity-Start, aber nicht die Zeit vom Tippen auf „Willkommen“ bis zum vollständig geladenen Tagesinhalt. Keine Flutter- oder AndroidRuntime-Fehler im Log. |
| Heute-Aufgabe abhaken | Sofortiges Häkchen; Karte wechselte in „Bereits abgeschlossen“. Nach Fixture-Rücksetzung ist sie wieder offen. |
| Täglichen Habit beantworten | „Ja“ wurde als Erfolg angezeigt. Die Fixture enthält bereits 90 Tage Habit-Historie mit Erfolgen, Misserfolgen und offenen Tagen. |
| Fasten-Bündel korrigieren | Vorher: ein vollständiger, ein teilweiser Tag und 16 h 30 min Durchschnitt durch falsche Tageszuordnung. Nach Bestätigung: zwei vollständige Tage, null teilweise, 16 h 00 min Durchschnitt. Die Teil-Trackings erschienen als verknüpfte Einzelkarten; die Auswertung blieb über ihr Menü erreichbar. |
| Kalender Tag → Monat | Ohne weitere Navigation zeigte Dezember am 10. und 11. je einen Termin; der 2. Januar war bereits im Randbereich mit einem Termin sichtbar. |
| Monatswechsel | Januar 2027 zeigte am 2. Januar einen Termin. Der Monatsmodus blieb nach Kaltstart gespeichert; `calendar_settings.view = month`. |
| Datenbestand nach Kalenderwechsel | Aus der gestoppten App gelesene SQLite-Datei: `PRAGMA quick_check = ok`, acht Aufgaben, 99 Instanzen, sechs Werte, zwei Bündelversionen. Der reine Ansichtswechsel erzeugte keine zusätzlichen Instanzen. |

## Beobachtungen für weitere Arbeit

1. **Datumsfelder bei Zeitzonenwechseln prüfen.** Die extern erzeugte SQLite-Fixture zeigte beim Wechsel `Europe/Berlin` → `GMT` eine Tagesverschiebung bei einmaligen Aufgaben. Ob ein normaler Backup-Restore oder eine Reise denselben Effekt hat, braucht einen gezielten Reproduktionstest. Eine Korrektur berührt gespeicherte Datumswerte und Migrationen; sie sollte erst mit diesem Test und einer gesicherten Bestandsmigration erfolgen. Bis dahin Testdaten und Emulator in derselben Zeitzone erzeugen bzw. öffnen.
2. **Fasten-Korrektur besser auffindbar machen.** In der Detailansicht ist sie ein Kalender-Icon in der AppBar. Der Dialog erklärt die historische Wirkung gut, aber das Icon lässt die Aktion nicht sofort erkennen. Ein beschrifteter Menüpunkt wäre klarer; die bestehenden Karten und die Auswertung müssten erreichbar bleiben.
3. **Startweg und lange Tracking-Liste prüfen.** Bei jedem Kaltstart ist ein zusätzlicher Tipp auf „Willkommen bei Momentum“ nötig. Vier offene Zeit-Trackings schieben den täglichen Ja/Nein-Habit mehrere Bildschirmhöhen nach unten. Das sind UX-Kandidaten, keine ohne Produktentscheidung geänderten Regeln.

Die Session bestätigt die Testfälle auf dem Emulator. Die Latenz und Datenintegrität auf dem ursprünglich betroffenen privaten Gerät bleiben eine eigene Abnahmebedingung für Issue #1.
