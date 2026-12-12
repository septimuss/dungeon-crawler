# SPEC-17: Unified 2-Page Character STATUS UI Rework (Proposal B — Offense/Defense Mirror)

## 1. Scope, Prerequisites & Explicit Non-Goals

### 1.1 Prerequisites
- **Baseline**: `SPEC-16.1` completed (`SPEC-16` common asset-driven `Astrolabe & Rhombus` UI kit + `SPEC-16.1` Galleria-style `188 × 124` portrait-first `PartyBarUI` & `SPEC-06` sequential battle log).
- **Engine / Viewport**: Godot 4.7.2, GDScript (static typing), `1280 × 720` fixed viewport, `use_pixel_filter = false`, `LocalizationManager` as the **sole Autoload**.
- **Design System**: Strict `UIPalette` (Flexoki Dark 15 verified HEX tokens) + `UIStyleKit` 9-slice assets (`panel_box_9slice.png` with `TILE` edges, `panel_box_sub_9slice.png`, `pip_base/gain/empty.png`).

### 1.2 Scope
1. **Shared 2-Page `StatusPanelUI` Component (`res://scripts/ui/status_panel_ui.gd`)**:
   - Create a single reusable `StatusPanelUI` shared identically by **both** `TownUI` (`Mode.TOWN`) and `CampUI` (`Mode.CAMP`) so Town and Camp never duplicate status layout code.
   - Reorganize all scattered character status data into **2 purpose-built pages** (confirmed **Proposal B: 2-Page Offense/Defense Mirror**):
     - **Page 1 (`[1] 기본 프로필 · 6축 · 스펠 스톡 · 스킬`)**:
       - Top Identity Header: Name, `Lv`, Condition badge (`정상` or active ailment), **full spelled-out localized** Race, Class, Alignment, Gender (zero abbreviations), plus `HP {chp}/{mhp}`, `AC`, `EXP`. **Explicitly exclude `처치 / 사망` (`kills`/`deaths`), `AGE`, and personal `GP`.**
       - Left Column: **6-Axis Base + Bonus Stats** (`STR/INT/PIE/VIT/AGI/LUK` diamond pips via `UIStyleKit`) stacked directly above **4-School 1–7 Tier Spell Stocks** (`마법사`, `승려`, `연금술`, `소환` formatted as `4 / 3 / 2 / 1 / 0 / 0 / 0`, non-zero in `#4385BE`, zero in `#575653`).
       - Right Column: **Owned Skills List** (`skills.json` v2 active/passive/reaction + equipment-granted skills with color-coded type tags) stacked above a compact **Natural Recovery strip** (`상태 회복률 %` + `턴당 HP 회복 +N HP`).
     - **Page 2 (`[2] 속성 · 상태 공방 대칭표 + 종족 특효`)**:
       - Left Sub-Card: **5-Element Offense ↔ Defense Mirror** (`화염/수속/뇌속/신성/암흑` `ATK %` vs `DEF %`) + **4-School Spell Resistance** (`마법사/승려/연금술/소환 %`).
       - Right Sub-Card: **9-Status Offense (Main/Sub) ↔ Defense Resistance Mirror** (`수면/독/마비/침묵/혼란/매혹/석화/목베기/드레인`).
       - Bottom Sub-Card: **16-Race Attack Multiplier** — completely eliminates vertical/sideways text and cryptic `=`/`X` symbols. Defaults to a **Summary Badge Row** showing only non-default modifiers (`▲ 언데드 ×1.5`, `✕ 영체 무효`), with a **`Tab` / button toggle** to expand all 16 localized races in a crisp **8×2 horizontal grid**.
2. **Pure `RefCounted` Aggregator (`StatusViewModel`)**:
   - Create `res://scripts/systems/status_view_model.gd` (`class_name StatusViewModel extends RefCounted`) to aggregate live stats, equipment bonuses, spell tier stocks (`SpellSystem`), skills (`SkillModifierEngine` + `EquipmentSystem`), elemental ATK/DEF, spell resistances, status infliction/resistance, 16-race multipliers, and recovery metrics into a normalized Dictionary snapshot for both `StatusPanelUI` and headless `test_runner.gd`.

