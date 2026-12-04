# Standalone Task: Windows Release Build Pipeline & Debug Bar Lock

> **작업 구분**: 스펙 넘버(`SPEC-XX`)를 부여하지 않는 **단독 빌드/배포 인프라 작업** (기존 `SPEC-15` 완료 베이스라인 위에 적용)

## 1. Scope, Prerequisites & Non-Goals

### 1.1 Scope
- Add a reproducible **Windows Desktop (`x86_64`)** export preset (`res://export_presets.cfg`) tailored for the Godot 4.7.2 Forward+ D3D12 data-driven project structure.
- Add a Windows PowerShell build script (`res://tools/build_windows.ps1`) that runs pre-build verification (`test_runner.gd`, `validate_localization.py`), executes headless export via the Godot 4.7.2 editor binary, validates output artifacts, and optionally packages a distributable `.zip` archive.
- Guard the Town `P`-key debug bar in `res://scripts/town/town_ui.gd` so it is **only accessible in debug/editor builds** (`OS.is_debug_build()`) and completely disabled in release exports.
- Update `res://.gitignore` to exclude local build outputs (`build/`).

### 1.2 Prerequisites (Current Baseline — Through SPEC-15)
- Project state is clean through **SPEC-15**:
  - `godot --headless --path . --script res://scripts/tests/test_runner.gd`: **750 / 750** assertions (60 suites)
  - `python tools/validate_localization.py`: **477 string keys** across 7 CSV files, 1 dialog file, and **12 master JSON files** (including `vfx.json`)
  - `SPEC-07.8.1` regression: **56 / 56**
