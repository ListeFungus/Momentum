# Projektverlauf und Erledigungen

Die [abgestimmten Anwendungsfälle](issue_review_2027_01_01.md) und die [Auszeiten](../uiux/auszeiten/konzept.md) bilden die Grundlage. Dieser Text beschreibt die Umsetzung und die daraus abgeleiteten Grenzen.

## #12 und #20 · Pause, Abschluss und erneute Durchführung

Im Projekt unter **Ziele** lässt sich bei einem Dauerziel **Auszeit planen** wählen. Das Projekt ist vorausgewählt. Bei einem verschiebbaren Ziel zeigt die optionale Laufzeitpause beide Enddaten. Nur die ausdrücklich ausgewählte Laufzeitpause verschiebt das Zielende. Die Berechnung verwendet Kalendertage einschließlich beider Grenzen. Überlappungen zählen nur einmal. Ein als fest markiertes Enddatum bleibt erhalten. Bei einem gemeinsam genutzten Projekt bleibt der Schalter deaktiviert. Die Freigabe lässt sich bei fehlender Verbindung nicht sicher feststellen.

**Projekt abbrechen** sichert den erreichten Stand. **Projekt wieder öffnen** führt denselben Durchlauf fort. **Neuen Durchlauf starten** legt für abgeschlossene einmalige Projektaufgaben wieder offene Aufgaben an. Offene Aufgaben behalten ihren Termin. Wiederkehrende Aufgaben und übergreifende Trackings verwenden dieselben Quellen weiter. Die Erledigungen des bisherigen Durchlaufs zählen nicht erneut. Die Ziele starten mit demselben Abstand zueinander ab heute. Phasen sind eigene Vergleichszeiträume innerhalb eines Durchlaufs. Die Mittelwerte beziehen sich auf die Messungen vor, in und nach der gewählten Phase.

Der bisherige Zielstand, die Konfiguration, Phasen, Laufzeitpausen und Eingaben bleiben im Verlauf erhalten. An einer anderen Stelle erfasste Messwerte verbleiben in der Quelle. Die archivierte Kopie für den Vergleich wird beim Neustart erstellt. Persönliche Phasen und Auszeitnamen sind von der Freigabe ausgeschlossen. Beim Überschreiten von 750.000 Bytes für den Projektverlauf bricht der Neustart vor dem Speichern mit einem Hinweis auf ein neues Projekt ab. Die Grenze lässt Platz für die übrigen Daten eines Firestore-Dokuments.

## #56 · Erledigungen pro Person, Projektquote und Tagesdurchschnitt

**Projekte → Gesamtstatistik** umfasst Aufgaben aus Projekten und Kategorien. **Analyse → Erledigungen und Beiträge** zeigt den gewählten Bereich. Bei freigegebenen Projekten ist die Aktion im jeweiligen Projekt erreichbar. Die Auswahl bietet 7 Tage, 30 Tage oder einen eigenen Zeitraum. Die Beiträge beziehen sich auf den Durchführungstag. Der Durchschnitt umfasst alle Kalendertage. Die Quote zählt geplante Aufgaben am Tag ihrer Fälligkeit. Frühere oder spätere Erledigungen verbessern diese Quote. In den Beiträgen und im Tagesdurchschnitt zählen sie am Durchführungstag. Habits und reines Tracking haben eigene Auswertungen.

Ein Termin zählt auch bei mehreren Freigabewegen einmal. Eine Korrektur des Durchführungstags erhält die ursprüngliche Person. Wiederöffnen hebt die Zuordnung auf. Historische Daten ohne sicheren Nachweis erscheinen unter **Unbekannt**. Personen mit eindeutiger Zuordnung ohne freigegebenen Namen werden als **Mitglied** mit einer Nummer unterschieden. Bei fehlender Verbindung zeigt die Gesamtübersicht die verfügbaren lokalen Daten mit einem Hinweis, ohne die Zuordnung zu erraten. Für empfangene Inhalte gelten die derzeitige Freigabe und ihre zeitlichen Grenzen.

## Freigaben und Prüfung

Die bestehende persönliche Synchronisierung transportiert die vollständigen Einstellungen. Freigegebene Aufgaben erhalten zur Steuerung der Antworten nur die gemeinsam ausgesetzten Tage, die gesperrten Tage und das Vorhandensein einer Checkliste. Ein Termin mit einer offenen Voraussetzung ist gesperrt. Checklisten und Aufgaben mit Wahl des Folgetermins erfordern Bearbeitung durch den Eigentümer, weil die Liste und der Folgetermin in dessen Aufgabenverwaltung liegen. Die Oberfläche zeigt den Grund. Die Schreibprüfung findet sowohl im Client als auch in den [Firestore-Regeln](../../firestore.rules) statt.

Für die Nutzung im Live-Projekt müssen die Regeln und der neue [Index](../../firestore.indexes.json) für den Durchführungstag bereitgestellt werden. Die lokale Prüfung umfasst [Berechnungen und Durchläufe](../../test/features/projekte/data/project_timeline_test.dart), [Bedienung bei schmaler Anzeige](../../test/features/projekte/presentation/project_timeline_test.dart) und den [Freigabetest für das isolierte Firestore-Demoprojekt](../../scripts/project_activity_test.dart).
