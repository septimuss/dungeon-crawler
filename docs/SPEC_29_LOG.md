# SPEC-29 구현 로그 (던전 이벤트 확장 뼈대: 상태·조건·수동 장식 및 기본 기믹 3종)

- **작성일**: 2026-12-14
- **기준 스펙**: `docs/spec_29_event_gimmicks_and_decor_props.md`
- **엔진 / 툴 환경**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`, 단일 `WorldEnvironment` · `background_canvas_max_layer = 2`, Global No-Scrollbar Policy 준수)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/systems/event_condition_evaluator.gd` | **신규** | 순수 `RefCounted` 공통 조건 판정기 `EventConditionEvaluator.evaluate(conditions, game_state, party_inventory)` — `required_item_id`/`required_item_qty`, `required_event_id`, `required_event_state`, `forbidden_event_id`, `fail_text_key` 판정 |
| `res://scripts/game_state.gd` | 수정 | `event_states: Dictionary`, `event_counters: Dictionary` 추가 및 `get/set/has_event_state()`, `get/increment_event_counter()`, `reset_progress()`, `to_dict()`/`from_dict()` 안전 직렬화(누락·오염 타입 `{}` 폴백) 구현 |
| `res://scripts/save_manager.gd` | 수정 | `SAVE_VERSION = 2` 유지, `to_dict()`에 `event_states`·`event_counters` 추가 및 `from_dict()`의 구버전 v1/v2 세이브 하위 호환 검증 |
| `res://scripts/map_data.gd` | 수정 | `get_floor_decor_props(floor_id)` 및 테스트용 override API(`set/clear_floor_decor_props_override(s)`), `surface_tags` 다중 태그 정규화 헬퍼 `get_surface_tags_at()` 및 override API 추가(기존 `get_surface_tag()` 100% 하위 호환) |
| `res://scripts/dungeon_builder.gd` | 수정 | `EventProps` 상태별 모델 교체(`state_scenes` String/Dictionary 지원, `set_event_prop_state()`, `sync_event_prop_states()`, 즉시 안전 해제 0 누수, 미존재 GLB 안전 스킵, 빈 상태 숨김) 및 비로직 수동 장식 레이어 `DecorProps`(`decor_props_root`, `resolve_decor_anchor_transform()` 9종 고정 앵커, `_build_decor_props()`, `get_decor_prop_node()`, `clear_dungeon()` 정리) 추가 |
| `res://scripts/event_manager.gd` | 수정 | `@export var party_manager: PartyManager` 추가, `can_enter_tile(floor_id, grid_pos)` 추가, 타입 분기 전 `EventConditionEvaluator` 선행 조건 검사 및 기본 기믹 3종(`chest`, `locked_door`, `healing_spring`) 핸들러 구현 |
| `res://scripts/player_controller.gd` | 수정 | `_try_move()`에서 `MapData.is_walkable()` 통과 후 `event_manager.can_enter_tile()` 차단 검사 추가 및 차단 시 `_play_wall_bump(step_sign)` + `event_manager.try_trigger(..., "on_bump")` 연동 |
| `res://scenes/main.tscn` | 수정 | `EventManager` 노드의 `party_manager` Export 참조를 `NodePath("../PartyManager")`로 연결 |
| `res://scripts/core/data_db.gd` | 수정 | `VALID_ITEM_CATEGORIES`에 `"key_item"` 추가하여 `item_rusty_key` 마스터 무결성 검증 지원 |
| `res://data/master/items.json` | 수정 | 키 아이템 `item_rusty_key`(`category: "key_item"`, `stackable: true`, `tags: ["key"]`, `slot_type: ""`) 추가 |
| `res://data/localization/item_strings.csv` | 수정 | `ITEM_RUSTY_KEY_NAME`, `ITEM_RUSTY_KEY_DESC` 2종 키 추가 (`ko`/`en`) |
| `res://data/localization/world_strings.csv` | 수정 | 조건 미충족·상자·잠긴 문·회복 샘 메시지 11종 키 추가 (`ko`/`en`, 총 로컬라이제이션 **673키**) |
| `res://scripts/tests/test_runner.gd` | 수정 | `SPEC-29` 헤드리스 검증 스위트 5종(Suites 115~119, 신규 23 assertions) 추가 → 총 **119 suites / 1205 passed, 0 failed** |
| `res://docs/SPEC_29_LOG.md` | **신규** | 본 SPEC-29 구현 및 검증 보고서 작성 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `SPEC-29` 완료 마일스톤, 신규 뼈대·기믹 3종 아키텍처, 최신 테스트 기준선(`119 suites / 1205 assertions`) 및 로컬라이제이션 키 수(`673 keys`) 갱신 |

