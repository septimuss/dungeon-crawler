# [SPEC-05] 고해상도 2D 텍스처 전환 및 세계수의 미궁식 야외(숲) 바이옴 표현

## 1. 작업 개요 및 전제
- **목표**: 픽셀 아트 필터에서 **고해상도 2D 텍스처 기반 비주얼**로 전환하고, 기존 20×20 그리드 논리를 유지한 채 **세계수의 미궁 스타일의 야외(숲) 계층**을 구현한다. 또한 추후 사막·폐허 등 새 바이옴과 외부 3D 프롭(`.glb`)을 코드 수정 없이 확장할 수 있는 바이옴 테마 구조를 정립한다.
- **기존 코드 유지**: `SPEC-04` / `SPEC-04.5`의 마을 허브, 여관, 세이브, 전투, UI 키보드 조작(`Enter`/`Space`/방향키) 및 B1F·B2F 실내 던전 텍스처 경로(`res://assets/textures/*.png`)와의 하위 호환을 100% 유지한다.
- **범위 제한**: 이번 스펙은 **야외 환경 렌더링·조명·바이옴 구조 정립**에 집중한다. 신규 전투 규칙, 장비, 상점은 제외한다.

## 2. 추가 및 수정 파일 구조

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/biome_config.gd` | 신규 | 바이옴별 시각 설정(`is_outdoor`, 텍스처 폴더, 하늘/안개/조명 색, 폴백 색상) 정의 및 조회 |
| `res://scripts/map_data.gd` | 수정 | `FLOORS` 각 층에 `"biome"` 키 추가 (`1, 2: "dungeon"`, 신규 `3: "forest"` 20×20 야외 숲 맵 추가) |
| `res://scripts/dungeon_builder.gd` | 수정 | `use_pixel_filter` 기본값 `false` 전환, 바이옴별 텍스처·노멀맵 자동 로드, 야외 시 천장 생략 + 나무줄기/수관 알파 카드 + 빛줄기 + 외부 3D 프롭(`.glb`/`.tscn`) 슬롯 지원 |
| `res://scripts/combat/combat_ui.gd` | 수정 | `use_pixel_filter` 기본값 `false` 전환 (고해상도 2D 몬스터/스프라이트 대응, 인스펙터 토글 유지) |
| `res://scripts/environment_controller.gd` | 신규 | 층의 바이옴에 따라 `WorldEnvironment`(하늘·안개), `DirectionalLight3D`(태양광), 플레이어 `TorchLight` 자동 전환 |
| `res://scripts/town/town_ui.gd` | 수정 | 테스트 편의를 위해 마을 화면에 `[숲의 미궁 출발 (야외)]` 버튼 추가 (기존 `[던전으로 출발]` 유지, 키보드 커서 순환 포함) |
| `res://assets/textures/forest/` | 폴더 생성 | 숲 바이옴 고해상도 2D 텍스처(`floor.png`, `wall.png`, `foliage.png`, `trunk.png`, `door.png`, 선택 `*_normal.png`) 배치 폴더 |
| `res://scenes/main.tscn` | 수정 | `EnvironmentController`, `DirectionalLight3D` 노드 배치 및 참조 연결 |
| `res://docs/SPEC_05_LOG.md` | 신규 | 작업 완료 후 구현 요약, 바이옴/텍스처/노멀맵/3D 프롭(`.glb`) 추가 가이드 자동 기록 |

## 3. 고해상도 2D 텍스처 & 노멀맵 자동 매핑 (`biome_config.gd`, `dungeon_builder.gd`)

### 3.1 텍스처 필터 기본값 전환
- `DungeonBuilder.use_pixel_filter`와 `CombatUI.use_pixel_filter`의 기본값을 `false`로 변경한다 (`BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC` 또는 `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`).
- 인스펙터에서 언제든 `true`로 되돌릴 수 있게 옵션은 유지한다.

