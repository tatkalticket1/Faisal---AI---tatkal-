$ErrorActionPreference = 'Stop'
Set-Location (Join-Path $PSScriptRoot '..')
if (-not (Get-Command flutter -ErrorAction SilentlyContinue)) { throw 'Flutter SDK is required and must be on PATH.' }
flutter config --enable-windows-desktop
if ($LASTEXITCODE -ne 0) { throw 'Could not enable Windows desktop.' }
flutter create --platforms=windows .
if ($LASTEXITCODE -ne 0) { throw 'Could not generate Windows platform files.' }
flutter pub get
if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed.' }
flutter build windows --release
if ($LASTEXITCODE -ne 0) { throw 'Windows build failed. Install Visual Studio Desktop development with C++ workload.' }
$release = Join-Path (Get-Location) 'build\windows\x64\runner\Release'
$zip = Join-Path (Get-Location) 'faisal-ai-tatkal-windows.zip'
Compress-Archive -Path (Join-Path $release '*') -DestinationPath $zip -Force
Write-Host "Windows app folder: $release"
Write-Host "Portable package: $zip"
