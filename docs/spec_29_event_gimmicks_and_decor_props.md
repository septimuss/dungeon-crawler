# SPEC-29: 던전 이벤트 확장 뼈대(상태·조건·수동 장식) 및 기본 기믹 3종

## 1. 목표, 범위 및 명시적 비목표

### 1.1 구현 목표
게임디자인이 아직 확정되지 않은 심화 던전 기믹(함정, 부서지는 벽, 암흑/스펠 금지 구역 등)을 추후 재작업 없이 덧붙일 수 있도록 **확장 가능한 데이터·상태·조건·장식 뼈대**를 먼저 구축하고, 어느 던전에서도 공통으로 쓰이는 **기본 기믹 3종(보물상자, 잠긴 문/키 아이템, 회복 샘)**을 구현한다.

### 1.2 포함 범위
1. **이벤트 다단계 상태 저장 (`GameState.event_states` & `SaveManager`)**:
   - 기존 `triggered_events` (`bool` 1회성 기록)와 100% 하위 호환을 유지하면서, 문자열 상태(`"default"`, `"opened"`, `"unlocked"` 등)를 저장·복원하는 `event_states: Dictionary` 추가.
2. **공통 조건 검사기 (`EventConditionEvaluator`, 순수 `RefCounted`)**:
   - 이벤트 발동 전 `conditions` 딕셔너리(`required_item_id`, `required_event_id`, `required_event_state`, `forbidden_event_id`, `fail_text_key`)를 공통 판정하는 헤드리스 테스트 가능 클래스 신설.
3. **이벤트 프롭 상태별 모델 교체 (`state_scenes`)**:
   - 기존 `hide_when_triggered`에 더해, `DungeonBuilder`의 `EventProps`가 현재 `event_states` 값에 맞춰 3D 프롭 모델(예: 닫힌 상자 → 열린 상자)을 비파괴 교체하고 층 전환·세이브 로드 시 자동 복원하도록 확장.
4. **비로직 수동 장식 레이어 (`MapData.decor_props` & `DungeonBuilder.DecorProps`)**:
   - 게임 로직·세이브와 완전히 분리된 정적 수동 장식 배치 레이어 신설.
   - 좌표(`pos`)와 고정 앵커(`center`, `north_wall`, `east_wall`, `south_wall`, `west_wall`, `ne_corner`, `nw_corner`, `se_corner`, `sw_corner`)만으로 벽면·바닥에 자동 정렬 배치 지원.
5. **기본 던전 기믹 3종 (`EventManager` + `PlayerController`)**:
   - `chest` (보물상자): 아이템/골드 지급, 인벤토리 공간 부족 시 개봉 보류, 개봉 후 `"opened"` 상태 전이 및 프롭 교체/숨김.
   - `locked_door` (잠긴 문/통로): 잠금 상태에서 진입 차단(`can_enter_tile`), `conditions`의 키 아이템 보유 시 상호작용/진입 시도로 해금(`"unlocked"` 상태 전이, 옵션에 따라 키 소모 여부 선택).
   - `healing_spring` (회복 샘): 생존 파티원 HP/주문 슬롯 회복(옵션으로 부활·사용 횟수 제한 `max_uses` 지원), 영구 유지 또는 고갈 시 상태 전이.

### 1.3 명시적 비목표 (Non-Goals — 본 스펙에서 절대 구현 금지)
- **미확정 심화 기믹 금지**: 함정(`trap`) 발동/해제 로직, 부서지는 벽, 암흑 지대, 데미지 구역(늪지 데미지 포함), 스펠 금지 구역의 실제 게임 로직은 구현하지 않는다.
- **다이제스틱 심볼 금지**: NPC·에리어 보스용 원거리 시인성 빌보드/3D 마커(`MapSymbols`)는 `SPEC-30` 범위로 보류한다.
- **신규 3D GLB 모델·2K PBR 텍스처 제작 금지**: 실제 상자·샘·벽면 그림 등의 3D 에셋 제작 및 층별 대량 배치는 `BIOME-01` 트랙에서 수행한다. 본 스펙은 기존 폴백/테스트용 경로로 동작 검증만 수행한다.
- **신규 Autoload 및 신규 UI 스크롤바 금지**: `LocalizationManager` 단독 Autoload 정책과 Global No-Scrollbar Policy(`SPEC-19`), 단일 `WorldEnvironment` 정책을 엄수한다.
- **기존 `forest` / `dungeon` 바이옴 회귀 금지**: 기존 1~3층 외관, `LanternLights`, `SwampFloorMesh`, `WaterFloorMesh` 동작을 변경하지 않는다.

