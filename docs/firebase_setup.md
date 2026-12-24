# Firebase lokal testen

## Entwicklungsumgebung

Die Android-Registrierung in `lib/firebase_options.dart` und
`android/app/google-services.json` gehört zum bestehenden Projekt
`momentum-dev-79fbc`. Die Konto- und Freigabeentwicklung verwendet eine
benannte Firebase-App im isolierten Projekt `demo-momentum`. Der Client
bindet alle vier Emulatoren vor dem ersten Cloud-Zugriff ein. SQLite und
die lokale Oberfläche starten unabhängig davon.

Der lokale Android-Build sendet Functions-Aufrufe über das Callable-Protokoll
mit der Firebase-Auth-Sitzung an Port 5001. Das Android-SDK lehnt beim
Aufbereiten des Aufrufkontexts den Platzhalterschlüssel des Demo-Projekts ab.
Der lokale Transport folgt weder HTTP-Weiterleitungen noch System-Proxys.
[Firebase-Dokumentation zum Callable-Protokoll](https://firebase.google.com/docs/functions/callable-reference)

Der Backend-Code prüft das lokale Demo-Projekt vor der Verarbeitung.
Direkte Firestore-Zugriffe auf Fachdaten und direkte Storage-Zugriffe
sind durch die Regeln gesperrt. Bestätigte Konten dürfen ihr eigenes
Änderungssignal lesen. Die serverseitigen Funktionen prüfen den Zugriff
auf Inhalte und Profilbilder. Den tatsächlichen Abnahmestand dokumentiert
[`IMPLEMENTATION_STATUS.md`](10_tasks_habits/firebase_sharing/IMPLEMENTATION_STATUS.md).

- Firebase CLI 15.36.0 und Node 24 für Functions.
- JDK 25 für die Firebase-Emulatoren. JDK 17 für Gradle 8.10.2 und den Android-Build.
- Android mindestens API 23. `firebase_core`, `firebase_auth` und
  `cloud_firestore` behalten die vorhandenen Versionsbindungen.

## Firebase Suite starten

PowerShell in der Repository-Wurzel.

```powershell
npm ci --prefix functions --ignore-scripts --no-audit --no-fund
$env:JAVA_HOME = 'C:\Program Files\Microsoft\jdk-25.0.5.103-hotspot'
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
$env:FIREBASE_CLI_DISABLE_UPDATE_CHECK = '1'
$env:XDG_CONFIG_HOME = Join-Path $PWD '.firebase-cli-config'
firebase emulators:start --project demo-momentum --only auth,firestore,functions,storage
```

Der Windows-Host bindet die Emulatoren an `127.0.0.1`. Auth nutzt Port 9099,
Firestore 8080, Functions 5001, Storage 9199 und die Emulator-Oberfläche 4000.
Das Android-AVD erreicht den Host standardmäßig über `10.0.2.2`. Für andere
Entwicklungsumgebungen lässt sich die Adresse per
`--dart-define=MOMENTUM_FIREBASE_HOST=<Host>` setzen. Die Auth-Emulatorausgabe
enthält die Links zur E-Mail-Bestätigung und Passwort-Zurücksetzung. Ohne
ausdrücklichen Export ist der Emulatorbestand flüchtig.

## App und Backend prüfen

Für Android im Build-Fenster auf JDK 17 wechseln. Die Variable für das
isolierte APK aktiviert die Paketkennung `com.example.momentum.sharingtest`.
Das Paket kann neben der installierten App `com.example.momentum` auf dem
AVD liegen.

```powershell
$env:JAVA_HOME = 'C:\Program Files\Java\jdk-17'
$env:Path = "$env:JAVA_HOME\bin;$env:Path"
$env:MOMENTUM_ISOLATED_ANDROID_BUILD = '1'
flutter build apk --debug --dart-define=MOMENTUM_FIREBASE_EMULATORS=true
flutter analyze --no-pub
flutter test --no-pub -j 1
```

Bei gestoppter Firebase Suite lässt sich die Backend-Prüfung mit JDK 25
ausführen. Der Befehl startet und beendet die lokalen Dienste selbst.

```powershell
firebase emulators:exec --project demo-momentum --only auth,firestore,functions,storage 'node scripts/firebase_emulator_smoke.mjs'
```

Ein zusätzliches `--measure` am Node-Befehl aktiviert die Messung mit
synthetischen Inhalten. Die gemessenen HTTP-Zeiten und JSON-Datenmengen
beschreiben den lokalen Emulatorbetrieb.

Persönliche Erinnerungen werden auf Android pro Kontobereich und Vorkommen
auf dem Gerät gespeichert. Sie verwenden lokale, ungenaue Alarme. Auf dem
Sperrbildschirm erscheint eine allgemeine Benachrichtigung ohne Titel oder
Messwerte. [Android-Dokumentation zu geplanten Alarmen](https://developer.android.com/develop/background-work/services/alarms)
