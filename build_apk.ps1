# Usage:  .\build_apk.ps1          -> release APK (install on phones, website download)
#         .\build_apk.ps1 -Bundle  -> also an .aab for uploading to Google Play
param([switch]$Bundle)

$ErrorActionPreference = 'Stop'

$keyProperties = Join-Path $PSScriptRoot 'android\key.properties'
if (-not (Test-Path $keyProperties)) {
    Write-Warning 'No upload key found (android\key.properties). This build will be signed with the DEBUG key and cannot be published. Run .\create_upload_key.ps1 first.'
    if ($Bundle) { throw 'Google Play bundles need the upload key. Run .\create_upload_key.ps1 first.' }
}

Write-Host "Checking Flutter..."
$flutterBin = "C:\src\flutter\bin\flutter.bat"
if (-not (Test-Path $flutterBin)) {
    $flutterBin = (Get-Command flutter -ErrorAction SilentlyContinue).Source
}

if (-not $flutterBin) {
    Write-Error "Flutter SDK not found at C:\src\flutter\bin\flutter.bat and not in PATH."
    exit 1
}

$env:PATH = "C:\src\flutter\bin;C:\tools\git\cmd;$env:PATH"

Write-Host "Resolving project dependencies..."
& $flutterBin pub get

$configPath = Join-Path $PSScriptRoot 'website\js\supabase-config.js'
$configText = Get-Content -LiteralPath $configPath -Raw
$supabaseUrl = [regex]::Match($configText, "url: '([^']+)'").Groups[1].Value
$supabasePublishableKey = [regex]::Match($configText, "publishableKey: '([^']+)'").Groups[1].Value
if (-not $supabaseUrl -or -not $supabasePublishableKey) {
    throw 'The shared Supabase URL or publishable key is missing.'
}

Write-Host "Building APK... This might take a few minutes."
& $flutterBin build apk --release `
    "--dart-define=SUPABASE_URL=$supabaseUrl" `
    "--dart-define=SUPABASE_PUBLISHABLE_KEY=$supabasePublishableKey"
if ($LASTEXITCODE -ne 0) { throw 'Flutter APK build failed.' }

if ($Bundle) {
    Write-Host "Building Google Play bundle (.aab)..."
    & $flutterBin build appbundle --release `
        "--dart-define=SUPABASE_URL=$supabaseUrl" `
        "--dart-define=SUPABASE_PUBLISHABLE_KEY=$supabasePublishableKey"
    if ($LASTEXITCODE -ne 0) { throw 'Flutter app bundle build failed.' }
    Write-Host "Bundle ready: build\app\outputs\bundle\release\app-release.aab" -ForegroundColor Green
}

$outputApk = "build\app\outputs\flutter-apk\app-release.apk"
$desktopApk = "$HOME\Desktop\FoodBridge.apk"

if (Test-Path $outputApk) {
    Write-Host "Copying APK to Desktop..."
    Copy-Item -Path $outputApk -Destination $desktopApk -Force
    $websiteDownloadDir = Join-Path $PSScriptRoot 'website\downloads'
    New-Item -ItemType Directory -Force -Path $websiteDownloadDir | Out-Null
    Copy-Item -Path $outputApk -Destination (Join-Path $websiteDownloadDir 'FoodBridge.apk') -Force
    Write-Host "APK successfully built and saved to $desktopApk!"
} else {
    Write-Host "APK build finished. Check build output above."
}
