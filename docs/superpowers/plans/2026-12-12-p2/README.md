# Momentum · Die neun P2-Issues

**Spezifikation und Prüfplan v1 · 12.12.2026**  
[Master-Prompt für Codex](CODEX.md) · [Quellen und Kriterien als JSON](manifest.json) · [geprüfter Ausgangsstand](https://github.com/ListeFungus/Momentum/tree/e0214bfa933f748fd0e7a0b063bb7672c51af59e)

Ziel ist ein kürzerer Weg vom Lesen einer Aufgabe zum Handeln. Ein täglicher Habit bleibt zwischen vielen Trackings erreichbar. Projekt und Kalender bearbeiten dieselbe Instanz. Bei einem Zeitintervall ist vor dem Speichern klar, welche Quelle an welchem Tag in die Rechnung eingeht.

**Arbeitsstand** · `ListeFungus/Momentum`, `codex/p2-momentum` ab `main@e0214bf` einschließlich PRs #34 und #35. Master-Skill L2/L4, autonom, gründlich, ChatGPT normal, Codex sparsam. Phasen 01–03 stützen sich auf vorhandene Tickets und Originale. 04–06 beschreiben die Bedienung und die visuellen Prüffälle, 07–09 die technischen Entscheidungen, Reihenfolge und Übergabe. 10–14 folgen mit Implementierung, Messung, Tests, Abnahme und Dokumentation. Diese Akte hält den Plan fest. GitHub Issues bleiben die laufende Statusquelle.

## 1 · Prüfergebnis und Reihenfolge

Die neun verlinkten Titel sind der feste Umfang. Stand der Prüfung waren neun offene P2-Issues ohne Kommentare oder eingetragene Blocker. Alle Abnahmekriterien unten sind noch zu belegen. Das Sammel-Issue bündelt den Auftrag und zählt nicht als weitere Funktion.

| Schritt | Original und Quelle | Befund am Ausgangsstand | Auftrag |
|---|---|---|---|
| A | [#5 Projektansicht: direkte Aufgaben- und Habit-Eingabe auf dem Handy nachtesten](https://github.com/ListeFungus/Momentum/issues/5) · N01 | Eingaben und vier Tests vorhanden | Verhalten absichern, Handyabnahme ausweisen |
| B | [#4 Links in Aufgabenbeschreibungen direkt öffnen](https://github.com/ListeFungus/Momentum/issues/4) · N02 | Normaler Text | Links und Fehlerrückmeldung ergänzen |
| B | [#6 Aufgabenbeschreibungen ohne Bearbeiten markieren und kopieren](https://github.com/ListeFungus/Momentum/issues/6) · N03 | Auswahl fehlt | Gemeinsam mit #4 umsetzen |
| C | [#9 Uhrzeiteingabe: Tagesbezug als Gestern, Heute und Morgen anzeigen](https://github.com/ListeFungus/Momentum/issues/9) · N09 | Alte Begriffe und Datumsanzeige | Darstellung korrigieren |
| D | [#8 Bündel: Rollen und Berechnungsreihenfolge frei zuweisen](https://github.com/ListeFungus/Momentum/issues/8) · N08 | Quelle 1 fixiert | Entwurf von der Einstiegsquelle lösen |
| E | [#31 Fasten-Korrektur in der Bündeldetailansicht erkennbar machen](https://github.com/ListeFungus/Momentum/issues/31) | Menütext vorhanden, Zulässigkeit unterschiedlich geprüft | Prüfungen angleichen und Bedienung nachtesten |
| F | [#7 Kalender: Aufgaben direkt über ein Kurzmenü erledigen](https://github.com/ListeFungus/Momentum/issues/7) · N04 | Lesedetails und Terminänderung vorhanden | Aktionsmenü für konkrete Vorkommen |
| G | [#32 Willkommensseite bei jedem Kaltstart als zusätzlichen Schritt prüfen](https://github.com/ListeFungus/Momentum/issues/32) | Direkteinstieg vorhanden, Erstorientierung offen | Leeren Start erklären, echten Start nachtesten |
| H | [#33 Tägliche Ja/Nein-Habits bei langer Tracking-Liste leichter erreichbar machen](https://github.com/ListeFungus/Momentum/issues/33) | Reihenfolge für den gemeldeten Fall vorhanden | Langer Emulatorbestand und Regressionstest |

**Abhängigkeiten.** A liefert das Vergleichsverhalten für F, auch wenn das Handy fehlt. B und C liefern die gemeinsamen Widgets für F. C, D und E teilen dieselben Zeitbeispiele. F und H greifen auf `aufgaben_screen.dart` zu. D, E und F berühren ggf. dasselbe Repository. Änderungen dort nacheinander integrieren. G und H im selben Emulatorlauf abschließen. Ein fehlender Gerätenachweis hält die übrigen Schritte frei.

## 2 · Was gilt für alle Schritte?

- Maßgeblich sind [Projektregeln](../../../../AGENTS.md), [Fachbegriffe](../../../../CONTEXT.md), [Trackerregeln](../../../agents/issue-tracker.md) und die Originale in Abschnitt 5. Die Nummern N01–N09 beziehen sich auf den Android-Test. Frühere Planungsnummern sind keine GitHub-IDs.
- **Fest** sind die Ziele der neun Tickets und dokumentierte Fachregeln. **Abgeleitet** sind die nachstehenden Platzierungen, Texte außerhalb wörtlicher Ticketvorgaben, Bedienvarianten und Testgrößen. Sie sind umsetzbare Defaults im autonomen Auftrag. Bei gleichwertiger Umsetzung darf Codex Details anpassen und die Abweichung kurz begründen.
- Maßgeblich ist die gewählte Instanz mit `entry.scheduledDate`. Nach Verschiebung zählt der aktuelle Planungstag. `originalScheduledDate` dokumentiert die Verschiebehistorie. `performedOn` beschreibt die Durchführung. Die tatsächliche Uhrzeit nutzt ihren eigenen `dayOffset`. Ein Bündel liest seine zwei Quellen relativ zum Auswertungstag und erzeugt keine Messwerte. Weder Puffer noch Carryover, Versäumnisfolgen, Versionshistorie, Gruppen, Undo oder Erfolg bei konfiguriertem „Nein“ umdeuten.
- Erhalte das [Material-3-Thema](../../../../lib/core/theme/momentum_theme.dart), die deutschen Begriffe, Kartenpräferenzen und Bedienwege. Bestehende Abstände bevorzugen, z. B. 8 dp innerhalb einer Gruppe, 16 dp Seitenrand, 24 dp zwischen Abschnitten. Neue eigenständige Android-Aktionen mit mindestens 48 × 48 dp Trefffläche. Normaltext mit mindestens 4,5:1 Kontrast prüfen. Beschriftungen umbrechen lassen, Reihenfolge für Fokus und TalkBack beibehalten, Zustand zusätzlich zur Farbe vermitteln.
- Formulare bei großen Breiten nach `MomentumSpacing.formInsets` begrenzen. Schmale Ansichten stapeln, lange Inhalte vertikal scrollen, Tastatur und Systemränder berücksichtigen. Abbrechen und Android-Zurück bleiben erreichbar. Lade-, Leer- und Fehlerzustand trennen. Während Speicherung Doppelaktionen sperren, Erfolg erst nach Commit anzeigen, bei Fehler Eingabe erhalten und Wiederholen ermöglichen.
- **Grenzen** · Kein neues Datenmodell, keine Migration, keine neue Navigation, keine allgemeine Kartenüberarbeitung. #1 Performance, #2 Monatswechsel, #3 Fasten und #30 Zeitzonen sind Regressionsthemen. Keine fremden Issues mitbearbeiten. Kein Abruf privater Daten. Keine neuen Dienste. Für Browserlinks nur eine erforderliche kompatible Abhängigkeit, falls kein bestehender Öffnungsweg genügt.

## 3 · Umsetzung mit Abnahmekriterien

Pfade unter `aufgaben/`, `calendar/` und `projekte/` beginnen bei `lib/features/`. Die für Tests genannten Pfade mit diesen Präfixen beginnen bei `test/features/`. Die fett gesetzten IDs sind die Prüfliste für den Rücklauf.

### A · #5 Projekt direkt bedienen

**Ist.** `projekte/presentation/project_detail_screen.dart` baut in `_inputsFor` je Vorkommen einen `ProjectTaskEntryInput` mit dem gespeicherten Planungstag. `watchProjectDayTasks` und `_visibleDayRows` liefern auch Überträge. `project_task_entry_input.dart` nutzt die regulären Schreibwege. Die vier Fälle in `projekte/presentation/project_completion_test.dart` und der [Nachweis vom 29.10.](../../../10_tasks_habits/phase_21_test_improvements/implemented_changes.md) rechtfertigen einen Nachtest. Das [Update +5](../../../10_tasks_habits/phase_21_test_improvements/update_1_0_0_5.md) ist älter. Die Versionsnummer allein identifiziert den installierten Code daher nicht.

**Vorgehen.** Vor Änderungen in F den Test laufen lassen, danach nochmals über die Gesamtsuite. Bereich nur bei reproduzierbarer Abweichung ändern. Innerhalb der Projektkarte bleiben „Eintrag für …“, Frage und passendes Eingabefeld pro Instanz. Bei mehreren Vorkommen gezielt das ältere wählen. Projektkarte, Projektstatistik und Tagesansicht einschließlich Auswertung nach erneutem Öffnen vergleichen.

- **K05a** · Eine heutige Einmalaufgabe abhaken und wieder öffnen. Bei zwei offenen Instanzen derselben Definition nur eine beantworten. Jeweils genau eine betroffene Zeile, korrekter Status in allen Ansichten. Zukunft, inaktive und unzulässige Einträge erhalten keine neue Eingabe.
- **K05b** · Ja, Nein, als Erfolg konfiguriertes Nein, Zahl, Dauer und Uhrzeit prüfen. Überfälliger Erfolg fragt den Durchführungstag ab. Abbrechen lässt Daten und Entwurf erhalten. Nach Tabwechsel, Speichern, Neustart und bei einer Bündelquelle stimmen Planungstag, gespeicherter Wert und Auswertung. Keine Doppelung.
- **K05c** · Auf dem betroffenen Android-Handy Paket, Version, Buildherkunft, Datum und Ergebnis festhalten. Nur einen nachweisbar passenden Build bewerten. Bei fehlendem Gerät bleibt K05c offen, auch mit grünem Emulator. Ein Update setzt gesicherten Datenbestand, kompatible Signatur und Freigabe für die Installation voraus. Keine Deinstallation oder Datenlöschung.

### B · #4 und #6 Beschreibung lesen, öffnen und kopieren

**Ist.** `aufgaben/presentation/widgets/task_card.dart` zeigt `beschreibung` aufgeklappt als `Text`. In `task_detail_screen.dart` verwenden `_TaskDetailContent`, `_TaskValueDetailContent` und `_OneTimeTaskDetailContent` ebenfalls einfachen Text. `calendar/presentation/calendar_screen.dart` zeigt ihn in `_details`. Im Projektformular dient `TaskAssignmentSection` dagegen der Zuordnung per Checkbox. Diese kurze Auswahlvorschau, Bearbeitungsfelder und eigenständige Projekt- oder Bündelbeschreibungen bleiben unverändert.

**Entscheidung.** Ein gemeinsames Lesewidget, etwa `widgets/task_description_text.dart`, mit getrennt prüfbarer Erkennung und austauschbarer Öffnungsfunktion. Beschreibung an bisheriger Position und im bisherigen Textstil belassen. Mit `trim()` nur Leere prüfen, den ungekürzten gespeicherten Text übergeben. Bei leerem Inhalt entfällt der Platz. Eine durchgängige native Textauswahl über Links und Zeilen hinweg ermöglichen. Kein Zerteilen in einzeln kopierbare Chips. Nur für Sichtbares parsen, Ergebnis bei unverändertem Text wiederverwenden und Gestenerkenner bei Wechsel oder Entfernen freigeben.

- Erkenne vollständige HTTP- und HTTPS-Adressen sowie eigenständige `www.`-Ziele. Nur fürs Öffnen bei `www.` HTTPS ergänzen. Originaltext, Absätze und sichtbare Zeichen bleiben exakt kopierbar. Trenne Satzzeichen und überzählige Schlussklammern, erhalte ausgeglichene Klammern, Pfad, Query und Fragment. Keine Teiltreffer in fremden Schemes, E-Mails oder ungültigen Adressen.
- Vor dem Öffnen URI mit gültigem Host und erlaubtem Schema prüfen. Keine automatische Anfrage oder Vorschau. Links unterstrichen und als Link zugänglich machen. Kurztipp öffnet einmal extern. Langes Drücken, Markiergriffe, Scrollen und Kopieren öffnen weder Browser noch Kartenmenü. Die Karte bleibt wie zuvor bedienbar.
- `pubspec.yaml` enthält keinen direkten URL-Launcher. Zuerst vorhandene Plattformanbindung prüfen, sonst z. B. eine mit dem Projekt-SDK kompatible `url_launcher`-Version samt Lockfile verwenden. Bei fehlendem Handler, negativem Ergebnis oder Exception „Link konnte nicht geöffnet werden“ zeigen. Text bleibt kopierbar. Keine URL mit privaten Parametern protokollieren.

**K04a** · In Karte, drei Detailvarianten und Kalender mit `Siehe (https://example.org/a(b)?x=1#anker).` und zweiter Zeile `www.example.org/test, http://example.org` die drei exakten Ziele über einen Testöffner prüfen. Auf Android einen echten Browserwechsel und die Rückkehr prüfen. Kein Umschalten der Karte.

**K04b** · `javascript:`, `file:`, `intent:`, `mailto:`, `ftp://www.example.org`, leere Hosts und ungültige Texte lösen keinen Aufruf aus. Fehlender Browser führt zu einer verständlichen Meldung ohne Absturz.

**K06a** · Android-Auswahlmenü auf normalem Text und Link öffnen. Teilstück über eine Linkgrenze und anschließend alles kopieren. Inhalt einschließlich Umlauten, führenden Leerzeichen und letzter Leerzeile vergleichen. Keine Änderung an Aufgabe oder Zwischenablage vor explizitem Kopieren.

**K06b** · Lange Beschreibung und ungebrochene URL bei großer Schrift scrollen, Auswahl lösen, ein- und ausklappen und danach andere Karte bedienen. Keine Fehlaktion, keine stehengebliebene Auswahl. Parser separat, Widgets mit Testöffner und kontrollierter Zwischenablage testen.

### C · #9 Den Tag einer Uhrzeit eindeutig zeigen

**Ist.** `aufgaben/presentation/widgets/task_modes/value_task_input.dart` verwendet „Vortag / Gleicher Tag / Folgetag“ und ein kurzes Datum. `_formatOffsetDate` addiert 24-Stunden-Blöcke. Bei Zeitumstellung kann das den falschen Kalendertag anzeigen.

**Entscheidung.** Im bestehenden Uhrzeitfeld die Auswahl auf „Gestern / Heute / Morgen“ für −1 / 0 / +1 umstellen. Direkt dabei ständig lesbar z. B. „Bezugstag 03.11.2026“ und „Uhrzeit am 02.11.2026“ bei Gestern. Bei Platzmangel untereinander. Historisch bedeutet „Heute“ immer der angezeigte Bezugstag. Das Zieldatum aus `calendarAddDays(widget.scheduledDate, offset)` in `lib/core/date/calendar_days.dart` ableiten. Für Überträge das gespeicherte `entry.scheduledDate` durchreichen. Zeitpicker, Rohwert, Entwurfsschlüssel, `performedOn`, Versions- und Bündellogik unverändert lassen. Weder die Bündelerstellung noch den Bestätigungshinweis in E global umbenennen.

- **K09a** · Alle drei Optionen an einem heutigen und einem historischen Eintrag wählen, speichern und neu öffnen. Für Bezugstag 01.01.2026 ergeben sich 31.12.2025, 01.01.2026 und 02.01.2026. Geänderte Systemzeit verändert den Bezug nicht. Gleiches Ergebnis bei Monatswechsel und an beiden Zeitumstellungen in Europe/Berlin mit dokumentierter Testzone.
- **K09b** · Aufgabe, Projekt, vorhandene Bündeleingabe und später Kalender testen. Wechsel ohne Speichern, Validierungsfehler und Abbruch erhalten die vorgesehenen Entwürfe. DB-Vergleich bei identischer Eingabe bestätigt dieselben Minuten und Offsets wie bisher. Vorhandene Korrekturwege nur bei tatsächlich gleicher Eingabe mitziehen.

### D · #8 Rollen bei neuen Bündeln frei festlegen

**Ist.** `aufgaben/presentation/task_value_bundle_create_screen.dart` setzt in `_save` immer `firstTaskId: widget.baseTask.id`. Umbenennen oder Wechsel der Differenzrichtung ändert diese Zuordnung nicht. Die [Regeln aus Phase 13c.1](../../../10_tasks_habits/phase_13_value_analytics/value_analytics_plan.md) zu `Gilt ab`, beiden Rechenrichtungen und Anzeigearten gelten weiter.

**Entscheidung.** Zwei explizit beschriftete Zuordnungen mit „Vertauschen“ reichen für das gewählte Paar. Zwei unabhängig befüllbare Dropdowns könnten irrtümlich zweimal denselben Tracker zuordnen. Der Einstiegstracker bleibt Teil des Paars, kann aber jede Rolle übernehmen.

1. Bündeltyp, „Gilt ab“ und passendes „Weiteres Tracking“ bestimmen. `compatibleTasksForValueBundle` beibehalten. Abfrage an Einstieg, Typ und Datum binden, nicht bei Texteingabe oder Tausch neu starten. Überschriebene asynchrone Ergebnisse ignorieren. Kandidaten leer → „Kein passendes Tracking für diese Auswahl“, Fehler → „Erneut versuchen“. Während Laden oder bei ungültigem Paar Speichern sperren.
2. Darunter zwei Zeilen mit festem Rollentitel und tatsächlichem Quellnamen. Zeitintervall mit „Erster Zeitpunkt“ und „Zweiter Zeitpunkt“, sonst „Erster Wert“ und „Zweiter Wert“. Nutzereigene Bezeichnungen bleiben getrennt editierbar und reisen mit der jeweiligen Quell-ID. Gleiche Namen durch vorhandenen Kontext wie Projekt oder Startdatum unterscheidbar machen. Auswahl stets über IDs.
3. Für Intervall und Differenz beide Zuordnungen per „Vertauschen“ wechseln. Bei Summe beide Quellen zeigen, keine Rechenrichtung vorspiegeln. Kurze Vorschau direkt unter den Rollen, auch bei langen Namen umbrechend. Für die Zeit etwa „Letzte Mahlzeit (Vortag) → Erste Mahlzeit (Bündeltag)“. Keine Beispielmessung als echte Daten anzeigen.
4. Bei Differenz beide benannten Optionen `firstMinusSecond` und `secondMinusFirst` erhalten. Standard ist die erste. Beim Tausch nur die Quellen samt Bezeichnungen wechseln. Richtung und Tagesoffset bleiben an der Position. Bei Summe und Differenz nur 0/0. Beim Intervall 0/0 oder −1/0. −1/0 erzwingt `linkedCards` samt Hinweis, 0/0 lässt beide Anzeigearten zu.
5. Auch `_ValidFromField` mit „Start erstes Tracking“, „Start zweites Tracking“ und „Späterer Start“, Vorschau und Speicherparameter aus derselben Zuordnung ableiten. Tausch ändert das gewählte Datum nicht. Wechselt der Partner, alte Bezeichnung nicht auf die neue Quelle übertragen. Nach Typ- oder Datumswechsel Paar erneut prüfen. Keine Zustandsänderung im `build`. Unabhängige Eingaben wie Name, Projekt, Ziel und Ergebnistext behalten.
6. `AufgabenRepository.createValueBundle` mit den effektiven IDs und Rollen aufrufen. Kandidatenabfrage nimmt `date` entgegen, nutzt es am Prüfstand nicht zur Filterung. Vor Speicherung die tatsächlich geltenden Kompatibilitäts- und Gruppensperren prüfen. Keine neue Startdatumsgrenze erfinden. Rückwirkende Anlage darf vorhandene Werte auswerten. `TaskDisplayGroupStore.ensureBundleSourcesFree`, erlaubte Mehrfachbeteiligungen und `task_value_bundle_calculation.dart` erhalten. Keine Umsortierung alter Versionen oder Umschreibung vorhandener Messwerte.

**K08a** · Auf zwei isolierten Kopien desselben Ausgangsbestands mit gleichen Quell-IDs einmal bei „Erste Mahlzeit“, einmal bei „Letzte Mahlzeit“ starten. Dieselbe Zuordnung, dasselbe „Gilt ab“ und −1/0 wählen. Nach Speichern Rollen, IDs, Karten und Ergebnis vergleichen. Zweimal tauschen stellt auch selbst gesetzte Bezeichnungen wieder her.

**K08b** · Zahlen 9 und 4 ergeben je nach Richtung 5 oder −5, nach reinem Tausch umgekehrt. Summe bleibt 13. Für Dauer analog testen. Zeitintervalle gemäß Tabelle prüfen. Ungültiges Paar, dieselbe ID, unvereinbare Einheiten, Gruppenmitgliedschaft, geänderter Kandidat, leere Liste, Doppeltipp und Speicherfehler dürfen kein unzulässiges oder halbes Bündel hinterlassen.

**K08c** · Vorhandene Bündel, Ziele und historische Ergebnisse vor und nach Neuanlage vergleichen. Gültigkeitsbeginn, Projekt, Anzeigeart, beide Startoptionen und nachträgliches Öffnen prüfen. Ergänze zu `aufgaben/data/aufgaben_repository_test.dart` einen Widget-Test der Erstellung aus beiden Richtungen.

#### Gemeinsame Zeitfälle für C, D und E

Die Spalte „Quelle 1“ nennt zuerst den Erfassungstag. Erst der Rohwert-Offset bestimmt den tatsächlichen Zeitpunkt. Montag und Dienstag liegen hier außerhalb einer Zeitumstellung.

| Bündeltag | Zuordnung | Quelle 1 | Quelle 2 | Soll |
|---|---|---|---|---|
| Dienstag | −1/0 | Mo 19:30, Offset 0 | Di 11:30 | 16 h |
| Dienstag | −1/0 | Mo 08:00, Offset 0 | Di 09:00 | 25 h |
| Dienstag | −1/0 | Mo 00:30, Offset +1, also Di | Di 07:30 | 7 h |
| Dienstag | 0/0 | Di 19:30 | Di 11:30 | Bestehende Mitternachtsregel, 16 h |
| Dienstag | −1/0 | Mo 19:30 | fehlt | Teilweise, kein erfundener Nullwert |

### E · #31 Fasten-Korrektur nur für geeignete Bündel

**Ist.** `aufgaben/presentation/task_value_bundle_detail_screen.dart` hat inzwischen „Bündelaktionen“ → „Tageszuordnung korrigieren“ und eine Bestätigung. Das ursprüngliche Kalender-Icon ist überholt. Die Menübedingung nutzt unter anderem `versionNumber == 1`. Das beweist weder eine einzige Version noch deren aktuelle Gültigkeit. `correctTimeIntervalToPreviousDay` prüft beim Schreiben mehr.

**Entscheidung.** Für geeignete Bündel direkt unter dem Titel den Hinweis „Im Menü ⋮ kannst du die Tageszuordnung korrigieren.“ zeigen. Für TalkBack das Menü als „Bündelaktionen“ benennen. Der ausgeschriebene Menüpunkt bleibt der einzige Zugang und öffnet die bestehende Bestätigung. Ohne Eignung entfallen Hinweis und Menüpunkt.

- Eine gemeinsame fachliche Prüfung auf dem aktuellen DB-Stand für Ansicht und Transaktion. Aktiv, nicht im Papierkorb, genau eine existierende Version, weder storniert noch beendet, Zeitintervall, beide Offsets 0. Den konkreten Versionsbezug prüfen. Keine Erkennung über das Wort „Fasten“. Bei Ladefehler keine Freigabe vermuten. Prüfung im Detail durchführen, keine Zusatzabfrage pro Listenkarte.
- Vor Bestätigung deutlich machen, dass der erste Zeitpunkt zum Vortag gehört, die gesamte Bündelhistorie neu ausgewertet wird, Uhrzeiten unverändert bleiben und zwei verknüpfte Einzelkarten folgen. Bei Bestätigung dieselben Bedingungen innerhalb der Transaktion nochmals prüfen. Bereits −1/0 bleibt bei Wiederholung wirkungslos. Bei geändertem Zustand neu laden und verständlich informieren.

**K31a** · Positiven Fall, bereits korrigiertes, inaktives, gelöschtes oder beendetes Bündel, falschen Typ, stornierte und mehrere Versionen testen. Hinweis vor Menüöffnung und sein Entfallen nach Korrektur prüfen. Unzulässige Offsets im isolierten Regeltest abdecken, die CHECK-Constraints der DB erhalten. Unzulässiger Direktaufruf schreibt nichts. Gleiches gilt für Zurück, Abbrechen und eine zwischen Anzeigen und Speichern ungültig gewordene Version.

**K31b** · Nach Bestätigung nur die vorgesehene Zuordnung, Kartenanzeige und zugehörige Änderungsmetadaten ändern. Gültigkeitsgrenzen, Quell-IDs, Rohwerte und Eintragszahlen bleiben erhalten. Aus beiden Quellmenüs die Bündel-Auswertung erreichen. Im gesonderten Emulatorbestand aus Abschnitt 4 nach der Korrektur zwei vollständige Tage, kein teilweiser Tag, Durchschnitt 16 h prüfen. `aufgaben/presentation/widgets/task_value_bundle_repair_test.dart` und die Fasten-/Schlaf-Tests im Repository erweitern.

### F · #7 Kalender über ein Kurzmenü bedienen

**Ist.** `calendar/presentation/calendar_timeline.dart` übergibt den ausgewählten Block an `onDetails`. `calendar_screen.dart` öffnet `_details` auch über `_tile`. Dort stehen bislang der Hinweis „Kalenderdetails sind schreibfrei“, Terminänderung und reguläre Bearbeitung. `CalendarOccurrence.canMove` beschreibt nur das Planungsschloss. Siehe [Kalenderkonzept](../../../10_tasks_habits/phase_20_private_test/calendar_concept.md) und [Planungsregeln](../../../10_tasks_habits/phase_21_test_improvements/calendar_implementation_plan.md).

**Bedienung.** Dasselbe untere Blatt zum Kurzmenü ausbauen. Oben Titel, konkretes Datum, Uhrzeit und Status. Danach die passende primäre Eingabe, Bearbeitung und gegebenenfalls „Löschen“ räumlich getrennt. Weitere Informationen darunter scrollen. Die vollständige Beschreibung aus B, Projekt, Notiz, Dauer, Rückstand, Bündelquelle, Warnungen und Sperrgrund bleiben erreichbar. Pauschalen Hinweis durch die konkret geltende Einschränkung ersetzen. Keine zweite Menüebene für eine normale Checkbox.

| Situation | Aktion im Kalender | Schutz |
|---|---|---|
| Tag, Woche, Liste, „Ohne Uhrzeit“, „Überfällig“ | Tap auf konkretes Vorkommen öffnet dasselbe Blatt | Öffnen und Schließen ändern keine Fachdaten |
| Monat | Tageszelle öffnet weiterhin den Tag, dann Tap auf Vorkommen | Keine Aktion auf einer Sammelzelle |
| Heute fällig oder zulässig übertragen | „Erledigen“ bei Checkbox, „Ja / Nein“ mit Frage oder Werteingabe mit „Speichern“ | Genau eine Instanz, auch bei gesperrter Serienplanung |
| Heute fälliges Vorkommen ohne vorab erzeugten Eintrag, z. B. reines Tracking | Passende fachlich zulässige Eingabe anbieten | Erst explizites Speichern erzeugt den Eintrag |
| Zukunft, „Ohne Datum“, unbestimmte Folge, bloße Prognose | Lesbar, zulässige Planungswege erhalten | Keine Antwort, kein erfundener Termin, `+1?` bleibt ein Hinweis |
| Abgeschlossene Historie, erledigt, Pause, beendet, Papierkorb, Konflikt | Grund zeigen, bei Bedarf bestehende Korrektur oder Verwaltung nennen | Kein Überschreiben oder Wiederöffnen per Schnellabschluss |

**Schreiben.**

1. Antwortberechtigung getrennt von Terminänderung und Papierkorb ableiten. `CalendarRepository.watchRange` und `CalendarProjection` bleiben für die Vorschau schreibfrei. Für ein ausgewähltes Vorkommen gezielt lesen. Kein Aufruf von `watchTasksForDate` oder `watchProjectDayTasks` allein für Details, er könnte den Scheduler starten. `taskForDateIncludingPause` allein beweist keine Berechtigung.
2. Gemeinsame Logik an `aufgaben/data/aufgaben_repository.dart` anschließen. Beim Öffnen Ziel merken. Beim Speichern in einer Transaktion Aufgabe, Datum, ggf. Eintrags-ID und Revision, wirksame Definition, Modus, Aktivität, Pause, Papierkorb, Tageswechsel und aktuellen Status abgleichen. Nur `pending` bzw. durch die bestehende Tageslogik eindeutig zulässige fehlende Einträge erlauben. `TaskInstanceScheduler.isDueOnDate` und Regeln für Puffer/Carryover beachten. Das Merkmal `isVirtual` allein entscheidet weder über Erlaubnis noch Sperre. Heute fällige Eingaben nach der Tageslogik zulassen. Offene zulässige Überträge sind keine abgeschlossene Historie. Keine beliebige vergangene virtuelle Instanz erzeugen. Bei abweichendem Stand abbrechen, „Der Eintrag hat sich geändert. Bitte erneut öffnen.“ und neu laden.
3. Vor dem Schreiben `selectPerformedOnForPastEntry` aus `task_entry_dialogs.dart` für überfällige Erfolge bzw. Werte nutzen. Die bestehenden `setTaskCompleted`, `setBooleanHabitValue` und `setTaskEntryValue` samt Validierung wiederverwenden. Einen gemeinsamen abgesicherten Einstieg vor diese Wege setzen. Keine direkte Statusänderung per SQL. Die allgemeinen Setter können auch korrigieren oder anlegen, daher den Schutz im schreibenden Pfad testen. `BooleanHabitInput`, `ValueTaskInput` und `ValueDraftScope` aus A/C passend einbinden. Abbruch einer Datumsauswahl schreibt nichts. Entwürfe bei Zurück, Wischen, Außentipp, Eingabefehler und anderem offenen Tab schützen. Kein doppelter Speicherlauf.
4. Nach Erfolg Blatt schließen und aktive Ansicht aktualisieren. `_list` hält einen Schnappschuss, daher geöffnete Unterliste aktualisieren oder gezielt schließen. Gewählten Tag, Filter und Ansicht erhalten. Kalender, Tagesansicht, Projekt und Auswertung neu vergleichen. Bei abschlussabhängiger Serie den berechenbaren Folgetermin bzw. `+1?` über die bestehende Projektion aktualisieren. Keine zusätzlichen Instanzen erzeugen, um eine Anzeige zu erzwingen.

**Bearbeiten und Löschen.** „Termin ändern“ nur bei zulässiger Planung über `_editDate` und `CalendarCommands.change`. Reguläres Bearbeiten über `TaskEditScreen(item.currentTask)` als Aufgabe bzw. Serie kenntlich machen. Kein versteckter Serienwechsel. Für eindeutige offene Einzelaufgaben „Löschen“ mit bestehendem Dialog „Aufgabe in Papierkorb?“ aus `_confirmDeleteTask` anbieten. `previewTaskDeletion` erst nach expliziter Löschwahl laden, da der Aufruf auch abgelaufene Papierkorbeinträge bereinigt. Name, betroffene Historie, Bündel und Frist erläutern. Erst nach Bestätigung und erneuter Gültigkeitsprüfung `moveTaskToTrash` aufrufen. Vorhandene Revisions- und Umfangsprüfung erhalten. Sie deckt nur Lebenszyklus und Bündelumfang ab. Im selben Schreibvorgang zusätzlich prüfen, ob Aufgabe und Vorkommen noch eindeutig einmalig und offen sind und ID, Datum und Eintragsrevision zur Auswahl passen. Bei Serie keinen einzelnen Termin löschen, solange der Papierkorb die ganze Definition erfasst. Hinweis „Einzelne Serientermine lassen sich hier nicht löschen. Die Serie kannst du in der Aufgabenverwaltung bearbeiten.“ Keine endgültige Löschung.

- **K07a** · Einen zuvor auf heute verschobenen offenen 120-Minuten-Block mit Tap und „Erledigen“ abschließen. Ein zweiter Tap erzeugt keine zweite Buchung. Tagesansicht, Projekt, Kalenderzählung und Auswertung stimmen. In einer Serie von zwei offenen Instanzen nur das gewählte Vorkommen ändern. Folge und Übertrag prüfen.
- **K07b** · Nein als Erfolg, Ja als Misserfolg bei entsprechender Konfiguration, Zahl, Dauer, Uhrzeit mit Offset und reines Tracking testen. Ungültige Eingabe, Abbruch, Pause, fehlende Fälligkeit, Tageswechsel und fremde Änderung während des Dialogs prüfen. Ein direkter unzulässiger Schreibversuch und reines Betrachten bleiben ohne fachliche Änderung. Bestehender Entwurf geht nicht verloren.
- **K07c** · Einzelaufgabe bearbeiten, Löschen abbrechen, anschließend bestätigen und aus dem Papierkorb wiederherstellen. Bei geänderter Vorschau neu bestätigen lassen. Wird der Eintrag während des Löschdialogs erledigt, darf er nicht im Papierkorb landen. Kein Zugriff auf Serienlöschung über ein Einzelvorkommen.
- **K07d** · Andere freie Blöcke per Long-Press, Drag, Resize und „Termin ändern“ im 15-Minuten-Raster prüfen. Keine versehentliche Menüöffnung. Schloss, sieben überlappende Wochenblöcke, große Schrift, Status nach Listenaktion, Filter und Tag → Monat ohne zusätzlichen Wechsel absichern. `calendar/calendar_ui_test.dart`, `calendar/calendar_repository_test.dart` und `calendar/calendar_foundation_test.dart` nutzen. Den bisherigen Test für schreibfreies Öffnen erhalten.

### G · #32 Vom Kaltstart direkt zu „Heute“

**Ist.** `lib/main.dart` setzt `Hauptseite` als Startseite, `lib/hauptseiten/hauptseite.dart` startet im ersten Tab, `aufgaben/presentation/aufgaben_screen.dart` mit `TaskView.today`. Die alte `WelcomePage` in `lib/landing_page.dart` ist kein Beweis für einen aktiven Zwischenschritt. `test/widget_test.dart` baut die Hauptseite direkt auf und belegt allein keinen Kaltstart.

**Entscheidung.** Direkten Start beibehalten. Nur in `TaskView.today` am aktuellen Datum nach erfolgreichem Laden von Aufgaben und Gruppen den leeren Tag direkt unter der Leermeldung erklären. Vorschlag „Mit ‚Erstellen‘ legst du eine Aufgabe oder ein Habit an. Deine Habits findest du unter ‚Habits‘ oder in deiner Gruppe.“ Der Hinweis passt auch bei leerem Tag eines Bestandsnutzers. Keinen Erststart aus der Aufgabenanzahl ableiten. Kein Einführungsdialog, neuer Schalter, zusätzlicher Datenbankzugriff oder Pflicht-Tipp. Andere Tage, Ladefehler und gefüllte Ansichten bleiben unberührt.

- **K32a** · Mit leerem und gefülltem Testbestand je zwei echte Kaltstarts. Null Zwischentipps bis „Heute“. Bei leerem Bestand Orientierung und „Erstellen“ erreichbar, erste Aufgabe anlegen und erneut öffnen. Bei gefülltem Bestand kein Aufblitzen der Willkommensseite oder des Leerhinweises während des Ladens.
- **K32b** · App in den Hintergrund und zurück, auch mit anderem Tab und offenem Entwurf. Kein Zurückspringen und kein Datenverlust durch neue Navigation. Bestehenden Sitzungswechsel nach Backup-Wiederherstellung sowie geplanten Tageswechsel mit isolierten Daten prüfen. Android-Startzeit und Zeit bis zum bedienbaren Tagesinhalt getrennt dokumentieren. Ein Hot Restart ersetzt keinen Kaltstart. Keine Aussage über Behebung von #1 allein aus der Zahl der Tipps ableiten.

### H · #33 Offene Ja/Nein-Habits erreichbar halten

**Ist.** `_ProjectGroupedTaskList` in `aufgaben_screen.dart` ordnet im Tab „Habits“ bereits „Noch offen“ vor gemeinsamen Bündeln, „Tracking“ und „Bereits beantwortet“ an. `_isPureTrackingTask` erkennt reine Trackings. Mitglieder von Anzeigegruppen werden zuvor ausgefiltert. Diese Trennung erhalten. Der Testbestand vom 10.12. enthält bereits Werte und Bündel. Für den langen offenen Fall reicht er allein nicht.

**Entscheidung.** Bestehende Reihenfolge nachweisen. Keine neue Sortierpräferenz, kein Ausblenden und kein Zwangseinklappen. Bei reproduziertem Problem nur die betroffene Darstellung anpassen. Ein Pflichtwert mit `booleanValue == null` ist nicht automatisch ein unbeantworteter Ja/Nein-Habit. Diesen Mischfall prüfen, ohne Status oder Datenauswertung zu verändern.

- **K33a** · Mit vier offenen, ausgeklappten reinen Uhrzeit-Trackings, einem täglichen offenen Ja/Nein-Habit und insgesamt mindestens 20 Karten testen. Für diesen Fall `CardDisplayMode.expanded` bewusst aktivieren, Standard ist `compact`. Namen so wählen, dass eine rein alphabetische Anzeige den Habit nach unten schieben würde. Im Tab „Habits“ steht die Antwort vor den reinen Trackings und Bündeln. Bei 360 dp und Standardschrift im Ausgangsfall ohne Scrollen durch Trackingkarten erreichbar. Bei 320 dp und 150 % Schrift keine abgeschnittenen Bedienelemente, der Habit bleibt vor den Trackings. Emulatorbeleg mit tatsächlicher Höhe und Schriftgröße.
- **K33b** · Ja, Nein, Rückgängig, Bearbeiten eines Zeitwerts, Entwurf beim Umsortieren, kombinierte und verknüpfte Bündel, Anzeigegruppen und Pflichtwerte prüfen. Jedes Vorkommen genau einmal am vorgesehenen Ort. Historie, Zuordnung, Karteneinstellungen und Zugriff auf Auswertung erhalten. Auch nur Trackings, nur beantwortete und ganz leere Liste prüfen. Widget-Test für Reihenfolge ergänzen. `test/core/settings/card_display_widgets_test.dart` und `test/features/aufgaben/presentation/widgets/task_display_groups_widget_test.dart` als Referenz verwenden.

## 4 · Gemeinsamer Prüf- und Abschlussplan

**Beleglage.** [Die CI für e0214bf](https://github.com/ListeFungus/Momentum/actions/runs/48525084436/job/149077578969) bestand einschließlich Analyse und Tests. Das gilt ausschließlich für die Basis. Bei dieser Planung wurden Quelltext, Historie, Tickets, Tests und Berichte geprüft. Neue Flutter- und Gerätetests stehen aus. Es gibt für diesen Auftrag keine freigegebenen Bildoriginale und keine Vorgabe zum pixelgenauen Nachbau. Die beschriebenen Zustände sind die Prüfreferenz.

1. **Ausgangslage.** Git-Stand, Flutter-/Dart-Version und Geräte erfassen. Die [CI](../../../../.github/workflows/flutter.yml) nutzt Flutter 3.29.3. Bei fehlender Paketkonfiguration oder geänderten Abhängigkeiten vor dem nächsten `--no-pub` einmal `flutter pub get` ausführen. Zuerst die relevanten bestehenden Tests ausführen. Einen reproduzierbaren Fehler oder fehlende Funktion möglichst mit einem fehlschlagenden Test belegen, dann kleinste wirksame Änderung und gezielten Nachtest. Bestehendes positives Verhalten mit Regressionstests sichern. Wenn A oder H bereits passt, sind dort keine produktiven Änderungen nötig.
2. **Daten.** Drift in Memory für isolierte Repository- und Widget-Tests nutzen. Emulator nur mit synthetischen Daten. Für K31b den [ursprünglichen Bestand](../../../../tool/emulator_fixture_test.dart) isoliert erzeugen. `MOMENTUM_FIXTURE_DATE` auf den lokalen Testtag setzen und `flutter test tool/emulator_fixture_test.dart --reporter expanded` ausführen. Das Skript ersetzt die generierte Testdatei in `build/emulator_fixture/`. Vorherige Testarbeit schützen. Gleiche Zeitzone für Erzeugung und Emulator prüfen. Für K33 einen separaten Bestand erweitern. Die festen Mengenprüfungen in der ursprünglichen Fixture beibehalten. Niemals eine Nutzer-DB ersetzen. Vor und nach kritischen Aktionen Zeilenanzahl, Ziel-IDs, Revisionen und fachliche Werte vergleichen. Keine Messdaten, Backups oder Datenbankdateien ins Repository übernehmen.
3. **Ansichten.** Android in normaler Breite und schmal mit großer Schrift testen. Besonders wichtig sind markierter Link, langes Kalenderblatt mit Tastatur, beide Rollenfolgen, sichtbarer Datumsbezug, erlaubte und gesperrte Korrektur, leerer Start und langer Habit-Tab. Bei geänderten Formularen breites Fenster und Querformat prüfen. Touch, TalkBack-Beschriftung, Tastaturfokus, Zurück, Kontrast und Überläufe einbeziehen. Für den Nachweis ausschließlich synthetische Inhalte verwenden. Screenshots lokal nach Kriterium und Zustand benennen.
4. **Performance.** Gleiches Gerät, Buildmodus, Datenmenge und Zeitbezug vor und nach der Änderung. Bei Startmessungen pro Zustand Anzahl und einzelne Zeiten angeben, Unterschiede nur bei vergleichbaren Läufen bewerten. Keine neue Abfrage je Karte, keine Neuberechnung der kompletten Historie beim Öffnen eines Menüs. Bestehende Grenzen in `test/features/aufgaben/data/task_scheduler_probe_test.dart` erhalten. Den langen Tab und Wechsel zwischen Kalender und Liste auf wiederholte Abos, Ruckeln und hängende Ladezustände prüfen.
5. **Abschluss.** Nur geänderte eigene Dart-Dateien formatieren. `flutter analyze --no-pub`, `flutter test --no-pub --timeout 2m` und `git diff --check` ausführen. Neue Dateien und Lockfile prüfen. Keine Tests abschwächen. Bei fehlender Umgebung betroffene Kriterien offen lassen, übrige Prüfungen abschließen und einen genauen Wiederholungsweg nennen.

**Protokoll je Issue.** Kriterium · Commit und lokaler Änderungsstand · Umgebung · Aktion · Soll und Ist · Beleg · bestanden, fehlgeschlagen oder offen. Gleichartige Nachweise bündeln. Geräteabnahme und automatisierte Tests getrennt führen. Bei Abweichungen Ursache, betroffene Daten und konkrete nächste Prüfung nennen. Zum Zurücknehmen einer Änderung ausschließlich den eigenen betroffenen Teil zurückbauen, keine Nutzerdaten zurücksetzen.

**Tracker.** `umgesetzt – Nachtest offen` kennzeichnet die im Code belegte Umsetzung mit noch ausstehender Abnahme. Zu Beginn betrifft das #5 und #33. Erst nach vollständiger Umsetzung und erfolgreichen zugehörigen technischen Prüfungen das Label zusammen mit `status: abnahme` für weitere fertige Einzelissues setzen. Teilumsetzung oder fehlgeschlagene Tests reichen nicht. Bei nachgewiesener Regression den Nachteststatus korrigieren. Beleg und Ort der Änderung angeben, lokal gebliebene Änderungen als lokal ausweisen. Widersprüchliche Backlog- und Triage-Labels gezielt entfernen, Priorität, Bereich und Ziel erhalten. Ergebnis zurücklesen. Bei fehlenden Rechten die konkret noch nötigen Änderungen im Rücklauf aufführen.

Alle neun einzeln bilanzieren. Der Sammelauftrag erreicht die Nachprüfung erst, wenn alle neun technisch fertig sind. Er ersetzt keine Einzelabnahme. Nach bestandener erforderlicher Abnahme Nachtestmarkierung entfernen und im Projektprozess abschließen. Keine automatische Schließung, Löschung oder schließenden Commit-Schlüsselwörter. Das Löschen des Labels im gesamten Repository ist kein Teil dieses Auftrags.

## 5 · Quellen und Fortsetzung

| ID | Quelle | Verwendung |
|---|---|---|
| DOC-001 | [Android-Praxistest N01–N11](../../../10_tasks_habits/phase_20_private_test/mobile_test_round_2_2026_10_11.md) | Nutzerwünsche N01–N04 und N08–N09, N07 als Regression |
| DOC-002 | [Emulatorbericht vom 10.12.](../../reports/2026-12-10-emulator-fixture-check.md) | Früherer Befund für #31–#33 und isolierter Fasten-Test |
| DOC-003 | [UI-Überarbeitung vom 10.12.](../../../uiux/2026-12-10-overhaul.md) | Spätere Änderungen an Menü, Start und Sortierung, ältere Beobachtungen erneut prüfen |
| DOC-004 | [Phase 13](../../../10_tasks_habits/phase_13_value_analytics/value_analytics_plan.md) und [Phase 16](../../../10_tasks_habits/phase_16_history_editing/history_editing_plan.md) | Rollen, Auswertung, Schutz der Historie und Grenzen der Korrektur |
| DOC-005 | [Stabilisierung](../../specs/2026-12-09-p0-p1-stabilization-design.md) und [Kalender](../../../10_tasks_habits/phase_21_test_improvements/calendar_implementation_plan.md) | Bestehende Schutzregeln, Regressionen und Messungen |

**Nächster Schritt** · [Codex-Auftrag](CODEX.md) auf dem vorhandenen Branch starten. Keine offene Produktfrage blockiert die Programmierung. Nach Rücklauf den tatsächlichen Diff und die Nachweise gegen alle Kriterien prüfen, insbesondere K05c am betroffenen Handy und K33a im Emulator.
