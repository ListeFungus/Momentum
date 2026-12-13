# Minimal Checklist 2.0 – verbindliche Umsetzungsspezifikation

Stand 13.12.2026 · Quellen-IDs und Freigabe siehe [README](README.md) und [manifest.json](manifest.json).

**Priorität bei Konflikten:** ausdrücklich bestätigtes Ziel und bestehende fachliche Regeln vor Demo-Verhalten; PNGs + HTML bestimmen das Aussehen der neuen Listen. Bei rein visuellen Abweichungen ist der Screenshot maßgeblich; die HTML-Quelle liefert dessen Maße/Tokens. Native Flutter-Anpassungen dürfen das Zielbild nicht zu großen Einzelkarten zurückentwickeln. Keine zusätzlichen Funktionen außerhalb dieses Umfangs.

## 1. Gestaltungsreferenzen

| ID | Ansicht | Datei | Aussage |
|---|---|---|---|
| IMG-001 | Dark, kompakt | [PNG](references/momentum-minimal-checklist.png) | Hierarchie, Gruppen, Abstände, alle Ja/Nein-Zustände, Zahlen-/Uhrzeiteingabe |
| IMG-002 | Light, kompakt | [PNG](references/momentum-minimal-checklist-light.png) | Gleiche Geometrie, helle Kontraste |
| IMG-003 | Dark, aufgeklappt/gescrollt | [PNG](references/momentum-minimal-checklist-details.png) | Detailbereich inline, Position der Eingabe stabil |
| PROTO-001 | Interaktionsentwurf | [HTML](prototypes/momentum-minimal-checklist.html) | CSS-Tokens, Maße und Demo-Interaktion; Beispieldaten und Demo-Steuerung nicht übernehmen |

### VIS-001 – Seitenstruktur (IMG-001/002)

- Kompakte Kopfzeile mit Datum, Anzahl erfasster Einträge, schlankem Fortschrittsbalken; darunter bestehende Ansichtsauswahl. Projektfilter links, einmalige Verlaufslegende rechts. Keine Überschriften je Projekt und keine wiederholten Texte „Tracking“, „Noch offen“, „Projekt: …“ in den Zeilen.
- Bestehende Datumsnavigation, Tabs (inkl. Dringlichkeit und Gruppen) und globale Navigation erhalten; Beispiel-Branding und Theme-Schalter nicht zusätzlich duplizieren. Bestehende Theme-Steuerung verwenden. Keine Demo-Reset-Taste. Datum, Namen, Projekte, Zähler dynamisch aus der echten Ansicht, nicht aus Referenzdaten.
- Zwei visuell getrennte zusammenhängende Flächen: „Offen · n“ und „Erfasst · n“. Offene Fläche neutral, erfasste Fläche dezent grünlich, **nicht** als Erfolgsbewertung. Nur je Abschnitt ein gemeinsamer Container, keine individuellen Karten, Rahmen, Schatten oder Chip-Stapel. Dünne Trennlinien innerhalb der Sektion. Der erfasste Abschnitt ist einklappbar; bei leeren Abschnitten kurze hilfreiche Meldung oder Platz sparend ausblenden, ohne offene Arbeit zu verbergen.
- Ziel am 390 × 844 Referenzviewport: acht kompakte Beispielzeilen im sichtbaren Bereich (im HTML-Prototyp berichtet, in Flutter neu messen). Navigation/Safe Areas können Platz reduzieren; keine funktionalen Controls für eine künstliche Zielzahl entfernen. Ergebnis mit Referenz vergleichen und Abweichung begründen.

### VIS-002 – Standardzeile (IMG-001/002)

Dreispaltiges Layout: links 3 dp Projektfarbstreifen (ca. 34 dp hoch, leicht gerundet), Mitte flexibler Textbereich, rechts Eingabebereich. Titel 14 dp, mittlere bis kräftige Schrift (ca. 650/700), kleiner Chevron unmittelbar am Titel; optional Notizindikator. Unter dem Titel die sieben Tagesmarker, sofern wiederkehrend. Keine technischen Typ-Labels. Für einmalige Aufgaben keine künstliche Historie. Kein Platzhalter für fehlende Metadaten.