### 3.2 바이옴별 텍스처 경로 및 폴백 규칙
- **`dungeon` (기존 B1F, B2F)**: 기존 경로(`res://assets/textures/wall.png`, `floor.png`, `ceiling.png`, `door.png`)를 그대로 사용한다.
- **`forest` (신규 Floor 3 야외 숲)**: `res://assets/textures/forest/` 폴더를 우선 조회한다.

| 파일 경로 | 적용 대상 | 파일 없을 때 폴백 |
| :--- | :--- | :--- |
| `res://assets/textures/forest/floor.png` | 숲 바닥 (`FloorMesh`) | `Color(0.24, 0.30, 0.18)` |
| `res://assets/textures/forest/wall.png` | 숲 외벽/덤불 베이스 (`WallMesh`) | `Color(0.14, 0.24, 0.14)` |
| `res://assets/textures/forest/trunk.png` | 나무줄기 기둥 (`TrunkMesh`) | `Color(0.28, 0.20, 0.14)` |
| `res://assets/textures/forest/foliage.png` | 상단 수관·덩굴 알파 카드 (`FoliageMesh`, 투명 PNG) | `Color(0.18, 0.34, 0.16)` 반투명/컷아웃 폴백 |
| `res://assets/textures/forest/door.png` | 숲 나무문/아치 (`DoorMesh`) | `Color(0.34, 0.24, 0.15)` |

- **선택적 노멀맵 자동 연결**: 각 텍스처와 같은 폴더에 `<파일명>_normal.png` (예: `floor_normal.png`, `wall_normal.png`)가 존재하면 `StandardMaterial3D.normal_enabled = true`, `normal_texture`에 자동 할당한다. 없으면 무시한다.

## 4. 세계수의 미궁식 야외(숲) 3D 표현 (`dungeon_builder.gd`)

`biome.is_outdoor == true`인 층을 빌드할 때 아래 규칙을 적용한다.

1. **천장 제거**: `CeilingMesh`를 생성하지 않아 위쪽으로 열린 하늘이 보이게 한다.
2. **그리드 가독성 유지 + 직각 벽 완화**:
   - 통로(`0`)와 문(`2`)의 바닥(`FloorMesh`) 및 차단 경계의 기본 `WallMesh`(덤불·석축 벽)는 유지하되, 벽 높이를 살짝 낮추거나(`wall_height * 0.85` 선택 가능) 상단 엣지를 자연물 레이어로 덮어 직각 상자 느낌을 완화한다.
3. **절차적 숲 프롭 레이어 (`MultiMeshInstance3D` 활용)**:
   - **나무줄기 기둥 (`TrunkMultiMesh`)**: 통로에 인접한 벽(`1`) 타일의 모서리 또는 중앙에 팔각 원기둥(`CylinderMesh`, 높이 `wall_height * 1.9`, 두께·기울기 미세 변주)을 좌표 해시 기반 의사 랜덤으로 배치한다.
   - **수관/덩굴 알파 컷아웃 카드 (`FoliageMultiMesh`)**: 나무줄기 상단(`y = wall_height * 1.05 ~ 1.65`)에 `foliage.png`를 입힌 교차 `QuadMesh`(양면, `TRANSPARENCY_ALPHA_SCISSOR`, `alpha_scissor_threshold = 0.5`)를 배치해 머리 위로 나뭇잎 캐노피가 드리워진 숲 실루엣을 만든다.
   - **햇살 빛줄기 (`GodRayMesh`, `@export var enable_god_rays: bool = true`)**: 일부 통로 상단에 대각선으로 비스듬히 내려오는 반투명 빛줄기 쿼드(`BLEND_MODE_ADD`, 은은한 황금빛 `Color(1.0, 0.94, 0.72, 0.12)`, 깊이 쓰기 OFF)를 소수 배치한다.
4. **외부 3D 모듈(`.glb` / `.tscn`) 교체 슬롯**:
   - `DungeonBuilder`에 `@export var outdoor_prop_scenes: Array[PackedScene] = []`를 노출한다.
   - 이 배열이 비어 있으면 위 절차적 나무줄기·수관을 생성하고, 사용자가 추후 Blender(`bpy`)·KayKit·Quaternius·Meshy 등에서 가져온 `.glb`/`.tscn` 프롭을 등록하면 좌표 해시 기반으로 **90° 단위 회전 + 미세 스케일(0.92~1.08)**을 적용해 벽(`1`) 타일에 자동 인스턴싱한다.

