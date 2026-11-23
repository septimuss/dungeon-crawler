# [SPEC-02] 던전 핵심 기믹, 범용 이벤트 시스템 및 UI 기반 구축

## 1. 작업 개요 및 전제
- **목표**: SPEC-01(`docs/SPEC_01_LOG.md` 기준)에서 구축한 20×20 3D 던전 프로토타입 위에 **문(Door), 다층 계단(B1F↔B2F), 오토맵, 메시지 로그창, 범용 이벤트 시스템, `GameState` 상태 관리 뼈대**를 추가한다.
- **기존 코드 유지**: `DungeonBuilder`의 `tile_size`, `wall_height`, `use_pixel_filter`, 텍스처 폴백 규칙 및 `PlayerController`의 트윈 보간/스냅 이동 로직을 유지하며 확장한다.
- **범위 제한 (중요)**: 전투 시스템, 캐릭터 스탯, 마을 시설, 임의의 스토리나 NPC 대사는 **창작하거나 구현하지 않는다**. 추후 기획을 데이터만 추가해 붙일 수 있도록 **시스템 구조와 테스트용 더미 이벤트**만 구현한다.

---

## 2. 추가 및 수정 파일 구조

| 경로 | 구분 | 역할 |
| :--- | :---: | :--- |
| `res://project.godot` | 수정 | 신규 입력 액션 `interact`(`E`, `Space`), `toggle_map`(`M`) 등록 (`physical_keycode` 기준) |
| `res://scripts/game_state.gd` | 신규 | 전역/씬 상태 관리 (`Mode` enum, `current_floor`, `explored_tiles`, `triggered_events`) |
| `res://scripts/event_manager.gd` | 신규 | 범용 이벤트 디스패처 (`message`, `stairs` 핸들러 구현 + 확장용 Stub 분기) |
| `res://scripts/map_data.gd` | 수정 | 다층 맵(`FLOORS`: B1F, B2F) 구조, 타일 코드 `2`(문) 추가, 층별 `events` 딕셔너리 분리 |
| `res://scripts/dungeon_builder.gd` | 수정 | `build_floor(floor_id)` 지원, 문(`2`) 3D 메시 + `door.png` 로딩, 계단/이벤트 바닥 표식 |
| `res://scripts/player_controller.gd` | 수정 | `GameState` 연동, `interact` 입력 처리, 문 통과 처리, 이동/조사 시 이벤트 트리거 호출 |
| `res://scripts/automap_ui.gd` | 신규 | `Control._draw()` 기반 20×20 오토맵 렌더링 및 `M` 키 토글 |
| `res://scripts/message_log_ui.gd` | 신규 | 화면 하단 스크롤형 메시지 로그창 (`RichTextLabel`, 최대 50줄 유지) |
| `res://scenes/main.tscn` | 수정 | `GameState`, `EventManager`, `AutoMapUI`, `MessageLogUI` 노드 배치 및 연결 |
| `res://docs/SPEC_02_LOG.md` | 신규 | 작업 완료 후 구현 요약 및 이벤트 추가 가이드 자동 기록 |

---

## 3. 상태 관리 뼈대 (`game_state.gd`)
향후 전투·대화·마을 화면 전환 시 입력 충돌을 막기 위한 최소 상태 머신을 구현한다.

- **모드 정의**: `enum Mode { EXPLORE, EVENT, COMBAT, TOWN }` (초기값 `Mode.EXPLORE`)
- **상태 필드**:
  - `current_mode: Mode = Mode.EXPLORE`
  - `current_floor: int = 1`
  - `explored_tiles: Dictionary` — `{ floor_id: { Vector2i: true } }` 형태로 층별 방문 타일 보존
  - `triggered_events: Dictionary` — `{ event_id: true }` 형태로 1회성(`once == true`) 완료 이벤트 기록
