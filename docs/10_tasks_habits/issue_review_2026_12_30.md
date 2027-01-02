# Momentum · Stand der offenen Issues vom 30. Dezember 2026

Grundlage sind die 42 offenen [GitHub-Issues](https://github.com/ListeFungus/Momentum/issues), die beiden Ergänzungen zu #19 und der lokale Arbeitsstand. Die folgenden Empfehlungen sind abgeleitete Vorschläge. Sie verändern keine früheren Nutzerentscheidungen. Die technischen Prüfungen lassen die separate Abnahme auf dem betroffenen Handy offen.

## #46 · Erfolgsquoten nachträglich auswerten und Aufgabenerstellung vereinfachen

**Empfehlung.** Beim Anlegen genügt die Erfolgsregel. „Ziel setzen“ bleibt freiwillig. Im Reiter „Analyse“ erhält ein Projekt eine Karte „Erfolgsquote“. Antippen führt zu einer Auswahl einzelner Aufgaben und Habits, zunächst sind alle geeigneten Inhalte des Projekts markiert. Derselbe Dialog funktioniert in einer Einzelansicht mit einer Vorauswahl und projektübergreifend über die Aufgabenanalyse. Bei verschobenen Inhalten zählt die Zugehörigkeit am Tag der Fälligkeit. Mehrere Zugriffswege auf denselben Eintrag dürfen ihn nur einmal zählen.

Die Vorauswahl umfasst die letzten 30 abgeschlossenen lokalen Kalendertage. Weitere Optionen sind sieben Tage, das letzte vollständige Kalenderjahr und ein frei wählbarer Bereich. Bei „bis heute“ bleibt die Quote als vorläufig markiert. Ein Wechsel des Zeitraums verändert keine Ziele und legt keine Instanzen an.

| Beispiel über 28 Tage | Fällig | Erfolgreich | Quote |
| --- | ---: | ---: | ---: |
| Täglicher Spaziergang | 28 | 21 | 75 % |
| Wöchentliche Planung | 4 | 4 | 100 % |
| Jeder Termin zählt gleich | 32 | 25 | 78,125 % |
| Jede Aufgabe zählt gleich | 2 Aufgaben | Mittel aus 75 % und 100 % | 87,5 % |

Die Hauptansicht zeigt „25 von 32 fälligen Einträgen erfolgreich (78,1 %)“. Die zweite Sicht beantwortet die Frage, wie gut die einzelnen Routinen im Mittel laufen. Bei ihr stehen die beiden Einzelquoten direkt unter dem Mittelwert. Ein optionaler Vergleichswert von 80 % gehört zur gespeicherten Auswahl und zum Zeitfenster. Er bewertet keine einzelnen Einträge um.

| Ereignis | Empfohlene Behandlung |
| --- | --- |
| Ja oder Nein, Häkchen | Der gespeicherte Erfolg nach der damals gültigen Regel zählt. Auch ein Nein kann die definierte Erfolgsantwort sein. |
| Misserfolg, verpasst, explizit ohne Eintrag | Die Fälligkeit bleibt im Nenner. Die Aufschlüsselung unterscheidet diese Fälle. |
| Noch offen, auch im Puffer oder übertragen | Einmal unter dem ursprünglichen Fälligkeitstag zählen, separat als offen ausweisen. Ein späterer Erfolg aktualisiert genau diese Fälligkeit. |
| Durch Pause oder Rhythmus nicht vorgesehen, vorab aus dem Plan genommen | Auslassen. Ein übersprungener fälliger Termin ohne Antwort bleibt dagegen eine Fälligkeit. |
| Reine Messung, Dauer, Zahlenwert 0 | Kein fachlicher Erfolg ohne festgelegte Erfolgsregel. Eigene Karte „Erfassungsquote“ nur für geplante Messungen anbieten. |
| Keine Fälligkeiten | „Keine Fälligkeiten im Zeitraum“ anzeigen und die Aufgabe auch aus dem Mittel der Einzelquoten ausnehmen. |

**Bezug zu #45 und #16.** #45 bleibt sinnvoll, wenn Nutzer künftig über je zehn Tage ein Ziel verfolgen. Eine rückblickende Auswahl ist unabhängig davon. Bestehende Ziele und Auswertungsfenster bleiben erhalten. Für #16 kann eine spätere Quotenkarte dieselbe gespeicherte Auswahl verwenden. Das aktuelle Diagramm-Dashboard vergleicht Messreihen und Bündelergebnisse. Vor einer zusätzlichen Quotenkarte die fachliche Zählweise bestätigen, insbesondere den Umgang mit offenen Einträgen gegenüber der bestehenden Zielbewertung.

## #47 · Kalender für zukünftige Tage öffnen und Vorschau für abhängige Aufgaben klären

**Befund.** Der lokale Kalender erlaubt das Vorblättern. Die Tagesliste für Eingaben endet weiterhin heute. In der Kalenderprojektion sind feststehende virtuelle Vorkommen und unbestimmte Folgetermine getrennt. „+1?“ zeigt bereits einen frühestmöglichen Termin an. Eine Rechnung aus der alten Fälligkeit würde bei später Durchführung wiederholt falsche Termine erzeugen.

| Variante | Nutzen | Nachteil |
| --- | --- | --- |
| Ausschließlich feststehende Termine | Verlässliche Belegung und klare Tageszahlen | Mögliche Belastung bleibt verborgen |
| Zusätzlich genau eine bedingte Vorschau | Die nächste mögliche Wiederholung ist bei der Planung sichtbar | Der Hinweis muss Annahme und Bezugstag erklären |

**Empfehlung.** Feste Termine normal anzeigen. Bei täglichen und wöchentlichen Kalenderrhythmen alle passenden Tage des sichtbaren Bereichs nur lesend projizieren. Bei einer offenen abhängigen Aufgabe optional genau eine gestrichelte Vorschau mit Text „Möglich“ einblenden. Sie belegt keine Zeit, erhöht weder Aufgabenzahl noch Tagesbudget und hat keine Schaltflächen zum Erledigen, Verschieben oder Löschen. Die Anzeige lässt sich ausblenden. Bereits bekannte, durch eine tatsächliche Erledigung festgelegte Folgetermine zählen als feste Planung.

* Ist die Aufgabe am 3. Mai fällig, zeigt der 10. Mai „Möglich, wenn du am 3. Mai erledigst“. Der 17. Mai bleibt frei.
* Ist am 4. Mai noch kein Erfolg bekannt, erscheint der 3. Mai einmal unter „Überfällig“. Frühester Kandidat ist nun der 11. Mai. Die App behauptet keine Erledigung.
* Erledigung am 4. Mai macht den 11. Mai fest. Der 10. Mai entfällt. Erst danach kommt höchstens der 18. Mai als neue Bedingung in Betracht. Ein Nachtrag mit tatsächlicher Durchführung am 3. Mai verschiebt die Projektion wieder auf den 10. Mai.
* Bei Pause, Enddatum, noch unklarer Rhythmusänderung oder fehlendem Ausgangsdatum nur „Folgetermin offen“ zeigen. Keine Kette hypothetischer Termine bilden.

Die kalenderinterne Projektion liest Definitionsversionen und Einträge. Als Abnahme vor und nach mehrfachem Vor- und Zurückblättern Zeilenzahlen, Status, Revisionen, Statistiken und Synchronisationswarteschlange vergleichen. Die Empfehlung zur gestrichelten Vorschau ist noch keine Freigabe zur Änderung der Oberfläche.

## #14 · Eigener Monitoringbereich für Messwerte und Check-ins

Ein Eintrag „Monitoring“ in der Aufgabenbibliothek öffnet „Erfassen“ und „Verläufe“. An erster Stelle stehen heute fällige Check-ins, danach freiwillige Messungen mit letztem Wert und Datum. Die Tagesübersicht behält ihre fälligen Karten. Beide Ansichten öffnen denselben Eingabeeditor mit Aufgaben-ID, fachlichem Tag und Eintrags-ID. Nach der Eingabe aktualisieren sich beide über dieselbe Datenquelle. Ein ungespeicherter Entwurf wird vor dem Wechsel geschützt.

Griffkraft ist eine Messreihe mit Einheit, Befinden ein freiwilliger Check-in, Energie kann später eine beschriftete Skala aus #27 verwenden. Ein Fragebogen braucht getrennte Antworten pro Frage und eine Version des Fragenkatalogs. Bis dafür Regeln vorliegen, bleiben einzelne Messreihen wählbar. „Verläufe“ öffnet den Vergleich aus #15. Projektfilter und Leserechte bleiben wirksam. Die Darstellung beschreibt Werte und Zeitpunkte und leitet daraus keine Diagnose ab.

**Abnahme.** Einen Wert von 0 in der Tagesansicht erfassen, im Monitoring prüfen und dort korrigieren. Es existiert weiterhin eine einzige Messung an diesem Tag. Eine freiwillige Messung ohne Wert erzeugt keinen Fehlschlag. Die Entscheidung über einen eigenen Hauptnavigationseintrag bleibt offen.

## #18 · Aufgaben durch spielerische Paarvergleiche priorisieren

Auf der Prioritätsseite startet „Reihenfolge finden“ mit ausgewählten offenen Aufgaben. Zwei Karten beantworten „Was ist wichtiger?“. Links, rechts, „Gleich wichtig“ und „Später“ sind mögliche Antworten. Eine sichtbare Zahl zeigt die schon eingeordneten Aufgaben. Neue Karten werden durch binäres Einfügen in eine Rangliste eingeordnet. Bei 15 Aufgaben sind dafür bei durchgehend eindeutigen Antworten höchstens 45 Entscheidungen erforderlich, gegenüber 105 möglichen Paaren.

Gleichstände teilen eine Ranggruppe und behalten die bisherige Reihenfolge. Übersprungene Aufgaben bleiben unverändert unter „Noch offen“. Bei Abbruch bleibt die bisherige Priorität erhalten. Erst die Vorschau „Reihenfolge übernehmen“ würde eine eigene Sortierung speichern. Erledigte oder entfernte Aufgaben entfallen beim erneuten Öffnen. Neue Aufgaben stehen zunächst separat. Fälligkeit, Startzeit und Benachrichtigungen ändern sich nie automatisch. Offen bleibt, ob die Reihenfolge ausschließlich für diese Ansicht gilt oder eine manuell gesetzte Priorität überschreiben darf.

## #20 · Zeitlich begrenzte Projektphasen mit historischen Auswertungen

Vorschlag für eine erste reversible Variante in Verbindung mit #12. Eine Phase enthält einen Namen, eine Projekt-ID und zwei lokale Kalendertage. Vom 1. Januar bis einschließlich 11. Februar sind es sechs Wochen. Beim Beenden wird nur das Ende gespeichert. Die Messreihen laufen unverändert weiter. Bestehende Projekte behalten ihre IDs, Zugehörigkeiten, Archivierung und Freigaben.

Die Analyse ermittelt die Zuordnung für jeden Messzeitpunkt anhand der damals gültigen Projektzugehörigkeit. Für zwei Phasen gleicher oder unterschiedlicher Länge zeigt sie Datum, Anzahl Messungen, fehlende Tage und geeignete Kennzahlen je Einheit. Ein überlappender Tag ist in beiden Einzelansichten sichtbar, im Gesamtzeitraum zählt seine Eintrags-ID einmal. Eine nachträgliche Korrektur bleibt sichtbar. Ein Wechsel der Einheit erzeugt getrennte Reihen. Gemeinsame Trackings werden beim Abschluss weder pausiert noch gelöscht.

**Abnahme.** Dieselbe Messreihe vor, in und nach einer Phase erfassen. Nach dem Beenden bleiben die drei Werte erreichbar, die Phasenansicht enthält ausschließlich den mittleren Wert. Für ein automatisches Ein- oder Ausblenden gemeinsamer Tracker braucht es eine ausdrückliche Entscheidung über die Wirkung für andere Mitglieder.

## #19 und #48 · Unteraufgaben und strukturelle Änderungen

**Bereits gewünscht.** „Bad putzen“ enthält Dusche, Toilette, Waschbecken und Boden. Jeder Punkt hat ein eigenes Häkchen. Die Hauptkarte zeigt z. B. „3 von 4 erledigt“. Ein Haken an der Hauptaufgabe erledigt alle restlichen Schritte gemeinsam. Bestehende Aufgaben sollen über „Bearbeiten“ umstellbar sein, ohne manuelles Neuerstellen und ohne Verlust früherer Erledigungen. Frei definierbare Bearbeitungsstatus wie „Warte auf Antwort“ bleiben getrennt vom eigentlichen Abschluss.

**Vorschlag für die Datenregel.** Jedes Vorkommen referenziert seine eigene Definitionsversion. Die Checkliste ist Teil dieser Version. Die einzelnen Häkchen gehören zur konkreten Instanz. „Ab jetzt“ bleibt der Standard. Bei einer offenen, noch unbearbeiteten Aufgabe darf der heutige Eintrag dieselbe ID behalten. Ein bereits beantworteter Eintrag behält seine alte Version und der Wechsel greift für den nächsten fälligen Termin. Bei einer einmaligen erledigten Aufgabe gibt es keinen nächsten Termin. Eine Umstellung darf diese Aufgabe nicht stillschweigend neu öffnen. Der bereits festgelegte Ausschluss einer Umwandlung von einmaliger Aufgabe zu Habit bleibt bestehen.

**Vor gemeinsamem Schreiben zu entscheiden.** Schließt das letzte Einzelhäkchen automatisch die Hauptaufgabe ab? Was bleibt nach dem Zurücknehmen des Hauptabschlusses abgehakt? Was passiert beim Wechsel mit bereits erfassten Teilschritten oder Werten? Diese Entscheidungen betreffen Korrekturen, Historie, Missed Policies und Konflikte zweier Konten. Eine rückwirkende Umdeutung ist gesondert zu entscheiden. Bisherige Erfolge bleiben auch ohne nachträgliche Häkchen gültig. Eine Anzeigegruppe kann diese Regeln nicht abbilden.

## #30 · Zeitzonen und Schutz von Bestandsdaten

Drift speichert lokale Mitternacht als Sekunden seit dem Unix-Zeitpunkt. Am 29. März 2026 liegt Berliner Mitternacht am Vorabend um 23 Uhr UTC, am 30. März bereits um 22 Uhr UTC. Bei einer unveränderten Datenbank in GMT erscheint deshalb der Vortag. Folglich können sowohl der sichtbare Tag als auch die Schlüssel für die Instanzerstellung abweichen. Die Ursache ist unabhängig vom Blättern in der Monatsansicht.

* Neue Sicherungen ergänzen den bestehenden geprüften Inhalt um die Zuordnung `calendarDates` für eindeutige lokale Mitternachtswerte. Der Import rekonstruiert die lokale Tagesgrenze im Zielgebiet. UTC-Zeitpunkte wie Erstellung und Antwort bleiben identisch. Ältere Dateien lassen sich weiter einlesen. Uneindeutige geplante Tage lösen vor der Übernahme einen Hinweis auf die ursprüngliche Zeitzone aus.
* Der Scheduler liest Randtage mit. Bei einer durchgängig einmaligen Aufgabe unterbleibt das Anlegen eines weiteren Eintrags bei bereits vorhandener Instanz. Es gibt keine automatische Löschung mutmaßlicher Duplikate.
* Automatische Probe mit denselben Aufgaben für 29./30. März und 25./26. Oktober, mit den Berliner UTC-Abständen +1, +2, +2 und +1 Stunden. Der geprüfte Import erhält den Tabelleninhalt und die folgende Planung bleibt bei vier Einträgen. Separat simuliert ein verschobener Altzeitstempel einen fremden Tagesbeginn.
* Bei einem Gerätewechsel mit direkter SQLite-Kopie fehlen sichere Ursprungsdaten. Vor einer Migration wird eine unveränderte Sicherung benötigt. Die Quelle muss pro Datensatz eindeutig sein. Bei gemischten Zeitzonen oder bereits vorhandenen Duplikaten bleiben die Originale unangetastet. Bis dahin den Bestand in der ursprünglichen Zeitzone öffnen und dort eine neue Sicherung erzeugen. Der reale Wechsel Berlin → GMT → Berlin auf Android mit App-Neustart und laufender App steht aus.

## #51 · Gemeinsame Projekte

Der lokale Test mit zwei Identitäten konnte den Berechtigungsfehler beim Abruf von sechs Projektinhalten auslösen. Derselbe Test läuft nach Aufteilung der Abfrage mit unveränderten Firestore-Regeln. Die beiden Konten sehen nach Übernahme dieselben sechs Einträge. Nach Herabstufung auf Leserechte sind sowohl die Neuanlage als auch die Vorschau zum Verschieben gesperrt.

„Gemeinsam bearbeiten“ beinhaltet standardmäßig das Erstellen. Wer beim Anpassen der Rechte „Neue Inhalte erstellen“ ausdrücklich entzieht, behält diese Einschränkung. Direkte Erstellung legt keine zusätzliche private Aufgabe an. Für bestehende Inhalte ist Kopieren vorausgewählt. „Verschieben“ überträgt das Eigentum erst nach der Bestätigung durch den Projekteigentümer. Die Übernahme des bisherigen Verlaufs bleibt optional. Bis zur Bestätigung bleibt das Original erhalten.

## Prüfübersicht aller offenen Issues

Die ursprünglichen Beschreibungen sind direkt verlinkt. Der [P2-Nachtest](../superpowers/reports/2026-12-12-p2-android-qa.md) enthält den älteren Emulatorbefund. Die neuen lokalen Geräteoptionen für Zeitbudget, Diagramme, Einheiten und Erinnerungen sind je lokaler Datenbank gespeichert und werden weder synchronisiert noch mit der persönlichen Sicherung übertragen.

| Issue und ursprünglicher Titel | Lokaler Stand und verbleibende Schritte |
| --- | --- |
| [#1](https://github.com/ListeFungus/Momentum/issues/1) · App reagiert beim Laden, Tageswechsel und Eingaben sehr langsam | Scheduler optimiert. Die Wiederholungsprüfung überspringt vorhandene Termine früh und verwendet die bereits gelesenen Versionen. Zeiten am betroffenen Handy und Eingabe bis Bildschirmreaktion sind weiter offen. |
| [#3](https://github.com/ListeFungus/Momentum/issues/3) · Fasten-Bündel: Zeitdifferenz über Mitternacht wird nicht berechnet | Zeitintervall über Mitternacht vorhanden. Der Regressionstest prüft Montag 19.30 Uhr bis Dienstag 11.30 Uhr und 16 Stunden. Geräteprüfung mit den konkreten Eingaben bleibt offen. |
| [#4](https://github.com/ListeFungus/Momentum/issues/4) · Links in Aufgabenbeschreibungen direkt öffnen | Vorhanden. HTTPS, www, Satzzeichen und Linkgrenzen sind im Beschreibungswidget berücksichtigt. Android-Nachtest steht aus. |
| [#5](https://github.com/ListeFungus/Momentum/issues/5) · Projektansicht: direkte Aufgaben- und Habit-Eingabe auf dem Handy nachtesten | Vorhanden. Tests für Checkbox, Ja/Nein, Werte, Entwurf und überfällige Durchführung. Abnahme am betroffenen Handy steht aus. |
| [#6](https://github.com/ListeFungus/Momentum/issues/6) · Aufgabenbeschreibungen ohne Bearbeiten markieren und kopieren | Vorhanden. Android-Auswahl und Kopieren stehen zur Geräteabnahme an. |
| [#7](https://github.com/ListeFungus/Momentum/issues/7) · Kalender: Aufgaben direkt über ein Kurzmenü erledigen | Vorhanden. Detailaktionen verwenden die konkrete Instanz, Werte oder Ja/Nein und die bestehenden Löschregeln. Bedienung am Handy gegenprüfen. |
| [#8](https://github.com/ListeFungus/Momentum/issues/8) · Bündel: Rollen und Berechnungsreihenfolge frei zuweisen | Vorhanden. Reihenfolge und Rollen sind getrennt von Tagesversatz und Historie. Geräteabnahme bleibt offen. |
| [#9](https://github.com/ListeFungus/Momentum/issues/9) · Uhrzeiteingabe: Tagesbezug als Gestern, Heute und Morgen anzeigen | Vorhanden. Die Uhrzeiteingabe zeigt den Bezugstag. Kontrolle auf dem Handy bleibt offen. |
| [#10](https://github.com/ListeFungus/Momentum/issues/10) · Quick Task: einmalige Aufgabe mit nur einem Titel erstellen | Blitz in „Heute“. Ein getrimmter Titel genügt für eine offene einmalige Checkbox-Aufgabe mit heutigem Fälligkeitsdatum. Abbruch schreibt nichts. |
| [#11](https://github.com/ListeFungus/Momentum/issues/11) · Mess- und Aufgabendaten als lesbare Datei exportieren | „Import & Export“ bietet eine lesbare UTF-8-Datei mit IDs, Projektbezug, Tagesdaten, Antworten, Einheiten, Zeitversatz und Historie. Keine Papierkorbdaten oder Notizen. Der Import weist Analysedateien zurück. |
| [#12](https://github.com/ListeFungus/Momentum/issues/12) · Kategorien von abschließbaren Projekten und Zielen trennen | [Teilpaket Projektziele](phase_18_projects/project_goals_2026_12_30.md) lokal umgesetzt. Kombinierbare Ziele, mehrfach verwendbare Messquellen, gemeinsamer Zielstand und manueller Abschluss. [Kategorien, Übernahme des Altbestands und private Ausnahmen](phase_18_projects/categories_2026_12_30.md) lokal umgesetzt. Neue Durchläufe, Pause, Abbruch und Abgrenzung zu #20 bleiben offen. |
| [#13](https://github.com/ListeFungus/Momentum/issues/13) · Nächsten Wiederholungstermin beim Erledigen einer Aufgabe festlegen | Offen ist die Wirkung von „kein weiterer Termin“ und einer späteren Korrektur des Abschlusses auf eine bereits bearbeitete Folgeaufgabe. Eine einzelne Transaktion mit eindeutigem Vorgänger und Folgetermin ist erforderlich. |
| [#14](https://github.com/ListeFungus/Momentum/issues/14) · Eigenen Monitoringbereich für Messwerte und Check-ins konzipieren | Konzept mit Erfassungswegen und Abgrenzung zur Diagnostik in diesem Dokument. |
| [#15](https://github.com/ListeFungus/Momentum/issues/15) · Mehrere Trackingwerte in einem gemeinsamen Diagramm darstellen | Aufgabenmenü → „Messwerte vergleichen“. Tageswerte und Bündelergebnisse über 7, 30 oder 90 Tage, getrennte Skalen, Legende, Datumsauswahl und Rohwerte. Lücken werden nicht verbunden. |
| [#16](https://github.com/ListeFungus/Momentum/issues/16) · Projekt-Dashboards mit individuell auswählbaren Diagrammen | Projekt → Analyse → Projekt-Dashboard. Messreihen und Reihenfolge sind je Projekt lokal gespeichert. Auswahl über Häkchen und Pfeil nach oben. Bündel ab ihrer aktuellen Berechnungsversion. |
| [#17](https://github.com/ListeFungus/Momentum/issues/17) · Optionales Tageslimit für Aufgaben und geplanten Zeitaufwand | Optionen → Tageslimit. Anzahl und geplante Minuten sind unabhängig abschaltbar. Eigene Aufgaben am Fälligkeitstag einschließlich erledigter Aufgaben, ohne Rückstände, Habits und reine Trackings. Bei Überschreitung führt der Hinweis zum Kalender. Keine automatische Verschiebung. |
| [#18](https://github.com/ListeFungus/Momentum/issues/18) · Aufgaben durch spielerische Paarvergleiche priorisieren | Konzept für Paarvergleich, Gleichstand, Abbruch und Übernahme in diesem Dokument. |
| [#19](https://github.com/ListeFungus/Momentum/issues/19) · Unteraufgaben, Checklisten und frei definierbare Bearbeitungsstatus | Die später bestätigten Anforderungen und die verbleibenden Entscheidungen stehen unter #19 und #48. Kein Eingriff in die gespeicherten Aufgabenversionen. |
| [#20](https://github.com/ListeFungus/Momentum/issues/20) · Zeitlich begrenzte Projektphasen mit historischen Auswertungen | Konzept einer wieder auswertbaren Phase ohne automatische Änderungen an den Trackings in diesem Dokument. |
| [#21](https://github.com/ListeFungus/Momentum/issues/21) · Aufgabenzeit mit Timer und manuellen Zeiteinträgen erfassen | Entscheidung über Timer, manuelle Sitzungen oder beides und die Behandlung paralleler Sitzungen auf zwei Geräten erforderlich. Eine geplante Dauer bleibt getrennt von einer gemessenen Dauer. |
| [#22](https://github.com/ListeFungus/Momentum/issues/22) · Externe Kalender in Momentum anzeigen oder synchronisieren | Anbieter, Lesezugriff oder bidirektionale Synchronisation und Konfliktverhalten müssen vor einem Zugriff auf externe Kalender feststehen. Keine Konten verbunden. |
| [#23](https://github.com/ListeFungus/Momentum/issues/23) · Vorgefertigte Aufgaben und Habits als Startvorlagen anbieten | Aufgabenmenü → Vorlagen. Einstieg mit Lernen, Bewegung, Schlafenszeit, Einkaufen, Haushalt oder eigener täglicher Routine. Vorschau und bearbeitbarer Name vor Übernahme. Persönliche Vorlagen sind ein separater Ausbau. |
| [#24](https://github.com/ListeFungus/Momentum/issues/24) · Optionale Erinnerungen für reine Trackings ohne Pflichtlogik | Reine Trackings → Detailmenü → „Messung in der App erinnern“. Lokal abschaltbarer Hinweis unter Habits nach dem gewählten Abstand seit Messung oder Beginn. Keine Systembenachrichtigung, automatische Aufgabe oder Missed Policy. |
| [#25](https://github.com/ListeFungus/Momentum/issues/25) · Aktuelle und längste Erfolgsserien für Habits auswerten | Habitdetails zeigen aktuelle und längste Erfolgsserie, Anzahl der Unterbrechungen und letzte Unterbrechung für statusbasierte Habits. Geplante Erfolge zählen, freie Tage und heute offene Eingaben sind neutral. Nachträge aktualisieren die Zahlen. |
| [#26](https://github.com/ListeFungus/Momentum/issues/26) · Mehrere aktive Ziele für eine Aufgabe oder ein Habit ermöglichen | Für mehrere Ziele sind Priorität, Kartenanzeige, Gültigkeitsüberschneidungen und die Behandlung bestehender Zielversionen offen. Aktuelle Ziele bleiben erhalten. |
| [#27](https://github.com/ListeFungus/Momentum/issues/27) · Skaleneingaben für Stimmung, Energie und Schmerz hinzufügen | Wertebereich, Schrittweite, Bedeutung der Endpunkte und Richtung müssen je Skala feststehen, bevor bestehende Zahlenwerte eine Bewertung bekommen. Keine automatischen Rückschlüsse auf Befinden oder Gesundheit. |
| [#28](https://github.com/ListeFungus/Momentum/issues/28) · Eigene Einheiten anlegen und für Trackings wiederverwenden | Eigene Zahlen-Einheit → Eigene Einheiten. Lokale Auswahl mit stabiler ID, Name und Symbol, zusätzlich bisherige Bezeichnungen. Umbenennen oder Entfernen ändert die Auswahl für neue Trackings. Messwerte und Bündel bleiben unverändert. |
| [#29](https://github.com/ListeFungus/Momentum/issues/29) · Aufgaben mit Abhängigkeiten verknüpfen | Zu klären ist, ob der Abschluss einer bestimmten Instanz oder einer ganzen Serie die Abhängigkeit löst, und ob Termine mit blockierten Vorgängern verfallen. Ohne diese Regel keine automatischen Sperren oder Terminänderungen. |
| [#30](https://github.com/ListeFungus/Momentum/issues/30) · Datumsverschiebung und zusätzliche Aufgabeninstanzen bei Zeitzonenwechsel prüfen | Neue Sicherungen speichern Kalendertage zusätzlich. Schutz vor erneutem Anlegen einmaliger Aufgaben und Warnung bei uneindeutigen Altdaten. Bestandsmigration sowie realer Gerätewechsel sind offen. Details unten. |
| [#31](https://github.com/ListeFungus/Momentum/issues/31) · Fasten-Korrektur in der Bündeldetailansicht erkennbar machen | Vorhandene Fasten-Korrektur ist beschriftet und geschützt. Abnahme am betroffenen Handy steht aus. |
| [#32](https://github.com/ListeFungus/Momentum/issues/32) · Willkommensseite bei jedem Kaltstart als zusätzlichen Schritt prüfen | Direktstart und Hilfetext für leere Bestände sind vorhanden. Physische Startzeit und Rückkehr mit Entwurf bleiben zu prüfen. |
| [#33](https://github.com/ListeFungus/Momentum/issues/33) · Tägliche Ja/Nein-Habits bei langer Tracking-Liste leichter erreichbar machen | Offene Ja/Nein-Habits stehen vor reinen Trackings. Prüfung mit der langen Liste auf dem eigenen Gerät bleibt offen. |
| [#36](https://github.com/ListeFungus/Momentum/issues/36) · P2 · Aufgaben, Kalender und Trackings verbessern und neun Issues prüfen | Das P2-Paket ist im lokalen Stand vorhanden. Siehe den bestehenden Android-QA-Bericht zu #4–9 und #31–33. Kein Wechsel auf den älteren Arbeitsbranch. |
| [#44](https://github.com/ListeFungus/Momentum/issues/44) · Bei neuen Aufgaben mit Rhythmus „Wöchentlich“ keine Wochentage vorauswählen | Bereits lokal umgesetzt. Neue wöchentliche Aufgaben starten ohne markierte Wochentage. Bestehende Regeln bleiben erhalten. |
| [#45](https://github.com/ListeFungus/Momentum/issues/45) · Prozentziel für erfolgreiche Eingaben um frei wählbare Tagesanzahl erweitern | Bereits lokal umgesetzt. Erfolgsquote über eine positive frei gewählte Tageszahl zusätzlich zu Woche und Monat. |
| [#46](https://github.com/ListeFungus/Momentum/issues/46) · Konzept prüfen: Erfolgsquoten nachträglich auswerten und Aufgabenerstellung vereinfachen | Beispielrechnung und Empfehlung in diesem Dokument. Kein bestehendes Prozentziel entfernt. |
| [#47](https://github.com/ListeFungus/Momentum/issues/47) · Kalender für zukünftige Tage öffnen und Vorschau für abhängige Aufgaben klären | Zukunftsnavigation im Kalender bereits möglich. Konzept für bedingte Termine, Fristen und mehrere Wiederholungen in diesem Dokument. |
| [#48](https://github.com/ListeFungus/Momentum/issues/48) · Bestehende Aufgaben vollständig über „Bearbeiten“ ändern und bisherige Historie erhalten | Weiterer Umbau der strukturellen Eigenschaften benötigt Entscheidungen zu angefangenen und bereits erledigten Einträgen. Der bestehende Bearbeitungsweg behält seine Regeln. Siehe #19 und #48. |
| [#49](https://github.com/ListeFungus/Momentum/issues/49) · Kalender: Aufgaben ohne Startzeit per Drag-and-drop als Zeitblock einplanen | Tag → Aufgaben ohne Startzeit. Der horizontale Bereich listet einzelne Aufgaben. Vertikal ziehen plant dieselbe Aufgabe ein. Ohne Dauer sind 30 Minuten anpassbar. Bei offenen Serienaufgaben ohne feste Uhrzeit ist nur der tatsächlich vorhandene heutige Eintrag änderbar. |
| [#50](https://github.com/ListeFungus/Momentum/issues/50) · Heutige Aufgaben in der Liste nach geplanter Startzeit sortieren | Heute sortiert vor der Darstellung der offenen und erledigten Listen nach Beginn. Aufgaben ohne Zeit folgen in bisheriger Reihenfolge. Eine alleinige Dauer ändert die Reihenfolge nicht. |
| [#51](https://github.com/ListeFungus/Momentum/issues/51) · Freigegebene Projekte: Nur der Ersteller kann Aufgaben hinzufügen oder hineinverschieben | Kleinere Firestore-Lesegruppen ermöglichen auch größere Projekte. Gemeinsame Auswahl in Erstellen und Bearbeiten sowie direkte Projektaktionen. Test mit zwei lokalen Identitäten und Leserechten bestanden. Kein Eingriff in produktive Rechte. |
| [#52](https://github.com/ListeFungus/Momentum/issues/52) · Habits: Über das Plus eine freie Aufgabe oder eine Vorlage für tägliches Tracking wählen | Plus in Habits → Freie Aufgabe erstellen oder Habitvorlagen. Einfaches Habit-Tracking fragt Name, Beschreibung und Erfassungsart ab. Täglich mit offen bleibenden Fehltagen, explizitem Nein und Zahl 0 als echten Eingaben. |

## Lokale Prüfung

* `flutter analyze --no-pub` und `git diff --check` sind ohne Befund durchgelaufen.
* Der vollständige Flutter-Lauf mit zwei parallelen Testprozessen und Ausgabe der Kartenbilder nach `build/issue-checks/cards` meldete 332 bestandene Tests. Der ergänzende Lauf der Sicherungs- und Dashboardtests einschließlich der zusätzlichen GMT-Variante meldete 11 bestandene Tests. Die Läufe überschneiden sich.
* `scripts/spark_drift_test.dart` bestand separat gegen den lokalen Firestore-Emulator mit dem Projekt `demo-momentum` und den vorhandenen Regeln. Die bei isolierten Testdatenbanken ausgegebene Drift-Warnung zu mehreren Datenbankinstanzen betrifft hier getrennte Verbindungen.
* Die synthetische Scheduler-Probe im Gesamtlauf ergab 92 ms für den ersten und unter 1 ms für den wiederholten Aufruf. Das ist keine Messung der Ladezeit am Android-Gerät.
* Kein Zugriff auf produktive Konten, keine Änderung der Android-Installation und keine neue APK. Die Bearbeitung liegt im lokalen Arbeitsstand auf `codex/shared-content-ux`. Die GitHub-Issues bleiben für die Abnahme offen.
