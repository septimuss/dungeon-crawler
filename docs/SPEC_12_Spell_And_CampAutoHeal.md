# SPEC-12: 데이터 주도 마법 시스템 (`SpellSystem`), 전직 승계, 캠프 자동 회복 및 주점 `[스펠]` 연동 (`M01`~`M08`)

* **문서 위치**: `res://docs/SPEC_12_Spell_And_CampAutoHeal.md`
* **선행 기준선**: `SPEC-11` (`SkillModifierEngine`, `CombatEngine`, `GrowthSystem`, `ClassChangeSystem`, 486 assertions PASS, `SPEC-09.6.1` 공용 UI 규격 완료)
* **의사결정 원천**: `system_direction` — `07_마법_특수자원_결정사항` (`M01`~`M08` 전원 A안 확정)
* **대상 환경**: Godot 4.7.2 / GDScript (Forward+ D3D12, 정적 타이핑 필수)

---

## 1. 목표 및 범위 (Scope)

본 스펙은 `CharacterData`에 기구현된 계통별 1~7단계 횟수제 `spell_slots` 위에 **세계관 비의존 마법 마스터 테이블(`spell_schools.json`, `spells.json`), 레벨업 자동 습득/슬롯 성장, 전직 시 슬롯 압축 승계, 전투 시전, 캠프 자동 회복(`CampAutoHealRule`), 주점 상태창 `[스펠]` 메뉴 활성화**를 구축하는 것을 목표로 한다.

### 1.1 구현 대상 (In-Scope)

1. **추상 마법 마스터 JSON 및 `DataDB` 확장**:
   * `res://data/master/spell_schools.json` (계통 정의 및 주스탯 매핑 — 코드 Enum 고정 금지, `M01`)
   * `res://data/master/spells.json` (8종 핵심 효과 카테고리 검증용 대표 주문 샘플 수록, `M04`)
   * `DataDB.load_all()` 및 `validate_all()`에 계통·주문 스키마 및 참조 무결성 검사 추가.
2. **`CharacterData` 습득 주문 추적 및 `SaveManager` v2 하위 호환**:
   * `learned_spells: Array[String]` (중복 없는 습득 주문 ID 목록) 및 `camp_auto_heal_rule: Dictionary` (파티/세이브 단위 설정) 추가.
3. **`SpellSystem` (`res://scripts/systems/spell_system.gd`, `RefCounted`)**:
   * 레벨업 시 직업별 습득 곡선에 따른 주문 자동 습득 및 슬롯 최대치(상한 9, 주스탯 보정) 성장 (`M02`).
   * 전직 시 습득 주문 유지 + 타 계통 슬롯 최대치 압축(`min(기존 max, 3, 해당 단계 습득 주문 수)`) (`M03`).
   * 8종 핵심 주문 효과 실행 및 위력·저항 공식(`base_power` + 레벨/주스탯 + `SkillModifierEngine` `spell_dmg_mult_pct` + 속성 공·방% + 주문 저항) (`M04`, `M06`).
   * `forgets_on_use` 영구 슬롯 `-1` 소비 (`CharacterData.consume_spell_slot()` 연동) (`M05`).
4. **`CampAutoHealSystem` (`res://scripts/systems/camp_auto_heal_system.gd`, `RefCounted`)**:
   * `CampAutoHealRule`(회복 기준 HP 비율, 우선순위 모드 `low_tier_first` / `high_tier_first` / `preferred_ids`, 티어별 보존 슬롯 하한) 기반 원버튼 파티 회복 (`M07`).
   * 캠프 식사/요리 확장 훅(`execute_camp_meal_hook()` 인터페이스 예약, `M08`).
5. **전투(`CombatEngine`/`CombatUI`) 및 주점(`TownUI`) 연동**:
   * 전투 중 `INPUT_PHASE`에서 `[주문]`(또는 `[스킬]` 하위 주문 탭)으로 습득 주문 시전 및 슬롯 소비.
   * 주점 `TAVERN_STATUS_RESULT` 좌측 비활성 `[스펠]` 메뉴 활성화(보유 계통별 1~7단계 슬롯 및 습득 주문 목록 열람) 및 캠프/마을 원버튼 자동 회복 트리거 연결 (`M08`).
