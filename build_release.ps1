# Automated version-bumping & permanently-signed release APK builder
$ErrorActionPreference = "Stop"

$ProjectRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Set-Location $ProjectRoot

$KeystorePath = Join-Path $ProjectRoot "android\app\upload-keystore.jks"
$KeyPropsPath = Join-Path $ProjectRoot "android\key.properties"
if (-not (Test-Path $KeystorePath)) {
    throw "Missing release keystore at $KeystorePath. Aborting so signature is never accidentally changed."
}
if (-not (Test-Path $KeyPropsPath)) {
    throw "Missing signing config at $KeyPropsPath."
}

$PubspecPath = Join-Path $ProjectRoot "pubspec.yaml"
$PubspecRaw = Get-Content -Path $PubspecPath -Raw
$VersionPattern = '(?m)^version:[ \t]*(\d+)\.(\d+)\.(\d+)\+(\d+)(?=\r?$)'
$Match = [regex]::Match($PubspecRaw, $VersionPattern)
if (-not $Match.Success) {
    throw "Could not find a 'version: X.Y.Z+N' line in pubspec.yaml."
}

$Major = [int]$Match.Groups[1].Value
$Minor = [int]$Match.Groups[2].Value
$Patch = [int]$Match.Groups[3].Value
$BuildNum = [int]$Match.Groups[4].Value

$OldVersion = "$Major.$Minor.$Patch+$BuildNum"
$NewPatch = $Patch + 1
$NewBuildNum = $BuildNum + 1
$NewVersion = "$Major.$Minor.$NewPatch+$NewBuildNum"

$UpdatedPubspec = [regex]::Replace(
    $PubspecRaw,
    $VersionPattern,
    "version: $NewVersion",
    1
)
[System.IO.File]::WriteAllText(
    $PubspecPath,
    $UpdatedPubspec,
    [System.Text.UTF8Encoding]::new($false)
)
Write-Host "Version bumped: $OldVersion -> $NewVersion" -ForegroundColor Cyan

# Resolve Flutter CLI cleanly (PATH or standard local install)
$FlutterCmd = Get-Command flutter -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Source -First 1
if (-not $FlutterCmd -and (Test-Path "I:\flutter\bin\flutter.bat")) {
    $FlutterCmd = "I:\flutter\bin\flutter.bat"
}
if (-not $FlutterCmd) {
    throw "Flutter CLI not found on PATH or I:\flutter\bin\flutter.bat."
}

$BuildArgs = @("build", "apk", "--release")
if (Test-Path (Join-Path $ProjectRoot "env.json")) {
    $BuildArgs += "--dart-define-from-file=env.json"
}

Write-Host "Running: $FlutterCmd $($BuildArgs -join ' ')" -ForegroundColor Yellow
& $FlutterCmd @BuildArgs
if ($LASTEXITCODE -ne 0) {
    # Roll back pubspec version bump if the build fails
    [System.IO.File]::WriteAllText(
        $PubspecPath,
        $PubspecRaw,
        [System.Text.UTF8Encoding]::new($false)
    )
    throw "Flutter APK build failed with exit code $LASTEXITCODE. Reverted pubspec.yaml to $OldVersion."
}

$DefaultApk = Join-Path $ProjectRoot "build\app\outputs\flutter-apk\app-release.apk"
if (-not (Test-Path $DefaultApk)) {
    throw "Expected APK not found at $DefaultApk."
}

$TaggedApkName = "BBPulse_v$NewVersion.apk"
$TaggedApkPath = Join-Path $ProjectRoot "build\app\outputs\flutter-apk\$TaggedApkName"
Copy-Item -Path $DefaultApk -Destination $TaggedApkPath -Force

Write-Host ""
Write-Host "Signed Release Build Succeeded!" -ForegroundColor Green
Write-Host "New Version : $NewVersion"
Write-Host "APK Path    : $TaggedApkPath"