| Eigenschaft | Referenzwert aus HTML/CSS (dp-Ziel, nicht harte Pixelbindung) |
|---|---|
| Außenabstand Liste | 14 (bei schmaler Breite 8) |
| Gruppenradius / Gruppenabstand | 12 / 8 |
| Standard-Zeilenhöhe | min. 62, typisch 62–68 |
| Innenabstand der Zeile | links 10, rechts 8, vertikal 4 |
| Abstand Streifen/Text/Eingabe | 9, bei sehr schmaler Ansicht 6 |
| Trennlinie | 1, eingerückt ca. 12 |
| Verlauf | 7 × 12 × 12, 4 Abstand, Radius 3, letzter Marker umrandet |
| Eingabetasten | je min. 48 × 48 Touchfläche, sichtbare Fläche ca. 44 × 40, Radius 9 |
| Abstand Nein/Ja | 8, insgesamt 104 breite Eingabezone |
| Zahlfeld | Referenz 72 × 42 plus Einheit und Speichertaste; flexibel breiter bei Bedarf |
| Detailbereich | Trennlinie, Einzug am Titel, vertikal ca. 12/14, 10 Abstand zwischen Inhaltsgruppen |

Die Buttons stehen unabhängig vom Text rechts auf derselben Achse. Keine festen Höhen für mehrzeilige Namen/Fragen, Fehler, Puffer-/Fälligkeitswarnungen, große Textskalierung oder komplexe Eingaben. Name darf umbrechen. Bei schmalen Breiten notfalls die Eingabe in eine zweite Zeile setzen, keine Überlagerung und kein horizontales Scrollen. 48-dp-Hitbox auch für den Titel/Expand-Bereich, Chevron darf optisch klein sein. Projektfarbe nur als Zuordnungsmarkierung, nicht als Erfolgsfarbe; ohne Projekt neutraler Marker. Projektname in Details/Filter, für Screenreader auch im kompakten Zustand zugänglich. Notwendige individuelle Fragestellung bleibt sichtbar, wenn der Name allein die Antwort nicht eindeutig macht.

### VIS-003 – Themes und Farben (IMG-001/002, PROTO-001)

Referenzpalette aus unverändertem HTML; als semantische Tokens ins vorhandene Theme integrieren. Keine globalen Themeänderungen ohne Notwendigkeit. Beispiel-Projektfarben kommen in der App aus Projektdaten, nicht aus einer festen Liste.

| Token | Dark | Light |
|---|---|---|
| Hintergrund | #14191C | #F4F6F5 |
| Offen-Fläche | #1B2226 | #FFFFFF |
| Erfasst-Fläche | #1A2924 | #E5F1E9 |
| Text | #EEF2F1 | #202C28 |
| Sekundärtext | #A9B5B7 | #53655E |
| Trennlinie | #333E42 | #D6DFDB |
| Akzent | #94D0B1 | #216744 |
| Kontrollfläche | #293338 | #EDF1EF |
| Erfolg-Füllung | #316849 | #B9DFC5 |
| Misserfolg-Füllung | #7A4147 | #F0C4C6 |
| Fehlender Eintrag | #3C484E | #D6DEDB |
| Outline | #5B676B | #8D9B95 |
| Erfolgsrahmen | #9DE2BB | #236541 |
| Misserfolgsrahmen | #F2A4A8 | #9B353E |
| Erfasster Messwert | #436879 | #436879 |

Bei unvermeidbarem Kontrastproblem Token minimal korrigieren, nicht das Konzept austauschen. Textkontrast (normal 4,5:1), nicht-farbige Statussymbole, Screenreader-Semantik und sichtbarer Fokus sicherstellen. Schrift aus App-Theme, kompakte Hierarchie beibehalten; native Icons statt Text-Emoji. Sehr dezente Animation (ca. 150–250 ms), reduzierte Bewegung respektieren, keine störenden Listenverschiebungen bei Eingaben.

### VIS-004 – Verlaufsdarstellung (IMG-001/002)

