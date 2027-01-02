# Workout-Tracking für Android · 0.3.0

Die App läuft eigenständig neben Momentum. [Überblick und Entscheidungen](../../docs/workout_tracking/README.md) · [Produkt](PRODUCT.md) · [Design](DESIGN.md) · [Praxistest](../../docs/workout_tracking/ux_pruefung_0_1.md).

## Kompass

**Bewegung**, **Muskeln** und **Trainingsart** haben jeweils einen eigenen Pfad. Die drei Zeilen zeigen die Auswahl als Pfad. Tippe links auf den Namen einer Zeile, um die anderen beiden Vorgaben beizubehalten und die Gruppen dort zu vergleichen. So kannst du bei **Muskeln → Oberkörper → Schultern** beginnen und unter **Trainingsart → Kraft** die Kraftziele vergleichen. In umgekehrter Reihenfolge erhältst du dieselbe Schnittmenge. Die Merkmale müssen gemeinsam auf eine Ausführung zutreffen. Ein passender Satz zählt pro Ergebnis einmal.

Tippe auf **Kraft** in **Kraft › Hypertrophie**, um nur die Verfeinerung zu entfernen. Das Kreuz löscht nur die zugehörige Zeile. Die Überschrift am Ring nennt die aktuelle Vergleichsebene. **Liste** öffnet die vollständigen Bezeichnungen und Werte. Die Mitte öffnet in der Übersicht den hervorgehobenen Bereich und führt in tieferen Ebenen einen Schritt zurück. Die Lupe findet auch Soleus und BWS. **Alle Filter** bietet weitere Vergleiche wie Gelenkzahl, Arbeitsform und Seite. Dort setzen die Schnelleinstiege **Schultern**, **Krafttag** und **Zugtag** die Auswahl neu und verwenden den eigenen Verlauf. Die 20 Kursgruppen sind über **Kraftkurs** erreichbar.

Unter **Kraft** und **Ausdauer** zählen nur ausdrücklich erfasste Merkmale für die Untergruppen. Ein Eintrag ohne genaueres Ziel zählt weiterhin zur übergeordneten Trainingsart. Einträge ohne Zuordnung kannst du separat ansehen. Über **Übungen im Verlauf** erreichst du die bisherigen Ausführungen. Die Zahl im Hauptbutton zählt unterschiedliche Übungen im gesamten passenden Verlauf. Das Hantelsymbol daneben öffnet die gefilterte Bibliothek und nennt die aktuelle Zahl der Vorlagen.

Auch Bereiche ohne erfasste Übungen bleiben sichtbar. Ein Strich zeigt fehlende Vergleichswerte. Die Erklärung meldet fehlende Zuordnung, fehlende Satzangaben oder Einträge außerhalb des Zeitraums getrennt. Bei keinem gemeinsamen Treffer bleiben die Filter unverändert. In der Körperübersicht gilt der Wert für die direkt im Feld genannte Gruppe. Beim Anlegen, Bearbeiten und Filtern einer Übung öffnet „Merkmal hinzufügen“ den vollständigen Katalog. Detailangaben sind freiwillig. Änderungen an einer Vorlage wirken nur auf neue Einträge. Im Training kann das Profil separat angepasst werden.

Die äußeren Striche reichen bei länger zurückliegenden Einträgen oder weniger Sätzen weiter nach außen. Der Vergleich gilt für den aktuellen Ring. Die Kontur ist ein Hinweis. Limettenfarbene Fläche und Haken kennzeichnen eine Auswahl, auch bei fehlendem Wert. Unter **Lange zurück** oder **Wenige Sätze** führt ein Tipp direkt zur passenden Übungsauswahl. **Alle** öffnet die weiteren Varianten. Bei Ziehen und Drücken lässt sich über **Arme** die Reihenfolge der Filter wechseln.