### 1.3 Explicit Non-Goals
- **No Spell List / Casting UI inside STATUS**: Individual spell descriptions and casting stay exclusively on the separate `SPELL` screen (`SPEC-12`). STATUS displays only the compact 4-school 1–7 tier stock counts (`3 / 3 / 2 / 0 / 0 / 0 / 0`) on Page 1.
- **No Kill / Death Statistics Display**: Do not render `KILLS` or `DEATHS` anywhere in `StatusPanelUI` (reserved for a potential future dedicated Statistics screen).
- **No Violation of Locked UI Contracts**:
  - Keep `StandingPortraitUI` (`380 × 520`, right-bottom) visible behind `PartyBarUI` and behind the translucent `StatusPanelUI`.
  - Keep `PartyBarUI` (`SPEC-16.1` Galleria 6-slot `188 × 124`, no names, HP only) untouched at the bottom.
  - Keep `clip_text = true` + `TextServer.OVERRUN_TRIM_ELLIPSIS` on every label so `ko`/`en` switching produces 0px layout shift.
  - Keep `Space` as cancel (decoupled from `ui_accept`) and respect `GameState.is_transitioning == true` on all inputs.

---

## 2. File Change Table

| Path | Action | Role |
| :--- | :---: | :--- |
| `res://scripts/systems/status_view_model.gd` | **New** | Pure `RefCounted` aggregator (`build(character, data_db, equipment_system, skill_engine, spell_system) -> Dictionary`) computing full 2-page STATUS snapshot (zero scene-tree dependency). |
| `res://scripts/ui/status_panel_ui.gd` | **New** | Shared 2-page fixed-size (`810 × 490`) STATUS panel using `UIStyleKit` (`panel_box`, `panel_box_sub`, diamond pips) and `UIPalette` (Flexoki Dark), reused by `TownUI` and `CampUI`. |
| `res://scripts/town/town_ui.gd` | **Modify** | Replace legacy inline Town status panel with shared `StatusPanelUI` instance, wiring party-slot switching, `Q`/`E` page switch, `Tab` race-grid toggle, `Space` back, and `is_transitioning` guard. |
| `res://scripts/ui/camp_ui.gd` | **Modify** | Replace legacy inline Camp status panel with shared `StatusPanelUI` instance using the exact same controls and `StatusViewModel` pipeline. |
| `res://data/localization/ui_strings.csv` | **Modify** | Add `UI_STATUS_*` (tabs, section headers, recovery labels, race-multiplier summary/toggle), `UI_ELEM_*` (5 elements), `UI_STATUS_AIL_*` (9 statuses), and `UI_MONSTER_RACE_*` (16 monster races) keys in `ko` and `en`. |
| `res://scripts/tests/test_runner.gd` | **Modify** | Add headless `SPEC-17` test suites verifying `StatusViewModel` aggregation (including 4-school 1–7 tier stocks, 0% muting metadata, 16-race active filtering, zero kill/death fields) and `StatusPanelUI` 2-page state transitions & `ko`/`en` switching. |

---

## 3. Data Model (`StatusViewModel` — Pure `RefCounted`)

`StatusViewModel.build(...)` returns a deterministic Dictionary with safe defaults (`0` / `[]` / `1.0`) when optional equipment or system fields are absent:

```gdscript
{
    "identity": {
        "name": String,
        "level": int,
        "exp": int,
        "hp": int,
        "max_hp": int,
        "ac": int,
        "race_key": String,        # Full localized key (no abbreviations)
        "class_key": String,       # Full localized key (no abbreviations)
        "alignment_key": String,
        "gender_key": String,
        "condition_key": String,   # "UI_STATUS_COND_HEALTHY" or active ailment key
        "is_healthy": bool
    },
    "stats": Array[Dictionary],    # 6 items: {id, label_key, total, base, bonus} (STR/INT/PIE/VIT/AGI/LUK)
    "spell_stocks": Array[Dictionary], # Per school in spell_schools.json: {school_id, name_key, tiers: Array[int] (len 7), has_any: bool}
    "skills": Array[Dictionary],   # {id, name_key, type: "ACTIVE"|"PASSIVE"|"REACTION", source: "CLASS"|"EQUIP"}
    "recovery": {
        "status_recovery_pct": float, # e.g. 35.0
        "turn_hp_regen": int          # e.g. 12
    },
    "elements": Array[Dictionary], # 5 items (fire/water/thunder/holy/dark): {id, name_key, atk_pct: float, def_pct: float}
    "spell_resists": Array[Dictionary], # Per school: {school_id, name_key, resist_pct: float}
    "statuses": Array[Dictionary], # 9 items (sleep..drain): {id, name_key, main_pct: float, sub_pct: float, resist_pct: float}
    "race_multipliers": Array[Dictionary] # 16 monster races: {id, name_key, mult: float, state: "SLAYER"|"NULLIFY"|"NORMAL"}
}
```

