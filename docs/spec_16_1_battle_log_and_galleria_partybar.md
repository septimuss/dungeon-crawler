# SPEC-16.1: Labyrinth of Galleria-Style Portrait-First PartyBarUI & SPEC-06 Sequential Battle Log

## 1. Scope, Prerequisites & Explicit Non-Goals

### 1.1 Prerequisites
- **Baseline**: `SPEC-16` completed (`docs/SPEC_16_LOG.md` — `test_runner.gd`: **916 / 916** assertions across **64 suites**; `SPEC-07.8.1` regression: **48 / 48**; `validate_localization.py`: **497** keys across 7 CSVs, 1 dialog, 12 master JSONs).
- **Engine / Viewport**: Godot 4.7.2, GDScript (static typing), `1280 × 720` fixed viewport, `use_pixel_filter = false`.

### 1.2 Scope
1. **Labyrinth of Galleria-Style Portrait-First `PartyBarUI` Replacement**:
   - Discard the `SPEC-16` left-diamond portrait card layout (`party_card_active.png` with `72×72` cutout).
   - Rebuild each of the 6 fixed party slots as a **portrait-first, full-bleed card (`188 × 124`, ~1.52:1 Galleria aspect ratio)** inside the existing `1240 × 124` bottom bar (`6 × 188px` + `5 × 12px` spacing, centered).
   - Layer a **razor-thin individual overlay border asset** (`party_card_frame.png` / `party_card_frame_focus.png`, transparent center + subtle bottom dark scrim) **on top of** the full-bleed clipped portrait (`party_portrait_mask.png`, `188 × 124`).
   - **Remove character name from `PartyBarUI` cards completely**. Display **ONLY current HP number + thin bottom horizontal HP bar** (`TextureProgressBar`, `172 × 8`, zero text inside bar).
   - Expose `@export var portrait_rect: Rect2` / `@export var hp_bar_rect: Rect2` on `PartyBarUI` so future art swaps can tune alignment without touching layout code.
2. **`SPEC-06` 4.4 Sequential Multi-Line Battle Log Restoration**:
   - Replace the 1-line `" / "` concatenated combat log output from `SPEC-16` with `SPEC-06` Section 4.4's **per-actor clear + sequential 1-line-per-element output**:
     1. Line 1: **Actor name** (party member, combat summon, or `enemy_name`)
     2. Line 2: **Action name** (`공격`, `방어`, `[skill_name]`, `[spell_name]`, `[item_name]`, etc.)
     3. Line 3 *(Conditional)*: **`{hits} HIT`** — emitted **ONLY when `has_hit_roll == true`**; completely **SKIPPED** for non-hit actions (heal, buff, defend, flee, etc.)
     4. Line 4: **Outcome result** (damage, `MISS`, `HP +{amount}`, revive, buff/debuff, no effect, status applied/resisted/cured, instant death, defend, hide, steal, flee)
     5. Line 5 *(Conditional)*: **`{targets} 사망`** — emitted **ONLY when `died_targets` is non-empty**
   - When each actor's turn/action begins, clear the previous actor's lines in the top-left `BATTLE LOG` panel (`460px` wide, `panel_box_9slice.png`) and append each line of the current action sequentially.

### 1.3 Explicit Non-Goals
- Do NOT change `SPEC-16`'s 6-command combat menu (`공격 / 스킬 / 스펠 / 아이템 / 방어 / 도주`), `CombatInputActions` (`Space`/`R`/`T`), `MenuStyleHelper`, `StatPipPanel`, `ModalPopup`, `DialogUI`, or `SPEC-15` VFX triggers.
- Do NOT break `PartyBarUI`'s fixed 6-slot contract (`null` preserved as `EMPTY` without shifting), `StandingPortraitUI` behind `PartyBarUI`, or `SPEC-15` `get_slot_control()` / `get_slot_frame()` ally VFX slot-center coordinate lookup.

---

## 2. File Change Table

