# Minimal Checklist 2.0 – lokale Abnahme

Stand: 13.12.2026 · Branch: `codex/minimal-checklist-redesign`

Die PNGs hier sind Screenshots der echten Flutter-Widgets aus
`test/features/aufgaben/presentation/minimal_checklist_visual_test.dart`.
Die Fixture enthält acht Habits, eine einmalige Aufgabe, drei Projekte und
Historie mit Ja/Nein, `no_entry`, reinem Messwert und einem pausierten Tag.
Viewport jeweils 390 × 844 dp, soweit der Dateiname keine andere Breite nennt;
Pixelratio 2, Textskalierung 1 außer `large-text-320` (1,5).

## Bildvergleich

| Referenz | Flutter-Screenshot | Ergebnis |
|---|---|---|
| IMG-001 Dark | [dark-390.png](dark-390.png) | 5 offene und 3 erfasste Zeilen sichtbar; zusammenhängende Flächen, Projektstreifen, Historie und Eingaben entsprechen dem Ziel. |
| IMG-002 Light | [light-390.png](light-390.png) | Gleiche Geometrie, helle Palette. |
| IMG-003 Details | [details-dark-390.png](details-dark-390.png) | Zeile öffnet inline; Eingabe bleibt rechts oben, Projekt, Beschreibung, Notizaktion, Kennzahlen und Navigation folgen darunter. |
| Wertetracker | [tracker-390.png](tracker-390.png) | Reiner Zahlenwert, neutrale Quadratmarker und gestrichelter pausierter Tag. |
| Einmalige Aufgabe | [tasks-390.png](tasks-390.png) | Checkbox ohne künstliche Historie oder Verlaufslegende. |
| Sehr kompakt | [very-compact-390.png](very-compact-390.png) | Verlauf in geschlossenen Zeilen ausgeblendet; alle acht Zeilen und die Legende sichtbar. |
| Schmal / große Schrift | [dark-360.png](dark-360.png), [dark-320.png](dark-320.png), [large-text-320.png](large-text-320.png) | Eingaben umbrechen ohne Overflow. |

Die vorhandene Momentum-Datumsnavigation, vier Tabs und globale Navigation
beanspruchen mehr Höhe als die vereinfachte Navigation im HTML-Prototyp.
Im 390 × 844-dp-Widget-Viewport sind dennoch alle acht Habit-Zeilen sichtbar;
die Legende beginnt im Standardmodus erst unterhalb des sichtbaren Bereichs.
Im sehr kompakten Modus ist sie sichtbar. Der Kopf verwendet die bestehende
App-Struktur und weicht deshalb vom Demo-Branding ab.

## Abnahmematrix

| ID | Status | Nachweis / Grenze |
|---|---|---|
| VIS-001 | Bestanden | Dark/Light 390; 8 von 8 Beispielzeilen sichtbar, keine Einzelkarten oder Projektüberschriften. |
| VIS-002 | Bestanden | Kompakte Zeile, 48-dp-Eingabe, Projektstreifen; 320/360 und große Schrift geprüft. |
| VIS-003 | Bestanden | Dark/Light Screenshots mit Statussymbolen und semantischen Farbrollen. |
| VIS-004 | Bestanden | Sieben Kalendertage einschließlich Stichtag; Erfolg, Misserfolg, kein Eintrag/offen, nicht vorgesehen und neutraler Messwert in der Fixture. Bulk-Lesezugriff für Einträge und Unterbrechungen. |
| VIS-005 | Bestanden | Standard/Sehr kompakt Screenshots; Auswahl wird außerhalb der Datenbank lokal gespeichert, unabhängig von den bestehenden Aufklappeinstellungen. |
| INT-001 | Bestanden | UI-Test tippt Nein und dieselbe Antwort erneut; 3/8 → 4/8 → 3/8. Bestehende Repository-Tests prüfen Umkehrregel, Korrektur und Undo. |
| INT-002 | Bestanden | UI-Test prüft Projektfilter (1/3); Flächen, Zähler und Balken folgen dem Bearbeitungsstand. Lange-Listen-Test und bestehende Status-Tests grün. |
| INT-003 | Bestanden | Zahl/Uhrzeit in Screenshots; bestehende Tests für Checkbox, Dauer, Tagesoffset, 0, Entwurf und Validierung grün. |
| INT-004 | Bestanden | Details-Screenshot; vorhandene Notiz-, Kartenanzeige-, Bündel- und Navigationswege weiterverwendet. |
| FUNC-001 | Bestanden | Historie liest gespeicherte Einträge und Pausen in je einer Abfrage; Scheduler bleibt Quelle für geplante Instanzen. Bestehende Daten-Tests für Start, Zielstatus, DST, `no_entry` und historische Korrekturen grün. |
| FUNC-002 | Bestanden | Vollständige Testsuite inklusive Gruppen-, Bündel-, Lifecycle- und Korrekturtests grün. |
| FUNC-003 | Bestanden | 320/360/390 dp, Textskalierung 1,5, lange Liste, stabile Zeilen-Keys; Analyse ohne Befund. |

## Testweg und Grenzen

- `flutter test -j 1 --reporter compact`: vollständige Suite bestanden.
- `flutter analyze` für die geänderten Bereiche: ohne Befund.
- `dart format` auf den geänderten Dart-Dateien ausgeführt.
- Die Testschriften stammen aus dem lokalen Flutter-SDK; ihre Lizenztexte liegen in `test/assets/`.
- Kein Android-/iOS-Gerätescreenshot: `adb` konnte im Sandbox-Lauf keinen Daemon starten. Die obigen Bilder stammen aus der Flutter-Widget-Runtime mit echtem Rendering, nicht aus dem HTML-Prototyp.
- Ein Vorher-Screenshot derselben Flutter-Fixture wurde vor der Umstellung nicht aufgenommen; der Vorher-Vergleich nutzt IMG-001/002/003 aus dem Handoff.

Lokaler Start: `flutter pub get` und `flutter run` im Repository. Die Dichte
liegt unter **Optionen → Kartenanzeige → Sehr kompakte Listen**; Dark/Light
ist unter **Optionen → Dunkles Design** umschaltbar.
