<#
.SYNOPSIS
    One-click Blender 5.3 -> Godot 4.7.2 forest 3D module generation and verification pipeline (SPEC-22).

.DESCRIPTION
    Resolves Blender 5.3 and Godot 4.7.2 executables, generates the 8 forest biome GLB modules,
    optionally normalizes raw GLB assets from tools/blender/raw, imports resources in Godot headless,
    validates all 3D module contracts, runs the full headless test suite, and verifies localization.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1
    powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -NormalizeRaw -SkipTests
#>
[CmdletBinding()]
param(
    [string]$BlenderExe = "",
    [string]$GodotExe = "",
    [string]$PythonExe = "python",
    [switch]$NormalizeRaw,
    [switch]$SkipTests
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Resolve-BlenderExecutable {
    param([string]$CliPath)

    if (-not [string]::IsNullOrWhiteSpace($CliPath)) {
        if (Test-Path -LiteralPath $CliPath -PathType Leaf) {
            return (Resolve-Path -LiteralPath $CliPath).Path
        }
        $cmd = Get-Command $CliPath -ErrorAction SilentlyContinue
        if ($null -ne $cmd) { return $cmd.Source }
        Write-Error "Specified -BlenderExe not found: '$CliPath'"
        exit 1
    }

    if (-not [string]::IsNullOrWhiteSpace($env:BLENDER_EXE)) {
        if (Test-Path -LiteralPath $env:BLENDER_EXE -PathType Leaf) {
            return (Resolve-Path -LiteralPath $env:BLENDER_EXE).Path
        }
        $cmd = Get-Command $env:BLENDER_EXE -ErrorAction SilentlyContinue
        if ($null -ne $cmd) { return $cmd.Source }
    }

    $defaultBlender = "D:\Blender Foundation\Blender 5.3\blender.exe"
    if (Test-Path -LiteralPath $defaultBlender -PathType Leaf) {
        return $defaultBlender
    }

    $pathCmd = Get-Command "blender" -ErrorAction SilentlyContinue
    if ($null -ne $pathCmd) {
        return $pathCmd.Source
    }

    Write-Error "Blender 5.3 executable not found. Pass -BlenderExe, set BLENDER_EXE, install to '$defaultBlender', or add 'blender' to PATH."
    exit 1
}

function Resolve-GodotExecutable {
    param([string]$CliPath)

    if (-not [string]::IsNullOrWhiteSpace($CliPath)) {
        if (Test-Path -LiteralPath $CliPath -PathType Leaf) {
            return (Resolve-Path -LiteralPath $CliPath).Path
        }
        $cmd = Get-Command $CliPath -ErrorAction SilentlyContinue
        if ($null -ne $cmd) { return $cmd.Source }
        Write-Error "Specified -GodotExe not found: '$CliPath'"
        exit 1
    }

    if (-not [string]::IsNullOrWhiteSpace($env:GODOT_EXE)) {
        if (Test-Path -LiteralPath $env:GODOT_EXE -PathType Leaf) {
            return (Resolve-Path -LiteralPath $env:GODOT_EXE).Path
        }
    }

    foreach ($cand in @(
        "D:\Godot\Godot_v4.7.2-stable_win64_console.exe",
        "D:\Godot\godot.exe",
        "godot"
    )) {
        if (Test-Path -LiteralPath $cand -PathType Leaf) {
            return $cand
        }
        $cmd = Get-Command $cand -ErrorAction SilentlyContinue
        if ($null -ne $cmd) {
            return $cmd.Source
        }
    }

    Write-Error "Godot 4.7.2 executable not found. Pass -GodotExe, set GODOT_EXE, or add 'godot' to PATH."
    exit 1
}

$ProjectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path
$ResolvedBlender = Resolve-BlenderExecutable -CliPath $BlenderExe
$ResolvedGodot = Resolve-GodotExecutable -CliPath $GodotExe

Write-Host "=== SPEC-22 Forest 3D Module Build & Verification Pipeline ===" -ForegroundColor Cyan
Write-Host "Project Root : $ProjectRoot"
Write-Host "Blender      : $ResolvedBlender"
Write-Host "Godot        : $ResolvedGodot"

# 1. Generate 8 forest GLB modules via Blender 5.3 CLI
Write-Host ""
Write-Host "[1/5] Generating 8 forest 3D modules via Blender 5.3 CLI..." -ForegroundColor Cyan
$BuildScript = Join-Path $ProjectRoot "tools\blender\build_forest_modules.py"
& $ResolvedBlender -b --factory-startup -P $BuildScript
if ($LASTEXITCODE -ne 0) {
    Write-Host "[ERROR] Blender build_forest_modules.py failed (exit=$LASTEXITCODE)." -ForegroundColor Red
    exit $LASTEXITCODE
}

if ($NormalizeRaw) {
    Write-Host ""
    Write-Host "[1b] Normalizing raw GLBs from tools/blender/raw..." -ForegroundColor Cyan
    $NormScript = Join-Path $ProjectRoot "tools\blender\normalize_raw_glb.py"
    & $ResolvedBlender -b --factory-startup -P $NormScript -- --input (Join-Path $ProjectRoot "tools\blender\raw") --output (Join-Path $ProjectRoot "assets\models\forest")
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[ERROR] Blender normalize_raw_glb.py failed (exit=$LASTEXITCODE)." -ForegroundColor Red
        exit $LASTEXITCODE
    }
}

# 2. Headless Godot resource import
Write-Host ""
Write-Host "[2/5] Running Godot headless import..." -ForegroundColor Cyan
& $ResolvedGodot --headless --path $ProjectRoot --import
if ($LASTEXITCODE -ne 0) {
    Write-Host "[ERROR] Godot --import failed (exit=$LASTEXITCODE)." -ForegroundColor Red
    exit $LASTEXITCODE
}

# 3. Validate all 3D module contracts (dimensions, protrusion, branches, UV, materials)
Write-Host ""
Write-Host "[3/5] Running 3D module contract validator (validate_3d_modules.gd)..." -ForegroundColor Cyan
& $ResolvedGodot --headless --path $ProjectRoot --script res://tools/validate_3d_modules.gd
if ($LASTEXITCODE -ne 0) {
    Write-Host "[ERROR] validate_3d_modules.gd failed (exit=$LASTEXITCODE)." -ForegroundColor Red
    exit $LASTEXITCODE
}

# 4. Run full headless test suite
if (-not $SkipTests) {
    Write-Host ""
    Write-Host "[4/5] Running full headless test runner (test_runner.gd)..." -ForegroundColor Cyan
    & $ResolvedGodot --headless --path $ProjectRoot --script res://scripts/tests/test_runner.gd
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[ERROR] test_runner.gd failed (exit=$LASTEXITCODE)." -ForegroundColor Red
        exit $LASTEXITCODE
    }
} else {
    Write-Host ""
    Write-Host "[SKIP] test_runner.gd skipped (-SkipTests)." -ForegroundColor Yellow
}

# 5. Localization integrity check
Write-Host ""
Write-Host "[5/5] Running localization validator (validate_localization.py)..." -ForegroundColor Cyan
$LocScript = Join-Path $ProjectRoot "tools\validate_localization.py"
& $PythonExe $LocScript
if ($LASTEXITCODE -ne 0) {
    Write-Host "[ERROR] validate_localization.py failed (exit=$LASTEXITCODE)." -ForegroundColor Red
    exit $LASTEXITCODE
}

Write-Host ""
Write-Host "=== SPEC-22 3D Module Pipeline Completed Successfully ===" -ForegroundColor Green
exit 0
