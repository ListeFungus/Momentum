# Momentum – Firebase und gemeinsame Nutzung: Umsetzungsauftrag

Übergabe aktualisiert: 15. Dezember 2026. Vorprüfung: 14. Dezember 2026. Zielrepository: **ListeFungus/Momentum**. Arbeitsbranch für Codex: **codex/firebase-sharing**. Dieser Branch wird mit den fünf Planungsdokumenten auf GitHub bereitgestellt, ausgehend vom unten geprüften main-Stand. Codex holt **origin/codex/firebase-sharing** und richtet seinen lokalen Branch daran aus; kein manuelles Verschieben oder Entpacken einer ZIP ist erforderlich. Den aktuellen origin/main zusätzlich vergleichen, ohne andere Branches automatisch zu integrieren.

## 1. Ergebnis der Vorprüfung

**Die vorhandene Android-Grundlage erlaubt den lokalen Entwicklungsstart für den gesamten freigegebenen Plan.** Konten, Synchronisierung und gemeinsame Nutzung sind die jetzt zu implementierenden Funktionen. Ihre bisherige Abwesenheit ist kein Anlass, die Produktplanung erneut zu eröffnen.

| Nachweis | Geprüfter Stand |
|---|---|
| main | [45cfc49c686f0b2f3b5b25f9cd367e31faf79165](https://github.com/ListeFungus/Momentum/commit/45cfc49c686f0b2f3b5b25f9cd367e31faf79165) |
| Merge | [PR #43: Add Firebase foundation and isolated emulator setup](https://github.com/ListeFungus/Momentum/pull/43), gemerged am 14.12.2026 um 23:36 Uhr Europe/Berlin |
| CI dieses main-Stands | [analyze-and-test erfolgreich](https://github.com/ListeFungus/Momentum/actions/runs/49410487516/job/152084091578); Flutter 3.29.3, Analyse und Flutter-Tests |
| Android | Dart-/Android-Registrierung stimmen intern überein; Firebase startet asynchron nach der lokalen Oberfläche. Mindestversion Android API 23. |
| Lokal | Drift-Schema 26 mit 22 Tabellen; bestehende Fachregeln, Migrationen und Korrekturlogik sind die Grundlage. |
| Backend | Firestore-Regeln verweigern alle Clientzugriffe. Functions enthält ein leeres Modul. Auth, Firestore und Functions sind als isolierte CLI-Emulatoren konfiguriert. |
| Fehlende Anschlussarbeit | Kein Flutter-Emulatoranschluss, kein wiederverwendbarer Firebase-Bereitschaftszustand, keine Kontoabgrenzung, Outbox oder Freigabeverarbeitung; Storage noch nicht eingerichtet. |

Diese Vorprüfung umfasst Quellcode, Konfigurationen, bestehende Fachverträge, den gemergten PR und dessen main-CI. In dieser Reviewumgebung waren Flutter, Dart und adb nicht verfügbar. Es wurden hier keine Flutter-, Build-, Emulator- oder Gerätetests wiederholt. Lediglich die vorhandenen JavaScript-Dateien wurden auf Syntax und die JSON-Dateien auf Lesbarkeit geprüft.

Der PR beschreibt zusätzlich 269 bestandene Tests, einen Android-Debug-Build mit JDK 17 und einen Emulator-Smoke-Test. Diese Angaben stammen aus dem PR-Bericht. Der Smoke-Test prüft Auth-Anlage, verweigerte Firestore-Zugriffe und Emulatorregistrierung; er beweist keine gemeinsame Bearbeitung und keine aufrufbare Fachfunktion. Der manuelle Offline-Start des neuen APKs mit bestehendem Bestand ist laut Setupdokument noch offen.

## 2. Verbindlichkeit und aktualisierter Auftrag

Der Nutzer hat den UI-Entwurf akzeptiert und beauftragt jetzt **alle Pakete P01–P10**, einschließlich **K01–K28** und **UI01–UI12**. Die noch offenen Firebase-Anschlussarbeiten einschließlich B0 führt Codex ebenfalls aus. Nach bestandenen Etappen autonom weiterarbeiten. Es gibt keine erneute Freigabefrage zwischen den Paketen. Ein technischer Teilversuch ist ein Zwischenstand, kein Ersatz für den Gesamtumfang.

Die beiden beigefügten Originaldokumente bleiben vollständig erhalten:

- **Momentum-Firebase-Plan.md:** Fachumfang, Architektur, Offline-/Konfliktregeln, Pakete und 28 Prüffälle.
- **Momentum-Gemeinsam-UI-Handoff.md:** angenommene Gestaltung, Bedienwege und zwölf UI-Kriterien.

**Aktualisierung gegenüber dem ursprünglichen Wortlaut:** Die Firebase-Grundlage ist inzwischen in main. Die damalige Ausgangsreferenz 4ca8b3b8 ist historisch. Die UI-Abnahme ist erfolgt. Abschnitt 10 des ursprünglichen UI-Handoffs mit „nächstes Paket“ und „bestehenden Branch respektieren“ wird durch CODEX_PROMPT.md ersetzt: vollständiger Umfang auf codex/firebase-sharing. Der alte Hinweis „Voraussetzung noch offen“ im Plan beschreibt den damaligen Stand.

Aktueller Nutzerauftrag und Repositoryregeln beachten. AGENTS.md und CONTEXT.md sowie fachlich einschlägige ADRs und Phase-19-Entscheidungen lesen. Frühere Ausschlüsse von Konten, Rollen und Outbox begrenzen die damalige Vorbereitungsphase; sie untersagen diese jetzt beauftragten Funktionen nicht. Bei einem echten Widerspruch zu einer späteren bestätigten Fachentscheidung den betroffenen Punkt klären, statt ihn still umzudeuten.

## 3. Produktumfang, der vollständig erhalten bleibt

Einzelne Inhalte **und** Projekte sind teilbar. Alle vorhandenen Typen gehören dazu: Aufgaben, Habits, Ja/Nein, Werte, reine Trackings und berechnete Bündel. Beide Personen bearbeiten dasselbe Vorkommen; eine Erledigung gilt gemeinsam, der nächste Termin bleibt eigenständig. Gemeinsame, heute relevante Habits stehen bereits im normalen Tagesfeed. Kontakte, Projekte und persönliche Filter erzeugen keine Kopien und keine doppelte Zählung.

Historie ist pro Empfänger optional und standardmäßig aus. Offene Altvorkommen bleiben zugänglich, vor Freigabe abgeschlossene Einträge desselben Tages können bereits privat sein. Alte Notizen, Versionsnamen, Korrekturen, private Projektbezüge und abgeleitete Statistiken dürfen nicht durch Transport, Cache oder Auswertung durchsickern. Mehrere Zugriffswege dürfen Aktion und Historie nicht unzulässig kombinieren: Mindestens ein gültiger Weg muss beides gemeinsam erlauben.

Eigentümer, Ersteller, erfassende und korrigierende Person bleiben getrennt. Beiträge in einem Projekt gehören dem Projekteigentümer und bleiben nach Austritt erhalten. Kopieren und Übertragen funktionieren jeweils mit oder ohne Verlauf; übernommener Verlauf und Leserechte einzelner Mitglieder sind zwei getrennte Entscheidungen. Kopien erben keine Rechte. Bei Übertragung bleiben alte Einzelzugänge bis zum bestätigten Wechsel bestehen; anschließend gelten die ausdrücklich bestätigten Zugänge des Zielprojekts. Ein neuer Eigentümer bestätigt die Übernahme. Ausgeschlossene private Historie bleibt privat. Keine halbfertige Übernahme und kein zweites aktives Original.

Bündel berechnen Werte aus unabhängigen Quellen und besitzen keine eigenen Erfassungen. Quellenrechte müssen jedes tatsächlich benötigte Vorkommen umfassen. Abhängige private Bündel dürfen keine Quelle unbemerkt verlieren. Anzeigegruppen sind ein eigenes Ordnungsmerkmal; sie werden nicht zu Projekten oder Bündeln umgedeutet.

Die Demo enthält Vereinfachungen, die den Auftrag nicht einschränken: Eine direkte Inhaltseinladung ist ohne vorherige Connection möglich. Offline vorbereitete Verwaltungsaktionen können als ausstehend gespeichert werden; Rechte, Übernahmen und Entzug gelten verbindlich erst nach Serverbestätigung. Äußere Demo-Steuerungen und der feste Beispieltagesstand kommen nicht in die Flutter-App. Erstes nutzbares UI ist 1:1 mit mehreren möglichen Kontakten; Gruppenoberfläche, Wettbewerbe und Coaching bleiben spätere Erweiterungen.

## 4. B0 – technische Anschlussarbeiten vor den ersten Cloud-Aktionen

### Eindeutige Testumgebung und Firebase-Bereitschaft

Firebase-Initialisierung zentral mit abwartbarem Bereitschafts-, Fehler- und Wiederholungszustand anbieten. Die lokale Oberfläche und Drift bleiben sofort verfügbar; nur Cloud-Aktionen warten auf ihre Voraussetzung. Plattformen ohne Firebase-Konfiguration bleiben lokal benutzbar. Android ist die aktuell konfigurierte Cloud-Zielplattform; neue reale Plattformregistrierungen gehören nicht automatisch zu diesem Auftrag.

Flutter ausdrücklich auf das isolierte **demo-momentum** ausrichten und Auth, Firestore, Functions sowie später Storage vor erster Verwendung mit den jeweiligen Emulatoren verbinden. Projekt-ID muss zwischen App, Emulatoren und Backend zusammenpassen. Die CLI-Voreinstellung allein genügt nicht. Emulatorbetrieb darf bei fehlendem Dienst nicht unbemerkt ins echte Projekt zurückfallen. Host/Ports und eine nur für Entwicklung geltende Android-HTTP-Freigabe anhand der tatsächlichen Windows-/WSL-/Geräteumgebung prüfen. Für ein Android-AVD auf demselben Host ist 10.0.2.2 üblich, aber nicht pauschal für jedes Gerät korrekt. [Firebase: Functions-Emulator](https://firebase.google.com/docs/emulator-suite/connect_functions) · [Auth-Emulator](https://firebase.google.com/docs/emulator-suite/connect_auth)

Vorhandene Versionsbindung beibehalten, benötigte kompatible Clients und Backend-Pakete gezielt ergänzen. Das Repository dokumentiert JDK 17 für den Android-Build und JDK 25 für die Firebase-Emulatoren, Functions nutzt Node 24. Vorhandene Installationen prüfen; keine pauschalen SDK-Upgrades oder globalen Systemumbauten.

### Backup und Migration zuerst absichern

Die nächste Drift-Migration muss alle bisher unterstützten Backups einschließlich **Schema 26** übernehmen können. Aktuell erlaubt BackupService.prepare() ausdrücklich 22–25 plus die jeweils aktuelle Version. Bei einer Erhöhung auf 27 würde dadurch 26 abgewiesen. Nur eine zusätzliche Zahl reicht nicht: erwartete Tabellen/Spalten und Importmigration müssen zum Quellformat passen.

Export und Restore arbeiten bislang mit sämtlichen Tabellen. Vor Einführung von Konten, Outbox und Freigaben eine ausdrückliche Auswahl zulässiger eigener Fachdaten und eine versionsfeste Importmigration einführen. Fremde freigegebene Daten, Zugangstoken, technische Freigaben und fremde Warteschlangen dürfen nicht in den persönlichen Export geraten. Ein Restore darf Serverlöschungen, Entzug und Kontogrenzen nicht zurücksetzen. Bestehende Prüfsumme, isolierte Vorprüfung, Fremdschlüsselprüfung und atomare Übernahme weiterverwenden.

Nachweise mit isolierten Datenbanken und gesicherten Testkopien führen. Keine vorhandene Benutzerinstallation löschen, zurücksetzen oder mit einem Testimport überschreiben.

## 5. Architektur und Reihenfolge der Implementierung

Zuerst P01–P03: optionales Konto, getrennte lokale Bestände, dauerhafter Abgleich zwischen eigenen Geräten und vollständiger privater Datenumfang. P04 kann nach P01 unabhängig entstehen. Danach P05–P09 für gemeinsame Inhalte, Projekte, Hinzufügen und Ansichten, anschließend P10 zur Gesamtprüfung. Das ist eine Ausführungsreihenfolge innerhalb eines Auftrags.

Auf bestehendem Drift-Repository aufbauen. Fachänderung und dauerhafter Übertragungsauftrag werden in derselben lokalen Transaktion gespeichert. Vorgangs-ID, Konto, Ausgangsrevision, Akteur und gültiger Freigabestand ermöglichen Wiederanlauf und Idempotenz. Eingespielte Änderungen erzeugen keine erneuten Benutzeraufträge. Lokale Versionsnummern und Zeitstempel allein reichen für konkurrierende Geräte nicht aus.

Das Backend prüft Identität, Aktion, Vorkommen, aktuellen Zugriff und Historie gemeinsam. Fachzustand, verarbeiteter Auftrag und Änderungsnachweis werden konsistent gespeichert. Der Client erhält nur den zulässigen Ausschnitt, inkrementell und paginiert. Ein kleiner kontobezogener Änderungshinweis ersetzt keine Prüfung beim Abruf. Direkte breite Client-Lese-/Schreibrechte auf Fachsammlungen sind kein Ersatz für diesen Vertrag. Callable-Funktionen brauchen eigene Autorisierung, auch wenn sie mit Admin-Rechten arbeiten.

Vor automatischer Terminverarbeitung und Papierkorbbereinigung muss ein neu geladener Bereich vollständig und konsistent sein. Bestehende vollständige lokale Bereiche bleiben offline bedienbar. Stabile Instanzidentitäten, Datumssemantik, Löschmarker und die Konfliktentscheidungen des Plans beibehalten. Nach Konto- oder Rechtewechsel keine alten Abonnements, Caches oder verspäteten Antworten in die neue Sitzung übernehmen. Eine neue Freigabe-ID darf alte Offline-Aufträge nicht wieder gültig machen.

Bestehende Komponenten und Navigation erweitern. Profil, Connections, Einladungen, Teilen, Rechte, Historie, Kopieren/Übertragen, Avatare und kombinierte Filter gemäß UI-Handoff anbinden. Eingabeentwürfe, kompakte Karten und bestehende Ja/Nein-/Wertelogik bewahren. Keine neue Grundsatz- oder Designrunde.

## 6. Nachweise und Fertigkriterien

IMPLEMENTATION_STATUS.md ist die einzige laufende Arbeitsübersicht. Dort B0, P01–P10 sowie jede K- und UI-Kennung mit Codepfaden, Testbeleg und offenem Rest aktualisieren. Keine parallelen Ersatzroadmaps. Ein Kriterium ist erst bestanden, wenn erwartetes Verhalten und zulässiger Datenbestand belegt sind. Ein Demo-Modelltest, ein Mock oder ein registrierter Functions-Emulator ersetzt keinen entsprechenden Integrationstest.

Erst die geänderten Fachregeln und Risiken gezielt prüfen: Migration/Schema-26-Backup, Kontowechsel, zwei Geräte desselben Kontos, zweites und unbeteiligtes Konto, erlaubte und verweigerte Zugriffe, tatsächliche Functions-Aufrufe, Storage, Historie, Bündelquellen, Offline-Neustart, doppelte und umgekehrt angeordnete Übermittlung, verstellte Uhren, Entzug/Wiedereintritt, Korrektur/Undo, endgültige Löschung/Restore und vier Varianten des Einbringens. Vorhandene fachliche Tests wiederverwenden; keine Tests, die nur die neue Implementierung spiegeln.

Nach Integration einmal den erforderlichen vollständigen Flutter-Testlauf und die Analyse ausführen, betroffenen Android-Build prüfen und die Backend-/Rules-Suite in isolierten Emulatoren ausführen. Wiederholungen nur nach relevanten Änderungen oder zur Klärung eines konkreten Fehlers. Native UI in Hell/Dunkel, bei 320/390 logischen Pixeln, großer Schrift, langen Namen und geeigneten Eingabemethoden prüfen; aussagekräftige Screenshots lokal ablegen. K27 mit 1.000 Inhalten und 180 Tagen Verlauf messen, einschließlich Aufrufen und Volumen. Navigation allein darf keine unnötigen Fachänderungen erzeugen.

Fehlende Umgebung oder Geräteabnahme präzise offen ausweisen. Keine grünen Häkchen für nicht ausgeführte Prüfungen. Lokal implementiert, automatisiert geprüft, am Gerät geprüft und für echten Betrieb geprüft sind verschiedene Nachweise.

## 7. Grenzen dieses Auftrags und offene Live-Prüfung

**Für die Umsetzung durch Codex: kein Push, kein Merge-Commit, kein Rebase, kein Pull Request und kein Firebase-Deployment.** Die einmalige Bereitstellung dieser Planungsdokumente auf GitHub ist durch den Nutzer ausdrücklich beauftragt. Codex darf den vorbereiteten Zielbranch mit fetch und Tracking-Checkout holen sowie einen vorhandenen lokalen Zielbranch ausschließlich per Fast-forward aktualisieren. Dafür vorab Arbeitsbaum, Branch und lokale/entfernte Commits prüfen. Keine automatische Übernahme von main oder anderen Entwicklungsbranches. Lokale Arbeit, insbesondere divergierende Commits, niemals zurücksetzen oder überschreiben.

Keine Tarifänderung, realen Testkonten, echten Uploads oder produktiven Datenmigrationen. Lokale Implementierung einschließlich erforderlicher additiver Migrationen, gezielter Abhängigkeiten und Emulatorprüfungen ist beauftragt. main bleibt unberührt.

Die Firebase-Konsole wurde in diesem Review nicht geprüft. Das Setupdokument nennt Spark und europe-west3; das ist kein Nachweis des aktuellen Konsolenstands. Für den späteren bereitgestellten Functions-/Storage-Betrieb ist Blaze erforderlich. Dafür Regionen, Tarif, tatsächlich bereitgestellte Regeln, Auth-Konfiguration, App Check, Release-ID/Signierung und Gerätebetrieb gesondert nachweisen. Dies blockiert die lokale Entwicklung nicht. [Functions-Voraussetzungen](https://firebase.google.com/docs/functions/get-started) · [Storage-Voraussetzungen](https://firebase.google.com/docs/storage/faqs-storage-changes-announced-sept-2024)

Wenn eine echte Fachlücke die Umsetzung beeinflusst, zuerst in den lokalen Grundlagen nachsehen. Technische Entscheidungen und verständliche Standardwerte autonom ableiten. Nur ungelöste Widersprüche, drohender Datenverlust, unklare Eigentumsfolgen oder eine zwingend fehlende Voraussetzung gezielt an den Nutzer geben. Den betroffenen Teil bis zur Klärung nicht auf Vermutungen implementieren; unabhängige autorisierte Arbeit fortsetzen. Bereits entschiedene Optionen nicht erneut zur Auswahl stellen.

## Quellen der konkreten Codebefunde

- [Firebase-Setup und dessen Grenzen](https://github.com/ListeFungus/Momentum/blob/45cfc49c686f0b2f3b5b25f9cd367e31faf79165/docs/firebase_setup.md)
- [App-Start und Datenbanklebensdauer](https://github.com/ListeFungus/Momentum/blob/45cfc49c686f0b2f3b5b25f9cd367e31faf79165/lib/main.dart)
- [Drift-Schema](https://github.com/ListeFungus/Momentum/blob/45cfc49c686f0b2f3b5b25f9cd367e31faf79165/lib/core/database/app_database.dart)
- [Backup-Service](https://github.com/ListeFungus/Momentum/blob/45cfc49c686f0b2f3b5b25f9cd367e31faf79165/lib/core/backup/backup_service.dart)
- [Firestore-Regeln](https://github.com/ListeFungus/Momentum/blob/45cfc49c686f0b2f3b5b25f9cd367e31faf79165/firestore.rules) und [Functions-Grundgerüst](https://github.com/ListeFungus/Momentum/blob/45cfc49c686f0b2f3b5b25f9cd367e31faf79165/functions/index.js)
- [Phase 19](https://github.com/ListeFungus/Momentum/tree/45cfc49c686f0b2f3b5b25f9cd367e31faf79165/docs/10_tasks_habits/phase_19_sync_preparation) und [CI-Workflow](https://github.com/ListeFungus/Momentum/blob/45cfc49c686f0b2f3b5b25f9cd367e31faf79165/.github/workflows/flutter.yml)

