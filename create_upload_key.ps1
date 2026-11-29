# Creates the FoodBridge upload key for signing release builds.
#   android\upload-keystore.jks  - the key (git-ignored)
#   android\key.properties       - its location and passwords (git-ignored)
# Run once. BACK UP BOTH FILES somewhere safe (not in git): if the key is lost,
# you can no longer publish updates under the same signing key.
$ErrorActionPreference = 'Stop'

$androidDir = Join-Path $PSScriptRoot 'android'
$keystore = Join-Path $androidDir 'upload-keystore.jks'
$propsFile = Join-Path $androidDir 'key.properties'
$alias = 'upload'

if (Test-Path $keystore) {
    throw "A keystore already exists at $keystore. Delete it only if you are sure it was never used for a published build."
}

# Find keytool: JAVA_HOME, Android Studio's bundled JDK, or PATH.
$candidates = @()
if ($env:JAVA_HOME) { $candidates += Join-Path $env:JAVA_HOME 'bin\keytool.exe' }
$candidates += 'C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe'
$candidates += 'C:\Program Files\Android\Android Studio\jre\bin\keytool.exe'
$keytool = $candidates | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $keytool) {
    $cmd = Get-Command keytool -ErrorAction SilentlyContinue
    if ($cmd) { $keytool = $cmd.Source }
}
if (-not $keytool) {
    throw 'keytool was not found. Install Android Studio or a JDK 17, or set JAVA_HOME.'
}

function Read-Secret([string]$prompt) {
    $secure = Read-Host -Prompt $prompt -AsSecureString
    $bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
    try { [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr) }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr) }
}

$password = Read-Secret 'Choose a keystore password (at least 6 characters)'
$confirm = Read-Secret 'Type it again'
if ($password.Length -lt 6) { throw 'The password must be at least 6 characters.' }
if ($password -ne $confirm) { throw 'The passwords do not match.' }
if ($password -match '[\r\n]') { throw 'The password cannot contain line breaks.' }

$name = Read-Host 'Your name or organization for the certificate (e.g. FoodBridge)'
if (-not $name) { $name = 'FoodBridge' }
$name = $name -replace '[,=+<>#;\\"]', ' '

Write-Host 'Creating the upload key...' -ForegroundColor Cyan
& $keytool -genkeypair -v `
    -keystore $keystore `
    -storetype JKS `
    -keyalg RSA -keysize 2048 -validity 10000 `
    -alias $alias `
    -storepass $password -keypass $password `
    -dname "CN=$name, O=$name, C=IN"
if ($LASTEXITCODE -ne 0) { throw 'keytool failed to create the keystore.' }

# Java properties files treat backslashes as escapes.
$escaped = $password.Replace('\', '\\')
@(
    'storeFile=upload-keystore.jks'
    "storePassword=$escaped"
    "keyAlias=$alias"
    "keyPassword=$escaped"
) | Set-Content -LiteralPath $propsFile -Encoding ASCII

Write-Host ''
Write-Host 'Done. Release builds will now be signed with your upload key.' -ForegroundColor Green
Write-Host "  Key:      $keystore"
Write-Host "  Settings: $propsFile"
Write-Host 'Back up BOTH files and the password somewhere safe. Never commit them.' -ForegroundColor Yellow
