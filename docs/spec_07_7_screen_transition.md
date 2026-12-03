# SPEC-07.7: 다이아몬드 화면 전환 시스템 (Screen Transition)

## 1. 목표, 범위 및 비목표

### 목표
`res://scenes/main.tscn` 단일 씬 구조(모드 전환 및 층 재빌드 기반)에 데이터 드리븐 방식의 **다이아몬드 격자 화면 전환(Diamond-based Screen Transition)** 시스템을 도입한다. 초기 5개 전환 지점에 일관된 연출을 적용하되, 추후 전환 지점의 추가·삭제·비활성화 및 셰이더 교체가 호출부 수정 없이 가능하도록 확장 가능한 레지스트리 구조로 설계한다.

### 선행 조건 및 프로젝트 규약
- **엔진 / 언어**: Godot 4.7.2 / 정적 타이핑 GDScript
- **아키텍처**: `res://scenes/main.tscn` 내부에서 `GameState.Mode` (`EXPLORE`, `EVENT`, `COMBAT`, `TOWN`) 및 `DungeonBuilder` / `EnvironmentController` 상태를 전환하는 구조 (`change_scene_to_file()` 미사용)
- **아트 방향**: 고해상도 2D UI 기조 유지 (`use_pixel_filter = false`, 레트로 픽셀 아트화 금지). 다이아몬드 타일은 선명한 기하학적 엣지로 렌더링한다.
- **렌더링 제약**:
  - `main.tscn`의 `EnvironmentController`가 관리하는 단일 `WorldEnvironment` 외에 추가 `WorldEnvironment`를 생성하지 않는다.
  - `ShaderMaterial`과 `CanvasItemMaterial`을 동일 노드에 혼용하지 않는다.
