# SPEC-15 구현 로그 (스펠 데이터 주도 VFX 연결 및 기본 공격 임시 VFX 적용)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/SPEC_15_Spell_VFX_Binding.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 기준)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://data/master/vfx.json` | 신규 | `version: 1`, 초기 VFX 레지스트리 5종(`vfx_fireball`, `vfx_heal`, `vfx_lightning_orb`, `vfx_impact_gold`, `vfx_slash`) 정의 (`id`, `scene_path`, `preset_path`, `scale`, `offset_y`) |
| `res://data/master/spells.json` | 수정 | 13개 스펠 전체에 선택 필드 `vfx_id` 추가 — 5개 매핑(`spell_fire_bolt`·`spell_cataclysm_wish` → `"vfx_fireball"`, `spell_minor_heal`·`spell_major_heal`·`spell_miracle_heal` → `"vfx_heal"`), 나머지 8개는 `""` |
| `res://scripts/core/data_db.gd` | 수정 | `vfx.json` 로드 및 O(1) 조회 API(`get_vfx()`, `has_vfx()`, `get_all_vfx()`), `validate_all()`에 `_validate_vfx()`(`id` 비어있지 않음·중복 금지·`scene_path` 필수) 및 `_validate_spells()`의 비어있지 않은 `vfx_id` 참조 무결성 검증 추가 |
| `res://scripts/core/asset_registry.gd` | 수정 | 안전 폴백 VFX 로더 `load_vfx_scene(path) -> PackedScene`, `load_vfx_preset(path) -> VFXPreset` 및 `clear_cache()` 정리 추가 (경로 누락·타입 불일치 시 경로당 최초 1회 경고 후 `null` 반환) |
| `res://scripts/combat/combat_manager.gd` | 수정 | 기본 물리 공격 임시 상수(`TEMP_BASIC_ATTACK_VFX_SCENE`, `TEMP_BASIC_ATTACK_VFX_PRESET`, `# TODO(VFX-CLEANUP)` 명시), `spell_vfx_requested`·`direct_vfx_requested` 시그널 및 `_can_emit_combat_vfx()`(`Mode.COMBAT`·`not is_transitioning` 가드) 추가; 아군 `ATTACK`/`AMBUSH`·스펠 직접 시전·아이템 `use_spell_id` 시전·몬스터 기본 공격 전 경로에 VFX 트리거 연동 (명중/효과 적용 시 1회 재생, `0 HIT / MISS`·회피·전원 무효/미명중·`vfx_id == ""` 시 억제) |
| `res://scripts/combat/combat_ui.gd` | 수정 | `spell_vfx_requested`·`direct_vfx_requested` 시그널 연결 및 `play_vfx_by_id()`·`play_vfx_direct()` 구현 (`VfxCanvasLayer layer = 2` 하위 스폰, `BaseVFX.play_preset(..., true)` / `SkillVfxBase.play()` 자동 정리 + 안전 타이머, 단일/전체 적 스프라이트 중심 및 단일/전체 아군 `PartyBarUI` 슬롯 카드 중심 좌표 해석, 전투 종료 시 `_clear_vfx_layer()` 일괄 정리, 검증용 `get_vfx_spawn_history()` 훅) |
| `res://scripts/tests/test_runner.gd` | 수정 | `SPEC-15` 신규 2개 스위트(#59~#60) 추가 → 총 60개 스위트, **750개 자동 검증 통과** |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | 마스터 JSON 12종(`vfx.json` 포함), `spells.json` `vfx_id` 구조, 기본 공격 임시 `impact_gold.tres` 하드코딩 메모(`TODO(VFX-CLEANUP)`), `test_runner.gd` 750 assertions 및 `SPEC-15` 완료 마일스톤 최신화 |

---

## 2. 아키텍처 준수 및 주의 사항

- **Autoload 정책 엄수**: `LocalizationManager` 단일 Autoload 유지. VFX 조회·검증은 `DataDB`, 리소스 캐시/안전 폴백은 `AssetRegistry`, 스폰·재생은 `CombatUI`의 `VfxCanvasLayer`(`layer = 2`)가 담당.
- **렌더링·HDR Glow·셰이더 규격 보존**:
  - 모든 전투 VFX는 `WorldEnvironment`(`background_canvas_max_layer = 2`) 범위 내인 `VfxCanvasLayer`(`layer = 2`) 하위에만 스폰되며, `CombatHudLayer`(`layer = 10`), `DialogUI`(`layer = 50`), `ScreenTransition`(`layer = 120`) 위를 침범하지 않는다.
  - 기존 `BaseVFX`(`ShaderMaterial` + `vfx_master_add.gdshader` / `vfx_master.gdshader`)와 `SkillVfxBase`(`vfx_fireball.tscn`, `vfx_heal.tscn`)를 그대로 호출하며 `ShaderMaterial`·`CanvasItemMaterial` 혼용을 발생시키지 않는다.
- **전환·캠프·미명중 가드**:
  - `GameState.current_mode != GameState.Mode.COMBAT` (예: 던전 캠프 `Mode.CAMP`의 회복 스펠 사용) 또는 `GameState.is_transitioning == true` 상태에서는 전투 VFX 시그널 발행 및 스폰을 즉시 차단한다.
  - 스펠의 `vfx_id == ""`이거나 전 대상이 무효/면역/회피(`0 HIT / MISS`)일 때는 VFX를 스폰하지 않는다.
- **임시 하드코딩 및 후속 정리 지점 (`TODO(VFX-CLEANUP)`)**:
  - 아군·몬스터 기본 물리 공격은 `scripts/combat/combat_manager.gd` 상단의 `TEMP_BASIC_ATTACK_VFX_SCENE` (`res://scenes/vfx/base_vfx.tscn`) 및 `TEMP_BASIC_ATTACK_VFX_PRESET` (`res://resources/vfx/impact_gold.tres`)로 임시 직결되어 있다.
  - 추후 후속 스펙에서 `items.json`, `monsters_combat.json`, `audio.json`에 이미 예약된 `attack_vfx_id` 데이터 바인딩으로 교체해야 하며, 본 스펙에서는 해당 기존 필드들을 삭제·수정하지 않고 보존했다.
- **비목표 범위 엄수**: `skills.json` VFX 바인딩, 신규 VFX 에셋/프리셋 제작, `VFXPreview.tscn` 수정, `save.json` 및 로컬라이제이션 CSV 변경은 수행하지 않았다.

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 477 string keys across 7 CSV files, 1 dialog files, and 12 master files.` (exit code `0`)
- **헤드리스 리소스 임포트 (`godot --headless --path . --import`)**:
  - 오류 0건 (exit code `0`)
- **메인 씬 헤드리스 부팅 점검 (`godot --headless --path . --quit-after 5`)**:
  - 스크립트 오류 0건, 정상 종료 (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **750 / 750 항목 통과 (60개 스위트, 0 failed, 0 script errors, ObjectDB/리소스 누수 경고 0건, exit code `0`)**
  - 기존 58개 스위트 전량 회귀 통과 + 신규 `SPEC-15` 2개 스위트 통과:
    1. `test_vfx_db_and_asset_registry` (#59): `vfx.json` 5종 로드·조회(`vfx_fireball`, `vfx_heal`, `vfx_lightning_orb`, `vfx_impact_gold`, `vfx_slash`), `spells.json` 13개 중 5개 매핑 + 8개 빈 문자열 확인, `DataDB.validate_all()` 정상 통과 및 미등록 `vfx_id` 주입 시 오류 탐지, `AssetRegistry.load_vfx_scene()`/`load_vfx_preset()` 정상 로드·누락 경로 안전 `null` 폴백, `items.json` `use_spell_id`(`item_fire_scroll`, `item_healing_herb`, `item_flame_staff`) → 스펠 `vfx_id` 해석, `CombatManager` 기본 공격 임시 상수(`base_vfx.tscn`, `impact_gold.tres`) 검증.
    2. `test_spell_and_basic_attack_vfx_combat_integration` (#60): `spell_fire_bolt`(`single_enemy`)·`spell_cataclysm_wish`(`all_enemies`) → `vfx_fireball`, `spell_minor_heal`(`single_ally`)·`spell_miracle_heal`(`all_allies`) → `vfx_heal`, `item_fire_scroll`·`item_healing_herb` `use_spell_id` 전투 VFX 스폰, `vfx_id == ""` 스펠(`spell_sleep_mist`, `spell_iron_ward`, `spell_purify`) 무에러 비스폰, 아군/몬스터 기본 공격 적중 시 `impact_gold.tres` 1회 스폰 및 `0 HIT / MISS` 억제, `VfxCanvasLayer`(`layer = 2`) 배치 및 `is_transitioning` / `Mode.CAMP` 차단, 전투 종료 시 VFX 정리 검증.
- **SPEC-07.8.1 회귀 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed, exit code `0`)**
