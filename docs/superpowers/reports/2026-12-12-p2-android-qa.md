# P2 · Android-Emulator-Nachtest · 12.12.2026

Branch `codex/p2-momentum`; zum Zeitpunkt des Tests lagen die Änderungen nur lokal. Grundlage ist der [P2-Prüfplan](../plans/2026-12-12-p2/README.md). Getestet wurde ein lokal gebauter Debug-APK auf Pixel_8, Android 16/API 36, Europe/Berlin. Die getrennte Fixture `build/p2_qa/fixture.sqlite` enthält 24 Aufgaben/Trackings, 99 Instanzen, sechs Messwerte und zwei Bündelversionen; `PRAGMA quick_check` ergab `ok`. Für den Langlistenfall war `CardDisplayMode.expanded` gesetzt.

| Issue | Emulator- und Testbefund | Offene Abnahme |
| --- | --- | --- |
| #4 Links | Drei HTTP/HTTPS- bzw. `www.`-Ziele wurden in der Karte als Links gezeigt; der erste öffnete Chrome. Parser- und Widgettests decken ungültige Schemes und Öffnungsfehler ab. | Browserwechsel aus allen Detailvarianten und Kalender auf echtem Gerät. |
| #5 Projekt-Eingabe | Projekt-Schreibwege sind durch vorhandene Tests abgedeckt; die konkrete Kalenderinstanz wurde im Emulator erledigt. | K05c auf dem betroffenen Android-Handy mit nachweisbarem Build. |
| #6 Textauswahl | Langes Drücken in der Beschreibung öffnete das Android-Menü mit „Kopieren“/„Alle auswählen“, ohne Kartenaktion. Widgettests prüfen Text und Linkgrenzen. | Kopierinhalt und Auswahlgriffe auf dem betroffenen Gerät. |
| #7 Kalender-Kurzmenü | „Erledigen“ in der Kalenderliste änderte nur die Testinstanz; die Liste aktualisierte sofort. Tests decken Antwort, Planung und Papierkorb ab. Interne Statuscodes wurden nach dem Emulatorbefund in Liste, Detail und Zeitleiste auf Deutsch übersetzt. | Vollständiger Geräte-Nachtest von Serie, Entwurf, Löschen/Wiederherstellen und Drag/Resize gemäß K07a–d. |
| #8 Bündelrollen | Erstellungs- und Repositorytests für Tausch, Richtung und Speicherparameter bestanden. | Interaktiver Vergleich beider Einstiegsquellen gemäß K08a–c. |
| #9 Uhrzeit-Tag | Die Karte zeigte „Heute“ sowie Bezugstag und Uhrzeitdatum. Datums- und Offsettests bestanden. | Historische Eingaben und Zeitumstellungen im Geräte-Nachtest. |
| #31 Fasten-Korrektur | Detailhinweis, Menü und Bestätigungsdialog waren erreichbar. Nach Bestätigung erschienen die Quellen als verknüpfte Einzelkarten; Repositorytests prüfen 16 h und unveränderte Rohwerte. | Zwei vollständig ausgewertete Tage sowie alle Sperrfälle auf dem Emulator/Handy nachweisen. |
| #32 Start | Mehrere Kaltstarts öffneten direkt „Heute“ ohne Willkommensschritt. Die wiederhergestellte leere Tagesansicht zeigte einen Erstellen-Hinweis. | Zeit bis bedienbarer Inhalt getrennt messen; Hintergrund/Entwurf und betroffenen Handy-Build nachtesten. |
| #33 Habit-Reihenfolge | Bei 360 dp und aufgeklappten 24 Karten stand der offene Ja/Nein-Habit vor Bündel und Trackings; beide Antworten waren ohne Scrollen erreichbar. Bei 320 dp/150 % blieb die Reihenfolge erhalten; ein kurzer Scroll innerhalb der Habit-Karte legte beide vollständigen Antworten frei. | Weitere Kombinationsfälle K33b. |

## Direkt behobene UX-Befunde

- Seitentitel und Kartenkopf passen sich schmalen Ansichten und großer Schrift an; Aufgabennamen werden nicht mehr zeichenweise zusammengedrückt.
- Bei wenig Platz liegt die Erstellen-Aktion oben, sodass sie die Ja-Antwort nicht verdeckt. Das Plus öffnete im Emulator die Erstellung.
- Der Hilfetext zum Erfassungsmodus darf drei Zeilen belegen; bei 320 dp/150 % war er danach vollständig sichtbar.
- Kalenderzustände werden als „Offen“, „Erledigt“ usw. statt als interne englische Codes angezeigt.
- Der Fasten-Hinweis benennt das Menü oben rechts eindeutig. Beim Wechsel der Aufgabenansicht bleibt während des Ladens kein Inhalt des vorherigen Tabs sichtbar.

## Performance und Datenintegrität

- Drei Kaltstarts des Debug-Builds mit der 24-Karten-Fixture: **3693, 2661, 2708 ms**, Median **2708 ms** (`adb am start -W`, Android Launchzeit). Prozess nach dem dritten Start: **266580 KiB PSS**. Scheduler-Probe im Flutter-Testsatz: erster Aufruf **125 ms**, zweiter **0 ms**. Diese Werte sind keine Release- oder Frame-Messung und enthalten keine zuverlässig gemessene Zeit bis zum bedienbaren Tagesinhalt.
- Bei einem APK-Update mit aufgeklappter Langliste war kurz ein Ladeindikator sichtbar; der Inhalt erschien nach weiterer Wartezeit. Für eine belastbare Aussage zur Ladezeit ist ein getrennt instrumentierter Profillauf nötig.
- Vor jedem Einspielen der Fixture wurde die vorhandene Emulator-Datenbank in der App-Sandbox gesichert. Nach den Tests und dem finalen APK-Update hatte `app_flutter/momentum.sqlite` wieder den ursprünglichen SHA-256 `b2b8d2e0474c909e2a4761d8883bded406caefe35ce2160f5954357343ee0784`. Die Sicherung und Testdateien auf dem Gerät wurden entfernt. Auflösung **1080×2400** und Schriftfaktor **1,0** sind wiederhergestellt.

## Prüfungen

`flutter analyze --no-pub` ohne Befund; `flutter test --no-pub --timeout 2m` mit **258 bestandenen Tests**; der gezielte Fixture-Test mit `quick_check=ok`, `expanded` und 24 Aufgaben; `flutter build apk --debug --no-pub` erfolgreich; `git diff --check` sauber. Der Gesamttest enthält auch den Regressionstest gegen Altinhalt beim Tabwechsel.
