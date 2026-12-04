# SPEC-10: 추상 전투 코어 엔진 (`CombatEngine`) 및 4단계 전투 UI 어댑터 연결 (`C01`\~`C12`)

* **문서 위치**: `res://docs/SPEC_10_Combat_Core_Engine.md`

* **선행 기준선**: `SPEC-09.6.1` (`DataDB`, `PartyInventory`, `CharacterData`, `GrowthSystem`, `SaveManager` v2 + 필드 진입 스냅샷, 공용 고정 6슬롯 `PartyBarUI`·`StandingPortraitUI`·`ModalPopup` 완료)

* **상위 기준서**: `dungeon_crawler_system_spec.md` (`C01`\~`C12`)

* **대상 환경**: Godot 4.7.2 / GDScript (Forward+ D3D12, 정적 타이핑 필수)

## 1. 목표 및 범위 (Scope)

본 스펙은 기존 4단계 전용 전투 화면(`ENCOUNTER_INTRO` → `INPUT_PHASE` → `TARGETING` → `BATTLE LOG`)과 화면 전환(`ScreenTransition=120`), VFX(`VfxCanvasLayer=2`), HUD(`CombatHudLayer=10`)를 유지하면서, 내부 전투 로직을 UI 비의존 순수 도메인 엔진(`C01`\~`C12`)으로 전면 교체·확장하는 것을 목표로 한다.

### 1.1 구현 대상 (In-Scope)

1. **`CombatUnit` (`res://scripts/combat/combat_unit.gd`, `RefCounted`)**:

   * 아군 파티원(`1~6인`, 고정 6슬롯 기반), 전투 한정 소환수(`+1` 슬롯), 적(최대 4열/그룹)을 단일 인터페이스로 래핑.

2. **`DamageCalculator` (`res://scripts/combat/damage_calculator.gd`, `RefCounted`)**:

   * 사거리 `S/M/L` 필터(`C01`), 역방향 AC(음수 허용) + 다단 타수(`hits`)별 개별 명중 판정(`C03`), 속성 공·방%(100% 무효, 100% 초과 흡수) 및 종족 배가 배율표(`×/△/-/○/☆/S/!`) 파이프라인(`C04`).

3. **`StatusSystem` (`res://scripts/combat/status_system.gd`, `RefCounted`)**:

   * 상태이상 8종(수면·맹독·마비·침묵·혼란·매료·석화·공포) + `DEAD` 및 턴 종료 시 종족·스탯 기반 자연 회복 판정(`C05`).

   * 전투 종료 시까지 지속되는 버프/디버프 중첩·상한·일괄 초기화(`C06`).

   * 특수공격(즉사·목베기·레벨 드레인) 내성(%) 및 방어 장벽(드레인/브레스 무효 스택) 훅(`C07`).

4. **`StealSystem` (`res://scripts/combat/steal_system.gd`, `RefCounted`)**:

   * `장비해제 → 훔치기` 2단계 프로세스(상태이상 시 저항 무시, 탈취 장비는 `PartyInventory` 직행)(`C10`).

5. **`CombatEngine` (`res://scripts/combat/combat_engine.gd`, `RefCounted`)**:

   * 라운드 일괄 커맨드 입력 → `Priority Tier` → `AGI`(+편차) 순 실행(`C02`).

   * 전투 개시 선제/기습(경계로 적 기습 방지) 및 전투 중 `숨기(Hide)` → `기습(Ambush)` 루프(`C08`).

   * 전투 한정 소환수 `+1` 슬롯(`아이템`/`도주` 제외, HP 0 시 `unsummon`, 전투 종료 시 자동 해제)(`C09`).

   * 일반 도주 + 확정 도주 주문, 전멸 시 `on_party_wiped()` 훅 → `SaveManager.restore_field_entry_snapshot()` 연동(`C11`).

   * 직전 커맨드 리피트(적 선공/기습 받아 행동 못한 턴이 있어도 직전 플레이어 커맨드 히스토리 보존) + 자동 공격(`C12`).

6. **기존 `CombatManager` / `CombatUI` 어댑터 연결**:

   * 시그널 및 이벤트 로그 기반으로 4단계 전투 화면, 리피트/자동 공격 버튼, 전멸 시 스냅샷 복원 흐름 연결.

7. **헤드리스 테스트 확장 (`res://scripts/tests/test_runner.gd`)**:

   * 기존 테스트 회귀 유지 + `C01`\~`C12` 전 시나리오 단위·통합 검증 추가.

### 1.2 비목표 (Out-of-Scope)

* 크리티컬(치명타 배율) 데미지 공식 (본 프로젝트는 `C07`의 즉사·목베기만 사용)

* 전투 배속 / 로그 토글 컨피그 옵션

* 보물상자 타이밍 미니게임 및 감정 포인트