Sieben **Kalendertage** älter → ausgewählter Stichtag einschließlich; letzter Tag umrandet. Grün + ✓ = Erfolg; Rot + × = Misserfolg; neutral gefüllt + Punkt = kein Eintrag/offen; gestrichelter Umriss + Strich = nicht vorgesehen; Blau/Graublau + Quadrat = erfasster neutraler Messwert. Tooltip/Semantik mit konkretem Datum und Bedeutung, Legende einmal statt je Zeile. Keine Verwechslung des Antwortsymbols (× = Nein, ✓ = Ja) mit dem Ergebnis im Verlauf (Erfolg/Misserfolg). Bei reinen Trackern keine Rot-Grün-Bewertung ohne fachliche Grundlage. Der im früheren Ideenvergleich erwähnte Mini-Balkenverlauf ist **nicht** das ausgewählte Design; hier gelten sieben Statusmarker wie im Prototyp. Individuelle Kennzahlen werden im Detailbereich erhalten, nicht durch einen hartcodierten 7-Tage-Prozentsatz ersetzt.

### VIS-005 – Dichte-Einstellung

Standard (Default): Verlauf sichtbar, Ziel 62–68 dp. Sehr kompakt: Ziel 48–56 dp, Verlauf in ausgeklappten Details statt in der kompakten Zeile; Fälligkeit, notwendige Fragestellung und Fehlermeldungen bleiben sichtbar. Die Wahl ist eine reine Anzeigepräferenz, keine neue Aufgabeinstellung. Bestehende Anzeigeeinstellungen (eingeklappt/ausgeklappt/merken, optional nur eine offen) orthogonal beibehalten. In vorhandene Anzeige-Einstellungen integrieren, keine zusätzliche große Toolbar nötig. HTML-Demo enthält nur Standard; Sehr kompakt stammt aus dem im Chat bestätigten Umschalter-Entwurf, nicht aus den PNGs.

## 2. Interaktion und bestehende fachliche Logik

### INT-001 – Ja/Nein/neutral

Zwei Tasten, links Nein (×), rechts Ja (✓), beide neutral solange keine Auswahl. Auswahl mit einem Tipp, optisch markiert. Erneuter Tipp auf dieselbe Auswahl → neutral; Wechsel auf andere Taste → neue Antwort. Beide Werte sind erfasst; Erfolg richtet sich nach `successValue`, nicht der Taste. Beispiele aus IMG-001/002: Meditieren = Ja erfolgreich grün; Handy im Bett benutzt? = Nein erfolgreich grün; Dehnen = Nein nicht erfolgreich rot. Bei umgekehrter Erfolgsregel kann Ja rot sein. Vorhandene Speicherrouten, Rückgängig und historische Datumsdialoge wiederverwenden. Bei fehlgeschlagenem Speichern vorherigen Zustand beibehalten/wiederherstellen und verständliche Fehlermeldung. Keine falsche Erfolgsmeldung.

### INT-002 – Abschnitte, Filter und Fortschritt

Offene reguläre Habits vor offenen reinen Trackern, Bündel in fachlich sinnvoller vorhandener Reihenfolge integrieren; keine separaten obligatorischen Tracking- oder Projektüberschriften. Nach **erfolgreicher Speicherung** eines Ja/Nein- oder Wert-Eintrags (auch Nein oder 0) in „Erfasst“, Rücknahme zurück nach „Offen“. Einmalige Checkbox: angehakt → erfasst, zurückgenommen → offen. Zähler und Balken folgen dem Bearbeitungsstand der gewählten Ansicht/Filterung, nicht der Erfolgsquote. Erfasster Abschnitt vollständig einklappbar mit sichtbarem Zähler. Filter „Alle Projekte“, konkrete dynamische Projekte und „Ohne Projekt“. Keine Aufgabe allein aufgrund einer Farbzuordnung ausblenden. Statusreihenfolge stabil, kein Scrollsprung nach Speichern; bei Rückgängig ursprüngliche fachliche Werte/Metadaten und sichtbaren Zustand soweit sinnvoll wiederherstellen.

