# Bündelbedienung: UX/UI-Audit und Umsetzung

**13. Dezember 2026 · Modus Operate · Android, Deutsch.** Geprüft wurde die Habit-Tagesliste mit „Test-Fasten: Zuordnung korrigieren“ auf dem 360-dp-Emulator: geschlossene Karte, Aufklappen, erste und zweite Eingabe sowie geöffnete Tastatur. Ein Widgettest deckt zusätzlich 320 dp bei 150 % Schriftgröße ab. Die Prüfung folgt den 13 Dimensionen von `uxui-audit`; `impeccable` dient der gezielten Überarbeitung des bestehenden Bedienmusters.

## Stärken

- Das Bündel verbindet zwei eigenständige Trackings; Eingaben bleiben an den Teilwerten, und das Ergebnis wird daraus abgeleitet.
- Der Bezugstag und das tatsächliche Datum der Uhrzeit sind im Editor dauerhaft lesbar. Das ist bei Fasten über Mitternacht wichtig.
- Entwürfe liegen oberhalb der Karte und überstehen Einklappen und Ansichtswechsel.

## Befunde

| Schwere | Dimension | Befund und Wirkung | Umsetzung |
| --- | --- | --- | --- |
| 3 · schwer | Bedienbarkeit, kognitive Last | Nach dem Aufklappen erscheinen Auswertung, Beschreibung und beide vollständigen Formulare. Die zweite Eingabe liegt weit unten: [aufgeklappt](expanded-before.png), [weiter gescrollt](scrolled-before.png). | Beide Teilwerte stehen sofort als kurze Zeilen mit Status und Aktion bereit. Nur das gewählte Formular wird angezeigt; nach dem ersten Speichern öffnet sich der noch fehlende zweite Wert: [aufgeklappt](expanded-after.png), [Eingabe](editor-after.png). |
| 3 · schwer | Interaktion, Fehlervermeidung | Der schwebende „Erstellen“-Button bedrängt bei offener Tastatur die Speichern-Aktion: [vorher](keyboard-before.png). | Während die Tastatur sichtbar ist, verschwindet er. Die Eingabe scrollt beim Öffnen in den sichtbaren Bereich: [nachher](keyboard-after.png). |
| 2 · mittel | Informationshierarchie | Die drei Kopfsymbole drücken den langen Bündelnamen auf zwei Zeilen; der wichtige Eingabeschritt ist nur hinter dem Chevron zu finden: [vorher](collapsed-before.png). | Im Kopf bleiben Aufklappen und Optionen. Die Auswertung ist als beschriftete Aktion in der geöffneten Karte und im Menü erreichbar: [nachher](collapsed-after.png), [geöffnet](expanded-after.png). |
| 2 · mittel | Visuelle Gestaltung, Nutzerziel | Eine große Kennzahlfläche und Beschreibung stehen vor den Eingaben, obwohl die Tageserfassung der nächste Schritt ist: [vorher](expanded-before.png). | Ergebnis und Erfassungsstand stehen knapp oben; Beschreibung, gewählte Kennzahlen und Auswertung folgen den beiden Eingabezeilen: [nachher](expanded-after.png). |
| 2 · mittel | Sprache, Eingabe | Im fokussierten Uhrzeitfeld erscheint „Uhrzeit“ zugleich als Feldname und Einheit: [vorher](keyboard-before.png). | Die doppelte Einheit entfällt; Datumsauswahl und Bezugstage bleiben erhalten: [nachher](keyboard-after.png). |

## Prüfung und Grenzen

Der Widgettest prüft den gezielten Editorwechsel, den automatischen Schritt zum zweiten Wert, Entwurfserhalt nach Einklappen, eindeutige Screenreader-Aktionsnamen sowie ein 320-dp-Layout mit 150 % Schrift. `flutter analyze`, die vollständige Flutter-Testsuite und der Android-Build sind grün. Der finale Build wurde auf demselben Emulator installiert; die App-Datenbank war vor und nach dem Austausch bytegleich. Der Impeccable-Webdetektor ist für Flutter-Android nicht anwendbar; die Bewertung stützt sich auf die gerenderte App und Widgettests.

Nicht geprüft wurden Tablet, Querformat, dunkles Theme, eine vollständige Screenreader-Fokusfolge und reale Messwertänderungen im vorhandenen Emulator-Datensatz. Die Speicherung selbst ist durch die bestehenden Repositorytests abgedeckt.
