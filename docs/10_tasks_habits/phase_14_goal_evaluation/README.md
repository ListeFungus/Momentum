# Phase 14 – Zielbewertung

Dieser Ordner enthält die Detaildokumente zur Zielbewertung.

| Dokument | Zweck |
|---|---|
| [`goal_evaluation_plan.md`](goal_evaluation_plan.md) | Kurzer Ablaufplan: Was wird in Phase 14 geklärt, geprüft und umgesetzt? |
| [`goal_evaluation_history.md`](goal_evaluation_history.md) | Verlauf und aktueller Stand: Welche Regeln wurden beschlossen und was wurde umgesetzt? |

Die übergeordnete Phasenübersicht steht in
[`../task_structure_plan.md`](../task_structure_plan.md).

## Ergänzung zur ursprünglichen Zielbewertung

Bei Anzahl-, Prozent- und rollierenden Zielen bestimmt „Was soll für dein Ziel
zählen?“ die Auswertung. Die Erfolgsstatistik der einzelnen Antworten bleibt
unabhängig davon. Jede Instanz liefert höchstens einen Punkt.

| Auswahl | Was zählt | Bei fünf Ja, einem Nein und einem automatischen Fehlschlag |
|---|---|---|
| Erfolgreiche Eingaben | Erfolg wie bisher, etwa Ja oder abgehakt | 5 |
| Negative Eingaben | Ein bewusst eingegebenes Nein | 1 |
| Alle aktiven Eingaben | Eine manuelle Antwort, ein Abschluss oder ein erfasster Wert | 6 |

Offene und neutrale Einträge zählen in keiner Variante. Die beiden neuen
Varianten setzen eine gespeicherte manuelle Eingabe voraus. „Negative Eingaben“
steht bei Ja/Nein-Erfassung zur Verfügung. Beim reinen Abhaken öffnet das
Entfernen des Hakens den Eintrag wieder. Bei Wertaufgaben zählt für ein
Anzahlziel jeder eingegebene Wert, auch 0. Summen und Durchschnitte bleiben
eigene Wertziele. Die bisherige Pflicht zur Regel für verpasste Einträge gilt
weiterhin.

### Entscheidungen zur Umsetzung

- Die bestehende Zielart speichert die Zählweise mit. Alte Zielarten behalten
  ihre Bedeutung. Einträge, frühere Zieldefinitionen und Vormerkungen werden
  nicht umgeschrieben.
- Kalenderwochen laufen von Montag bis Sonntag, Monate vom ersten bis zum
  letzten Kalendertag. Ab Startdatum beginnen die Abschnitte alle sieben Tage
  oder am ursprünglichen Monatstag. Fehlt dieser Tag, gilt der Monatsletzte.
  Angebrochene erste Abschnitte bleiben außerhalb der historischen Zielquote.
- Prozentziele verwenden die tatsächliche Tageszahl des jeweiligen Abschnitts
  und runden auf ganze Eingaben auf. Rollierende Ziele blicken einschließlich
  heute zurück. Die Historie zeigt weiterhin abgeschlossene Abschnitte.
- [#45](https://github.com/ListeFungus/Momentum/issues/45) ergänzt beim Prozentziel
  „Anzahl Tage“ mit einer positiven ganzen Zahl. Die Umsetzung verwendet feste,
  aufeinanderfolgende Abschnitte ab dem Startdatum. Bei zehn Tagen ab dem
  3. Mai zählt der erste Abschnitt vom 3. bis zum 12. Mai, der zweite ab dem
  13. Mai. Die Zählweise bleibt unabhängig von der Länge des Abschnitts.
