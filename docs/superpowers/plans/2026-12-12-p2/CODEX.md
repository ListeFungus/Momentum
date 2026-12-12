# Codex-Master-Prompt · Momentum P2

## Auftrag

Implementiere und teste in `ListeFungus/Momentum` ausschließlich #4, #5, #6, #7, #8, #9, #31, #32 und #33. Arbeite autonom bis zum prüfbaren lokalen Ergebnis. Der bestehende Branch heißt `codex/p2-momentum`. Bleibe im aktuellen Projektverzeichnis. Kein weiterer Branch, Worktree, Klon, Push, PR, Merge oder Deployment. Keine Nutzer-DB, Geräteeinrichtung oder fremde Arbeit überschreiben.

## Sicher starten

1. Prüfe `git status --short --branch`, Repository, Remote, lokale Änderungen und `AGENTS.md`. Hole den vorhandenen Remote-Branch über `git fetch origin codex/p2-momentum`, sofern nötig. Wechsle nur gefahrlos mit `git switch codex/p2-momentum` oder richte beim ersten Mal denselben Tracking-Branch mit `git switch --track origin/codex/p2-momentum` ein. Kein automatisches Stash, Reset oder Rebase. Prüfe die gemeinsame Basis `e0214bfa933f748fd0e7a0b063bb7672c51af59e` und die aktuelle Übergabe. Bei Konflikten nur betroffene Arbeit anhalten. Nie auf `main` schreiben.
2. Die [Spezifikation](README.md) liegt unter `docs/superpowers/plans/2026-12-12-p2/README.md`. Lies die Abschnitte 1–2 und 4 einmal, dann in Abschnitt 3 nur den jeweils relevanten Teil. Beachte `CONTEXT.md` und die Trackerregeln. Prüfe in einem gebündelten Abruf, ob spätere Entscheidungen, Kommentare oder Commits den Stand verändert haben. Das Sammel-Issue ist kein weiterer Arbeitsfall. Die neun IDs sind verbindlich, auch wenn sich Labels ändern.

## Sehr sparsam ausführen

Ein verantwortlicher Bearbeiter. Keine erneute Konzeptphase, keine parallelen Vollanalysen. Nutze gezielte Symbolsuche, kleine Diffs und vorhandene Tests. Öffne weitere Quellen nur bei einer konkreten Lücke. Kein erneutes Einlesen des gesamten Repos, generierter Dateien, Datenbanken, aller Skill-Sammlungen oder des JSON-Indexes. Nutze verfügbare passende Fachskills gezielt. Die Spezifikation enthält alle notwendigen Entscheidungen auch ohne Drive oder Chat.

Arbeite A–H aus der Spezifikation nacheinander ab. Prüfe vor jeder Änderung das aktuelle Verhalten. Bereits Erfülltes absichern und erhalten. Für tatsächliche Lücken einen gezielten Test schreiben, Fehler belegen, kleinste wirksame Lösung implementieren und nachtesten. Bei einem echten Blocker alle unabhängigen Teile fertigstellen. Frage nur bei ungelöstem fachlichem Konflikt, Datenrisiko oder fehlender Befugnis.

- A · #5 zuerst als Referenz prüfen. Der Nachweis auf dem betroffenen Handy bleibt gesondert.
- B–E · #4/#6 in einem Lesewidget, #9 an einer zentralen Eingabe, #8 nur bei Neuanlage. Für #31 vorhandene Korrektur mit konsistenter Eignungsprüfung und sichtbarem Hinweis nutzen. Gemeinsame Zeitfälle einmal abdecken.
- F · #7 mit denselben Eingaben und Schreibwegen. Antwort, Planung und Papierkorb getrennt absichern. Niemals aus einem Serienvorkommen unbemerkt die ganze Serie ändern oder löschen.
- G–H · #32 Direkteinstieg bewahren und leeren Start erklären. #33 vorhandene Reihenfolge mit langem Bestand nachweisen. Keine pauschale Neugestaltung.

## Fertigstellen und belegen

Nutze die Projektversionen und die Prüffälle in Abschnitt 4. Nach schmalen Zwischentests am Ende einmal `flutter analyze --no-pub`, `flutter test --no-pub --timeout 2m` und `git diff --check`. Bei Korrekturen betroffene Prüfungen erneut ausführen. Prüfe auch neue Dateien. Fehlende Geräte oder nicht ausführbare Prüfungen ausdrücklich als offen ausweisen. Ein Emulator ersetzt K05c nicht.

Einzige externe Änderungen sind die beauftragten Statuslabels der neun Tickets und des Sammelauftrags nach Abschnitt 4. Bei technisch vollständiger Umsetzung und erfolgreichen zugehörigen Prüfungen `umgesetzt – Nachtest offen` und `status: abnahme` verwenden. Vorher vorhandene Labels lesen, gezielt ändern und zurückprüfen. Keine Schließung, Löschung oder Veröffentlichung von Code. Keine neuen Issues. Ohne Trackerzugriff die ausstehenden Statusänderungen exakt nennen.

Antworte knapp auf Deutsch mit einer Zeile je Issue für Ergebnis, geänderten Bereich, Kriteriums-IDs, Testbeleg und offene Abnahme. Dazu Branch, lokale Änderungen, tatsächlich ausgeführte Prüfungen mit Ergebnis, Messwerte, Labelstand, begründete Abweichungen und kürzester Nachtestweg. Keine vollständigen Logs oder Wiederholung der Spezifikation.
