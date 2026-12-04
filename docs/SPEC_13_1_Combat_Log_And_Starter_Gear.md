# SPEC-13.1: `강타` 스킬 삭제, 전투 공격 로그 `HIT` 표기 및 초기 파티 기본 장비 세팅 패치

* **문서 위치**: `res://docs/SPEC_13_1_Combat_Log_And_Starter_Gear.md`
* **선행 기준선**: `SPEC-13` (`items.json`, `EquipmentSystem`, `IdentifyService`, 650 assertions PASS)
* **대상 환경**: Godot 4.7.2 / GDScript (Forward+ D3D12, 정적 타이핑, `1280 × 720` 기준)

---

## 1. 목표 및 범위 (Scope)

`SPEC-13` 실기 테스트에서 확인된 불필요한 테스트 스킬(`강타 3/3`)을 제거하고, 전투 로그의 가독성을 높이기 위해 공격 로그에 `HIT` 횟수를 추가하며, 테스트용 초기 파티원 전원에게 직업별 기본 무기·갑옷을 장착 상태로 세팅한다.

### 1.1 구현 대상 (In-Scope)

1. **`강타 (3/3)` 스킬 및 관련 데이터 완전 삭제**:
   * `res://data/master/skills.json`에서 `skill_basic_strike` 삭제.
   * `res://data/localization/skill_strings.csv`에서 `SKILL_BASIC_STRIKE_NAME`, `SKILL_BASIC_STRIKE_DESC` 삭제.
   * `classes.json`, `PartyManager`, `CombatManager`, `test_runner.gd` 등에서 `skill_basic_strike` 참조 및 자동 부여 로직 전면 제거.
2. **전투 공격 로그 `HIT` 횟수 표기 추가**:
   * 형식: **`{캐릭터명} / {스킬명} / {hit 수} HIT / {데미지}`**
   * 일반 공격과 물리/다단 스킬 공격 로그 모두 동일 형식으로 통일.
3. **초기 파티 기본 장비 6종 등록 및 기본 장착 세팅**:
   * `items.json` 및 `item_strings.csv`에 무기 4종(`eq_wpn_001`, `eq_wpn_033`, `eq_wpn_081`, `eq_wpn_116`)과 갑옷 2종(`eq_arm_250`, `eq_arm_233`) 추가.
   * `PartyManager.init_default_party()`에서 각 직업 캐릭터의 `main_hand`와 `body` 슬롯에 기본 장비 장착 초기화.

---

## 2. 상세 구현 명세

### 2.1 `강타 (3/3)` (`skill_basic_strike`) 완전 삭제

* `res://data/master/skills.json`: `id == "skill_basic_strike"` 항목 삭제.
* `res://data/master/classes.json` (및 `races.json`): `base_skill_ids` / `passive_skill_ids` 등에 포함된 `"skill_basic_strike"` 제거.
* `res://data/localization/skill_strings.csv`: `SKILL_BASIC_STRIKE_*` 키 삭제.
* `res://scripts/tests/test_runner.gd`: `skill_basic_strike`를 검증 대상으로 쓰던 기존 테스트는 남아 있는 다른 검증용 `ACTIVE` 스킬(예: `skill_blood_slash` 등)로 대체하여 회귀 커버리지 유지.

### 2.2 전투 공격 로그 `HIT` 표기 (`CombatEngine` / `CombatManager` / `CombatUI`)

* **표기 포맷**:
  * 명중(`hits_landed > 0`): `"{actor_name} / {action_name} / {hits_landed} HIT / {total_damage}"`
  * 빗나감(`hits_landed == 0`): `"{actor_name} / {action_name} / 0 HIT / MISS"`
* **항목 기준**:
  * `actor_name`: 공격자 이름 (아군/적 공통).
  * `action_name`: 일반 공격 시 로컬라이징된 기본 공격명(`UI_CMD_ATTACK`, 예: `공격` / `Attack`), 스킬 사용 시 해당 스킬명.
  * `hits_landed`: `DamageCalculator.resolve_physical_hits()`에서 반환된 실제 명중 타수.
  * `total_damage`: 최종 적용 피해량(정수).
* `ui_strings.csv`에 `COMBAT_LOG_ATTACK_HIT` (`%s / %s / %d HIT / %d`), `COMBAT_LOG_ATTACK_MISS` (`%s / %s / 0 HIT / MISS`) 키를 `ko`/`en`으로 등록한다.

### 2.3 기본 장비 6종 마스터 데이터 (`res://data/master/items.json`)

* **타수 기준**: 캐릭터 기본 타수 `1`을 기준으로, 시트상 `hits = 1`인 기본 무기는 `hits_add: 0`으로 설정해 총 타수가 `1`이 되도록 맞춘다.
* **서브 무기(`eq_wpn_033` 대거) 처리**: 도적의 기본 주무기로 장착되어야 하므로 `slot_type: "main_hand"`로 등록하고 `tags`에 `"sub_weapon"`, `"dagger"`를 포함해 추후 이도류/서브 슬롯 확장과 호환되도록 한다.

