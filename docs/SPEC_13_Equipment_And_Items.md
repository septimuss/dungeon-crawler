# SPEC-13: 데이터 주도 장비·아이템 시스템 (`EquipmentSystem` · `IdentifyService`), 전투 스탯 합산 및 주점·캠프·전투 UI 연동 (`I01`~`I09`)

* **문서 위치**: `res://docs/SPEC_13_Equipment_And_Items.md`
* **선행 기준선**: `SPEC-12.1` (레거시 MP/구 `SkillData` 완전 제거, `SpellSystem`, `CampAutoHealSystem`, `CampUI`, `SkillModifierEngine`, `SPEC-09.6.1` 공용 UI 규격 완료)
* **의사결정 원천**: `system_direction` — `08_장비_아이템_결정사항` (`I01`~`I03`, `I06`~`I09` A안 / `I04`, `I05` B안 확정)
* **대상 환경**: Godot 4.7.2 / GDScript (Forward+ D3D12, 정적 타이핑, `1280 × 720` 기준)

---

## 1. 목표 및 범위 (Scope)

본 스펙은 `PartyInventory`와 `CharacterData.equipped_slots` 위에 **세계관 비의존 아이템 마스터 테이블(`items.json`), 독립 장비 인스턴스 + 스택형 소모품 통합 인벤토리, 8부위 장착 규칙·조건 필터, `CombatUnit` 전투 스탯 전면 합산, 던전 귀환 자동 감정(`IdentifyService`), 원작식 저주(해제 시 파기 + 면제 훅), 소모품/장비 특수 사용(`SpellSystem` 재사용), 주점 `[장비]`·캠프 인벤토리·전투 `[아이템]` UI 연동**을 구축하는 것을 목표로 한다.

### 1.1 구현 대상 (In-Scope)

1. **`res://data/master/items.json` 스키마 정의 및 `DataDB` 확장**:
   * 무기(한손/양손, `S/M/L` 사거리, 다단 타수), 방어구(머리/몸/팔/발/방패), 장신구, 저주 장비, 특수 사용(`use_spell_id`) 장비, 소모품(회복/상태치료/공격), 재료(스택형) 등 검증용 대표 샘플 수록.
   * `DataDB.load_all()` 및 `validate_all()`에 `items.json` 스키마·슬롯·`use_spell_id`/`granted_skill_ids` 참조 무결성 검사 추가.
2. **통합 인벤토리 확장 (`PartyInventory`, `I08`)**:
   * 장비류(`stackable: false`)는 고유 `instance_id`를 가진 독립 인스턴스로 관리(`is_identified`, `forged_mods`, `ap_remaining`, `is_cursed` 상태 보유).
   * 소모품·재료류(`stackable: true`)는 수량(`quantity`) 합산 스택으로 통합 관리.
   * `SaveManager` v2 직렬화 및 기존 구버전 세이브 하위 호환 유지.
3. **`EquipmentSystem` (`res://scripts/systems/equipment_system.gd`, `RefCounted`)**:
   * 8부위 고정 슬롯(`main_hand`, `sub_hand`, `head`, `body`, `arms`, `feet`, `accessory_1`, `accessory_2`), 양손무기 `sub_hand` 점유, 스킬 모디파이어 기반 이도류(`I01`).
   * 직업·종족·성향·성별·태그(`required_tags`/`forbidden_tags`)·이노센트(`requires_innocent`) 복합 장착 조건 필터(`I02`).
   * 원작식 저주 규칙: 저주 장비 장착 시 일반 해제 불가, 저주 해제 시 **장비 파기** (`I05` B안). 단, 캐릭터 태그(`curse_immune`) 또는 스킬 모디파이어(`ignore_curse_penalty`) 보유 시 저주 패널티/파기 면제 훅 제공.
   * 장착 장비의 모든 전투 스탯 및 부여 스킬(`granted_skill_ids`), `equip_tag`를 `CombatUnit` 및 `SkillModifierEngine`에 실시간 합산(`I03`).
