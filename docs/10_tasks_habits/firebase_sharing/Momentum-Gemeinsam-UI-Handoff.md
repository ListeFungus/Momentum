# Momentum – Gemeinsam nutzen

> Aktualisierung für die Umsetzung am 14.12.2026: Die Firebase-Grundlage ist inzwischen in main; der UI-Entwurf wurde akzeptiert. START_HERE.md dokumentiert den neuen Prüfstand und vollständigen Auftrag. CODEX_PROMPT.md ersetzt frühere Startprompts. Der folgende Originaltext bleibt als vollständige Fach- beziehungsweise UI-Grundlage erhalten.

UI-Übergabe vom 14. Dezember 2026. Privater interaktiver Entwurf, Version 1.

## Zweck und Referenzstand

Diese Übergabe beschreibt den klickbaren Sites-Prototyp und seine Übertragung in die bestehende Flutter-App. Der Prototyp macht Freigaben, gemeinsame Erfassung und die Folgen von Rechteänderungen erlebbar. Die echte Momentum-App und Firebase wurden dadurch nicht verändert.

| Referenz | Stand |
|---|---|
| Hauptlieferung | [Privaten Prototyp öffnen](https://momentum-gemeinsam-prototyp-6k8x.socialfield128.chatgpt.site) |
| Prototyp-Commit | `0b07176e7b44e9442be3b1e50906729e0f84c042` |
| App-Repository | `ListeFungus/Momentum` |
| Bekannte Ausgangsreferenz | `4ca8b3b8dbbe5da55f874329c266564cb629cea5` |
| Beispieldatum | Montag, 14. Dezember 2026 |
| Laufzeitprüfung | Browserprüfungen und 35/35 gezielte Modelltests; siehe Prüfstand unten |

Die Ausgangsreferenz dokumentiert die bisherige App. Vor der nativen Umsetzung ist der dann aktuelle Branch maßgeblich. Dieses Dokument enthält bestätigte Produktentscheidungen und daraus abgeleitete Bedienregeln. Technische Vereinfachungen der Demo begrenzen den späteren Produktumfang nicht.

## 1. Verbindliche Produktgrundlage

Einzelne Aufgaben, Habits, Trackings und Bündel können geteilt werden. Ein geteiltes Projekt umfasst alle bestehenden und zukünftigen Inhalte. Die Erfassung ist gemeinsam. Eine Antwort oder Erledigung gilt für alle Beteiligten am jeweiligen Vorkommen. Der nächste Wiederholungstermin bleibt eigenständig.

Die Freigabeoption zur bisherigen Historie ist pro Person auswählbar und standardmäßig deaktiviert. Ohne Historie sind aktuelle offene und zukünftige Einträge zugänglich. Der Projekteigentümer behält Projektinhalte auch nach einem Austritt, einschließlich der Beiträge anderer Mitglieder. Urheberschaft bleibt nachvollziehbar. Bereits vorhandenes Material lässt sich wahlweise kopieren oder übertragen, jeweils mit oder ohne Verlauf.

Individualisierung folgt verständlichen Standardwerten und bei Bedarf aufklappbaren Optionen. Routinemäßige Detailentscheidungen werden autonom aus diesen Vorgaben abgeleitet. Erweiterte Gruppen, individuelle Challenges und Coaching bleiben spätere Erweiterungen.

## 2. Gestaltung aus der bestehenden App

Der Entwurf übernimmt die kompakte Aufgabenansicht von Momentum. Links steht der schmale Projektfarbstreifen, in der Mitte der Name, rechts die gewohnte Erfassung. Ein kleines rundes Profilbild kennzeichnet die gemeinsame Nutzung. Die genaue Beteiligung und Rechte stehen in den aufgeklappten Details. Ein Avatar erhält auch ohne Foto einen verständlichen Ersatz.

Checkbox, Ja/Nein und Werteingabe bleiben entsprechend dem bestehenden Erfassungsmodus bedienbar. „Erfasst“ beschreibt eine abgegebene Antwort. Ein bewusstes Nein darf dabei nicht versehentlich als Erfolg gezählt werden. Rücknahme, Entwurfsschutz und bestehende Zielregeln müssen in Flutter erhalten bleiben.

Helle und dunkle Darstellung verwenden ruhige Flächen, dezente Trennlinien und grüne Akzente aus dem vorhandenen Erscheinungsbild. Warnungen und fehlende Rechte benötigen zusätzlichen Text. Die Bedeutung darf nicht ausschließlich aus einer Farbe entstehen.

Auf schmalen Ansichten und bei großer Schrift dürfen Namen umbrechen und Eingaben in eine zweite Zeile wechseln. Primäre Aktionen müssen erreichbar bleiben. Touchflächen, sichtbarer Tastaturfokus und beschriftete Symbolaktionen gehören zur Umsetzung. Die äußere Demo-Steuerung mit Personenwechsel und Simulation wird bei der nativen Umsetzung weggelassen.

## 3. Screenmap

| Ansicht | Inhalt und Einstieg |
|---|---|
| Tagesfeed | Gemeinsame und private Inhalte in der bestehenden Liste. Filter Alle, Privat und Gemeinsam, zusätzlich kombinierbare Projekt- und Personenfilter. Avatar öffnet die zugehörige Person. Details nennen Herkunft, Erfassung und Freigabe. |
| Projekte | Private und gemeinsame Projekte mit Mitgliedern und Einladungsstatus. Im Projekt vorhandene Inhalte öffnen, neue Inhalte erstellen, bestehendes Material hinzufügen und Zugriff verwalten. |
| Connections | Bestätigte Kontakte und gemeinsame Inhalte. Suche über den vollständigen Benutzernamen, beispielsweise `@lea.meyer`. Kein allgemeines öffentliches Verzeichnis. |
| Person | Gemeinsame Projekte, einzeln geteilte Inhalte und deren Bearbeitungsstand. Inhalte erscheinen ohne doppelte Zählung durch mehrere Freigaben. |
| Einladungen | Eingehende und ausgehende Kontakt-, Inhalts-, Projekt- und Übernahmeanfragen. Freigabeumfang, Rechte und Historie vor Annahme prüfen. Annehmen, ablehnen oder zurückziehen. |
| Profil | Name, Benutzername und Profilbild. Zugang zu Connections, Einladungen und persönlichem Abgleichstatus. Benachrichtigungseinstellungen sind im Prototyp demonstrativ. |
| Kalender | Beispielwoche mit derselben Aufgabenbedienung und denselben Zugriffsrechten. Die vollständige Kalenderlogik bleibt Aufgabe der bestehenden App. |

Die untere Navigation behält Aufgaben, Kalender und Projekte. Connections und Profil sind über Seitenmenü beziehungsweise Profilzugang erreichbar. Leere Listen, fehlende Suchtreffer und verlorener Zugriff erhalten jeweils eine verständliche Rückmeldung.

## 4. Teilen und Rechte verständlich machen

Der Einstieg erfolgt beim vorhandenen Inhalt oder Projekt. Zuerst zeigt der Dialog den Umfang. Anschließend wählt man eine Person und eines der verständlichen Rechteprofile „Gemeinsam bearbeiten“ oder „Nur ansehen“. „Rechte einzeln anpassen“ öffnet zusätzliche Schalter. Historie bleibt als eigenständige Option sichtbar.

Die Rechte unterscheiden Ansehen, Erledigen und Werte erfassen, Bearbeiten sowie bei Projekten das Erstellen und Entfernen eigener Inhalte. Ein Eigentümer verwaltet Einladungen und Rechte. Das ist die in der Demo abgebildete Verwaltungsregel. Umfangreichere delegierte Verwaltung ist dadurch noch nicht umgesetzt.

„Nur ansehen“ verhindert auch Abhaken, neue Werte, Notizänderungen, Korrekturen und Rücknahme. Eigene Darstellungsfilter bleiben nutzbar. Änderungen an Rechten müssen im schreibenden Datenpfad geprüft werden. Eine ausgeblendete Schaltfläche ersetzt diese Prüfung nicht.

Nach dem Absenden lautet der Zustand „Einladung ausstehend“. Zugriff entsteht erst mit der Annahme einer weiterhin gültigen Einladung durch das adressierte Konto. Nach Annahme zeigt die Oberfläche „Mit Anna geteilt“ beziehungsweise die Mitgliederverwaltung. Eine Connection allein gibt keine Inhalte frei. Eine zurückgezogene Einladung darf später keinen Zugang eröffnen.

Bei mehreren Freigabewegen zeigt die Oberfläche den wirksamen Zugriff. Ein einzelner Inhalt kann gleichzeitig direkt und über sein Projekt geteilt sein. Dadurch entsteht ein gemeinsamer Eintrag in der Liste. Beim Entfernen eines Zugriffswegs bleiben andere gültige Freigaben wirksam.

## 5. Historie, Eigentum und Kopieren

Die Historiegrenze gilt pro Empfänger. Alte abgeschlossene Einträge desselben Tages können bereits vor einer Freigabe entstanden sein. Eine reine Tagesprüfung ist deshalb unzureichend. Bereits offene Vorkommen bleiben bearbeitbar. Frühere Antworten, Werte, Eintragsnotizen und private Definitionsinformationen dürfen ohne entsprechende Freigabe nicht erscheinen. Diagramme, Streaks und Exporte müssen dieselbe Sichtgrenze beachten.

Die Option „Bisherigen Verlauf mitnehmen“ beim Hinzufügen ist unabhängig von der Leseberechtigung einzelner Mitglieder. Ein Projekt kann importierte Historie besitzen, während ein Mitglied diese weiterhin nicht sehen darf.

| Hinzufügen | Ohne Verlauf | Mit Verlauf |
|---|---|---|
| Kopieren | Eigenständiger neuer Inhalt. Das private Original bleibt unverändert. | Eigenständige Kopie einschließlich ausgewähltem bisherigen Verlauf. Das Original bleibt erhalten. |
| Übertragen | Der laufende Inhalt geht an den Projekteigentümer. Ausgeschlossener früherer Verlauf bleibt privat beim bisherigen Eigentümer. | Inhalt und Verlauf gehen in das Projekt über. Die Sichtbarkeit richtet sich weiterhin nach den einzelnen Freigaben. |

Bei Übertragung in das Projekt einer anderen Person benennt die Bestätigung den neuen Eigentümer. Die Demo bildet dessen Annahme als Übernahmeanfrage ab. Bis zur Annahme bleibt der bisherige Zustand bestehen. Eine inzwischen veränderte oder ungültige Übernahme muss verständlich zurückgewiesen werden.

Der Austrittsdialog erklärt, dass Inhalte und Beiträge im Projekt bleiben und keine persönliche Kopie entsteht. Er nennt gegebenenfalls weitere direkte Freigaben. Das Beenden einer Freigabe löscht keine Inhalte. Eigentum, Urheberschaft und Zugriffsrecht bleiben getrennte Eigenschaften.

## 6. Private Daten, Bündel und Offline-Betrieb

Eine Einzelfreigabe eröffnet keinen Zugriff auf das umgebende private Projekt. Das gilt auch für dessen Namen, andere Inhalte, Gruppentitel und Auswertungen. Profilinformationen und Kontaktdaten sind ebenfalls auf die vorgesehene Sichtbarkeit zu begrenzen.

Bei Bündeln zeigt die Freigabe die benötigten Quellen ausdrücklich. Verknüpfungen dürfen nicht unbemerkt weitere private Messwerte zugänglich machen. Fehlt eine erforderliche Quellenfreigabe, erklärt der Dialog das Problem. Eine Berechnung darf keine verborgenen Quellwerte indirekt verraten. Kopien benötigen unabhängige Verknüpfungen innerhalb der Kopie.

Offline erfasste Antworten erhalten die Rückmeldung „Auf diesem Gerät gespeichert“ und einen ausstehenden Abgleich. Erst der Abgleich macht sie für die andere Person verfügbar. Die bestehende lokale Nutzbarkeit von Momentum bleibt Grundlage der nativen Umsetzung.

Entzogene Rechte müssen beim späteren Hochladen erneut geprüft werden. Eine abgelehnte Änderung erhält eine konkrete Erklärung. Eine neue Einladung darf alte, unter einer früheren Freigabe wartende Änderungen nicht wieder zulassen. Ein offline gebliebenes Gerät erfährt vom Entzug erst beim nächsten Kontakt. Bereits extern angefertigte Kopien lassen sich nicht zurückholen.

## 7. Tatsächliche Grenzen des Prototyps

- Alle Daten liegen im Arbeitsspeicher der Demo. Neuladen oder Zurücksetzen stellt die Beispieldaten wieder her. Max und Anna sind umschaltbare Demonstrationsperspektiven.
- Es gibt keine echte Anmeldung, Firebase-Anbindung, Zustellung, geräteübergreifende Echtzeitübertragung oder wirksame serverseitige Sicherheit. Rechteprüfungen im Browser demonstrieren das gewünschte Verhalten.
- Der feste Beispieltagesstand ist der 14. Dezember 2026. Es gibt keine tatsächliche Fortschreibung von Serien, keine vollständigen Missed Policies und keine vollständige Auswertungslogik. Der Kalender zeigt eine exemplarische Woche. Gruppen und Priorität sind vereinfachte Beispielansichten.
- Das Recht zum Entfernen eigener Inhalte ist konfigurierbar. Ein funktionierender Papierkorb einschließlich Fristen und Wiederherstellung ist nicht umgesetzt.
- Die Kontaktanfrage an Lea zeigt einen ausgehenden Ablauf. Lea besitzt keine umschaltbare Empfängerperspektive in der Demo.
- Profilbilder und Einstellungen sind lokal demonstriert. Es gibt keinen Storage-Upload und keine ausgelösten Benachrichtigungen oder Erinnerungen.
- Offline werden ausgewählte Erfassungen simuliert. Einladungen, Rechteänderungen, Übernahmen und neue gemeinsame Inhalte verlangen in der Demo eine simulierte Verbindung. Das bildet keinen vollständigen Offline-Vertrag der App ab.
- Bereits anderweitig freigegebenes Material verlangt vor der Übernahme eine Auflösung dieser Freigaben. Bündel werden mit unabhängigen Quellen kopiert. Eine Übertragung ist blockiert, wenn Quellen noch in anderen Bündeln verwendet werden. Private Archive werden im Modell erhalten; eine eigene Archivansicht ist nicht Teil dieser Demo.
- Für gegenläufige parallele Offline-Antworten ist kein vollständiger Konfliktdialog umgesetzt. Dafür bleibt das Fachkonzept der App maßgeblich.

## 8. Schritte für die native Umsetzung

1. Firebase-Verknüpfung, aktuellen Branch und bestehenden App-Stand feststellen. Bestätigte Entscheidungen aus dem Firebase-Plan, Phase 19 und dieser Übergabe zusammen lesen. Abweichungen zwischen der bekannten Ausgangsreferenz und aktuellem Code berücksichtigen.
2. Bestehende Navigation und Komponenten erweitern. Bekannte Einstiegspunkte sind `lib/hauptseiten/hauptseite.dart`, `lib/features/aufgaben/presentation/aufgaben_screen.dart`, `lib/features/aufgaben/presentation/widgets/task_card.dart` sowie die vorhandenen Projektansichten. Neue Pfade erst aus der tatsächlichen Repository-Struktur ableiten.
3. Identität, Profile und Freigaben an die bestehende lokale Datenhaltung anbinden. Vorhandene Aufgaben-, Projekt- und Instanzidentitäten erhalten. SQLite und Drift bleiben die unmittelbar nutzbare Arbeitsgrundlage. Freigabestatus und Übertragungsstatus ergänzen die bisherigen fachlichen Zustände.
4. Rechte, Historie und Quellenzugriff zentral berechnen. Tagesfeed, Projekt, Kalender und Auswertung verwenden denselben wirksamen Zugriff. Private Daten werden bereits beim Transport begrenzt. Reine Maskierung in Widgets genügt nicht.
5. Einladungen, gemeinsame Erfassung, Korrektur, Kopieren und Übertragen schrittweise anbinden. Echte Änderungen dauerhaft erfassen. Wiederholte Übertragung und zweimaliges Abhaken dürfen keine Doppelwirkung erzeugen. Das bestehende Konfliktmodell aus Phase 19 bleibt maßgeblich.
6. Backend-Regeln, Offline-Abgleich und Migration mit getrennten Konten und realistischen Daten prüfen. Danach die native Oberfläche gegen den Prototyp und die unveränderten bisherigen Abläufe vergleichen.

## 9. Akzeptanzkriterien

Die folgenden Kriterien bilden den vollständigen Prüfauftrag für die native Umsetzung. Die konkret ausgeführten Prototyp-Prüfungen sind darunter getrennt dokumentiert.

| ID | Nachweis |
|---|---|
| UI01 | Alle Inhaltstypen funktionieren im gemeinsamen Tagesfeed. Projekt- und Personenfilter sind kombinierbar und erzeugen keine Duplikate. |
| UI02 | Einzelfreigabe und Projektfreigabe zeigen ihren Umfang vor Bestätigung. Abbrechen verändert nichts. |
| UI03 | Ausstehend, angenommen, abgelehnt und zurückgezogen sind unterscheidbar. Ausstehende Einladungen gewähren keinen Inhaltszugriff. |
| UI04 | Historie bleibt pro Person erhalten. Verborgene Werte erscheinen weder direkt noch in abgeleiteten Anzeigen. |
| UI05 | Fehlende Rechte verhindern Erfassung, Korrektur und Verwaltung mit nachvollziehbarer Rückmeldung. Wiedererteilte Rechte wirken konsistent. |
| UI06 | Alle vier Kombinationen aus Kopieren oder Übertragen und mit oder ohne Verlauf bewahren Eigentum und Daten wie beschrieben. |
| UI07 | Gemeinsame Erfassung, Ja/Nein, Werteingabe und Rücknahme beziehen sich auf dasselbe Vorkommen und halten den Akteur fest. |
| UI08 | Austritt und Entfernen erhalten Projektinhalte. Fortbestehende andere Freigaben werden erklärt. |
| UI09 | Offline-Erfassung, ausstehender Abgleich und Ablehnung nach Zugriffsentzug sind erkennbar. |
| UI10 | Hell und Dunkel funktionieren mit langen Namen und fehlenden Profilbildern. Status ist zusätzlich zur Farbe bezeichnet. |
| UI11 | Bei 320 und 390 Pixel Breite sowie großer Schrift bleiben Inhalte und Dialogaktionen ohne Überlagerung erreichbar. |
| UI12 | Touch, Tastatur, sichtbarer Fokus, Dialogfokus, Escape und Fokus-Rückgabe funktionieren. Symbolaktionen sind verständlich beschriftet. |

### Tatsächlich ausgeführte Prüfung

**35 von 35 gezielten Modelltests bestanden.** Die wiederholbare Testsuite liegt im Prototyp-Quellstand unter `tests/model_checks.mjs`. Sie prüft insbesondere Zugriffswege, historische Sichtgrenzen einschließlich bereits abgeschlossener Einträge desselben Tages, Bündelquellen, unabhängige Kopien, Übertragungen und abgelehnte Offline-Aufträge nach Rechteverlust. Beide JavaScript-Dateien wurden zusätzlich auf Syntax geprüft.

Im Browser wurden diese Abläufe tatsächlich durchgeführt:

- Max erledigt „Einkaufen“. Anna sieht denselben Abschluss und den Vermerk „von Max“.
- Max lädt Anna zu einem noch offenen einzelnen Habit ein. Erst nach Annahme kann Anna ihn erfassen.
- Der einzeln geteilte Habit verrät auch in der Gruppenansicht den Namen des privaten Herkunftsprojekts nicht.
- Im nur lesbaren Projekt „Wochenende am See“ erscheinen weder Eingabe noch Bearbeitungs- oder Hinzufügen-Aktionen für Max.
- Anna erfasst „Einkaufen“ offline. Max entzieht ihr anschließend den Projektzugriff. Annas Abgleich wird abgelehnt und nennt den betroffenen Inhalt.
- Anna überträgt „Kräuter pflegen“ in Max’ Projekt. Die Eigentumsfolge wird vorher angezeigt. Erst nach Max’ Annahme erscheint der Inhalt im Projekt. Anna bleibt als Erstellerin sichtbar.
- Tagesfeed und Connections wurden in Hell/Dunkel visuell geprüft. Der Freigabedialog wurde bei 320 CSS-Pixel App-Breite und großer Schrift geprüft; Inhalts- und Scrollbreite betrugen beide 308 Pixel, ohne horizontalen Überlauf.
- Shift+Tab hält den Fokus im Freigabedialog. Escape schließt ihn und gibt den Fokus an den Auslöser zurück.

Die schmale Ansicht war ein Browser-Container, kein physisches Android-Gerät. Eine vollständige native Accessibility-Prüfung, Bildschirmtastaturtests, alle Formularvarianten und sämtliche Kombinationen aus Filtern und Rechten sind nicht als ausgeführt behauptet. UI-Abnahme durch den Nutzer und serverseitige Firebase-Prüfungen stehen noch aus.

## So lässt sich der Entwurf schnell prüfen

1. Im Tagesfeed „Einkaufen“ abhaken und über die äußere Demo-Leiste von Max zu Anna wechseln.
2. „Einen Habit teilen“ öffnen. Eine Person, Rechte und Historie wählen. Die ausstehende Einladung in Annas Ansicht öffnen und annehmen.
3. Unter Demo „Kopieren oder übertragen“ öffnen. Die vier Kombinationen aus Eigentumsweg und Historieauswahl vergleichen.
4. In der Demo Hell/Dunkel, große Schrift und Offline umschalten. Über das App-Menü Profil, Connections und Einladungen aufrufen.

Auf dem Smartphone stehen die direkten Beispielabläufe im oberen Button „Demo“. Die äußere Demo-Leiste gehört nicht zur späteren App. Neuladen setzt ausschließlich die Beispieldaten zurück.

## 10. Kompakter Codex-Auftrag für die spätere Umsetzung

```text
Setze das beauftragte nächste Paket für Momentum gemäß Firebase-Plan und
Momentum-Gemeinsam-UI-Handoff.md um. Lies zuerst den vorhandenen Master-Skill
und die einschlägigen Projektregeln. Arbeite autonom und kontingentsparend.

Prüfe zuerst, ob Firebase tatsächlich mit der App verknüpft ist. Ermittle
den aktuellen Branch und vorhandene Änderungen. Respektiere den bestehenden
Arbeitsbranch. Keine zusätzlichen unautorisierten Branches, Pushes, Merges
oder Deployments. Verwende die angegebene Baseline als Vergleichsreferenz.

Lies nur die für das Paket relevanten Dateien und vorhandenen Tests.
Erweitere die bestehende Flutter-UI und Datenebene. Erhalte Drift,
Offline-Nutzung, Instanzidentitäten und Fachregeln. Die Demo liefert
Bedienung und Zustände. Ihre vereinfachte Speicherlogik wird nicht übernommen.

Implementiere nach Plan in überprüfbaren Schritten. Prüfe Rechte und
Historie im Datenpfad und serverseitig. Belege vor echter Freigabe die
Firebase Rules im Emulator mit getrennten Konten, verweigerten Zugriffen,
Historie, Bündelquellen und Rechteentzug. Prüfe auch Offline-Abgleich,
Doppelübertragung und bestehende lokale Abläufe. Dokumentiere ausgeführte
Prüfungen, Ergebnisse und Lücken. Keine Fertigmeldung ohne Nachweise.
```

## Zugehörige Grundlage

Der technische Gesamtplan bleibt [Momentum-Firebase-Plan.md](https://chatgpt.com/library?file_id=libfile_2ccb414c724881919effd1c02b82d0ca&account_id=personal). Der UI-Entwurf ergänzt diesen Plan. Die bekannte App-Referenz ist [ListeFungus/Momentum bei 4ca8b3b8](https://github.com/ListeFungus/Momentum/tree/4ca8b3b8dbbe5da55f874329c266564cb629cea5).