| Path | Action | Role |
| :--- | :---: | :--- |
| `res://assets/ui/common/party_card_frame.png` | **New** | `188 × 124` razor-thin chamfered overlay border (`#403E3C` + subtle `#D0A215` corner ticks + transparent center + bottom `#100F0F` gradient scrim). |
| `res://assets/ui/common/party_card_frame_focus.png` | **New** | `188 × 124` active/focused turn-actor overlay border (`#D0A215` gold hairline + top corner diamonds + transparent center + bottom scrim). |
| `res://assets/ui/common/party_card_empty.png` | **Modify** | `188 × 124` recessed empty slot (`#100F0F @ 0.78`, `#343331` chamfered border, centered hollow diamond `◇`). |
| `res://assets/ui/common/party_portrait_mask.png` | **Modify** | `188 × 124` full-bleed 45° chamfered alpha clip mask (`CLIP_CHILDREN_ONLY`). |
| `res://assets/ui/common/hp_bar_track.png` / `hp_bar_fill_ok.png` / `hp_bar_fill_low.png` | **Modify** | `172 × 8` sleek thin horizontal HP bar track (`#282726`), healthy fill (`#879A39`), and low-HP fill (`#D14D41`). |
| `res://scripts/ui/ui_style_kit.gd` | **Modify** | Register `party_frame` (`party_card_frame.png`) and `party_frame_focus` (`party_card_frame_focus.png`), update `party_empty` / `party_mask` / `hp_*` metadata, and keep safe Flexoki Dark fallbacks when PNGs are absent. |
| `res://scripts/ui/party_bar_ui.gd` | **Modify** | Replace left-diamond card layout with Galleria-style full-bleed `188 × 124` portrait + thin overlay frame (`party_frame` / `party_frame_focus`), remove character name label, render ONLY right-aligned current HP number + `172 × 8` `TextureProgressBar`, expose `@export` layout rects, and preserve 6 fixed slots + `SPEC-15` `get_slot_control()`/`get_slot_frame()`. |
| `res://scripts/combat/combat_log_formatter.gd` | **Modify** | Add `format_lines(entry: Dictionary, translator: Callable) -> Array[String]` returning the ordered `SPEC-06` lines (omitting `HIT` when `has_hit_roll == false` and omitting death when `died_targets` is empty). Keep `format_entry()` delegating cleanly (`"\n".join(format_lines(...))`) for backward compatibility. |
| `res://scripts/combat/combat_engine.gd` | **Modify** | Attach `log_lines: Array[String]` (via `CombatLogFormatter.format_lines()`) alongside `log_entry` on every combat action result. |
| `res://scripts/combat/combat_manager.gd` | **Modify** | Emit per-actor clear signal (`battle_log_cleared`) at the start of each action, then emit each line in `log_lines` sequentially via `battle_log_line` (preserving `SPEC-14` SFX and `SPEC-15` VFX timing). |
| `res://scripts/combat/combat_ui.gd` | **Modify** | Connect `battle_log_cleared` to clear the top-left `BATTLE LOG` text container before appending the current actor's sequential lines (`actor` -> `action` -> `[HIT]` -> `result` -> `[death]`). Keep battle-end summary display intact. |
| `res://scripts/tests/test_runner.gd` | **Modify** | Update `SPEC-16` party bar & combat log assertions for Galleria `188 × 124` no-name portrait cards and `SPEC-06` sequential `format_lines()` output (`ko`/`en`), keeping all prior suites green. |

---

## 3. Galleria-Style Portrait-First `PartyBarUI` Specification

### 3.1 Card Geometry & Layer Stack (`188 × 124` per slot × 6 fixed slots)
- **Container**: `PartyBarUI` stays `1240 × 124` bottom-centered (`6 × 188px = 1128px` + `5 × 12px = 60px` gaps = `1188px` centered with `26px` horizontal padding).
- **Per-Slot Node Stack (bottom → top)**:
  1. **`PortraitMask` (`TextureRect`, `188 × 124`, `clip_children = CLIP_CHILDREN_ONLY`)**: Loads `party_portrait_mask.png`.
     - Child: **`FacePortrait` (`TextureRect`, full-rect `188 × 124`, `expand_mode = IGNORE_SIZE`, `stretch_mode = KEEP_ASPECT_COVERED`)** with `sprite_black_key.gdshader` (`SPEC-14`). Maximizes face/bust visibility edge-to-edge.
  2. **`CardFrameOverlay` (`TextureRect`, `188 × 124`, `mouse_filter = IGNORE`)**: Displays `party_card_frame.png` (normal) or `party_card_frame_focus.png` (active turn actor / selected ally target). Transparent center reveals the full portrait; built-in bottom scrim guarantees HP legibility.
  3. **`HpValueLabel` (`Label`, right-aligned above HP bar, e.g. `Rect2(10, 82, 168, 22)`)**: Displays current HP number only (e.g. `420`, or `HP 420` — single occurrence, **zero character name, zero MHP, zero Lv/EXP/BP/AC**). Color: `UIPalette.TEXT_PRIMARY` (`#CECDC3`), switching to `UIPalette.STATUS_DANGER` (`#D14D41`) when `hp_ratio <= 0.30` or `DEAD`.
  4. **`HpBar` (`TextureProgressBar`, `Rect2(8, 108, 172, 8)`)**: Uses `hp_bar_track.png` (`texture_under`) and `hp_bar_fill_ok.png` / `hp_bar_fill_low.png` (`texture_progress`). Strictly text-free.
