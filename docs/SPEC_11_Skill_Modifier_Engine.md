# SPEC-11: 추상 스킬 모디파이어 엔진 (`SkillModifierEngine`) 및 전투 코어 연동 (`S01`~`S08`)

- **문서 위치**: `res://docs/SPEC_11_Skill_Modifier_Engine.md`
- **선행 기준선**: `SPEC-10` (`CombatUnit`, `DamageCalculator`, `StatusSystem`, `StealSystem`, `CombatEngine`, 416 assertions PASS)
- **의사결정 원천**: `system_direction` — `06_스킬_모디파이어_결정사항` (`S01`~`S08` 전원 A안 확정)
- **대상 환경**: Godot 4.7.2 / GDScript (Forward+ D3D12, 정적 타이핑 필수)

---

## 1. 목표 및 범위 (Scope)

본 스펙은 `SPEC-10` 전투 코어 엔진 위에 데이터 주도(Data-Driven) **스킬 모디파이어 해석·집계·실행 파이프라인**을 구축하는 것을 목표로 한다. 코드는 개별 스킬의 고유명사나 하드코딩된 분기를 갖지 않고, `skills.json`에 정의된 `kind`, `trigger_phase`, `conditions`, `cost`, 원자 `modifiers`만 해석해 실행한다.

### 1.1 구현 대상 (In-Scope)
1. **`skills.json` 스키마 확장 및 `DataDB.validate_all()` 검증 강화**:
   - `S01`~`S07` 확정 규격 반영 및 검증용 대표 스킬 샘플 추가(패시브·액티브·반응형·조건부·연격·반격·결계·비용 포함).
2. **`SkillModifierEngine` (`res://scripts/systems/skill_modifier_engine.gd`, `RefCounted`)**:
   - 보유 스킬 수집(종족 `passive_skill_ids` + 직업 `base_skill_ids` + 해금된 `mastery_skill_ids`).
   - `conditions` AND 평가, `formula` 4종 계산, `stack_mode` 4종 집계, `cost` 검증 및 차감.
   - `trigger_phase` 8종 페이즈별 모디파이어 평가 인터페이스 제공.
3. **전투 코어(`SPEC-10`) 연동**:
   - `CombatUnit`, `DamageCalculator`, `StatusSystem`, `CombatEngine`, `CombatManager`/`CombatUI`에 `SkillModifierEngine` 훅 연결.
4. **헤드리스 테스트 확장 (`res://scripts/tests/test_runner.gd`)**:
   - 기존 416개 테스트 회귀 유지 + `S01`~`S07` 전 규칙 단위·통합 검증 케이스 추가.

### 1.2 비목표 (Out-of-Scope)
- 고식·타로·가호 등 복합 특수 기믹 (`S08` A안 확정: 1차 제외)
- 탐색·보물상자·감정용 비전투 `trigger_phase` (`S02` A안 확정: 후속 도메인)
- 54종 전체 스킬 콘텐츠 대량 입력 (검증용 대표 샘플만 포함)
- `spells.json` 마법 마스터 테이블 및 `items.json` 장비 마스터 테이블 (차기 스펙 범위)

---

## 2. 아키텍처 및 프로젝트 제약 준수 사항

- **Autoload 억제**: `LocalizationManager` 외 신규 Autoload를 추가하지 않는다. `SkillModifierEngine`은 순수 `RefCounted`로 구현해 씬 트리 없이 `godot --headless` 단위 테스트가 가능해야 한다.
- **정적 타이핑**: 모든 신규·수정 GDScript는 명시적 타입 힌트를 준수한다.
- **UI 통일 규격 유지**: `CombatUI`의 스킬 선택 목록은 기존 공용 `MenuStyleHelper`(`▶` 화살표 + 전진), `WASD`/방향키, `Enter` 확정, `Space` 취소, `GameState.is_transitioning` 입력 차단을 그대로 따른다.
- **로컬라이제이션**: 신규 검증용 스킬의 `name_key`, `desc_key` 및 전투 로그 키는 `res://data/localization/skill_strings.csv` / `ui_strings.csv`에 `ko`/`en`으로 등록하고 `python tools/validate_localization.py`를 통과해야 한다.

