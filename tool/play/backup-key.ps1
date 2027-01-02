param([Parameter(Mandatory = $true)][string]$DestinationDirectory)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$folder = Get-Item -LiteralPath $DestinationDirectory
if (!$folder.PSIsContainer -or $folder.PSProvider.Name -ne 'FileSystem') {
  throw 'Als Ziel einen vorhandenen Ordner auf einem sicheren Datentraeger angeben.'
}
$profileDir = Join-Path $env:LOCALAPPDATA 'Momentum/Play'
foreach ($blocked in @((Resolve-Path "$PSScriptRoot/../..").Path, $profileDir)) {
  if (($folder.FullName.TrimEnd('\') + '\').StartsWith($blocked.TrimEnd('\') + '\', [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Bitte einen separaten Speicherort ausserhalb von Projekt und Schluesselordner waehlen.'
  }
}
$src = Join-Path $profileDir 'upload.p12'
$dst = Join-Path $folder.FullName 'de.upgear.momentum-upload.p12'
if (Test-Path -LiteralPath $dst) { throw 'Am Ziel liegt bereits eine Sicherung. Nichts wurde ersetzt.' }
$keytool = 'C:/Program Files/Java/jdk-17/bin/keytool.exe'
if (!(Test-Path $keytool)) { $keytool = Join-Path $env:JAVA_HOME 'bin/keytool.exe' }
if (!(Test-Path $keytool) -or !(Test-Path -LiteralPath $src)) { throw 'JDK oder Upload-Schluessel fehlt.' }

function Get-UploadCertificate([string]$path, [string]$passwordVar) {
  $cert = & $keytool -exportcert -rfc -keystore $path -storetype PKCS12 -storepass:env $passwordVar -alias momentum-upload
  if ($LASTEXITCODE -ne 0 -or !$cert) { throw 'Das Upload-Zertifikat konnte nicht geprueft werden.' }
  return ($cert -join '')
}

$sourcePassword = Import-Clixml -LiteralPath (Join-Path $profileDir 'password.xml')
$newPassword = $null
$repeat = $null
try {
  $newPassword = Read-Host 'Neues Passwort fuer die Sicherung (mind. 16 ASCII-Zeichen, separat aufbewahren)' -AsSecureString
  $repeat = Read-Host 'Passwort wiederholen' -AsSecureString
  $env:MOMENTUM_BACKUP_NEW = [Net.NetworkCredential]::new('', $newPassword).Password
  if ($env:MOMENTUM_BACKUP_NEW -cnotmatch '^[!-~]{16,}$' -or
      $env:MOMENTUM_BACKUP_NEW -cne [Net.NetworkCredential]::new('', $repeat).Password) {
    throw 'Bitte zwei gleiche Passwoerter mit mindestens 16 Zeichen ohne Leerzeichen oder Umlaute verwenden.'
  }
  $env:MOMENTUM_BACKUP_OLD = [Net.NetworkCredential]::new('', $sourcePassword).Password
  $original = Get-UploadCertificate $src MOMENTUM_BACKUP_OLD
  $temporary = Join-Path $folder.FullName ([Guid]::NewGuid().ToString() + '.p12')
  & $keytool -importkeystore -srckeystore $src -srcstoretype PKCS12 -srcalias momentum-upload -srcstorepass:env MOMENTUM_BACKUP_OLD -destkeystore $temporary -deststoretype PKCS12 -destalias momentum-upload -deststorepass:env MOMENTUM_BACKUP_NEW -destkeypass:env MOMENTUM_BACKUP_NEW -noprompt
  if ($LASTEXITCODE -ne 0) { throw 'Export fehlgeschlagen.' }
  if ($original -cne (Get-UploadCertificate $temporary MOMENTUM_BACKUP_NEW)) {
    throw 'Das Zertifikat der Sicherung stimmt nicht mit dem Original ueberein.'
  }
  [IO.File]::Move($temporary, $dst)
  Write-Host "Gepruefte, passwortgeschuetzte Sicherung: $dst"
} finally {
  $env:MOMENTUM_BACKUP_OLD = $null
  $env:MOMENTUM_BACKUP_NEW = $null
  foreach ($value in @($sourcePassword, $newPassword, $repeat)) {
    if ($value) { $value.Dispose() }
  }
}
