# SPEC-16: Asset-Driven Common UI Kit & Combat Command / Log Unification

## 1. Scope, Prerequisites & Explicit Non-Goals

### 1.1 Prerequisites

* **Baseline**: `SPEC-15` completed (`docs/SPEC_15_LOG.md` — `test_runner.gd`: **750 / 750** assertions across **60 suites**; `SPEC-07.8.1` regression: **56 / 56**; `validate_localization.py`: **477** keys across 7 CSV files, 1 dialog file, and **12 master JSON files** including `vfx.json`).

* **Engine / Viewport**: Godot 4.7.2, GDScript (static typing), `1280 × 720` fixed viewport, `use_pixel_filter = false` (`LINEAR_WITH_MIPMAPS`).

* **Autoload Policy**: `LocalizationManager` remains the **sole Autoload**. All new helpers/formatters are pure `RefCounted` classes or static helpers.

### 1.2 Scope

1. **Asset-Driven Common UI Kit (`Astrolabe & Rhombus` — Flexoki Dark)**:

   * Unify Town/Camp and Combat UI onto one flat, geometric, **100% PNG asset-driven** common kit (45° chamfered corners, diamond nodes, corner brackets, micro-ruler edges, slanted menu ribbons, diamond-cut party portrait cards).

   * Eliminate procedural `_draw()` styling for panels, menu items, party cards, HP bars, and stat pips; bind all shared UI components (`MenuStyleHelper`, `PartyBarUI`, `StatPipPanel`, `ModalPopup`, `DialogUI`, `CombatUI`, `TownUI`, `CampUI`, `AutomapUI` outer bezel) to a single `UIStyleKit` + `res://assets/ui/common/` asset manifest loaded through `AssetRegistry`.

   * Provide clean per-screen override hooks so future UX-specific visual emphasis can swap in bespoke 9-slice assets without touching shared UI scripts.

   * Because final PNG assets will be produced separately and dropped into `res://assets/ui/common/`, every asset slot MUST degrade cleanly to a verified Flexoki Dark `StyleBoxFlat` / `PlaceholderTexture2D` fallback when the PNG is absent (zero runtime errors or headless test crashes).

2. **Combat Command List Cleanup & Remappable Input Actions**:

   * Streamline the visible left combat command menu to the exact 5 character actions only: `공격`, `스킬` (integrates active skills, spells, `숨기`, and `훔치기`; disabled if the actor has zero usable skills/spells; `숨기` and `훔치기` appear inside `스킬` only for characters who own them), `아이템`, `방어`, `도주`.

   * Remove `취소`, `숨기`, `훔치기`, `리피트`, and `자동 공격` from the top-level combat command menu list.

   * Route `취소` (`Space`), `리피트` (`R`), and `자동 공격` (`T`) through named Godot `InputMap` actions (`combat_cancel`, `combat_repeat`, `combat_auto_attack`) so future Input Config can rebind them cleanly, strictly guarding `R` and `T` to `INPUT_PHASE` (`COMMAND` top-level character command timing) only.

3. **Unified Combat Log Formatter (`CombatLogFormatter`)**:

   * Standardize **all** combat action logs (physical attack, skill, spell, item, defend, hide, steal, flee, summon actions, status/buff/debuff results) to a single slash-delimited format:
     `{actor} / {action}[ / {hits} HIT] / {result}[ / {death}]`

   * Skip the `HIT` segment entirely for non-hit actions (heal, buff, defend, flee, etc.).

   * Support full outcome reporting (damage, heal, revive, buff/debuff applied or no effect, status applied/resisted/cleansed, instant death, steal, hide, flee) and append the death segment **only when a target dies**.

### 1.3 Explicit Non-Goals

* **No PNG art generation in this spec**: Do not generate complex raster art inside Antigravity. Wire exact paths under `res://assets/ui/common/` with safe Flexoki Dark fallbacks so user-supplied PNGs hot-swap automatically.

* **No Input Config UI screen yet**: Register remappable `InputMap` actions and dynamic keybind label lookup, but do not add a key-rebinding menu UI in `TOWN_CONFIG` yet.

