# P0/P1-Stabilisierung: N06, N05 und N07

## Quellen und Status

- [#1 / N06](https://github.com/ListeFungus/Momentum/issues/1): Nutzer meldet mehrere Sekunden Verzögerung beim Laden, Tageswechsel und bei Eingaben nach neuerem Android-Build. Ursache und betroffener Build sind offen.
- [#2 / N05](https://github.com/ListeFungus/Momentum/issues/2): Tag → Monat zeigt erst nach weiterer Monatsnavigation passende Daten. Gewünscht ist die sofort korrekte Monatsansicht und Beschriftung auch bei Wechseln über andere Ansichten und Monatsgrenzen.
- [#3 / N07](https://github.com/ListeFungus/Momentum/issues/3): Fastenintervall aus letzter Mahlzeit am Vortag und erster Mahlzeit am Folgetag liefert nur Teilstatus; Mo 19:30 → Di 11:30 soll 16 Stunden ergeben. Die getrennte Sichtbarkeit der beiden Karten ist laut Phase-13c.1-Entscheidung für Tagesgrenzen vorgesehen, mit erreichbarer Bündelauswertung. N08 zur freien Rollenwahl ist ein eigenes, nicht mitbeauftragtes Thema.

Originalquelle: [zweiter Android-Praxistest](../../10_tasks_habits/phase_20_private_test/mobile_test_round_2_2026_10_11.md). Frühere Bündelentscheidung: [Phase 13c.1](../../10_tasks_habits/phase_13_value_analytics/value_analytics_plan.md).

## Ziel und Grenzen

Alle drei gemeldeten Alltagsabläufe sollen korrekt und schnell sein. Bei #1 darf eine technische Ursache erst nach Reproduktion und Messung behauptet werden. Historische Instanzen, Missed-Policies, Puffer, Carryover, Werte, Undo und Backup bleiben erhalten. #2 darf bei reinem Ansichtswechsel keine Instanzen erzeugen. #3 darf Rohwerte nicht umschreiben und muss fehlende Partnerwerte verständlich benennen.

## Ansätze und Entscheidung

**N06:** Ein pauschaler Cache würde historische Korrekturen gefährden. Die gesicherte Emulator-Datenbank enthielt keine Aufgaben oder Instanzen. Deshalb wurde eine synthetische In-Memory-Datenbank mit einem täglichen Habit und 90 Tagen Historie gemessen. Dominant waren wiederholte Prüfungen sämtlicher offener Einträge für Missed-Policies, obwohl deren historische Version überwiegend `none` verwendete. Die Abfragen filtern jetzt auf die jeweils relevante historische Policy, bevor Versionen in Dart aufgelöst werden. Einträge ohne verknüpfte Version bleiben im Fallback. Der echte Nutzer-Build und dessen Daten bleiben eine eigene Abnahmebedingung.

**N05:** Die Hauptursache war eine fehlende feste ID beim Speichern der Kalenderpräferenz: Die Tabelle erlaubt nur `id = 1`, während ein zweites `insert` eine höhere ID erzeugte und mit SQLite-Fehler abbrach. Die Ansicht lädt jetzt synchron neu, bevor die Präferenz gespeichert wird; der neue Stream erhält einen eigenen Ladezustand. Die Speicherung verwendet immer `id = 1`. Ein Speicherfehler wird sichtbar gemeldet.

**N07:** Tagesübergreifende Bündel sind als Offset `-1/0` implementiert, aber die Erstellungsoberfläche erklärte den Fall nur anhand von Schlaf und setzte standardmäßig denselben Tag. Ein bestehendes falsch angelegtes Bündel kann nun nach Bestätigung seine Tageszuordnung für die gesamte Historie auf `-1/0` umstellen; Rohwerte bleiben unverändert, die Anzeige wird zu verknüpften Einzelkarten. Bei mehreren Versionen bleibt diese Korrektur gesperrt, weil eine pauschale historische Umstellung andere Konfigurationen verfälschen könnte. Der Dialog und die Fehlermeldung erklären die Folge bzw. Sperre. Zusätzlich verwendete die Berechnung bisher nur Uhrzeit und Day-Offset, nicht das Datum des Quellwerts: Ein Mo-08:00→Di-09:00-Intervall wurde fälschlich als eine statt 25 Stunden berechnet. Jetzt werden die tatsächlichen lokalen Zeitpunkte verglichen; mehrdeutige und fehlende Minuten beim Zeitwechsel bleiben nicht berechenbar. Die Erstellungsoberfläche nennt Fasten und Schlaf, und die Karte benennt den tatsächlich fehlenden Teilwert.

## Umsetzung und bisherige Prüfung

- N06: Zweiter Durchlauf der 90-Tage-Testdatenbank vor der Änderung etwa 2,1 s, danach etwa 0,2 s. Die genauen Zeiten sind geräteabhängig; historische Missed-/Puffer-/Carryover-Tests gehören zur Regression.
- N05: Repository-Test für wiederholtes Speichern und Widgettest für Tag→Monat mit einem Termin am Folgetag. Der neue Debug-Build zeigt auf dem Emulator direkt die Monatsansicht nach Tag→Monat. Die Emulator-Datenbank ist leer und kann daher dort keine gefüllten Monatsdaten belegen.
- N07: Repository-Test für das gemeldete 16-Stunden-Beispiel, historische Änderung auf 25 Stunden und aufeinanderfolgende Tage; Widgettest für den Reparaturdialog. Eine reale private Fastenhistorie stand nicht zur Verfügung.
- Die installierte Emulator-Datenbank wurde vor der Installation gesichert und mit `PRAGMA quick_check=ok` geprüft. Ein Debug-Build konnte installiert und gestartet werden. `flutter analyze --no-pub` ist fehlerfrei. Der vollständige Testlauf erreichte 236 Tests mit zwei Fehlschlägen: Eine neue Testuhr lag vor ihrem Testwert und wurde korrigiert; ein bestehender Migrationstest überschritt unter paralleler Last sein 30-Sekunden-Limit. Beide betroffenen Tests bestanden anschließend isoliert. Eine erneute Gesamtsuite wurde aus Kontingentgründen nicht gestartet. Die Abnahme auf dem betroffenen Nutzergerät steht noch aus.

## Abnahme

- #1: vergleichbare Vorher-/Nachher-Messung, korrekte Eingaben und Historie; Gerät des Nutzers als endgültige Bestätigung.
- #2: Tag/Woche/Liste → Monat und zurück, auch über Monatsgrenze; sofort richtige Überschrift und Monatsdaten, ohne DB-Schreibvorgang durch den Ansichtswechsel außer der Anzeigepräferenz.
- #3: mehrere aufeinanderfolgende Fastenintervalle einschließlich Mo 19:30 → Di 11:30, Teilstatus bei fehlendem Paar und Aktualisierung nach historischer Korrektur. Die zwei Quellen bleiben als verknüpfte Karten sichtbar.

**Abgeleitete technische Entscheidungen:** Tests mit synthetischer Datenbank statt Änderungen an privaten Emulator-Daten; fokussierte Testläufe statt wiederholter Gesamtsuite. Die Nutzeranweisung in diesem Chat autorisiert nach Prüfung des verfügbaren Emulators die Umsetzung dieser drei Issues.