- **시그널**: `mode_changed(new_mode: Mode)`, `floor_changed(new_floor: int)`, `map_updated()`
- `PlayerController`는 `current_mode == GameState.Mode.EXPLORE`일 때만 이동/회전 입력을 처리한다.

---

## 4. 다층 맵 데이터 및 문(Door) 구조 (`map_data.gd`, `dungeon_builder.gd`)

### 4.1 타일 코드 및 다층 구조
- 기존 단일 `GRID`를 `FLOORS: Dictionary` 구조로 확장해 **1층(B1F)**과 **2층(B2F)** 두 개의 20×20 맵을 정의한다.
- 타일 값 규칙:
  - `0`: **통로** (이동 가능)
  - `1`: **벽** (이동 불가)
  - `2`: **문(Door)** (이동 가능, 통과 시 메시지 로그 출력)
- 각 층 데이터는 아래 키를 가진다:
  - `name: String` (예: `"지하 1층 (B1F)"`, `"지하 2층 (B2F)"`)
  - `grid: Array` (20×20 배열, 외곽 테두리는 모두 `1`)
  - `start_pos: Vector2i`, `start_facing: int`
  - `events: Dictionary` (`Vector2i -> Dictionary`, 지형 배열과 완전히 분리)

### 4.2 3D 메시 확장 (`dungeon_builder.gd`)
- `build_floor(floor_id: int)` 호출 시 기존 생성된 메시를 정리하고 해당 층의 `FloorMesh`, `CeilingMesh`, `WallMesh`, `DoorMesh`를 다시 빌드한다.
- **문(`2`) 렌더링**:
  - 통로와 동일하게 바닥·천장 쿼드를 생성하되, 인접 벽(`1`)의 방향에 맞춰 문이 가로지르는 축을 판별하고 타일 중앙에 양면 얇은 문짝(또는 아치형 문틀) 쿼드를 `DoorMesh`로 생성한다.
  - 텍스처 경로: `res://assets/textures/door.png` (없을 경우 폴백 색상 `Color(0.32, 0.22, 0.14)` 사용).
- **계단 표식**: `events` 중 `type == "stairs"`인 좌표의 바닥 위에 간단한 계단 단차 또는 표식 메시(색상 구분)를 배치해 1인칭 시점에서 계단 위치를 육안으로 알아볼 수 있게 한다.

---

## 5. 범용 이벤트 시스템 (`event_manager.gd`)

### 5.1 공통 이벤트 데이터 스키마
모든 던전 내 특수 타일은 아래 5개 키를 가진 `Dictionary`로 정의한다.

```gdscript
{
	"id": "b1f_plaque_01",      # 고유 ID (1회성 완료 체크용)
	"type": "message",          # "message" | "stairs" | "npc" | "trap" | "encounter" ...
	"trigger": "on_interact",   # "on_enter" (밟을 때 자동) | "on_interact" (E/Space 조사 시)
	"once": false,              # true면 최초 1회만 실행 후 triggered_events에 기록
	"data": { "text": "테스트 석판 메시지입니다." }
}
```

### 5.2 이벤트 디스패처 규칙
- `try_trigger(floor_id: int, pos: Vector2i, trigger_type: String) -> bool` 메서드를 제공한다.
- `once == true`이고 `GameState.triggered_events.has(event.id)`이면 실행을 건너뛴다.
- `match event.type:` 분기 처리:
  - `"message"`: `data.get("text", "")`를 `MessageLogUI`에 출력한다.
  - `"stairs"`: `data.target_floor`, `data.target_pos`, `data.target_facing`으로 층 전환 및 플레이어 순간 이동을 수행하고 이동 로그를 출력한다.
  - `"npc"`, `"trap"`, `"encounter"` 및 기타 미구현 타입: 에러 없이 `"[미구현 이벤트] id=%s, type=%s"` 형식의 플레이스홀더 로그만 출력한다.