---

## 3. 확정 스키마 및 상세 구현 명세 (`S01`~`S08`)

### 3.1 `skills.json` 확정 스키마 (`res://data/master/skills.json`)

```json
{
  "id": "skill_phys_mastery",
  "name_key": "SKILL_PHYS_MASTERY_NAME",
  "desc_key": "SKILL_PHYS_MASTERY_DESC",
  "kind": "PASSIVE",
  "trigger_phase": "on_damage_calc",
  "unlock_lv": 26,
  "priority_tier": "NORMAL",
  "target_scope": "self",
  "cost": { "type": "none", "value": 0 },
  "conditions": [
    { "type": "is_front_row" }
  ],
  "modifiers": [
    {
      "op": "phys_dmg_mult_pct",
      "formula": "sqrt_lv",
      "coeff": 5.0,
      "lv_offset": 25,
      "stat_id": "",
      "cap": null,
      "stack_mode": "add",
      "params": {}
    }
  ]
}
```

- **`kind` (`S01`)**: `"PASSIVE"` | `"ACTIVE"` | `"REACTION"`
- **`trigger_phase` (`S02`, 8종)**:
  1. `on_stat_calc`: 전투 개시 및 상태 갱신 시 파생치(`ac`, `hits`, `resist`, `range`, `unlock_command` 등) 산출
  2. `on_battle_start`: 전투 개시 직후 1회 발동(초기 장벽 스택 부여 등)
  3. `on_command_select`: `INPUT_PHASE` 커맨드 목록 필터링 및 해금(`unlock_command`)
  4. `on_before_attack`: 공격 실행 직전(명중 보정, 사거리 확장 등)
  5. `on_damage_calc`: 물리·주문 피해량, 속성 공·방%, 종족 배가 단계, 피격 피해 배율 계산
  6. `on_after_hit`: 공격 명중 직후(연격 `extra_attack_chance`, 상태이상/목베기 보정)
  7. `on_receive_hit`: 피격 직후(반격 `counter_attack_chance`)
  8. `on_turn_end`: 라운드 종료 시(HP 재생 `turn_hp_regen` 등)
- **`DataDB.validate_all()` 확장**:
  - `kind`, `trigger_phase`, `cost.type`, `conditions[].type`, `modifiers[].op`, `modifiers[].formula`, `modifiers[].stack_mode`가 허용 Enum 집합에 속하는지 전수 검사한다.

### 3.2 원자 `op` 카탈로그 17종 (`S03`)

#### A. 수치 보정 (10종)
| `op` | 적용 대상 및 단위 | 기본 `stack_mode` |
| :--- | :--- | :---: |
| `ac_add` | 역방향 AC 가감 (음수일수록 유리) | `add` |
| `hits_add` | 물리 기본 타수(`base_hits`) 가산 | `add` |
| `hit_rate_add` | 물리 명중 보정치(`hit_bonus`) 가산 | `add` |
| `resist_add` | 상태이상·특수공격 내성(%) 가산 (`params.status_id` 또는 `"all"`) | `add` |
| `element_atk_add` | 특정 속성 공격% 가산 (`params.element_id`) | `add` |
| `element_def_add` | 특정 속성 방어% 가산 (`params.element_id`, 100% 무효 / >100% 흡수) | `add` |
| `race_mult_step` | 종족 배가 테이블 단계 상향 (`params.race_tag`, 정수 스텝) | `add` |
| `phys_dmg_mult_pct` | 물리 피해량 증감(%) | `add` |
| `spell_dmg_mult_pct` | 주문 피해량 증감(%) | `add` |
| `dmg_taken_mult_pct` | 받는 피해량 증감(%) (음수면 경감) | `add` |

