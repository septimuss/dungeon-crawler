# SPEC-15: 스펠 데이터 주도 VFX 연결 및 기본 공격 임시 VFX 적용

## 1. 개요, 전제 조건 및 비목표

### 1.1 목표
- SPEC-12에서 레거시 `SkillData`(`.tres`)가 제거되면서 끊어진 **마법(스펠) → VFX 연결 구조**를 데이터 주도 방식으로 재구축한다.
- `res://data/master/vfx.json` 마스터 테이블을 신설하여 문자열 `vfx_id`와 실제 씬/프리셋 리소스를 중앙에서 매핑하고 `DataDB.validate_all()`로 무결성을 검증한다.
- `res://data/master/spells.json`에 `vfx_id` 필드를 추가해 스펠 직접 시전 및 아이템(`use_spell_id`) 경유 시전 모두에서 대상 범위(`target_scope`)에 맞게 `VfxCanvasLayer`(`layer = 2`) 위에 VFX가 재생되도록 연결한다.
- **기본 물리 공격**(아군/몬스터 일반 공격)에는 추후 무기·몬스터별 VFX 정리 전까지 임시로 `res://resources/vfx/impact_gold.tres`(`base_vfx.tscn` 기반)를 하드코딩 연결한다.

### 1.2 전제 조건
- SPEC-12(`SpellSystem`, `spells.json`), SPEC-13(`items.json` `use_spell_id`), SPEC-14(`AudioConfig`, `AudioManager` 시전/적중 SFX 분리 및 `MISS`/회피 억제)가 모두 적용된 상태를 전제로 한다.
- 기존 테스트 베이스라인: `test_runner.gd` **728 / 728**, `validate_localization.py` **477 keys**.

### 1.3 비목표 (이번 스펙에서 하지 않을 것)
- `skills.json`의 `ACTIVE` / `PASSIVE` / `REACTION` 스킬 VFX 연결은 제외한다.
- `items.json`, `monsters_combat.json`, `audio.json`의 `attack_vfx_id` 기반 데이터 분기·정리는 후속 스펙에서 진행한다. (기존 필드와 호환성 검증은 삭제하지 않고 유지한다.)
- 신규 VFX 스프라이트 시트·셰이더·`.tres` 프리셋 추가 및 `VFXPreview.tscn` 수정은 제외한다.
- 신규 Autoload 추가 금지(`LocalizationManager` 단독 유지), `WorldEnvironment` 중복 생성 금지, 픽셀 아트 재도입 금지, `user://save.json` 포맷 변경 없음, 로컬라이제이션 CSV 키 변경 없음.

---

## 2. 변경 파일 목록

| 파일 경로 | 구분 | 역할 |
| :--- | :---: | :--- |
| `res://data/master/vfx.json` | New | `vfx_id` → `scene_path` / `preset_path` 마스터 매핑 테이블 |
| `res://data/master/spells.json` | Modify | 13개 스펠 항목에 optional `vfx_id` 필드 추가 |
| `res://scripts/core/data_db.gd` | Modify | `vfx.json` 로드, `get_vfx()`/`has_vfx()` 조회, `validate_all()`에 `vfx.json` 및 `spells.json` `vfx_id` 참조 무결성 검증 추가 |
| `res://scripts/core/asset_registry.gd` | Modify | `load_vfx_scene(path)` / `load_vfx_preset(path)` 안전 로더 추가 (누락 시 경로당 1회 경고 후 `null` 반환) |
| `res://scripts/combat/combat_manager.gd` | Modify | 스펠 실행(아이템 `use_spell_id` 포함) 시 `vfx_id` 해석·전달, 기본 공격 적중 시 임시 `impact_gold.tres` 재생 트리거 |
| `res://scripts/combat/combat_ui.gd` | Modify | `VfxCanvasLayer`(`layer = 2`) 위 `target_scope`별 스펠 VFX 및 기본 공격 임시 VFX 스폰/자동 정리 구현 |
| `res://scripts/tests/test_runner.gd` | Modify | `vfx.json` 로딩, `spells.json` `vfx_id` 무결성, `AssetRegistry` fallback, 기본 공격 임시 VFX 상수 검증 테스트 추가 |
| `res://docs/SPEC_15_LOG.md` | New | 구현 결과 및 검증 로그 (Antigravity 자동 작성) |
| `res://docs/PROJECT_CONTEXT.md` | Modify | 최신 마스터 JSON(12종) 및 VFX 바인딩 구조 반영 (Antigravity 자동 갱신) |

---

## 3. 데이터 스키마

### 3.1 `res://data/master/vfx.json` (New)
다른 마스터 JSON(`spells.json`, `items.json` 등)과 동일하게 `version` + `items` 배열 구조를 사용한다.

