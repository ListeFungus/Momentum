# Momentum · Die neun abgestimmten Änderungen

[Bedienwege, Prüffälle und technische Grenzen](../../10_tasks_habits/umsetzung_neun_issues_2027_01_01.md)

Die [bestätigten Regeln](../../10_tasks_habits/issue_review_2027_01_01.md) und das [Auszeitenkonzept](../../uiux/auszeiten/konzept.md) sind die Grundlage. Flutter, Drift und die bestehenden Kontodaten bleiben erhalten. Keine Umwandlung von Einmalaufgaben in Habits, keine Veröffentlichung, keine Installation und kein Zugriff auf persönliche Kalender ohne ausdrückliche Auswahl.

## Arbeitspakete und Abnahme

- [x] Datenbasis. In AppDatabase neue ergänzende Datensätze mit getrennten Schlüsseln für Definition und Termin einführen. Migration, Export, Kontoabgleich und Wiederherstellung alter Daten im Test prüfen.
- [x] #19, #21, #29. Einen Termin in TaskWorkService mit Checkliste, Bearbeitungsstatus, Zeitsitzungen und Voraussetzungen ausstatten. In Karte, Formular, Scheduler und Korrekturen integrieren. Fälle aus der vereinbarten Abnahme einschließlich Neustart, letzter Schritt und gesperrter Tageswechsel prüfen.
- [x] #13, #48. In AufgabenRepository und Aufgabenformularen die laufende Fassung vor Änderungen schützen. Den Abschluss samt gewähltem Nachfolger in einer Transaktion verarbeiten. Abbruch, nachgetragener Tag, Terminwechsel, Historie und Rücknahme testen.
- [x] #26, #22. Mehrere Zielzeiträume und Hauptziel in Karte und Zielverwaltung integrieren. Externe Kalender ausschließlich lesend mit erteilten Rechten im Kalender anzeigen. Widget- und Datenprüfungen für getrennte Ziele und Kalender ohne Berechtigung.
- [x] #12, #56. Projektverlauf, Phasen, neue Durchläufe und gemeinsame Statistik in der Projektansicht integrieren. Wiederöffnung, Terminverschiebung und Monatswechsel testen. Auszeitvorlagen, Kalender und Tagesliste mit gespeicherten Ausnahmen und neutraler Wertung verbinden.
- [x] Zusammenführung. Gezielte Flutter-Tests je Arbeitspaket, anschließend flutter analyze --no-pub und flutter test --no-pub. Auswirkungen auf Freigaben, alte Sicherungen und verbleibende Geräteabnahmen dokumentieren.

## Prüfergebnisse im lokalen Arbeitsstand

- `flutter analyze --no-pub` ohne Befund und `git diff --check` ohne Fehler.
- `flutter test --no-pub --reporter expanded --concurrency=3` mit 477 bestandenen Tests. Der anschließend separat ausgeführte [Wiederherstellungstest](../../../test/core/backup/feature_restore_test.dart) ist ebenfalls bestanden. Er prüft das Zusammenspiel von freiwilliger Auszeit, Checkliste, Arbeitszeit, Folgetermin und Rücknahme nach Export und Import.
- Drei Integrationstests am isolierten Demo-Firestore bestanden. Die Android-Anbindung wurde mit `:app:compileDebugKotlin` kompiliert. Im Kalender-Test ersetzt ein lokaler Testkanal den Anbieter.
- Ausstehend sind der reale Gerätekalender einschließlich Berechtigungsentzug, Benachrichtigungen nach einem Gerätewechsel sowie der Abgleich zweier realer Testkonten nach Bereitstellung der Regeln und des Index. Keine APK, kein Upload, keine Änderung der Live-Daten.