## 5. 실내 ↔ 야외 환경광·하늘·안개 자동 전환 (`environment_controller.gd`)
층이 바뀔 때마다(`build_floor` 또는 `GameState.floor_changed`) 해당 층의 바이옴 설정으로 씬 조명과 환경을 즉시 전환한다.

- **실내 (`dungeon`)**:
  - 어두운 단색 배경(`BG_COLOR`), 낮은 Ambient Light, 근거리 어두운 안개
  - `DirectionalLight3D` 비활성화 (`visible = false`), `PlayerController/TorchLight` (`OmniLight3D`) 활성화
- **야외 (`forest`)**:
  - `ProceduralSkyMaterial` 적용 (`BG_SKY`: 상단 청명한 하늘색, 지평선 은은한 연청/황혼빛)
  - `DirectionalLight3D` 활성화 (`visible = true`, 따뜻한 햇빛 색, 비스듬한 각도, `shadow_enabled = true`)
  - `PlayerController/TorchLight` 비활성화 (또는 약한 보조광으로 감쇠)
  - **거리 안개 (`fog_enabled = true`)**: 연한 청록/안개빛(`Color(0.55, 0.68, 0.66)`)으로 20×20 맵 외곽 경계가 자연스럽게 멀어지며 사라지도록 설정한다.

## 6. 신규 야외 숲 층(Floor 3) 및 진입 테스트 경로
- `MapData.FLOORS[3]`에 `"name": "에메랄드 숲 외곽 (F1)"`, `"short_name": "F1"`, `"biome": "forest"`인 20×20 맵을 추가한다.
  - 시작 위치 `(1, 1)`에 마을 귀환 이벤트(`type: "town_exit"`, `trigger: "on_interact"`)를 배치한다.
  - 숲 내부에 테스트용 문(`2`), 반복 석판(`message`), 고정 조우(`encounter`) 타일 1개씩을 배치해 기존 기믹이 야외에서도 동일하게 동작하는지 검증할 수 있게 한다.
- `TownUI`에 `[숲의 미궁 출발 (야외)]` 버튼을 추가해 게임 실행 직후 바로 야외 숲으로 진입할 수 있게 한다.

## 7. 완료 검증 기준 및 작업 로그 저장
1. 마을에서 `[던전으로 출발]` 선택 시 기존 어두운 실내 던전(B1F)이 횃불 조명과 천장이 있는 상태로 정상 표시된다.
2. 마을에서 `[숲의 미궁 출발 (야외)]` 선택 시 천장이 열리고 하늘(`ProceduralSkyMaterial`), 태양광(`DirectionalLight3D`), 거리 안개, 나무줄기·수관 알파 카드·빛줄기가 있는 야외 숲(Floor 3)이 에러 없이 렌더링된다.
3. `res://assets/textures/forest/` 폴더가 비어 있어도 폴백 색상으로 정상 표시되며, 고해상도 `floor.png`, `wall.png`, `foliage.png`, `trunk.png` (및 선택적 `*_normal.png`)를 넣으면 즉시 부드러운 필터(`LINEAR_WITH_MIPMAPS`)로 자동 반영된다.
4. `DungeonBuilder` 인스펙터의 `outdoor_prop_scenes`에 외부 `.glb`/`.tscn`을 넣었을 때 절차적 나무 대신 해당 프롭이 배치되는지 검증한다.
5. 야외 숲에서도 `W/A/S/D` 이동, 오토맵(`M`), 문 통과, 고정/랜덤 전투, `town_exit` 마을 귀환, 세이브/불러오기가 모두 정상 동작한다.
6. **작업 완료 후**: 추가·수정 파일 목록, 새 바이옴(예: 사막) 추가 방법, 고해상도 텍스처·노멀맵 및 외부 `.glb` 프롭 교체 가이드를 `res://docs/SPEC_05_LOG.md`에 저장한다.