```json
{
  "version": 1,
  "items": [
    {
      "id": "vfx_fireball",
      "scene_path": "res://scenes/vfx/base_vfx.tscn",
      "preset_path": "res://resources/vfx/fireball.tres"
    },
    {
      "id": "vfx_heal",
      "scene_path": "res://scenes/vfx/vfx_heal.tscn",
      "preset_path": ""
    },
    {
      "id": "vfx_lightning_orb",
      "scene_path": "res://scenes/vfx/base_vfx.tscn",
      "preset_path": "res://resources/vfx/lightning_orb.tres"
    },
    {
      "id": "vfx_impact_gold",
      "scene_path": "res://scenes/vfx/base_vfx.tscn",
      "preset_path": "res://resources/vfx/impact_gold.tres"
    },
    {
      "id": "vfx_slash",
      "scene_path": "res://scenes/vfx/vfx_slash.tscn",
      "preset_path": ""
    }
  ]
}
```

- `id` (String, 필수, 유일): 다른 마스터 JSON에서 참조하는 VFX 식별자.
- `scene_path` (String, 필수): 인스턴스화할 VFX 씬 경로.
- `preset_path` (String, 선택, 기본 `""`): `base_vfx.tscn`처럼 `VFXPreset`(`.tres`)을 주입받는 공용 씬일 때 지정. 비어 있으면 `scene_path`를 단독 실행한다.
- `vfx_slash`, `vfx_lightning_orb`, `vfx_impact_gold`를 함께 등록해 기존 `audio.json`·`items.json`·`monsters_combat.json` 참조 및 추후 확장에 즉시 대응한다.

### 3.2 `res://data/master/spells.json` (Modify)
모든 스펠 객체에 `"vfx_id"` 필드(String, 선택, 미지정 시 `""`)를 추가한다. 기존 13개 스펠의 매핑은 아래와 같이 확정한다.

| `id` | `effect_type` | `target_scope` | `vfx_id` | 비고 |
| :--- | :--- | :--- | :--- | :--- |
| `spell_fire_bolt` | `element_damage` (`fire`) | `single_enemy` | `"vfx_fireball"` | `item_flame_staff` / `item_fire_scroll` `use_spell_id` 공유 |
| `spell_cataclysm_wish` | `element_damage` (`fire`) | `all_enemies` | `"vfx_fireball"` | 생존 적 전체 스폰 |
| `spell_minor_heal` | `hp_heal` | `single_ally` | `"vfx_heal"` | `item_healing_herb` `use_spell_id` 공유 |
| `spell_major_heal` | `hp_heal` | `single_ally` | `"vfx_heal"` | 아군 슬롯 카드 중심 |
| `spell_miracle_heal` | `hp_heal` | `all_allies` | `"vfx_heal"` | 생존 아군 슬롯 전체 |
| `spell_sleep_mist` | `status_inflict` | `single_enemy` | `""` | 전용 VFX 추가 전까지 무연출 |
| `spell_aegis_screen` | `barrier_grant` | `single_ally` | `""` | 전용 VFX 추가 전까지 무연출 |
| `spell_dispel_field` | `buff_debuff` | `single_enemy` | `""` | 전용 VFX 추가 전까지 무연출 |
| `spell_summon_imp` | `summon` | `self` | `""` | 전용 VFX 추가 전까지 무연출 |
| `spell_escape_warp` | `guaranteed_flee` | `self` | `""` | 전용 VFX 추가 전까지 무연출 |
| `spell_iron_ward` | `buff_debuff` | `single_ally` | `""` | 전용 VFX 추가 전까지 무연출 |
| `spell_purify` | `status_cure` | `single_ally` | `""` | 전용 VFX 추가 전까지 무연출 (`item_antidote_vial` 공유) |
| `spell_revive_grace` | `revive` | `single_ally` | `""` | 전용 VFX 추가 전까지 무연출 |

---

## 4. `DataDB` 및 `AssetRegistry` 구현 규칙

### 4.1 `res://scripts/core/data_db.gd`
- 마스터 로드 단계에 `res://data/master/vfx.json`을 추가한다.
- 조회 API 추가:
  - `get_vfx(vfx_id: String) -> Dictionary` (없으면 빈 `Dictionary`)
  - `has_vfx(vfx_id: String) -> bool`
- `validate_all()` 검증 규칙 추가:
  - `vfx.json`의 각 항목은 비어 있지 않은 유일한 `id`와 비어 있지 않은 `scene_path`를 가져야 한다.
  - `spells.json`의 각 항목에서 `vfx_id`가 비어 있지 않다면(`vfx_id != ""`), 반드시 `has_vfx(vfx_id)`가 `true`여야 한다. 비어 있거나 키가 생략된 경우는 유효로 통과시킨다.

