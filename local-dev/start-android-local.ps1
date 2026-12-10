param([string]$Device = '3C15CA0007500000')
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)
$keyPath = Join-Path $env:USERPROFILE '.solomate\google-maps-android-key.txt'
$certPath = Join-Path $env:USERPROFILE '.solomate\solomate-dev-cert.crt'
$adb = Join-Path $env:LOCALAPPDATA 'Android\sdk\platform-tools\adb.exe'
foreach ($path in @($keyPath,$certPath,$adb)) { if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Required file missing: $path" } }
$key = (Get-Content -LiteralPath $keyPath -Raw).Trim()
if ($key -cnotmatch '^AIza[0-9A-Za-z_-]{35}$') { throw 'Android API key file must contain only the actual Google API key.' }
$cert64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($certPath))
if (-not (Test-NetConnection localhost -Port 7120 -InformationLevel Quiet)) { throw 'Start SoloMate backend on port 7120 first.' }
& $adb -s $Device reverse tcp:7120 tcp:7120
if ($LASTEXITCODE -ne 0) { throw 'ADB reverse failed. Check the device and USB debugging.' }
$previous = $env:ORG_GRADLE_PROJECT_GOOGLE_MAPS_API_KEY
try {
    $env:ORG_GRADLE_PROJECT_GOOGLE_MAPS_API_KEY = $key
    Write-Host 'Local Android configuration verified.' -ForegroundColor Green
    flutter run -d $Device --debug -t lib/main.dart `
      "--dart-define=SOLOMATE_API_ORIGIN=https://localhost:7120" `
      "--dart-define=SOLOMATE_DEV_CERT_PEM_B64=$cert64" `
      "--dart-define=GOOGLE_MAPS_API_KEY=$key"
    if ($LASTEXITCODE -ne 0) { throw 'Flutter run failed.' }
} finally { $env:ORG_GRADLE_PROJECT_GOOGLE_MAPS_API_KEY = $previous }