---

## 2. 파일 변경 목록

| 경로 | 구분 | 역할 |
| :--- | :--- | :--- |
| `res://scripts/systems/event_condition_evaluator.gd` | **신규** | 순수 `RefCounted` 이벤트 조건 판정기 (`conditions` 공통 훅, 헤드리스 단위 테스트 가능) |
| `res://scripts/game_state.gd` | 수정 | `event_states: Dictionary`, `event_counters: Dictionary` 추가 및 `get/set_event_state()`, `to_dict()`/`from_dict()` 직렬화 |
| `res://scripts/save_manager.gd` | 수정 | `event_states`, `event_counters` 세이브·로드 전달 (`SAVE_VERSION = 2` 유지, 구 세이브 누락 시 `{}` 기본값) |
| `res://scripts/map_data.gd` | 수정 | `get_floor_decor_props(floor_id)` 및 테스트용 override API 추가, `surface_tags` 다중 태그 조회 호환 헬퍼(`get_surface_tags_at`) 추가 |
| `res://scripts/dungeon_builder.gd` | 수정 | `EventProps`에 `state_scenes` 교체(`set_event_prop_state`, `sync_event_prop_states`) 추가, `DecorProps` 루트 및 9종 고정 앵커 배치 빌더(`_build_decor_props`) 추가 |
| `res://scripts/event_manager.gd` | 수정 | `@export var party_manager: PartyManager` 추가, `conditions` 선행 검사, `can_enter_tile()`, 기본 기믹 3종(`chest`, `locked_door`, `healing_spring`) 핸들러 구현 |
| `res://scripts/player_controller.gd` | 수정 | `_try_move()`에 `event_manager.can_enter_tile()` 차단 검사 및 잠긴 문 진입 시도 시 범프 + `on_bump` 트리거 연결 |
| `res://scenes/main.tscn` | 수정 | `EventManager` 노드의 `party_manager` Export 참조 연결 |
| `res://data/master/items.json` | 수정 | 잠긴 문 테스트 및 샘플용 키 아이템 1종(`item_rusty_key`, `category: "key_item"`) 추가 |
| `res://data/localization/world_strings.csv` | 수정 | 상자·잠긴 문·회복 샘·조건 미충족 메시지 로컬라이제이션 키 추가 (`ko`, `en`) |
| `res://data/localization/item_strings.csv` | 수정 | `item_rusty_key` 이름/설명 키 추가 (`ko`, `en`) |
| `res://scripts/tests/test_runner.gd` | 수정 | `SPEC-29` 헤드리스 테스트 스위트 추가 (조건 평가, 상태 저장·하위 호환, `state_scenes` 교체, `decor_props` 앵커 계산, 기믹 3종) |
| `res://docs/SPEC_29_LOG.md` | **신규** | Antigravity 구현 완료 보고서 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `SPEC-29` 완료 상태, 테스트 수, 로컬라이제이션 키 수 갱신 |

---

## 3. 확장 뼈대 스키마 및 아키텍처 계약

### 3.1 이벤트 상태 저장 (`GameState` & `SaveManager`)

기존 `triggered_events: Dictionary`는 그대로 유지하고, 다단계 상태와 횟수 제한 기믹(예: 3회 한정 회복 샘)을 위해 두 딕셔너리를 추가한다.

```gdscript
# scripts/game_state.gd
var event_states: Dictionary = {}    # event_id (String) -> state_name (String), 예: "opened", "unlocked"
var event_counters: Dictionary = {}  # event_id (String) -> count (int), 예: 회복 샘 사용 횟수

func get_event_state(event_id: String, default_state: String = "default") -> String
func set_event_state(event_id: String, state_name: String) -> void
func has_event_state(event_id: String) -> bool
func get_event_counter(event_id: String) -> int
func increment_event_counter(event_id: String, delta: int = 1) -> int
```