4. **`IdentifyService` (`res://scripts/systems/identify_service.gd`, `RefCounted`, `I04` B안)**:
   * `SPEC-13` 1차 구현: 던전 귀환(마을 복귀) 시 미감정 아이템 일괄 자동 감정(`identify_all_on_town_return()`).
   * 추후 감정 스킬 보유 캐릭터 전용 커맨드 및 캐릭터별 감정 포인트 소모 방식으로 확장할 수 있도록 서비스 인터페이스(`can_identify_in_field()`, `identify_item()`) 분리.
5. **소모품 및 장비 특수 사용 (`I06`)**:
   * 소모품(`consumable`) 사용 및 장비 특수 사용(`use_spell_id`, 소모/파괴 확률 옵션) 모두 `SpellSystem` 실행 파이프라인 재사용.
6. **UI 연동 (`I09` A안)**:
   * **주점 `TownUI`**: `TAVERN_STATUS_RESULT` 좌측 비활성 `[장비]` 메뉴 활성화(8부위 장착·해제·장착 조건 불가 사유 표시·저주 해제 확인 팝업·스탯 변화 미리보기).
   * **캠프 `CampUI`**: `[인벤토리 / 아이템]` 메뉴 추가(소모품 사용 및 미감정/감정 아이템 열람).
   * **전투 `CombatUI` / `CombatEngine`**: `[아이템]` 커맨드 활성화(파티 인벤토리 전투용 소모품 및 장착 장비 특수 사용 실행, 소환수는 `C09` 규칙에 따라 `[아이템]` 제외 유지).
7. **헤드리스 테스트 확장 (`res://scripts/tests/test_runner.gd`)**:
   * 기존 테스트 회귀 유지 + `I01`~`I09` 전 규칙 단위·통합 검증 추가.

### 1.2 비목표 (Out-of-Scope)

* 광석 단야(강화), 장비 분해, 연금 합성 실제 로직 (`I07` A안: `forged_mods`, `ap_remaining` 필드만 예약)
* 필드/캠프 내 캐릭터별 감정 스킬·감정 포인트 소모 UI (`I04` B안: `IdentifyService` 훅만 분리, 1차는 귀환 시 자동 감정)
* 상점 구매/매각 경제 루프 및 보물상자 드롭 테이블 대량 콘텐츠 입력

---

## 2. 아키텍처 및 프로젝트 제약 준수 사항

* **Autoload 억제**: `LocalizationManager` 외 신규 Autoload를 추가하지 않는다. `EquipmentSystem`, `IdentifyService`는 순수 `RefCounted`로 구현해 씬 트리 없이 `godot --headless` 단위 테스트가 가능해야 한다.
* **정적 타이핑**: 모든 신규·수정 GDScript는 명시적 타입 힌트를 준수한다.
* **전역 UI 통일 규격 준수**: 주점 `[장비]`, 캠프 `[인벤토리]`, 전투 `[아이템]` UI 모두 `1280 × 720` 고정 사이즈, 공용 `PartyBarUI`, `StandingPortraitUI`(세부 패널 하위 레이어 유지), `MenuStyleHelper`(`▶` 화살표 + 전진), `ModalPopup`(중앙 정렬), `WASD`/방향키 + `Enter` 확정 + `Space` 취소, `GameState.is_transitioning` 입력 차단을 준수한다.
* **로컬라이제이션**: 신규 아이템(`ITEM_*`), 슬롯명, 장착 불가 사유, 저주 해제 확인, 감정 알림 키를 `res://data/localization/item_strings.csv` 또는 `ui_strings.csv`에 `ko`/`en`으로 등록하고 `python tools/validate_localization.py`를 통과해야 한다.

---

## 3. 확정 스키마 및 상세 구현 명세 (`I01`~`I09`)

### 3.1 `items.json` 확정 스키마 (`res://data/master/items.json`)

