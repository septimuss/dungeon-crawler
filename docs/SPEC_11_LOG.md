# SPEC-11 구현 로그 (추상 스킬 모디파이어 엔진 `SkillModifierEngine` 및 전투 코어 연동)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/SPEC_11_Skill_Modifier_Engine.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 기준)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/systems/skill_modifier_engine.gd` | 신규 | `SkillModifierEngine` (`RefCounted`): 개별 스킬 고유명사·하드코딩 분기 없이 `skills.json`의 `kind`(`S01`), `trigger_phase` 8종(`S02`), 원자 `op` 17종(`S03`), 스케일링 `formula` 4종(`flat`/`linear_lv`/`sqrt_lv` → `GrowthSystem.calc_mastery_bonus()` 재사용/`stat_ratio`, `S04`), 중첩 `stack_mode` 4종(`add`/`mult`/`max`/`override`, `S05`), 조건 필터 `conditions` 8종 AND 평가(`S06`), 액티브 비용 `cost` 6종 검증·차감(`S07`)을 해석·집계·실행 |
| `res://data/master/skills.json` | 수정 | `SPEC-11` 확정 스키마(v2: `kind`, `trigger_phase`, `priority_tier`, `target_scope`, `cost`, `conditions`, `modifiers`)로 확장 및 검증용 대표 스킬 12종(`skill_phys_mastery`, `skill_basic_strike`, `skill_iron_barrier`, `skill_double_strike`, `skill_counter_stance`, `skill_vital_regen`, `skill_blood_slash`, `skill_aegis_ward`, `skill_shadow_craft`, `skill_innocent_grace`, `skill_long_reach`, `skill_beast_slayer`) 수록 |
| `res://scripts/core/data_db.gd` | 수정 | `DataDB.validate_all()`의 `_validate_skills()` 검증 강화: `kind`, `trigger_phase`, `priority_tier`, `target_scope`, `cost.type`, `conditions[].type`, `modifiers[].op`, `modifiers[].formula`(및 `stat_ratio`의 `stat_id`), `modifiers[].stack_mode` 허용 Enum 전수 검사 추가 |
| `res://scripts/combat/combat_unit.gd` | 수정 | `skill_ids`, `skill_battle_uses`, `unlocked_commands`, `on_stat_calc` 파생 보정치(`mod_ac_add`, `mod_hits_add`, `mod_hit_rate_add`, `mod_resist_add`, `mod_element_atk_add`, `mod_element_def_add`, `mod_race_mult_step`, `mod_range_override`), `get_stat()`, `has_status()`, `get_effective_*()`, `reset_battle_skill_state()` 추가 |
| `res://scripts/combat/damage_calculator.gd` | 수정 | `can_reach_target()`에 `range_override` 반영(`get_effective_range()`), `calc_hit_chance_pct()`에 `get_effective_hit_bonus()` 반영 |
| `res://scripts/combat/status_system.gd` | 수정 | `get_status_id_from_key()` 추가 및 `apply_status()`/`resolve_special_attack()`에 `get_effective_status_resist()`/`get_effective_special_resist()`(`resist_add` 포함) 연동 |
| `res://scripts/combat/combat_engine.gd` | 수정 | `SkillModifierEngine` 통합: 전투 개시 `sync_unit_skills` → `on_stat_calc` → `on_battle_start`(장벽 부여), 커맨드 목록 `on_command_select`(`unlock_command`), 물리 공격 `on_before_attack`(사거리/타수/명중) → `on_damage_calc`(물리 배율/피격 경감/속성 공·방%/종족 배가 스텝) → `on_after_hit`(상태·특수공격 부여 및 연격 `MAX_EXTRA_ATTACKS = 3` 상한) → `on_receive_hit`(생존+사거리 반격, 재반격 금지), 라운드 종료 `on_turn_end`(HP 재생), 데이터 주도 `ACTIVE` 스킬 실행 및 전투 종료 시 `skill_battle_uses` 초기화 연결 |
| `res://scripts/combat/combat_manager.gd` | 수정 | `get_combat_unit_for_slot()`, `get_active_data_skills_for_slot()`, `can_use_data_skill()`, `get_data_skill_remaining_uses()`, `is_command_unlocked_for_slot()` 추가; `submit_command()`/`submit_repeat_commands()` 및 `_execute_ally_data_skill()`로 `skills.json` `ACTIVE` 스킬 실행 연동 |
| `res://scripts/combat/combat_ui.gd` | 수정 | 공용 `MenuStyleHelper`(`▶` 화살표 + 전진), `WASD`/방향키 + `Enter`/`Space` + `GameState.is_transitioning` 규격을 유지하며 좌측 `[스킬]` 메뉴에 캐릭터 보유 `ACTIVE` 데이터 스킬(비용/잔여 횟수 및 사용 불가 시 비활성) 표시, `[숨기]`/`[훔치기]` 버튼에 `unlock_command` 해금 게이팅 연동 |
| `res://data/localization/skill_strings.csv` | 수정 | 신규 대표 스킬 10종 `name_key`/`desc_key` 20개(`ko`/`en`) 등록 |
| `res://data/localization/ui_strings.csv` | 수정 | 연격·반격·HP 재생·비용 부족 로그 및 스킬 비용 표기 문자열 키 11개(`ko`/`en`) 등록 |
| `res://scripts/tests/test_runner.gd` | 수정 | `SPEC-11` 확장 스키마 반영 및 `S01`~`S07` 전 규칙 검증 5개 스위트 추가 → 총 36개 스위트, 486개 자동 검증 통과 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `scripts/systems/skill_modifier_engine.gd`, `test_runner.gd` 검증 수량(486 assertions), `SPEC-11` 완료 마일스톤 및 차기 로드맵(`SPEC-12`) 최신화 |

