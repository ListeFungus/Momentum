# #12 · Kategorien von abschließbaren Projekten und Zielen trennen

## Auftrag und getroffene Entscheidungen

[GitHub #12](https://github.com/ListeFungus/Momentum/issues/12) und
[N10 aus der zweiten Testrunde](../phase_20_private_test/mobile_test_round_2_2026_10_11.md#n10--projekte-als-kategorien-neue-ebene-projekt--ziel)
beschreiben dauerhafte Kategorien, abschließbare Vorhaben und die spätere
Wiederverwendung einer Vorlage. Dieser Stand setzt das besprochene Teilpaket
**Projektziele** im vorhandenen Projekt um. Das Gesamtissue bleibt offen.

- Beim Erstellen und im bestehenden Projekt lassen sich Ziele freiwillig anlegen.
- Messwerte können aus einem Habit, einer Aufgabe, einem Tracking oder einer direkten Eingabe stammen. Alternativ zählt die Erledigung aller oder ausgewählter Aufgaben.
- Regelmäßigkeit und ein Zeitraum können ebenfalls Ziele sein. Mehrere Ziele dürfen miteinander kombiniert werden.
- Pflichtziele zählen je nach Regel alle, einzeln, ab einer gewählten Mindestanzahl oder nach persönlicher Einschätzung. Optionale Ziele haben einen eigenen Fortschritt.
- Der Abschluss erfolgt immer von Hand. Weitere Aufgaben können bis dahin hinzukommen.
- Bei einer Projektfreigabe gehören die Zielmesswerte zum geteilten Projekt.

## Bedienung

Unter **Projekt hinzufügen → Projektziele** ist der Zielplan zunächst ein Entwurf.
Erst das Speichern des Projekts legt Projekt, Zuordnungen und Ziele gemeinsam an.
Für ein vorhandenes Projekt führen **Ziele** im Projekt und **Projekt bearbeiten → Projektziele**
zur laufenden Auswertung. Dort werden Änderungen am Zielplan separat gespeichert.

Beispiel für „Sechs Wochen Keto“ im vorhandenen Projekt Ernährung

1. Ein Zeitraumziel mit sechs Wochen und ein Aufgabenziel mit den beiden Vorbereitungen als Pflichtziele anlegen.
2. Beim Messziel „Gewicht“ die vorhandene Waage als Quelle wählen, „Abnahme seit Start“ und 5 kg einstellen. Den Starttag passend zum Vorhaben setzen. Als optionales Ziel führt die Messreihe zu keiner zusätzlichen Abschlussbedingung.
3. „Alle Pflichtziele erreicht“ wählen. Nach der letzten Vorbereitung und dem letzten vollständigen Tag wird der Abschluss angeboten. Bei Auswahl aller Projektaufgaben würde eine neue offene Aufgabe den Stand wieder verändern.
4. **Projekt abschließen** hält den Zielstand fest. Bestehende Aufgaben, Termine, Habits und Trackings bleiben verfügbar. **Projekt wieder öffnen** berechnet den aktuellen Stand derselben Durchführung.

## Abgeleitete Regeln dieser Umsetzung

| Zielart | Auswertung |
| --- | --- |
| Messwert | Letzter Wert oder Summe mit Mindest- oder Höchstwert. Zu- und Abnahme verwenden den ersten passenden Wert als Ausgangspunkt und brauchen eine zweite Messung. Null ist ein Wert. Leere Reihen erreichen kein Ziel. Zahlen behalten ihre Einheit, Dauern werden in Minuten angezeigt. |
| Aufgaben | Eine Aufgabe zählt einmal. Bei wiederkehrenden Aufgaben müssen alle bisher fälligen gespeicherten Termine im betrachteten Verlauf erfolgreich sein. Eine Aufgabe ohne fällige Instanz bleibt offen. Alle Projektaufgaben folgt der aktuellen Zuordnung und umfasst weder Habits noch reines Tracking. Eine feste Auswahl folgt den gewählten IDs. Eine leere Liste liefert keinen Erfolg. |
| Regelmäßigkeit | Anzahl erfolgreicher Einträge, Anteil erfolgreicher geplanter Termine bis einschließlich heute oder längste Serie aufeinanderfolgender Kalendertage. Die gespeicherte Bewertung zählt, einschließlich invertierter Erfolgsregeln und erfasster reiner Messungen. Bei der Quote zählen offene und verpasste Termine im Nenner mit. Bei der Serie genügt ein Erfolg am Tag. |
| Zeitraum | Lokale Kalendertage einschließlich beider Grenzen. Sechs Wochen sind 42 vollständige Tage. Erst nach Ablauf des letzten Tages ist das Ziel erreicht. |

Messungen und Regelmäßigkeit nutzen ohne Datumsgrenzen den bisherigen Verlauf.
Die Auswertung liest gespeicherte Instanzen nach Planungstag. Sie erzeugt keine zusätzlichen Termine.
Eine feste Auswahl darf projektübergreifend verwendet werden. Die Auswahl als Quelle
belässt Aufgaben und Habits in ihrem bisherigen Projekt. Für mehrere Ziele darf derselbe Eintrag zählen.
Bei ausschließlich optionalen Zielen entscheidet der Nutzer über den Abschluss.
Ein Projekt ohne Zielplan behält sein bisheriges Verhalten.

## Speicherung, Freigabe und Grenzen

Schema 27 ergänzt `project_goal_plans` und `project_goal_readings`. Bestehende
IDs, Projektbezeichnungen, Zuordnungen und Historien bleiben erhalten.
Pro Projekt gibt es eine versionierte Konfiguration und nach Abschluss einen
festen Stand mit Datum. Direkte Messwerte sind einzelne Datensätze.
Beide Bereiche sind in der persönlichen Sicherung und im Kontoabgleich enthalten.
Ältere Sicherungen bis einschließlich Schema 26 erhalten leere Zieltabellen.

Bei einer Freigabe berechnet die App des Eigentümers den gemeinsamen Stand nach
dem Kontoabgleich. Mitglieder sehen die aktuelle Auswertung samt Zielwerten.
Zusätzlich erhalten sie bei freigegebenem Verlauf die datierten Messwerte aus
dem Zielzeitraum. Eingaben aus verknüpften Quellen behalten ihre bisherigen
Schreibrechte. Zielplan, direkt im Projekt erfasste Messwerte und Abschluss
verwaltet in diesem Stand der Eigentümer. Mitglieder lesen die Projektauswertung.
Die Auswertung kann bis zum nächsten Abgleich des Eigentümers verzögert sein.

Die gemeinsame Ansicht überträgt keine Notizen, Quell-IDs oder Namen anderer
Projekte aus der verknüpften Quelle. Nur die vom Nutzer für das Projekt gewählten
Zieltitel und die zugehörigen Ergebnisse erscheinen darin. Die zusätzliche
Leseregel in `firestore.rules` für den Messverlauf verlangt eine aktive
Projektfreigabe mit Verlauf und die zum aktuellen Stand gehörende Prüfsumme.
Die Regel wurde lokal gegen die Firestore-Testumgebung geprüft. Vor der
Veröffentlichung dieser Regel bleibt der zusätzliche Verlauf für Mitglieder gesperrt.

| Fall | Schutz und Ausweg |
| --- | --- |
| Quelle fehlt oder Einheit wechselt | „Quelle prüfen“ zeigt das betroffene Ziel. Eine passende Quelle neu auswählen. Andere Einheiten werden nicht addiert. |
| Messwerte sind bereits vorhanden | Quelle und Einheit direkter Eingaben bleiben gesperrt. Werte einzeln korrigieren oder löschen. Das Entfernen eines Ziels mit Messwerten erfordert eine Bestätigung. |
| Zielplan inzwischen geändert | Bei abweichender Revision den Plan erneut öffnen. Die Abschlussbedingung wird innerhalb der Transaktion erneut geprüft. |
| Abgeschlossen, archiviert oder im Papierkorb | Eingaben sind gesperrt. Das Projekt wieder öffnen beziehungsweise wiederherstellen. Erst das endgültige Löschen entfernt den Plan und seine direkten Eingaben. |
| Sehr große Datenmengen | Ein Zielplan über 300.000 UTF-8-Bytes wird mit Hinweis auf eine Aufteilung abgewiesen. Über 900.000 Bytes Messverlauf bleibt die aktuelle Zielanzeige verfügbar. Die Einzelwerte bleiben beim Eigentümer. Der komplette Verlauf wird in diesem Fall nicht als gekürzte Reihe freigegeben. |

## Weiterhin offen im Gesamtissue

Die Folgeentscheidung zu [Kategorien, Altbestand und privaten Ausnahmen](categories_2026_12_30.md)
ist inzwischen lokal umgesetzt. Ein neuer Durchlauf aus Vorlage, Pause und Abbruch sowie die Beziehung zu
[Projektphasen #20](https://github.com/ListeFungus/Momentum/issues/20)
bleiben gesonderte Produktentscheidungen.

## Abnahme

Am 30. Dezember 2026 liefen alle 347 Flutter-Tests erfolgreich durch.
Die statische Analyse meldete keine Befunde. Der separate Firestore-Test mit
zwei Konten bestand ebenfalls.

- `test/features/projekte/data/project_goals_test.dart` prüft Datenbankwechsel von 26 auf 27, Rollback, Verknüpfungen, Tagesgrenzen, Messwerte, Regeln, Abschluss, Wiederöffnung, Sicherung und Lebenszyklus.
- `test/features/projekte/presentation/project_goals_test.dart` prüft Eingaben, Speichern, unmittelbare Aktualisierung, Abschluss und Anzeige bei 390 dp sowie 320 dp mit 130 % Schriftgröße.
- `scripts/spark_drift_test.dart` prüft zwei lokale Testkonten und ein zweites Gerät des Eigentümers gegen den Firestore-Emulator. Abgedeckt sind gesperrter und freigegebener Verlauf, Schreibschutz, veralteter Stand, Abschluss und Austritt.
- Die Prüfung am eigentlichen Android-Gerät und ein produktiver Firebase-Rollout stehen aus.
