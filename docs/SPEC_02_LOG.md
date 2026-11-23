# SPEC-02 구현 로그 (던전 핵심 기믹, 범용 이벤트 시스템 및 UI 기반)

- **작성일**: 2026-11-23
- **기준 스펙**: `docs/SPEC_02_Dungeon_Gimmicks.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, `StandardMaterial3D`)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://project.godot` | 수정 | 신규 입력 액션 `interact` (`E`, `Space`), `toggle_map` (`M`) 등록 (`physical_keycode` 기준) |
| `res://scripts/game_state.gd` | 신규 | `Mode` enum(`EXPLORE`, `EVENT`, `COMBAT`, `TOWN`), `current_floor`, 층별 `explored_tiles`, 1회성 `triggered_events` 및 시그널 관리 |
| `res://scripts/event_manager.gd` | 신규 | 범용 이벤트 디스패처(`try_trigger`), `message`/`stairs` 핸들러 및 미구현 타입(`npc`, `trap`, `encounter` 등) 플레이스홀더 분기 |
| `res://scripts/map_data.gd` | 수정 | 다층 구조 `FLOORS`(B1F, B2F), 타일 코드 `2`(문) 추가, 층별 `events` 딕셔너리 분리 및 조회 헬퍼 확장 |
| `res://scripts/dungeon_builder.gd` | 수정 | `build_floor(floor_id)` 지원, 문(`2`) 양면 3D 메시(`DoorMesh`) + `door.png` 자동 매핑, 계단 단차(`StairsDownMesh`/`StairsUpMesh`) 및 상호작용 바닥 표식(`EventMarkerMesh`) 생성 |
| `res://scripts/player_controller.gd` | 수정 | `GameState`/`EventManager`/`MessageLogUI` 연동, `interact` 우선순위 처리, 문 통과 로그, 이동 완료 시 `on_enter` 트리거, `teleport_to`, 층수 포함 HUD(`B1F \| POS: ...`) 갱신 |
| `res://scripts/automap_ui.gd` | 신규 | `Control._draw()` 기반 20×20 오토맵 렌더링(방문 타일 + 상하좌우 1칸 공개) 및 `M` 키 토글 |
| `res://scripts/message_log_ui.gd` | 신규 | 화면 하단 반투명 스크롤형 로그창(`RichTextLabel`, 최대 50줄 유지, 자동 스크롤) |
| `res://scenes/main.tscn` | 수정 | `GameState`, `EventManager`, `AutoMapUI`, `MessageLogUI` 노드 배치 및 `@export` 참조 연결 |
| `res://docs/SPEC_02_LOG.md` | 신규 | 구현 요약, 조작법, 텍스처 경로 및 새 이벤트·층 추가 가이드 기록 |

---

## 2. 조작법

모든 입력은 `physical_keycode` 기준으로 등록되어 한글/영문 입력 상태와 무관하게 동작합니다. (`GameState.current_mode == GameState.Mode.EXPLORE`일 때 이동·회전·상호작용 처리)

| 입력 액션 | 기본 키 | 보조 키 | 동작 |
| :--- | :---: | :---: | :--- |
| `move_forward` | `W` | `↑` | 전방 1칸 이동 (문 통과 시 로그 출력, 도착 타일 `on_enter` 이벤트 자동 실행) |
| `move_backward` | `S` | `↓` | 시선 유지 후방 1칸 이동 (문/진입 이벤트 동일 적용) |
| `turn_left` | `A` | `←` | 제자리 좌측 90° 회전 |
| `turn_right` | `D` | `→` | 제자리 우측 90° 회전 |
| `interact` | `E` | `Space` | ① 현재 타일 `on_interact` 이벤트 → ② 바로 앞 1칸 `on_interact` 이벤트 → ③ 바로 앞이 문(`2`)이면 전진 통과 |
| `toggle_map` | `M` | - | 우상단 오토맵(`AutoMapUI`) 표시/숨김 전환 |

---

## 3. 텍스처 경로 및 폴백 규칙 (`res://assets/textures/`)

| 파일 경로 | 적용 대상 | 파일 없을 때 폴백 동작 |
| :--- | :--- | :--- |
| `res://assets/textures/wall.png` | 던전 벽면 (`WallMesh`) | `Color(0.35, 0.37, 0.42)` |
| `res://assets/textures/floor.png` | 던전 바닥 (`FloorMesh`) | `Color(0.22, 0.20, 0.18)` |
| `res://assets/textures/ceiling.png` | 던전 천장 (`CeilingMesh`) | `floor.png` 재사용 → 없으면 `Color(0.14, 0.14, 0.17)` |
| `res://assets/textures/door.png` | 던전 문 (`DoorMesh`) | `Color(0.32, 0.22, 0.14)` |

