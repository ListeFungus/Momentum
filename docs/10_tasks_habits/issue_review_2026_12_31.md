# Momentum · Die 46 offenen Issues am 31. Dezember 2026

Geprüft wurden die offenen [GitHub-Issues](https://github.com/ListeFungus/Momentum/issues) einschließlich der Ergänzungen zu #10 und #19, die späteren Entscheidungen und der lokale Stand auf `codex/shared-content-ux`. Die [Prüfung vom 30. Dezember](issue_review_2026_12_30.md) enthält die ausführlichen Konzepte zu #14, #18, #20, #46 und #47 sowie die Regeln für #19 und #48. Das geschlossene #2 ist von #30 getrennt.

## Änderungen dieser Runde

- **#10 · Schnellaufgabe.** Der Titel bekommt direkt den Fokus und ist das einzige Pflichtfeld. Die Beschreibung ist optional. Die Fälligkeit startet bei „Heute“. Pfeile ändern das Datum um einen Kalendertag, das Kalendersymbol öffnet die direkte Auswahl. Die normale einmalige Aufgabe hat weder Uhrzeit noch Ziel oder automatische Konsequenz und bleibt nach Fälligkeit offen. [Tests für Eingabe, Abbruch, Datum und Frist](../../test/features/aufgaben/presentation/quick_creation_test.dart).
- **#53 · Teilen.** [Audit mit drei Konzepten und Vorher-Nachher-Bildern](../uiux/sharing-53.md). Die Übersicht trennt gesendete von empfangenen Freigaben. Unter Personen lassen sich Connections und Freigaben pro Person anzeigen. Die Vorschau nennt Rechte und Verlauf. Eine erneute Einladung aus der Personenauswahl überschreibt keine offene oder angenommene Freigabe. Bei Gästen ohne Connection ist ein Name nach einem Neustart bis zur erneuten Suche oder Annahme mitunter unbekannt.
- **#54 · [Vorarbeiten erlauben](issue_54.md).** Standardmäßig aus. Nur der nächste feststehende, zulässige Termin erscheint vorab in „Priorität“. Fällige offene Termine gehen vor. Das Vorblättern im Kalender schreibt keine Antwort. Eine vorzeitige Antwort belegt den vorgesehenen Termin. Die Rücknahme einer leeren Antwort kann keinen neuen Termin erzeugen.
- **#55 · [Nachträge und Korrekturen](issue_55.md).** Der gewählte Tag lässt sich auch nach Ablauf der Frist direkt korrigieren. Die App prüft die alte Definition, Revision und Zugriffsrechte. Auch ein vor Serienbeginn erfasster Wert und ein verspäteter geteilter Wert behalten bei einer reinen Wertkorrektur den tatsächlichen Durchführungstag. Das erneute Öffnen nach Fristablauf bleibt von der direkten Korrektur getrennt.

### #1 · Tageswechsel

[Reproduzierbare Probe](../../test/features/aufgaben/data/task_scheduler_probe_test.dart) mit vier täglichen Aufgaben vom 1. September bis 1. Januar, jeweils einer Fristregel und einem neu erzeugten Repository. Vorher prüfte der Scheduler auch für vollständig bearbeitete Zeitabschnitte wiederholt die Fristregeln. Jetzt beginnt die Prüfung mit der frühesten noch offenen relevanten Instanz oder mit einer im laufenden Durchgang neu angelegten Instanz. Die Einrichtung des Änderungsjournals erfolgt in einer Transaktion.

| Lokale SQLite-Probe | Vorher | Nachher |
| --- | ---: | ---: |
| SQL-Anweisungen beim Tageswechsel | 412 | 56 |
| Direkte Folge, Puffer, Übertrag, ohne Folge · offene Einträge | 1 / 2 / 3 / 123 | 1 / 2 / 3 / 123 |

Im lokalen Vergleich sank die Laufzeit von rund 170 auf rund 35 ms. Das ist eine Stichprobe in einer Speicherdatenbank. Ob diese Abfragen die gemeldete mehrsekündige Verzögerung auf dem Handy erklären, bleibt offen. Auf demselben Android-Gerät mit gesichertem Bestand, Buildnummer und Datenmenge Kaltstart, Warmstart, Tageswechsel, sichtbare Reaktion auf Ja/Nein und Speichern eines Werts vergleichen. Keine Neuinstallation oder Datenlöschung für die Messung.

### #30 · Kalendertage und Zeitzonen

Drift speichert lokale Mitternacht als Sekunden seit der Unix-Epoche. Der gleiche Zeitpunkt kann beim Wechsel von Berlin nach GMT auf den Vorabend fallen. Die [lokale Zuordnung](../../lib/core/database/local_calendar_days.dart) merkt sich den reinen Kalendertag für die bereits im [Sicherungs- und Kontoformat](../../lib/core/database/calendar_dates.dart) definierten Spalten. Temporäre Trigger erfassen neue Datumswerte. Die Zuordnung enthält keine Aufgabentitel, Konto-IDs oder Antworten. Beim Öffnen und bei der Rückkehr zur App werden bekannte Tage in einer Transaktion auf die lokale Mitternacht ausgerichtet. Wartende Kontoänderungen mit denselben Datumswerten werden mitgeführt. Es entsteht keine neue Synchronisierungsoperation.

- Absolute Zeitpunkte wie Erfassung und letzte Bearbeitung bleiben erhalten. Bei einer Wiederholung nach Durchführung verwenden Kalender und Scheduler vorrangig den gespeicherten Durchführungstag.
- Beim ersten Öffnen werden nur eindeutige lokale Mitternachtswerte übernommen. Eine bereits ohne Datumszuordnung in einer anderen Zone geöffnete Fremddatenbank lässt sich nicht zuverlässig rekonstruieren. Keine heuristische Verschiebung oder Löschung von Altständen. Eine unveränderte Kopie zuerst in der Ursprungszeitzone öffnen und sichern. Bestehende Sicherungen behalten ihre Prüfung auf mehrdeutige Tage.
- Die Zuordnung ist lokal und wird bei der Wiederherstellung aus den Kalendertagen neu aufgebaut. Für #54 verwenden Datenbank und persönliche Sicherung Version 29. Der Upgrade-Test prüft den Bestand aus Version 28 mit deaktiviertem Vorarbeiten. Eine ältere App sollte keine auf Version 29 aktualisierte Datenbank öffnen.
- [Dateibasierte Tests](../../test/core/database/calendar_timezone_test.dart) bilden Berlin am 29./30. März und 25./26. Oktober, UTC und UTC+05:30 ab. Sie vergleichen dieselben Einträge, IDs, Antworten, Versionsstände und Warteschlangen vor und nach erneutem Öffnen. Keine zusätzlichen Instanzen. Ein separater Test prüft die Reihenfolge bei 24 Stunden Verschiebung in beide Richtungen. [Sicherungstests](../../test/core/backup/backup_service_test.dart) ergänzen die Prüfung. Ein echter Systemzeitzonenwechsel auf Android bleibt offen.

## #56 · Auswertung gemeinsamer Projekte

**Offene Entscheidung.** Das Issue verlangt ausdrücklich eine Klärung früher und später Erledigungen sowie unbekannter Personen. Bei älteren Datensätzen kann [die erste Zuordnung](../../lib/core/firebase/spark_sync.dart) aus einem automatischen Abschluss stammen. [Eine spätere Korrektur](../../lib/core/firebase/spark_sharing.dart) kann diese Zuordnung beibehalten. Daraus geht nicht immer sicher hervor, wer tatsächlich abgehakt hat.

**Empfehlung zur Abstimmung.** Die Projektquote bezieht sich auf die im gewählten Zeitraum fälligen Instanzen und deren aktuellen Erfolg. Beiträge und Tagesdurchschnitt richten sich nach dem tatsächlichen Durchführungstag. Für die Zählung pro Person zählt das Konto, das den aktuell gültigen Abschluss gesetzt hat. Eine reine Korrektur des Werts behält die Zuordnung. Wiederöffnen entfernt den Beitrag, erneutes Abhaken ersetzt ihn. Je Instanz nur einmal zählen, auch über mehrere Freigaben. Ohne verlässliche Person „Unbekannt“ ausweisen. Bei null Erledigungen keine Anteile, ohne Fälligkeiten keine Quote. Die Gesamtansicht zählt die eindeutigen Instanzen über alle sichtbaren Projekte.

Im Beispiel mit 40 Fälligkeiten, 30 Erledigungen und zehn Kalendertagen ergeben sich 75 % und drei Erledigungen pro Tag einschließlich Tagen ohne Erledigung. 18 Abschlüsse ergeben 60 %, zwölf ergeben 40 %. Ein am 31. März für den 1. April erledigter Termin zählt nach diesem Vorschlag zum Beitrag im März und zur Quote im April. Für diese Regel steht die Entscheidung aus.

## Stand pro Issue

| Originalauftrag | Ergebnis oder offener Punkt |
| --- | --- |
| [#1](https://github.com/ListeFungus/Momentum/issues/1) · App reagiert beim Laden, Tageswechsel und Eingaben sehr langsam | Tageswechsel beschleunigt. Der Vergleich am betroffenen Android-Gerät steht aus. |
| [#3](https://github.com/ListeFungus/Momentum/issues/3) · Fasten-Bündel · Zeitdifferenz über Mitternacht wird nicht berechnet | Zeit über Mitternacht und Bündelberechnungen sind im Bestand abgedeckt. |
| [#4](https://github.com/ListeFungus/Momentum/issues/4) · Links in Aufgabenbeschreibungen direkt öffnen | Links lassen sich direkt öffnen. |
| [#5](https://github.com/ListeFungus/Momentum/issues/5) · Projektansicht · direkte Aufgaben- und Habit-Eingabe auf dem Handy nachtesten | Direkte Eingabe ist vorhanden. Der Nachtest auf dem betroffenen Handy bleibt offen. |
| [#6](https://github.com/ListeFungus/Momentum/issues/6) · Aufgabenbeschreibungen ohne Bearbeiten markieren und kopieren | Beschreibung ist auswählbar und kopierbar. |
| [#7](https://github.com/ListeFungus/Momentum/issues/7) · Kalender · Aufgaben direkt über ein Kurzmenü erledigen | Kalender-Kurzmenü vorhanden. Auch die Korrektur aus #55 ist erreichbar. |
| [#8](https://github.com/ListeFungus/Momentum/issues/8) · Bündel · Rollen und Berechnungsreihenfolge frei zuweisen | Rollenauswahl und Berechnungsreihenfolge sind getrennt. |
| [#9](https://github.com/ListeFungus/Momentum/issues/9) · Uhrzeiteingabe · Tagesbezug als Gestern, Heute und Morgen anzeigen | Die Uhrzeiteingabe zeigt den Bezugstag. |
| [#10](https://github.com/ListeFungus/Momentum/issues/10) · Quick Task · einmalige Aufgabe mit nur einem Titel erstellen | Ergänzung aus dem Kommentar umgesetzt. Titel, Beschreibung und Datum sind zusammen erreichbar. |
| [#11](https://github.com/ListeFungus/Momentum/issues/11) · Mess- und Aufgabendaten als lesbare Datei exportieren | Lesbarer Export in „Import & Export“ vorhanden. |
| [#12](https://github.com/ListeFungus/Momentum/issues/12) · Kategorien von abschließbaren Projekten und Zielen trennen | [Kategorien, Altbestand und private Ausnahmen](phase_18_projects/categories_2026_12_30.md) sowie [Projektziele und manueller Abschluss](phase_18_projects/project_goals_2026_12_30.md) sind umgesetzt. Neue Durchläufe, Pause und Abbruch bleiben mit #20 abzustimmen. |
| [#13](https://github.com/ListeFungus/Momentum/issues/13) · Nächsten Wiederholungstermin beim Erledigen einer Aufgabe festlegen | Wirkung von „kein weiterer Termin“ und Rücknahme nach Arbeit am Folgetermin sind offen. |
| [#14](https://github.com/ListeFungus/Momentum/issues/14) · Eigenen Monitoringbereich für Messwerte und Check-ins konzipieren | Konzept für Navigation, Erfassung und Auswertung liegt vor. Der eigene Bereich wurde ausdrücklich zurückgestellt. |
| [#15](https://github.com/ListeFungus/Momentum/issues/15) · Mehrere Trackingwerte in einem gemeinsamen Diagramm darstellen | „Messwerte vergleichen“ und Zeitfenster sind vorhanden. |
| [#16](https://github.com/ListeFungus/Momentum/issues/16) · Projekt-Dashboards mit individuell auswählbaren Diagrammen | Projekt-Dashboard mit konfigurierbaren Messreihen ist vorhanden. |
| [#17](https://github.com/ListeFungus/Momentum/issues/17) · Optionales Tageslimit für Aufgaben und geplanten Zeitaufwand | Zwei optionale Limits für Anzahl und geplante Minuten sind vorhanden. |
| [#18](https://github.com/ListeFungus/Momentum/issues/18) · Aufgaben durch spielerische Paarvergleiche priorisieren | Konzept für Vergleich, Gleichstand und Abbruch liegt vor. Keine Entscheidung über den Einsatz der Rangfolge. |
| [#19](https://github.com/ListeFungus/Momentum/issues/19) · Unteraufgaben, Checklisten und frei definierbare Bearbeitungsstatus | Teilschritte und getrennte Bearbeitungsstatus sind gewünscht. Abschluss beim letzten Häkchen, Rücknahme und Versionswechsel sind mit #48 offen. |
| [#20](https://github.com/ListeFungus/Momentum/issues/20) · Zeitlich begrenzte Projektphasen mit historischen Auswertungen | Konzept zu Zeiträumen und historischen Vergleichen liegt vor. Aktive Steuerung von Trackern und Projektphasen mit #12 abgleichen. |
| [#21](https://github.com/ListeFungus/Momentum/issues/21) · Aufgabenzeit mit Timer und manuellen Zeiteinträgen erfassen | Manuelle Zeiterfassung, Timer oder beides und die Behandlung paralleler Sitzungen sind offen. |
| [#22](https://github.com/ListeFungus/Momentum/issues/22) · Externe Kalender in Momentum anzeigen oder synchronisieren | Quellen, Lesezugriff oder Synchronisierung und Umgang mit Konflikten sind offen. |
| [#23](https://github.com/ListeFungus/Momentum/issues/23) · Vorgefertigte Aufgaben und Habits als Startvorlagen anbieten | Vorlagen für Aufgaben und Habits sind vorhanden. |
| [#24](https://github.com/ListeFungus/Momentum/issues/24) · Optionale Erinnerungen für reine Trackings ohne Pflichtlogik | Optionale Erinnerungen für reine Trackings sind vorhanden. |
| [#25](https://github.com/ListeFungus/Momentum/issues/25) · Aktuelle und längste Erfolgsserien für Habits auswerten | Aktuelle und längste Erfolgsserie sind vorhanden. |
| [#26](https://github.com/ListeFungus/Momentum/issues/26) · Mehrere aktive Ziele für eine Aufgabe oder ein Habit ermöglichen | Anzeigereihenfolge, Gültigkeitsüberschneidungen und Umgang mit der Zielhistorie sind offen. |
| [#27](https://github.com/ListeFungus/Momentum/issues/27) · Skaleneingaben für Stimmung, Energie und Schmerz hinzufügen | Bereich, Schrittweite, Endpunkte und Richtung der Skalen sind offen. |
| [#28](https://github.com/ListeFungus/Momentum/issues/28) · Eigene Einheiten anlegen und für Trackings wiederverwenden | Eigene Einheiten lassen sich anlegen und erneut verwenden. |
| [#29](https://github.com/ListeFungus/Momentum/issues/29) · Aufgaben mit Abhängigkeiten verknüpfen | Bezugsobjekt der Abhängigkeit und Wirkung auf Fristen und Serien sind offen. |
| [#30](https://github.com/ListeFungus/Momentum/issues/30) · Datumsverschiebung und zusätzliche Aufgabeninstanzen bei Zeitzonenwechsel prüfen | Zuordnung lokaler Tage ergänzt und mit Zeitumstellungen geprüft. Uneindeutiger Altbestand und echter Gerätewechsel bleiben gesondert zu prüfen. |
| [#31](https://github.com/ListeFungus/Momentum/issues/31) · Fasten-Korrektur in der Bündeldetailansicht erkennbar machen | Korrekturhinweis und Anpassung der Tageszuordnung sind vorhanden. |
| [#32](https://github.com/ListeFungus/Momentum/issues/32) · Willkommensseite bei jedem Kaltstart als zusätzlichen Schritt prüfen | Direktstart vorhanden. Kaltstart mit echten Daten auf dem Handy nachprüfen. |
| [#33](https://github.com/ListeFungus/Momentum/issues/33) · Tägliche Ja/Nein-Habits bei langer Tracking-Liste leichter erreichbar machen | Ja/Nein-Habits stehen vor Trackings. Lange persönliche Liste auf dem Handy nachprüfen. |
| [#36](https://github.com/ListeFungus/Momentum/issues/36) · P2 · Aufgaben, Kalender und Trackings verbessern und neun Issues prüfen | Vorhandenes Sammelpaket zu #4–9 und #31–33. [Android-Prüfbericht](../superpowers/reports/2026-12-12-p2-android-qa.md) mit Grenzen der Geräteabnahme. |
| [#44](https://github.com/ListeFungus/Momentum/issues/44) · Bei neuen Aufgaben mit Rhythmus „Wöchentlich“ keine Wochentage vorauswählen | Keine vorgewählten Wochentage im neuen Wochenrhythmus. |
| [#45](https://github.com/ListeFungus/Momentum/issues/45) · Prozentziel für erfolgreiche Eingaben um frei wählbare Tagesanzahl erweitern | Frei wählbare Tagesanzahl beim Prozentziel vorhanden. |
| [#46](https://github.com/ListeFungus/Momentum/issues/46) · Konzept prüfen · Erfolgsquoten nachträglich auswerten und Aufgabenerstellung vereinfachen | Konzept mit Rechenbeispielen vorhanden. Gewichtung und Verhältnis zu #45 sind zu entscheiden. |
| [#47](https://github.com/ListeFungus/Momentum/issues/47) · Kalender für zukünftige Tage öffnen und Vorschau für abhängige Aufgaben klären | Vorblättern und „+1?“ vorhanden. Konzept für alternative Darstellung liegt vor. Bedingte Termine bleiben bei #54 unverbindlich. |
| [#48](https://github.com/ListeFungus/Momentum/issues/48) · Bestehende Aufgaben vollständig über „Bearbeiten“ ändern und bisherige Historie erhalten | Verhalten bei Änderungen „ab jetzt“, Rückwirkung und Behandlung begonnener Einträge mit #19 offen. |
| [#49](https://github.com/ListeFungus/Momentum/issues/49) · Kalender · Aufgaben ohne Startzeit per Drag-and-drop als Zeitblock einplanen | Einplanen durch Ziehen aus dem Bereich ohne Startzeit ist vorhanden. |
| [#50](https://github.com/ListeFungus/Momentum/issues/50) · Heutige Aufgaben in der Liste nach geplanter Startzeit sortieren | Heutige Aufgaben mit Beginn werden nach Uhrzeit sortiert. |
| [#51](https://github.com/ListeFungus/Momentum/issues/51) · Freigegebene Projekte · Nur der Ersteller kann Aufgaben hinzufügen oder hineinverschieben | Bestehende Rechte für Projektbeiträge und private Ausnahmen im lokalen Firestore-Test mitgeprüft. |
| [#52](https://github.com/ListeFungus/Momentum/issues/52) · Habits · Über das Plus eine freie Aufgabe oder eine Vorlage für tägliches Tracking wählen | Freie Aufgabe und Habitvorlagen im Plus-Menü vorhanden. |
| [#53](https://github.com/ListeFungus/Momentum/issues/53) · Teilen von Aufgaben und Projekten sowie Verwaltung gemeinsamer Inhalte und Connections überarbeiten | [Teilen und Verwaltung](../uiux/sharing-53.md) neu gestaltet. Bedienung und Berechtigungen aus beiden Rollen geprüft. |
| [#54](https://github.com/ListeFungus/Momentum/issues/54) · Wiederkehrende Aufgaben · Vorarbeiten erlauben und zukünftige Termine in der Prioritätenliste filtern | [Vorarbeiten](issue_54.md) bei wiederkehrenden Aufgaben umgesetzt. Anzeige und Erfassung prüfen dieselben Termine. |
| [#55](https://github.com/ListeFungus/Momentum/issues/55) · Antworten für vergangene Tage jederzeit nachtragen oder korrigieren | [Nachtragen und Korrigieren](issue_55.md) für gespeicherte Tage umgesetzt. Historische Definition, Durchführungstag und heutiger Eintrag bleiben erhalten. |
| [#56](https://github.com/ListeFungus/Momentum/issues/56) · Gemeinsame Projekte · Erledigungen pro Person, Projektquote und Tagesdurchschnitt anzeigen | Rechenbeispiel und Vorschlag im Abschnitt zu #56. Zuordnung zu Personen und Zeiträumen muss vor der Anzeige entschieden werden. |

## Prüfstand

- 410 Flutter-Tests im vollständigen Lauf bestanden. Zwei ältere Statistiktests legen den künftigen offenen Termin jetzt über den Scheduler an. Die erwarteten Quoten und Zielbewertungen blieben unverändert.
- Zwei zusätzliche Integrationstests mit dem lokalen Firestore-Emulator und dem Demo-Projekt bestanden. Geprüft wurden unter anderem Rechte, doppelte Einladungen, Offline-Eingabe, Rückübertragung, Beiträge, vererbte Freigaben und private Ausnahmen.
- `flutter analyze --no-pub`, Formatprüfung der 50 bearbeiteten Dart-Quellen ohne generierte Dateien und `git diff --check` bestanden. Drift warnt beim parallelen Öffnen getrennter Testdatenbanken. Die Tests haben keine produktiven Nutzerdaten verwendet.
- Für die manuelle Abnahme offen bleiben insbesondere #1 auf dem betroffenen Gerät, #30 über einen echten Systemwechsel, die Bedienung auf dem Handy und die Synchronisierung zwischen zwei echten Konten. Kein Upload zu Google Play, keine neue APK und keine Veröffentlichung von Firebase-Regeln. Die GitHub-Issues bleiben für die Abnahme offen.