```json
{
  "id": "item_iron_sword",
  "name_key": "ITEM_IRON_SWORD_NAME",
  "unidentified_name_key": "ITEM_UNID_SWORD_NAME",
  "desc_key": "ITEM_IRON_SWORD_DESC",
  "category": "equipment",
  "stackable": false,
  "slot_type": "main_hand",
  "is_two_handed": false,
  "is_cursed": false,
  "tags": ["weapon", "sword", "metal"],
  "equip_requirements": {
    "allowed_classes": [],
    "allowed_races": [],
    "allowed_alignments": [],
    "allowed_genders": [],
    "required_tags": [],
    "forbidden_tags": [],
    "requires_innocent": false
  },
  "combat_stats": {
    "ac_delta": 0,
    "dmg_min": 4,
    "dmg_max": 10,
    "hit_bonus": 2,
    "hits_add": 1,
    "weapon_range": "S",
    "element_atk": { "fire": 0 },
    "element_def": { "fire": 0 },
    "race_mult": { "beast": "○" },
    "status_resist": {},
    "status_inflict": {},
    "special_inflict": {}
  },
  "granted_skill_ids": [],
  "use_spell_id": "",
  "usable_in": [],
  "consume_on_use": false,
  "break_chance_pct": 0.0,
  "max_ap": 10
}
```

* **`category`**: `"equipment"` | `"consumable"` | `"material"`
* **`slot_type`** (장비 8부위, `I01`): `"main_hand"`, `"sub_hand"`, `"head"`, `"body"`, `"arms"`, `"feet"`, `"accessory"` (`accessory_1`/`accessory_2` 공용 장착)
* **연금/강화 예약 필드 (`I07`)**: 마스터 `max_ap` 및 인스턴스 `forged_mods: Array[Dictionary]`, `ap_remaining: int`.

### 3.2 `PartyInventory` 인스턴스·스택 통합 관리 (`I08`)

* **아이템 엔트리 구조**:
  * **장비 인스턴스 (`stackable == false`)**:
    ```json
    {
      "instance_id": "inst_0001",
      "item_id": "item_iron_sword",
      "quantity": 1,
      "is_identified": true,
      "is_cursed_active": false,
      "forged_mods": [],
      "ap_remaining": 10
    }
    ```
  * **소모품/재료 (`stackable == true`)**: `item_id` 기준 수량(`quantity`) 합산.
* **주요 API**:
  * `add_item_instance(item_id: String, data_db: DataDB, quantity: int = 1, is_identified: bool = true) -> Dictionary`
  * `remove_instance(instance_id: String) -> Dictionary` / `consume_stackable(item_id: String, amount: int = 1) -> bool`
  * `get_instance(instance_id: String) -> Dictionary` / `get_unidentified_instances() -> Array[Dictionary]`
* **`StealSystem` 호환 (`SPEC-10`)**: 2단계 훔치기로 탈취한 장비/아이템도 `PartyInventory.add_item_instance()`로 직행하도록 연결.

### 3.3 `EquipmentSystem` (`res://scripts/systems/equipment_system.gd`) (`I01`~`I03`, `I05`)

* **8부위 고정 슬롯 (`CharacterData.equipped_slots`)**:
  * 키 8종 고정: `main_hand`, `sub_hand`, `head`, `body`, `arms`, `feet`, `accessory_1`, `accessory_2` (값은 `instance_id: String` 또는 `""`, 장착 중 인스턴스 데이터는 `CharacterData.equipped_items: Dictionary` 또는 인벤토리 연동 저장).
* **양손무기 & 이도류 (`I01`)**:
  * `is_two_handed == true` 무기 장착 시 `sub_hand`가 비어 있어야 하거나 기존 `sub_hand` 장비를 자동 해제 후 점유(`sub_hand = "__OCCUPIED_BY_MAIN__"`).
  * `sub_hand`에 보조 무기(`slot_type == "main_hand"`이면서 `is_two_handed == false`)를 장착하려면 스킬 모디파이어 `allow_dual_wield`가 활성화되어 있어야 한다(`SkillModifierEngine`에 `allow_dual_wield` 및 `ignore_curse_penalty` op 추가).
* **장착 조건 필터 (`can_equip(character, item_def, skill_engine, data_db) -> Dictionary`, `I02`)**:
  * `allowed_classes`, `allowed_races`, `allowed_alignments`, `allowed_genders`(빈 배열이면 제한 없음), `required_tags`, `forbidden_tags`, `requires_innocent`를 순차 검사하고 `{ "ok": bool, "reason_key": String }` 반환.
