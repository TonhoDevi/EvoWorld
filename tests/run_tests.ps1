param(
    [string]$Godot,
    [switch]$Benchmark
)

$ErrorActionPreference = "Stop"

if (-not $Godot) {
    $Godot = "C:\Users\$env:USERNAME\AppData\Local\Programs\Godot\v4.8-stable\Godot_v4.8-stable_win64_console.exe"
}
if (-not (Test-Path -LiteralPath $Godot)) {
    $command = Get-Command godot -ErrorAction SilentlyContinue
    if ($command) {
        $Godot = $command.Source
    }
}
if (-not (Test-Path -LiteralPath $Godot)) {
    Write-Error "Godot executable not found. Pass -Godot C:\path\to\godot_console.exe"
    exit 2
}

$logDir = Join-Path (Get-Location) ".godot"
New-Item -ItemType Directory -Force -Path $logDir | Out-Null
$importOut = Join-Path $logDir "test_runner_import.stdout.log"
$importErr = Join-Path $logDir "test_runner_import.stderr.log"
$testOut = Join-Path $logDir "test_runner.stdout.log"
$testErr = Join-Path $logDir "test_runner.stderr.log"

$failures = 0

& $Godot --headless --path . --import 1>$importOut 2>$importErr
$importExit = $LASTEXITCODE
if ($importExit -ne 0) {
    $failures++
    Write-Host "FAIL: Godot import exited $importExit"
}

$godotArgs = @("--headless", "--path", ".", "--script", "res://tests/test_runner.gd", "--quit")
if ($Benchmark) {
    $godotArgs += @("--", "--benchmark")
}
& $Godot @godotArgs 1>$testOut 2>$testErr
$testExit = $LASTEXITCODE

if ($testExit -ne 0) {
    $failures++
    Write-Host "FAIL: integration runner exited $testExit"
}

$errorPattern = "SCRIPT ERROR:|SHADER ERROR:|Parse Error:|^ERROR:|Failed to load resource:|Failed loading resource:|No loader found for resource:"
$badImport = Select-String -Path @($importOut, $importErr) -Pattern $errorPattern -ErrorAction SilentlyContinue
$badTest = Select-String -Path @($testOut, $testErr) -Pattern $errorPattern -ErrorAction SilentlyContinue
if ($badImport) {
    $failures++
    Write-Host "FAIL: clean stderr/import check found error output"
}
if ($badTest) {
    $failures++
    Write-Host "FAIL: clean stderr/test check found error output"
}

if ($failures -eq 0) {
    Write-Host "PASS: all integration checks, import stderr clean"
} else {
    Get-Content -Path $importOut, $importErr, $testOut, $testErr -ErrorAction SilentlyContinue
}

Remove-Item -Force -ErrorAction SilentlyContinue $importOut, $importErr, $testOut, $testErr

exit $(if ($failures -eq 0) { 0 } else { 1 })