6. **헤드리스 테스트 확장 (`res://scripts/tests/test_runner.gd`)**:
   * 기존 486개 테스트 회귀 유지 + `M01`~`M08` 전 규칙 단위·통합 검증 추가.

### 1.2 비목표 (Out-of-Scope)

* 탐색 유틸리티 주문(부유·매핑·던전 귀환 등) — 던전 기믹 도메인에서 확장 (`M04` A안)
* 캠프 식사/요리 실제 회복 로직 및 요리 아이템 — 장비/아이템 도메인 이후 구현 (`M08` A안)
* 전체 세계관 수십 종 주문 대량 입력 (8종 효과 카테고리 검증용 대표 샘플만 작성)

---

## 2. 아키텍처 및 프로젝트 제약 준수 사항

* **Autoload 억제**: `LocalizationManager` 외 신규 Autoload를 추가하지 않는다. `SpellSystem`과 `CampAutoHealSystem`은 순수 `RefCounted`로 구현해 씬 트리 없이 `godot --headless` 단위 테스트가 가능해야 한다.
* **정적 타이핑**: 모든 신규·수정 GDScript는 명시적 타입 힌트를 준수한다.
* **전역 UI 통일 규격 준수**: 주점 `[스펠]` 열람 패널, 캠프 자동 회복 설정, 전투 주문 목록 모두 공용 `MenuStyleHelper`(`▶` 화살표 + 전진), 고정 사이즈(`1280 × 720` 기준, 가변 리사이즈 금지), `WASD`/방향키, `Enter` 확정, `Space` 취소, `GameState.is_transitioning` 입력 차단을 준수한다.
* **로컬라이제이션**: 신규 계통·주문(`SPELL_*`, `SCHOOL_*`) 및 자동 회복 UI 키를 `res://data/localization/skill_strings.csv` / `ui_strings.csv`에 `ko`/`en`으로 등록하고 `python tools/validate_localization.py`를 통과해야 한다.
* **세이브 하위 호환**: `learned_spells`, `camp_auto_heal_rule`이 누락된 기존 `save.json` 로드 시 크래시 없이 안전 기본값으로 초기화한다.

---

## 3. 확정 스키마 및 상세 구현 명세 (`M01`~`M08`)

### 3.1 마스터 JSON 스키마 (`res://data/master/`)

1. **`spell_schools.json` (`M01`)**:
   * 최소 2종 검증 샘플(`school_a`: 주스탯 `int`, `school_b`: 주스탯 `pie`).
   ```json
   {
     "id": "school_a",
     "name_key": "SCHOOL_A_NAME",
     "primary_stat": "int",
     "resist_key": "school_a"
   }
   ```
2. **`spells.json` (`M04`, `M05`, `M06`)**:
   * 최소 8~10종 대표 샘플(8종 효과 카테고리 + `forgets_on_use: true` 1종 이상 포함).
   ```json
   {
     "id": "spell_fire_bolt",
     "name_key": "SPELL_FIRE_BOLT_NAME",
     "desc_key": "SPELL_FIRE_BOLT_DESC",
     "school_id": "school_a",
     "tier": 1,
     "usable_in": ["combat"],
     "target_scope": "single_enemy",
     "priority_tier": "NORMAL",
     "forgets_on_use": false,
     "effect_type": "element_damage",
     "element_id": "fire",
     "base_power": 12,
     "stat_scale": 1.2,
     "lv_scale": 0.5,
     "params": {}
   }
   ```
   * **`effect_type` 8종 (`M04`)**:
     1. `"element_damage"` (속성 피해)
     2. `"hp_heal"` (HP 회복 — `usable_in`에 `"camp"` 포함 가능)
     3. `"status_inflict"` (상태이상 부여 — `params.status_id`, `params.base_chance_pct`)
     4. `"status_cure"` (상태이상 치료 — `params.status_ids` 또는 `["all"]`)
     5. `"revive"` (확정 부활 — 실패·패널티 없음, `DEAD → ALIVE`, `params.hp_pct`)
     6. `"buff_debuff"` (버프/디버프/초기화 — `params.mode`: `"apply"` | `"clear_all"`, `params.buff_id`, `params.delta`, `params.max_cap`)
     7. `"barrier_grant"` (장벽 부여 — `params.barrier_type`: `"drain"` | `"breath"`, `params.stacks`)
     8. `"summon"` (전투 한정 `+1` 소환 — `params.monster_id`)
     9. `"guaranteed_flee"` (확정 도주 — `CombatEngine.attempt_flee(true)` 호출)
