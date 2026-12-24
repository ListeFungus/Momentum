# Momentum mit Firebase Spark auf zwei Android-Handys nutzen

## Ziel und Grenzen

Setze die Funktion in der bestehenden Momentum-App um. Beide Personen installieren dieselbe signierte Momentum Preview, erstellen je ein echtes Konto und nutzen gemeinsame Inhalte über das Internet, auch bei ausgeschaltetem Entwicklungs-PC. Der lokale Betrieb ohne Konto bleibt erhalten.

**Verbindlich nur Firebase Spark** im bestehenden Projekt `momentum-dev-79fbc`. Keine Abrechnung verknüpfen, kein Blaze, kein neues Projekt, keine kostenpflichtigen Dienste. Der laufende Betrieb muss ohne Cloud Functions, Cloud Storage, eigene Server, Emulatoren und Entwicklerzugänge auskommen. Emulatoren bleiben für Tests. Frühere technische Vorgaben, die dem widersprechen, sind ersetzt.

## Vorgehen

1. Arbeite lokal auf `codex/firebase-spark` im Repo `ListeFungus/Momentum`. Der Ausgangsstand enthält die Preview und das bisherige Sharing. Prüfe Arbeitsbaum, Branch und tatsächlichen Remote. Respektiere AGENTS.md und CONTEXT.md. Nutze den Master-Skill, wenn verfügbar, im sparsamen Modus. Lies START_HERE.md und nur einschlägige Stellen der dort verlinkten Unterlagen. Keine neue Konzept- oder Designrunde.
2. Prüfe zuerst die vorhandenen Aufrufe von FirebaseClients.call, die Synchronisierung, die Freigabewege und die Rules. Ersetze den für die App benötigten Funktionszugriff durch Firebase Authentication und direkte Firestore-Zugriffe mit serverseitig geprüften Security Rules. Behalte vorhandene Schnittstellen, Drift, Änderungsjournal, stabile IDs, Fachlogik und UI soweit sinnvoll bei. Keine zweite Aufgabenverwaltung oder pauschale Umstrukturierung.
3. Bringe zuerst einen vollständigen Ablauf vom Konto bis zum gemeinsamen Haken zum Laufen. Arbeite danach die vereinbarten Typen, Rechte und übrigen Fälle weiter ab. Spare Kontingent mit gezielter Suche und bestehenden Tests. Wiederhole große Testläufe nur bei relevanten Änderungen oder einem konkreten Fehler. Vorhandene Funktionen nicht still streichen, durch Attrappen ersetzen oder auf Blaze verschieben. Kläre vor einer abweichenden Umsetzung nur echte offene Produktentscheidungen oder konkrete Konflikte mit Spark. Nenne die Folge und eine Empfehlung. Unabhängige Arbeiten fortsetzen.

## Erfolg auf zwei Handys

- A und B registrieren sich mit E-Mail und Passwort, bestätigen ihre Adresse, melden sich erneut an und finden sich per exaktem @Namen. Profil, Profilbild und Passwort-Reset funktionieren. A teilt ohne Kontaktpflicht eine einzelne Aufgabe aus einem privaten Projekt. Dessen Name und andere Aufgaben bleiben privat. A lädt B separat ins Projekt „Haushalt“ ein. Vor Annahme sieht B nur die erlaubte Vorschau.
- Nach Annahme sehen beide die vorhandenen und neuen Projektinhalte und können standardmäßig selbst welche anlegen. B hakt „Einkaufen“ ab. A sieht ohne manuellen Import genau einen Abschluss mit B als Urheber. In Gegenrichtung funktioniert es ebenso. Beim gemeinsamen täglichen Habit ist nur das heutige Vorkommen erledigt. Gemeinsame Inhalte stehen im normalen Tagesfeed mit Avatar und lassen sich nach Privat/Gemeinsam, Person und Projekt filtern. Projekt, Habit-Ansicht und Kalender zeigen denselben Stand.
- Prüfe zusätzlich dasselbe Konto auf zwei Installationen. Erfasse offline, schließe die App und öffne sie erneut. Beim Verbinden muss die Änderung genau einmal wirksam werden. Prüfe doppelte und parallele Eingaben, Kontowechsel, Entzug vor Upload und Wiedereintritt. Ein unabhängiges drittes Konto darf weder fremde Inhalte lesen noch verändern. Teste diese Grenzen direkt gegen Firestore.

## Lieferung

Prüfe die geänderten Wege mit Flutter-Analyse, passenden Regressionstests und Positiv- und Negativtests der neuen Firestore-Regeln. Erzeuge eine als Update geeignete, signierte Release-APK für die Preview. Belege den echten Onlineablauf mit zwei getrennten Installationen und abgeschalteten Emulatoren, soweit verfügbar. Dokumentiere den Nachweis, die verwendete Version, den APK-Pfad oder den präzisen Hinderungsgrund und jeden offenen Punkt knapp in IMPLEMENTATION_STATUS.md. Ein erfolgreicher Build oder Emulatorlauf allein reicht nicht für „auf zwei Handys nutzbar“.

Kein Push, Merge, Rebase, PR oder automatisches Veröffentlichen. Bereite die echte Spark-Einrichtung und die geprüften Rules samt benötigten Indizes vollständig vor. Vor Änderungen am echten Firebase-Projekt den konkreten Umfang samt Ziel und Auswirkungen gebündelt zur Freigabe vorlegen. Bei fehlendem Zugriff oder Signiermaterial alle unabhängigen Arbeiten erledigen und den kleinsten noch nötigen Schritt nennen. Keine Geheimnisse im Chat oder Repository.