- **세이브 하위 호환 계약**:
  - `SaveManager.SAVE_VERSION`은 `2`를 유지한다.
  - `to_dict()`는 `"event_states"`와 `"event_counters"`를 저장한다.
  - `from_dict()`는 구버전 `save.json`에 해당 키가 없거나 타입이 잘못되어도 크래시 없이 `{}`로 초기화한다.
  - `reset_progress()` 호출 시 `triggered_events`, `event_states`, `event_counters`를 모두 비운다.

### 3.2 공통 조건 검사기 (`EventConditionEvaluator`)

`res://scripts/systems/event_condition_evaluator.gd`를 순수 `RefCounted` 클래스로 작성하여 `EventManager`와 헤드리스 테스트가 동일 로직을 사용한다.

```gdscript
class_name EventConditionEvaluator
extends RefCounted

# 반환 형식:
# {
#   "passed": bool,
#   "reason": String,         # "" | "missing_item" | "missing_event" | "wrong_state" | "forbidden_event"
#   "fail_text_key": String,  # 조건 미충족 시 출력할 로컬라이제이션 키
#   "missing_item_id": String
# }
static func evaluate(
	conditions: Dictionary,
	game_state: GameState,
	party_inventory: PartyInventory
) -> Dictionary
```

지원하는 `conditions` 필드:

| 키 | 타입 | 판정 규칙 |
| :--- | :--- | :--- |
| `required_item_id` | `String` | `party_inventory.find_items_by_id(id)` 결과 총 수량이 `required_item_qty`(기본 `1`) 이상일 것 |
| `required_item_qty` | `int` | 필요 수량 (생략 시 `1`) |
| `required_event_id` | `String` | `game_state.has_triggered_event(id)`가 `true`일 것 |
| `required_event_state` | `Dictionary` | `{ "event_id": String, "state": String }` 일치 여부 검사 |
| `forbidden_event_id` | `String` | `game_state.has_triggered_event(id)`가 `false`일 것 |
| `fail_text_key` | `String` | 조건 미충족 시 메시지 로그에 출력할 키 (미지정 시 사유별 기본 키 사용) |

- `EventManager.try_trigger()`는 이벤트 타입 분기 **이전**에 `conditions`를 검사한다.
- 단, `locked_door`는 이미 `"unlocked"` 상태라면 조건 검사를 건너뛰고 통과 처리한다.

### 3.3 이벤트 프롭 상태별 모델 교체 (`state_scenes`)

`MapData` 이벤트 딕셔너리에서 기존 단일(`prop_scene`)·다중(`props`) 스키마와 100% 호환되면서, 상태별 모델 맵을 추가로 선언할 수 있다.

```gdscript
# 예시: 닫힘/열림 모델이 다른 보물상자
Vector2i(4, 5): {
	"id": "b1f_chest_01",
	"type": "chest",
	"trigger": "on_interact",
	"once": false,
	"state_scenes": {
		"default": {
			"prop_scene": "res://assets/models/dungeon/prop_chest_closed.glb",
			"prop_offset": Vector3(0.0, 0.0, 0.0),
			"prop_rotation_degrees": Vector3(0.0, 180.0, 0.0),
		},
		"opened": {
			"prop_scene": "res://assets/models/dungeon/prop_chest_open.glb",
			"prop_offset": Vector3(0.0, 0.0, 0.0),
			"prop_rotation_degrees": Vector3(0.0, 180.0, 0.0),
		},
	},
	"data": {
		"gold": 50,
		"items": [{ "item_id": "item_rusty_key", "quantity": 1, "identified": true }],
	},
}
```