**Fachliche Auslegung für historische Sonderfälle:** `TaskEntryStatus.noEntry` ist laut Code resolved, aber kein echter Messwert und keine gegebene Ja/Nein-Antwort. Bestehende Missed Policy, Puffer, Carryover und automatische Auflösung beibehalten. Ein automatisch abgeschlossener Fall ohne Eingabe darf weder als offenes editierbares Standardhabit wieder auftauchen noch als tatsächlich erfasst oder erfolgreich gezählt werden. Im abgeschlossenen Bereich ausdrücklich „Kein Eintrag“/vorhandenes Statuslabel anzeigen; bei gemischten Fällen bei Bedarf neutralen Abschnittstitel „Abgeschlossen“ mit tatsächlichem Erfasst-Zähler verwenden. Diese Klarstellung ist eine fachlogiktreue technische Ableitung, keine Änderung der bisherigen Berechnung. Echte Fälligkeiten/Puffer/Warnungen aus `_entryTimingLabel` auch in kompakter Ansicht anzeigen. Bestehende Dringlichkeitssortierung nicht durch die Habit-Sortierung ersetzen.

### INT-003 – Eingaben nach Typ

| Modus | Kompakt | Details/Fehler |
|---|---|---|
| Ja/Nein-Habit, Habit-Checkbox (bestehende Semantik) | × / ✓ | Frage, gewünschte Erfolgsantwort, Notiz, Auswertung |
| Einmalige/gewöhnliche Checkbox | Eine Checkbox rechts | Status, Fälligkeit, bestehende Aktionen |
| Zahl | Kompaktes Zahlenfeld + Einheit + ✓ Speichern rechts | Validierung, Fehler, vorhandene Ziele/Kennzahlen |
| Dauer | Wert und bestehende Einheit + ✓ Speichern | Gültige bestehende Dauerformatierung, keine neue Umrechnung |
| Uhrzeit | HH:MM + ✓ Speichern | Bezugstag/Datum der Uhrzeit (Vortag, Bezugstag, Folgetag), korrekte Datumsausgabe |

Einheit niemals unklar machen; HTML-Demo blendet Einheit unter 350 px aus, das ist keine Produktionsanforderung. Falls nötig Eingabe umbrechen. 0 ist gültig wenn bestehende Regel es zulässt; leer/ungültig ist nicht 0 und nicht erfasst. Dezimaltrennzeichen, Dauer, Tagesoffset, vergangener Bezugstag, Abbruchdialog und `ValueDraftScope` erhalten. Kein Entwurfsverlust bei Klappen, Scrollen, Filter-, Tab- oder Datumswechsel; bestehende Speichern/Verwerfen/Abbrechen-Semantik weiterverwenden. Keine Änderung der fachlichen Pflichtfelder, Werteziele oder Rohwerte. Bei reinem Tracking ist ein erfasster Wert keine Zielerreichung.

### INT-004 – Details (IMG-003)

Tipp auf Namen/Chevron öffnet direkt unter derselben Zeile. Eingabe bleibt oben rechts an derselben Stelle. Dünne Linie; danach Projektname mit Farbpunktsymbol links, Wiederholung/Fälligkeit rechts oder responsiv umbrechend; Beschreibung und ggf. Frage; Erfolgsregel bei Ja/Nein; vorhandene individuell konfigurierte Kennzahlen und Ziele; bei Uhrzeit Tagesoffset; Notiz (Textfeld bzw. gleichwertige vorhandene Editierfunktion); unten „Details & Auswertung ›“ links und „Optionen ⋯“ rechts. Notizindikator in der Hauptzeile wenn vorhanden. Keine doppelte Ja/Nein-Eingabe im Detailbereich. Optionen öffnen echte vorhandene Aktionen: Notiz, Details, Kartenanzeige, Bearbeiten, Pausieren (falls erlaubt), Bündeln/Bündel-Auswertung (falls relevant), Papierkorb mit bestehender Schutzlogik. Notizen zuverlässig persistieren; Demo speichert nur im Speicher. Keine stub-Toast-Dialoge statt echter Navigation. Individuelle Kennzahlen „Keine Kennzahl“ respektieren, nicht automatisch mit 4/7 ersetzen. Bei sehr kompakter Darstellung Verlauf im Detailbereich ergänzen. Vorhandene Expansionseinstellungen und Datum-/Instanzidentität erhalten. Fokus/Entwurf beim Umsortieren nicht verlieren.

## 3. Technische Leitplanken (DOC-001)

Gezielt relevante Stellen in `main` bei Planung gelesen. Codex prüft den aktuellen lokalen Stand und vorhandene Änderungen, nicht blind historische Zeilennummern übernehmen.

