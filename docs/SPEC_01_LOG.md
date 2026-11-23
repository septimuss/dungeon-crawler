# SPEC-01 구현 로그 (Godot 4 그리드 기반 1인칭 던전 크롤러 프로토타입)

- **작성일**: 2026-11-23
- **기준 스펙**: `SPEC_01_Godot_Dungeon.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, `StandardMaterial3D`)

---

## 1. 구현 파일 목록

| 경로 | 구분 | 설명 |
| :--- | :--- | :--- |
| `res://project.godot` | 설정 수정 | 메인 씬(`res://scenes/main.tscn`) 지정 및 WASD/화살표 입력 액션 등록 |
| `res://scenes/main.tscn` | 씬 생성 | `WorldEnvironment`, `DungeonBuilder`, `PlayerController`, `DebugHUD` 구성 |
| `res://scripts/map_data.gd` | 스크립트 생성 | 20×20 던전 맵 데이터 및 그리드/방향/좌표 변환 유틸리티 |
| `res://scripts/dungeon_builder.gd` | 스크립트 생성 | `SurfaceTool` + `ArrayMesh` 기반 3D 폴리곤 던전 절차적 생성 및 텍스처 매핑 |
| `res://scripts/player_controller.gd` | 스크립트 생성 | 1인칭 카메라, 횃불 조명, 그리드 논리 기반 이동/회전 및 HUD 갱신 |
| `res://assets/textures/` | 폴더 생성 | 사용자가 교체할 벽/바닥/천장 텍스처 이미지 배치 폴더 |

---

## 2. 각 스크립트 역할

### `res://scripts/map_data.gd` (`class_name MapData`)
- **20×20 맵 배열(`GRID`) 정의**: `0`(통로), `1`(벽)으로 구성되며 외곽 테두리(0행, 19행, 0열, 19열)는 모두 벽으로 차단되어 있습니다. 내부에는 직선 복도, 교차로, 막다른 길, 작은 방이 배치되어 있으며 모든 통로 타일(199개)이 시작 지점 `START_GRID_POS = Vector2i(1, 1)`에서 도달 가능합니다.
- **초기 상태 상수**: `START_GRID_POS = Vector2i(1, 1)`, `START_FACING = 1` (동쪽 `+X`).
- **방향 매핑**: `0: N(-Z)`, `1: E(+X)`, `2: S(+Z)`, `3: W(-X)` 방향 벡터(`DIR_VECTORS`) 및 표기 문자열(`DIR_NAMES`) 제공.
- **유틸리티 함수**: `is_in_bounds`, `get_tile`, `is_wall`, `is_walkable`, `grid_to_world`, `get_direction_vector`, `get_direction_name`.

### `res://scripts/dungeon_builder.gd` (`class_name DungeonBuilder`)
- **절차적 메시 생성(`build_dungeon`)**: `SurfaceTool`과 `ArrayMesh`를 사용해 통로(`0`) 타일 기준으로 보이는 면만 생성(Face Culling)하여 `FloorMesh`, `CeilingMesh`, `WallMesh` 3개의 `MeshInstance3D`를 구성합니다.
  - 바닥(`y = 0.0`, 노멀 `+Y`), 천장(`y = wall_height`, 노멀 `-Y`), 인접 타일이 벽(`1`)이거나 경계 밖인 방향의 벽면(안쪽 노멀) 쿼드 생성.
  - 모든 쿼드에 1×1 타일 단위로 UV `(0, 0) ~ (1, 1)` 매핑.
  - 물리 충돌체(`StaticBody3D`) 없이 순수 메시만 생성.
- **인스펙터 노출 설정(`@export`)**:
  - `tile_size: float = 2.0`
  - `wall_height: float = 2.2`
  - `use_pixel_filter: bool = true` (`TEXTURE_FILTER_NEAREST` / `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS` 전환)
- **머티리얼 자동 매핑**: `res://assets/textures/`의 이미지를 탐지해 `StandardMaterial3D.albedo_texture`에 할당하며, 이미지가 없을 경우 에러 없이 폴백 `albedo_color`를 적용합니다.

### `res://scripts/player_controller.gd` (`class_name PlayerController`)
- **그리드 상태 관리**: `grid_pos: Vector2i`, `facing: int`, `is_moving: bool` 상태로 논리 좌표와 월드 변환을 동기화합니다.
- **카메라 및 조명 초기화**: `Camera3D`를 눈높이 `y = wall_height * 0.52`, `fov = 75.0`, `near = 0.05`로 설정하고, `TorchLight`(`OmniLight3D`, `omni_range = 7.0`)를 함께 배치합니다.
- **트윈 보간 및 스냅**: `move_duration = 0.16`초 동안 위치 이동 또는 상대 각도(`±PI/2`) 회전을 `create_tween()`으로 부드럽게 보간하며, 완료 시 정확한 그리드 월드 좌표와 기준 각도로 스냅하여 `0° ↔ 270°` 역회전과 오차 누적을 방지합니다.
- **벽 충돌 피드백**: 이동 대상 타일이 벽(`1`)이면 이동을 막고 짧은 카메라 흔들림(`_play_wall_bump`)을 재생합니다.
- **디버그 HUD 연동**: 좌상단 `DebugHUD/StatusLabel`에 `POS: (x, y) | DIR: N/E/S/W` 형식으로 실시간 상태를 표시하고 `state_changed` 시그널을 방출합니다.

---

## 3. 조작법

입력 액션은 `physical_keycode` 기준으로 등록되어 있어 한글/영문 입력 상태와 관계없이 동작합니다.

| 입력 액션 | 기본 키 | 보조 키 | 동작 |
| :--- | :---: | :---: | :--- |
| `move_forward` | `W` | `↑` | 현재 바라보는 방향으로 1칸 전진 (벽이면 이동 불가 및 카메라 흔들림) |
| `move_backward` | `S` | `↓` | 시선 방향을 유지한 채 뒤로 1칸 후진 (벽이면 이동 불가 및 카메라 흔들림) |
| `turn_left` | `A` | `←` | 제자리에서 왼쪽으로 90° 회전 (`(facing + 3) % 4`) |
| `turn_right` | `D` | `→` | 제자리에서 오른쪽으로 90° 회전 (`(facing + 1) % 4`) |

---

## 4. 텍스처 경로 및 폴백 규칙

`res://assets/textures/` 폴더에 아래 파일명으로 이미지를 배치한 뒤 실행(또는 재실행)하면 코드 수정 없이 자동 적용됩니다.

| 파일 경로 | 적용 대상 | 파일 없을 때 폴백 동작 |
| :--- | :--- | :--- |
| `res://assets/textures/wall.png` | 던전 벽면 (`WallMesh`) | `Color(0.35, 0.37, 0.42)` 단색 렌더링 |
| `res://assets/textures/floor.png` | 던전 바닥 (`FloorMesh`) | `Color(0.22, 0.20, 0.18)` 단색 렌더링 |
| `res://assets/textures/ceiling.png` | 던전 천장 (`CeilingMesh`) | `floor.png` 재사용 → `floor.png`도 없으면 `Color(0.14, 0.14, 0.17)` 단색 렌더링 |

- 기본 텍스처 필터는 `TEXTURE_FILTER_NEAREST`(`use_pixel_filter = true`)이며, `DungeonBuilder` 인스펙터에서 변경할 수 있습니다.