- **빌더 동작 계약 (`DungeonBuilder`)**:
  - `state_scenes`의 값은 `String`(GLB 경로 단축 표기) 또는 `Dictionary`(`prop_scene`, `prop_fallback`, `prop_offset`, `prop_rotation_degrees`, `prop_scale`, `prop_light_*`) 모두 허용한다.
  - `set_event_prop_state(event_id: String, state_name: String)` 호출 시 기존 `holder`의 자식 노드를 `queue_free()`가 아닌 안전 해제 패턴(테스트/즉시 전환 시 `ObjectDB` 누수 0 보장: `remove_child` 후 `free()` 또는 씬 트리 밖 정리 규칙 준수)으로 교체하고 새 상태 엔트리를 인스턴스화한다.
  - 해당 상태 키가 `state_scenes`에 없으면 `"default"`로 폴백한다. 상태 값이 빈 문자열 `""` 또는 `null`이면 해당 상태에서 프롭을 비운다(숨김 효과).
  - `build_floor(floor_id)` 직후 `sync_event_prop_states(game_state.triggered_events, game_state.event_states)`를 호출해 층 재진입·세이브 로드 시 최신 상태를 즉시 복원한다.
  - 에셋 경로의 `.glb`가 아직 디스크에 없을 경우(`registry.load_prop_scene()`가 `null` 반환), 크래시나 에러 없이 안전하게 스킵하고 테스트·플레이가 정상 진행되어야 한다.

### 3.4 비로직 수동 장식 레이어 (`MapData.decor_props` & `DungeonBuilder.DecorProps`)

게임 로직·트리거·세이브와 무관한 디자이너 수동 배치 오브젝트를 위한 전용 레이어를 신설한다.

```gdscript
# MapData 층 딕셔너리 내 신규 선택 키: "decor_props": Array[Dictionary]
"decor_props": [
	{
		"id": "b1f_painting_01",            # 선택 (디버그/테스트 식별용)
		"pos": Vector2i(2, 2),              # 필수: 20x20 그리드 좌표
		"anchor": "east_wall",              # 선택 (기본 "center")
		"prop_scene": "res://assets/models/dungeon/decor_painting_a.glb",
		"prop_offset": Vector3(0.0, 1.35, 0.0),       # 앵커 기준 추가 로컬 오프셋
		"prop_rotation_degrees": Vector3.ZERO,        # 앵커 기본 회전 + 추가 회전
		"prop_scale": Vector3.ONE,
		"prop_light_color": Color(1.0, 0.85, 0.6, 1.0), # 선택
		"prop_light_energy": 0.0,                       # 0 초과일 때만 OmniLight3D 부착
		"prop_light_range": 3.0,
	},
]
```

**고정 앵커(`anchor`) 좌표·회전 규격** (`TILE = 2.0m`, 반폭 `H = tile_size * 0.5 = 1.0m`, 벽면 이격 마진 `M = 0.04m`, 프롭 로컬 `-Z`가 통로 정면을 향하는 프로젝트 3D 모듈 규약 준수):

| `anchor` 값 | 기준 위치 (`grid_to_world` 대비 오프셋) | 기본 Y축 회전 (`rotation_degrees.y`) | 용도 예시 |
| :--- | :--- | :--- | :--- |
| `"center"` | `(0, 0, 0)` | `0°` | 방 중앙 오브젝트, 러그, 바닥 장식 |
| `"north_wall"` | `(0, 0, -(H - M))` | `180°` (남쪽 통로 향함) | 북쪽 벽 액자, 릴리프, 촛대 |
| `"south_wall"` | `(0, 0, +(H - M))` | `0°` (북쪽 통로 향함) | 남쪽 벽 액자, 태피스트리 |
| `"east_wall"` | `(+(H - M), 0, 0)` | `90°` (서쪽 통로 향함) | 동쪽 벽 액자, 벽감 |
| `"west_wall"` | `(-(H - M), 0, 0)` | `-90°` (동쪽 통로 향함) | 서쪽 벽 액자, 벽감 |
| `"ne_corner"` | `(+(H - 0.25), 0, -(H - 0.25))` | `135°` | 북동 코너 화분·항아리·기둥 장식 |
| `"nw_corner"` | `(-(H - 0.25), 0, -(H - 0.25))` | `-135°` | 북서 코너 장식 |
| `"se_corner"` | `(+(H - 0.25), 0, +(H - 0.25))` | `45°` | 남동 코너 장식 |
| `"sw_corner"` | `(-(H - 0.25), 0, +(H - 0.25))` | `-45°` | 남서 코너 장식 |