* **No violation of locked UI/engine contracts**:

  * Do NOT alter `PartyBarUI` fixed geometry (`1240 × 124`, 6 fixed `196 × 112` slots, `null` preserved as `EMPTY` without shifting, current HP number + HP bar + face + name ONLY — never show `MHP`, `Lv`, `EXP`, `BP`, `AC`, or `▼`).

  * Do NOT alter `StandingPortraitUI` placement (`380 × 520`, right-bottom, rendered behind `PartyBarUI` and behind `760 × 450` translucent detail panels).

  * Do NOT change `CanvasLayer` / `WorldEnvironment` Glow layering (`VfxCanvasLayer = 2`, `CombatHudLayer = 10`, `DialogUI = 50`, `ScreenTransition = 120`).

  * Do NOT modify `AutomapUI`'s dynamic 20×20 tile rendering logic (only wrap its outer frame/bezel with the common 9-slice panel asset).

  * Do NOT modify `SPEC-15` VFX data/triggers (`res://data/master/vfx.json`, `spells.json` `vfx_id`, `CombatManager`'s `TODO(VFX-CLEANUP)` temporary basic-attack VFX constants, `spell_vfx_requested`/`direct_vfx_requested` signals, or `CombatUI`'s `play_vfx_by_id()`/`play_vfx_direct()`/`get_vfx_spawn_history()` hooks).

  * Do NOT break `PartyBarUI` slot-card center coordinate lookup used by `SPEC-15` ally VFX spawning (`single_ally` / `all_allies`).

  * Do NOT reintroduce pixel art, legacy MP/`SkillData`, or new Autoloads.

## 2. File Change Table

| Path | Action | Role | 
| ----- | ----- | ----- | 
| `res://scripts/ui/ui_palette.gd` | **New** | Verified Flexoki Dark semantic color constants (100% off-palette-free). | 
| `res://scripts/ui/ui_style_kit.gd` | **New** | Pure `RefCounted` / static factory building `StyleBoxTexture` (9-slice with `TILE` edge stretch), `TextureProgressBar` textures, and safe `StyleBoxFlat` fallbacks via `AssetRegistry`, with per-component override support. | 
| `res://scripts/core/asset_registry.gd` | **Modify** | Add `load_ui_texture(path: String) -> Texture2D` (returns `null` cleanly with warn-once when PNG is not yet present; clear cache in `clear_cache()` while keeping `SPEC-15` `load_vfx_scene()`/`load_vfx_preset()` intact). | 
| `res://scripts/ui/menu_style_helper.gd` | **Modify** | Replace code-drawn `StyleBoxFlat` styling with `UIStyleKit` 9-slice ribbon assets (`menu_ribbon_normal_9slice.png` / `menu_ribbon_focus_9slice.png`) + disabled state styling, shared identically across Combat, Town, and Camp. | 
| `res://scripts/ui/party_bar_ui.gd` | **Modify** | Bind `party_card_active.png`, `party_card_empty.png`, `party_portrait_mask.png` (`CLIP_CHILDREN_ONLY`), and `TextureProgressBar` (`hp_bar_track/fill_ok/fill_low.png`) while strictly preserving `SPEC-09.6` 6-slot layout, current-HP-only rule, and `SPEC-15` ally VFX slot-center coordinate lookup. | 
| `res://scripts/ui/stat_pip_panel.gd` | **Modify** | Replace text/glyph/code pip drawing with `TextureRect` diamond pip sprites (`pip_base/gain/short/empty.png`, `icon_spell_diamond.png`) + fallback. | 
| `res://scripts/ui/modal_popup.gd` | **Modify** | Apply `panel_box_9slice.png` via `UIStyleKit` while preserving `CenterContainer` alignment (`480×200` Notice, `480×220` Confirm) and `#100F0F` translucent dim. | 
| `res://scripts/ui/dialog_ui.gd` | **Modify** | Apply `panel_box_9slice.png` to dialog box and `MenuStyleHelper` ribbon style to dialog choices (`layer = 50`). | 
| `res://scripts/automap_ui.gd` | **Modify** | Wrap outer automap container with `panel_box_9slice.png` (keep internal 20×20 grid drawing intact; apply `UIPalette` Flexoki Dark colors). | 
| `res://scripts/town/town_ui.gd` | **Modify** | Apply `panel_box_9slice.png` / `panel_box_sub_9slice.png` to `760×450` detail panels & `TOWN_CONFIG`; unify left menu via `MenuStyleHelper`. | 
| `res://scripts/ui/camp_ui.gd` | **Modify** | Apply `panel_box_9slice.png` / `panel_box_sub_9slice.png` to camp detail panels; unify left menu via `MenuStyleHelper`. | 
| `res://scripts/combat/combat_input_actions.gd` | **New** | Pure `RefCounted` / static helper defining `combat_cancel`, `combat_repeat`, `combat_auto_attack` `InputMap` actions, default physical keycodes, runtime registration, and dynamic display label lookup (`get_action_key_label()`). | 
| `res://scripts/combat/combat_log_formatter.gd` | **New** | Pure `RefCounted` unified combat log formatter (`format_entry()`, `format_segments()`) handling all action types, optional `HIT` skip, full outcome types, and death-only suffix. | 
| `res://scripts/combat/combat_engine.gd` | **Modify** | Emit structured action result payloads (actor including summons, action key/name, `has_hit_roll`, `hit_count`, `outcomes[]`, `died_target_names[]`) for `CombatLogFormatter`, and verify `hide`/`steal` skill ownership helpers. | 
| `res://scripts/combat/combat_manager.gd` | **Modify** | Route combat log output through `CombatLogFormatter`; wire `combat_repeat` and `combat_auto_attack` to existing `SPEC-10` ambush-safe repeat & auto-attack logic (preserve all `SPEC-15` VFX signals/guards untouched). | 
| `res://scripts/combat/combat_ui.gd` | **Modify** | Streamline top-level command list (remove `취소`/`숨기`/`훔치기`/`리피트`/`자동 공격`), route `숨기`/`훔치기` inside `스킬` submenu when owned, disable `스킬` when empty, bind `UIStyleKit` (`panel_box_9slice.png` on `460px` BattleLog + unified `MenuStyleHelper`), add `InputMap` shortcut handlers guarded to `INPUT_PHASE` (`COMMAND`) only, and render compact dynamic keybind hint strip (preserve all `SPEC-15` `VfxCanvasLayer` spawning/history hooks). | 
| `res://project.godot` | **Modify** | Register default `[input]` actions for `combat_cancel` (`Space`), `combat_repeat` (`R`), and `combat_auto_attack` (`T`), keeping `Space` decoupled from `ui_accept`. | 
| `res://data/localization/ui_strings.csv` | **Modify** | Add unified `COMBAT_LOG_*` outcome/death keys and `UI_HINT_COMBAT_*` keybind hint keys (`ko`, `en`). | 
| `res://scripts/tests/test_runner.gd` | **Modify** | Add headless test suites for `UIStyleKit` fallbacks/overrides, combat command filtering & `InputMap` phase guards, and `CombatLogFormatter` full matrix (`ko`/`en`). | 