3. **`classes.json` 확장 (`M02`)**:
   * 기존 `spell_schools`와 함께 `spell_growth` 메타(예: `{ "school_a": { "unlock_lv_step": 2, "slots_per_level": 1 } }`)를 선택 필드로 지원해 레벨업 시 단계 해금과 슬롯 성장을 데이터로 제어한다.

### 3.2 `SpellSystem` (`res://scripts/systems/spell_system.gd`)

* **`apply_level_up_spells(character: CharacterData, data_db: DataDB) -> Dictionary` (`M02`)**:
  * `GrowthSystem.process_inn_level_up()` 내부에서 레벨업 시 호출.
  * 현재 직업의 `spell_schools` 및 `spell_growth` 규칙에 따라 해금된 티어(`1..7`)의 `spells.json` 주문을 `character.learned_spells`에 자동 추가.
  * 해당 티어 슬롯 `max`를 증가(주스탯 보정 반영, 상한 `9` 클램프)하고 `current = max`로 동기화.
* **`apply_class_change_inheritance(character: CharacterData, new_class_id: String, data_db: DataDB) -> void` (`M03`)**:
  * `ClassChangeSystem.change_class()` 내부에서 호출.
  * `character.learned_spells`는 **전부 유지**한다.
  * 신규 직업의 `spell_schools`에 포함되지 않은 타 계통의 각 단계(`1..7`) 슬롯 최대치를 아래 공식으로 압축한다:
    $$\text{new\_max} = \min(\text{old\_max},\; 3,\; \text{learned\_count\_in\_school\_tier})$$
  * `current = min(current, new_max)`로 보정한다.
* **`calc_spell_power(caster: CombatUnit, spell_def: Dictionary, data_db: DataDB, skill_engine: SkillModifierEngine) -> float` (`M06`)**:
  * `raw = base_power + caster.get_stat(school.primary_stat) * stat_scale + caster.level * lv_scale`
  * `SkillModifierEngine`의 `on_damage_calc`에서 집계한 `spell_dmg_mult_pct` 적용.
* **`cast_combat_spell(caster: CombatUnit, targets: Array[CombatUnit], spell_id: String, engine: CombatEngine, data_db: DataDB, rng: RandomNumberGenerator) -> Dictionary` (`M04`, `M05`, `M06`)**:
  * 침묵(`SILENCE`) 상태이거나 슬롯 부족 시 시전 불가.
  * `character.consume_spell_slot(school_id, tier, spell_def.forgets_on_use)` 호출(`forgets_on_use == true`면 해당 단계 `max` 영구 `-1`).
  * `effect_type`별 실행:
    * `element_damage`: `DamageCalculator.apply_element_and_race_multipliers()` + 대상 `spell_resist[school.resist_key]` 반영(100% 무효 / >100% 흡수).
    * `hp_heal` / `revive` / `status_inflict` / `status_cure` / `buff_debuff` / `barrier_grant` / `summon` / `guaranteed_flee`: 기존 `CombatEngine`·`StatusSystem`·`CharacterData` 메서드에 위임.

### 3.3 `CampAutoHealSystem` (`res://scripts/systems/camp_auto_heal_system.gd`) (`M07`, `M08`)

* **`CampAutoHealRule` 딕셔너리 구조**:
  ```gdscript
  {
    "hp_threshold_pct": 80,           # 이 비율 미만인 생존 아군만 회복 대상
    "priority_mode": "low_tier_first", # "low_tier_first" | "high_tier_first" | "preferred_ids"
    "preferred_spell_ids": [],        # priority_mode == "preferred_ids"일 때 우선 탐색
    "reserve_slots_by_tier": { 1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0 } # 티어별 최소 보존 슬롯
  }
  ```