| Pfad/Komponente | Bekannter Befund / Änderungsziel |
|---|---|
| `lib/features/aufgaben/presentation/widgets/task_card.dart` | Gemeinsame TaskCard mit ExpandableCardContent, Projektstreifen, großen Kartenflächen, Popup-Menü, konfigurierten Kennzahlen und Input-Widgets; primärer Umbaupunkt. |
| `lib/features/aufgaben/presentation/aufgaben_screen.dart` | Habit-Sektionen nach booleanValue, separate Tracking- und Projektgruppen, 24dp Außenabstand / 28dp Abschnittstrennung / 12dp Kartenabstand. Gruppierung und Renderpfad verdichten, Status fachlich korrekt auswerten, vorhandene Callback-Routen erhalten. |
| `.../widgets/task_modes/boolean_habit_input.dart` | Bereits zwei Segmente, emptySelectionAllowed, successValue, Notizaktion. Kompakte direkte Eingabe; keine neue Semantik. |
| `.../widgets/task_modes/checkbox_task_input.dart`, `value_task_input.dart` | Checkbox sowie Zahlen-/Dauer-/Uhrzeiteingabe, bestehender Parser, ValueDraftScope, Datumsoffset, Fehlerbehandlung. An Layout anpassen, nicht neu erfinden. |
| `lib/core/settings/card_display_scope.dart` und zugehöriger Repository-Code | Compact/Expanded/Remember, RestrictToOne und Identitäten. Bestehende Einstellungen erhalten, neue Dichte wenn nötig klein und ohne Schemaänderung integrieren; bei zwingender Schemaänderung Freigabe einholen. |
| `lib/features/aufgaben/data/task_for_date.dart`, `task_entry_status.dart`, `task_capture_mode.dart`, `task_value_type.dart` | `isCompleted` ist positive Completion; `isAnswered` nutzt resolved inkl. no_entry. Niemals positive Completion als Synonym für bearbeitet verwenden. |
| `lib/features/aufgaben/data/aufgaben_repository.dart` und bestehende Analytics-Helfer | Aktuellen Status und Historie aus echten Daten ableiten, kein duplizierter Datenpfad. |
| Bestehende Projekt-/Gruppen-/Bündel-/Dringlichkeitsansichten | Gemeinsame Zeilenlogik nutzen soweit passend. Gruppentab exklusiv, Gruppenabschluss und atomare Teilaktion, Bündelberechnungen und Filterregeln erhalten. Keine Umgestaltung anderer Screens über die Listen hinaus. |
| `docs/10_tasks_habits/phase_15_card_metric/card_metric_plan.md` | Konfigurierte Kennzahlen, Stichtag, Datenbasis und keine Ersatznull verbindlich erhalten. |
| `docs/10_tasks_habits/phase_21_test_improvements/daily_overview_groups_plan.md` | Gruppen-/Tracker-Regeln, Ja/Nein bearbeitet ≠ erfolgreich. |
| `test/features/aufgaben/presentation/habits_long_list_test.dart` | 20 Tracker dürfen offene Habits nicht verdrängen. Test an neuen sichtbaren Abschnittstitel anpassen, Verhaltensassertion erhalten und erweitern. |

### FUNC-001 – Datenwahrheit / Historie

Verlauf für die tatsächliche Instanz bzw. den angezeigten Stichtag aus vorhandener zeitabhängiger Definition, Wiederholungs-/Planungsregel, Status und Messwerten ableiten. Kein künstlicher Erfolg, keine Ersatznull; nicht vorgesehene Tage sowie vor Start liegende Tage nicht als Misserfolg behandeln. Fachlich automatisch als Misserfolg aufgelöste Fälle nur dann rot, wenn vorhandene Regel den Status tatsächlich so bewertet. Vergangene Ansichten enden am ausgewählten Stichtag und berücksichtigen nachträgliche Korrekturen. Zukunft nicht prognostizieren, Zukunftstage nicht als fehlende historische Eingaben behandeln (vorhandene „Stand heute“-Konvention nutzen). Lokal-normalisierte Kalendertage/DST beachten. Dringlichkeit/Carryover gemäß vorhandener Stichtagsdefinition, keine stillen Änderungen von Fälligkeiten. Konfigurierte Kennzahlen und deren Zeitraum/Zielbasis erhalten. Historie gesammelt laden oder existierende Daten bündeln; keine N+1-Abfragen/Cloud-Aufrufe pro Zeile und kein doppeltes Speichern.