## 3. Common UI Kit Architecture (Asset-Driven, Flexoki Dark)

### 3.1 Verified Color Tokens (`res://scripts/ui/ui_palette.gd`)

All text colors, modulate tints, and fallback `StyleBoxFlat` fills MUST strictly use these verified **Flexoki Dark** HEX tokens (zero `#FFFFFF`, zero `#000000`, zero off-palette hexes):

| Constant Name | Flexoki Token | HEX | Usage | 
| ----- | ----- | ----- | ----- | 
| `BG_DIM` | `BG (Black)` | `#100F0F` | Fullscreen modal dim (`alpha = 0.65`), focus ribbon inverted text | 
| `SURFACE_MAIN` | `BG-2 (950)` | `#1C1B1A` | Primary panel fallback fill (`alpha = 0.88` on detail overlays), normal menu ribbon | 
| `SURFACE_SUB` | `UI (900)` | `#282726` | Sub-panel fallback fill, HP bar track, explored automap floor | 
| `BORDER_DEFAULT` | `UI-2 (850)` | `#343331` | Default 1px border fallback, empty stat pip, `EMPTY` slot frame | 
| `BORDER_STRONG` | `UI-3 (800)` | `#403E3C` | Double hairline border, automap wall lines, dividers | 
| `TEXT_DISABLED` | `TX-3 (700)` | `#575653` | Disabled menu items (`스킬` when empty), `EMPTY` slot label | 
| `TEXT_MUTED` | `TX-2 (500)` | `#878580` | Secondary captions, keybind hint text, unfocused metadata | 
| `TEXT_PRIMARY` | `TX (200)` | `#CECDC3` | Primary labels, battle log text, character names, current HP | 
| `ACCENT_GOLD` | `Yellow 400` | `#D0A215` | Focused menu ribbon fill, corner brackets, automap player arrow, base stat pip | 
| `ACCENT_ORANGE` | `Orange 400` | `#DA702C` | Active turn actor emphasis, `{hits} HIT` highlight | 
| `STATUS_SUCCESS` | `Green 400` | `#879A39` | Healthy HP bar (`> 30%`), heal log (`HP +N`), positive stat delta | 
| `STATUS_DANGER` | `Red 400` | `#D14D41` | Critical HP bar (`<= 30%`), `DEAD` state, damage/short pip (`▲`), death suffix | 
| `STATUS_INFO` | `Blue 400` | `#4385BE` | Spell tier diamonds, automap doors/stairs, buff/info highlights | 
| `STATUS_TAG` | `Cyan 400` | `#3AA99F` | Growth gain pip (`◆`), buff/passive tags | 
| `STATUS_CURSE` | `Purple 400` | `#8B7EC8` | Status ailments (poison/paralysis/etc.), cursed equipment tag | 