**Zuletzt** zeigt beim Öffnen, wie lange das letzte passende Training zurückliegt. Tippe auf **Ziehen**, dann auf **Vertikal** und schließlich auf **Einarmig**. Der Ring vergleicht jeweils die Optionen der aktuellen Ebene. Über die Mitte kommst du zurück. Über das Hantelsymbol kannst du direkt eine Übung auswählen. Bei null Treffern kannst du dort eine Übung mit der aktuellen Zuordnung erstellen.

**Sätze** zählt die Sätze aus abgeschlossenen Trainings der letzten 30 Kalendertage einschließlich heute. Den Zeitraum kannst du für beide Ansichten getrennt ändern. Eine Übung ohne Satzangabe erscheint unter „Zuletzt“. Ein Strich bei der Satzsumme kennzeichnet Einträge ohne bekannte Satzanzahl. Ältere Trainings ohne Ausführungsangabe zählen weiterhin zur erfassten Bewegung.

## Nach Bewegung suchen

Das Bildsymbol öffnet die **Bildauswahl**. In der Liste kannst du die Richtung mit **Unilateral** oder **Bilateral** kombinieren. Die Angabe „links“ oder „rechts“ bei einem Eintrag ist davon unabhängig.

Unter **Übungen** oder im Training über **Übung hinzufügen** zuerst die Bewegung antippen. Unter **Drücken** erscheinen alle Druckübungen. **Horizontal** zeigt zum Beispiel Bankdrücken und Liegestütz, **Vertikal** zeigt Schulterdrücken. Die Richtung bezieht sich auf den Rumpf. **Alle** kehrt zur Obergruppe zurück. Das Kreuz an der Bewegung entfernt den Filter. Du kannst direkt „vertikal ziehen“ eingeben oder den Filter mit einem Muskel und einer Trainingsart kombinieren.

**Eigene Übung erstellen** übernimmt die Auswahl. Eine genauere Richtung ist freiwillig. Tippe die gewählte Richtung erneut an, um nur die Obergruppe zu behalten. Über **Weitere Bewegung** kannst du mehrere Muster zuordnen. Unter **Weitere Auswertungen** in **Am längsten her** öffnet ein Tipp auf die Bewegung ihre Unterteilung. **Offen** zeigt nur grob erfasste Einträge.

## Erste Einheit

1. Im Kompass eine Übung wählen oder ein Training starten. Die Bibliothek enthält 28 Beispiele. Du kannst auch eine eigene Übung allein mit dem Namen anlegen.
2. Mit **+** bei „Sätze“ kannst du einzelne Sätze sofort ohne Messwerte erfassen. Für Details wähle je nach Übung Gewicht und Wiederholungen, Wiederholungen, Zeit, Strecke und Zeit oder „Nur durchgeführt“. Bestätige jeden Eintrag. „Wie zuletzt“ übernimmt den vorherigen Satz. Bestätigte Änderungen bleiben auch nach einem Neustart im Entwurf.
3. Schließe das Training ab. Der Kompass aktualisiert sich. Unter **Weitere Auswertungen** findest du die nach dem letzten Training sortierte Liste. Tippe auf einen Treffer, um die zugehörigen Trainingstage und Einheiten zu sehen. Im Verlauf kannst du auch Datum, Notiz und Einträge korrigieren.
4. In dieser Liste zum Beispiel unter „Muskeln“ nach „Dehnen“ und „Links“ filtern. Wadenheben zählt dann nicht für die Wadendehnung. „Beide“ gilt für jede Körperseite, „Offen“ nur ohne Seitenfilter. Mehrere Sätze an einem Tag ergeben einen markierten Tag.

Die Zuordnungen für Bewegungen, Muskelbereiche und Trainingsarten sind unabhängig und freiwillig. Die App wertet nur tatsächlich zugeordnete, abgeschlossene Einträge aus. Fehlende Angaben bleiben unbekannt. Die Anzeige beschreibt keine Trainingspflicht oder Belastungsstärke.

## Daten sichern und übernehmen

Sicherungen aus 0.1.x und 0.2.x bleiben lesbar. Neue Sicherungen verwenden Format 3 und benötigen mindestens Version 0.3.0. Vor dem Update eine Sicherung aufbewahren. Die App als Update installieren und die bestehende Installation behalten.

