# Momentum · Firebase und Zusammenarbeit

> Aktualisierung für die Umsetzung am 14.12.2026: Die Firebase-Grundlage ist inzwischen in main; der UI-Entwurf wurde akzeptiert. START_HERE.md dokumentiert den neuen Prüfstand und vollständigen Auftrag. CODEX_PROMPT.md ersetzt frühere Startprompts. Der folgende Originaltext bleibt als vollständige Fach- beziehungsweise UI-Grundlage erhalten.

Konzept für die Flutter-App · 14. Dezember 2026 · Entwurf 1.0  
Basis ist [Momentum auf GitHub, main bei 4ca8b3b8](https://github.com/ListeFungus/Momentum/tree/4ca8b3b8dbbe5da55f874329c266564cb629cea5). Startpunkt für die Entwicklung ist die Verknüpfung der App mit Firebase durch Max. Diese Voraussetzung ist noch offen. Dieser Entwurf ändert weder App noch Firebase.

## 01 · Ein gemeinsamer Stand

Max teilt „Haushalt“ mit Anna. Beide legen Aufgaben an. Anna hakt „Einkaufen“ ab und Max sieht „Erledigt von Anna“. Beim täglichen Habit „Pflanzen gießen“ reicht ebenfalls ein Haken. Am nächsten Tag steht ein neues Vorkommen an. Nach dem Abgleich zeigen „Haushalt“ und der Tagesfeed denselben Stand.

### Bestätigte Entscheidungen

| Regel | Konsequenz |
|---|---|
| Einzeln oder als Projekt teilen | Eine Aufgabe braucht kein Projekt. Im geteilten Projekt gehören alle vorhandenen und künftigen Inhalte dazu. |
| Alle Inhaltstypen | Aufgaben, Habits, Ja/Nein, Werte, reine Trackings und Bündel sind einbezogen. Bestehende Regeln für Ziele, Wiederholungen, Puffer und verpasste Termine gelten weiter. |
| Ein gemeinsames Ergebnis | Pro Vorkommen zählt eine gemeinsame Erledigung oder Antwort. Wer sie abgegeben hat, bleibt erkennbar. |
| Verlauf je Einladung | „Bisherigen Verlauf ebenfalls freigeben“ ist standardmäßig aus. Aktuell offene und künftige Vorkommen sind zugänglich. Bei Zustimmung kommen die bisherigen Daten hinzu. |
| Eigentum | Im Projekt erstellte Inhalte bleiben beim Projekteigentümer. Beim Austritt bleiben Inhalte, Einträge und Urheberschaft erhalten. Einzelfreigaben ändern das Eigentum nicht. |
| Vorhandene private Inhalte | Die einbringende Person wählt Kopieren oder Übertragen. Der bisherige Verlauf lässt sich bei beiden Wegen getrennt einbeziehen. |

**Wie dieser Entwurf zu lesen ist.** Diese sechs Regeln und die bereits bestätigten Vorgaben aus Phase 19 bilden die Grundlage. Die folgenden Bedien- und Technikdetails sind abgeleitete Empfehlungen. Sie lassen sich ändern, ohne die Grundentscheidungen erneut zu verhandeln.

### Empfehlung für den ersten nutzbaren Stand

Eine Person kann mehrere Kontakte haben und zunächst mit jeweils einer weiteren Person pro Freigabe zusammenarbeiten. Derselbe Kontakt kann an beliebig vielen getrennten Freigaben beteiligt sein. Das Datenmodell kennt einzelne Mitgliedschaften. Eine Gruppenoberfläche, persönliche Parallelziele, Coaching und Wettbewerbe bleiben spätere Erweiterungen.

## 02 · Das Beispiel durchspielen

Anna bringt „Pflanzen gießen“ mit sechs Monaten Verlauf in Max’ Projekt „Haushalt“ ein. Was sehen beide nach dem Hinzufügen, nach einem Haken ohne Netz und nach dem Ende der Freigabe?

**Beispiel ohne Netz.** Anna hakt unterwegs ab. Wenn Max zwischenzeitlich die Freigabe beendet, zeigt ihr Gerät den Haken bis zum nächsten Abgleich lokal an. Danach erklärt die App, warum der Projektstand unverändert bleibt.

### Was die vier Kombinationen bedeuten

| Annas Wahl | Bei Anna privat | Bei Max im Projekt |
|---|---|---|
| Kopieren, ohne Verlauf | Das Original läuft unverändert weiter. | Ein neuer Habit beginnt mit den übernommenen Einstellungen. |
| Kopieren, mit Verlauf | Original und Historie bleiben erhalten. | Eine eigenständige Kopie enthält den freigegebenen Verlauf. Spätere Änderungen sind unabhängig. |
| Übertragen, ohne Verlauf | Der bisherige Verlauf bleibt als abgeschlossener, lesbarer Abschnitt erhalten. | Der aktive Habit wechselt mit den offenen und künftigen Vorkommen ins Projekt. |
| Übertragen, mit Verlauf | Es bleibt kein zweites aktives Original. Anna hat nur noch den Projektzugriff. | Der aktive Habit und sein freigegebener Verlauf wechseln vollständig zu Max. |

**Zwei getrennte Entscheidungen.** Anna entscheidet, was sie ins Projekt einbringt. Max entscheidet je Einladung, wie viel des Projektverlaufs jemand sehen darf. Nur tatsächlich eingebrachte Daten stehen dafür zur Verfügung. Ein späteres Aktivieren der Historie holt Annas zurückbehaltene private Daten niemals nach.

**Wenn eine Übernahme schon andere Freigaben berührt.** Kopien erben keine Zugriffsrechte. Beim Übertragen bleiben alte Einzelzugänge nur bis zum bestätigten Wechsel bestehen. Danach gelten die ausdrücklich bestätigten Zugänge des Zielprojekts. Abhängige private Bündel dürfen nicht unbemerkt ihre Quelle verlieren. In diesem Fall Kopieren anbieten oder die Verknüpfung vorab klären.

Beim Kopieren warnt die Vorschau vor zwei parallel laufenden Erinnerungen. „Privates Original pausieren“ ist optional und nutzt die bestehende Pausenregel, sofern verfügbar. Kopierte frühere Erledigungen erscheinen im Verlauf der Kopie, erhalten aber ihre Herkunft, damit sie in der persönlichen Gesamtstatistik niemandem zweimal gutgeschrieben werden.

## 03 · Bedienung im Alltag

### Profil und Connections

Der seitliche Menübereich beginnt mit Profilbild, Anzeigename und eindeutigem @Namen. Darunter stehen „Connections“, „Einladungen“ mit offener Anzahl sowie „Konto & Synchronisierung“. Die untere Navigation behält Aufgaben, Kalender und Projekte. „Gruppen“ bleibt der vorhandene Bereich zum Ordnen von Aufgaben.

1. **Finden.** Max sucht nach dem vollständigen @Namen oder wählt einen Kontakt. Name und kleines Bild bestätigen die richtige Person. Die Suche bietet keine allgemeine Mitgliederliste. Bei leerem Ergebnis zeigt sie „Keine Person mit diesem Benutzernamen gefunden“ und erlaubt die Korrektur.
2. **Einladen.** Kontaktanfragen und Inhaltsfreigaben sind getrennt. Eine direkte Einladung kann ohne vorherige Kontaktanfrage erfolgen. Die Vorschau nennt Absender, Art, ausdrücklich angezeigten Titel, Rechte und Verlauf. Das Projektinnere bleibt bis zur Annahme verborgen.
3. **Annehmen.** Nur das eingeladene Konto kann annehmen. Ablehnen, Zurückziehen und Ablauf schließen die Einladung. Als Standard gilt eine Woche. Bei einer Änderung der angebotenen Rechte muss die aktualisierte Einladung erneut bestätigt werden.
4. **Nachsehen.** Beim Kontakt Anna steht zum Beispiel „2 Projekte · 8 offen · 3 heute“. Der offene Zähler umfasst fällige und überfällige Pflichtvorkommen ohne Duplikate. „Heute“ zählt davon die für heute geplanten. Künftige Termine und freiwillige Trackings findet man weiterhin in der Liste. Die Detailseite gruppiert nach Projekten, direkt geteilten Inhalten und Verlauf.
5. **Verwalten.** „Verbindung entfernen“ zeigt bestehende Freigaben beider Richtungen und bietet das gemeinsame Beenden an. Das Entfernen eines Kontakts allein lässt ausdrücklich erteilte Freigaben bestehen. „Blockieren“ beendet die gegenseitigen Zugriffswege und sperrt neue Anfragen. Vorher werden die Folgen angezeigt.

### Teilen an der gewohnten Stelle

**Einzelinhalt.** Karte aufklappen → Optionen → Teilen → Person → Vorschau → Einladen. Bei einer Serie gilt „Teilen“ für die Definition mit ihren Vorkommen. Der Dialog benennt den Rhythmus. Fremde private Projekte, andere Karten und private Projektzuordnungen sind ausgeschlossen.

**Projekt.** Projekt öffnen → ⋯ → Projekt teilen. Die Vorschau zeigt die Anzahl je Inhaltstyp, den Hinweis „Neue Inhalte werden automatisch geteilt“, erforderliche Quellen und den Verlaufsschalter. Im geteilten Projekt zeigt „Inhalt hinzufügen“ die Auswahl „Neu erstellen“ und „Vorhandenen Inhalt hinzufügen“. Beim Anlegen außerhalb des Projekts erscheint die Freigabe bereits an der Projektauswahl.

**Eigentumswechsel.** Für eigene Inhalte ist „Kopieren“ vorausgewählt. Vor der Bestätigung „An Max übertragen“ zeigt die App Eigentümer, Empfänger, offene Termine, Verlauf, betroffene Verknüpfungen und bestehende Freigaben. Der Eigentümer des Zielprojekts bestätigt die Übernahme fremder Inhalte. Bis zur vollständigen Übernahme bleibt das Original nutzbar. Bei veraltetem Stand wird die Vorschau erneuert.

**Rückweg und Fehler.** Zurück oder Abbrechen ändert keine Rechte. Offene Formularentwürfe bleiben geschützt. Fehlgeschlagene Einladungen lassen sich mit derselben Vorgangskennung erneut senden. „Wartet auf Verbindung“ und „Einladung gesendet“ sind getrennte Zustände. Bei Rechteverlust erklärt ein Hinweis, welche Änderung nicht ankam.

### Tagesfeed, Habits und Kalender

- Die normale Fälligkeitslogik bestimmt den Tag. Aufgaben und heute relevante gemeinsame Habits erscheinen im normalen Tagesfeed. Habits behalten zusätzlich ihre gewohnte Habit-Ansicht. Beide Ansichten zeigen dieselbe Instanz. Freiwillige Trackings bleiben ohne künstliche Pflicht oder überfällige Wiederholung.
- Das runde Bild des Gegenübers steht am Titel. Initialen ersetzen fehlende Bilder. Die Checkbox oder Werteingabe behält ihren Platz. Für Screenreader lautet die Ergänzung beispielsweise „Geteilt mit Anna“. In den Details stehen Projekt, Herkunft, Bearbeitung, Erledigung und Abgleichstatus.
- „Alle / Privat / Gemeinsam“ ergänzt den Projektfilter. Unter „Gemeinsam“ kann man eine Person auswählen. Beide Filter gelten zusammen. „Von mir erstellt“ ist ein eigener optionaler Filter. Bei leeren Treffern führt „Filter zurücksetzen“ zurück.
- Ein Inhalt erscheint einmal pro Vorkommen und Ansicht. Projekt, Kalender, Priorität, Anzeigegruppen und Tagesfeed bearbeiten denselben Datensatz. Offene Eingaben bleiben bei Aktualisierungen erhalten. Kommt während des Tippens ein fremder Wert an, erscheint ein Vergleich vor dem Speichern.
- Erinnerungen, Benachrichtigungen, Sortierung und Darstellung sind persönlich. Ein abgeglichener Abschluss löscht die noch offene lokale Erinnerung. Eine Push-Nachricht darf auf dem Sperrbildschirm Titel und Werte standardmäßig nicht offenlegen.

## 04 · Freigaben und Auswertung

### Sinnvolle Vorgaben mit wenigen Schaltern

Standard ist „Gemeinsam bearbeiten“. „Nur ansehen“ ist die schnelle Alternative. Unter „Rechte anpassen“ lassen sich die fachlich möglichen Aktionen ändern. Jede Freigabe zeigt die tatsächlich wirksamen Rechte. Sperren gelten in Oberfläche und Datenverarbeitung.

| Aktion | Eigentümer | Mitglied im Standard |
|---|---|---|
| Lesen und auswerten | Eigener Bestand | Im sichtbaren Umfang |
| Im Projekt anlegen, bearbeiten und eintragen | Ja | Ja, beim einzelnen Inhalt entfällt das Anlegen im Projekt |
| Einträge korrigieren oder erneut öffnen | Ja | Ja, mit nachvollziehbarem Urheber der Änderung |
| In den Papierkorb verschieben | Ja | Eigene Projekterstellungen, sofern erlaubt. Keine Löschung eines direkt erhaltenen Originals. |
| Endgültig löschen, Zugänge verwalten, Eigentum übertragen | Ja | Nein |
| Mitgliedschaft beenden | Entfernen | Selbst austreten |

„Eintragen“ setzt Lesen voraus. Eine Korrektur braucht Eintragsrechte. Das Ausblenden von Eingaben entfernt widersprechende Rechte automatisch und erklärt den Grund. Persönliche Einstellungen bleiben auch bei reinem Lesezugriff zugänglich. Der Projekteigentümer kann Einzelinhalte aus seinem eigenen Projekt herausnehmen. Vorher zeigt die App, wer dadurch Zugriff verliert oder behält.

### Verlauf zuverlässig begrenzen

1. **Ohne bisherigen Verlauf.** Bei Annahme wird je Zugriff ein serverseitiger Stand festgehalten. Für später hinzugefügte Inhalte gilt frühestens deren Beitritt zum Projekt. Überfällige, noch offene Vorkommen werden ausdrücklich einbezogen. Frühere Antworten, Notizen, gelöschte Versionen und Korrekturprotokolle bleiben verborgen. Später abgeglichene Altwerte oder rückdatierte Korrekturen öffnen den privaten Zeitraum nicht.
2. **Mit bisherigem Verlauf.** Erlaubt sind die vorliegenden früheren Einträge, Werte, zugehörigen Notizen und fachlichen Auswertungen des freigegebenen Inhalts. Private Nachbarinhalte, alte fremde Projektbezeichnungen und Zugangsdaten bleiben ausgeschlossen. Frühere, separat archivierte private Abschnitte gehören nicht zum übertragenen Inhalt.
3. **Mehrere Zugriffswege.** Eine direkte Freigabe und ein Projekt können parallel gelten. Pro Datensatz und Aktion muss mindestens ein wirksamer Weg diese Kombination vollständig erlauben. Lesezugriff auf alte Daten plus Schreibrecht nur ab heute ergibt kein Schreibrecht für alte Daten. Beim Entzug wird neu berechnet, was bleibt.
4. **Änderungen.** Wer die Historie erweitert, sieht vorab Empfänger und Zeitraum. Bei Einschränkung fällt die Ansicht auf die ursprüngliche Grenze der aktuellen Mitgliedschaft zurück. Ein Wiedereintritt bekommt eine neue Grenze. Bereits gesehene Informationen oder externe Kopien lassen sich nicht zurückholen.

### Wie ein Eintrag zählt

| Beispiel | Gemeinsamer Stand | Persönliche Sicht |
|---|---|---|
| Anna hakt Einkaufen ab | Ein Abschluss, beide sehen „Erledigt“. | Die persönliche Aktivität zählt für Anna. Max sieht die erledigte Aufgabe. |
| Max antwortet bewusst mit Nein | Eine Antwort. Die vorhandene Erfolgsregel entscheidet über das Ergebnis. | Bearbeitet und erfolgreich bleiben verschiedene Kennzahlen. |
| Beide erfassen Stromverbrauch | Pro Vorkommen gilt ein Wert. Abweichende parallele Eingaben bleiben überprüfbar. | Ein zweiter Wert wird nicht automatisch addiert. |
| Anna korrigiert Max’ Wert | Die wirksame Fassung ersetzt die vorherige fachlich. | Erfasst von Max, korrigiert von Anna. Die Korrektur erzeugt keine zweite Erledigung. |
| Ein Habit hat 180 frühere Tage | Für den gemeinsam sichtbaren Zeitraum gelten dieselben Antworten. | Ohne Historie steht „Serie seit Freigabe“. Max sieht zusätzlich seinen privaten Gesamtverlauf. |

**Bündel.** Vor der Freigabe prüft Momentum beide Quell-Trackings und deren datumsspezifische Berechtigung. Bei fehlendem Zugang zeigt es der freigebenden Person die betroffenen Quellen, den benötigten Zeitraum und die Folgen. Eigene Quellen lassen sich ausdrücklich mitfreigeben. Bei fremden Quellen ist deren Eigentümer zuständig. Unbeteiligte Projekte bleiben privat. Für einen gesperrten Quelltag lautet der neutrale Zustand „Für diesen Tag fehlen freigegebene Daten“. Aus dem Ergebnis dürfen sich keine verborgenen Werte ableiten lassen.

**Projekt verlassen oder löschen.** Austritt entzieht diesen Zugriffsweg einschließlich selbst erstellter Inhalte. Eine zulässige direkte Freigabe bleibt erhalten. Archivieren blendet ein Projekt aus der aktiven Übersicht aus und beendet keine Aufgabe. „Nur Projekt löschen“ erhält die Inhalte beim Eigentümer und entfernt die Projektfreigabe. „Mit Inhalten löschen“ nutzt den bestehenden Papierkorb mit sieben Tagen Frist. Wiederherstellung reaktiviert aufgehobene Zugänge nicht automatisch.

## 05 · Konto und erster Abgleich

### Lokal starten, bewusst verbinden

Momentum startet weiterhin ohne Konto. Eine Anmeldung stellt eine Identität her. Die Übernahme lokaler Daten wird getrennt erklärt und bestätigt. Für den Start sind E-Mail und Passwort mit Bestätigung und Zurücksetzen vorgesehen. Weitere Anmeldeanbieter lassen sich ergänzen. Die stabile Konto-ID bleibt unabhängig von @Name, Anzeigename und Gerät.

| Situation | Verhalten beim ersten Start mit Konto |
|---|---|
| Nur auf dem Handy sind Daten | Übersicht nach Inhaltstyp, Datum und Menge. Nach Zustimmung eine getrennte Sicherung anlegen, übertragbare Daten in Abschnitten hochladen und prüfen. |
| Nur im Konto sind Daten | Privaten Bestand in einen eigenen lokalen Bereich laden. Erst nach vollständigem Abgleich die automatische Terminverarbeitung aktivieren. |
| Beide haben Daten | Vorschau „Zusammenführen“, „Getrennt lassen“ oder „Kontobestand öffnen und lokalen Stand behalten“. Identische Herkunft zusammenführen, unklare Fälle getrennt prüfen. Keine Zuordnung anhand gleicher Titel. |
| Konto oder Netzwerk fällt aus | Bestätigten lokalen Stand weiter nutzen. Angefangene Übertragung an der letzten geprüften Stelle fortsetzen. Eine Anmeldung mit einem anderen Konto übernimmt keine fremden Daten. |

**Erstabgleich Schritt für Schritt.** Einen konsistenten Ausgangsstand und eine Änderungsliste ab diesem Zeitpunkt anlegen. Während der Übernahme lokale Arbeit weiter protokollieren. Zuerst Identitäten, Definitionen und Zuordnungen, dann Einträge, Werte, Verknüpfungen und Verlauf übernehmen. Referenzen, Anzahl je Typ und Prüfsummen je Abschnitt vergleichen, Nachträge anwenden und erst dann den neuen Kontobestand aktivieren. Bei Abbruch bleibt der bisherige Bestand erreichbar.

**Kontowechsel.** Lokale Datenbank und Warteschlange sind je Konto getrennt. Vor Abmeldung ausstehende Änderungen anzeigen und wahlweise abgleichen oder geschützt aufbewahren. Daten der alten Sitzung, Bilder, Erinnerungen und Verbindungen aus der aktiven Oberfläche entfernen. Ohne Anmeldung öffnet sich der getrennte lokale Bestand. Bei abgelaufener Sitzung fordert die App beim nächsten Abgleich erneut zur Anmeldung auf. Erlaubte lokale Arbeit bleibt möglich.

**Sicherung und Löschung.** Der aktuelle Export erfasst alle Tabellen. Vor dem ersten synchronisierten Bestand braucht er eine ausdrückliche Liste erlaubter eigener Fachdaten. Zugangsdaten, Rechte, Synchronisierungsdaten und lokal gespeicherte fremde Freigaben gehören nicht in den privaten Export. Alte Sicherungen in einer getrennten Datenbank migrieren und vergleichen. Ein Import ist kein Befehl, den Serverbestand zu ersetzen. Beim Löschen eines Kontos erst eine Folgenübersicht mit Exportmöglichkeit zeigen, Zugriffe schließen, eigene Daten und Bilder kontrolliert entfernen und fremde Projekte erhalten. Fremde Projektbeiträge bleiben, der gelöschte Account wird dort neutral bezeichnet.

## 06 · Technische Architektur

### Ein einziger Weg für Änderungen

Die Flutter-Oberfläche liest weiterhin aus Drift. Dort bleiben Regeln für Termine, Werte und Auswertungen gebündelt. Der Abgleich arbeitet im Hintergrund. Ein Wechsel auf eine andere Ansicht löst allein keinen Schreibvorgang aus.

1. **Anna tippt auf den Haken.** Das bestehende Aufgaben-Repository prüft den Vorgang. Eine lokale Datenbanktransaktion speichert das Ergebnis und den noch zu sendenden Änderungsauftrag. Alle offenen Ansichten sehen das Ergebnis sofort.
2. **Das Gerät sendet die Änderung.** Bei Verbindung übermittelt ein Modul für den Abgleich die Vorgangskennung, das betroffene Vorkommen, den bekannten Ausgangsstand und die neue Antwort. Der Server prüft die Identität, die aktuell erlaubte Aktion, die Freigabeversion und die fachlichen Bedingungen.
3. **Der Server bestätigt.** Eine Firestore-Transaktion speichert die Entscheidung, die neue Revision und den Verweis im Änderungsprotokoll gemeinsam. Eine wiederholte Anfrage erhält dasselbe Ergebnis. Nach der Bestätigung wird der lokale Auftrag als erledigt markiert.
4. **Max erhält eine Aktualisierung.** Ein kleines kontoeigenes Signal weist auf Änderungen hin. Max’ Gerät fragt nur die seit dem letzten bestätigten Stand erlaubten Änderungen ab. Drift übernimmt sie atomar, ohne sie als neue Benutzereingabe zurückzusenden. Der Tagesfeed aktualisiert sich.

**Warum diese Aufteilung?** Firestore entscheidet mehrere Änderungen desselben Dokuments im Standardfall nach der letzten Schreiboperation. Client-Transaktionen scheitern offline. Das genügt für konkurrierende Antworten, Wiederherstellungen und lange getrennte Geräte nicht. Deshalb protokolliert Momentum Änderungen dauerhaft selbst. Die bestehenden Datenregeln bleiben auch ohne Firebase-Verbindung wirksam. [Offline-Verhalten](https://firebase.google.com/docs/firestore/manage-data/enable-offline) · [Transaktionen](https://firebase.google.com/docs/firestore/manage-data/transactions)

### Aufgaben der Firebase-Dienste

| Dienst | Aufgabe und Grenze |
|---|---|
| Firebase Authentication | Identität, Sitzung und erneute Anmeldung. Der Zugriff auf geteilte Inhalte benötigt zusätzlich eine wirksame Berechtigung. |
| Cloud Firestore | Verbindlicher Datenstand nach Abgleich, Beziehungen, Einladungen, Berechtigungen, Änderungsnachweise und Signale. Verlauf in paginierten Einträgen anlegen. |
| Cloud Functions | Kontrollierter Zugang für Suche, Einladungen, gefiltertes Lesen, Änderungen, Konflikte, Übertragungen und Entzug. Nur authentifizierte, autorisierte Aufträge verarbeiten. |
| Cloud Storage | Kleine, neu kodierte Profilbilder ohne Standortdaten. Schreibzugriff nur auf das eigene Bild, Abruf nach geprüftem Sichtrecht. Initialen funktionieren ohne Bild. |
| Cloud Messaging | Optionaler Hinweis auf neue Einladungen oder Änderungen. Start, Wiederaufnahme und manuelle Aktualisierung holen Änderungen auch ohne Push ab. |

**Sicherheitsentscheidung.** Kein Client liest die vollständigen Fachdokumente anderer Konten. Firestore-Regeln verweigern direkte fachliche Lese- und Schreibzugriffe. Der Client darf nur sein eigenes minimales Änderungssignal abonnieren. Funktionen erzeugen je Anfrage eine zulässige Ansicht. Das ist wichtig, weil Firestore-Leseregeln ein Dokument nur als Ganzes freigeben und die serverseitige Admin-Bibliothek diese Regeln umgeht. Deshalb müssen die Funktionen Zugriffe selbst validieren. [Dokumentgrenzen](https://firebase.google.com/docs/firestore/security/rules-fields) · [Rollen und Rechte](https://firebase.google.com/docs/firestore/solutions/role-based-access) · [Aufrufbare Funktionen](https://firebase.google.com/docs/functions/callable)

**Weitere Schutzmaßnahmen.** Identität aus der geprüften Sitzung ableiten. Anfragen begrenzen, @Namen eindeutig und ohne Unterschiede in Großschreibung reservieren, Kontosuche sparsam beantworten. App Check nach Erprobung aktivieren. Berechtigungen für Serverdienste auf das Nötige beschränken. Keine Inhalte, Tokens oder personenbezogenen Diagnosedaten in Protokollen. [App Check](https://firebase.google.com/docs/app-check/cloud-functions)

## 07 · Daten und Zugriffsrechte

### Welche Informationen zusammengehören

Die Bezeichnungen sind Vorschläge für die Planung. Datenbankversion 26 enthält bereits 22 Drift-Tabellen. Ihre fachlichen IDs bleiben erhalten, einschließlich älterer IDs. Der lokale Kontobereich und die Eigentümerschaft werden getrennt davon gespeichert.

| Datengruppe | Wesentliche Felder und Regeln |
|---|---|
| Konto und Profil | Konto-ID, Anzeigename, reservierter @Name und Bildversion. Private Kontodaten separat halten. Kontakte verknüpfen zwei Konten ohne Leserecht auf Inhalte. |
| Einladung | Kennung, Absender, genaues Zielkonto, Objekt, Rechte, Verlauf, Status, Ablauf und Angebotsversion. Die einmalige Annahme erzeugt eine Mitgliedschaft. |
| Projekt und Inhalt | Stabile Identität, Eigentümer, ursprünglicher Ersteller, optionale aktuelle Projektzuordnung, Verlauf der Zuordnung, fachliche Version und Zustand. Ein Inhalt gehört aktuell höchstens zu einem Projekt. |
| Freigabe | Eigene Kennung je Zugriffsweg, Person, Objekt, Aktionen, Verlauf, Startgrenze, Versionsnummer, aktiv oder beendet. Beim Wiedereintritt neue Kennung vergeben. |
| Definition und Instanz | Definition mit Rhythmus und Regeln getrennt vom einzelnen Vorkommen. Ursprünglicher Planungstag, wirksamer Tag, Status, Antwort, Wert mit Einheit, Notiz, Erfassender, Korrigierender und Zeitpunkte. |
| Änderung | Unveränderliche Vorgangs-ID, lokaler Kontobereich, Objekt und Instanz, fachliche Aktion, Basisrevision, Gerätefolge, Erfassungszeit und Freigabestand. Der Server ergänzt geprüften Urheber, Empfangszeit und Reihenfolge. |
| Konflikt und Löschung | Abweichende Varianten mit Herkunft und gültiger Auswahl. Nach endgültigem Löschen nur den minimalen Löschverweis ohne frühere Werte bewahren. |
| Nur auf dem Gerät | Noch zu sendende Änderungen, letzter bestätigter Abrufstand, Zuordnung alternativer IDs und lokaler Ladezustand. Nie als persönliche Fachdaten exportieren. |

### Technischer Zuschnitt für die erste Version

- **Speicherorte.** Private Kontodaten unter `accounts/{uid}`. Getrennte Sammlungen für Profile, Kontakte, Einladungen und Freigaben. Fachobjekte unter `items/{id}`, Versionen und Vorkommen als einzelne untergeordnete Dokumente. Den Eigentümer am Objekt führen, damit ein Wechsel keine neue fachliche Identität erfordert. Ältere lokale IDs über eine Zuordnungstabelle erhalten.
- **Abruf.** Ein persönliches, serverseitig fortlaufend nummeriertes Änderungsverzeichnis enthält Verweise und Sperrhinweise. Das Gerät speichert den letzten vollständig eingespielten Stand. Rechteverlust und Änderungen der Sichtbarkeit werden vor Inhaltsabrufen geprüft. Bei geänderter Berechtigung alte Seiten verwerfen und betroffene Ausschnitte neu laden. Ein fehlendes Signal wird beim nächsten regulären Abruf aufgeholt.
- **Schreibvorgänge.** Für kleine Änderungen den fachlichen Stand, die bekannte Vorgangs-ID und die Verweise für betroffene Konten gemeinsam speichern. Für große Übernahmen einen unsichtbaren Zwischenstand anlegen, blockweise prüfen und die aktive Version samt Berechtigung in einem Schritt umschalten. Bei geändertem Ausgangsstand neu prüfen. Ein Absturz darf keine halbe Übertragung oder zweite aktive Fassung hinterlassen.
- **Verlauf.** Die freigegebene Ansicht enthält die gültige Definition, erlaubte Einträge, den nächsten zulässigen Termin und offene Altinstanzen. Eine frühere persönliche Notiz am offenen Vorkommen wird separat gehalten. Fehlende Altdaten dürfen weder durch die Terminplanung rekonstruiert noch über Summen, Suche, Exporte oder Rückgängig offengelegt werden.
- **Entzug.** Vor jedem Zugriff und vor der Bestätigung eines Schreibvorgangs die aktuelle Freigabe prüfen. Nach einem Entzug ausstehende Aufträge des alten Zugriffs sperren und verständlich melden. Beim nächsten Abgleich fremde Daten, Suchtreffer, Vorschauen, Erinnerungen und lokale Auswertungen entfernen, soweit kein anderer gültiger Weg mehr besteht. Eine erneute Einladung belebt alte Aufträge nicht wieder.

**Echte Grenze.** Ein vollständig getrenntes Gerät kennt einen serverseitigen Entzug erst nach der nächsten Verbindung. Bis dahin kann der zuletzt erlaubte lokale Stand sichtbar sein. Der Server akzeptiert nach dem Entzug keine Änderungen aus diesem alten Zugriff mehr. Berechtigungen lassen sich offline vorbereiten. Annahme, Übertragung und wirksamer Entzug brauchen eine Serverbestätigung. Ein offline beantragter Entzug wird deutlich als ausstehend angezeigt.

### Was zusammen synchronisiert wird

Der private Abgleich umfasst alle aufbewahrten fachlichen Daten. Dazu gehören Definitionen, aktuelle und frühere Zuordnungen, Antworten, Werte, Notizen, Bündel, Pausen, Korrekturen, Papierkorb, Anzeigegruppen, Karten- und Kalendereinstellungen. Geplante Regeländerungen und zulässige Rücknahmen gehören dazu. Die private Ansicht des Eigentümers kann umfangreicher sein als die freigegebene Sicht. Diagramme werden aus den jeweils zulässigen Daten berechnet.

## 08 · Offline und Konflikte

### Entscheiden, was tatsächlich passiert ist

Zuerst Berechtigung und Löschstatus prüfen. Dann feststellen, ob die Änderung bereits verarbeitet wurde, ob sie auf dem bekannten aktuellen Stand aufbaut oder ob zwei Geräte unabhängig gearbeitet haben. Parallele Eingaben müssen bei vertauschter Reihenfolge des Uploads zum gleichen Ergebnis führen.

| Situation | Entscheidung |
|---|---|
| Zweimal derselbe Auftrag | Gespeichertes Ergebnis zurückgeben. Keine zweite Erledigung, Benachrichtigung oder Statistik. |
| Beide haken denselben Termin ab | „Erledigt setzen“ ist eindeutig. Bei gleichem fachlichem Ergebnis einmal zählen, beide Eingaben nachvollziehbar halten. Bei unklarer Urheberschaft neutral „Beide bestätigt“ anzeigen und keinen doppelten persönlichen Erfolg vergeben. |
| Gleiche Instanz, verschiedene IDs | Kalendergebundene Termine über Aufgabe und fachlichen Planungstag abgleichen. Alternative IDs mit allen Verweisen auf den gemeinsamen Eintrag führen. Beim Verschieben einer Einmalaufgabe bleibt die Identität erhalten. |
| Zwei verschiedene Werte | Gültige bewusste Folgeänderung übernehmen. Bei unabhängigen Varianten eine wirksame Fassung verwenden, Alternative erhalten und markieren. Kein erzwungener Dialog. „Andere Eingabe verwenden“ erzeugt eine neue Korrektur. |
| Unterschiedliche Felder | Unabhängige Felder zusammenführen. Wert, Einheit, Status und Durchführungstag als zusammenhängende Antwort behandeln. Änderungen an Rhythmus und Folgeplanung erneut fachlich prüfen. |
| Manuelle Antwort und automatische Konsequenz | Die gültige bewusste Antwort hat Vorrang vor einem automatischen Abschluss, der sie noch nicht kannte. Das gilt auch für ein bewusstes Nein. Antwortzeit und Durchführungstag bleiben erhalten. |
| Rücknahme nach fremder Änderung | Den konkreten Vorgang mit der nun wirksamen Version vergleichen. Bei abweichendem Stand keine teilweise Rücknahme. Aktuellen Stand und gezielte Korrektur anbieten. |
| Papierkorb und spätere Offline-Eingabe | Papierkorb bleibt wirksam. Gültige Eingabe bis zum Fristablauf erhalten. Keine unbeabsichtigte Reaktivierung. |
| Endgültig gelöscht gegen alte Kopie | Gültige endgültige Löschung hat Vorrang, auch vor einer unbekannten Offline-Wiederherstellung. Abgelehnte Änderungen erklären und alte Rohdaten entfernen. |
| Darstellung weicht ab | Pro Konto einheitlich entscheiden, ohne fachlichen Konfliktdialog. Ein ausdrückliches Zurücksetzen einer Ansicht ist eine eigene Änderung. |

**Reihenfolge für gleichzeitige Antworten.** Als technische Vorgabe gilt zuerst die nachweisbare Vorgängerbeziehung. Bei parallelen Varianten entscheiden plausibel vergleichbare, um die zuletzt bekannte Zeitabweichung korrigierte Erfassungszeiten. Bei Gleichstand oder unsicherer Uhr entscheidet eine feste Sortierung der unveränderlichen Vorgangs-IDs. Diese Auswahl sagt bei unsicherer Zeit nichts über die tatsächlich erste Person aus. Beide Varianten bleiben sichtbar, bis eine berechtigte Person den Konflikt auflöst. Für den ersten Test die Upload-Reihenfolge umkehren und falsche Gerätezeiten simulieren.

**Termine.** Kalendertage als Jahr, Monat und Tag erhalten. Technische Zeitpunkte in UTC erfassen. Ein späterer Upload verschiebt keine Fälligkeit. Für gemeinsam genutzte Rhythmen gilt der beim Teilen festgelegte Planungskalender, standardmäßig die Zeitzone des Eigentümers bei Freigabe. Private Vorgaben bleiben bestehen. Bei „sieben Tage nach Erledigung“ gibt es nur einen Folgetermin je gemeinsamem Abschluss. Reine Trackings bekommen keine Pflichtinstanzen.

**Erst laden, dann nachholen.** Der bestehende Startvorgang stößt Terminverarbeitung und Papierkorbbereinigung an. Für einen frisch geladenen Bereich wartet die Automatik, bis alle erforderlichen Daten vorliegen. Bereits vollständige lokale Bereiche bleiben bedienbar. Bei einer veralteten Abrufposition den vorhandenen lokalen Stand und ausstehende Änderungen sichern und den betroffenen Abschnitt vollständig neu abgleichen.

## 09 · Entwicklung in Etappen

Die Pakete sind Entwürfe. Das Ergebnis jeder Zeile ist separat vorführbar. Die K-Kennungen verweisen auf die Prüffälle im nächsten Abschnitt. Ein Teilversuch mit Checkboxen dient der Überprüfung der Technik. Zum geplanten Funktionsumfang gehören auch Habits, Werte und Bündel.

| Paket | Voraussetzung | Vorführbares Ergebnis | Prüfung |
|---|---|---|---|
| P01 · Lokales Konto | Firebase-Verknüpfung für den Entwicklungsstart | Anmeldung optional. Lokaler Start, Kontowechsel und Export erhalten getrennte Bestände. | K01–02 |
| P02 · Zwei eigene Geräte | P01 | Eine vorhandene private Aufgabe kommt vom Handy auf ein zweites Gerät. Offline abhaken, neu starten und genau einmal abgleichen. | K03–04 |
| P03 · Vollständiger privater Bestand | P02 | Wiederholungen, Werte, Versionen, Projekte, Pausen, Korrekturen, Einstellungen und Papierkorb mit Erstimport und Wiederherstellung abgleichen. | K05–08 |
| P04 · Profil und Connections | P01 | Profil, exakte Suche, Kontaktanfrage, Ablehnung, Kontaktsperre und Einladungsübersicht ohne Zugriff auf Fachdaten. | K09 |
| P05 · Erste geteilte Aufgabe | P03, P04 | Einladen, annehmen, im Tagesfeed abhaken, korrigieren und entziehen. Eigener Projektkontext bleibt privat. | K10–13 |
| P06 · Habits und Messwerte | P05 | Gemeinsame Serien, Ja/Nein, Ziele, optionale Messungen und Bündel inklusive geschützter Historie. | K14–17 |
| P07 · Geteiltes Projekt | P06 | Vorhandene und neue Inhalte, beidseitiges Anlegen, Rechte, Überlagerung und Austritt. | K18–20 |
| P08 · Einbringen eigener Inhalte | P07 | Alle vier Varianten mit Vorschau, Bestätigung und sicherem Wiederanlauf. | K21–22 |
| P09 · Persönliche Ansichten | P07 | Kontaktübersicht, Filter, Zähler, persönliche Erinnerungen und Auswertung auf allen betroffenen Ansichten. | K23–24 |
| P10 · Freigabeprüfung | P08, P09 | Entzug, Kontolöschung, Kostenmessung, Wiederanlauf und Gerätetests abgeschlossen. | K25–28 |

**Parallel möglich.** P04 kann neben P02 und P03 entstehen. P08 und P09 können nach P07 parallel laufen. Änderungen am Datenbankschema, am zentralen Aufgaben-Repository und am Startvorgang müssen jeweils zusammengeführt und mit derselben Migration geprüft werden.

### Erster Entwicklungsversuch

Mit zwei isolierten lokalen Datenbanken, einem Testkonto und dem Firebase-Emulator beginnen. Auf Gerät A liegt „Einkaufen“. Gerät B erhält die Aufgabe, geht offline, hakt ab und startet neu. Nach der Verbindung müssen beide Geräte genau einen Abschluss zeigen. Eine erneut übermittelte Bestätigung verändert weder Zähler noch Daten. Danach denselben Fall mit einer parallel geänderten Antwort wiederholen. Die zweite Person kommt erst nach dem privaten Abgleich dazu.

**Rückfallweg.** Neue Tabellen und Zuordnungen ergänzend einführen. Vor der Übernahme eine geprüfte Sicherung anlegen. Private Synchronisierung und Zusammenarbeit separat aktivierbar halten. Bei Fehlern Übertragung pausieren, den letzten konsistenten lokalen Stand und die noch offenen Aufträge bewahren. Alte App-Versionen dürfen neue Berechtigungen und Löschungen nicht aushebeln. Eine Rückkehr zum lokalen Betrieb macht keine bereits übertragene Freigabe rückgängig.

## 10 · 28 konkrete Prüffälle

Alle Fälle sind für die spätere App vorgesehen und noch offen. Für die Prüfung braucht es Max auf zwei Geräten, Anna auf einem dritten und ein unbeteiligtes Testkonto. Ein erfolgreicher Test umfasst die sichtbare Bedienung und den zulässigen Datenbestand. Bei eingeschränktem Zugriff muss auch die Serverantwort frei von den gesperrten Inhalten sein.

| ID | Ausgang und Aktion | Erwartetes Ergebnis |
|---|---|---|
| K01 | Bestehende Installation ohne Netz aktualisieren und ohne Konto starten. | Daten, Bearbeitung und erlaubte Wiederherstellungen bleiben verfügbar. Kein Upload. |
| K02 | Max meldet sich mit offener Änderung ab. Anna nutzt dasselbe Gerät und exportiert. | Kein Zugriff auf Max’ Daten, Fotos oder Warteschlange. Bei seiner Rückkehr ist der Auftrag erhalten. |
| K03 | Gerät B lädt „Einkaufen“, hakt offline ab und startet neu. | Der Haken bleibt erhalten. Nach Abgleich sieht A genau einen Abschluss. |
| K04 | Die Antwort des Servers geht verloren. B sendet denselben Auftrag erneut. | Ein wirksamer Vorgang, keine zweite Statistik oder Benachrichtigung. |
| K05 | Zwei Bestände enthalten gleichnamige Aufgaben. Erstimport mitten in der Übertragung abbrechen und fortsetzen. | Kein Verlust, keine Zusammenführung nur nach Namen, keine halbfertigen automatischen Abschlüsse. |
| K06 | Zwei Geräte erzeugen dasselbe Tagesvorkommen, verschieben eine Einmalaufgabe und behalten einen offenen Vortag. | Ein Eintrag je echtem Vorkommen, stabile verschobene ID und getrennter Vortag. |
| K07 | Offline wird bewusst Nein erfasst, parallel tritt eine automatische Konsequenz ein. | Das Nein behält seinen ursprünglichen Durchführungstag. Zeitumstellung und spätes Hochladen ändern ihn nicht. |
| K08 | Erst Papierkorb und Offline-Änderung, dann endgültiges Löschen und Restore einer alten Sicherung. | Im Papierkorb bleiben gültige Daten während der Frist erhalten. Nach endgültiger Löschung kommt nichts zurück. |
| K09 | Kontakt gefunden, Anfrage abgelehnt oder blockiert. Ein drittes Konto probiert die Einladung. | Kein Zugriff auf Listen, Inhalte, Historie oder versteckte Profile. Abgelaufene Einladungen sind unwirksam. |
| K10 | Max teilt eine Aufgabe aus einem privaten Projekt. Anna nimmt die Einladung zweimal an. | Genau eine Freigabe. Weder Projektname noch Nachbaraufgaben werden übertragen. |
| K11 | Anna und Max haken unabhängig denselben Termin ab. Reihenfolge beim Hochladen vertauschen. | Beide Male derselbe Endzustand, eine Erledigung und keine versehentliche Rücknahme. |
| K12 | Anna ändert einen bereits von Max korrigierten Eintrag. Max versucht die frühere Rücknahme. | Keine stille Überschreibung. Die gültige Antwort und der Änderungshinweis sind sichtbar. |
| K13 | Max entzieht den Zugriff, während Anna offline weiterarbeitet. Später erneute Einladung. | Der alte Auftrag wird abgewiesen. Die lokale Ansicht wird bereinigt. Der Wiedereintritt reaktiviert ihn nicht. |
| K14 | Täglichen Habit und einen Rhythmus ab Abschluss teilen. Eine Person erledigt heute. | Eine gemeinsame Serie, morgen getrenntes Vorkommen und nur ein korrekter Folgetermin. |
| K15 | Zwei verschiedene Messwerte offline eingeben, Geräteuhren verstellen, mehrfach und in umgekehrter Reihenfolge abgleichen. | Dieselbe wirksame Variante, Alternative sichtbar, Korrektur möglich. Kein automatisches Addieren. |
| K16 | Historie ausschalten. Ein überfälliger offener Termin hat eine alte Notiz. | Bearbeitbar ohne alte Notiz, private Serie, frühere Werte, alte Versionsnamen oder Rückschlüsse aus Diagrammen. |
| K17 | Schlafdauer am Dienstag benötigt den nicht freigegebenen Montagabend. | Bis zur erlaubten Freigabe kein abgeleitetes Ergebnis. Kein Nullwert und keine fremden Projektnamen. |
| K18 | Ein gemischtes Projekt teilen. Danach legen beide neue Inhalte an. | Alle freigegebenen Typen erscheinen mit demselben Status. Der ursprüngliche Ersteller bleibt erkennbar. |
| K19 | Alte Daten direkt lesbar, über das Projekt erst ab heute bearbeitbar. Einen Weg entziehen. | Eine Karte, kein Schreiben in den alten Verlauf. Nach Entzug verbleibt nur der andere gültige Umfang. |
| K20 | Anna erstellt ein Tracking im Projekt und tritt aus. Max archiviert und stellt das Projekt später wieder her. | Tracking bleibt bei Max. Austritt bleibt gültig. Archivierung ändert die Terminplanung nicht. |
| K21 | Kopieren und Übertragen jeweils mit und ohne Verlauf durchspielen. | Eigentum und Privatbestand entsprechen der Vier-Fälle-Tabelle. Keine versehentliche zweite aktive Übertragung. |
| K22 | Beim Übertragen fehlen Quellenrechte oder ein Gerät ändert vor Bestätigung das Original. | Keine teilweise Übernahme. Original bleibt verfügbar. Aktualisierte Vorschau und erneuter Versuch sind möglich. |
| K23 | Nach Kontakt und Projekt filtern, bei kleinem Bildschirm und großer Schrift abhaken. | Bild, Status und Eingabe bleiben erreichbar. Eine Erledigung aktualisiert Feed, Kontaktzähler, Projekt und Kalender. |
| K24 | Anna erledigt und Max korrigiert. Beide haben eigene Erinnerungen eingerichtet. | Eine gemeinsame Erledigung, getrennte Zuschreibung, keine doppelte persönliche Leistung. Offene Erinnerungen werden abgeglichen. |
| K25 | Nach widerrufener Einladung Backup importieren und direkten Datenzugriff mit dem dritten Konto prüfen. | Keine Wiederbelebung der Freigabe. Unberechtigte Lese- und Schreibversuche bleiben erfolglos. |
| K26 | Ein Konto mit eigenen Projekten und fremden Beiträgen löschen. | Betroffene Freigaben enden, eigene Daten und Bilder werden bereinigt. Beiträge in fremden Projekten bleiben ohne aktive Kontoidentität. |
| K27 | 1.000 Inhalte und 180 Tage Beispielverlauf laden. Zehnmal die Ansicht wechseln und einen Haken setzen. | Keine fachlichen Schreibvorgänge allein durch Navigation. Nach Erstabgleich nur nötige Änderungen abrufen. Zeit, Datenmenge und Aufrufe messen. |
| K28 | Abgleich pausieren, Netzwerk verlieren, Sitzung erneuern und nach längerer Pause fortsetzen. | Lokale Nutzung bleibt möglich. Nach vollständigem Abgleich stimmen beide berechtigten Geräte überein. Keine veralteten Rechte. |

## 11 · Aufwand, Nachweise und Einstieg

### Was das Projekt tatsächlich aufwendig macht

Die größte Arbeit steckt im verlustfreien Abgleich bestehender Daten und in den Freigabegrenzen. Ein Testkonto mit einer neuen Aufgabe beweist noch keine sichere Übernahme von Historie, Bündeln oder Wiederherstellungen. Der erste technische Meilenstein ist daher P01–P03. P04 kann parallel entstehen.

**Kosten.** Für bereitgestellte Cloud Functions und Cloud Storage im vorgeschlagenen Aufbau ist der nutzungsabhängige Blaze-Tarif einzuplanen. Kostenfreie Kontingente sind möglich. Die Zahl der Nutzer allein reicht für eine Kostenschätzung nicht aus. Vor einer echten Freigabe je Testablauf Dokumentlesevorgänge, Schreibvorgänge, Funktionsaufrufe, übertragenes Volumen und gespeicherte Bilder erfassen. Erstabgleich, normale Tagesnutzung und Rückkehr nach längerer Offline-Zeit separat messen. Keine dauerhaften Abonnements je Aufgabe. [Functions](https://firebase.google.com/docs/functions/get-started) · [Storage](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024) · [Firestore-Abrechnung](https://firebase.google.com/docs/firestore/pricing)

**Wann die Firebase-Verknüpfung für P01 ausreicht.** Die Entwicklungs-App startet auf der vorgesehenen Testplattform und erkennt das richtige Firebase-Projekt. Einen Test mit Authentifizierung, den Firestore-Regeln und Funktionen zunächst im Emulator ausführen. Die reale Datenbankregion, Speicherregion, Funktionsregion und der Kostenrahmen werden vor dem ersten echten Upload geprüft. [Firebase für Flutter](https://firebase.google.com/docs/auth/flutter/start) · [Lokale Tests](https://firebase.google.com/docs/emulator-suite)

**Technische Alternativen.** Ein direkter Abgleich über einzelne Firestore-Dokumente wäre für eine neue einfache Liste kleiner. Er würde hier zusätzliche Konflikt- und Sichtbarkeitsregeln in viele Ansichten tragen. Ein vollständiger Datenbankexport je Änderung erschwert Teilfreigaben und erhöht das Übertragungsvolumen. Die empfohlene Lösung mit lokalem Änderungsprotokoll und geprüften Abrufen braucht mehr Entwicklungsarbeit, hält aber Rechte und Konflikte zentral überprüfbar.

### Wo die Entwicklung ansetzt

| Vorhandene Grundlage | Konsequenz für die Umsetzung |
|---|---|
| [Planung aus Phase 19](https://github.com/ListeFungus/Momentum/blob/4ca8b3b8dbbe5da55f874329c266564cb629cea5/docs/10_tasks_habits/phase_19_sync_preparation/sync_preparation_plan.md) und [Projektregeln](https://github.com/ListeFungus/Momentum/blob/4ca8b3b8dbbe5da55f874329c266564cb629cea5/docs/10_tasks_habits/phase_18_projects/projects_concept.md) | E19-01 bis E19-11 einschließlich späterer Korrekturen beachten. Die dortige frühere Online-Pflicht wurde aufgehoben. |
| [App-Start](https://github.com/ListeFungus/Momentum/blob/4ca8b3b8dbbe5da55f874329c266564cb629cea5/lib/main.dart), [Drift-Schema](https://github.com/ListeFungus/Momentum/blob/4ca8b3b8dbbe5da55f874329c266564cb629cea5/lib/core/database/app_database.dart) und [Sicherung](https://github.com/ListeFungus/Momentum/blob/4ca8b3b8dbbe5da55f874329c266564cb629cea5/lib/core/backup/backup_service.dart) | Kontobereich vor Datenbankzugriff auswählen. Hintergrundverarbeitung pro Bereich steuern. Alte Sicherungen und Migrationen absichern. |
| [Aufgaben-Repository](https://github.com/ListeFungus/Momentum/blob/4ca8b3b8dbbe5da55f874329c266564cb629cea5/lib/features/aufgaben/data/aufgaben_repository.dart), [Terminplanung](https://github.com/ListeFungus/Momentum/blob/4ca8b3b8dbbe5da55f874329c266564cb629cea5/lib/features/aufgaben/data/task_instance_scheduler.dart) und [Korrekturen](https://github.com/ListeFungus/Momentum/blob/4ca8b3b8dbbe5da55f874329c266564cb629cea5/lib/features/aufgaben/data/task_entry_correction_service.dart) | Reale Änderungswege gemeinsam protokollieren. Aufgabeneingabe, Projektansicht und Kalender verwenden denselben fachlichen Weg. |
| [Hauptnavigation](https://github.com/ListeFungus/Momentum/blob/4ca8b3b8dbbe5da55f874329c266564cb629cea5/lib/hauptseiten/hauptseite.dart), [Tagesfeed](https://github.com/ListeFungus/Momentum/blob/4ca8b3b8dbbe5da55f874329c266564cb629cea5/lib/features/aufgaben/presentation/aufgaben_screen.dart), [Aufgabenkarte](https://github.com/ListeFungus/Momentum/blob/4ca8b3b8dbbe5da55f874329c266564cb629cea5/lib/features/aufgaben/presentation/widgets/task_card.dart) und [Projekt](https://github.com/ListeFungus/Momentum/blob/4ca8b3b8dbbe5da55f874329c266564cb629cea5/lib/features/projekte/presentation/project_detail_screen.dart) | Vorhandene Optionsmenüs und Eingaben erweitern. Avatar, kombinierbare Filter und Freigabestand ergänzen. |
| [Vorbereitungstests](https://github.com/ListeFungus/Momentum/blob/4ca8b3b8dbbe5da55f874329c266564cb629cea5/test/features/aufgaben/data/sync_preparation_test.dart), [Projekteingabe](https://github.com/ListeFungus/Momentum/blob/4ca8b3b8dbbe5da55f874329c266564cb629cea5/test/features/projekte/presentation/project_completion_test.dart) und [Backup](https://github.com/ListeFungus/Momentum/blob/4ca8b3b8dbbe5da55f874329c266564cb629cea5/test/core/backup/backup_service_test.dart) | Bestehende Tests ergänzen. Lokale Datenbanken, [Firebase-Emulatoren](https://firebase.google.com/docs/emulator-suite) und getrennte Testgeräte mit denselben Fällen prüfen. |

**Stand der Arbeit.** Fachkonzept, Bedienabläufe, Architektur und Arbeitspakete sind beschrieben. Das begleitende interaktive Beispiel arbeitet nur mit erfundenen Daten. Es ist keine Flutter-Oberfläche. Firebase-Verknüpfung, reale Migration, serverseitige Berechtigungen, Lastmessung und sämtliche App-Prüffälle sind noch offen. Die Planung umfasst weder Veröffentlichung noch Änderungen am Repository.