### 3.2 Common Asset Manifest (`res://assets/ui/common/`)

Every UI asset below is loaded lazily via `AssetRegistry.load_ui_texture(path)`. Dropping or replacing these PNGs immediately restyles the entire game with zero code changes:

| Asset Key | File Path (`res://assets/ui/common/...`) | Base Size | Godot Binding & 9-Slice Spec | Fallback When Missing | 
| ----- | ----- | ----- | ----- | ----- | 
| `panel_box` | `panel_box_9slice.png` | `128×128` | `StyleBoxTexture`: `texture_margin_{l,t,r,b} = 32`, `content_margin_{l,r} = 20`, `content_margin_{t,b} = 16`, **`axis_stretch_horizontal = TILE`**, **`axis_stretch_vertical = TILE`** (prevents micro-ruler ticks from stretching) | `StyleBoxFlat` (`#1C1B1A` @ `0.88` alpha, 1px `#403E3C` border) | 
| `panel_box_sub` | `panel_box_sub_9slice.png` | `96×96` | `StyleBoxTexture`: `texture_margin = 24`, `axis_stretch = STRETCH` | `StyleBoxFlat` (`#282726` @ `0.90` alpha, 1px `#343331` border) | 
| `menu_normal` | `menu_ribbon_normal_9slice.png` | `256×48` | `StyleBoxTexture`: `margin_left = 16`, `margin_right = 32`, `margin_top/bottom = 8` | `StyleBoxFlat` (`#1C1B1A` @ `0.92` alpha, 1px `#343331` border) | 
| `menu_focus` | `menu_ribbon_focus_9slice.png` | `256×48` | `StyleBoxTexture`: `margin_left = 16`, `margin_right = 40`, `margin_top/bottom = 8` | `StyleBoxFlat` (`#D0A215` solid fill, 1px `#D0A215` border) | 
| `menu_disabled` | `menu_ribbon_disabled_9slice.png` | `256×48` | `StyleBoxTexture`: same margins as `menu_normal` (or `menu_normal` tinted `alpha = 0.55`) | `StyleBoxFlat` (`#1C1B1A` @ `0.50` alpha, 1px `#343331` border) | 
| `party_active` | `party_card_active.png` | `196×112` | `TextureRect` (`expand_mode = IGNORE_SIZE`, `stretch_mode = SCALE`) | `StyleBoxFlat` (`#1C1B1A`, 1px `#403E3C`) | 
| `party_empty` | `party_card_empty.png` | `196×112` | `TextureRect` (`196×112` fixed) | `StyleBoxFlat` (`#100F0F` @ `0.75`, 1px `#343331`) | 
| `party_mask` | `party_portrait_mask.png` | `72×72` | Parent `TextureRect` with `clip_children = CLIP_CHILDREN_ONLY` clipping the face portrait child | Rectangular clip (`clip_contents = true`) | 
| `hp_track` | `hp_bar_track.png` | `116×14` | `TextureProgressBar.texture_under` | `ProgressBar` `#282726` | 
| `hp_fill_ok` | `hp_bar_fill_ok.png` | `116×14` | `TextureProgressBar.texture_progress` when `hp_ratio > 0.30` | `ProgressBar` `#879A39` | 
| `hp_fill_low` | `hp_bar_fill_low.png` | `116×14` | `TextureProgressBar.texture_progress` when `hp_ratio <= 0.30` | `ProgressBar` `#D14D41` | 
| `pip_base` | `pip_base.png` | `16×16` | `TextureRect` inside `StatPipPanel` | `ColorRect` `#D0A215` (`12×12`) | 
| `pip_gain` | `pip_gain.png` | `16×16` | `TextureRect` inside `StatPipPanel` | `ColorRect` `#3AA99F` (`12×12`) | 
| `pip_short` | `pip_short.png` | `16×16` | `TextureRect` inside `StatPipPanel` | `ColorRect` `#D14D41` (`12×12`) | 
| `pip_empty` | `pip_empty.png` | `16×16` | `TextureRect` inside `StatPipPanel` | `ColorRect` `#343331` (`12×12`) | 
| `icon_spell` | `icon_spell_diamond.png` | `24×24` | `TextureRect` for spell tier indicators | `ColorRect` `#4385BE` (`12×12`) | 
| `icon_cursor` | `icon_cursor_diamond.png` | `24×24` | `TextureRect` for enemy/ally targeting indicator | Label `▼` in `#D0A215` | 

### 3.3 Unified Component Rules & Phase-2 Override API