### 4.2 `res://scripts/core/asset_registry.gd`
- `load_audio_stream(path)`와 동일한 안전 패턴으로 VFX 로더를 추가한다.
  - `load_vfx_scene(path: String) -> PackedScene`
  - `load_vfx_preset(path: String) -> Resource` (또는 `VFXPreset`)
- 경로가 비어 있거나 `ResourceLoader.exists(path)`가 `false`이거나 타입이 불일치하면 크래시 없이 `null`을 반환하며, 누락 경로당 최대 1회만 `push_warning()`을 출력한다. (헤드리스 테스트 및 에셋 미배치 환경 보호)

---

## 5. 전투 VFX 재생 파이프라인 (`CombatManager` / `CombatUI`)

### 5.1 레이어 및 셰이더 규칙
- 모든 전투 VFX는 `VfxCanvasLayer`(`layer = 2`) 아래에 스폰한다. (`WorldEnvironment.background_canvas_max_layer = 2` 범위이므로 HDR Glow가 자동 적용되며, `CombatHudLayer`(`layer = 10`), `DialogUI`(`layer = 50`), `ScreenTransition`(`layer = 120`) 아래에 유지된다.)
- `ShaderMaterial`과 `CanvasItemMaterial`을 동시에 적용하지 않는다.
- 스폰된 VFX 노드는 재생 종료 시그널/타이머 완료 시 반드시 `queue_free()`로 정리되어 전투 종료 후 잔여 노드가 남지 않아야 한다.

### 5.2 VFX 인스턴스화 규칙 (`CombatUI`)
공용 헬퍼(예: `play_vfx_by_id(vfx_id: String, positions: Array[Vector2])` 및 `play_vfx_direct(scene_path: String, preset_path: String, positions: Array[Vector2])`)를 제공한다.
1. `positions`가 비어 있거나 `scene_path == ""`이면 즉시 반환한다.
2. `AssetRegistry.load_vfx_scene(scene_path)`로 `PackedScene`을 로드한다. `null`이면 안전하게 스킵한다.
3. `preset_path != ""`이면 `AssetRegistry.load_vfx_preset(preset_path)`로 `VFXPreset`을 로드한다. (`preset_path`가 명시됐는데 로드에 실패한 경우 안전하게 스킵한다.)
4. 각 좌표(`pos in positions`)에 인스턴스를 생성해 `VfxCanvasLayer`에 추가하고 `global_position = pos`를 설정한 뒤, `preset`이 있으면 기존 `base_vfx.gd`의 프리셋 적용 인터페이스(`preset` 프로퍼티 또는 `setup(preset)` 메서드 — 기존 코드 시그니처 그대로 사용)로 주입하여 재생한다.
5. 다중 대상(`positions.size() > 1`)일 경우 동시 재생 또는 짧은 시차(`0.06s` 이내)로 재생한다.

### 5.3 스펠 VFX 연결 (`CombatManager` → `CombatUI`)
- 직접 스펠 시전 및 아이템 `use_spell_id` 경유 시전 모두 `spells.json`의 해당 스펠 레코드에서 `vfx_id`를 읽는다.
- `vfx_id == ""`이면 VFX를 스폰하지 않는다. (SFX는 기존 SPEC-14 규칙 그대로 동작한다.)
- **적중/효과 실패 시 억제**: 공격/상태이상 스펠이 회피·무효·대상 부재로 모든 대상에게 실패한 경우 hit VFX를 스폰하지 않는다. (`AudioConfig.should_play_hit_sfx` / `should_play_multi_target_hit_sfx` 정책과 일치시킨다.)
- **`target_scope`별 스폰 좌표 계산**:

| `target_scope` | 스폰 대상 좌표 |
| :--- | :--- |
| `single_enemy` | 대상 몬스터 스프라이트의 화면 중심 좌표 |
| `all_enemies` | 효과가 적용된 생존 적 몬스터 스프라이트들의 중심 좌표 배열 |
| `single_ally` / `self` | 대상 아군의 하단 `PartyBarUI` 슬롯 카드 중심 좌표 |
| `all_allies` | 효과가 적용된 생존 아군들의 `PartyBarUI` 슬롯 카드 중심 좌표 배열 |

- **주의**: 캠프(`Mode.CAMP`)에서 사용하는 회복 스펠(`usable_in`에 `"camp"` 포함)은 전투 씬(`CombatUI`)이 비활성이므로 전투 모드(`Mode.COMBAT`)에서만 전투 VFX를 재생한다.

### 5.4 기본 공격 임시 VFX 연결 (하드코딩 허용)
- 아군 및 몬스터의 **기본 물리 공격** 연출에 임시로 `impact_gold.tres`를 직접 연결한다.
- 코드 상단에 아래 상수와 `TODO` 주석을 명시해 후속 정리 시 교체 지점을 한눈에 찾을 수 있게 한다.