- Godot 4.7.2 editor binary is available in `PATH` as `godot` (or passed via `-GodotExe` parameter to `build_windows.ps1`).
- Godot 4.7.2 official export templates are installed locally via **Editor -> Manage Export Templates** (stored under `%APPDATA%\Godot\export_templates\4.7.2.stable\`).

### 1.3 Explicit Non-Goals
- Do **not** assign a `SPEC-XX` number, create a `docs/SPEC_XX_LOG.md` file, or advance the spec milestone counter.
- Do **not** configure code signing certificates, Steam/itch.io uploaders, or GitHub Actions CI workflows in this task.
- Do **not** build custom Godot engine export templates from C++ source or enable PCK encryption (`encrypt_pck = false`).
- Do **not** add new Autoloads, change `1280 × 720` viewport layout, touch `TODO(VFX-CLEANUP)` items from SPEC-15, or modify `user://save.json` / `user://settings.json` schemas.
- Do **not** add a new UI screen or in-game settings menu for export/build options.

---

## 2. File Change Table

| Path | Action | Role |
| :--- | :--- | :--- |
| `res://export_presets.cfg` | New | Windows Desktop (`x86_64`) export preset with `*.json, *.csv` include filters, dev-file exclude filters, `embed_pck=true`, and D3D12 auto-export |
| `res://tools/build_windows.ps1` | New | Automated pre-flight test, headless Godot CLI release/debug build, artifact verification, and ZIP packaging script |
| `res://scripts/town/town_ui.gd` | Modify | Lock `P`-key debug bar behind `OS.is_debug_build()` (via injectable helper for headless unit testing) while preserving existing guards |
| `res://scripts/tests/test_runner.gd` | Modify | Add a standalone Windows build pipeline test suite verifying release-mode debug bar lock, `export_presets.cfg` filters, `build_windows.ps1`, and `.gitignore` |
| `res://.gitignore` | Modify | Ignore `build/` output directory so `.exe` / `.dll` / `.zip` artifacts are never committed |
| `res://docs/PROJECT_CONTEXT.md` | Modify | Add a brief standalone build/release tool note (no SPEC milestone number) and update the `test_runner.gd` assertion count |

---

## 3. Windows Export Preset (`res://export_presets.cfg`)

Create `res://export_presets.cfg` at the repository root with a single `Windows Desktop` preset (`[preset.0]`) following [Godot 4 Windows export conventions](https://docs.godotengine.org/ko/4.x/tutorials/export/exporting_for_windows.html).

### 3.1 Required Configuration Rules
- **Non-Resource Include Filter (`include_filter`)**: Must include `*.json, *.csv` so `DataDB` can load all **12 master tables** (`res://data/master/*.json`, including `vfx.json`) and hybrid dialogs (`res://data/dialogs/*.json`), and localization CSVs remain available.
- **Dev Asset Exclude Filter (`exclude_filter`)**: Exclude `docs/*, tools/*, scripts/tests/*, vfx/VFXPreview.tscn, vfx/vfx_preview.gd` to keep development specs, Python validators, headless test runners, and preview scenes out of the shipped package.
- **Rendering & Binary Format**:
  - `binary_format/architecture="x86_64"`
  - `binary_format/embed_pck=true` (supported up to ~3.89 GB combined size per [Godot Windows export docs](https://docs.godotengine.org/ko/4.x/tutorials/export/exporting_for_windows.html))
  - `debug/export_console_wrapper=1` (console wrapper emitted for debug builds only, suppressed in release builds)
  - `application/export_d3d12=0` (`Auto` — packages D3D12 Agility SDK DLLs automatically when Forward+ D3D12 is active)
  - `application/d3d12_agility_sdk_multiarch=true`
- **No Secrets Committed**: Leave `codesign/enable=false` and all credential/password fields empty.

### 3.2 Exact File Template

```ini
[preset.0]

name="Windows Desktop"
platform="Windows Desktop"
runnable=true
advanced_options=false
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter="*.json, *.csv"
exclude_filter="docs/*, tools/*, scripts/tests/*, vfx/VFXPreview.tscn, vfx/vfx_preview.gd"
export_path="build/windows/dungeon_crawler.exe"
patches=PackedStringArray()
encryption_include_filters=""
encryption_exclude_filters=""
seed=0
encrypt_pck=false
encrypt_directory=false
script_export_mode=2

[preset.0.options]

custom_template/debug=""
custom_template/release=""
debug/export_console_wrapper=1
binary_format/embed_pck=true
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
shader_baker/enabled=false
binary_format/architecture="x86_64"
codesign/enable=false
codesign/timestamp=true
codesign/timestamp_server_url=""
codesign/digest_algorithm=1
codesign/description=""
codesign/custom_options=PackedStringArray()
application/modify_resources=true
application/icon=""
application/console_wrapper_icon=""
application/icon_interpolation=4
application/file_version=""
application/product_version=""
application/company_name=""
application/product_name="Dungeon Crawler"
application/file_description="First-Person 3D Grid Dungeon Crawler RPG"
application/copyright=""
application/trademarks=""
application/export_angle=0
application/export_d3d12=0
application/d3d12_agility_sdk_multiarch=true
ssh_remote_deploy/enabled=false
```

---

## 4. Windows Build Script (`res://tools/build_windows.ps1`)

Create a PowerShell script runnable from the repository root (`pwsh -File tools/build_windows.ps1` or Windows PowerShell 5.1) using Godot's [headless CLI export flags](https://docs.godotengine.org/en/4.4/tutorials/editor/command_line_tutorial.html) and [project export workflow](https://docs.godotengine.org/en/4.6/tutorials/export/exporting_projects.html).

### 4.1 Parameters

| Parameter | Type | Default | Description |
| :--- | :--- | :--- | :--- |
| `-Mode` | `string` (`release` \| `debug`) | `"release"` | Selects `--export-release` vs `--export-debug` |
| `-GodotExe` | `string` | `"godot"` | Path or command name for the Godot 4.7.2 editor executable |
| `-PythonExe` | `string` | `"python"` | Path or command name for Python 3 (for `validate_localization.py`) |
| `-OutputDir` | `string` | `"build/windows"` | Output directory relative to project root |
| `-ExeName` | `string` | `"dungeon_crawler.exe"` | Output executable filename |
| `-SkipTests` | `switch` | `$false` | Skip pre-build `test_runner.gd` and `validate_localization.py` (for rapid local iteration only) |
| `-Zip` | `switch` | `$false` | Compress the entire `$OutputDir` (including any D3D12 DLLs) into `build/dungeon_crawler_windows_<mode>.zip` |

### 4.2 Execution Pipeline
1. **Strict Error Handling**: Set `$ErrorActionPreference = "Stop"` and resolve `$ProjectRoot` from `$PSScriptRoot/..`.
2. **Pre-Flight Checks** (unless `-SkipTests` is set):
   - Run `& $GodotExe --headless --path $ProjectRoot --script res://scripts/tests/test_runner.gd` and abort on non-zero exit code.
   - Run `& $PythonExe "$ProjectRoot/tools/validate_localization.py"` and abort on non-zero exit code.
3. **Prepare Output Directory**:
   - Create `$OutputDir` if missing.
   - Remove stale `$ExePath` (and stale `.pck` if present) before exporting so a silent export failure cannot be masked by an old binary.
4. **Run Headless Export**:
   - Select flag: `--export-release` when `$Mode -eq "release"`, else `--export-debug`.
   - Execute:
     ```powershell
     & $GodotExe --headless --path $ProjectRoot $ExportFlag "Windows Desktop" $ExePath
     ```
   - Abort on non-zero `$LASTEXITCODE`.
5. **Post-Build Artifact Verification**:
   - Confirm `$ExePath` exists and file size is greater than `10 MB` (sanity check that the binary + embedded PCK actually wrote).
   - List all generated files in `$OutputDir` (including any D3D12 Agility SDK DLLs) with sizes.
6. **Optional Distribution ZIP (`-Zip`)**:
   - Package **all contents** of `$OutputDir` (not just the `.exe`, so D3D12 DLLs are preserved) into `build/dungeon_crawler_windows_$Mode.zip` using `Compress-Archive -Force`.

---

## 5. Release-Build Debug Bar Lock (`res://scripts/town/town_ui.gd`)

### 5.1 Current Behavior
- Pressing `P` in `TownUI` toggles the Town Debug Bar (with `set_input_as_handled()` + early return to prevent `WASD` conflict, already blocked during active `ModalPopup` and `GameState.is_transitioning`).

### 5.2 Required Change
- Introduce a small helper method on `TownUI` so release gating is cleanly testable without needing to recompile the engine:
  ```gdscript
  var _debug_bar_allowed_override: Variant = null

  func is_debug_bar_enabled() -> bool:
      if _debug_bar_allowed_override != null:
          return bool(_debug_bar_allowed_override)
      return OS.is_debug_build()
  ```
- In `_ready()` (or debug bar initialization): if `not is_debug_bar_enabled()`, ensure the debug bar node stays `visible = false` and `process_mode = PROCESS_MODE_DISABLED`.
- In `_unhandled_input()` / `_input()` where `KEY_P` is handled:
  - Check `if not is_debug_bar_enabled(): return` **before** toggling visibility or calling `set_input_as_handled()`.
  - Keep all existing guards intact (`GameState.is_transitioning`, active `ModalPopup`, `Enter`/`Space` unified UI controls).
- Do **not** alter `TownUI` layout (`1280 × 720`), `PartyBarUI`, `StandingPortraitUI`, `MenuStyleHelper`, or `TOWN_CONFIG`.

---

## 6. `.gitignore` Update

Append the following block to `res://.gitignore` (avoid duplicating if already present):

```gitignore
# Build outputs
build/
```

Note: Do **not** add `export_presets.cfg` to `.gitignore` — it contains no secrets and must be committed so CLI builds work reproducibly across machines. Ensure `.godot/` remains ignored (secrets such as `export_credentials.cfg` live inside `.godot/`).

---

## 7. Edge Cases & Verification Guardrails

- **Missing Export Templates**: If `godot --headless --export-release` fails because 4.7.2 export templates are not installed, `build_windows.ps1` must exit with a non-zero code and print a clear hint pointing to **Editor -> Manage Export Templates**.
- **Runtime Data Integrity in Exported `.exe`**: After building, run `build/windows/dungeon_crawler.exe` from a directory **outside** the repository (e.g., `C:\Temp\dungeon_crawler_test\`) to verify:
  - `DataDB.validate_all()` loads all **12 master JSON files** (including `vfx.json`) from the embedded `.pck` with zero errors.
  - `LocalizationManager` loads `ko`/`en` translations cleanly and persists `user://settings.json`.
  - `TownUI` ignores `P` key in release build (`--export-release`) and still opens the debug bar in debug build (`--export-debug`).
  - `SaveManager` writes/reads `user://save.json` (including `audio_settings`) cleanly.
  - Indoor dungeon (`Floor 1–2`), outdoor forest (`Floor 3`), 4-stage combat with spell/attack VFX, diamond transitions, and BGM/SFX all function without missing-resource errors.

---

## 8. Acceptance Criteria & Completion Protocol

### 8.1 Automated Tests (`test_runner.gd`)
Add a standalone test suite (e.g., `test_windows_release_build_pipeline`) in `res://scripts/tests/test_runner.gd` verifying:
1. `res://export_presets.cfg` exists and parses cleanly via `ConfigFile`.
2. `[preset.0]` has `name == "Windows Desktop"`, `platform == "Windows Desktop"`, `include_filter` containing both `*.json` and `*.csv`, `exclude_filter` containing `docs/*` and `scripts/tests/*`, and `binary_format/embed_pck == true` and `binary_format/architecture == "x86_64"`.
3. `TownUI.is_debug_bar_enabled()` returns `false` when `_debug_bar_allowed_override = false` and `true` when `_debug_bar_allowed_override = true`, and debug bar toggle is blocked when disabled.
4. `res://tools/build_windows.ps1` exists and is non-empty.
5. `res://.gitignore` contains `build/`.

### 8.2 Verification Commands
Run and confirm all pass with zero regressions:
1. `godot --headless --path . --script res://scripts/tests/test_runner.gd` (all prior **750 assertions / 60 suites** + new standalone build-pipeline assertions pass)
2. `python tools/validate_localization.py` (all **477 keys across 7 CSVs, 1 dialog, and 12 master JSONs** pass)
3. If Godot 4.7.2 export templates are installed on the machine: `pwsh -File tools/build_windows.ps1 -Mode release -Zip` succeeds and outputs `build/windows/dungeon_crawler.exe` and `build/dungeon_crawler_windows_release.zip`.

### 8.3 Post-Implementation Documentation
- Do **not** create a `SPEC_XX_LOG.md` file.
- Update `res://docs/PROJECT_CONTEXT.md` concisely to note the standalone Windows build pipeline (`export_presets.cfg`, `tools/build_windows.ps1`, release debug-bar lock) and the updated `test_runner.gd` assertion count, leaving the next spec number (`SPEC-16`) untouched.