* 54종 스킬 전체 콘텐츠 입력 (코어 훅 및 검증용 대표 스킬만 포함)

## 2. 아키텍처 및 프로젝트 제약 준수 사항

* **Autoload 억제**: `LocalizationManager` 외 신규 Autoload를 추가하지 않는다. `CombatUnit`, `DamageCalculator`, `StatusSystem`, `StealSystem`, `CombatEngine`은 모두 순수 `RefCounted`로 구현해 씬 트리 없이 `godot --headless` 테스트가 가능해야 한다.

* **기존 레이어 및 전환 잠금 준수**: `VfxCanvasLayer=2`, `CombatHudLayer=10`, `DialogUI=50`, `ScreenTransition=120` 계층과 `GameState.is_transitioning == true` 입력 차단을 그대로 유지한다.

* **통합 UI 조작 및 공용 컴포넌트 규약**: `WASD`/방향키 이동, `Enter` 확정, `Space` 취소/뒤로(`ui_accept`에서 `Space` 분리 유지), `PartyBarUI`·`StandingPortraitUI`·좌측 메뉴(`▶` 화살표 + 전진) 통일 규격을 준수한다.

* **하단 파티 바 간결성 유지**: `CombatUI` 하단 6슬롯 파티 바는 기존 간결한 표시를 유지하며, 상세 AC/스탯은 마을 상태창에서 확인하도록 분리한다.

* **로컬라이제이션**: 신규 전투 로그·상태이상·커맨드(숨기, 기습, 훔치기, 리피트, 자동 공격, 소환 등) 문자열은 `res://data/localization/ui_strings.csv` 또는 `skill_strings.csv`에 `ko`/`en`으로 등록하고 `python tools/validate_localization.py`를 통과해야 한다.

## 3. 상세 구현 명세

### 3.1 `CombatUnit` (`res://scripts/combat/combat_unit.gd`)

* **식별 및 소속**:

  * `enum Side { ALLY, ENEMY }`

  * `enum UnitKind { PARTY_MEMBER, SUMMON, ENEMY_MONSTER }`

  * `unit_id: String`, `side: Side`, `kind: UnitKind`, `slot_index: int`, `group_index: int` (적 그룹 `0..3`), `is_front_row: bool`

* **전투 상태**:

  * `source_character: CharacterData` (파티원인 경우), `monster_def: Dictionary` (적 또는 소환수인 경우)

  * `hp: int`, `mhp: int`, `ac: int` (역방향, 음수 허용), `agi: int`, `weapon_range: String` (`"S"`, `"M"`, `"L"`)

  * `is_hidden: bool = false` (`숨기` 상태), `is_guarding: bool = false`

  * `status_effects: Dictionary = {}` (`StatusId -> Dictionary`), `buffs: Dictionary = {}` (`buff_id -> { "stacks": int, "value": float }`)

  * `barriers: Dictionary = { "drain": 0, "breath": 0 }` (드레인/브레스 무효 스택)

  * `stealable_items: Array[Dictionary] = []`, `equipment_unlocked: bool = false` (2단계 훔치기 상태)

* **소환수 규칙 (`C09`)**:

  * `kind == UnitKind.SUMMON`인 경우 `get_allowed_commands()`에서 `"item"`과 `"flee"`를 제외.

  * `hp <= 0` 도달 시 `DEAD` 상태를 남기지 않고 즉시 `is_unsummoned = true` 처리.

### 3.2 `DamageCalculator` (`res://scripts/combat/damage_calculator.gd`)

* **사거리 필터 (`C01`)**:

  * `can_reach_target(attacker: CombatUnit, target: CombatUnit) -> bool`:

    * `"L"`: 모든 열 공격 가능.

    * `"M"`: 공격자 전열 → 대상 전열·후열 가능 / 공격자 후열 → 대상 전열만 가능.

    * `"S"`: 공격자 전열 → 대상 전열만 가능 (후열 공격자 또는 후열 대상 불가).

* **역방향 AC 및 다단 명중 (`C03`)**:

  * `resolve_physical_hits(attacker: CombatUnit, target: CombatUnit, base_hits: int, hit_bonus: int, base_dmg_min: int, base_dmg_max: int, rng: RandomNumberGenerator) -> Dictionary`

  * AC가 낮을수록(음수 포함) 명중률이 낮아지며, `base_hits` 횟수만큼 개별 명중 판정을 수행해 `{ "hits_landed": int, "total_damage": int }` 반환 (치명타 배율 없음).