* **저주 규칙 및 면제 훅 (`I05` B안)**:
  * `item_def.is_cursed == true`인 장비를 장착할 때, `is_curse_immune(character, skill_engine, data_db)`(`"curse_immune"` 태그 또는 `ignore_curse_penalty` 모디파이어)가 `false`이면 해당 슬롯에 저주 잠금(`is_cursed_active = true`) 적용.
  * 저주 잠금 상태의 장비는 일반 `unequip()` 불가(`"ERR_EQUIP_CURSED"`).
  * **`uncurse_and_destroy(character, slot_key) -> Dictionary`**: 저주 해제 실행 시 해당 장비 인스턴스를 **영구 파기**하고 슬롯을 비운다(`is_curse_immune == true`인 캐릭터는 일반 `unequip()`으로 파기 없이 해제 가능).
* **전투 스탯 및 스킬 합산 (`aggregate_equipment_stats()`, `I03`)**:
  * 장착 중인 모든 장비(미감정 장비 포함 또는 정책에 따른 적용)의 `ac_delta`, `dmg_min`/`dmg_max`, `hit_bonus`, `hits_add`, `weapon_range`(주무기 기준, 이도류 시 최대 사거리 또는 주무기 기준 명시), `element_atk`/`element_def`, `race_mult`, `status_resist`/`status_inflict`/`special_inflict`, `granted_skill_ids`, `tags`(`equip_tag`)를 합산.
  * `CombatUnit.sync_from_character()` 및 `SkillModifierEngine.collect_unit_skills()` / `conditions["equip_tag"]`에 실연동하여 `SPEC-11`에서 예약해 둔 `equip_tag` 조건이 실제 장착 태그로 평가되도록 완성한다.

### 3.4 `IdentifyService` (`res://scripts/systems/identify_service.gd`) (`I04` B안)

* **`get_display_name_key(instance: Dictionary, data_db: DataDB) -> String`**:
  * `is_identified == true`이면 `item_def.name_key`, `false`이면 `item_def.unidentified_name_key` 반환.
* **`identify_all_on_town_return(party_inventory: PartyInventory, party_slots: Array) -> int`**:
  * 던전 탐색/전투에서 마을로 귀환할 때 호출되어 인벤토리 및 장착 중 미감정 아이템의 `is_identified = true` 일괄 전환 후 감정된 개수를 반환한다.
* **확장 예약 인터페이스**:
  * `can_identify_in_field(_character: CharacterData, _skill_engine: SkillModifierEngine) -> bool` (1차는 `false` 반환, 추후 감정 스킬/포인트 시스템 구현 시 교체).
  * `identify_item(instance: Dictionary) -> bool`.

### 3.5 소모품 및 장비 특수 사용 (`I06`)

* **`use_item_effect(user: CombatUnit, targets: Array[CombatUnit], instance: Dictionary, engine: CombatEngine, spell_sys: SpellSystem, party_inventory: PartyInventory, data_db: DataDB, rng: RandomNumberGenerator) -> Dictionary`**:
  * `item_def.use_spell_id`에 지정된 주문을 `SpellSystem`으로 실행(슬롯 차감 없음).
  * `consume_on_use == true`(소모품)이면 `PartyInventory.consume_stackable()` 차감.
  * 장비 특수 사용 시 `break_chance_pct > 0`이면 확률 판정으로 장비 파손 처리.
  * 캠프/비전투 사용 시 `usable_in`에 `"camp"`가 포함된 소모품(HP 회복/상태 치료 등) 실행 지원.

### 3.6 UI 연동 (`I09` A안)

1. **주점 `TownUI` — `[장비]` 메뉴 활성화**:
   * `TAVERN_STATUS_RESULT` 좌측 `[장비]` 메뉴 활성화 → `TAVERN_STATUS_EQUIP` 상태 진입.
   * 고정 패널(`760 × 450`, `StandingPortraitUI` 하위 레이어 유지)에 8부위 현재 장착 슬롯 표시 + 선택 슬롯에 장착 가능한 인벤토리 장비 목록 표시.
   * 장착 불가 항목은 비활성 표시 및 사유 안내, 저주 장비 해제 시도 시 `ModalPopup(Confirm)`으로 "저주 해제 시 장비가 파기됩니다" 확인 후 `uncurse_and_destroy()` 실행.
2. **캠프 `CampUI` — `[인벤토리 / 아이템]` 메뉴 추가**:
   * `CAMP_MAIN` 메뉴에 `[인벤토리]` 항목 추가(`CAMP_INVENTORY` 상태).
   * 파티 인벤토리 목록(미감정 아이템은 `unidentified_name_key`로 표기) 열람 및 `"camp"` 사용 가능 소모품 대상 선택·사용 지원.
