#requires -Version 5.1
<#
.SYNOPSIS
    Configure android/local.properties from this repository's .tools SDKs
    and fetch Flutter dependencies with the bundled Flutter SDK.
#>
[CmdletBinding()]
param()

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$flutterSdk = Join-Path $repoRoot '.tools\f'
$androidSdk = Join-Path $repoRoot '.tools\a'
$flutterBat = Join-Path $flutterSdk 'bin\flutter.bat'
$localProperties = Join-Path $repoRoot 'android\local.properties'
$pubCache = Join-Path $repoRoot '.cache\pub'
$gradleUserHome = Join-Path $repoRoot '.cache\gradle'

if (-not (Test-Path -LiteralPath $flutterBat -PathType Leaf)) {
    throw "Flutter SDK not found at '$flutterBat'. Copy the Flutter SDK to '$flutterSdk' first."
}
if (-not (Test-Path -LiteralPath $androidSdk -PathType Container)) {
    throw "Android SDK not found at '$androidSdk'. Copy the Android SDK to '$androidSdk' first."
}
foreach ($cacheDir in @($pubCache, $gradleUserHome)) {
    if (-not (Test-Path -LiteralPath $cacheDir -PathType Container)) {
        New-Item -ItemType Directory -Path $cacheDir -Force | Out-Null
    }
}

function ConvertTo-PropertiesPath {
    param([Parameter(Mandatory)][string]$Path)
    # java.util.Properties treats a single backslash as an escape character.
    return $Path.Replace('\', '\\')
}

$sdkEntries = [ordered]@{
    'flutter.sdk' = (ConvertTo-PropertiesPath $flutterSdk)
    'sdk.dir'     = (ConvertTo-PropertiesPath $androidSdk)
}

$lines = New-Object 'System.Collections.Generic.List[string]'
if (Test-Path -LiteralPath $localProperties -PathType Leaf) {
    foreach ($line in [System.IO.File]::ReadAllLines($localProperties)) {
        $lines.Add($line)
    }
}

foreach ($key in $sdkEntries.Keys) {
    $pattern = '^\s*' + [regex]::Escape($key) + '\s*='
    $found = $false
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($lines[$i] -match $pattern) {
            $lines[$i] = "$key=$($sdkEntries[$key])"
            $found = $true
        }
    }
    if (-not $found) {
        $lines.Add("$key=$($sdkEntries[$key])")
    }
}

$androidDir = Split-Path -Parent $localProperties
if (-not (Test-Path -LiteralPath $androidDir -PathType Container)) {
    New-Item -ItemType Directory -Path $androidDir -Force | Out-Null
}
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
[System.IO.File]::WriteAllLines($localProperties, $lines, $utf8NoBom)
Write-Host "Updated $localProperties"
Write-Host "  flutter.sdk=$($sdkEntries['flutter.sdk'])"
Write-Host "  sdk.dir=$($sdkEntries['sdk.dir'])"

Push-Location -LiteralPath $repoRoot
try {
    # Keep Flutter's Android tooling and caches inside this repository.
    $env:ANDROID_HOME = $androidSdk
    $env:ANDROID_SDK_ROOT = $androidSdk
    $env:PUB_CACHE = $pubCache
    $env:GRADLE_USER_HOME = $gradleUserHome
    Write-Host "Running flutter pub get with $flutterBat"
    & $flutterBat pub get
    if ($LASTEXITCODE -ne 0) {
        throw "flutter pub get failed with exit code $LASTEXITCODE."
    }
}
finally {
    Pop-Location
}