### FUNC-002 – Bestehende Funktionen erhalten

Bestehende Repositories, Eingabecallbacks, Persistenz, Status-/Ziel-/Missed-Policy-/Puffer-/Carryover-Logik, historische Korrektur, Undo, Pause, Papierkorb, Projektdaten, Gruppen und Bündel bleiben fachlich gleich. Bestehende exklusive Zuordnung im Gruppentab bleibt erhalten; Gruppenaktion überschreibt kein bewusstes Nein, erfordert gültig gespeicherte Pflichtwerte, keine erfundenen Messwerte. Projektfilter und Gruppierung sind Anzeige, keine Datenmutation. Bei Bündeln bisherige Ergebnis-/Verknüpfungsdarstellung und Auswertung erhalten; nur kompakter darstellen, soweit sinnvoll. Einmalige Aufgaben behalten ihre Fälligkeit und Checkboxfunktion. Keine Migration von fachlichen Daten. Kein Entfernen einer vorhandenen Aktion, nur Verlagerung in Details/Optionen.

### FUNC-003 – Effizienz und Stabilität

Lazy/virtualisierte Listen nutzen, nicht alle Karten vorab als große Widgetbäume erzeugen; keine unnötigen IntrinsicHeight-/Shadow-Berechnungen je Zeile. Stable keys pro Aufgabe/Datum, Entwurfsspeicher und Expansion-Session erhalten. Historie und Kennzahlen nicht bei jedem UI-Klapper neu laden; Datenänderungen gezielt aktualisieren, nach Filter-/Tab-/Datumswechsel korrekt bleiben. Keine externen Pakete ohne Bedarf/Freigabe. Lade-, Leer-, Fehlerzustände und lange Titel bei 320/360/390 dp und großer Schrift ohne Overflow. Eingabeflächen mind. 48 dp, Focus/Screenreader inkl. Antwort, Erfolgsregel, Datum, Notiz und Projekt; Status nicht nur Farbe.

## 4. Abnahmematrix (Soll; noch nicht in Flutter geprüft)

| ID | Quellen | Prüfkriterium |
|---|---|---|
| VIS-001 | DEC-001/002/003, IMG-001/002 | Screenshot gleicher Beispieldaten und 390×844 dp: offene und erfasste Flächen, kompakter Kopf, kein Projekt-/Tracking-Überschriftenstapel, keine Einzelkarten. Sichtbare Zeilen zählen; Vergleich zum Ziel 8 dokumentieren. |
| VIS-002 | DEC-001/003, IMG-001/002 | Standardzeilen ca. 62–68 dp bei kurzen Namen, Eingaben rechts, 48dp Hitbox, Streifen links, Chevron/Notiz korrekt; langer Name und notwendige Frage bleiben lesbar. |
| VIS-003 | DEC-003, IMG-001/002, PROTO-001 | Dark/Light-Screenshots mit neutralem offenen und dezentem erfasstem Hintergrund, passenden Zustandsfarben und lesbarem Kontrast. |
| VIS-004 | DEC-001/003, IMG-001/002 | Sieben Marker in korrekter zeitlicher Reihenfolge; fünf unterschiedliche Zustände inkl. nicht vorgesehen und neutralem Messwert; einmalige Aufgabe ohne Verlauf. |
| VIS-005 | DEC-003 | Wechsel Standard ↔ Sehr kompakt; kompakt ca. 48–56 dp, Verlauf nur in Details. Anzeigepräferenz bleibt nach Neustart; Expansionseinstellungen weiterhin unabhängig. |
| INT-001 | DEC-001/003, IMG-001/002, PROTO-001 | Ja, Nein, Wechsel, gleiche Auswahl neutral, Undo; invertierte Erfolgsbedingung in beiden Antwortzuständen; Fehler und historischer Dialog. |
| INT-002 | DEC-001/003, IMG-001/002 | Nach erfolgreichem Speichern korrekt verschoben, Zähler/Balken aktualisiert; Erfasst einklappbar; Filter korrekt; offene Habits vor 20 Trackern; no_entry nicht als erfasst zählen; Dringlichkeit/Puffer erhalten. |
| INT-003 | DEC-003, IMG-001/002, PROTO-001 | Checkbox, Zahl inkl. 0/Komma, Dauer, Uhrzeit und Tagesoffset; ungültig/leer → Fehler statt Erfassung; Entwurf bleibt nach Abbruch, Klappen, Filtern und Datumswechsel gemäß bestehender Schutzlogik erhalten. |
| INT-004 | DEC-003, IMG-003 | Screenshot aufgeklappter Zeile; Eingabe positionstreu; echte Notizpersistenz, Detailnavigation, Optionen, Kennzahlen und bestehende Klapppräferenzen. |
| FUNC-001 | DEC-003, DOC-001 | Test wiederkehrend/nicht geplant/vor Beginn/vergangen/zukünftig, DST, no_entry, fehlende Einträge, reine Messwerte, Zielstatus und historische Korrektur; kein N+1. |
| FUNC-002 | DEC-003, DOC-001 | Bestehende Gruppen-/Bündel-/Status-/Lifecycle-/Korrektur-/Kennzahlen-Tests bleiben grün. Keine doppelte Erfassung im Gruppentab oder unbeabsichtigte Änderung an Regeln/Rohwerten. |
| FUNC-003 | DEC-003, DOC-001 | Schmale Screens (320/360), 390, große Schrift, lange Liste und Fehler-/Leerzustände ohne Overflow; gezielte Prüfung von Query-/Build-Verhalten und stabilen Keys. |

