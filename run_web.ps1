$ErrorActionPreference = 'Stop'

$flutterBin = "C:\src\flutter\bin\flutter.bat"
if (-not (Test-Path $flutterBin)) {
    $flutterBin = (Get-Command flutter -ErrorAction SilentlyContinue).Source
}

$env:PATH = "C:\src\flutter\bin;C:\tools\git\cmd;$env:PATH"
Write-Host "Starting FoodBridge demo at http://localhost:8080" -ForegroundColor Cyan
Write-Host "Open that address in your browser. Demo sign-in code: 1234" -ForegroundColor Yellow
& $flutterBin run -d web-server --web-hostname=127.0.0.1 --web-port=8080 --dart-define=FOODBRIDGE_DEMO=true