* **속성 공·방(%) 및 종족 배가 (`C04`)**:

  * `apply_element_and_race_multipliers(raw_damage: float, element_id: String, attacker_elem_pct: float, target_elem_resist_pct: float, race_tier: String) -> Dictionary`

  * `target_elem_resist_pct == 100.0` → 무효(`damage = 0`, `absorbed = false`).

  * `target_elem_resist_pct > 100.0` → 흡수(`damage = -int(abs_heal)`, `absorbed = true`).

  * 종족 배가 배율표(`×`: 0.5, `△`: 0.75, `-`: 1.0, `○`: 1.5, `☆`: 2.0, `S`: 2.5, `!`: 3.0 — 데이터 테이블 분리).

### 3.3 `StatusSystem` (`res://scripts/combat/status_system.gd`)

* **상태이상 8종 + `DEAD` (`C05`)**:

  * `enum StatusId { SLEEP, POISON, PARALYZE, SILENCE, CONFUSE, CHARM, PETRIFY, FEAR, DEAD }`

  * `apply_status(target: CombatUnit, status: StatusId, base_chance_pct: float, rng: RandomNumberGenerator) -> bool`: 대상 내성(%) 차감 후 적용.

  * `process_turn_end_recovery(unit: CombatUnit, data_db: DataDB, rng: RandomNumberGenerator) -> Array[int]`: 턴 종료 시 종족 `status_recovery_pct` 및 스탯 기반으로 자연 회복 판정(`DEAD` 제외).

* **버프/디버프 중첩 (`C06`)**:

  * `apply_buff(target: CombatUnit, buff_id: String, delta_value: float, max_cap: float) -> void`: 전투 종료 시까지 지속, 중첩 및 상한(`max_cap`) 클램프.

  * `clear_all_buffs(target: CombatUnit) -> void`: 초기화 주문 시 일괄 해제.

* **특수공격 및 방어 장벽 (`C07`)**:

  * `resolve_special_attack(attacker: CombatUnit, target: CombatUnit, special_type: String, base_chance_pct: float, data_db: DataDB, rng: RandomNumberGenerator) -> Dictionary`

  * `special_type`: `"instant_death"`(즉사), `"behead"`(목베기), `"level_drain"`(레벨 드레인 → `GrowthSystem.apply_level_drain()` 연동).

  * `"level_drain"` 또는 `"breath"` 공격 시 대상의 `barriers["drain"] > 0` / `barriers["breath"] > 0`이면 스택을 1 소모하고 무효화.

### 3.4 `StealSystem` (`res://scripts/combat/steal_system.gd`)

* **2단계 훔치기 (`C10`)**:

  * `attempt_disarm(thief: CombatUnit, target: CombatUnit, rng: RandomNumberGenerator) -> Dictionary`:

    * 1단계 `장비해제`. 대상이 행동 불가 상태이상(`SLEEP`, `PARALYZE`, `PETRIFY`, `CONFUSE`, `CHARM` 등)이면 저항 무시(확정 성공).

    * 성공 시 `target.equipment_unlocked = true`.

  * `attempt_steal(thief: CombatUnit, target: CombatUnit, party_inventory: PartyInventory, rng: RandomNumberGenerator) -> Dictionary`:

    * 2단계 `훔치기`. `target.equipment_unlocked == true`이고 `stealable_items`가 남아 있을 때 실행(상태이상 시 저항 무시).

    * 성공 시 아이템을 `target.stealable_items`에서 제거하고 `party_inventory.add_item()`으로 직행.

### 3.5 `CombatEngine` (`res://scripts/combat/combat_engine.gd`)

* **시그널**: `combat_log_emitted(entry: Dictionary)`, `round_started(round_num: int)`, `unit_acted(action_result: Dictionary)`, `combat_ended(outcome: String)` (`"victory"`, `"fled"`, `"wiped"`).

* **전투 개시 및 선제/기습 (`C08`)**:

  * `start_combat(party_members: Array[CharacterData], enemy_groups: Array[Array], data_db: DataDB, party_inventory: PartyInventory, party_alert_active: bool = false, rng: RandomNumberGenerator = null) -> void`

  * 선제/기습 판정: `party_alert_active == true`이면 적 기습(`ENEMY_AMBUSH`)을 원천 차단.

  * `숨기(Hide)` 커맨드 성공 시 `unit.is_hidden = true` → 다음 턴 `기습(Ambush)` 공격 시 명중·위력 보너스 적용 후 `is_hidden = false`.

* **턴 순서 정렬 (`C02`)**:

  * `enum PriorityTier { QUICK = 0, BARRIER = 1, NORMAL = 2, SLOW = 3 }`

  * 라운드 일괄 커맨드 수집 후 `priority_tier` 오름차순 → `agi + variance` 내림차순 정렬 실행.

* **전투 한정 소환수 (`C09`)**:

  * `summon_ally(monster_id: String, data_db: DataDB) -> CombatUnit`: 아군 `+1` 슬롯에 몬스터 래핑 추가(이미 소환수가 있으면 교체 또는 거부). 전투 종료 시 자동 해제.