## 5. Codex-Verifikation / Stop-Bedingung

1. Vorher-Screenshot derselben relevanten echten Flutter-Ansicht und Ist-Status erfassen, wenn lokal lauffähig. Beispieldaten über lokale Testfixture, keine produktiven Daten bearbeiten. Vorhandene Tests/Fixtures zuerst nutzen.
2. Nachher-Screenshots: Dark, Light, ausgeklappte Zeile, 320/360 schmal, Standard 390×844, sehr kompakt, Aufgaben und Werte-/Uhrzeittracker. Mit IMG-001/002/003 im gleichen Zustand nebeneinander vergleichen; visuell abweichende große Karten, Abstände, übergroße Buttons, Hierarchie, verlorene Funktionen vor Abschluss korrigieren. Keine künstliche Pixel-Toleranz behaupten; native Unterschiede dokumentieren. Bei nicht verfügbarer Runtime keine visuelle Abnahme behaupten; Testweg und Blocker festhalten.
3. Geänderte Dart-Dateien formatieren; gezielte Widget-/Repository-Tests und Analyzer; abschließende gesamte `flutter test`-Suite soweit ausführbar. Bestehende Testfehler von neuen Regressionen unterscheiden. Keine Tests löschen, um grün zu werden.
4. Ergebnisse pro ID mit bestanden/fehlgeschlagen/nicht geprüft, Screenshot-Pfad, relevantem Befund, ggf. Korrektur/Nachtest. Messwert sichtbarer Zeilen mit Viewport, Theme, Daten und Skalierung. Keine redundanten Vollreviews; nach erfüllt oder echtem Blocker stoppen. Keine APK/Veröffentlichung/Push ohne Auftrag.

## 6. Nicht-Ziele und bewusst getroffene Auslegungen

Keine globale Umgestaltung von App-Logo, Hauptnavigation, Kalender oder Analyse-Screens; Prototyp zeigt nur eine vereinfachte Navigation. Keine Habit-Matrix, Tiles, Focus-Modus oder neue Analytics-Funktion. Standard und Sehr kompakt plus bestehende Aufklappfunktion genügen. Abschnittsname „Erfasst“ statt „Erledigt“ für Habits bewusst gewählt: ein Nein kann beantwortet und trotzdem ein Misserfolg sein. Historische no_entry-Ausnahme, responsive Umbrüche, Semantik und Integration des Filters/der Dichtepräferenz sind technische Ableitungen, keine neue Fachregel. Exakte Position der Dichte-Einstellung im vorhandenen Einstellungsmenü und native Umsetzung der Notiz bleiben Codex überlassen, solange sichtbares Ziel und Funktionen erhalten bleiben. Die genaue Anzahl sichtbarer Zeilen in der tatsächlichen App ist noch zu messen.
