<#
.SYNOPSIS
    Automated Windows Desktop (x86_64) build and packaging script for Dungeon Crawler (Godot 4.7.2).

.DESCRIPTION
    Runs pre-flight verification (headless test_runner.gd + validate_localization.py),
    executes headless Godot export using the "Windows Desktop" preset in export_presets.cfg,
    validates output artifacts, and optionally creates a distributable ZIP archive.

.EXAMPLE
    pwsh -File tools/build_windows.ps1 -Mode release -Zip
    powershell -ExecutionPolicy Bypass -File tools/build_windows.ps1 -Mode release -GodotExe "D:\Godot\Godot_v4.7.2-stable_win64_console.exe" -Zip
#>
[CmdletBinding()]
param(
    [ValidateSet("release", "debug")]
    [string]$Mode = "release",

    [string]$GodotExe = "godot",

    [string]$PythonExe = "python",

    [string]$OutputDir = "build/windows",

    [string]$ExeName = "dungeon_crawler.exe",

    [switch]$SkipTests,

    [switch]$Zip
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Resolve-Executable {
    param(
        [Parameter(Mandatory = $true)]
        [string]$CommandName,
        [Parameter(Mandatory = $true)]
        [string]$ParamHint
    )

    if (Test-Path -LiteralPath $CommandName -PathType Leaf) {
        return (Resolve-Path -LiteralPath $CommandName).Path
    }

    $cmd = Get-Command $CommandName -ErrorAction SilentlyContinue
    if ($null -ne $cmd) {
        return $cmd.Source
    }

    Write-Error "Executable not found: '$CommandName'. Ensure it is in PATH or pass -$ParamHint <path>."
    exit 1
}

function Format-ByteSize {
    param([long]$Bytes)
    if ($Bytes -ge 1MB) {
        return ("{0:N2} MB" -f ($Bytes / 1MB))
    }
    if ($Bytes -ge 1KB) {
        return ("{0:N1} KB" -f ($Bytes / 1KB))
    }
    return ("{0} B" -f $Bytes)
}

function Write-ExportTemplateHint {
    $tplDir = Join-Path $env:APPDATA "Godot\export_templates\4.7.2.stable"
    Write-Host ""
    Write-Host "[HINT] If export failed due to missing templates, install the official Godot 4.7.2 export templates via:" -ForegroundColor Yellow
    Write-Host "       Godot Editor -> Editor -> Manage Export Templates" -ForegroundColor Yellow
    Write-Host "       Expected directory: $tplDir" -ForegroundColor Yellow
}

$ProjectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path
$PresetFile = Join-Path $ProjectRoot "export_presets.cfg"
if (-not (Test-Path -LiteralPath $PresetFile -PathType Leaf)) {
    Write-Error "Missing export_presets.cfg at: $PresetFile"
    exit 1
}

$ResolvedGodot = Resolve-Executable -CommandName $GodotExe -ParamHint "GodotExe"

Write-Host "=== Dungeon Crawler Windows Build Pipeline ===" -ForegroundColor Cyan
Write-Host "Project Root : $ProjectRoot"
Write-Host "Build Mode   : $Mode"
Write-Host "Godot Binary : $ResolvedGodot"

# 1. Pre-Flight Verification
if (-not $SkipTests) {
    $ResolvedPython = Resolve-Executable -CommandName $PythonExe -ParamHint "PythonExe"

    Write-Host ""
    Write-Host "[1/4] Running headless unit & integration tests (test_runner.gd)..." -ForegroundColor Cyan
    & $ResolvedGodot --headless --path $ProjectRoot --script res://scripts/tests/test_runner.gd
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[ERROR] Headless test_runner.gd failed with exit code $LASTEXITCODE. Aborting build." -ForegroundColor Red
        exit $LASTEXITCODE
    }

    Write-Host ""
    Write-Host "[2/4] Running localization & master data validator (validate_localization.py)..." -ForegroundColor Cyan
    $ValidatorScript = Join-Path $ProjectRoot "tools\validate_localization.py"
    & $ResolvedPython $ValidatorScript
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[ERROR] validate_localization.py failed with exit code $LASTEXITCODE. Aborting build." -ForegroundColor Red
        exit $LASTEXITCODE
    }
} else {
    Write-Host ""
    Write-Host "[SKIP] Pre-flight tests skipped (-SkipTests)." -ForegroundColor Yellow
}