```gdscript
# TODO(VFX-CLEANUP): 기본 공격 VFX 임시 하드코딩. 추후 items.json / monsters_combat.json / audio.json의 attack_vfx_id 데이터 바인딩으로 교체 예정.
const TEMP_BASIC_ATTACK_VFX_SCENE := "res://scenes/vfx/base_vfx.tscn"
const TEMP_BASIC_ATTACK_VFX_PRESET := "res://resources/vfx/impact_gold.tres"
```

- **재생 조건**:
  - 적중(`hits > 0`) 시에만 대상 좌표에 1회 재생한다. (다단 히트 공격에서도 과도한 중복 스폰을 피하기 위해 공격 액션당 1회, 또는 기존 `hit_sfx_id` 재생 타이밍과 동일하게 1회 재생한다.)
  - `0 HIT / MISS` 또는 회피 시에는 `hit_sfx_id`와 동일하게 VFX도 재생하지 않는다.
- **대상 좌표**:
  - 아군 → 적 공격: 대상 몬스터 스프라이트 중심 좌표
  - 몬스터 → 아군 공격: 대상 아군의 `PartyBarUI` 슬롯 카드 중심 좌표
- **전환/입력 가드**: `GameState.is_transitioning == true` 상태에서는 신규 VFX 스폰이나 입력 처리를 진행하지 않는다.

---

## 6. 수락 기준 및 검증

### 6.1 기능 수락 기준
1. `res://data/master/vfx.json`이 생성되고 `DataDB`가 정상 로드하며 `DataDB.validate_all()`이 통과한다.
2. `spells.json`의 `spell_fire_bolt`, `spell_cataclysm_wish` 시전 시 `vfx_fireball`이 대상 적 위치(`single_enemy` / `all_enemies`)에 HDR Glow가 적용된 `VfxCanvasLayer`(`layer = 2`)로 재생된다.
3. `spell_minor_heal`, `spell_major_heal`, `spell_miracle_heal` 시전 시 `vfx_heal`이 대상 아군 `PartyBarUI` 슬롯 카드 위치(`single_ally` / `all_allies`)에 재생된다.
4. `item_flame_staff`, `item_fire_scroll`, `item_healing_herb` 등 `use_spell_id` 보유 아이템을 전투 중 사용할 때 연결된 스펠의 `vfx_id`가 동일하게 재생된다.
5. `vfx_id`가 `""`인 스펠(예: `spell_sleep_mist`, `spell_iron_ward`, `spell_purify`) 시전 시 에러 없이 정상 동작한다.
6. 아군/몬스터 기본 공격 적중 시 `base_vfx.tscn` + `impact_gold.tres`가 대상 위치에 재생되며, `0 HIT / MISS` 시에는 재생되지 않는다.
7. 캠프(`Mode.CAMP`)에서 회복 스펠을 사용해도 전투 UI 참조 에러가 발생하지 않는다.

### 6.2 자동화 테스트 및 검증 명령
`res://scripts/tests/test_runner.gd`에 아래 헤드리스 테스트 케이스를 추가하고 모두 통과시킨다.
- `DataDB`가 `vfx.json`을 로드하고 `vfx_fireball`, `vfx_heal`, `vfx_impact_gold`, `vfx_lightning_orb`, `vfx_slash`를 조회할 수 있는지 검증
- `spells.json`의 13개 스펠 중 지정된 5개(`spell_fire_bolt`, `spell_cataclysm_wish`, `spell_minor_heal`, `spell_major_heal`, `spell_miracle_heal`)의 `vfx_id` 값 및 `DataDB.validate_all()` 통과 검증
- 존재하지 않는 `vfx_id`를 주입했을 때 `DataDB.validate_all()`이 실패를 반환하는지 검증
- `AssetRegistry.load_vfx_scene()` / `load_vfx_preset()`가 누락 경로에 대해 크래시 없이 `null`을 반환하는지 검증
- `items.json`의 `use_spell_id` 보유 아이템(`item_fire_scroll`, `item_healing_herb`)이 대상 스펠의 `vfx_id`로 정상 해석되는지 검증
- 기본 공격 임시 VFX 상수가 `res://scenes/vfx/base_vfx.tscn` 및 `res://resources/vfx/impact_gold.tres`를 가리키는지 검증

실행 명령:
```bash
godot --headless --path . --script res://scripts/tests/test_runner.gd
python tools/validate_localization.py
```

### 6.3 Antigravity 마무리 지침 (필수)
- 구현 및 위 두 검증 명령 통과 후, 반드시 **`res://docs/SPEC_15_LOG.md`**를 작성(변경 파일, 테스트 assertion 수, 주의 사항 기록)하고 **`res://docs/PROJECT_CONTEXT.md`**를 최신 상태(마스터 JSON 12종, `vfx.json` 및 `spells.json` `vfx_id` 구조, 기본 공격 임시 `impact_gold.tres` 하드코딩 메모 포함)로 갱신한다.
