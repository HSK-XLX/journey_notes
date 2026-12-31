#requires -Version 5.1
<#
.SYNOPSIS
    Run the repository-local Flutter SDK with the repository-local Android SDK
    and repository-local caches.
#>
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$flutterSdk = Join-Path $repoRoot '.tools\f'
$flutterBat = Join-Path $flutterSdk 'bin\flutter.bat'
$androidSdk = Join-Path $repoRoot '.tools\a'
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

$env:ANDROID_HOME = $androidSdk
$env:ANDROID_SDK_ROOT = $androidSdk
$env:PUB_CACHE = $pubCache
$env:GRADLE_USER_HOME = $gradleUserHome

& $flutterBat @args
exit $LASTEXITCODE
