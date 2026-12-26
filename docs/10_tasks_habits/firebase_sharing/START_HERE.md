# Momentum · Spark-Übergabe vom 24.12.2026

**Arbeitsauftrag** [CODEX_PROMPT.md](CODEX_PROMPT.md) auf `codex/firebase-spark`. Basis ist [preview/mobile bei 5013fd0](https://github.com/ListeFungus/Momentum/tree/5013fd0eb862310ae70ae32d211c4a4233db4d87) einschließlich [Sharing bei 1bcc152](https://github.com/ListeFungus/Momentum/commit/1bcc152fd616487bbd85e2783a2de0bc3ec9a8d5). Diese Übergabe ändert die technischen Vorgaben. Die Funktionsziele gelten weiter.

## Was bereits da ist

Der vorhandene Teststand ist in [IMPLEMENTATION_STATUS.md](IMPLEMENTATION_STATUS.md) dokumentiert. Die bisherigen Emulatorergebnisse belegen keinen Onlinebetrieb. [docs/firebase_setup.md](../../firebase_setup.md) beschreibt den bisherigen lokalen Test. Keine erneute Vollanalyse. Nutze die Stellen, die für den jeweiligen Arbeitsschritt nötig sind.

| Einstieg | Was zu ändern oder zu erhalten ist |
|---|---|
| `lib/core/firebase/momentum_firebase.dart`, `lib/main.dart`, `lib/hauptseiten/hauptseite.dart` | Derzeit nur Debug mit `demo-momentum` und HTTP-Port 5001. Echten Spark-Modus im Preview-Release einbinden. Konto im Menü erreichbar machen, lokale Nutzung bei Ausfall erhalten, Fehler verständlich anzeigen. |
| `lib/core/firebase/account_sync.dart`, `account_import.dart`, `lib/features/account/presentation/` | Alle verwendeten Aktionen berücksichtigen, auch beim ersten Login mit leerem Konto, bei Übernahme, Kontolöschung, Profilsuche und Transfer. Lokale Daten nur nach Vorschau, Sicherung und Zustimmung übernehmen. Konto, Warteschlange und Cache trennen. |
| `functions/src/`, `firestore.rules`, `firebase.json` | Die bisherigen Functions liefern Fachregeln und Testfälle. Derzeit erlaubt die Regeldatei direkt nur das eigene Änderungssignal. Weder Demo-Sperre entfernen noch pauschale Zugriffe für Angemeldete erlauben. Keine Admin-Zugänge in der App. |
| `android/app/build.gradle.kts`, `tool/preview/build.sh`, `.github/workflows/mobile-preview.yml` | Gradle überspringt Google Services für die Preview. Prüfe passende Firebase-Android-Registrierung und Konfiguration für `com.example.momentum.preview`. Normale App-ID getrennt erhalten. Bestehende Signatur, höherer versionCode und neue vollständige Basis-APK bei nativen Änderungen. Vorhandene Installationen und Daten nicht löschen. Shorebird-Veröffentlichung und Verteilung bleiben getrennte Schritte. |

## Fachlicher Maßstab

[Plan §§ 01–05, 07–10](Momentum-Firebase-Plan.md) und [UI-Handoff §§ 1–9](Momentum-Gemeinsam-UI-Handoff.md) bilden den vereinbarten Umfang P01–P10, K01–K28 und UI01–UI12. Frühere Anweisungen zu Branch, ausschließlichem Emulatorbetrieb, Callable-Backend, Cloud Storage und Blaze sind überholt. Die Reihenfolge darf sich für einen frühen Praxistest ändern.

Einzelne Inhalte **und** Projekte sind teilbar. Das umfasst Aufgaben, Habits, Ja/Nein, Werte, reine Trackings und berechnete Bündel. Beide Personen bearbeiten dasselbe Vorkommen. Eine Erledigung gilt gemeinsam, der nächste Termin bleibt eigenständig. Gemeinsame, heute relevante Habits stehen bereits im normalen Tagesfeed. Kontakte, Projekte und persönliche Filter erzeugen keine Kopien und keine doppelte Zählung.

Historie ist pro Empfänger optional und standardmäßig aus. Offene Altvorkommen bleiben zugänglich, vor Freigabe abgeschlossene Einträge desselben Tages können bereits privat sein. Alte Notizen, Versionsnamen, Korrekturen, private Projektbezüge und abgeleitete Statistiken dürfen nicht durch Transport, Cache oder Auswertung durchsickern. Mehrere Zugriffswege dürfen Aktion und Historie nicht unzulässig kombinieren. Mindestens ein gültiger Weg muss beides gemeinsam erlauben.

Eigentümer, Ersteller, erfassende und korrigierende Person bleiben getrennt. Beiträge in einem Projekt gehören dem Projekteigentümer und bleiben nach Austritt erhalten. Kopieren und Übertragen funktionieren jeweils mit oder ohne Verlauf. Übernommener Verlauf und Leserechte einzelner Mitglieder sind zwei getrennte Entscheidungen. Kopien erben keine Rechte. Bei Übertragung bleiben alte Einzelzugänge bis zum bestätigten Wechsel bestehen. Anschließend gelten die ausdrücklich bestätigten Zugänge des Zielprojekts. Ein neuer Eigentümer bestätigt die Übernahme. Ausgeschlossene private Historie bleibt privat. Keine halbfertige Übernahme und kein zweites aktives Original.

Bündel berechnen Werte aus unabhängigen Quellen und besitzen keine eigenen Erfassungen. Quellenrechte müssen jedes tatsächlich benötigte Vorkommen umfassen. Abhängige private Bündel dürfen keine Quelle unbemerkt verlieren. Anzeigegruppen sind ein eigenes Ordnungsmerkmal. Sie werden nicht zu Projekten oder Bündeln umgedeutet.

Die Demo enthält Vereinfachungen, die den Auftrag nicht einschränken. Eine direkte Inhaltseinladung ist ohne vorherige Connection möglich. Offline vorbereitete Verwaltungsaktionen können als ausstehend gespeichert werden. Rechte, Übernahmen und Entzug gelten verbindlich erst nach Serverbestätigung. Äußere Demo-Steuerungen und der feste Beispieltagesstand kommen nicht in die Flutter-App. Der erste Stand unterstützt Zusammenarbeit zu zweit mit mehreren möglichen Kontakten. Gruppen, Wettbewerbe und Coaching bleiben spätere Erweiterungen.

## Spark konkret prüfen

- Reale Nutzeridentität, Empfänger, Annahme, vergebene Rechte, Historiengrenze, erlaubte Felder und aktuelle Freigabeversion in Rules durchsetzen. Getrennte Dokumente für private und freigegebene Felder verwenden. Keine nur im UI gefilterten privaten Daten, keine öffentliche Profilliste. Schreibversuche bei „Nur ansehen“ und eigenmächtige Rechteänderungen müssen scheitern.
- Eine kanonische Antwort je Vorkommen für beide Konten. Änderungen gezielt synchronisieren, keine Komplettübertragung pro Haken oder dauerhafte Einzelabfrage pro Karte. Den Minutentimer in `account_sync.dart` auf unnötige Zugriffe prüfen. Verbrauch für Erstabgleich, Leerlauf und einen Haken messen. Dauerhafte Offline-Aufträge nach Wiederverbindung gegen aktuelle Rechte prüfen. Bei Kontingentfehlern lokale Arbeit erhalten, keine endlosen Wiederholungen.
- Für Profilbilder z. B. ein separates, größenbegrenztes Firestore-Dokument mit kleinem neu kodiertem Bild, restriktiver Sichtbarkeit und Initialen als Ersatz. Leserechte, Größe, sicheres Dekodieren, Ersetzen und Löschen prüfen.
- Vor der Live-Einrichtung Projekt, Spark-Status, E-Mail-Anmeldung, vorhandene Firestore-Datenbank sowie aktuelle Regeln und Indizes prüfen. Bestehende Daten und andere Nutzer des Projekts schützen. Nur gezielt geprüfte Änderungen vorschlagen. Keine globale Standardbereitstellung mit den alten Functions oder Storage-Regeln. Nach Freigabe die nötige Einrichtung durchführen und den echten Test fortsetzen. Emulator-, Spark- und Abnahmedaten getrennt halten.

[Firebase Spark](https://firebase.google.com/docs/projects/billing/firebase-pricing-plans) · [Firestore-Regeln und Dokumentgrenzen](https://firebase.google.com/docs/firestore/security/rules-fields) · [Grenzen für Regelprüfungen](https://firebase.google.com/docs/firestore/security/rules-conditions) · [Vorherige Übergabe](https://github.com/ListeFungus/Momentum/blob/5013fd0eb862310ae70ae32d211c4a4233db4d87/docs/10_tasks_habits/firebase_sharing/START_HERE.md)
