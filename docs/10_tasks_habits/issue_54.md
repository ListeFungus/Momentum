# #54 · Wiederkehrende Aufgaben – Vorarbeiten erlauben und zukünftige Termine in der Prioritätenliste filtern

[Originalwunsch](https://github.com/ListeFungus/Momentum/issues/54) und
[Kalendervorschau aus #47](https://github.com/ListeFungus/Momentum/issues/47).

Eine in fünf Tagen fällige Serie bleibt im Kalender sichtbar. Mit „Vorarbeiten
erlauben“ steht der kommende feste Termin bereits heute unter „Priorität“.
Ohne Freigabe erscheint er dort erst am Fälligkeitstag. Die Eingabe erledigt
genau diese Instanz. Bei einer Wiederholung nach Erledigung bestimmt die
tatsächliche Durchführung den nächsten Termin. Eine bedingte Vorschau bleibt
eine Planungshilfe, solange die vorherige Antwort fehlt.

## Abgeleitete technische Entscheidungen

- Die Erlaubnis gilt ab dem Speichern der Aufgabe und lässt sich beim
  Bearbeiten ändern. Sie verändert keine frühere Definition oder Antwort.
  Datenbank und persönliche Sicherung verwenden Schema 29. Alte Datensätze
  erhalten standardmäßig keine Freigabe.
- Die Prioritätenliste und der schreibende Datenpfad lesen dieselbe
  Kalenderprojektion. Das Anzeigen erzeugt keine Instanz. Die Eingabe
  verwendet die vorhandene Instanz oder legt genau eine zum festen Datum an.
  `scheduledDate` bleibt der Termin, `performedOn` ist der heutige
  Durchführungstag, auch beim Vorarbeiten vor dem Serienbeginn.
- Es erscheint höchstens der nächste feste Termin einer Serie. Zuerst werden
  bereits fällige offene Instanzen beantwortet. Nach einer vorzeitigen
  Erledigung wird bis zu ihrem Termin keine weitere künftige Instanz
  angeboten. Ein einzelner Fälligkeitstag kann nur einmal belegt sein.
- Einmalige Aufgaben mit zukünftigem Termin warten bis zur Fälligkeit.
  Undatierte Aufgaben bleiben ab ihrem Start verfügbar. Habits und rein
  freiwillige Messungen erhalten keinen Schalter. Bei Ja/Nein kann nur die
  Erfolgsantwort vorgezogen werden. Eine Wertaufgabe braucht eine Eingabe.
- Eine leere Antwort kann keine zukünftige Instanz anlegen. Ein bereits
  vorgezogener Abschluss lässt sich zurücknehmen. Eine reine Wertkorrektur
  nach Fälligkeit behält den ursprünglich erfassten Tag bei. Kalender und
  Terminplanung verwenden den Durchführungstag auch nach einer Reise.
- Während einer Pause oder solange eine vorgemerkte Definitionsänderung
  für den Termin noch keine speicherbare Version hat, wartet Vorarbeiten
  auf die Fortsetzung oder das Wirksamwerden der Änderung. Eine inzwischen
  veraltete Karte darf keine Eingabe mehr speichern. Die reguläre Bearbeitung
  am Fälligkeitstag bleibt möglich.

## Abnahme

Die Tests in `task_early_completion_test.dart`, `task_creation_ux_test.dart`
und `backup_service_test.dart` prüfen den Schalter, den Fünf-Tage-Fall,
feste und bedingte Wiederholungen, Eingabearten, doppelte Eingaben,
Rückgängig, Migration, Änderungsjournal und Sicherungen.