- `anchor` 계산은 `DungeonBuilder.resolve_decor_anchor_transform(anchor: String, tile_size: float)` 정적 함수로 분리해 헤드리스 테스트에서 직접 검증한다.
- `DecorProps` 노드는 `DungeonBuilder` 직속 자식으로 생성하며, 층 전환 및 `clear_dungeon()` 시 누수 없이 해제한다.
- `MapData.set_floor_decor_props_override(floor_id, array)` / `clear_floor_decor_props_override(floor_id)`를 제공해 테스트가 프로덕션 맵 데이터를 오염시키지 않도록 한다.

### 3.5 `surface_tags` 다중 태그 확장 호환 훅 (미래 대비 최소 변경)
- 기존 `MapData.get_surface_tag(grid_pos, floor_id) -> String`은 100% 유지한다.
- 신규 `MapData.get_surface_tags_at(grid_pos, floor_id) -> Array[String]`을 추가해 `surface_tags[pos]`가 `String`이면 `[tag]`, `Array`이면 문자열 배열로 정규화해 반환한다. (실제 데미지·암흑·스펠 금지 효과는 구현하지 않는다.)

---

## 4. 기본 던전 기믹 3종 상세 계약 (`EventManager`)

### 4.1 보물상자 (`type: "chest"`)
- **트리거**: `"on_interact"`
- **상태 흐름**: `"default"` → `"opened"`
- **데이터 스키마 (`data`)**:
  - `gold: int` (선택, 기본 `0`)
  - `items: Array[Dictionary]` (선택, 각 항목: `{ "item_id": String, "quantity": int (기본 1), "identified": bool (기본 true) }`)
  - `open_text_key: String` (선택, 커스텀 개봉 메시지)
  - `empty_text_key: String` (선택, 이미 열렸을 때 메시지)
- **처리 규칙**:
  1. 현재 `game_state.get_event_state(event_id)`가 `"opened"`이면 `empty_text_key`(기본 `EVENT_CHEST_ALREADY_OPENED`) 출력 후 종료.
  2. `items`가 존재하면 지급 전 `party_manager.party_inventory.has_space(needed_slots)`를 검사한다. 공간이 부족하면 `EVENT_CHEST_INVENTORY_FULL`을 출력하고 **상태를 변경하지 않는다(개봉 보류)**.
  3. 공간이 충분하면 `gold > 0` 시 `party_manager.add_gold(gold)`, 각 아이템을 `party_inventory.add_item_instance(...)`로 지급한다.
  4. `game_state.set_event_state(event_id, "opened")` 및 `mark_event_triggered(event_id)` 호출 후, `dungeon_builder.set_event_prop_state(event_id, "opened")`와 `_hide_event_prop_if_configured()`를 실행한다.
  5. 획득 내역(골드/아이템명)을 `MessageLogUI`에 출력한다.

### 4.2 잠긴 문 / 통로 (`type: "locked_door"`)
- **트리거**: `"on_interact"` 또는 `"on_bump"` (잠긴 칸으로 이동 시도 시)
- **상태 흐름**: `"default"`(잠김) → `"unlocked"`(해금)
- **진입 차단 계약**:
  - `EventManager.can_enter_tile(floor_id: int, grid_pos: Vector2i) -> bool` 추가.
  - 해당 좌표의 이벤트가 `type == "locked_door"`이고 `game_state.get_event_state(event_id) != "unlocked"`이면 `false`를 반환한다.
  - `PlayerController._try_move()`는 `MapData.is_walkable(target_grid, floor_id)` 통과 후 `event_manager.can_enter_tile(floor_id, target_grid)`가 `false`이면 벽 충돌과 동일하게 `_play_wall_bump(step_sign)`을 재생하고 `event_manager.try_trigger(floor_id, target_grid, "on_bump")`를 호출한다.