- **Zero-Value Muting Rule**: Any `0%` / `0` tier stock / `NORMAL` (`×1.0`) race multiplier MUST render in `UIPalette.TEXT_DISABLED` (`#575653`) so only meaningful non-zero modifiers pop visually.
- **No Kill/Death Exposure**: `StatusViewModel` intentionally omits `kills`, `deaths`, `age`, and personal `gp`.

---

## 4. 2-Page `StatusPanelUI` Layout & Visual Rules (`1280 × 720`)

### 4.1 Geometry & Layering
- **Bounds**: `position = Vector2(242, 66)`, `size = Vector2(810, 490)` (`custom_minimum_size = Vector2(810, 490)`, `clip_contents = true`).
  - Clears left `MenuStyleHelper` ribbon stack (`x: 0..230`).
  - Leaves right-bottom `StandingPortraitUI` (`380 × 520`) partially visible behind/to the right of the translucent `#1C1B1A` (`alpha = 0.91`) panel.
  - Clears bottom `PartyBarUI` (`y: 584..708`).
- **Outer Frame**: `UIStyleKit.get_panel_style("panel_box")` (`panel_box_9slice.png`, `TILE` micro-ruler edges).
- **Inner Sub-Cards**: `UIStyleKit.get_panel_style("panel_box_sub")` (`panel_box_sub_9slice.png`).

### 4.2 Top Tab Bar (`height = 36px`)
- Two tabs on the left:
  - Tab 0: `[1] 기본 · 스탯 · 스펠 스톡 · 스킬` (`UI_STATUS_TAB_CORE`)
  - Tab 1: `[2] 공방 대칭표 · 종족 특효` (`UI_STATUS_TAB_MATRIX`)
- Active tab uses `UIPalette.ACCENT_GOLD` (`#D0A215`) fill with `UIPalette.BG_DIM` (`#100F0F`) inverted bold text; inactive tab uses `UIPalette.SURFACE_SUB` (`#282726`) with `UIPalette.TEXT_MUTED` (`#878580`).
- Right meta hint: `[Q/E] 탭 전환` (`UIPalette.TEXT_MUTED`).

### 4.3 Page 1 — Core Profile, 6-Axis Pips, Spell Tier Stocks & Skills
1. **Identity Header (`height = 66px`, `panel_box_sub`)**:
   - Left: `{name}` (`18pt`, `#CECDC3`), `Lv.{lv}` (`#D0A215`), Condition badge (`#879A39` when healthy / `#8B7EC8` when afflicted). Second line: `종족 {race} · 직업 {class} · 성향 {align} · 성별 {gender}` (full localized strings, zero abbreviations).
   - Right KPIs (tabular-aligned): `HP {chp} / {mhp}` (`#879A39`, or `#D14D41` if `<= 30%`), `AC {ac}` (`#D0A215`), `EXP {exp}` (`#CECDC3`).
2. **Body 2-Column Split (`56% Left / 44% Right`, `12px` gap)**:
   - **Left-Top Sub-Card — 6-Axis Base Stats**: 6 rows (`STR`, `INT`, `PIE`, `VIT`, `AGI`, `LUK`), numeric total + 20 diamond pips (`pip_base.png` `#D0A215` for base, `pip_gain.png` `#3AA99F` for equipment/bonus, `pip_empty.png` `#343331` for empty).
   - **Left-Bottom Sub-Card — 4-School 1–7 Tier Spell Stocks**: 4 compact rows (`마법사`, `승려`, `연금술`, `소환`), each displaying `t1 / t2 / t3 / t4 / t5 / t6 / t7` remaining slots. Non-zero numbers use `UIPalette.STATUS_INFO` (`#4385BE`); zeros and empty schools use `UIPalette.TEXT_DISABLED` (`#575653`).
   - **Right-Top Sub-Card — Owned Skills List**: Scrollable/clipped list of active, passive, and reaction skills with right-aligned type badges (`액티브` `#DA702C`, `리액션` `#4385BE`, `패시브` `#3AA99F`). Shows muted empty caption (`보유 스킬 없음`) if empty.
   - **Right-Bottom Compact Strip (`height = 38px`)**: Left `상태 회복률 {pct}%`, right `턴당 HP 회복 +{regen} HP` (`#879A39`, or `#575653` when `0`).