---

## 2. 구현 요약 및 명시적 비목표 준수 확인

### 2.1 확장 뼈대 & 기본 기믹 3종
- **다단계 상태/카운터 저장 (`GameState` + `SaveManager`)**: 기존 `triggered_events`와 병행하여 `event_states`·`event_counters`를 저장·복원하며, 구버전 v1/v2 `save.json`에 키가 없거나 잘못된 타입이어도 크래시 없이 `{}`로 초기화됨을 확인.
- **공통 조건 검사기 (`EventConditionEvaluator`)**: `SceneTree` 비의존 순수 `RefCounted`로 구현하여 `EventManager.try_trigger()`의 타입 분기 이전에 실행. 이미 `"unlocked"`된 `locked_door`는 조건 검사를 생략하고 통과(`false` 반환 → `PlayerController._try_interact()`의 일반 문 통과와 자연 연동).
- **상태별 프롭 교체 (`state_scenes`)**: `DungeonBuilder.set_event_prop_state()` 및 `build_floor()` 직후 `sync_event_prop_states()`로 `"default"` → `"opened"` / `"unlocked"` / `"depleted"` 전환·빈 문자열(`""`) 숨김·미존재 GLB 안전 스킵·`"default"` 폴백을 `remove_child`+`free()` 즉시 해제(0 누수)로 구현.
- **수동 장식 레이어 (`DecorProps`)**: `MapData.decor_props` 기반으로 `center`, `north_wall`, `south_wall`, `east_wall`, `west_wall`, `ne_corner`, `nw_corner`, `se_corner`, `sw_corner` 9종 고정 앵커(`resolve_decor_anchor_transform`)와 로컬 오프셋·선택적 `OmniLight3D` 부착을 지원. 장식이 없는 기존 1~3층에서는 `DecorProps` 노드를 생성하지 않아 Floor 3 `builder_children == 11` 불변식을 완벽 보존.
- **기본 기믹 3종**:
  - `chest`: 지급 전 필요 슬롯 정확 계산(스택 병합 고려) 후 공간 부족 시 개봉 보류(`"default"` 유지), 충분 시 골드·아이템 지급 + `"opened"` 전이 + `state_scenes` 교체/숨김 + 재상호작용 중복 방지.
  - `locked_door`: 잠금 상태에서 `can_enter_tile() == false` 차단 + `PlayerController._try_move()` 범프/`on_bump` 트리거 연동, 키 소지 시 `consume_key` 옵션(`false`/`true`) 처리 후 `"unlocked"` 전이 및 진입 허용.
  - `healing_spring`: `alive_full` / `hp_only` / `all_with_revive` 3모드 및 무제한(`max_uses <= 0`) / 횟수 제한(`max_uses > 0` 소진 시 `"depleted"` 전이 및 추가 회복 차단) 지원.
- **`surface_tags` 다중 태그 훅**: `MapData.get_surface_tags_at()`이 단일 문자열(`"swamp"`)과 배열(`["swamp", "dark"]`)을 모두 `Array[String]`으로 정규화하며, 기존 `get_surface_tag()` 동작을 100% 유지.

### 2.2 비목표(SPEC-29 §1.3) 준수 확인
- 미확정 심화 기믹(함정 발동/해제, 부서지는 벽, 암흑/데미지/스펠 금지 구역 실제 로직) 미구현 확인.
- 다이제스틱 심볼(`MapSymbols`, SPEC-30 범위) 미구현 확인.
- 신규 3D GLB 모델·2K PBR 텍스처 무생성, 기존 `forest` 8종 / `dungeon` 6종 GLB 및 1~3층 외관 무변경 확인.
- 신규 Autoload, 신규 UI 스크롤바, 추가 `WorldEnvironment` 없음 확인.

---