* **Identical Menu Bar (`MenuStyleHelper`)**:

  * Combat command list, Town main/sub menus, and Camp main/sub menus MUST call the exact same `MenuStyleHelper.apply_item_style(control, state, override_kit = null)` API (`state` in `NORMAL`, `FOCUSED`, `DISABLED`).

  * `FOCUSED` state applies `menu_focus` (`#D0A215` ribbon) + inverted `#100F0F` text + slight forward horizontal indent (`+8px` content margin shift).

  * `NORMAL` state applies `menu_normal` (`#1C1B1A`) + `#CECDC3` text.

  * `DISABLED` state applies `menu_disabled` + `#575653` text (cursor may either skip or highlight with muted border while blocking `Enter` confirm — confirm action emits no effect/error SFX).

* **Identical Party Bar (`PartyBarUI`)**:

  * Reuses the exact same `1240 × 124` container (`6 × 196×112` fixed cards) across Combat, Town, and Camp.

  * Face portraits still keep `sprite_black_key.gdshader` (`SPEC-14`) inside the `party_portrait_mask.png` container (do NOT combine `ShaderMaterial` and `CanvasItemMaterial` on the same node; the clip mask lives on the parent `TextureRect`).

  * **Single HP Display Rule**: Display the `HP` label and current HP number **exactly once** per card (above the slanted gauge). Keep the bottom slanted HP bar (`TextureProgressBar`) strictly text-free (pure gauge only, zero duplicate `HP` label or number inside the bar).

  * Dead members (`ALIVE ↔ DEAD`) dim portrait modulate (`#575653`) and set HP bar to `0` (`#D14D41` label `0`).

* **Phase-2 Override Hook**:

  * `UIStyleKit.get_panel_style(asset_key: String, override_path: String = "") -> StyleBox` checks `override_path` first via `AssetRegistry.load_ui_texture()`; if empty or missing, falls back to the common `asset_key`, then to the Flexoki Dark `StyleBoxFlat`. Future UX-emphasized screens simply pass an `override_path` without duplicating UI code.

## 4. Combat Command List Cleanup & Remappable Input Actions

### 4.1 Streamlined Combat Command List (`CombatUI` — `INPUT_PHASE` / `COMMAND`)

The top-level vertical command stack displays **character actions only** in this fixed order:

| \# | Command | Localization Key | Enable Condition | Behavior | 
| ----- | ----- | ----- | ----- | ----- | 
| 1 | 공격 (`Attack`) | `COMBAT_CMD_ATTACK` | Always enabled | Enter enemy `TARGETING` for basic weapon attack | 
| 2 | 스킬 (`Skill`) | `COMBAT_CMD_SKILL` | **Enabled only if the actor has ≥ 1 usable skill/spell** (active skills, learned spells, `숨기`, `훔치기`); **DISABLED** otherwise | Opens unified Skill submenu listing usable active skills & spells (including `숨기` and `훔치기` only if the actor possesses them) | 
| 3 | 아이템 (`Item`) | `COMBAT_CMD_ITEM` | Enabled if `PartyInventory` has ≥ 1 combat-usable item (or opens empty state message) | Opens Combat Inventory submenu (`SPEC-13`) | 
| 4 | 방어 (`Defend`) | `COMBAT_CMD_DEFEND` | Always enabled | Queues Defend action for actor and advances to next ally | 
| 5 | 도주 (`Flee`) | `COMBAT_CMD_FLEE` | Always enabled | Queues party flee attempt | 

* **Removed from Top-Level Command Menu**: `취소`, `숨기`, `훔치기`, `리피트`, `자동 공격` are **never** rendered as top-level command items.

* **Hide (`숨기`) & Steal (`훔치기`) Placement**:

  * Exposed **strictly inside the `스킬` submenu** when and only when the acting character owns the corresponding skill/tag (e.g., Thief/Ninja class or granted skill via `skills.json` / `EquipmentSystem`).

  * Characters without `숨기`/`훔치기` never see them; characters with zero active skills see `스킬` in `DISABLED` visual state (`#575653`).

### 4.2 Remappable Input System (`CombatInputActions` + `project.godot`)

Non-command combat controls are bound to named Godot `InputMap` actions so a future Input Config screen can rebind them without touching `CombatUI`:

