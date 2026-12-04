# SPEC-12 구현 로그 (데이터 주도 마법 시스템 `SpellSystem`, 전직 승계, 캠프 자동 회복 및 주점 `[스펠]` 연동)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/SPEC_12_Spell_And_CampAutoHeal.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 기준)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://data/master/spell_schools.json` | 신규 | 세계관 비의존 마법 계통 마스터 테이블(`school_a`: 주스탯 `int`, `school_b`: 주스탯 `pie` — 코드 Enum 고정 금지, `M01`) |
| `res://data/master/spells.json` | 신규 | 9종 효과 카테고리(`element_damage`, `hp_heal`, `status_inflict`, `status_cure`, `revive`, `buff_debuff`, `barrier_grant`, `summon`, `guaranteed_flee`) 및 `forgets_on_use: true`·캠프 회복용(`usable_in: ["combat", "camp"]`) 대표 주문 13종 수록 (`M04`, `M05`, `M06`) |
| `res://data/master/classes.json` | 수정 | `class_02`(`school_b`) 및 `class_03`(`basic`, `school_a`)에 `spell_schools` 및 `spell_growth` 메타(`unlock_lv_step`, `slots_per_level`) 확장 (`M02`) |
| `res://scripts/core/data_db.gd` | 수정 | `spell_schools.json`, `spells.json` 로드(`load_all`/`load_from_dicts`), `get_spell_school()`/`get_spell()`/`get_spells_by_school_tier()` 조회, `validate_all()`에 계통 `primary_stat`·주문 `school_id`/`tier(1..7)`/`usable_in`/`target_scope`/`priority_tier`/`effect_type` 및 `classes.spell_schools` 참조 무결성 검사 추가 |
| `res://scripts/systems/spell_system.gd` | 신규 | `SpellSystem` (`RefCounted`): 레벨업 자동 습득·슬롯 성장(상한 9, 주스탯 보정, `M02`), 전직 시 `learned_spells` 유지 + 타 계통 슬롯 압축 `min(old_max, 3, learned_count)`(`M03`), 위력·저항 공식(`base_power + 주스탯*stat_scale + Lv*lv_scale` + `SkillModifierEngine` `spell_dmg_mult_pct` + 속성 공·방% + `spell_resist` 100% 무효 / >100% 흡수, `M06`), 9종 전투 주문 실행 및 `forgets_on_use` 영구 슬롯 `-1`(`M04`, `M05`) |
| `res://scripts/systems/camp_auto_heal_system.gd` | 신규 | `CampAutoHealSystem` (`RefCounted`): `CampAutoHealRule`(`hp_threshold_pct`, `low_tier_first` / `high_tier_first` / `preferred_ids`, `reserve_slots_by_tier`, `forgets_on_use` 자동 제외) 기반 원버튼 파티 회복(`M07`) 및 캠프 식사/요리 확장 훅 `execute_camp_meal_hook()` 예약(`M08`) |
| `res://scripts/data/character_data.gd` | 수정 | `learned_spells: Array[String]`(중복 방지 `learn_spell`/`has_learned_spell`/`get_learned_spells`) 추가 및 `to_dict()`/`from_dict()` 직렬화·구버전 세이브 누락 하위 호환 지원 |
| `res://scripts/party_manager.gd` | 수정 | `camp_auto_heal_rule: Dictionary` 추가 및 기본 파티 `mage`(`class_03`, `school_a`)·`priest`(`school_b`) 초기 주문/슬롯 설정, `to_dict()`/`from_dict()` 직렬화 및 구버전 세이브 안전 기본값 초기화 |
| `res://scripts/save_manager.gd` | 수정 | v2 세이브 페이로드에 `camp_auto_heal_rule` 포함(구버전 세이브 누락 시 크래시 없이 안전 기본값 복원) |
| `res://scripts/systems/growth_system.gd` | 수정 | `create_character()` 및 `process_inn_level_up()`에 `SpellSystem.apply_level_up_spells()` 연동 (`M02`) |
| `res://scripts/systems/class_change_system.gd` | 수정 | `change_class()`에 `SpellSystem.apply_class_change_inheritance()` 연동 (`M03`) |
| `res://scripts/combat/combat_unit.gd` | 수정 | `spell_resists: Dictionary` 및 `get_effective_spell_resist()` 추가 (`M06`) |
| `res://scripts/combat/combat_engine.gd` | 수정 | `spell_sys: SpellSystem` 통합, `action == "spell"` 실행(`_exec_spell`, `cast_combat_spell_for_unit`, 부활 대상 사망 아군 해결, `SILENCE` 시전 차단, `priority_tier` 자동 매핑) |
| `res://scripts/combat/combat_manager.gd` | 수정 | `ActionType.SPELL`, `get_combat_spells_for_slot()`, `can_cast_combat_spell()`, `get_spell_slot_for_slot()`, `_execute_ally_spell()` 추가 및 리피트 히스토리 연동 |
| `res://scripts/combat/combat_ui.gd` | 수정 | 기존 공용 `MenuStyleHelper`(`▶`)·`Enter`/`Space`·`is_transitioning` 규격을 유지하며 좌측 `[스킬]` 서브메뉴에 습득 전투 주문(계통·티어·잔여 슬롯 `current/max`, 망각 `[1회]` 표기, 침묵/슬롯 0 비활성) 및 부활/아군/적 타겟 선택 연결 |
| `res://scripts/town/town_ui.gd` | 수정 | `ScreenState.TAVERN_STATUS_SPELLS` 추가(인덱스 `13`, 기존 `0..12` 무변경), `TAVERN_STATUS_RESULT` 좌측 `[스펠]` 메뉴 활성화(`▶` 스타일·`Enter` 열람·`Space` 복귀, 고정 `760 × 450` 패널 및 `StandingPortraitUI` 하위 레이어 유지), `on_camp_auto_heal_pressed()` 원버튼 자동 회복 + `ModalPopup(Notice)` 결과 표시 연결 |
| `res://tools/validate_localization.py` | 수정 | `skill_strings.csv` 허용 접두사에 `SPELL_`, `SCHOOL_` 추가 |
| `res://data/localization/skill_strings.csv` | 수정 | 계통 2종(`SCHOOL_*`) 및 주문 13종(`SPELL_*_NAME`/`_DESC`) 28키(`ko`/`en`) 등록 |
| `res://data/localization/character_strings.csv` | 수정 | `CLASS_CLASS_03_NAME`(`ko`/`en`) 등록 |
| `res://data/localization/ui_strings.csv` | 수정 | 주점 스펠 패널, 캠프 자동 회복, 전투 주문 로그 18키(`ko`/`en`) 등록 |
| `res://scripts/tests/test_runner.gd` | 수정 | 주점 `[스펠]` 활성화 반영 + `SPEC-12` 5개 스위트(`M01`~`M08`) 추가 → 총 41개 스위트, 548개 자동 검증 통과 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | 마스터 JSON 9종·`SpellSystem`/`CampAutoHealSystem`·`test_runner.gd` 548 assertions·`SPEC-12` 완료 마일스톤 최신화 |

