$ErrorActionPreference = 'Stop'

$projectDir = $PSScriptRoot
$root = Join-Path $projectDir 'website'
$webBuildDir = Join-Path $projectDir 'build\web'
$websitePort = 8081
$appPort = 8080

if (-not (Test-Path (Join-Path $webBuildDir 'index.html'))) {
    Write-Host 'Building FoodBridge Supabase web app (first-time setup)...' -ForegroundColor Yellow
    & (Join-Path $projectDir 'build_web_supabase.ps1')
}

# Check for Dart (from Flutter SDK) or Node
$dartBin = 'C:\src\flutter\bin\cache\dart-sdk\bin\dart.exe'
if (-not (Test-Path $dartBin)) {
    $dartCmd = Get-Command dart -ErrorAction SilentlyContinue
    if ($dartCmd) { $dartBin = $dartCmd.Source }
}

$nodeCmd = Get-Command node -ErrorAction SilentlyContinue

$websiteListening = Get-NetTCPConnection -LocalPort $websitePort -State Listen -ErrorAction SilentlyContinue
$appListening = Get-NetTCPConnection -LocalPort $appPort -State Listen -ErrorAction SilentlyContinue

if (-not $websiteListening -or -not $appListening) {
    if (Test-Path $dartBin) {
        $serverDart = Join-Path $root 'server.dart'
        Start-Process -FilePath $dartBin -ArgumentList "`"$serverDart`"" -WorkingDirectory $projectDir -WindowStyle Minimized
    } elseif ($nodeCmd) {
        $serverJs = Join-Path $root 'server.js'
        Start-Process -FilePath $nodeCmd.Source -ArgumentList "`"$serverJs`"" -WorkingDirectory $root -WindowStyle Minimized
    } else {
        throw 'Neither Dart (Flutter SDK) nor Node.js was found to host the local server.'
    }

    $ready = $false
    for ($attempt = 0; $attempt -lt 40; $attempt++) {
        Start-Sleep -Milliseconds 250
        try {
            $r1 = Invoke-WebRequest -Uri "http://127.0.0.1:$websitePort/" -UseBasicParsing -TimeoutSec 1
            $r2 = Invoke-WebRequest -Uri "http://127.0.0.1:$appPort/" -UseBasicParsing -TimeoutSec 1
            if ($r1.StatusCode -eq 200 -and $r2.StatusCode -eq 200) {
                $ready = $true
                break
            }
        } catch {}
    }
    if (-not $ready) {
        throw "FoodBridge servers did not start on ports $websitePort and $appPort."
    }
}

Write-Host "FoodBridge Website: http://127.0.0.1:$websitePort/" -ForegroundColor Green
Write-Host "FoodBridge App:     http://127.0.0.1:$appPort/" -ForegroundColor Cyan

Start-Process "http://127.0.0.1:$websitePort/"
Start-Process "http://127.0.0.1:$appPort/"