- **Empty Slot (`null`)**: Hides portrait & HP nodes, displays `party_card_empty.png` (`188 × 124`) + centered muted `EMPTY` label (`UIPalette.TEXT_DISABLED` `#575653`).
- **Dead State (`chp <= 0`)**: Modulates `FacePortrait` to dark desaturated (`Color(0.34, 0.34, 0.33, 1.0)`), sets `HpBar.value = 0`, shows `0` in `#D14D41`.

---

## 4. `SPEC-06` 4.4 Sequential Multi-Line Battle Log Specification

### 4.1 `CombatLogFormatter.format_lines(entry, translator) -> Array[String]`
Returns an ordered `Array[String]` containing only present lines:
1. `actor_name` (always line 1 — party member, combat summon, or `enemy_name`)
2. `action_name` (always line 2 — `공격`, `방어`, `도주`, `[skill_name]`, `[spell_name]`, `[item_name]`)
3. `"{hit_count} HIT"` (**included ONLY when `has_hit_roll == true`**; skipped for heal/buff/defend/flee/status-only)
4. `result_text` (joined outcome strings from `outcomes[]`: damage, `MISS`, `HP +{amount}`, revive, buff/debuff, `효과 없음`, status applied/resisted/cured, `즉사`, defend, hide, steal, flee)
5. `"{targets} 사망"` (**included ONLY when `died_targets` is non-empty**)

### 4.2 Concrete Multi-Line Examples

| Scenario | Emitted Lines (`ko`) | Emitted Lines (`en`) |
| :--- | :--- | :--- |
| Physical Multi-Hit + Kill | `전사1` → `연속 베기` → `3 HIT` → `142` → `고블린 B 사망` | `Warrior1` → `Multi Slash` → `3 HIT` → `142` → `Goblin B Defeated` |
| Physical Miss | `도적` → `공격` → `0 HIT` → `MISS` | `Thief` → `Attack` → `0 HIT` → `MISS` |
| Heal Spell (NO HIT) | `승려` → `치유의 빛` → `HP +85` | `Priest` → `Healing Light` → `HP +85` |
| Buff Skill (NO HIT) | `성기사` → `철벽` → `DEF 상승` | `Paladin` → `Iron Wall` → `DEF Up` |
| Status Resisted (NO HIT) | `고블린 A` → `마비의 시선` → `마비 저항` | `Goblin A` → `Paralyze Gaze` → `Paralysis Resisted` |
| Summon Attack | `불의 정령` → `화염구` → `1 HIT` → `64` | `Fire Spirit` → `Fireball` → `1 HIT` → `64` |

### 4.3 Live Playback Behavior (`CombatManager` & `CombatUI`)
- On each participant's action start, `CombatManager` emits `battle_log_cleared` so `CombatUI` clears the previous actor's lines in the top-left `BATTLE LOG` panel, then emits each line of `log_lines` sequentially via `battle_log_line` (respecting `action_delay` pacing; zero delay in headless tests).
- Color accents per line remain in `UIPalette` Flexoki Dark (`#CECDC3` default, `#DA702C` for `HIT` line, `#879A39` for heal, `#D14D41` for death line).
- On battle end (Victory / Flee / Wipe), clear and show the compact summary line(s) as before.

---

## 5. Acceptance Criteria & Verification
1. `PartyBarUI` renders 6 fixed `188 × 124` full-bleed portrait cards with thin overlay frames (`party_card_frame.png` / `party_card_frame_focus.png`), **zero character names**, single current HP value + text-free `172 × 8` HP bar, `EMPTY` recessed slots, and intact `SPEC-15` `get_slot_control()`/`get_slot_frame()` coordinates.
2. Every combat action clears the previous actor's `BATTLE LOG` and prints `SPEC-06` 4.4 sequential lines (`actor` → `action` → `[HIT]` only when `has_hit_roll` → `result` → `[death]` only on death).
3. `godot --headless --path . --script res://scripts/tests/test_runner.gd` passes **100%** (all 64 suites / 916+ assertions, 0 errors).
4. `python tools/validate_localization.py` passes with exit code `0`.
5. Antigravity writes `res://docs/SPEC_16_1_LOG.md` and updates `res://docs/PROJECT_CONTEXT.md`.