| InputMap Action | Default Physical Key | Active Scope (Strict Guard) | Behavior | 
| ----- | ----- | ----- | ----- | 
| `combat_cancel` | `KEY_SPACE` | Any `Mode.COMBAT` input state (`SUBMENU`, `TARGETING`, `COMMAND`) | Steps back 1 stage: Submenu -> `COMMAND`, `TARGETING` -> previous menu, `COMMAND` (actor index > 0) -> re-input previous alive ally. Never triggers `ui_accept`. | 
| `combat_repeat` | `KEY_R` | **`INPUT_PHASE` (`COMMAND` top-level) ONLY** | Invokes `SPEC-10` ambush-safe Repeat for the party and proceeds to turn execution. | 
| `combat_auto_attack` | `KEY_T` | **`INPUT_PHASE` (`COMMAND` top-level) ONLY** | Invokes `SPEC-10` Auto-Attack for remaining unqueued allies and proceeds to turn execution. | 

### 4.3 Input Guard Matrix (Mandatory)

* While `GameState.is_transitioning == true`, or while `ModalPopup` / `DialogUI` is open, ALL combat input actions MUST be ignored.

* While in `SUBMENU` (Skill/Spell/Item list), `TARGETING`, `ENCOUNTER_INTRO`, or `EXECUTING_TURN`, `combat_repeat` (`R`) and `combat_auto_attack` (`T`) MUST be strictly ignored (`return` without side effects).

* `CombatInputActions.ensure_default_actions()` guarantees `combat_cancel`, `combat_repeat`, and `combat_auto_attack` exist in `InputMap` even during headless `test_runner.gd` runs.

### 4.4 Dynamic Keybind Hint Strip (`CombatUI`)

* Display a compact, non-interactive hint strip below the left command menu (or bottom-left above `PartyBarUI`) during `INPUT_PHASE` (`COMMAND`) only, hidden during `TARGETING` / turn execution:

  * Format: `[{repeat_key}] {repeat_label}   [{auto_key}] {auto_label}   [{cancel_key}] {cancel_label}`

  * Example (`ko`): `[R] 리피트   [T] 자동 공격   [Space] 취소`

  * Key strings are queried dynamically from `CombatInputActions.get_action_key_label(action_name)` so future key remapping updates the HUD automatically. Styled in `UIPalette.TEXT_MUTED` (`#878580`) with keycaps in `UIPalette.TEXT_PRIMARY` (`#CECDC3`).

## 5. Unified Combat Log Formatter (`CombatLogFormatter`)

### 5.1 Design & Pure `RefCounted` Contract

* Create `res://scripts/combat/combat_log_formatter.gd` (`class_name CombatLogFormatter extends RefCounted`) with zero scene-tree dependencies so it is 100% headlessly testable.

* All combat actions (basic attacks, skills, spells, items, defend, hide, steal, flee, summon actions) pass a normalized Dictionary (`entry`) to `CombatLogFormatter.format_entry(entry: Dictionary, translator: Callable) -> String`.

### 5.2 Structured Entry Schema

```
{
    "actor_name": String,        # Party member (including summons) or enemy_name
    "action_name": String,       # "공격", "방어", skill_name, spell_name, item_name, etc.
    "has_hit_roll": bool,        # true -> include "{hits} HIT"; false -> SKIP HIT segment
    "hit_count": int,            # Used only when has_hit_roll == true
    "outcomes": Array[Dictionary], # Ordered list of outcome dicts (see 5.3)
    "died_targets": Array[String]  # Non-empty ONLY when >= 1 target died from this action
}



```

### 5.3 Segment Assembly Rules

Join only **non-empty** segments with `" / "`:

1. **`actor_name`**: Always present. Includes party members, combat summons (`+1` summon from `SPEC-10`), and enemies (`enemy_name`, e.g., `고블린 B`).

2. **`action_name`**: Always present (`공격`, `방어`, `도주`, `[skill_name]`, `[spell_name]`, `[item_name]`).

3. **`HIT` segment (Conditional)**:

   * If `has_hit_roll == true`: append `"{hit_count} HIT"` (e.g., `3 HIT`, `0 HIT`).

   * If `has_hit_roll == false` (heal, buff, debuff-only, defend, hide, flee, etc.): **SKIP completely** (no empty `" / "` gap).