## 3. 신규 헤드리스 테스트 스위트 (Suites 115 ~ 119, +23 assertions)

| 스위트 | 함수명 | 신규 Assertions | 검증 항목 |
| :---: | :--- | :---: | :--- |
| 115 | `test_spec29_event_condition_evaluator` | 7 | `item_rusty_key` 마스터 무결성, 빈 조건, `required_item_id`/`qty`, `required_event_id`, `required_event_state` + 커스텀 `fail_text_key`, `forbidden_event_id` |
| 116 | `test_spec29_game_state_and_save_manager_event_states_compat` | 6 | `event_states`/`event_counters` CRUD, `reset_progress()`, `SaveManager` v2 왕복 직렬화, 구버전 v1/v2 누락·오염 타입 무크래시 `{}` 폴백 |
| 117 | `test_spec29_state_scenes_and_decor_props_anchors` | 4 | 9종 고정 앵커 위치·`-Z` 정면 회전 정밀 검증, `DecorProps` 독립 빌드·`OmniLight3D`·미존재 GLB 스킵, `state_scenes` 교체·숨김·미존재 스킵·폴백·`build_floor()` 자동 동기화, 층 전환·`clear_dungeon()` 0 ObjectDB 누수 |
| 118 | `test_spec29_basic_gimmicks_chest_locked_door_healing_spring` | 4 | `chest` 인벤토리 가득 참 보류·지급·중복 방지, `locked_door` `can_enter_tile()` 차단·`consume_key` `false`/`true` 해금, `healing_spring` 무제한 `alive_full`·2회 한정 `hp_only` 고갈 차단·`all_with_revive`, `main.tscn` `EventManager.party_manager` 참조 연결 |
| 119 | `test_spec29_map_data_surface_tags_multi_compat` | 2 | Floor 3 기존 단일 문자열 `"swamp"` 호환 및 단일/다중 `["swamp", "dark"]`/미지정 타일 정규화 검증 |

---

## 4. 자동화 검증 결과 (전부 exit code `0`)

| 명령 | 검증 결과 | exit code |
| :--- | :--- | :---: |
| `godot --headless --path . --import` | `EventConditionEvaluator` 전역 클래스 등록 및 `item_strings.csv`·`world_strings.csv` 재임포트 완료 (스크립트 오류 0건) | `0` |
| `godot --headless --path . --script res://scripts/tests/test_runner.gd` | **`=== TEST SUMMARY: 1205 passed, 0 failed ===`** (119 suites 전량 통과, 신규 SPEC-29 23 assertions 통과, 0 누수) | `0` |
| `python tools/validate_localization.py` | **`OK: Checked 673 string keys across 7 CSV files, 1 dialog files, and 12 master files.`** (기존 660 + 신규 13 = 673키) | `0` |
| `godot --headless --path . --script res://tools/validate_3d_modules.gd -- --biome forest` | **`OK: Validated 8 3D module(s) under res://assets/models/forest (0 violations).`** | `0` |
| `godot --headless --path . --script res://tools/validate_3d_modules.gd -- --biome dungeon` | **`OK: Validated 6 3D module(s) under res://assets/models/dungeon (0 violations).`** | `0` |
| `godot --headless --path . --script res://tools/profile_forest_regions.gd` | `4x4` `435.46ms`(192배치) / `5x5` `434.81ms`(125배치) / `20x20` `431.44ms`(8배치), `1,867` 인스턴스·`206,310` 삼각형 불변, 5회 왕복 `builder_children=11`, `outdoor_nodes=133`, `orphan_delta=0` | `0` |

---

## 5. 수동 확인 체크리스트 (에디터 실행 시)

- [ ] 기존 1~3층(`B1F`, `B2F`, `에메랄드 숲`) 진입 및 층 왕복 시 기존 외관·`LanternLights`·`WaterFloorMesh`·`SwampFloorMesh`·`EventProps` 회귀 없음 확인.
- [ ] `MapData`에 `chest` / `locked_door` / `healing_spring` 및 `decor_props` 샘플을 배치해 1인칭 이동 범프(`on_bump`), 상호작용(`E`/`Space`), `MessageLogUI` 한/영 전환 메시지 출력 및 세이브/로드 후 상태 복원 확인.