### 4.4 Page 2 — Offense ↔ Defense Mirror Matrix & 16-Race Multipliers
1. **Upper 2-Column Split (`50% Left / 50% Right`, `12px` gap)**:
   - **Left Sub-Card**:
     - Top: **5-Element Mirror Table** (`속성 | 공격 ATK | 방어 DEF`) — `ATK` in `#DA702C`, `DEF` in `#4385BE`, `0%` in `#575653`.
     - Bottom: **4-School Spell Resistance** (2×2 grid: `마법사`, `승려`, `연금술`, `소환` in `#3AA99F`, `0%` in `#575653`).
   - **Right Sub-Card**:
     - **9-Status Mirror Table** (`상태이상 | 부여(주/보) | 저항`) — `부여` (`main% / sub%`) in `#8B7EC8`, `저항` in `#4385BE`, `0%` in `#575653`.
2. **Lower Full-Width Sub-Card — 16-Race Attack Multipliers**:
   - Header left: `종족 공격 배율` + current mode label (`유효 특효·무효 요약` vs `전체 16종족`).
   - Header right: Compact toggle hint/button `[Tab] 16종족 전체 펼치기` / `[Tab] 요약 보기` (`#D0A215`).
   - **Summary Mode (Default)**: Horizontal wrap of active modifier pills only (`▲ {race} ×{mult}` in `#DA702C` for `SLAYER`, `✕ {race} 무효` in `#D14D41` for `NULLIFY`). If all 16 races are `×1.0`, shows `전 종족 기본 배율 (×1.0)` in `#575653`.
   - **Expanded Mode (`Tab`)**: Crisp **8×2 horizontal grid** of all 16 localized monster races (zero vertical/sideways text!), highlighting `SLAYER` (`#DA702C`) and `NULLIFY` (`#D14D41`) while muting `×1.0` (`#575653`).

### 4.5 Controls & Guards
- `Q` / `E`: Toggle Page 1 ↔ Page 2 (immediate re-render, resets scroll if any).
- `A` / `D` or `Left` / `Right`: Switch active character across occupied `party_slots` (syncs `PartyBarUI` focus highlight and `StandingPortraitUI` immediately).
- `Tab`: On Page 2 only, toggle 16-Race Summary ↔ Expanded 8×2 Grid.
- `Space`: Close `StatusPanelUI` and return to parent Town/Camp menu (never triggers `ui_accept`).
- `GameState.is_transitioning == true` or `ModalPopup` open: Ignore all inputs cleanly.

---

## 5. Localization Keys (`res://data/localization/ui_strings.csv`)

Follow strict `<CATEGORY>_<ENTITY_ID>_<FIELD>` taxonomy (`ko` / `en`, no `NAME_*` keys):