4. **`result` segment**: Format each item in `outcomes` and join multiple outcomes with `", "`:

   * `{"type": "damage", "amount": 142}` → `"142"`

   * `{"type": "miss"}` → `"MISS"`

   * `{"type": "heal", "amount": 85}` → `"HP +85"`

   * `{"type": "revive", "amount": 40}` → `"부활 (HP +40)"` / `"Revived (HP +40)"`

   * `{"type": "buff", "stat": "AC", "applied": true}` → `"AC 상승"` / `"AC Up"`

   * `{"type": "debuff", "stat": "ATK", "applied": true}` → `"ATK 감소"` / `"ATK Down"`

   * `{"type": "no_effect"}` → `"효과 없음"` / `"No Effect"`

   * `{"type": "status_applied", "status_name": "독"}` → `"독 부여"` / `"Poison Applied"`

   * `{"type": "status_resisted", "status_name": "마비"}` → `"마비 저항"` / `"Paralysis Resisted"`

   * `{"type": "status_cured", "status_name": "독"}` → `"독 해제"` / `"Poison Cured"`

   * `{"type": "instant_death"}` → `"즉사"` / `"Instant Death"`

   * `{"type": "defend"}` → `"방어 태세"` / `"Guarding"`

   * `{"type": "hide", "success": true/false}` → `"은신 성공"` / `"은신 실패"`

   * `{"type": "steal", "success": true, "item_name": "포션"}` → `"훔치기 성공 (포션)"` (`success: false` → `"훔치기 실패"`)

   * `{"type": "flee", "success": true/false}` → `"도주 성공"` / `"도주 실패"`

5. **`death` segment (Conditional — Death Only)**:

   * If `died_targets.is_empty()`: **SKIP completely**.

   * If `died_targets.size() == 1`: append `"{target} 사망"` / `"{target} Defeated"`.

   * If `died_targets.size() > 1`: append `"{t1}, {t2} 사망"` / `"{t1}, {t2} Defeated"`.

### 5.4 Concrete Output Examples (`ko` / `en`)

| Scenario | `ko` Output | `en` Output | 
| ----- | ----- | ----- | 
| Physical Hit (alive) | `고블린 B / 공격 / 1 HIT / 8` | `Goblin B / Attack / 1 HIT / 8` | 
| Physical Multi-Hit + Kill | `전사1 / 연속 베기 / 3 HIT / 142 / 고블린 B 사망` | `Warrior1 / Multi Slash / 3 HIT / 142 / Goblin B Defeated` | 
| Physical Miss | `도적 / 공격 / 0 HIT / MISS` | `Thief / Attack / 0 HIT / MISS` | 
| Heal Spell (NO HIT) | `승려 / 치유의 빛 / HP +85` | `Priest / Healing Light / HP +85` | 
| Buff Skill (NO HIT) | `성기사 / 철벽 / DEF 상승` | `Paladin / Iron Wall / DEF Up` | 
| Damage + Status + Kill | `마법사 / 독안개 / 1 HIT / 48, 독 부여 / 슬라임 A 사망` | `Mage / Poison Mist / 1 HIT / 48, Poison Applied / Slime A Defeated` | 
| Status Resisted (NO HIT) | `고블린 A / 마비의 시선 / 마비 저항` | `Goblin A / Paralyze Gaze / Paralysis Resisted` | 
| Summon Attack | `불의 정령 / 화염구 / 1 HIT / 64` | `Fire Spirit / Fireball / 1 HIT / 64` | 
| Item Use (Heal, NO HIT) | `전사2 / 회복 포션 / HP +50` | `Warrior2 / Healing Potion / HP +50` | 
| Defend (NO HIT) | `전사1 / 방어 / 방어 태세` | `Warrior1 / Defend / Guarding` | 

## 6. Localization Keys (`res://data/localization/ui_strings.csv`)

Follow strict `<CATEGORY>_<ENTITY_ID>_<FIELD>` taxonomy (no `NAME_*` keys, named `{var}` placeholders only):

| Key | `ko` | `en` | 
| ----- | ----- | ----- | 
| `UI_HINT_COMBAT_SHORTCUTS` | `[{repeat}] 리피트   [{auto}] 자동 공격   [{cancel}] 취소` | `[{repeat}] Repeat   [{auto}] Auto   [{cancel}] Cancel` | 
| `COMBAT_LOG_HIT_SEG` | `{hits} HIT` | `{hits} HIT` | 
| `COMBAT_LOG_RES_MISS` | `MISS` | `MISS` | 
| `COMBAT_LOG_RES_HEAL` | `HP +{amount}` | `HP +{amount}` | 
| `COMBAT_LOG_RES_REVIVE` | `부활 (HP +{amount})` | `Revived (HP +{amount})` | 
| `COMBAT_LOG_RES_BUFF` | `{stat} 상승` | `{stat} Up` | 
| `COMBAT_LOG_RES_DEBUFF` | `{stat} 감소` | `{stat} Down` | 
| `COMBAT_LOG_RES_NO_EFFECT` | `효과 없음` | `No Effect` | 
| `COMBAT_LOG_RES_STATUS_APPLIED` | `{status} 부여` | `{status} Applied` | 
| `COMBAT_LOG_RES_STATUS_RESISTED` | `{status} 저항` | `{status} Resisted` | 
| `COMBAT_LOG_RES_STATUS_CURED` | `{status} 해제` | `{status} Cured` | 
| `COMBAT_LOG_RES_INSTANT_DEATH` | `즉사` | `Instant Death` | 
| `COMBAT_LOG_RES_DEFEND` | `방어 태세` | `Guarding` | 
| `COMBAT_LOG_RES_HIDE_OK` | `은신 성공` | `Hidden` | 
| `COMBAT_LOG_RES_HIDE_FAIL` | `은신 실패` | `Hide Failed` | 
| `COMBAT_LOG_RES_STEAL_OK` | `훔치기 성공 ({item})` | `Stole {item}` | 
| `COMBAT_LOG_RES_STEAL_FAIL` | `훔치기 실패` | `Steal Failed` | 
| `COMBAT_LOG_RES_FLEE_OK` | `도주 성공` | `Escaped` | 
| `COMBAT_LOG_RES_FLEE_FAIL` | `도주 실패` | `Escape Failed` | 
| `COMBAT_LOG_DEATH_SUFFIX` | `{targets} 사망` | `{targets} Defeated` | 