- Oben das Ordnersymbol für **Datensicherung** wählen, dann **Sicherung speichern**. Die JSON-Datei enthält persönliche Notizen und ist unverschlüsselt. Eine Kopie privat außerhalb des Geräts aufbewahren. Regelmäßig und vor Deinstallation, Testwechsel oder Gerätewechsel wiederholen.
- Auf dem Zielgerät **Sicherung auswählen**. Vergleiche die angezeigten Bestände und bestätige erst dann **Ersetzen**. Der Import ersetzt den gesamten aktuellen Stand. Eine Zusammenführung mehrerer Tagebücher ist noch offen. Bei Bedarf zuerst auch den Zielbestand exportieren.
- **Vorigen Stand wiederherstellen** greift auf genau einen lokalen Stand vor dem letzten Ersetzen zu. Spätere Änderungen vorher exportieren. Dieser lokale Rückweg geht beim Löschen der App-Daten verloren.
- Keine Anmeldung oder Firebase-Übertragung. Eine spätere Einbettung in Momentum benötigt einen eigenen Import oder eine vereinbarte Synchronisierung. Ein gemeinsames Git-Repository überträgt keine Nutzerdaten.

## Entwicklung

Im Tracking-Worktree zuerst `git status -sb` und `git worktree list` prüfen. In PowerShell ab Repository-Wurzel mit Flutter 3.29.3 und JDK 17 arbeiten.

~~~powershell
Push-Location packages/workout_tracking
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
Pop-Location
Set-Location apps/tracking_app
flutter pub get
flutter analyze --no-pub
flutter test --no-pub
flutter devices
flutter run -d emulator-5554
~~~

Geräte-ID ggf. anpassen. VS Code kann auch die Startkonfiguration „Workout-Tracking“ im Tracking-Worktree verwenden. Die Test-App „Workout · Test“ hat die ID `de.upgear.tracking_app.debug` und eigene Daten. Für alltägliche Einträge die reguläre App „Workout-Tracking“ mit `de.upgear.tracking_app` verwenden.

## Reguläre APK bauen und aktualisieren

Unter dem Windows-Benutzerprofil ist das Verzeichnis `.android/momentum-tracking` mit `tracking.p12` (Alias `tracking`) und `password.txt` erforderlich. **Dieses Verzeichnis separat verschlüsselt sichern.** Es gehört weder in Git noch in eine APK oder in die Trainingssicherung. Der Build bricht ohne die Dateien ab. Auf weiteren Rechnern für reine Entwicklung den Debug-Build nutzen.

Für jedes Update dieselbe ID und denselben Schlüssel verwenden und die Buildnummer in `pubspec.yaml` erhöhen. Im Ordner `apps/tracking_app` ausführen.

~~~powershell
flutter build apk --release --no-pub --target-platform android-arm,android-arm64,android-x64
adb -s emulator-5554 install -r build/app/outputs/flutter-apk/app-release.apk
~~~

Auf dem Handy die APK als Update öffnen. Bei einem Signaturkonflikt zuerst die installierte Version identifizieren und vorhandene Daten sichern. Keine automatische Deinstallation. Ein früher Platzhalter kann noch einen Testschlüssel benutzen.

## Modulgrenze

- [main.dart](lib/main.dart) stellt Sprache, Theme und Start der lokalen Datenhaltung bereit.
- [local_store.dart](lib/local_store.dart) speichert in SQLite und öffnet die Android-Dateiauswahl.
- [Workout-Package](../../packages/workout_tracking/lib/workout_tracking.dart) enthält Fachlogik und wiederverwendbare Oberfläche. Ein anderer Host kann `WorkoutTrackingView(diary: Diary(store))` in seinen eigenen Widget-Baum einbinden und `WorkoutStore` bereitstellen.
- [Speicherformat und Grenzen](../../docs/workout_tracking/README.md#daten-anmeldung-und-integration) vor Änderungen lesen.