* **커맨드 리피트 & 자동 공격 (`C12`)**:

  * `_last_player_commands: Dictionary = {}` (`unit_id -> CommandDict`)

  * **핵심 규칙**: 적 선공(기습) 턴이나 상태이상으로 인해 플레이어가 입력/행동하지 못한 라운드가 발생해도 `_last_player_commands`를 초기화하지 않고 보존한다.

  * `apply_repeat_commands() -> Array[Dictionary]`: 보존된 직전 커맨드를 일괄 적용(사망/소멸 대상은 유효 타겟으로 자동 보정).

  * `apply_auto_attack_commands() -> Array[Dictionary]`: 행동 가능한 모든 아군에게 사거리 내 유효 적 대상 일반 공격 일괄 배정.

* **도주 및 전멸 (`C11`)**:

  * `attempt_flee(guaranteed: bool = false) -> bool`: 일반 도주(파티 평균 `AGI`/`LUC` 판정) 및 확정 도주 주문(`guaranteed = true`).

  * 모든 파티원이 `DEAD` 상태가 되면(소환수 제외) `combat_ended.emit("wiped")` 발행 → `CombatManager`의 `on_party_wiped()` 훅에서 `SaveManager.restore_field_entry_snapshot()` 호출.

### 3.6 `CombatManager` / `CombatUI` 어댑터 연결

* 기존 4단계 흐름(`ENCOUNTER_INTRO` → `INPUT_PHASE` → `TARGETING` → `BATTLE LOG`)을 유지하며, 내부 계산·상태 머신을 `CombatEngine`에 위임.

* `INPUT_PHASE`에 `[리피트]` / `[자동 공격]` 단축 동작 및 `[숨기]`/`[기습]`/`[훔치기]` 커맨드 연결.

* `on_party_wiped()` 시 알림 후 `SaveManager.restore_field_entry_snapshot()`으로 필드 진입 직전 상태 복원.

### 3.7 헤드리스 테스트 확장 (`res://scripts/tests/test_runner.gd`)

기존 테스트를 유지하고 아래 `SPEC-10` 검증 케이스를 추가한다:

1. `test_combat_range_and_priority_order()`: `C01`(전열/후열 + `S/M/L` 사거리 필터) 및 `C02`(`PriorityTier` → `AGI` 정렬) 확인.

2. `test_combat_reverse_ac_multihit_element_race()`: `C03`(음수 포함 역방향 AC 다단 명중) 및 `C04`(속성 100% 무효, 150% 흡수, 종족 배가 배율) 확인.

3. `test_combat_status_buffs_and_specials()`: `C05`(8종 상태이상 + 턴 종료 회복), `C06`(버프 중첩/상한/초기화), `C07`(즉사·목베기·레벨 드레인 + 장벽 스택 무효화) 확인.

4. `test_combat_ambush_hide_and_summon()`: `C08`(경계 시 적 기습 방지, 숨기→기습 루프) 및 `C09`(전투 한정 소환수 `+1`, 아이템/도주 제외, HP 0 시 `unsummon`, 전투 종료 해제) 확인.

5. `test_combat_two_step_steal_and_flee_wipe()`: `C10`(장비해제→훔치기, 상태이상 저항 무시, `PartyInventory` 직행) 및 `C11`(일반/확정 도주, 전멸 시 `on_party_wiped` → 필드 진입 스냅샷 복원) 확인.

6. `test_combat_repeat_preserved_after_enemy_ambush_and_auto()`: `C12`(적 기습 턴 경과 후에도 직전 커맨드 리피트 히스토리 보존 확인 + 자동 공격 일괄 배정 확인).

## 4. 완료 기준 (Definition of Done)

* \[ \] `CombatUnit`, `DamageCalculator`, `StatusSystem`, `StealSystem`, `CombatEngine` 구현 완료 (신규 Autoload 없음)

* \[ \] `C01`\~`C12` 전 규칙 헤드리스 단위·통합 테스트 통과

* \[ \] 기존 `CombatManager` / `CombatUI`(4단계 전투 화면, `VfxCanvasLayer=2`, `CombatHudLayer=10`, `ScreenTransition=120`) 어댑터 연결 및 `Enter`/`Space`/`is_transitioning` 준수 확인

* \[ \] 신규 로컬라이제이션 키(`ko`/`en`) 등록 및 `python tools/validate_localization.py` 통과

* \[ \] `godot --headless --path . --script res://scripts/tests/test_runner.gd` 전체 PASS (exit code 0, 기존 테스트 회귀 없음)

* \[ \] `res://docs/SPEC_10_LOG.md` 구현 로그 작성 및 `res://docs/PROJECT_CONTEXT.md` 최신화 완료