## 7. Acceptance Criteria & Verification

### 7.1 Functional Acceptance Criteria

1. **Common Asset-Driven UI Kit**:

   * `MenuStyleHelper`, `PartyBarUI`, `StatPipPanel`, `ModalPopup`, `DialogUI`, `CombatUI`, `TownUI`, `CampUI`, and `AutomapUI` outer bezel all resolve styles through `UIStyleKit` + `AssetRegistry.load_ui_texture()`.

   * When `res://assets/ui/common/*.png` files are absent, all screens render cleanly with Flexoki Dark fallbacks and zero errors/warnings spam (warn-once per missing path).

   * Dropping replacement PNGs into `res://assets/ui/common/` immediately updates Combat, Town, and Camp panels, ribbons, party cards, HP bars, and stat pips identically with zero code changes.

   * `panel_box_9slice.png` uses `AXIS_STRETCH_MODE_TILE` on horizontal/vertical edges so micro-ruler markings never stretch across `460px` vs. `760×450` panels.

   * `PartyBarUI` strictly preserves `1240 × 124` (`6 × 196×112`), `null` -> `EMPTY`, current HP only, `StandingPortraitUI` behind `PartyBarUI`, and `SPEC-15` ally VFX slot-card center coordinate lookup.

2. **Combat Command List & Input Actions**:

   * Top-level combat menu shows strictly the 5 character commands (`공격`, `스킬`, `아이템`, `방어`, `도주`); `취소`, `숨기`, `훔치기`, `리피트`, `자동 공격` never appear in the top-level list.

   * `스킬` is disabled for characters with 0 usable skills/spells; `숨기` and `훔치기` appear inside `스킬` only when owned by that character.

   * `combat_repeat` (`R`) and `combat_auto_attack` (`T`) fire **only** in `INPUT_PHASE` (`COMMAND` top-level) and are completely ignored during `SUBMENU`, `TARGETING`, turn execution, popups, and `is_transitioning == true`.

   * `combat_cancel` (`Space`) steps back cleanly and never triggers confirm (`ui_accept`).

3. **Unified Combat Log Formatter**:

   * Every combat action (including summons and enemy actions) outputs via `CombatLogFormatter` using `" / "` delimiters.

   * Non-hit actions (`has_hit_roll == false`) omit the `HIT` segment completely.

   * Damage, heal, revive, buff/debuff, status apply/resist/cure, steal, hide, defend, and flee all produce localized outcome strings.

   * Death suffix appears **only** when `died_targets` is non-empty.

### 7.2 Mandatory Verification Commands

* `godot --headless --path . --script res://scripts/tests/test_runner.gd` — all existing **750** assertions (60 suites, including `SPEC-15` suites #59–#60) + new **SPEC-16** suites (UI kit fallback/override, combat command filtering, `InputMap` phase guard, `CombatLogFormatter` full matrix in `ko`/`en`) MUST pass.

* `SPEC-07.8.1` localization regression (**56 / 56**) MUST pass.

* `python tools/validate_localization.py` — zero missing or orphan keys across all CSVs, dialogs, and master JSONs.

### 7.3 Mandatory Antigravity Post-Implementation Handoff

After implementation and verification pass, Antigravity MUST:

1. Write `res://docs/SPEC_16_LOG.md` documenting all created/modified files, test suite counts, and verification results.

2. Update `res://docs/PROJECT_CONTEXT.md` to reflect `SPEC-16` (Common Asset-Driven UI Kit, `UIPalette`/`UIStyleKit`, `CombatInputActions`, and `CombatLogFormatter`) as the new authoritative baseline.