* **`execute_auto_heal(party_slots: Array, rule: Dictionary, data_db: DataDB) -> Dictionary`**:
  * `hp_threshold_pct` 미만인 생존 파티원이 남아 있고, `reserve_slots_by_tier[tier]` 초과 잔여 슬롯을 가진 시전자와 `usable_in`에 `"camp"`가 포함된 `hp_heal` 주문이 존재하는 동안 반복 실행.
  * `forgets_on_use == true`인 주문은 자동 회복 대상에서 자동 제외(플레이어 의도 없는 영구 손실 방지).
  * 실행 결과 요약(`{ "casts": int, "total_healed": int, "logs": Array[Dictionary] }`) 반환.
* **캠프 식사/요리 확장 훅 (`M08`)**:
  * `execute_camp_meal_hook(_party_slots: Array, _meal_id: String) -> Dictionary` 시그니처만 예약(미구현 안전 반환).

### 3.4 전투(`CombatUI`) 및 주점(`TownUI`) UI 연동

* **전투 `CombatUI`**:
  * `INPUT_PHASE`에서 습득 주문 목록(계통·티어·잔여 슬롯 `current/max`, 망각 주문 `[1회]` 표시, 침묵/슬롯 0 비활성) 선택 → 타겟 선택 → `CombatEngine` 실행.
* **주점 `TownUI`**:
  * `TAVERN_STATUS_RESULT` 좌측 `[스펠]` 메뉴 활성화: 선택 시 우측/중앙 고정 패널에 계통별 1~7단계 슬롯(`current / max`) 및 습득 주문 목록 표시(`Space`로 상태창 복귀, 스탠딩 하위 레이어 유지).
  * 마을/주점(또는 캠프 테스트 버튼)에서 `CampAutoHealSystem.execute_auto_heal()` 원버튼 실행 및 공용 `ModalPopup(Notice)`로 회복 결과 표시.

### 3.5 헤드리스 테스트 확장 (`res://scripts/tests/test_runner.gd`)

기존 486개 테스트를 유지하고 아래 `SPEC-12` 검증 스위트를 추가한다:

1. `test_spell_db_and_level_up_learning()`: `spell_schools.json`/`spells.json` 0 에러 로드, 잘못된 `school_id`/`effect_type` 탐지, 여관 레벨업 시 주문 자동 습득 및 슬롯 성장(상한 9) 확인.
2. `test_spell_class_change_inheritance()`: 전직 시 `learned_spells` 유지 + 타 계통 슬롯 `min(old_max, 3, learned_count)` 압축 확인.
3. `test_spell_combat_effects_and_forgets()`: 8종 효과(`element_damage`+흡수+`spell_dmg_mult_pct`, `hp_heal`, `status_inflict`/`cure`, 무패널티 `revive`, `buff_debuff`+초기화, `barrier_grant`, `summon`, `guaranteed_flee`) 및 `forgets_on_use` 영구 슬롯 `-1`, `SILENCE` 시전 차단 확인.
4. `test_camp_auto_heal_rule()`: `hp_threshold_pct`, `low_tier_first`/`high_tier_first`/`preferred_ids`, `reserve_slots_by_tier` 보존 하한, `forgets_on_use` 자동 제외 확인.
5. `test_tavern_status_spell_menu_and_save_compat()`: 주점 `TAVERN_STATUS_RESULT` `[스펠]` 메뉴 열람/복귀 및 `learned_spells`/`camp_auto_heal_rule` 누락 구버전 세이브 하위 호환 확인.

---

## 4. 완료 기준 (Definition of Done)

* [ ] `spell_schools.json`, `spells.json` 추가 및 `DataDB.validate_all()` 0 에러 통과
* [ ] `SpellSystem` (`RefCounted`) 구현 및 `GrowthSystem`/`ClassChangeSystem`/`CombatEngine` 연동 완료
* [ ] `CampAutoHealSystem` (`RefCounted`) 구현 및 캠프 식사/요리 확장 훅 예약 완료
* [ ] `CombatUI` 주문 시전 및 `TownUI` 상태창 `[스펠]` 메뉴 활성화(고정 사이즈·공용 UI 규격 준수) 완료
* [ ] 신규 로컬라이제이션 키(`ko`/`en`) 등록 및 `python tools/validate_localization.py` 통과
* [ ] `godot --headless --path . --script res://scripts/tests/test_runner.gd` 전체 PASS (exit code 0, 기존 486개 회귀 없음)
* [ ] `res://docs/SPEC_12_LOG.md` 구현 로그 작성 및 `res://docs/PROJECT_CONTEXT.md` 최신화 완료