| ID | 이름 (`ko` / `en`) | 슬롯 (`slot_type`) | 양손 | 사거리 | 명중 (`hit_bonus`) | 피해 (`min~max`) | `hits_add` | `ac_delta` | 태그 (`tags`) |
| :--- | :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: | :--- |
| `eq_wpn_001` | 롱소드 / Longsword | `main_hand` | `false` | `S` | `4` | `2 ~ 7` | `0` | `0` | `["weapon", "sword"]` |
| `eq_wpn_033` | 대거 / Dagger | `main_hand` | `false` | `S` | `2` | `1 ~ 5` | `0` | `0` | `["weapon", "dagger", "sub_weapon"]` |
| `eq_wpn_081` | 메이스 / Mace | `main_hand` | `false` | `M` | `3` | `2 ~ 6` | `0` | `0` | `["weapon", "mace"]` |
| `eq_wpn_116` | 지팡이 / Staff | `main_hand` | `true` | `M` | `2` | `1 ~ 5` | `0` | `0` | `["weapon", "staff"]` |
| `eq_arm_250` | 가죽갑옷 / Leather Armor | `body` | `false` | — | `0` | `0 ~ 0` | `0` | `-2` | `["armor", "leather"]` |
| `eq_arm_233` | 로브 / Robe | `body` | `false` | — | `0` | `0 ~ 0` | `0` | `-1` | `["armor", "cloth", "robe"]` |

* `equip_requirements`: 초기 테스트 편의를 위해 위 6종은 제한 없이 장착 가능(빈 배열)으로 두거나, 각 직업 기본 장착이 `EquipmentSystem.can_equip()`을 100% 통과하도록 설정한다.
* `item_strings.csv`에 6종의 `name_key`, `unidentified_name_key`, `desc_key` (`ko`/`en`)를 등록한다.

### 2.4 초기 파티 기본 장비 장착 (`PartyManager.init_default_party()`)

`PartyManager.init_default_party()`에서 각 기본 파티원 생성 직후 `EquipmentSystem.equip_item()`(또는 `add_item_instance()` 후 장착)을 통해 아래 장비를 감정 완료(`is_identified = true`) 상태로 장착한다:

| 파티원 직업 | 주무기 (`main_hand`) | 갑옷 (`body`) | 비고 |
| :--- | :--- | :--- | :--- |
| 전사 (전사1, 전사2 등) | `eq_wpn_001` (롱소드) | `eq_arm_250` (가죽갑옷) | |
| 성기사 | `eq_wpn_001` (롱소드) | `eq_arm_250` (가죽갑옷) | |
| 도적 | `eq_wpn_033` (대거) | `eq_arm_250` (가죽갑옷) | |
| 마법사 | `eq_wpn_116` (지팡이) | `eq_arm_233` (로브) | 양손 무기 → `sub_hand` 자동 점유 |
| 승려 | `eq_wpn_081` (메이스) | `eq_arm_233` (로브) | |

---

## 3. 헤드리스 테스트 및 완료 기준 (Definition of Done)

`res://scripts/tests/test_runner.gd`에 아래 검증 케이스를 추가하고 전체 통과해야 한다:

1. `test_basic_strike_removed()`: `DataDB.get_skill("skill_basic_strike")`가 비어 있고, 초기 파티원 전원의 보유 스킬에 `skill_basic_strike`가 포함되지 않음을 확인.
2. `test_combat_attack_log_hit_format()`: 일반 공격 및 다단 공격 시 전투 로그에 `"{actor} / {action} / {hits} HIT / {damage}"` 형식(0타 시 `0 HIT / MISS`)이 출력됨을 확인.
3. `test_starter_party_equipment_loaded()`: `init_default_party()` 직후 전사·성기사(`eq_wpn_001`+`eq_arm_250`), 도적(`eq_wpn_033`+`eq_arm_250`), 마법사(`eq_wpn_116` 양손 점유+`eq_arm_233`), 승려(`eq_wpn_081`+`eq_arm_233`)의 장착 슬롯과 `CombatUnit` 합산 스탯(사거리·명중·피해·역방향 AC)이 정상 반영됨을 확인.

### 완료 체크리스트

* [ ] `skill_basic_strike` (`강타 3/3`) 데이터·로컬라이제이션·코드 참조 전면 삭제 완료
* [ ] 전투 공격 로그 `{캐릭터명} / {스킬명} / {hit 수} HIT / {데미지}` 포맷 적용 완료
* [ ] 기본 장비 6종(`eq_wpn_001`, `eq_wpn_033`, `eq_wpn_081`, `eq_wpn_116`, `eq_arm_250`, `eq_arm_233`) 등록 및 초기 파티 자동 장착 완료
* [ ] `python tools/validate_localization.py` 통과 (exit code 0)
* [ ] `godot --headless --path . --quit-after 5` 0 에러 부팅 및 `godot --headless --path . --script res://scripts/tests/test_runner.gd` 전체 PASS (exit code 0)
* [ ] `res://docs/SPEC_13_1_LOG.md` 작성 및 `res://docs/PROJECT_CONTEXT.md` 최신화 완료