# Package only these two extension files. No marketplace access or npm scripts.
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem
$source = Join-Path $PSScriptRoot 'vscode'
$meta = Get-Content -Raw -LiteralPath "$source/package.json" -Encoding UTF8 | ConvertFrom-Json
$folder = New-Item -Path "$PSScriptRoot/../../build/play" -ItemType Directory -Force
$file = Join-Path $folder.FullName "momentum-internal-play-$($meta.version).vsix"
$manifest = @"
<PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011">
  <Metadata>
    <Identity Language="de-DE" Id="$($meta.name)" Version="$($meta.version)" Publisher="$($meta.publisher)" />
    <DisplayName>$($meta.displayName)</DisplayName>
    <Description xml:space="preserve">$($meta.description)</Description>
    <Categories>Other</Categories>
    <Properties><Property Id="Microsoft.VisualStudio.Code.Engine" Value="$($meta.engines.vscode)" /></Properties>
  </Metadata>
  <Installation><InstallationTarget Id="Microsoft.VisualStudio.Code" /></Installation>
  <Dependencies/>
  <Assets><Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" Addressable="true" /></Assets>
</PackageManifest>
"@
$types = @'
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="json" ContentType="application/json"/>
  <Default Extension="cjs" ContentType="application/javascript"/>
  <Default Extension="vsixmanifest" ContentType="text/xml"/>
</Types>
'@
$stream = [IO.File]::Open($file, 'Create', 'ReadWrite', 'None')
try {
  $zip = [IO.Compression.ZipArchive]::new($stream, [IO.Compression.ZipArchiveMode]::Create)
  try {
    foreach ($part in @{'[Content_Types].xml'=$types;'extension.vsixmanifest'=$manifest}.GetEnumerator()) {
      $writer = [IO.StreamWriter]::new($zip.CreateEntry($part.Key).Open())
      try { $writer.Write($part.Value) } finally { $writer.Dispose() }
    }
    foreach ($name in 'package.json','extension.cjs') {
      [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, "$source/$name", "extension/$name") | Out-Null
    }
  } finally { $zip.Dispose() }
} finally { $stream.Dispose() }
Write-Output $file