---

## 4. 배치된 테스트용 더미 이벤트 (검증 경로)

시작 위치 `B1F (1, 1) DIR: E` 기준 5~10칸 이내에서 모든 기믹을 확인할 수 있습니다.

| 층 | 좌표 | ID | 타입 | 트리거 | 1회성 | 설명 |
| :---: | :---: | :--- | :---: | :---: | :---: | :--- |
| B1F | `(2, 1)` | `b1f_enter_notice_01` | `message` | `on_enter` | `true` | 최초 밟을 때만 1회 진입 알림 출력 |
| B1F | `(3, 1)` | `b1f_plaque_01` | `message` | `on_interact` | `false` | `E`/`Space`로 조사할 때마다 반복 출력 |
| B1F | `(4, 1)` | *(타일 코드 `2`)* | 문(Door) | 이동 / `interact` | - | 통과 시 `"문을 열고 지나갑니다."` 출력 |
| B1F | `(5, 3)` | `b1f_stairs_down_01` | `stairs` | `on_interact` | `false` | `B2F (5, 3) DIR: S`로 하강 |
| B2F | `(5, 3)` | `b2f_stairs_up_01` | `stairs` | `on_interact` | `false` | `B1F (5, 3) DIR: N`으로 복귀 |
| B2F | `(5, 5)` | `b2f_npc_dummy_01` | `npc` | `on_interact` | `false` | `[미구현 이벤트] id=b2f_npc_dummy_01, type=npc` 출력 |

---

## 5. 새 이벤트 및 새 층 추가 가이드

### 5.1 기존 층에 새 이벤트 추가
`res://scripts/map_data.gd`의 `FLOORS[층ID]["events"]` 딕셔너리에 좌표(`Vector2i`) 키와 공통 스키마를 추가합니다.

```gdscript
Vector2i(7, 5): {
	"id": "b1f_trap_01",        # 고유 ID (once == true 중복 방지 키)
	"type": "trap",             # "message" | "stairs" | "npc" | "trap" | "encounter" ...
	"trigger": "on_enter",      # "on_enter" (밟을 때) | "on_interact" (E/Space 조사 시)
	"once": true,               # true면 1회 실행 후 GameState.triggered_events에 기록
	"data": { "damage": 10 },   # 타입별 커스텀 페이로드
},
```

### 5.2 새 이벤트 타입 핸들러 확장
`res://scripts/event_manager.gd`의 `try_trigger()` 내부 `match event_type:` 분기에 새 핸들러 함수를 연결합니다.

```gdscript
match event_type:
	"message":
		_handle_message(data)
	"stairs":
		_handle_stairs(floor_id, data)
	"trap":
		_handle_trap(data) # 신규 핸들러 연결
```

### 5.3 새 층(예: B3F) 추가
1. `res://scripts/map_data.gd`의 `FLOORS` 딕셔너리에 새 층 키(예: `3`)를 추가합니다.
   - 필수 키: `"name"`, `"short_name"`, `"start_pos"`, `"start_facing"`, `"grid"`(외곽이 모두 `1`인 20×20 배열), `"events"`.
2. 이전 층(예: B2F)의 `events`에 `type: "stairs"` 이벤트를 추가해 `target_floor: 3`, `target_pos`, `target_facing`을 지정하고, 새 층에도 복귀용 `stairs` 이벤트를 배치합니다.
3. 별도 씬이나 스크립트 수정 없이 `DungeonBuilder.build_floor(3)`, `GameState.explored_tiles[3]`, `AutoMapUI`, `StatusLabel`이 자동으로 동작합니다.

---

## 6. 검증 결과 (`Godot v4.7.2-stable` headless)
- `--import` 및 `main.tscn` 로드 시 경고·에러 없음, 전체 7개 전역 클래스 등록 확인.
- B1F(통로·문 199칸), B2F(통로·문 196칸) 외곽 벽 및 100% 도달 가능성(BFS) 검증 완료.
- 바닥/천장/벽/문/하강계단/상승계단/이벤트표식 메시의 CW 와인딩 및 노멀 정합성 확인.
- 1회성 `on_enter`, 반복 `on_interact`, 문 통과 및 `interact` 문 열기, B1F↔B2F 계단 왕복과 층별 오토맵 탐험 기록 분리 보존, `npc` 미구현 플레이스홀더 로그, `M` 키 오토맵 토글(숨김 상태 복귀 포함), `door.png` 자동 로딩, `MessageLogUI` 최대 50줄 제한 테스트 모두 통과.
