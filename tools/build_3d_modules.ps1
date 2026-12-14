<#
.SYNOPSIS
    GLB-safe multi-biome 3D module verification and optional Blender 5.3 -> Godot 4.7.2 build pipeline (SPEC-24/25).

.DESCRIPTION
    By default (verify-only mode), preserves all existing .glb files untouched and runs:
      1. Godot headless --import
      2. validate_3d_modules.gd -- --biome <Biome> (3D Model Contract validator)
      3. test_runner.gd (full headless unit/integration test suite, unless -SkipTests)
      4. validate_localization.py (localization & master data integrity)

    Pass -Biome <name> (default: "forest") to target res://assets/models/<name>/.
    Pass -RebuildBase to explicitly regenerate base procedural GLB modules via Blender 5.3 (forest: 8 modules, dungeon: 5 modules).
    Pass -NormalizeRaw to normalize raw GLB assets from tools/blender/raw into assets/models/<Biome>.
    When both -RebuildBase and -NormalizeRaw are specified, RebuildBase runs first so raw/ assets win.

.EXAMPLE
    powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1
    powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon -RebuildBase
    powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon
    powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -RebuildBase
    powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome forest -NormalizeRaw -SkipTests
    powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -RebuildBase -NormalizeRaw
#>
[CmdletBinding()]
param(
    [string]$Biome = "forest",
    [string]$BlenderExe = "",
    [string]$GodotExe = "",
    [string]$PythonExe = "python",
    [switch]$RebuildBase,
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
$BiomeName = $Biome.Trim().Trim('/', '\')
if ([string]::IsNullOrWhiteSpace($BiomeName)) {
    $BiomeName = "forest"
}
$NeedsBlender = $RebuildBase.IsPresent -or $NormalizeRaw.IsPresent
$ResolvedBlender = ""
if ($NeedsBlender) {
    $ResolvedBlender = Resolve-BlenderExecutable -CliPath $BlenderExe
}
$ResolvedGodot = Resolve-GodotExecutable -CliPath $GodotExe

Write-Host "=== SPEC-24/25/26 3D Module Verification & Build Pipeline ===" -ForegroundColor Cyan
Write-Host "Project Root : $ProjectRoot"
Write-Host "Biome        : $BiomeName"
if ($NeedsBlender) {
    Write-Host "Blender      : $ResolvedBlender"
} else {
    Write-Host "Mode         : Verify-Only (default, existing .glb files are NOT modified)" -ForegroundColor Green
}
Write-Host "Godot        : $ResolvedGodot"

# Optional A: Rebuild base procedural GLB modules via Blender 5.3 CLI
if ($RebuildBase) {
    $BuildScript = ""
    if ($BiomeName -eq "forest") {
        $BuildScript = Join-Path $ProjectRoot "tools\blender\build_forest_modules.py"
    } elseif ($BiomeName -eq "dungeon") {
        $BuildScript = Join-Path $ProjectRoot "tools\blender\build_dungeon_modules.py"
    }

    if (-not [string]::IsNullOrWhiteSpace($BuildScript)) {
        Write-Host ""
        Write-Host "[WARN] Rebuilding base procedural GLBs for biome '$BiomeName'..." -ForegroundColor Yellow
        & $ResolvedBlender -b --factory-startup -P $BuildScript
        if ($LASTEXITCODE -ne 0) {
            Write-Host "[ERROR] Blender $(Split-Path -Leaf $BuildScript) failed (exit=$LASTEXITCODE)." -ForegroundColor Red
            exit $LASTEXITCODE
        }
    } else {
        Write-Host ""
        Write-Host "[WARN] No base procedural builder script registered for biome '$BiomeName'; skipping RebuildBase." -ForegroundColor Yellow
    }
}

# Optional B: Normalize raw GLB replacements from tools/blender/raw (runs after RebuildBase so raw/ wins)
if ($NormalizeRaw) {
    Write-Host ""
    $RawInput = Join-Path $ProjectRoot "tools\blender\raw"
    $BiomeRawInput = Join-Path $RawInput $BiomeName
    if (($BiomeName -ne "forest") -and (Test-Path -LiteralPath $BiomeRawInput -PathType Container)) {
        $RawInput = $BiomeRawInput
    }
    $BiomeModelOutput = Join-Path $ProjectRoot "assets\models\$BiomeName"
    Write-Host "[NormalizeRaw] Normalizing raw GLBs from '$RawInput' -> '$BiomeModelOutput'..." -ForegroundColor Cyan
    $NormScript = Join-Path $ProjectRoot "tools\blender\normalize_raw_glb.py"
    & $ResolvedBlender -b --factory-startup -P $NormScript -- --input $RawInput --output $BiomeModelOutput
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[ERROR] Blender normalize_raw_glb.py failed (exit=$LASTEXITCODE)." -ForegroundColor Red
        exit $LASTEXITCODE
    }
}

# 1. Headless Godot resource import
Write-Host ""
Write-Host "[1/4] Running Godot headless import..." -ForegroundColor Cyan
& $ResolvedGodot --headless --path $ProjectRoot --import
if ($LASTEXITCODE -ne 0) {
    Write-Host "[ERROR] Godot --import failed (exit=$LASTEXITCODE)." -ForegroundColor Red
    exit $LASTEXITCODE
}

# 2. Validate all 3D module contracts (dimensions, protrusion, branches, UV, materials)
Write-Host ""
Write-Host "[2/4] Running 3D module contract validator (validate_3d_modules.gd --biome $BiomeName)..." -ForegroundColor Cyan
& $ResolvedGodot --headless --path $ProjectRoot --script res://tools/validate_3d_modules.gd -- --biome $BiomeName
if ($LASTEXITCODE -ne 0) {
    Write-Host "[ERROR] validate_3d_modules.gd failed (exit=$LASTEXITCODE)." -ForegroundColor Red
    exit $LASTEXITCODE
}

# 3. Run full headless test suite
if (-not $SkipTests) {
    Write-Host ""
    Write-Host "[3/4] Running full headless test runner (test_runner.gd)..." -ForegroundColor Cyan
    & $ResolvedGodot --headless --path $ProjectRoot --script res://scripts/tests/test_runner.gd
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[ERROR] test_runner.gd failed (exit=$LASTEXITCODE)." -ForegroundColor Red
        exit $LASTEXITCODE
    }
} else {
    Write-Host ""
    Write-Host "[SKIP] test_runner.gd skipped (-SkipTests)." -ForegroundColor Yellow
}

# 4. Localization integrity check
Write-Host ""
Write-Host "[4/4] Running localization validator (validate_localization.py)..." -ForegroundColor Cyan
$LocScript = Join-Path $ProjectRoot "tools\validate_localization.py"
& $PythonExe $LocScript
if ($LASTEXITCODE -ne 0) {
    Write-Host "[ERROR] validate_localization.py failed (exit=$LASTEXITCODE)." -ForegroundColor Red
    exit $LASTEXITCODE
}

Write-Host ""
Write-Host "=== SPEC-24/25/26 3D Module Pipeline Completed Successfully ===" -ForegroundColor Green
exit 0