---

## 2. 아키텍처 준수 확인

- **신규 Autoload 없음**: `LocalizationManager` 외 신규 Autoload 없이 `SpellSystem`과 `CampAutoHealSystem`을 순수 `RefCounted`로 구현해 씬 트리 없이 헤드리스 검증 가능.
- **세계관 비의존 데이터 주도 설계**: 계통(`school_a`, `school_b`) 및 주문 13종을 JSON 데이터로 분리하고 코드 Enum 하드코딩을 배제.
- **전역 UI 통일 규격 유지**: 주점 `[스펠]` 패널(`760 × 450` 고정, `StandingPortraitUI` 하위 레이어 유지), 공용 `MenuStyleHelper`(`▶` 화살표 + 전진), `ModalPopup(Notice)`, `Enter` 확정 / `Space` 취소 분리, `GameState.is_transitioning` 입력 차단 준수.

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 331 string keys across 6 CSV files, 1 dialog files, and 9 master files.` (exit code `0`)
- **메인 씬 헤드리스 부팅 점검 (`godot --headless --path . --quit-after 5`)**:
  - 스크립트 오류·경고 0건, 정상 종료 (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **548 / 548 항목 통과 (0 failed, 0 script errors, exit code `0`)**
  - 기존 36개 스위트 전량 회귀 통과 + 신규 `SPEC-12` 5개 스위트 통과:
    1. `test_spell_db_and_level_up_learning`: `spell_schools.json`/`spells.json` 0 에러 로드, 잘못된 `school_id`/`effect_type`/`tier`/`primary_stat`/`usable_in` 탐지, 여관 레벨업 시 주문 자동 습득 및 슬롯 성장(상한 9) 확인.
    2. `test_spell_class_change_inheritance`: 전직 시 `learned_spells` 100% 유지 및 타 계통 슬롯 `min(old_max, 3, learned_count)` 압축(경계 케이스 `min(9,3,4)=3`, `min(1,3,2)=1` 포함) 확인.
    3. `test_spell_combat_effects_and_forgets`: 9종 효과(`element_damage` + `spell_dmg_mult_pct` + 150% 흡수 + 100% `spell_resist` 무효, `hp_heal`, `status_inflict`/`cure`, 무패널티 확정 `revive`, `buff_debuff` 적용/초기화, `barrier_grant`, `summon`, `guaranteed_flee`), `forgets_on_use` 영구 슬롯 `-1`, `SILENCE` 시전 차단 및 `CombatUI` 주문 목록/`[1회]`/슬롯 0 비활성 연동 확인.
    4. `test_camp_auto_heal_rule`: `hp_threshold_pct`, `low_tier_first`/`high_tier_first`/`preferred_ids`, `reserve_slots_by_tier` 보존 하한, `forgets_on_use` 자동 제외, `execute_camp_meal_hook()` 안전 반환 확인.
    5. `test_tavern_status_spell_menu_and_save_compat`: 주점 `TAVERN_STATUS_RESULT` `[스펠]` 메뉴 열람/복귀(`760×450` 고정·스탠딩 유지·`is_transitioning` 차단), 원버튼 자동 회복 + `ModalPopup(Notice)`, `learned_spells`/`camp_auto_heal_rule` 라운드트립 및 구버전 세이브 누락 하위 호환 확인.
- **SPEC-07.8.1 회귀 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed, exit code `0`)**
