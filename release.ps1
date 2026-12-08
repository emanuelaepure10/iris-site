<#
.SYNOPSIS
  Publishes a new IRIS version: uploads the installer(s) as a GitHub release of this repository,
  writes them into updates.json (the file the apps read), signs it and pushes the site.
.EXAMPLE
  .\release.ps1 -Msi ..\..\Installers\IRIS-1.12.9999.msi -Apk ..\..\Installers\IRIS-Android.apk -ApkVersion 2.7.7 `
    -Channel beta -NotesEn "Follow-up choices" -NotesIt "Scelta del controllo"
.PARAMETER Channel
  beta: only testers (apps set to Beta) are offered it; stable: everyone.
.PARAMETER NoUpload
  Writes and signs updates.json only (to check it); no release, no push.
#>
param(
  [string]$Msi,
  [string]$Apk,
  [string]$ApkVersion,
  [ValidateSet('stable', 'beta')][string]$Channel = 'beta',
  [string]$NotesEn = '',
  [string]$NotesIt = '',
  [string]$Keys = (Join-Path $PSScriptRoot '..\iris-keys'),
  [string]$Repo = 'emanuelaepure10/iris-site',
  [string]$Java = $(if ($env:IRIS_JDK21) { Join-Path $env:IRIS_JDK21 'bin\java.exe' } else { 'C:\Program Files\Eclipse Adoptium\jdk-21.0.4.7-hotspot\bin\java.exe' }),
  [switch]$NoUpload
)
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot
if (-not $Msi -and -not $Apk) { throw 'Give -Msi and/or -Apk.' }
if ($Apk -and -not $ApkVersion) { throw 'Give -ApkVersion (the phone app version, e.g. 2.7.7).' }
if (-not (Test-Path (Join-Path $Keys 'release.key'))) { throw "No release key in $Keys" }

$manifestPath = Join-Path $PSScriptRoot 'updates.json'
$manifest = if (Test-Path $manifestPath) { Get-Content $manifestPath -Raw | ConvertFrom-Json } else { [pscustomobject]@{} }
$notes = [ordered]@{}
if ($NotesEn) { $notes.en = $NotesEn }
if ($NotesIt) { $notes.it = $NotesIt }

function Set-Release($platform, $version, $file, $assetName) {
  $tag = "$platform-$version"
  $url = "https://github.com/$Repo/releases/download/$tag/$assetName"
  $sha = (Get-FileHash $file -Algorithm SHA256).Hash.ToLower()
  if (-not $NoUpload) {
    $copy = Join-Path $env:TEMP $assetName
    Copy-Item $file $copy -Force
    & gh release create $tag $copy --repo $Repo --title "IRIS $platform $version" --notes ($NotesEn) $(if ($Channel -eq 'beta') { '--prerelease' })
    if ($LASTEXITCODE -ne 0) { throw "gh release create failed for $tag" }
  }
  if (-not $manifest.PSObject.Properties[$platform]) {
    $manifest | Add-Member -NotePropertyName $platform -NotePropertyValue ([pscustomobject]@{})
  }
  $entry = [pscustomobject][ordered]@{ version = $version; url = $url; sha256 = $sha; date = (Get-Date -Format 'yyyy-MM-dd'); notes = $notes }
  $p = $manifest.$platform
  if ($p.PSObject.Properties[$Channel]) { $p.$Channel = $entry } else { $p | Add-Member -NotePropertyName $Channel -NotePropertyValue $entry }
  Write-Host "$platform $Channel -> $version ($url)"
}

if ($Msi) {
  $msiVersion = [IO.Path]::GetFileNameWithoutExtension($Msi) -replace '^IRIS-', ''
  if ($msiVersion -notmatch '^\d+\.\d+\.\d+$') { throw "Cannot read the version from $Msi (expected IRIS-1.12.9999.msi)" }
  Set-Release 'desktop' $msiVersion $Msi "IRIS-$msiVersion.msi"
}
if ($Apk) {
  Set-Release 'android' $ApkVersion $Apk "IRIS-Android-$ApkVersion.apk"
}

# Written as UTF-8 without BOM: the signature covers these exact bytes.
$json = $manifest | ConvertTo-Json -Depth 6
[IO.File]::WriteAllText($manifestPath, $json + "`n", (New-Object Text.UTF8Encoding $false))
& $Java (Join-Path $PSScriptRoot '..\iris-desktop\tools\ReleaseTool.java') sign $Keys $manifestPath
if ($LASTEXITCODE -ne 0) { throw 'Signing failed' }

if (-not $NoUpload) {
  & git add updates.json updates.json.sig
  & git commit -m "Release: $Channel $(if ($Msi) { "desktop $msiVersion " })$(if ($Apk) { "android $ApkVersion" })"
  & git push
  if ($LASTEXITCODE -ne 0) { throw 'git push failed' }
}
Write-Host 'Done.'
