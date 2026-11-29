$ErrorActionPreference = 'Stop'

$flutterBin = 'C:\src\flutter\bin\flutter.bat'
if (-not (Test-Path $flutterBin)) {
    $flutterBin = (Get-Command flutter -ErrorAction SilentlyContinue).Source
}
if (-not $flutterBin) { throw 'Flutter SDK was not found.' }

$configPath = Join-Path $PSScriptRoot 'website\js\supabase-config.js'
$configText = Get-Content -LiteralPath $configPath -Raw
$supabaseUrl = [regex]::Match($configText, "url: '([^']+)'").Groups[1].Value
$supabasePublishableKey = [regex]::Match($configText, "publishableKey: '([^']+)'").Groups[1].Value
if (-not $supabaseUrl -or -not $supabasePublishableKey) {
    throw 'The shared Supabase URL or publishable key is missing.'
}

& $flutterBin build web --release `
    "--dart-define=SUPABASE_URL=$supabaseUrl" `
    "--dart-define=SUPABASE_PUBLISHABLE_KEY=$supabasePublishableKey"
if ($LASTEXITCODE -ne 0) { throw 'Flutter web build failed.' }

Write-Host "FoodBridge web release build: $(Join-Path $PSScriptRoot 'build\web')" -ForegroundColor Green
