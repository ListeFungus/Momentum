# Momentum Preview auf Android

Pushes nach `preview/mobile` testen den Code und bauen für ARM64. Die Test-App hat die ID `com.example.momentum.preview` und einen eigenen lokalen Datenbestand. Die Paket-ID für Firebase App Distribution muss genau dazu passen. Der Sharing-Emulator wird durch den Preview-Build nicht aktiviert.

* `PREVIEW_STORE_PASSWORD` (Actions Secret) entsperrt den ausschließlich für diese Preview bestimmten, passwortverschlüsselten PKCS12-Keystore. Das Passwort privat sichern. Ohne Passwort erzeugt CI ausschließlich ein unsigniertes Bauartefakt.
* `SHOREBIRD_TOKEN` (Actions Secret) aktiviert zusammen mit dem Signierpasswort Code Push. Der erste Lauf registriert die App „ListeFungus/Momentum Android Preview“ im Shorebird-Konto und liefert eine signierte Basis-APK. Diese einmal auf dem Handy installieren. Bei mehreren Shorebird-Organisationen die gewünschte Organisation beim Initialisieren angeben.
* Ein weiterer Push mit Dart-Änderungen veröffentlicht einen Patch für diese Basis. Die App lädt ihn beim Start und verwendet ihn beim nächsten vollständigen Start. Änderungen an Android, Abhängigkeiten oder Assets erzeugen eine neue Basis-APK. Für sonstige Änderungen, die einen neuen Basisstand brauchen, kann eine Änderung unter `tool/preview/` einen Neubau auslösen.
* Die APK liegt im Artefakt des GitHub-Actions-Laufs. Optional verteilt der Workflow signierte Basis-APKs an Firebase App Distribution. Hierfür die Preview-App in Firebase registrieren, die App-ID als Actions-Variable `PREVIEW_FIREBASE_APP_ID`, die Empfänger (kommagetrennt) als Secret `PREVIEW_TESTERS` und die Zugangsdaten eines auf die Testverteilung berechtigten Dienstkontos als Secret `PREVIEW_FIREBASE_CREDENTIALS` hinterlegen.

Nach dem Setzen der Secrets einen neuen Commit nach `preview/mobile` pushen. Der Workflow ist auf diesen Branch beschränkt.
