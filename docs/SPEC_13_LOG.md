# SPEC-13 구현 로그 (데이터 주도 장비·아이템 시스템, 전투 스탯 합산 및 주점·캠프·전투 UI 연동)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/SPEC_13_Equipment_And_Items.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 기준)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://data/master/items.json` | 신규 | 추상 아이템 마스터 데이터 17종 (8부위 장비·한손/양손·`S/M/L` 사거리·저주 무기 `item_cursed_blade`·특수사용 장비 `item_flame_staff`·스킬 부여 `item_guard_ring`·이노센트 전용 `item_innocent_charm`·전투/캠프 소모품 3종·소재 `item_beast_fang`, `max_ap` 예약 필드 포함) |
| `res://data/master/skills.json` | 수정 | `SPEC-13` 연동 스킬 3종 추가: `skill_dual_wield`(`allow_dual_wield`), `skill_curse_breaker`(`ignore_curse_penalty`), `skill_sword_mastery`(`equip_tag: "sword"` 물리 피해 `+25%`) |
| `res://scripts/core/data_db.gd` | 수정 | `items.json` 로딩, `get_item()`/`has_item()`/`get_all_items()` O(1) 조회, `_validate_items()` 무결성 검증(`category`, `slot_type`, `weapon_range`, `equip_requirements`, `use_spell_id`, `usable_in`, `granted_skill_ids`, `max_ap`), `VALID_MODIFIER_OPS`에 `allow_dual_wield`·`ignore_curse_penalty` 추가 |
| `res://scripts/data/party_inventory.gd` | 수정 | 장비 독립 인스턴스(`stackable: false`, 고유 `instance_id`, `is_identified`/`identified` 이중 동기화, `is_cursed_active`, `forged_mods`, `ap_remaining`) 및 소모품·소재 수량 합산(`stackable: true`) 통합 지원 (`add_item_instance()`, `add_existing_instance()`, `remove_instance()`, `consume_stackable()`, `get_instance()`, `get_unidentified_instances()`, `set_identified()`), `SPEC-08` `add_item()` 및 구 세이브 하위 호환 유지 |
| `res://scripts/data/character_data.gd` | 수정 | 고정 8부위 `EQUIP_SLOT_KEYS`(`main_hand`, `sub_hand`, `head`, `body`, `arms`, `feet`, `accessory_1`, `accessory_2`), 양손 점유 토큰 `__OCCUPIED_BY_MAIN__`, 장착 인스턴스 저장 `equipped_items: Dictionary` + `get_equipped_instance()` 추가 및 `to_dict()`/`from_dict()` 직렬화·구 세이브 하위 호환 확장 |
| `res://scripts/systems/identify_service.gd` | 신규 | `IdentifyService` (순수 `RefCounted`): 미감정명 반환 `get_display_name_key()`, 마을 귀환 시 인벤토리+파티 장착 장비 일괄 감정 `identify_all_on_town_return()`, 향후 필드 감정·감정 포인트 확장 훅 `can_identify_in_field()`(기본 `false`) / `identify_item()` 분리 구현 |
| `res://scripts/systems/equipment_system.gd` | 신규 | `EquipmentSystem` (순수 `RefCounted`): `I01` 8부위 장착·해제·양손 `sub_hand` 자동 해제/점유·이도류(`allow_dual_wield`) 판정, `I02` 복합 장착 필터(`allowed_classes`/`races`/`alignments`/`genders`/`required_tags`/`forbidden_tags`/`requires_innocent`), `I05` 원작식 저주 잠금(`ERR_EQUIP_CURSED`)·역방향 AC `+2` 패널티·`uncurse_and_destroy()` 영구 파기 + `curse_immune` 태그/`ignore_curse_penalty` 모디파이어 면제 훅, `I03` 전투 스탯·`granted_skill_ids`·`equip_tags` 합산 및 `preview_equip_deltas()` 시뮬레이션, `I06` 소모품/장비 `use_spell_id` 실행(`use_item_effect()`, `use_camp_item()`) 및 `break_chance_pct` 파손 판정 |
| `res://scripts/systems/skill_modifier_engine.gd` | 수정 | `allow_dual_wield`·`ignore_curse_penalty` 플래그 집계 및 `has_modifier_flag()` 추가, `collect_unit_skills()`에 장착 장비 `granted_skill_ids` 통합, `equip_tag` 조건 실연동(`unit.equipped_tags` + `equipped_items` 조회 + 레거시 딕셔너리 폴백) |
| `res://scripts/systems/spell_system.gd` | 수정 | 9종 주문 실행 파이프라인을 `_execute_spell_effect()`로 공통화하고 주문 슬롯을 차감하지 않는 `cast_spell_from_item()` 추가 |
| `res://scripts/combat/combat_unit.gd` | 수정 | `equipped_tags`, `equip_status_inflict`, `equip_special_inflict` 추가 및 `sync_from_character(data_db, skill_engine, apply_equipment)`를 통한 `EquipmentSystem.apply_to_combat_unit()` 자동 반영 (`apply_equipment = false` 순환 재귀 방지 가드 포함) |
| `res://scripts/combat/steal_system.gd` | 수정 | 선택 `data_db` 전달 시 훔친 아이템을 `PartyInventory.add_item_instance()`로 적재하도록 연동 |
| `res://scripts/combat/combat_engine.gd` | 수정 | `equip_sys` 보유, `action == "item"` / `_exec_item()` / `use_combat_item_for_unit()`(`C09` 소환수 엄격 차단 포함), 물리 공격 명중 시 장비 `status_inflict`/`special_inflict` 부여 훅 연결, `steal_sys` `data_db` 전달 |
| `res://scripts/combat/combat_manager.gd` | 수정 | `ActionType.ITEM`(인덱스 `9`) 추가, `get_usable_combat_items_for_slot()`·`can_slot_use_items()`, `submit_command()` 아이템 파라미터 확장 및 `_execute_ally_item()` 실행/로그 출력 연동 |
| `res://scripts/combat/combat_ui.gd` | 수정 | 좌측 커맨드 `[아이템]`(`UI_CMD_ITEM`, 인덱스 `9`) 및 `InputSubMode.ITEM_SELECT`(인덱스 `4`) 추가, 인벤토리 전투 소모품 + 장착 특수사용 장비 목록 표시·타겟팅 연계(소환수 제외 유지) |
| `res://scripts/ui/camp_ui.gd` | 수정 | `CAMP_MAIN`에 `[인벤토리]` 메뉴 추가(`CAMP_INVENTORY=4`, `CAMP_INVENTORY_TARGET=5`), 고정 `760 × 450` 패널(`StandingPortraitUI` 하위 레이어 유지)에서 미감정명 표기·캠프 소모품 대상 선택·사용 및 `ModalPopup(Notice)` 결과 표시 구현 |
| `res://scripts/town/town_ui.gd` | 수정 | `TAVERN_STATUS_RESULT` 좌측 `[장비]` 메뉴 활성화 → `TAVERN_STATUS_EQUIP`(`14`, 고정 `760 × 450`, `StandingPortraitUI` 하위 레이어 유지) 8부위 슬롯·후보 장비·불가 사유·스탯 증감 미리보기·저주 해제 `ModalPopup(Confirm)` 영구 파기 연동 + `Mode.TOWN` 귀환 시 `IdentifyService.identify_all_on_town_return()` 자동 실행 및 로그 기록 |
| `res://data/localization/item_strings.csv` | 신규 | 아이템 17종 이름/미감정명/설명 로컬라이제이션 키 50건 (`ko`/`en`) |
| `res://data/localization/skill_strings.csv` | 수정 | 신규 스킬 3종 이름/설명 키 6건 (`ko`/`en`) 추가 |
| `res://data/localization/ui_strings.csv` | 수정 | `UI_CMD_ITEM`, `UI_EQUIP_*`, `ERR_EQUIP_*`, `UI_ITEM_*`, `UI_CAMP_INV*`, `COMBAT_LOG_ITEM_BROKEN` 등 55건 (`ko`/`en`) 추가 |
| `res://project.godot` | 수정 | `item_strings.ko.translation`·`item_strings.en.translation` 등록 |
| `res://tools/validate_localization.py` | 수정 | `ui_strings.csv` 허용 접두사에 `ERR_` 추가 및 마스터 JSON 검증 필드에 `unidentified_name_key` 추가 |
| `res://scripts/tests/test_runner.gd` | 수정 | `SPEC-13` 6개 신규 스위트(#46~#51) 추가 및 활성화된 `[장비]`·`CampUI` 5버튼·`CombatUI` 10커맨드 기댓값 반영 → 총 51개 스위트, **650개 자동 검증 통과** |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `items.json`·`item_strings.csv`·`EquipmentSystem`·`IdentifyService`·주점/캠프/전투 UI 연동·`test_runner.gd` 650 assertions·`SPEC-13` 완료 마일스톤 최신화 |

---

## 2. 아키텍처 준수 확인

- **신규 Autoload 없음**: `LocalizationManager` 단일 Autoload 유지. `EquipmentSystem`과 `IdentifyService`는 순수 `RefCounted` 서비스로 구현.
- **데이터 주도 및 Non-Goals 준수**: 단야/연금/분해/필드 감정 포인트/상점 루프는 구현하지 않고, 향후 확장을 위한 스키마(`max_ap`, `forged_mods`, `ap_remaining`) 및 `IdentifyService` 인터페이스(`can_identify_in_field()`, `identify_item()`)만 안전하게 예약.
- **전역 UI 통일 규격 유지 (`SPEC-09.6.1`)**:
  - `TownUI` `TAVERN_STATUS_EQUIP` 및 `CampUI` `CAMP_INVENTORY` 모두 `1280 × 720` 고정 스테이지 내 `760 × 450` 반투명 패널로 구성하고 공용 `StandingPortraitUI`를 하위 레이어에 상시 표시, `PartyBarUI`·`MenuStyleHelper`(`▶` 화살표 + 전진)·`ModalPopup`(`CenterContainer` 정중앙 Notice/Confirm) 100% 재사용.
  - `WASD`/방향키 + `Enter`(확인) + `Space`(뒤로/취소) 및 `GameState.is_transitioning` 입력 차단 엄수.
- **레이어 계층 보존**: `VfxCanvasLayer=2`, `CombatHudLayer=10`, `DialogUI=50`, `ScreenTransition=120`, 단일 `WorldEnvironment`, `use_pixel_filter = false` (`LINEAR_WITH_MIPMAPS`) 유지.

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 460 string keys across 7 CSV files, 1 dialog files, and 10 master files.` (exit code `0`)
- **헤드리스 리소스 임포트 (`godot --headless --path . --import`)**:
  - `item_strings.*.translation` 생성 및 `EquipmentSystem`/`IdentifyService` 글로벌 클래스 등록 완료, 오류 0건 (exit code `0`)
- **메인 씬 헤드리스 부팅 점검 (`godot --headless --path . --quit-after 5`)**:
  - 스크립트 오류·경고 0건, 정상 종료 (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **650 / 650 항목 통과 (0 failed, 0 script errors, exit code `0`)**
  - 기존 45개 스위트 전량 회귀 통과 + 신규 `SPEC-13` 6개 스위트 통과:
    1. `test_item_db_and_inventory_instances`: `items.json` 0 에러 로드 및 잘못된 `slot_type`/`use_spell_id`/`granted_skill_ids`/`weapon_range` 탐지, 장비 독립 인스턴스(`instance_id`, `ap_remaining`, 독립 `is_identified`) vs 소모품 스택 합산(`3+2=5` → `5->3`), `SaveManager` 라운드트립(`equipped_items`/`forged_mods`/`ap_remaining`/`is_identified`) 및 구버전 세이브 하위 호환 검증.
    2. `test_equipment_slots_conditions_and_dual_wield`: 8부위 장착·해제, 양손 무기 장착 시 `sub_hand` 자동 해제 및 `__OCCUPIED_BY_MAIN__` 점유/해제, `allow_dual_wield` 유무에 따른 보조무기 장착 차단·허용, `allowed_classes`/`allowed_alignments`/`forbidden_tags`/`requires_innocent` 복합 조건 필터 검증.
    3. `test_equipment_curse_and_immunity_hook`: 저주 장비 장착 시 일반 해제 `ERR_EQUIP_CURSED` 차단·역방향 AC `+2` 패널티·`uncurse_and_destroy()` 영구 파기, `curse_immune` 태그 및 `ignore_curse_penalty` 모디파이어 보유 시 패널티·잠금·파기 면제 검증.
    4. `test_equipment_combat_stats_and_equip_tag`: 장착 장비의 역방향 AC(`-6`)·DMG(`+4~+10`)·HIT(`+2`)·HITS(`+1`)·속성 방어%·상태이상 내성·종족 배가·`equipped_tags` 합산, `item_guard_ring` `granted_skill_ids` 장벽 동기화, `equip_tag("sword")` 실연동 및 장궁(`weapon_range = L`) 교체 시 조건 비활성화 검증.
    5. `test_identify_on_town_return_and_item_use`: 미감정 아이템 `unidentified_name_key` 표기 및 `can_identify_in_field() == false`, `IdentifyService.identify_all_on_town_return()` 인벤토리+장착 일괄 감정, 캠프 소모품(`item_healing_herb`)·전투 소모품(`item_fire_scroll`)·장착 특수사용(`item_flame_staff`) `SpellSystem` 무슬롯 실행 및 `C09` 소환수 아이템 사용 차단 검증.
    6. `test_ui_tavern_equip_camp_inv_and_combat_item`: 주점 `[장비]`(`TAVERN_STATUS_EQUIP`, `760×450`, `StandingPortraitUI` 하위 레이어)·장착·저주 해제 `ModalPopup(Confirm)` 영구 파기, 캠프 `[인벤토리]`(`CAMP_INVENTORY`, `760×450`) 미감정 표기·소모품 사용·`ModalPopup(Notice)`, `Mode.TOWN` 귀환 자동 감정, 전투 `[아이템]` 커맨드(`ITEM_SELECT`) 인벤토리 소모품+장착 특수사용 장비 동시 표기 검증.
- **SPEC-07.8.1 회귀 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed, exit code `0`)**