# 2. Prepare Output Directory & Clean Stale Binaries
if ([System.IO.Path]::IsPathRooted($OutputDir)) {
    $ResolvedOutputDir = $OutputDir
} else {
    $ResolvedOutputDir = Join-Path $ProjectRoot $OutputDir
}

if (-not (Test-Path -LiteralPath $ResolvedOutputDir)) {
    New-Item -ItemType Directory -Path $ResolvedOutputDir -Force | Out-Null
}
$ResolvedOutputDir = (Resolve-Path -LiteralPath $ResolvedOutputDir).Path

$ExePath = Join-Path $ResolvedOutputDir $ExeName
$PckPath = [System.IO.Path]::ChangeExtension($ExePath, ".pck")
$ConsoleWrapperPath = [System.IO.Path]::ChangeExtension($ExePath, ".console.exe")

foreach ($stale in @($ExePath, $PckPath, $ConsoleWrapperPath)) {
    if (Test-Path -LiteralPath $stale -PathType Leaf) {
        Remove-Item -LiteralPath $stale -Force
    }
}

# 3. Run Headless Godot Export
$ExportFlag = if ($Mode -eq "release") { "--export-release" } else { "--export-debug" }
Write-Host ""
Write-Host "[3/4] Exporting 'Windows Desktop' ($ExportFlag) -> $ExePath" -ForegroundColor Cyan
& $ResolvedGodot --headless --path $ProjectRoot $ExportFlag "Windows Desktop" $ExePath
$ExportExitCode = $LASTEXITCODE

if ($ExportExitCode -ne 0) {
    Write-Host "[ERROR] Godot export failed with exit code $ExportExitCode." -ForegroundColor Red
    Write-ExportTemplateHint
    exit $ExportExitCode
}

# 4. Post-Build Artifact Verification
Write-Host ""
Write-Host "[4/4] Verifying exported artifacts..." -ForegroundColor Cyan

if (-not (Test-Path -LiteralPath $ExePath -PathType Leaf)) {
    Write-Host "[ERROR] Exported executable was not created at: $ExePath" -ForegroundColor Red
    Write-ExportTemplateHint
    exit 1
}

$ExeItem = Get-Item -LiteralPath $ExePath
$MinExeSizeBytes = 10MB
if ($ExeItem.Length -le $MinExeSizeBytes) {
    Write-Host ("[ERROR] Exported executable is unexpectedly small ({0} <= 10 MB): {1}" -f (Format-ByteSize $ExeItem.Length), $ExePath) -ForegroundColor Red
    Write-ExportTemplateHint
    exit 1
}

Write-Host "Generated artifacts in ${ResolvedOutputDir}:" -ForegroundColor Green
$Artifacts = Get-ChildItem -LiteralPath $ResolvedOutputDir -Recurse -File | Sort-Object FullName
foreach ($file in $Artifacts) {
    $relPath = $file.FullName.Substring($ResolvedOutputDir.Length).TrimStart('\', '/')
    Write-Host ("  - {0,-45} {1,12}" -f $relPath, (Format-ByteSize $file.Length))
}

# 5. Optional Distribution ZIP
if ($Zip) {
    $BuildRoot = Join-Path $ProjectRoot "build"
    if (-not (Test-Path -LiteralPath $BuildRoot)) {
        New-Item -ItemType Directory -Path $BuildRoot -Force | Out-Null
    }
    $ZipPath = Join-Path $BuildRoot ("dungeon_crawler_windows_{0}.zip" -f $Mode)
    if (Test-Path -LiteralPath $ZipPath -PathType Leaf) {
        Remove-Item -LiteralPath $ZipPath -Force
    }

    Write-Host ""
    Write-Host "Packaging distribution archive -> $ZipPath" -ForegroundColor Cyan
    Compress-Archive -Path (Join-Path $ResolvedOutputDir "*") -DestinationPath $ZipPath -Force

    if (-not (Test-Path -LiteralPath $ZipPath -PathType Leaf)) {
        Write-Host "[ERROR] Failed to create ZIP archive at: $ZipPath" -ForegroundColor Red
        exit 1
    }
    $ZipItem = Get-Item -LiteralPath $ZipPath
    Write-Host ("Created ZIP: {0} ({1})" -f $ZipPath, (Format-ByteSize $ZipItem.Length)) -ForegroundColor Green
}

Write-Host ""
Write-Host "=== Windows Build Completed Successfully ($Mode) ===" -ForegroundColor Green
exit 0