### 5.3 필수 테스트용 더미 이벤트 배치
시작 지점에서 5~10칸 이내로 바로 도달해 검증할 수 있도록 아래 4개만 배치한다:
1. **B1F 반복 석판** (`type: "message"`, `trigger: "on_interact"`, `once: false`) — 조사할 때마다 안내 문구 출력
2. **B1F 1회성 진입 알림** (`type: "message"`, `trigger: "on_enter"`, `once: true`) — 처음 밟을 때만 1회 출력, 다시 밟으면 무반응
3. **B1F ↔ B2F 양방향 계단** (`type: "stairs"`, `trigger: "on_interact"`, `once: false`) — B1F 계단에서 B2F로 내려가고, B2F 계단에서 B1F로 복귀
4. **B2F 확장성 테스트 더미** (`type: "npc"`, `trigger: "on_interact"`, `once: false`) — 미구현 타입 폴백 로그 출력 확인용

---

## 6. 조작 확장 및 UI (`player_controller.gd`, `automap_ui.gd`, `message_log_ui.gd`)

### 6.1 조작 규칙
- `W`/`S`/`A`/`D` (및 화살표 키): 기존 그리드 이동·회전 유지.
  - 이동 완료 직후 도착 타일에 `on_enter` 이벤트가 있으면 자동 실행한다.
  - 도착 타일이 문(`2`)이면 `"문을 열고 지나갑니다."` 로그를 출력한다.
- `E` / `Space` (`interact`):
  - 현재 밟고 있는 타일에 `on_interact` 이벤트가 있으면 실행한다.
  - 현재 타일에 없고 **바로 앞 1칸 타일**에 `on_interact` 이벤트가 있으면 실행한다.
  - 둘 다 없고 바로 앞이 문(`2`)이면 전진과 동일하게 문을 열고 통과한다.
- `M` (`toggle_map`): 우상단 오토맵 패널 표시/숨김을 전환한다.

### 6.2 UI 배치 (`main.tscn`의 `CanvasLayer`)
- **좌상단 (`DebugHUD`)**: 기존 표시를 `B1F | POS: (1, 1) | DIR: E` 형식으로 층수 포함 갱신.
- **우상단 (`AutoMapUI`)**:
  - 반투명 어두운 배경 위에 현재 층 20×20 격자를 `Control._draw()`로 그린다.
  - 방문한 타일(`explored_tiles`)과 그 상하좌우 1칸 인접 타일만 밝히고, 미탐험 영역은 그리지 않는다.
  - 벽(어두운 회색), 통로(중간 회색), 문(갈색), 계단(하늘색/노란색), 이벤트 타일(녹색 점), 현재 플레이어 위치 및 방향 화살표(밝은 강조색)를 구분해 표시한다.
- **하단 (`MessageLogUI`)**:
  - 화면 하단 중앙에 반투명 패널(높이 110~140px)과 `RichTextLabel`을 배치한다.
  - `add_message(text: String, color: Color = Color.WHITE)` 함수를 제공하며 최대 50줄을 유지하고 새 메시지가 들어오면 맨 아래로 자동 스크롤한다.

---

## 7. 완료 검증 기준 및 작업 로그 저장
1. Godot 4에서 `F5` 실행 시 에러 없이 B1F에 진입하며 좌상단 HUD, 우상단 오토맵, 하단 메시지 로그창이 겹치지 않고 표시된다.
2. 문(`2`) 타일이 3D로 구분되어 보이며 통과 시 로그가 출력된다.
3. 1회성 `on_enter` 이벤트는 최초 1회만 출력되고, 반복 `on_interact` 석판은 `E`/`Space`로 누를 때마다 출력된다.
4. 계단에서 `E`/`Space`를 누르면 B1F ↔ B2F 전환이 정상 동작하고, 각 층의 오토맵 탐험 기록이 따로 유지된다.
5. `M` 키로 오토맵 토글이 동작한다.
6. **작업 완료 후**: 수정·추가된 파일 목록, 신규 조작법, 새 이벤트/층 추가 방법을 정리해 `res://docs/SPEC_02_LOG.md`에 저장한다.
