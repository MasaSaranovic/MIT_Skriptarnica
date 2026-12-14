param([switch]$OnlineFirebase)

$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$services = 'auth,firestore,functions'
$secretPath = Join-Path $PSScriptRoot '.secret.local'
$envPath = Join-Path $PSScriptRoot '.env.local'
$settings = if (Test-Path -LiteralPath $secretPath) { Get-Content -LiteralPath $secretPath -Raw }
$localEnv = if (Test-Path -LiteralPath $envPath) { Get-Content -LiteralPath $envPath -Raw }
if ($settings -notmatch '(?m)^STRIPE_SECRET_KEY=(sk|rk)_test_[A-Za-z0-9]+\s*$' -or
    $settings -notmatch '(?m)^STRIPE_WEBHOOK_SECRET=whsec_[A-Za-z0-9]+\s*$' -or
    $localEnv -notmatch '(?m)^STRIPE_PUBLISHABLE_KEY=pk_test_[A-Za-z0-9]+\s*$') {
    if ($OnlineFirebase) { throw 'Za ovaj režim prvo upiši sva tri Stripe testna ključa.' }
    $services = 'auth,firestore'
    Write-Warning 'Pokrećem Auth i Firestore za prijavu i registraciju. Za Checkout dodaj Stripe testne ključeve i ponovo pokreni ovu skriptu.'
}
if ($OnlineFirebase) {
    if ($env:FIRESTORE_EMULATOR_HOST -or $env:FIREBASE_AUTH_EMULATOR_HOST) {
        throw 'Pokreni online režim iz novog terminala bez Firebase emulator promenljivih.'
    }
    if (-not $env:GOOGLE_APPLICATION_CREDENTIALS -or
        -not (Test-Path -LiteralPath $env:GOOGLE_APPLICATION_CREDENTIALS -PathType Leaf)) {
        throw 'Podesi GOOGLE_APPLICATION_CREDENTIALS na lokalni JSON servisnog naloga za mitskriptarnica26.'
    }
    $credentialProject = (Get-Content -LiteralPath $env:GOOGLE_APPLICATION_CREDENTIALS -Raw |
        ConvertFrom-Json).project_id
    if ($credentialProject -ne 'mitskriptarnica26') {
        throw 'JSON ključ mora da bude za Firebase projekat mitskriptarnica26.'
    }
    $services = 'functions'
    $env:STRIPE_USE_ONLINE_FIREBASE = 'true'
    Write-Host 'Koriste se online Firebase nalozi i baza mitskriptarnica26. Stripe je u testnom režimu.'
} else {
    $env:STRIPE_USE_ONLINE_FIREBASE = 'false'
}
Push-Location -LiteralPath $projectRoot
try {
    npx.cmd --yes firebase-tools@14 emulators:start --only $services --project mitskriptarnica26
    if ($LASTEXITCODE -ne 0) { throw "Firebase emulator nije pokrenut (kod $LASTEXITCODE)." }
} finally {
    Pop-Location
}
