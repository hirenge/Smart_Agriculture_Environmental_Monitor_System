<#
.SYNOPSIS
    Build or run the SAEMS Flutter app with real Internet server data.

.EXAMPLE
    .\scripts\windows\run_app.ps1 -Action Run -Target Phone
    .\scripts\windows\run_app.ps1 -Action Run -Target Pixel6
    .\scripts\windows\run_app.ps1 -Action Build
#>
param(
    [ValidateSet('Build', 'Install', 'Run')]
    [string]$Action = 'Run',
    [ValidateSet('Phone', 'A24', 'Pixel6')]
    [string]$Target = 'Phone',
    [string]$Serial,
    [switch]$Mock
)

$ErrorActionPreference = 'Stop'
$saemsRepo = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$saemsApp = Join-Path $saemsRepo 'mobile\saems_app'
$saemsFlutter = @('D:\SAEMS_Tools\flutter\bin\flutter.bat', 'C:\flutter\bin\flutter.bat', 'C:\puro-smartfarm\envs\smartfarm\flutter\bin\flutter.bat') |
    Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1
$saemsAndroidSdk = @(
    'D:\SAEMS_Tools\Android\Sdk',
    $env:ANDROID_HOME,
    (Join-Path $env:LOCALAPPDATA 'Android\Sdk'),
    'C:\Users\Tien An\AppData\Local\Android\Sdk'
) | Where-Object { $_ -and (Test-Path -LiteralPath $_) } | Select-Object -First 1
$saemsJavaHome = @(
    'D:\SAEMS_Tools\jdk-17',
    (Join-Path $env:LOCALAPPDATA 'Programs\jdk-17'),
    'C:\Program Files\Android\Android Studio\jbr',
    $env:JAVA_HOME
) | Where-Object { $_ -and (Test-Path -LiteralPath (Join-Path $_ 'bin\java.exe')) } | Select-Object -First 1
$saemsAdb = if ($saemsAndroidSdk) { Join-Path $saemsAndroidSdk 'platform-tools\adb.exe' } else { '' }
if (Test-Path -LiteralPath 'D:\SAEMS_Tools\pub_cache') {
    $env:PUB_CACHE = 'D:\SAEMS_Tools\pub_cache'
} elseif (Test-Path -LiteralPath 'C:\puro-smartfarm\shared\pub_cache') {
    $env:PUB_CACHE = 'C:\puro-smartfarm\shared\pub_cache'
}
if (Test-Path -LiteralPath 'D:\SAEMS_Tools\gradle_home') {
    $env:GRADLE_USER_HOME = 'D:\SAEMS_Tools\gradle_home'
}
if ($saemsJavaHome) { $env:JAVA_HOME = $saemsJavaHome }
if ($saemsAndroidSdk) { $env:ANDROID_HOME = $saemsAndroidSdk }

if (-not $saemsFlutter -or -not (Test-Path -LiteralPath $saemsFlutter)) { throw 'Flutter was not found.' }
if (-not $saemsAdb -or -not (Test-Path -LiteralPath $saemsAdb)) { throw 'Android SDK/ADB was not found.' }

function Resolve-SaemsSerial {
    if ($Serial) { return $Serial }
    $saemsDevices = @(& $saemsAdb devices | Select-Object -Skip 1 | Where-Object { $_ -match "\tdevice\s*$" })
    if ($Target -eq 'Pixel6') {
        $saemsMatch = $saemsDevices | Where-Object { $_ -match '^emulator-' } | Select-Object -First 1
    } else {
        $saemsMatch = $saemsDevices | Where-Object { $_ -notmatch '^emulator-' } | Select-Object -First 1
    }
    if (-not $saemsMatch) { throw "Target $Target was not found. Run adb devices and check USB debugging/emulator." }
    return ($saemsMatch -split '\s+')[0]
}

function Invoke-SaemsFlutter([string[]]$saemsArguments) {
    Push-Location $saemsApp
    try {
        & $saemsFlutter @saemsArguments
        if ($LASTEXITCODE -ne 0) { throw "Flutter failed with exit code $LASTEXITCODE" }
    } finally { Pop-Location }
}

$saemsDefines = @(
    '--dart-define=ENABLE_MOCK_MODE=' + ($(if ($Mock) { 'true' } else { 'false' })),
    '--dart-define=API_BASE_URL=https://admin.tailb1f0ba.ts.net',
    '--dart-define=DEFAULT_DEVICE_ID=farm-01'
)

Push-Location $saemsApp
try {
    & $saemsFlutter pub get
    if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed.' }
} finally { Pop-Location }

if ($Action -eq 'Build') {
    Invoke-SaemsFlutter (@('build', 'apk', '--debug') + $saemsDefines)
    Write-Host 'APP BUILD OK: mobile/saems_app/build/app/outputs/flutter-apk/app-debug.apk'
    exit 0
}

$saemsSerial = Resolve-SaemsSerial
if ($Action -eq 'Install') {
    Invoke-SaemsFlutter (@('build', 'apk', '--debug') + $saemsDefines)
    & $saemsAdb -s $saemsSerial install -r (Join-Path $saemsApp 'build\app\outputs\flutter-apk\app-debug.apk')
    if ($LASTEXITCODE -ne 0) { throw 'APK install failed.' }
    Write-Host "APP INSTALL OK: $saemsSerial"
    exit 0
}

Write-Host "Running real app on $Target ($saemsSerial)."
Write-Host 'Use the emulator/phone screen for app actions; keep this terminal open for Flutter logs.'
Write-Host 'Press q in this terminal only when you want to stop the app.'
Invoke-SaemsFlutter (@('run', '--no-pub', '-d', $saemsSerial) + $saemsDefines)