---

## 2. 아키텍처 준수 확인

- **신규 Autoload 없음**: `LocalizationManager` 외 신규 Autoload 없이 `SkillModifierEngine`을 순수 `RefCounted`로 구현해 씬 트리 없이 헤드리스 검증 가능.
- **데이터 주도 원칙**: 엔진 코드에 개별 스킬 고유명사·하드코딩 분기 없음(`kind`/`trigger_phase`/`conditions`/`cost`/`modifiers` 해석 전용).
- **기존 레이어 및 UI 통일 규격 유지**: `VfxCanvasLayer=2`, `CombatHudLayer=10`, `DialogUI=50`, `ScreenTransition=120`, 공용 `PartyBarUI`·`StandingPortraitUI`·`MenuStyleHelper`(`▶`), `Enter` 확정 / `Space` 취소 분리, `GameState.is_transitioning` 입력 차단 유지.

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 284 string keys across 6 CSV files, 1 dialog files, and 7 master files.` (exit code `0`)
- **메인 씬 헤드리스 부팅 점검 (`godot --headless --path . --quit-after 5`)**:
  - 스크립트 오류·경고 0건, 정상 종료 (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **486 / 486 항목 통과 (0 failed, 0 script errors, exit code `0`)**
  - 기존 31개 스위트 전량 회귀 통과 + 신규 `SPEC-11` 5개 스위트 통과:
    1. `test_skill_db_schema_validation`: `skills.json` v2 확장 스키마 0 에러 로드 및 잘못된 `kind`/`trigger_phase`/`cost.type`/`conditions[].type`/`op`/`formula`/`stack_mode`/`stat_id` 전수 탐지 확인.
    2. `test_skill_formulas_and_stack_modes`: `flat`/`linear_lv`/`sqrt_lv`(`GrowthSystem.calc_mastery_bonus()` 일치)/`stat_ratio` + `cap` 및 `add`/`mult`/`max`/`override` 중첩 집계 확인.
    3. `test_skill_conditions_and_costs`: `conditions` 8종 AND 평가(`is_innocent`, `has_tag`, `is_front_row`, `is_back_row`, `hp_below_pct`, `is_hidden`, `target_has_status`, `equip_tag` 안전 `false`) 및 `cost` 6종(`none`, `hp_flat`, `hp_pct`, `level_drain`, `uses_per_battle`, `spell_slot`) 자결 방지·차감 확인.
    4. `test_skill_combat_hooks_passive_and_reaction`: `on_stat_calc`(`ac_add`, `resist_add`), `on_battle_start`(`barrier_stack_grant`), `on_before_attack`(`range_override`), `on_damage_calc`(`phys_dmg_mult_pct`, `race_mult_step`, `element_def_add`), `on_after_hit`(`extra_attack_chance` + `MAX_EXTRA_ATTACKS=3` 상한), `on_receive_hit`(`counter_attack_chance` + 재반격 금지 + 사거리 외 불발), `on_turn_end`(`turn_hp_regen`) 확인.
    5. `test_skill_active_command_and_unlock`: `ACTIVE` 스킬 비용 차감·횟수 소진 차단·전투 종료 초기화, `unlock_command` 기반 커맨드 해금 및 `CombatUI` 좌측 `[스킬]` 목록/비용 표기·버튼 게이팅·`Enter`/`Space` 조작 통합 확인.
- **SPEC-07.8.1 회귀 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed, exit code `0`)**