#### B. 전투 훅 (7종)
| `op` | 동작 규칙 | 기본 `stack_mode` |
| :--- | :--- | :---: |
| `extra_attack_chance` | `on_after_hit`에서 확률(%) 판정 성공 시 추가 물리 공격 1회 실행(무한 루프 방지를 위해 라운드당 최대 연격 상한 `MAX_EXTRA_ATTACKS = 3` 적용) | `add` |
| `counter_attack_chance` | `on_receive_hit`에서 생존 + 사거리 충족 시 확률(%) 판정 성공으로 반격 1회 실행(반격에 대한 재반격 금지) | `max` |
| `barrier_stack_grant` | 대상의 `barriers[params.barrier_type]`(`"drain"` 또는 `"breath"`) 스택 가산 | `add` |
| `status_inflict_add` | 상태이상 또는 특수공격(`instant_death`, `behead`, `level_drain`) 부여 확률(%) 가산 (`params.effect_id`) | `add` |
| `range_override` | 무기 사거리 상향 (`params.range`: `"M"` 또는 `"L"`) | `override` |
| `unlock_command` | 전투 커맨드 해금 (`params.command`: `"hide"`, `"steal"`, `"summon"` 등) | `override` |
| `turn_hp_regen` | `on_turn_end`에서 생존 시 HP 회복량(정수) 적용 (`mhp` 상한 클램프) | `add` |

### 3.3 스케일링 `formula` 4종 (`S04`) 및 중첩 `stack_mode` 4종 (`S05`)

- **`eval_formula(mod: Dictionary, unit: CombatUnit) -> float`**:
  1. `"flat"`: `float(mod.coeff)`
  2. `"linear_lv"`: `max(0, unit.level - int(mod.lv_offset)) * float(mod.coeff)`
  3. `"sqrt_lv"`: `GrowthSystem.calc_mastery_bonus(unit.level, int(mod.lv_offset), float(mod.coeff), mod.cap)` 재사용 ($\sqrt{\text{Lv} - \text{lv\_offset}} \times \text{coeff}$)
  4. `"stat_ratio"`: `float(unit.get_stat(mod.stat_id)) * float(mod.coeff)`
  - `mod.cap != null`이면 `min(value, float(mod.cap))` 클램프 적용.
- **`stack_mode` 집계 규칙**:
  - `"add"`: 합산 (`acc + v`)
  - `"mult"`: 곱연산 (`acc * (1.0 + v / 100.0)` 또는 배율 곱)
  - `"max"`: 최대값 선택 (`max(acc, v)`)
  - `"override"`: 우선순위/최종 값으로 덮어쓰기

### 3.4 조건 필터 `conditions` (`S06`)

배열 내 모든 조건을 **AND**로 평가한다(빈 배열이면 항상 `true`).

| `type` | 평가 기준 |
| :--- | :--- |
| `is_innocent` | `source_character != null and source_character.is_innocent()` (`class_change_count == 0`) |
| `has_tag` | 캐릭터 `tags` 또는 종족 `tags`에 `params.tag` 포함 |
| `is_front_row` | `unit.is_front_row == true` |
| `is_back_row` | `unit.is_front_row == false` |
| `hp_below_pct` | `float(unit.hp) / float(max(1, unit.mhp)) * 100.0 <= float(params.pct)` |
| `is_hidden` | `unit.is_hidden == true` |
| `target_has_status` | 대상 `target != null`이고 `target.has_status(params.status_id)` (또는 `"any"`) |
| `equip_tag` | `source_character != null`이고 장착 장비 태그에 `params.tag` 포함 (장비 미구현 시 안전하게 `false` 반환) |

### 3.5 액티브 스킬 비용 `cost` (`S07`)

- `can_pay_cost(unit: CombatUnit, skill_def: Dictionary) -> bool` 및 `pay_cost(unit: CombatUnit, skill_def: Dictionary, data_db: DataDB) -> bool`:
  1. `"none"`: 항상 가능.
  2. `"hp_flat"`: `unit.hp > int(cost.value)` (자결 방지, 최소 1 HP 잔류) → 차감.
  3. `"hp_pct"`: `ceil(unit.mhp * float(cost.value) / 100.0)` 계산 후 `unit.hp > amount` 검증 → 차감.
  4. `"level_drain"`: `source_character != null and source_character.level > int(cost.value)` → `GrowthSystem.apply_level_drain()` 호출.
  5. `"uses_per_battle"`: `unit.skill_battle_uses[skill_id] < int(cost.value)` 검증 → 사용 횟수 `+1` (전투 종료 시 초기화).
  6. `"spell_slot"`: `CharacterData.consume_spell_slot()` 호출 인터페이스 예약 (`params.school`, `params.tier`).

