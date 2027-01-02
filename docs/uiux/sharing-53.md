# #53 · Teilen von Aufgaben und Projekten sowie Verwaltung gemeinsamer Inhalte und Connections überarbeiten

[Auftrag und Abnahmefragen](https://github.com/ListeFungus/Momentum/issues/53) · [Bestehende Regeln](../10_tasks_habits/firebase_sharing/Momentum-Gemeinsam-UI-Handoff.md#4-teilen-und-rechte-verständlich-machen) · [Kategorie und private Ausnahmen](../10_tasks_habits/phase_18_projects/categories_2026_12_30.md)

Ziel ist, vor dem Einladen die Person, Rechte und Reichweite zu prüfen und die Freigabe später aus beiden Perspektiven wiederzufinden. Die folgenden Bedienentscheidungen sind aus #53 abgeleitet. Der Berechtigungsfehler [#51](https://github.com/ListeFungus/Momentum/issues/51) hat eine eigene Prüfung.

## Vergleich für das Smartphone

Be Ambitious · Drei Wege ab „Gemeinsame Inhalte“, mit einer Person, die sowohl etwas erhält als auch selbst teilt, einer weiteren Connection und einem Gast. Gezählt sind Navigationsschritte im Konzept ohne Scrollwege, keine Messzeiten aus einer Nutzerstudie.

| Einstieg | Beide Richtungen erkennen | Connections finden | Alles mit Lea verwalten |
| --- | --- | --- | --- |
| A · Eine Liste pro Inhaltstyp | Jeden Typ öffnen und die Richtung pro Zeile prüfen | Separates Seitenmenü | Je Typ suchen und verwalten |
| B · Personen zuerst | Pro Person öffnen, kein gemeinsamer Überblick | Sofort in der Liste | Einmal auf Lea tippen |
| C · Freigaben und Personen | Beide Abschnitte sofort sichtbar | Einmal auf „Personen“ tippen | „Personen“ und dann Lea, aus „Connections“ direkt Lea |

**Gewählt ist C.** Beim Öffnen lassen sich empfangene und eigene Freigaben vergleichen. Die Personenansicht trennt bestätigte Kontakte und weitere Beteiligte. Zu jeder Person gehören beide Richtungen und ein eigener Abschnitt für offene Einladungen. Aus der Teilen-Ansicht führt eine bestehende Freigabe ebenfalls dorthin. Einladungen und Übernahmen bleiben getrennt erreichbar.

## UX Audit vor und nach der Umsetzung

Flutter hat die deutschen Material-Ansichten mit Roboto und synthetischen Konten gerendert. Die Bilder zeigen 390 × 844 oder 320 × 690 logische Pixel, bei 320 mit 130 % Schrift. Beide Themen sind vertreten. Gute Ausgangspunkte waren die exakte Suche nach @Name, der ausgeschaltete Verlauf und die Erklärung der privaten Ausnahmen. Diese bleiben erhalten.

| Schwere und Schwerpunkt | Vorher | Änderung mit Impeccable und Nachprüfung |
| --- | --- | --- |
| S3 · Vertrauen | [Eigene Freigabe](sharing-53/vorher-freigaben-390.png) nennt nur „Ausgehend“. | [Beide Richtungen](sharing-53/freigaben-390.png) zeigen das Gegenüber und Rechte pro Freigabe. |
| S3 · Interaktion | [Teilen](sharing-53/vorher-teilen-390.png) zeigt zwei gleichartige Rechteaktionen ohne sichtbare Auswahl. | [Vorschau](sharing-53/rechte-390.png) zeigt die ausgewählte Vorlage mit ihren Rechten vor dem Senden. Verlauf und Bündelquellen bleiben separat. |
| S3 · Navigation | [Connections](sharing-53/vorher-kontakte-320.png) bieten nur Entfernen und Blockieren. | [Kontakt](sharing-53/kontakte-320.png) öffnet [gemeinsame Inhalte](sharing-53/person-320.png). Entfernen und Blockieren bleiben im Menü. [Personen](sharing-53/personen-390.png) zeigt auch Gäste. |
| S2 · Bedienbarkeit | [Personensuche](sharing-53/vorher-teilen-390.png) verlangt selbst für Connections den vollständigen Namen. | [Auswahl](sharing-53/teilen-390.png) filtert bekannte Kontakte lokal. Andere Personen findet die Lupe nur per exaktem @Namen. [Nach dem Versand](sharing-53/gesendet-390.png) sind Name und ausstehende Annahme sichtbar. |
| S2 · Informationsdichte | [Einladungen](sharing-53/vorher-einladungen-390.png) mischen aktive Inhalte und offene Entscheidungen. | [Offene Einladungen](sharing-53/einladungen-390.png) zeigen Rechte vor der Annahme. [Danach](sharing-53/angenommen-390.png) ist der empfangene Inhalt unter „Mit mir geteilt“ erreichbar. |

Die fünf Befunde umfassen drei S3 und zwei S2. Visuelle Hierarchie, deutsche Beschriftungen, schmale Ansichten und der Rückweg wurden bei beiden Rollen geprüft. [Leerzustand](sharing-53/leer-390.png), [Ladefehler](sharing-53/fehler-390.png) und [fehlender Abgleich](sharing-53/abgleich-320.png) bieten jeweils einen nächsten Schritt. Die App sperrt paralleles Senden während der Anfrage. Fehlende Freigabedaten erfordern einen neuen Abruf. Bei ausgefallener Kontaktliste bleibt die Suche per @Name möglich.

## Technische Grenzen und Nachweis

- Die Verbindung allein gibt nichts frei. Für eingehende Freigaben sind Öffnen und Verlassen vorgesehen. Nur das Eigentümerkonto kann Rechte oder Verlauf ändern und den Zugang entziehen. Änderungen verwenden die Version der angezeigten Freigabe.
- Projekt, Kategorie, direkte Freigabe und Bündelquellen können verschiedene Wege zum selben Inhalt sein. Die Vorschau benennt die Wege einzeln. Eine zusätzliche direkte Einladung ändert keine anderen Rechte. Eine bereits offene direkte Einladung kann ein zweites Gerät aus dieser Auswahl nicht überschreiben. Um die angebotenen Rechte vor Annahme zu ändern, die Einladung zurückziehen und erneut einladen.
- Bei einer ausgehenden Einladung ohne Connection speichert Spark den Empfängernamen erst bei Annahme. Eine exakte Suche kann ihn in dieser Kontositzung zuordnen. Ohne zugänglichen Namen erscheint „Name nicht verfügbar“. Die Suche nach dem vollständigen @Namen am Inhalt ordnet die Person anhand der Konto-ID wieder zu. Es gibt keine öffentliche Profilliste.
- Die [Tests für Freigaben](../../test/features/account/presentation/sharing_flow_test.dart) und [Tests für geteilte Inhalte](../../test/features/account/presentation/shared_content_test.dart) prüfen beide Rollen mit Testdaten. Die Android-Prüfung der Touchflächen bestand für Auswahl und Vorschau. Die Korrektur eines verspäteten Messwerts in der Detailansicht behält den tatsächlichen Durchführungstag. Bei der bestehenden Projektanlage meldete Drift mehrere geöffnete Testdatenbanken.
- Im lokalen Firestore-Emulator bestanden der [Test mit zwei Konten](../../scripts/spark_drift_test.dart) und der [Kategorietest](../../scripts/category_sharing_test.dart). Eingehende Freigaben zeigen den Absender ohne die Liste der internen Quell-IDs. Offene und angenommene Einladungen blieben bei einem zweiten Einladungsversuch unverändert.
- Nachher-Bilder entstehen nur mit der expliziten Option unten. Die Vorher-Bilder stammen aus dem alten Ablauf. Ausstehend sind echte Geräte mit zwei Konten, Netzwechsel, TalkBack, Tastaturfokus, Laufzeiten und eine vollständige Kontrastprüfung. Keine Änderung an Firestore-Regeln oder Datenbankschema.

```powershell
flutter test --no-pub --dart-define=SHARING_CAPTURE=docs/uiux/sharing-53 test/features/account/presentation/sharing_flow_test.dart
```