- **해금 규칙 (`conditions` + `data`)**:
  - `conditions.required_item_id`에 키 아이템 ID 지정 (예: `"item_rusty_key"`).
  - `data.consume_key: bool` (기본 `false`, `true`이면 해금 시 인벤토리에서 해당 키 1개 소비).
  - `data.locked_text_key: String` (기본 `EVENT_DOOR_LOCKED`), `data.unlock_text_key: String` (기본 `EVENT_DOOR_UNLOCKED`).
  - 키 미보유 시: 잠김 메시지 출력, 상태 유지(진입 불가 유지).
  - 키 보유 시: `consume_key` 처리 → `set_event_state(event_id, "unlocked")` & `mark_event_triggered(event_id)` → `set_event_prop_state(event_id, "unlocked")` & `_hide_event_prop_if_configured()` → 해금 메시지 출력. 이후 해당 타일 진입 가능.

### 4.3 회복 샘 (`type: "healing_spring"`)
- **트리거**: `"on_interact"`
- **상태 흐름**: 영구형(`max_uses <= 0`)은 `"default"` 유지 / 횟수 제한형(`max_uses > 0`)은 소진 시 `"depleted"` 전이.
- **데이터 스키마 (`data`)**:
  - `heal_mode: String` — `"alive_full"` (기본: 생존 파티원 HP·주문 슬롯 전회복, `party_manager.heal_alive_members()`), `"hp_only"` (생존 파티원 HP만 전회복), `"all_with_revive"` (부활 포함 전체 회복, `party_manager.heal_all()`).
  - `max_uses: int` (기본 `0` = 무제한, 양수이면 해당 횟수까지만 작동).
  - `heal_text_key: String` (기본 `EVENT_SPRING_HEALED`), `depleted_text_key: String` (기본 `EVENT_SPRING_DEPLETED`).
- **처리 규칙**:
  1. `max_uses > 0`이고 `game_state.get_event_counter(event_id) >= max_uses`이면 `depleted_text_key` 출력 후 종료.
  2. `heal_mode`에 따라 `party_manager` 회복 메서드 실행 및 `party_manager.party_updated.emit()`.
  3. `max_uses > 0`이면 `increment_event_counter(event_id)` 실행. 새 카운트가 `max_uses`에 도달하면 `set_event_state(event_id, "depleted")`, `set_event_prop_state(event_id, "depleted")`, `_hide_event_prop_if_configured()` 호출.
  4. 회복 완료 메시지를 `MessageLogUI`에 출력한다.

---

## 5. 로컬라이제이션 및 마스터 데이터 추가 규격

- **마스터 아이템 (`res://data/master/items.json`)**:
  - `item_rusty_key` 추가 (`category: "key_item"`, `stackable: true`, `tags: ["key"]`, `slot_type: ""`).
- **로컬라이제이션 키 (`res://data/localization/world_strings.csv`, `item_strings.csv`)**:
  - `NAME_` 접두사 금지 규칙을 준수하며, `ko` / `en` 양쪽을 반드시 채운다.

| CSV 파일 | 키 | 한국어 (`ko`) | 영어 (`en`) |
| :--- | :--- | :--- | :--- |
| `item_strings.csv` | `ITEM_RUSTY_KEY_NAME` | 녹슨 열쇠 | Rusty Key |
| `item_strings.csv` | `ITEM_RUSTY_KEY_DESC` | 낡은 자물쇠를 여는 데 쓰는 철제 열쇠. | An iron key used to open an old lock. |
| `world_strings.csv` | `EVENT_CONDITION_MISSING_ITEM` | 필요한 열쇠나 아이템이 부족하다. | You are missing the required key or item. |
| `world_strings.csv` | `EVENT_CONDITION_LOCKED` | 아직 작동시킬 수 없다. | Nothing happens yet. |
| `world_strings.csv` | `EVENT_CHEST_OPENED_GOLD` | 상자를 열었다! {gold}G를 얻었다. | Opened the chest! Found {gold}G. |
| `world_strings.csv` | `EVENT_CHEST_OPENED_ITEM` | 상자를 열었다! {item}을(를) 얻었다. | Opened the chest! Obtained {item}. |
| `world_strings.csv` | `EVENT_CHEST_OPENED_EMPTY` | 상자를 열었지만 비어 있었다. | Opened the chest, but it was empty. |
| `world_strings.csv` | `EVENT_CHEST_ALREADY_OPENED` | 이미 열려 있는 상자다. | This chest has already been opened. |
| `world_strings.csv` | `EVENT_CHEST_INVENTORY_FULL` | 소지품이 가득 차서 상자를 비울 수 없다. | Your inventory is full. |
| `world_strings.csv` | `EVENT_DOOR_LOCKED` | 단단히 잠겨 있다. 열쇠가 필요하다. | It is locked tight. A key is required. |
| `world_strings.csv` | `EVENT_DOOR_UNLOCKED` | 열쇠로 잠긴 문을 열었다! | Unlocked the door with the key! |
| `world_strings.csv` | `EVENT_SPRING_HEALED` | 맑은 샘물을 마셔 파티의 기력이 회복되었다. | The clear spring restores the party's vitality. |
| `world_strings.csv` | `EVENT_SPRING_DEPLETED` | 샘물이 말라 더 이상 마실 수 없다. | The spring has run dry. |

