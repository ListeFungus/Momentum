# Upgear Momentum intern über Google Play testen

Die Play-Version verwendet **`de.upgear.momentum`** und das bisherige Häkchen-Icon. Auf dem Handy heißt sie **Momentum**. Im Store ist **Upgear Momentum** als Name vorgesehen. Den [Anzeigenamen](https://support.google.com/googleplay/android-developer/answer/9859152?hl=de) kannst du später ändern. Die [Android-Kennung](https://developer.android.com/build/configure-app-module) muss für Updates gleich bleiben.

## Erster interner Test

1. Das private Entwicklerkonto ist bestätigt. Öffne in der [Play Console](https://play.google.com/console/) **Alle Apps → App erstellen**, sofern Upgear Momentum noch nicht angelegt ist. Wähle **Upgear Momentum**, Deutsch, App und Kostenlos. Eine [bereits kostenlos angebotene App](https://support.google.com/googleplay/android-developer/answer/6334373?hl=de) lässt sich später nicht direkt auf kostenpflichtig umstellen. Verwende die Upgear-Adresse als Kontakt und bestätige die drei [Erklärungen](https://support.google.com/googleplay/android-developer/answer/9859152?hl=de) selbst, soweit sie zutreffen.
2. Hinterlege die unten genannten Links, sobald die Felder unter **App-Inhalte** erscheinen. Für den ausschließlich [internen Test](https://support.google.com/googleplay/android-developer/answer/9845334?hl=de) ist der vollständige Store-Eintrag noch nicht nötig.
3. Gehe zu **Testen und veröffentlichen → Testen → Interner Test → Tester**. Erstelle eine Liste mit den Google-Konten der Personen, die du zulassen möchtest. Nimm das Konto aus dem Play Store deines Handys auf. Wähle die Liste aus, trage die Upgear-Adresse für Feedback ein und speichere.
4. Öffne im internen Test **Releases** und dort den vorhandenen Entwurf oder **Neuen Release erstellen**. Richte [Play App Signing](https://developer.android.com/studio/publish/app-signing) mit einem von Google erzeugten App-Signaturschlüssel ein. Entferne den fehlgeschlagenen Upload von Version 10 über das × neben dem Dateinamen. Lade für den [ersten Release](https://support.google.com/googleplay/android-developer/answer/9859348?hl=de) das signierte **`releases/play/1.0.0-11/Momentum-11.aab`** hoch. Das Gradle-Zwischenergebnis `app-release.aab` ist unsigniert.
5. Übernimm die `Versionshinweise.txt` aus demselben Ordner. Dort liegen auch Textvorschläge in `Play-Console.txt` und das [Store-Icon](https://developer.android.com/distribute/google-play/resources/icon-design-specifications) als `Momentum-512.png`. Prüfe vor dem Rollout die Kennung `de.upgear.momentum`, den Track **Interner Test** und die Testerliste.
6. Starte ausschließlich den internen Test. Sobald der Teilnahmelink verfügbar ist, öffne ihn auf dem Handy mit dem freigeschalteten Google-Konto, tritt dem Test bei und installiere über Google Play. Beachte vorher den Abschnitt zum Datenwechsel. Die Anmeldung **in Momentum** erfolgt mit deinem bisherigen Momentum-Konto. Das kann eine andere E-Mail-Adresse sein.

Die Play-Version setzt für den [automatischen Schutz](https://support.google.com/googleplay/android-developer/answer/10183279?hl=de) Android 7.0 (API 24) oder neuer voraus. Das Release-Skript prüft die Mindestversion vor der Signatur im erzeugten Android-Manifest. Die lokalen Builds bleiben bei Android 6.0 (API 23).

## Datenschutz und Löschanfragen

- **Datenschutzerklärung** – [https://momentum-dev-79fbc.web.app/datenschutz](https://momentum-dev-79fbc.web.app/datenschutz)
- **Datensicherheit → Kontolöschung** – [https://momentum-dev-79fbc.web.app/datenschutz#konto-loeschen](https://momentum-dev-79fbc.web.app/datenschutz#konto-loeschen). Google erlaubt einen [direkten Sprung zum Löschabschnitt](https://support.google.com/googleplay/android-developer/answer/13327111?hl=de). Das Formular zur Datensicherheit kann bei rein internem Test entfallen.

Der Weblink öffnet eine Anleitung und bereitet auf Wunsch eine E-Mail vor. Prüfe das Upgear-Postfach regelmäßig. Bestätige bei einer Anfrage die Berechtigung über das registrierte Postfach, bevor du Daten löschst. Keine Passwörter oder Anmeldecodes anfordern. Bei ungeklärtem Zugang zunächst eine sichere Identitätsprüfung abstimmen. Entferne bei einer berechtigten Löschung auch die zugehörigen Kontodaten und Freigaben gemäß Erklärung. Allein den Firebase-Auth-Eintrag zu löschen reicht dazu nicht. Prüfe das Ergebnis und bestätige es der anfragenden Person. Angemeldete Nutzer mit bestätigtem Konto können weiterhin in der App selbst löschen.

Die Seite ist frei erreichbar. Das Kontaktprofil für den privaten Test enthält nur den App-Namen und die Upgear-Adresse. Prüfe bei einer Ausweitung des Testerkreises oder kommerzieller Nutzung vorab die Betreiberangaben, Datenschutzpflichten und den Händlerstatus. Die Angaben im Google-Play-Entwicklerprofil werden separat verwaltet.

Die lokale Datei `releases/play/datenschutz/kontakt.json` enthält ausschließlich das Feld `email`. Mit `node.exe tool/play/privacy/render.mjs --hosting releases/play/datenschutz/kontakt.json` entsteht die auszuliefernde Datei `build/play-privacy/datenschutz.html`. Vor einer erneuten Freigabe den Inhalt und den Zielordner prüfen. Die separate Konfiguration `firebase.privacy.json` veröffentlicht ausschließlich die statische Website auf dem Hosting-Ziel `momentum-dev-79fbc`. Ein App-Upload aktualisiert diese Website nicht.

## Daten beim Wechsel schützen

Die lokal verteilte APK verwendet `com.example.momentum`. Wegen der [neuen Kennung](https://developer.android.com/google/play/app-updates) installiert Android die Play-Version einmalig separat. Es können vorübergehend zwei gleiche Symbole erscheinen. Bei der ersten Nutzung die Play-Version über „Öffnen“ im Store starten. Die alten lokalen App-Daten werden nicht automatisch kopiert.

- **Vor dem Wechsel** auf jedem Gerät in der bisherigen App unter **Konto & Synchronisierung → Jetzt abgleichen** warten, bis „Kontobestand bereit“ erscheint und keine Änderungen mehr ausstehen. Zusätzlich über **Import & Export** eine Sicherung anlegen und außerhalb der App aufbewahren. Bei einem lokalen Profil ohne Synchronisierung die Sicherung besonders sorgfältig prüfen.
- **Nach der Anmeldung** in der Play-Version erst Aufgaben, Gewohnheiten, Ziele, Kategorien, Freigaben und Kalender vergleichen. Benachrichtigungsrechte und Erinnerungen auf dem Gerät überprüfen. Die alte App erst entfernen, wenn alles übernommen wurde. Eine Sicherung nicht ungeprüft über einen synchronisierten Bestand importieren.
- **Für den ersten Funktionstest** eine neue Testaufgabe anlegen, bearbeiten, abhaken und nach einem Neustart kontrollieren. Bei einer Testfreigabe prüfen, ob der zweite Nutzer genau die vorgesehenen Aktionen ausführen kann. Beide Apps verwenden echte Daten im selben Firebase-Projekt. Änderungen an synchronisierten Einträgen erreichen andere Geräte und gegebenenfalls andere Teilnehmer.

## Lokale Einrichtung und Sicherung

In VS Code zeigt **Play · Intern → Einrichtung prüfen** den Stand auf diesem Rechner. Die lokale Prüfung greift weder auf Google Play noch auf das Handy zu. **Nur Bundle bauen** analysiert den gespeicherten Arbeitsordner, testet und signiert. Der Button wird im vertrauenswürdigen Windows-Projektordner aktiv. Bei Bedarf VS Code bei nächster Gelegenheit neu öffnen.

Die Play-Konfiguration steht in [target.json](../tool/play/target.json). Die Android-App ist im bestehenden [Firebase-Projekt](https://firebase.google.com/docs/android/setup) `momentum-dev-79fbc` registriert. Die passende `google-services.json` liegt außerhalb des Projekts unter `%LOCALAPPDATA%\Momentum\Play\`. Die Konfiguration für F5 bleibt separat. Falls Android- oder API-Schlüsselbeschränkungen eingerichtet sind, nach dem ersten Upload den Fingerabdruck des **App-Signaturschlüssels von Google Play** mit der Freigabe für diese Kennung abgleichen. Google signiert die auf Testgeräten installierte App mit diesem Schlüssel.

Im selben Windows-Ordner liegen der lokale Upload-Schlüssel `upload.p12` mit Alias `momentum-upload` und das automatisch erzeugte, an dieses Windows-Benutzerkonto auf diesem Rechner gebundene Passwort in `password.xml`. Keinen zweiten Schlüssel für dieses Paket erzeugen. Gib die privaten Dateien weder an Tester noch an einen Chat weiter. Das AAB reicht für den ersten Upload.

**Einmalig sichern** – schließe einen sicheren externen Datenträger an. Ersetze den Beispielpfad durch einen vorhandenen Ordner auf diesem Datenträger und führe im Projektstamm Folgendes aus.

```powershell
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File tool/play/backup-key.ps1 -DestinationDirectory "E:\Sicherungen"
```

Wähle im lokalen Terminal ein neues, langes Passwort aus deinem Passwortmanager und bewahre es separat auf. Das Skript prüft das Zertifikat der verschlüsselten Kopie `de.upgear.momentum-upload.p12` und überschreibt keine bestehende Sicherung. Auf einem neuen PC lässt sich die Kopie als `upload.p12` mit dem Sicherungspasswort verwenden. Das Passwort dort erneut mit `Read-Host -AsSecureString | Export-Clixml -NoClobber -LiteralPath "$env:LOCALAPPDATA\Momentum\Play\password.xml"` lokal hinterlegen. Bei Schlüsselverlust oder Verdacht auf Missbrauch den [Upload-Schlüssel über Google Play zurücksetzen lassen](https://developer.android.com/studio/publish/app-signing#reset_upload_key).

## Spätere Updates mit einem Button

### Einmalig mit Google Play verbinden

Der Button verwendet die [Google Play Developer API](https://developers.google.com/android-publisher/getting_started?hl=de). Der lokale Zugang nutzt die vorhandene Firebase-CLI-Anmeldung. Im Cloud-Projekt `momentum-dev-79fbc` sind Android Publisher, IAM und IAM Service Account Credentials aktiviert. Das Dienstkonto hat keine Projektrolle. Die auf dieses eine Dienstkonto beschränkte Rolle `momentumPlayAccessToken` erlaubt dem eingerichteten Google-Konto ausschließlich `iam.serviceAccounts.getAccessToken`. Der Button fordert jeweils ein [kurzlebiges Zugriffstoken](https://cloud.google.com/iam/docs/create-short-lived-credentials-direct?hl=de) an. Es enthält nur den Android-Publisher-Berechtigungsbereich und bleibt im Speicher.

1. In der [Play Console](https://play.google.com/console/) auf Kontoebene **Nutzer und Berechtigungen → Neue Nutzer einladen** öffnen.
2. Als Adresse `momentum-play-internal@momentum-dev-79fbc.iam.gserviceaccount.com` eintragen. Unter **App-Berechtigungen** ausschließlich **Upgear Momentum** (`de.upgear.momentum`) hinzufügen.
3. [App-Informationen ansehen (schreibgeschützt) und Apps in Test-Tracks veröffentlichen](https://support.google.com/googleplay/android-developer/answer/9844686?hl=de) auswählen. Ohne Produktions-, Finanz-, Testerlisten- oder Kontorechte speichern und **Nutzer einladen** bestätigen. Die Play-Berechtigung umfasst Test-Tracks. Der Button hat als festes Ziel ausschließlich `internal`.
4. Optional im Projektordner mit `node.exe tool/play/play.mjs inspect de.upgear.momentum` den Zugriff vor dem ersten Update prüfen. Der Befehl liest den internen Versionscode (`previous`) und den höchsten bekannten Versionscode (`highest`). Er öffnet dafür eine [temporäre Bearbeitung](https://developers.google.com/android-publisher/edits) und verwirft sie ohne Upload oder Veröffentlichung. Währenddessen keine parallele Play-Aufgabe ausführen. Die Prüfung kontrolliert den Lesezugriff. Erst ein echter Upload prüft alle Schreibrechte.

**Bei Zugriffsfehlern** prüft „Einrichtung prüfen“ die lokale Installation. Bei einer Cloud-Fehlermeldung unter `firebase login:list` die aktive Anmeldung überprüfen. Bei „Google Play HTTP 403“ in der Play Console die App-Zuordnung und die beiden Berechtigungen kontrollieren. Wurde der Zugriff gerade eingerichtet, später erneut prüfen. Kein neuer App-Build und kein Firebase-Adminschlüssel erforderlich.

### Update verteilen

Die Option zum Veröffentlichen erscheint, sobald das lokale Play-Profil vorhanden ist. Alle Änderungen speichern. **Play · Intern → Intern veröffentlichen** bestätigt den Upload an die angezeigte Kennung. Vorher darf kein Entwurf oder gestaffelter Rollout im internen Test offen sein. Währenddessen keine weiteren Änderungen an der Play-App in der Console vornehmen. Ein lokaler Durchlauf umfasst folgende Schritte.

- Den aktuellen Play-Stand und die höchste verfügbare Versionsnummer prüfen. Der erste lokale Code beginnt frühestens bei 9. Spätere Builds verwenden einen höheren Code. Die sichtbare Versionsbezeichnung stammt weiterhin aus `pubspec.yaml`.
- Den gespeicherten Arbeitsordner inklusive lokaler Änderungen analysieren, die Flutter-Tests ausführen, das Bundle bauen und die Signatur prüfen.
- Prüfsumme, Versionsnummer und internen Test abgleichen. Nur den internen Release validieren und bestätigen. Bei laufender Google-Prüfung wird der Vorgang abgebrochen. Bei unklarer Rückmeldung zuerst die Play Console prüfen.
- Google Play verteilt das Update. Der Zeitpunkt auf dem Handy hängt unter anderem von den automatischen Updates des Geräts ab. Tester können im Play Store auch „Aktualisieren“ wählen.

Speichern, F5 oder ein Git-Push starten keinen Upload. Der Ablauf läuft lokal ohne GitHub Actions oder Codex-Anfrage. Firebase-Regeln werden separat verwaltet.

### Native Debug-Symbole

Ab Versionscode 12 erzeugen beide Play-Aktionen [Symboltabellen für Google Play](https://developer.android.com/build/include-native-symbols?hl=de). Der Flutter-Compiler überlässt das Entfernen der Symbole aus `libapp.so` dem Android-Gradle-Plug-in. Dieses legt die Tabellen unter `BUNDLE-METADATA/com.android.tools.build.debugsymbols/` im AAB ab. [Diese Metadaten](https://developer.android.com/guide/app-bundle/app-bundle-format?hl=de) gelangen nicht in die installierten APKs. Das Symbolformat liefert Funktionsnamen. Vollständige Quelltexte und Zeilendaten gehören nicht zu diesem Format.

Für `libflutter.so` verwendet das Skript die [offiziellen Flutter-Archive](https://github.com/flutter/flutter/blob/master/docs/engine/Crashes.md) der installierten Engine. Beim ersten Play-Build pro Engine-Version oder nach `flutter clean` werden die Archive für ARM, ARM64 und x86_64 unter `build/play/flutter-symbols/` zwischengespeichert. Die mitgelieferten Bibliotheken von SQLite und AndroidX DataStore enthalten keine vollständigen Symboltabellen. Für sie liefert dieser Ablauf keine separaten Symbole.

Vor der Signatur prüft `tool/play/native-symbols.ps1` für App und Engine auf jeder Architektur, dass die Build-IDs übereinstimmen, Symbole vorhanden sind und die Bibliotheken für das Gerät bereinigt wurden. Bei einer Abweichung stoppt der Upload. Bei einem beschädigten Download den betroffenen Unterordner für die Engine-Version in `build/play/flutter-symbols/` umbenennen und den Build erneut starten. Für die lokale Entwicklung mit F5 ändert sich nichts.

## Installation des Buttons auf einem weiteren Windows-PC

Für den schlüssellosen Zugang zusätzlich die Firebase CLI im Windows-Profil über npm installieren und mit dem berechtigten Google-Konto anmelden. Getestet mit `firebase-tools` 15.36.0. Der Adapter in `tool/play/play-auth.mjs` verwendet interne Module dieser CLI. Nach einem CLI-Update zuerst den Zugriff wie oben beschrieben testen. Das Profil `%LOCALAPPDATA%\Momentum\Play\publisher.json` enthält auf diesem Rechner nur folgende öffentliche Konfiguration.

```json
{
  "type": "firebase_cli_impersonation",
  "serviceAccount": "momentum-play-internal@momentum-dev-79fbc.iam.gserviceaccount.com"
}
```

Der Android-Upload-Schlüssel bleibt separat erforderlich. Ein privater Google-Dienstkontoschlüssel wird für diesen Ablauf weder erzeugt noch gespeichert. Um den Uploadzugriff zu entziehen, die App-Berechtigungen des Dienstkontos in der Play Console entfernen. Um allein die lokale Anmeldung zu sperren, die entsprechende Rollenzuweisung direkt am Dienstkonto entfernen.

Vorausgesetzt sind VS Code, das Flutter-Projekt mit geladenen Paketen, Android SDK, JDK 17 und Node.js ab 22. Im Projektstamm ausführen.

```powershell
npm.cmd ci --prefix tool/play --ignore-scripts --no-audit --no-fund
node.exe --test tool/play/test/*.test.mjs
$vsix = powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File tool/play/package-button.ps1
code.cmd --install-extension $vsix
```

Die lokale Prüfung ist auch ohne Button über `powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File tool/play/release.ps1 -Action Status` verfügbar.