- **UI 입력 규약**: 전환 중 모든 입력(`WASD`, 화살표, `Enter`, `Space`, `E`, `M`, 마우스 클릭)을 차단하며, 전환 종료 후 기존 통일 입력 규약(`Enter` 확인 / `Space` 취소, `Space`는 `ui_accept`와 분리)을 그대로 유지한다.
- **스펙 번호 안내**: 본 작업은 SPEC-07.6 이후 폴리싱 스펙(`SPEC-07.7`)으로 배치하며, 기존 로드맵의 `SPEC-08`(상점·장비·인벤토리)과 충돌하지 않는다.
- **레퍼런스 셰이더**: [Diamond-based Screen Transition - Godot Shaders](https://godotshaders.com/shader/diamond-based-screen-transition/) (CC0 라이선스, Godot 4.7.2 문법 및 분기 제거 최적화 반영)

### 비목표 (Non-Goals)
- 전환 효과음(SFX) 및 BGM 페이드 연동은 본 스펙에서 제외한다 (SPEC-10 오디오 스펙에서 `ScreenTransitionManager` 시그널에 연결 예정).
- `SaveManager` (`user://save.json`) 스키마는 변경하지 않는다 (전환 상태는 휘발성 런타임 상태).
- `ResourceLoader.load_threaded_request()` 기반 별도 씬 파일 비동기 로딩 및 로딩 진행률 바는 구현하지 않는다 (현재 모든 모드가 `main.tscn` 내 노드 전환으로 동작).
- 다이아몬드 외 타 전환 셰이더(번 디졸브, 스크린 셰터 등) 제작은 본 스펙에 포함하지 않는다 (단, `TransitionPreset.custom_shader` 슬롯으로 추후 확장 경로만 열어둔다).

## 2. 파일 변경 목록

| 경로 | 구분 | 역할 |
| :--- | :--- | :--- |
| `res://vfx/shaders/diamond_transition.gdshader` | 신규 | Godot 4.7.2 최적화 다이아몬드 격자 전환 셰이더 (방향·역재생·페더 지원) |
| `res://scripts/data/transition_preset.gd` | 신규 | `TransitionPreset` (`Resource`) 데이터 클래스 |
| `res://resources/transitions/default.tres` | 신규 | 기본 폴백 다이아몬드 전환 프리셋 |
| `res://resources/transitions/town_to_dungeon.tres` | 신규 | 타운 → 던전 진입 프리셋 |
| `res://resources/transitions/dungeon_to_town.tres` | 신규 | 던전 → 타운 복귀 프리셋 |
| `res://resources/transitions/dungeon_to_combat.tres` | 신규 | 던전 → 전투 화면 진입 프리셋 |
| `res://resources/transitions/combat_to_dungeon.tres` | 신규 | 전투 화면 → 던전 복귀 프리셋 |
| `res://resources/transitions/dungeon_floor_change.tres` | 신규 | 던전 층 이동(계단) 프리셋 |
| `res://scripts/ui/screen_transition_manager.gd` | 신규 | `ScreenTransitionManager` (`CanvasLayer`) 전환 실행기 및 프리셋 레지스트리 |
| `res://scenes/ui/screen_transition.tscn` | 신규 | 최상위 `CanvasLayer (layer = 120)` + 풀스크린 `ColorRect` 씬 |
| `res://scenes/main.tscn` | 수정 | `ScreenTransition` 인스턴스 배치 및 매니저/UI 노드 참조 연결 |
| `res://scripts/game_state.gd` | 수정 | `is_transitioning: bool` 플래그 및 전환 상태 시그널 추가 |
| `res://scripts/player_controller.gd` | 수정 | `is_transitioning` 동안 이동·회전·상호작용·랜덤 인카운터 차단 |
| `res://scripts/automap_ui.gd` | 수정 | `is_transitioning` 동안 `M` 키 오토맵 토글 차단 |
| `res://scripts/town/town_ui.gd` | 수정 | 타운 → 던전/숲 출발 시 `&"town_to_dungeon"` 전환 적용 및 전환 중 입력 차단 |
| `res://scripts/event_manager.gd` | 수정 | `town_exit` (`&"dungeon_to_town"`), `stairs` (`&"dungeon_floor_change"`) 전환 적용 |
| `res://scripts/combat/combat_manager.gd` | 수정 | 전투 진입(`&"dungeon_to_combat"`) 및 전투 종료 복귀(`&"combat_to_dungeon"` / `&"dungeon_to_town"`) 전환 적용 |
| `res://scripts/combat/combat_ui.gd` | 수정 | `ENCOUNTER` 배너 종료 후 전환 연결 및 전환 중 전투 커맨드 입력 차단 |

## 3. 확장성 아키텍처 설계

전환 지점이 추후 수시로 추가되거나 삭제될 수 있으므로, **호출부(Call Site)와 연출 정의(Preset)를 완전히 분리**한다.

### 핵심 원칙
1. **StringName ID 기반 레지스트리**: 호출부는 셰이더나 시간값을 직접 알지 않고, `StringName` ID와 **중간 교체 콜백(`Callable`)**만 전달한다.
2. **안전한 무중단 삭제/비활성화**:
   - 특정 전환을 끄고 싶을 때는 해당 `.tres`의 `enabled = false`로 바꾸거나 매니저 배열에서 제거하기만 하면 된다.
   - `ScreenTransitionManager.play()`는 ID가 없거나 `enabled == false`인 경우 에러를 내지 않고 **`on_midpoint.call()`을 즉시 실행**한다(Zero-crash fallback).
3. **신규 전환 지점 추가 비용 최소화**:
   - 새 `.tres` 리소스를 `res://resources/transitions/`에 생성하고 `ScreenTransitionManager`의 `presets` 배열에 등록(또는 폴더 자동 로드)한 뒤, 대상 스크립트에서 `await screen_transition.play(&"new_id", func() -> void: ...)` 한 줄만 감싸면 완료된다.
4. **오디오/이벤트 확장 훅(Signals)**:
   - `transition_started(transition_id: StringName)`
   - `transition_midpoint(transition_id: StringName)`
   - `transition_finished(transition_id: StringName)`
   - 추후 SPEC-10(오디오)에서 전환별 SFX/BGM 페이드를 코드 침투 없이 시그널로 연결할 수 있다.

### 표준 호출 인터페이스 (`ScreenTransitionManager`)
```gdscript
## transition_id에 해당하는 프리셋으로 화면을 닫고 -> on_midpoint 실행 -> 화면을 연다.
## 프리셋이 없거나 enabled == false이면 연출 없이 on_midpoint만 즉시 실행한다.
func play(transition_id: StringName, on_midpoint: Callable) -> void
```
- **전환 흐름**:
  1. 이미 전환 중(`_is_transitioning == true`)이면 중복 호출을 무시하고 경고(`push_warning`) 후 즉시 반환한다.
  2. `transition_id`로 프리셋 조회 (미등록 시 `fallback_to_default` 옵션이 `true`면 `default_preset` 사용, `false`면 즉시 `on_midpoint` 실행. 기본값은 **미등록 ID = 즉시 실행**으로 두어 목록에서 삭제된 전환이 조용히 비활성화되도록 한다).
  3. `GameState.is_transitioning = true`, `ColorRect.mouse_filter = Control.MOUSE_FILTER_STOP`, `transition_started` 발행.
  4. **Close 단계**: `progress: 0.0 -> 1.0` (`close_duration`).
  5. **Midpoint 실행**: `transition_midpoint` 발행 후 `await on_midpoint.call()` 실행 (동기 함수와 코루틴 모두 지원).
  6. **Hold 단계**: `hold_duration > 0.0`이면 해당 시간(또는 최소 1 `process_frame`) 대기하여 3D 던전 재빌드 및 UI 레이아웃 첫 프레임 렌더 안정화.
  7. **Open 단계**: `reverse_reveal == true`면 셰이더 `is_revealing = true` 상태에서 `progress: 0.0 -> 1.0`으로 같은 방향 스윕하며 걷힘; `false`면 `progress: 1.0 -> 0.0` 역재생.
  8. `ColorRect.visible = false`, `ColorRect.mouse_filter = Control.MOUSE_FILTER_IGNORE`, `GameState.is_transitioning = false`, `transition_finished` 발행.

## 4. 셰이더 명세 (`res://vfx/shaders/diamond_transition.gdshader`)

[Diamond-based Screen Transition - Godot Shaders](https://godotshaders.com/shader/diamond-based-screen-transition/) 원문을 Godot 4.7.2에 맞게 다음 4가지 항목으로 개선한다.
1. **Godot 4 문법 정정**: Godot 3 리터럴(`10f`, `4f`)을 `48.0`, `3.0` 등 표준 float 리터럴로 수정한다.
2. **분기 제거 및 부드러운 엣지**: `if (...) discard;` 대신 `smoothstep()`을 사용해 GPU 분기를 없애고, 고해상도 2D 기조에 맞는 미세 안티앨리어싱(`edge_feather`)을 적용한다.
3. **진행도 정규화 (`3.0` 범위)**: `x_dist + y_dist`의 최대값 `1.0`과 방향 축 투영의 최대값 `2.0`을 합산한 `3.0`을 기준으로 정규화하여, `progress`가 `0.0`일 때 완전 투명, `1.0`일 때 완전 불투명이 되며 불필요한 공백 구간(dead time)을 제거한다.
4. **방향성 및 전진 걷힘(`is_revealing`)**: `sweep_direction`으로 대각선·수직·수평 방향을 자유롭게 지정하고, 열릴 때도 같은 방향으로 다이아몬드가 사라지게 제어한다.

```glsl
shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float diamond_pixel_size : hint_range(8.0, 160.0) = 48.0;
uniform vec4 fill_color : source_color = vec4(0.04, 0.04, 0.07, 1.0);
uniform vec2 sweep_direction = vec2(1.0, 1.0);
uniform bool is_revealing = false;
uniform float edge_feather : hint_range(0.001, 0.15) = 0.02;

void fragment() {
	vec2 frag_grid = fract(FRAGCOORD.xy / max(diamond_pixel_size, 1.0));
	float diamond_dist = abs(frag_grid.x - 0.5) + abs(frag_grid.y - 0.5); // 0.0 ~ 1.0

	// 방향 벡터 부호에 따라 UV 축을 0.0 ~ 1.0 범위로 정렬
	float axis_x = sweep_direction.x >= 0.0 ? UV.x : (1.0 - UV.x);
	float axis_y = sweep_direction.y >= 0.0 ? UV.y : (1.0 - UV.y);

	vec2 abs_dir = abs(sweep_direction);
	float dir_sum = max(abs_dir.x + abs_dir.y, 0.0001);
	float sweep_coord = (axis_x * abs_dir.x + axis_y * abs_dir.y) / dir_sum; // 0.0 ~ 1.0

	// diamond_dist(0~1) + sweep_coord * 2.0(0~2) => 총 0.0 ~ 3.0 범위
	float metric = (diamond_dist + sweep_coord * 2.0) / 3.0; // 0.0 ~ 1.0

	// progress가 0일 때 완전 투명(닫기) / 완전 불투명(열기), 1일 때 반대 보장
	float threshold = mix(-edge_feather, 1.0 + edge_feather, progress);
	float mask = 1.0 - smoothstep(threshold - edge_feather, threshold + edge_feather, metric);

	float alpha = is_revealing ? (1.0 - mask) : mask;
	COLOR = vec4(fill_color.rgb, fill_color.a * alpha);
}
```

## 5. 데이터 스키마 (`TransitionPreset`) 및 초기 프리셋 5종

### `res://scripts/data/transition_preset.gd`
```gdscript
class_name TransitionPreset
extends Resource

@export var id: StringName = &""
@export var enabled: bool = true
@export var fill_color: Color = Color(0.04, 0.04, 0.07, 1.0)
@export_range(8.0, 160.0, 1.0) var diamond_pixel_size: float = 48.0
@export_range(0.05, 2.0, 0.01) var close_duration: float = 0.35
@export_range(0.0, 1.0, 0.01) var hold_duration: float = 0.05
@export_range(0.05, 2.0, 0.01) var open_duration: float = 0.35
@export var sweep_direction: Vector2 = Vector2(1.0, 1.0)
@export var reverse_reveal: bool = true
@export_range(0.001, 0.15, 0.001) var edge_feather: float = 0.02
@export var trans_type: Tween.TransitionType = Tween.TRANS_CUBIC
@export var ease_type: Tween.EaseType = Tween.EASE_IN_OUT
@export var custom_shader: Shader = null
```

### 초기 프리셋 5종 + 기본 폴백 설정값

| 리소스 파일 | `id` | `fill_color` | `diamond_pixel_size` | `close / hold / open (초)` | `sweep_direction` | `reverse_reveal` |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `default.tres` | `&"default"` | `#0A0A12` | `48.0` | `0.35 / 0.05 / 0.35` | `(1, 1)` 좌상→우하 | `true` |
| `town_to_dungeon.tres` | `&"town_to_dungeon"` | `#090910` | `48.0` | `0.40 / 0.08 / 0.40` | `(1, 1)` 좌상→우하 | `true` |
| `dungeon_to_town.tres` | `&"dungeon_to_town"` | `#0D111A` | `48.0` | `0.40 / 0.08 / 0.40` | `(-1, -1)` 우하→좌상 | `true` |
| `dungeon_to_combat.tres` | `&"dungeon_to_combat"` | `#14060A` | `40.0` | `0.26 / 0.04 / 0.28` | `(1, 0)` 좌→우 | `true` |
| `combat_to_dungeon.tres` | `&"combat_to_dungeon"` | `#090910` | `48.0` | `0.30 / 0.05 / 0.32` | `(-1, 0)` 우→좌 | `true` |
| `dungeon_floor_change.tres` | `&"dungeon_floor_change"` | `#07070C` | `52.0` | `0.35 / 0.08 / 0.35` | `(0, 1)` 상→하 | `true` |

## 6. 전환 지점별 연동 명세

### 1) 타운 → 던전 진입 (`&"town_to_dungeon"`)
- **호출 위치**: `res://scripts/town/town_ui.gd` (던전 또는 숲 출발 메뉴에서 `Enter` 확인 시)
- **Midpoint 처리**:
  - `TownUI` 숨김
  - 목적지 층(`1층 dungeon` 또는 `3층 forest` 등)으로 `GameState.current_floor` 설정
  - `DungeonBuilder` 빌드 및 `EnvironmentController` 바이옴 조명/안개/스카이 적용
  - `PlayerController` 시작 좌표/방향 배치
  - `GameState.Mode.EXPLORE` 전환 및 오토맵/탐험 로그 표시

### 2) 던전 → 타운 복귀 (`&"dungeon_to_town"`)
- **호출 위치**:
  - `res://scripts/event_manager.gd`의 `town_exit` 이벤트 처리부
  - `res://scripts/combat/combat_manager.gd`에서 파티 전멸 후 마을로 강제 복귀하는 분기(존재 시)
- **Midpoint 처리**:
  - 오토맵/탐험 로그/전투 UI 숨김
  - `GameState.Mode.TOWN` 전환 및 `TownUI` 표시/커서 초기화

### 3) 던전 → 전투 화면 진입 (`&"dungeon_to_combat"`)
- **호출 위치**: `res://scripts/combat/combat_manager.gd` 및 `res://scripts/combat/combat_ui.gd`
- **4-Stage 전투 UI 흐름과의 조화**:
  1. 랜덤 인카운터 또는 `encounter` 이벤트 발생 시, 먼저 기존 규약대로 **3D 던전 위에 1단계 `ENCOUNTER` 가로 배너**를 표시하고 짧은 타이머를 진행한다 (이 구간은 전환 전).
  2. `ENCOUNTER` 배너 타이머가 끝난 직후 `screen_transition.play(&"dungeon_to_combat", ...)`을 실행한다.
  3. **Midpoint 처리**: `ENCOUNTER` 배너·오토맵·탐험 로그 숨김, `battle_<biome>.png` 전용 배경·몬스터·우측 하단 스탠딩·하단 6인 파티 바를 활성화하고 2단계 `COMMAND` 상태로 진입한다.
  4. 화면이 열리면 즉시 전투 `COMMAND` 입력을 받을 수 있다.

### 4) 전투 화면 → 던전 복귀 (`&"combat_to_dungeon"`)
- **호출 위치**: `res://scripts/combat/combat_manager.gd` (전투 승리 보상 정산 완료 후 또는 도주 성공 후)
- **Midpoint 처리**:
  - 전투 UI(`CombatUI`) 전체 숨김
  - 3D 던전 뷰, 오토맵, 탐험 메시지 로그 복구
  - `GameState.Mode.EXPLORE` 복귀

### 5) 던전 층 이동 (`&"dungeon_floor_change"`)
- **호출 위치**: `res://scripts/event_manager.gd`의 `stairs` 이벤트 처리부
- **Midpoint 처리**:
  - `GameState.current_floor` 갱신
  - `DungeonBuilder`로 새 층 20x20 맵 재빌드 (`dungeon` ↔ `forest` 바이옴 교차 이동 포함)
  - `EnvironmentController` 실내/실외 환경 전환
  - `PlayerController` 목표 타일·방향으로 즉시 이동 및 `AutomapUI` 현재 층 갱신

## 7. 씬 계층, 입력 잠금 및 엣지 케이스

### 씬 계층 (`res://scenes/ui/screen_transition.tscn`)
- 루트 노드: `CanvasLayer` (`name = "ScreenTransition"`, `layer = 120`, `process_mode = PROCESS_MODE_ALWAYS`)
- 자식 노드: `ColorRect` (`name = "Overlay"`, `anchors_preset = FULL_RECT`, `visible = false`, `mouse_filter = MOUSE_FILTER_IGNORE`, `color = Color.WHITE`)
- `layer = 120`으로 설정하여 `TownUI`, `CombatUI`, `AutomapUI`, `MessageLogUI`, `ENCOUNTER` 배너보다 항상 최상단에 렌더링되도록 보장한다.

### 입력 잠금 및 상태 가드
- `GameState`에 `var is_transitioning: bool = false`를 두고, `ScreenTransitionManager`만 이 값을 제어한다.
- 아래 입력 핸들러 최상단에 `if game_state.is_transitioning: return` 가드를 추가한다:
  - `PlayerController`: 이동(`W/S`), 회전(`A/D`), 상호작용(`E`/`Space`), 랜덤 인카운터 판정
  - `AutomapUI`: 오토맵 토글(`M`)
  - `TownUI`: 커서 이동, `Enter` 확인, `Space` 취소
  - `CombatUI`: 커맨드/타겟 선택, `Enter` 확인, `Space` 취소
- `TownUI` / `CombatUI` / `EventManager` 등 어떤 UI에서도 `Space`가 `ui_accept`로 동작하지 않도록 기존 분리 규약을 유지한다.

### 엣지 케이스 및 폴백
- **프리셋 누락 / 비활성화**: `play(&"unknown_id", cb)` 또는 `enabled == false`인 프리셋 호출 시 크래시 없이 즉시 `await cb.call()`을 실행한다.
- **셰이더 로드 실패**: `diamond_transition.gdshader`가 누락되거나 로드 실패 시, `ColorRect`의 `modulate.a` (`0.0 -> 1.0 -> 0.0`) 단순 페이드로 자동 폴백한다.
- **중복 트리거 방지**: 계단 타일이나 타운 출구에서 키를 연타하거나, 전투 종료 직후 인카운터가 겹치더라도 `_is_transitioning` 가드로 이중 실행을 원천 차단한다.
- **창 크기 변경 대응**: `FRAGCOORD.xy` 기반이므로 해상도나 창 크기가 변해도 다이아몬드 타일이 찌그러지지 않고 정사각 비율을 유지한다.

## 8. 인수 기준 및 완료 보고

### 인수 기준 (Acceptance Criteria)
- [ ] `res://vfx/shaders/diamond_transition.gdshader`가 Godot 4.7.2에서 셰이더 컴파일 에러 및 콘솔 경고 없이 동작한다.
- [ ] 초기 5개 지점(타운→던전, 던전→타운, 던전→전투, 전투→던전, 던전 층 이동) 모두에서 다이아몬드 전환이 정상 재생되며, 화면이 완전히 가려진 시점(Midpoint)에만 씬/모드/바이옴이 교체되어 깜빡임(pop-in)이 보이지 않는다.
- [ ] 던전→전투 전환 시 1단계 `ENCOUNTER` 배너가 3D 던전 위에 정상 표시된 뒤 다이아몬드 전환을 거쳐 2단계 `COMMAND` 전용 전투 화면으로 진입한다.
- [ ] 전환 도중 `WASD`, 화살표, `Enter`, `Space`, `E`, `M`, 마우스 클릭이 모두 차단되며, 전환 종료 후 즉시 정상 복구된다.
- [ ] 임의의 프리셋 `.tres`에서 `enabled = false`로 변경하거나 레지스트리에서 제거했을 때, 에러 없이 해당 지점만 즉시 전환(연출 생략)으로 폴백된다.
- [ ] `main.tscn` 내 `WorldEnvironment` 중복이 없으며, `use_pixel_filter = false` 고해상도 기조와 `Space` 취소 입력 규약이 유지된다.
- [ ] 기존 `user://save.json` 로드 및 저장 기능이 영향 없이 정상 동작한다.

### Antigravity 완료 보고 (필수)
구현 및 검증을 완료한 뒤 반드시 아래 두 문서를 업데이트한다:
1. `res://docs/SPEC_07_7_LOG.md` 생성: 실제 생성·수정한 파일 목록, 인스펙터 설정값, 5개 전환 지점 테스트 결과 및 발견된 특이사항 기록.
2. `res://docs/PROJECT_CONTEXT.md` 업데이트: `ScreenTransitionManager`, `TransitionPreset`, `diamond_transition.gdshader` 및 `resources/transitions/` 경로를 최신 파일 맵과 완료 마일스톤에 반영.