3. **전투 `CombatUI` / `CombatEngine` — `[아이템]` 커맨드 활성화**:
   * `INPUT_PHASE` 좌측 메뉴에 `[아이템]` 연결(소환수는 `C09` 규칙에 따라 비활성/제외 유지).
   * 전투 사용 가능(`usable_in`에 `"combat"` 포함) 소모품 및 캐릭터가 장착 중인 `use_spell_id` 보유 장비 목록 표시 → 타겟 선택 → `CombatEngine` 실행.

---

## 4. 헤드리스 테스트 및 완료 기준 (Definition of Done)

`res://scripts/tests/test_runner.gd`에 아래 `SPEC-13` 검증 스위트를 추가하고 기존 테스트와 함께 전체 통과해야 한다:

1. `test_item_db_and_inventory_instances()`: `items.json` 0 에러 로드, 잘못된 `slot_type`/`use_spell_id`/`granted_skill_ids` 탐지, 장비 독립 `instance_id`와 소모품 `stackable` 수량 합산, `SaveManager` 직렬화 및 구버전 세이브 하위 호환 확인.
2. `test_equipment_slots_conditions_and_dual_wield()`: 8부위 장착·해제, 양손무기 `sub_hand` 점유, 이도류(`allow_dual_wield`) 유무 분기, 직업/종족/성향/성별/태그/이노센트 복합 필터 차단·허용 확인.
3. `test_equipment_curse_and_immunity_hook()`: 저주 장비 일반 해제 차단, `uncurse_and_destroy()` 실행 시 장비 파기 확인, `curse_immune` 태그 및 `ignore_curse_penalty` 모디파이어 보유 캐릭터의 패널티/파기 면제 확인.
4. `test_equipment_combat_stats_and_equip_tag()`: 장착 장비의 역방향 AC, 공격력, 명중, 타수, 사거리(`S/M/L`), 속성 공·방%, 종족 배가, 부여 스킬(`granted_skill_ids`), `SkillModifierEngine`의 `equip_tag` 조건 실연동 확인.
5. `test_identify_on_town_return_and_item_use()`: 미감정 아이템 이름 표기 및 마을 귀환 시 `IdentifyService.identify_all_on_town_return()` 일괄 감정, 소모품 전투/캠프 사용 및 장비 특수 사용(`use_spell_id`) `SpellSystem` 연동 확인.
6. `test_ui_tavern_equip_camp_inv_and_combat_item()`: 주점 `[장비]` 메뉴 활성화·장착/해제, 캠프 `[인벤토리]` 열람·사용, 전투 `[아이템]` 커맨드(소환수 제외 유지) 및 고정 사이즈·공용 UI 규격 검증.

### 완료 체크리스트

* [ ] `items.json` 추가 및 `DataDB.validate_all()` 0 에러 통과
* [ ] `PartyInventory` 독립 인스턴스/스택 통합 관리 및 `SaveManager` 하위 호환 완료
* [ ] `EquipmentSystem` (`RefCounted`, 8부위·양손·이도류·복합 조건·원작식 저주 파기+면제 훅·전투 스탯 및 `equip_tag` 합산) 구현 완료
* [ ] `IdentifyService` (`RefCounted`, 귀환 시 자동 감정 + 확장 인터페이스 분리) 구현 완료
* [ ] 소모품 및 장비 특수 사용(`SpellSystem` 재사용) 구현 완료
* [ ] 주점 `[장비]`, 캠프 `[인벤토리]`, 전투 `[아이템]` UI 연동(공용 UI 통일 규격 준수) 완료
* [ ] 신규 로컬라이제이션 키(`ko`/`en`) 등록 및 `python tools/validate_localization.py` 통과
* [ ] `godot --headless --path . --quit-after 5` 0 에러 부팅 및 `godot --headless --path . --script res://scripts/tests/test_runner.gd` 전체 PASS (exit code 0)
* [ ] `res://docs/SPEC_13_LOG.md` 작성 및 `res://docs/PROJECT_CONTEXT.md` 최신화 완료