### 3.6 `CombatEngine` / `CombatManager` / `CombatUI` 연동

- **`CombatUnit` 확장**:
  - `skill_ids: Array[String]` (전투 시작 시 `SkillModifierEngine.collect_unit_skills()`로 수집), `skill_battle_uses: Dictionary = {}` 추가.
- **`CombatEngine` 파이프라인 통합**:
  - 전투 시작 시 `on_stat_calc` 및 `on_battle_start` 실행.
  - 공격 실행 시 `on_before_attack` → `on_damage_calc` → `on_after_hit`(연격) → `on_receive_hit`(반격) 순서로 모디파이어 평가 및 로그 발행.
  - 라운드 종료 시 `on_turn_end`(HP 재생 등) 실행.
  - 액티브 스킬 커맨드(`ACTIVE`) 실행 시 `can_pay_cost()` → `pay_cost()` → 효과 적용.
- **`CombatUI` 연동**:
  - 좌측 `[스킬]` 커맨드 선택 시 해당 캐릭터가 보유한 `ACTIVE` 스킬 목록(비용/잔여 횟수 및 사용 불가 시 비활성 표시)을 표시하고, `Enter` 확정 / `Space` 취소로 `CombatEngine`에 전달한다.

### 3.7 헤드리스 테스트 확장 (`res://scripts/tests/test_runner.gd`)

기존 416개 테스트를 유지하고 아래 `SPEC-11` 검증 스위트를 추가한다:
1. `test_skill_db_schema_validation()`: `skills.json` 확장 스키마 로드 및 잘못된 `kind`/`trigger_phase`/`op`/`formula`/`cost` 오류 탐지 확인.
2. `test_skill_formulas_and_stack_modes()`: `flat`/`linear_lv`/`sqrt_lv`/`stat_ratio` + `cap` 계산 및 `add`/`mult`/`max`/`override` 중첩 집계 확인.
3. `test_skill_conditions_and_costs()`: `is_innocent`, `is_front_row`, `hp_below_pct`, `target_has_status` 등 AND 평가 및 `hp_flat`/`hp_pct`/`level_drain`/`uses_per_battle` 비용 검증·차감 확인.
4. `test_skill_combat_hooks_passive_and_reaction()`: `on_battle_start`(장벽 부여), `on_damage_calc`(물리 배율·속성%·종족 배가), `on_after_hit`(연격 + 상한 제한), `on_receive_hit`(반격 + 재반격 금지), `on_turn_end`(HP 재생) 확인.
5. `test_skill_active_command_and_unlock()`: `ACTIVE` 스킬 실행 및 `unlock_command` 기반 커맨드 해금 동작 확인.

---

## 4. 완료 기준 (Definition of Done)

- [ ] `skills.json` 확장 스키마 및 검증용 대표 스킬 샘플 추가, `DataDB.validate_all()` 0 에러 통과
- [ ] `SkillModifierEngine` (`RefCounted`, 신규 Autoload 없음) 구현 완료 (`S01`~`S07` 전 규칙)
- [ ] `CombatUnit` / `DamageCalculator` / `StatusSystem` / `CombatEngine` / `CombatUI` 연동 완료
- [ ] 신규 로컬라이제이션 키(`ko`/`en`) 등록 및 `python tools/validate_localization.py` 통과
- [ ] `godot --headless --path . --script res://scripts/tests/test_runner.gd` 전체 PASS (exit code 0, 기존 416개 회귀 없음)
- [ ] `res://docs/SPEC_11_LOG.md` 구현 로그 작성 및 `res://docs/PROJECT_CONTEXT.md` 최신화 완료