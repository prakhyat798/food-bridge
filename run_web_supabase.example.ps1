$ErrorActionPreference = 'Stop'

$flutterBin = "C:\src\flutter\bin\flutter.bat"
if (-not (Test-Path $flutterBin)) {
    $flutterBin = (Get-Command flutter -ErrorAction SilentlyContinue).Source
}

if (-not $flutterBin) {
    throw "Flutter SDK was not found."
}

$env:PATH = "C:\src\flutter\bin;C:\tools\git\cmd;$env:PATH"

# Set these environment variables or pass them directly
$supabaseUrl = if ($env:SUPABASE_URL) { $env:SUPABASE_URL } else { "https://<your-project-id>.supabase.co" }
$supabasePublishableKey = if ($env:SUPABASE_PUBLISHABLE_KEY) { $env:SUPABASE_PUBLISHABLE_KEY } else { "<your-supabase-publishable-key>" }

Write-Host "Starting FoodBridge with Supabase on Microsoft Edge..." -ForegroundColor Cyan
& $flutterBin run -d edge `
    --dart-define="SUPABASE_URL=$supabaseUrl" `
    --dart-define="SUPABASE_PUBLISHABLE_KEY=$supabasePublishableKey"