---

## 6. 수락 기준 및 자동화 검증

### 6.1 신규 헤드리스 테스트 스위트 (`res://scripts/tests/test_runner.gd`)
기존 `114 suites / 1182 assertions` 전량 통과에 더해 아래 `SPEC-29` 검증 스위트를 추가한다.

1. **`EventConditionEvaluator` 단위 테스트**: `required_item_id`(부족/충족), `required_event_id`, `required_event_state`, `forbidden_event_id`, 커스텀 `fail_text_key` 판정 검증.
2. **`GameState` & `SaveManager` 하위 호환 테스트**: `event_states`/`event_counters` 왕복 직렬화 + 해당 키가 없는 구버전 v1/v2 세이브 딕셔너리 로드 시 무크래시 및 기본값 `{}` 복원 검증.
3. **`DungeonBuilder` `state_scenes` & `DecorProps` 테스트**:
   - `resolve_decor_anchor_transform()` 9종 앵커 위치·회전 정확성 검증.
   - `DecorProps`가 `events`와 독립적으로 생성·정리되며 `ObjectDB` 누수 `0`임을 검증.
   - `set_event_prop_state()` 및 `sync_event_prop_states()` 호출 시 상태별 노드 교체·빈 상태 숨김·미존재 GLB 안전 스킵 검증.
4. **기본 기믹 3종 통합 테스트**:
   - `chest`: 인벤토리 가득 참 → 보류(`"default"` 유지) / 공간 확보 → 골드·아이템 지급 + `"opened"` 전이 / 재상호작용 시 중복 지급 방지.
   - `locked_door`: 잠금 시 `can_enter_tile() == false` → 키 없이 시도 시 유지 → 키 소지 후 해금(`"unlocked"`, `consume_key` true/false 모두 검증) → `can_enter_tile() == true`.
   - `healing_spring`: 무제한형 반복 회복 / `max_uses: 2` 제한형 2회 회복 후 `"depleted"` 전이 및 3회차 차단 검증.
5. **`MapData.get_surface_tags_at()` 호환 테스트**: 단일 문자열(`"swamp"`)과 배열(`["swamp", "dark"]`) 모두 정규화 배열로 반환됨을 검증.

### 6.2 필수 검증 명령 (전부 exit code `0` 필수)
```powershell
godot --headless --path . --script res://scripts/tests/test_runner.gd
python tools/validate_localization.py
godot --headless --path . --script res://tools/validate_3d_modules.gd --biome forest
godot --headless --path . --script res://tools/validate_3d_modules.gd --biome dungeon
godot --headless --path . --script res://tools/profile_forest_regions.gd
```

### 6.3 완료 보고 의무 (Antigravity 필수)
- 구현 및 검증 통과 후 `res://docs/SPEC_29_LOG.md`를 작성하여 변경 파일, 신규 테스트 수, 검증 명령 출력을 기록한다.
- `res://docs/PROJECT_CONTEXT.md`에 `SPEC-29` 완료 내역, 갱신된 총 테스트 스위트/어설션 수, 로컬라이제이션 키 수를 반영한다.
