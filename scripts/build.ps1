# Builds every Flutter target the host OS can build (P16). Pass the HTTPS API for release builds:
#   ./scripts/build.ps1 -ApiUrl https://api.example.tn            (release)
#   ./scripts/build.ps1                                            (debug, http://localhost:8080)
# iOS/macOS need a Mac, Linux needs Linux, Windows needs Windows with Developer Mode on (plugin symlinks).
param([string]$ApiUrl = '')
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Push-Location "$root/app"
$mode = if ($ApiUrl) { @('--release', "--dart-define=API_BASE_URL=$ApiUrl") } else { @('--debug') }
$targets = @('web', 'apk')
if ($IsWindows -or $env:OS -eq 'Windows_NT') { $targets += 'windows' }
if ($IsMacOS) { $targets += @('macos', 'ios --no-codesign') }
if ($IsLinux) { $targets += 'linux' }
$results = @{}
foreach ($t in $targets) {
  $cmd = @('build') + $t.Split(' ') + $(if ($t -eq 'web') { $mode | Where-Object { $_ -ne '--debug' } } else { $mode })
  & flutter @cmd
  $results[$t] = if ($LASTEXITCODE -eq 0) { 'OK' } else { "FAILED ($LASTEXITCODE)" }
}
Pop-Location
$results.GetEnumerator() | Sort-Object Name | Format-Table -AutoSize
if ($results.Values -match 'FAILED') { exit 1 }