| Key | `ko` | `en` |
| :--- | :--- | :--- |
| `UI_STATUS_TAB_CORE` | `[1] 기본 · 6축 · 스펠 스톡 · 스킬` | `[1] Core · Stats · Spells · Skills` |
| `UI_STATUS_TAB_MATRIX` | `[2] 공방 대칭표 · 종족 특효` | `[2] Combat Matrix · Race Slayer` |
| `UI_STATUS_SEC_STATS` | `6축 기본 능력치` | `Core Attributes` |
| `UI_STATUS_SEC_SPELL_STOCKS` | `계열별 스펠 티어 스톡 (1~7티어)` | `Spell Tier Stocks (Tier 1–7)` |
| `UI_STATUS_SEC_SKILLS` | `보유 스킬` | `Owned Skills` |
| `UI_STATUS_SKILLS_EMPTY` | `보유 스킬 없음` | `No Skills` |
| `UI_STATUS_RECOVERY_STATUS` | `상태 회복률 {pct}%` | `Status Recovery {pct}%` |
| `UI_STATUS_RECOVERY_TURN_HP` | `턴당 HP 회복 +{amount} HP` | `Turn Regen +{amount} HP` |
| `UI_STATUS_SEC_ELEMENTS` | `5대 속성 공방 대칭` | `Elemental Offense / Defense` |
| `UI_STATUS_SEC_SPELL_RESIST` | `스펠 학파 내성` | `Spell School Resistance` |
| `UI_STATUS_SEC_STATUS_MATRIX` | `9대 상태이상 공방 대칭` | `Status Inflict / Resist` |
| `UI_STATUS_SEC_RACE_SUMMARY` | `종족 공격 배율 (유효 요약)` | `Race Multipliers (Active)` |
| `UI_STATUS_SEC_RACE_ALL` | `종족 공격 배율 (전체 16종족)` | `Race Multipliers (All 16)` |
| `UI_STATUS_RACE_TOGGLE_ALL` | `[Tab] 16종족 전체 펼치기` | `[Tab] Show All 16` |
| `UI_STATUS_RACE_TOGGLE_SUMMARY` | `[Tab] 요약 보기` | `[Tab] Summary` |
| `UI_STATUS_RACE_ALL_NORMAL` | `전 종족 기본 배율 (×1.0)` | `Standard vs. All Races (×1.0)` |
| `UI_STATUS_RACE_NULLIFY` | `무효` | `NULL` |
| `UI_STATUS_COND_HEALTHY` | `정상` | `Healthy` |
| `UI_ELEM_FIRE` / `WATER` / `THUNDER` / `HOLY` / `DARK` | `화염` / `수속` / `뇌속` / `신성` / `암흑` | `Fire` / `Water` / `Thunder` / `Holy` / `Dark` |
| `UI_STATUS_AIL_SLEEP` .. `DRAIN` (9 keys) | `수면`, `독`, `마비`, `침묵`, `혼란`, `매혹`, `석화`, `목베기`, `드레인` | `Sleep`, `Poison`, `Paralysis`, `Silence`, `Confusion`, `Charm`, `Petrify`, `Behead`, `Drain` |
| `UI_MONSTER_RACE_FIGHTER` .. `GOD` (16 keys) | `전사계`, `마법계`, `승려계`, `도적계`, `언데드`, `영체`, `악마`, `용족`, `야수`, `동물`, `곤충`, `거인`, `정령`, `키메라`, `환수`, `신격` | `Fighter`, `Mage`, `Cleric`, `Thief`, `Undead`, `Ghost`, `Devil`, `Dragon`, `Beast`, `Animal`, `Insect`, `Giant`, `Elemental`, `Chimeric`, `Mythical`, `God` |

---

## 6. Acceptance Criteria & Verification

### 6.1 Functional Acceptance Criteria
1. `TownUI` and `CampUI` both instantiate and reuse the exact same `StatusPanelUI` (`810 × 490`, `UIStyleKit` 9-slice + `UIPalette` Flexoki Dark) with `StandingPortraitUI` visible behind it and `SPEC-16.1` `PartyBarUI` intact at the bottom.
2. Page 1 displays full non-abbreviated Race/Class/Alignment/Gender, **zero `처치/사망`/`AGE`/`GP`**, 6-axis base/bonus diamond pips, **4-school 1–7 tier spell stocks (`n/n/n/n/n/n/n`)**, owned skills with type tags, and natural recovery strip.
3. Page 2 displays the 5-element ATK↔DEF mirror, 4-school spell resistance, 9-status Main/Sub↔Resist mirror, and 16-race multipliers (Summary default + `Tab` 8×2 horizontal grid, zero vertical/sideways text, zero `=`/`X`), muting all `0%` / `×1.0` values to `#575653`.
4. `Q`/`E` page switching, `A`/`D` (`←`/`→`) character switching (syncing `PartyBarUI` & `StandingPortraitUI`), `Tab` race toggle, `Space` cancel, `ko`/`en` zero-shift switching, and `is_transitioning` input blocking all work cleanly.

### 6.2 Mandatory Verification Commands
- `godot --headless --path . --script res://scripts/tests/test_runner.gd` — all existing suites + new `SPEC-17` suites (`StatusViewModel` aggregation & 1–7 tier stock formatting, `StatusPanelUI` 2-page/race-toggle/character-switch/`ko`↔`en` checks, zero kill/death display verification) MUST pass with 0 errors.
- `SPEC-07.8.1` localization & architecture regression MUST pass.
- `python tools/validate_localization.py` MUST pass with exit code `0`.

### 6.3 Mandatory Antigravity Post-Implementation Handoff
After implementation and verification pass, Antigravity MUST:
1. Write `res://docs/SPEC_17_LOG.md` documenting all created/modified files, test suite counts, and verification results.
2. Update `res://docs/PROJECT_CONTEXT.md` to reflect `SPEC-17` (`StatusViewModel` and shared 2-page `StatusPanelUI` across Town & Camp) as the new authoritative baseline.
