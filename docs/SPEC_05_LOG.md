# SPEC-05 구현 로그 (고해상도 2D 텍스처 전환 및 야외 숲 바이옴 구현)

- **작성일**: 2026-12-02
- **기준 스펙**: `docs/SPEC_05_Outdoor_Biome.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/biome_config.gd` | 신규 | `BiomeConfig` 정적 데이터/유틸리티 클래스. `dungeon`(실내) / `forest`(야외) 바이옴별 `is_outdoor`, 텍스처 경로, 폴백 색상, 하늘(`ProceduralSkyMaterial`), 환경광, 거리 안개, 태양광, 횃불, 빛줄기 파라미터 및 `*_normal.png` 경로 유추(`get_normal_map_path`) 정의 |
| `res://scripts/map_data.gd` | 수정 | `FLOORS` 각 층에 `"biome"` 키 추가(`1, 2: "dungeon"`, `3: "forest"`), `FOREST_FLOOR = 3` 및 `get_floor_biome()` 헬퍼 추가, 신규 20×20 야외 숲 맵 `에메랄드 숲 외곽 (F1)`(시작 `(1,1)` `town_exit`, `(3,1)` 반복 석판, `(1,2)` 고정 조우, `(4,1)` 등 문 타일 3곳) 추가 |
| `res://scripts/dungeon_builder.gd` | 수정 | `use_pixel_filter` 기본값 `false` 전환(`TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC`), `floor_built` 시그널 추가, 바이옴별 텍스처·노멀맵(`*_normal.png`) 자동 연결 및 `SurfaceTool.generate_tangents()` 적용. 야외 바이옴 시 `CeilingMesh` 생략, 벽 높이 완화(`outdoor_wall_height_scale = 0.85`), 팔각 `CylinderMesh` 나무줄기(`TrunkMultiMesh`), 양면 `ALPHA_SCISSOR` 수관/덩굴 카드(`FoliageMultiMesh`), 2축 소프트 페이드 대각선 빛줄기(`GodRayMesh`), 외부 3D 프롭 슬롯(`outdoor_prop_scenes`) 구현 |
| `res://scripts/environment_controller.gd` | 신규 | `GameState.floor_changed` 및 `DungeonBuilder.floor_built` 신호를 수신해 `WorldEnvironment`(단색 실내 ↔ `ProceduralSkyMaterial` 야외 하늘 + 거리 안개), `DirectionalLight3D`(태양광), `PlayerController/TorchLight`(횃불)를 바이옴 설정에 맞게 자동 전환 |
| `res://scripts/combat/combat_ui.gd` | 수정 | `use_pixel_filter` 기본값 `false` 전환 및 고해상도 2D 스프라이트 필터(`CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`) 적용 (인스펙터 토글 유지) |
| `res://scripts/town/town_ui.gd` | 수정 | `[숲의 미궁 출발 (야외)]` 버튼 및 `on_depart_forest_pressed()` 추가(기존 `[던전으로 출발]` 및 6버튼 키보드 방향키/WASD 순환 유지) |
| `res://scenes/main.tscn` | 수정 | `DirectionalLight3D`, `EnvironmentController` 노드 추가 및 `GameState`, `DungeonBuilder`, `WorldEnvironment`, `DirectionalLight3D`, `PlayerController/TorchLight` 참조 연결 |
| `res://assets/textures/forest/` | 자산 연동 | 숲 바이옴 고해상도 2D 텍스처(`floor.png`, `wall.png`, `trunk.png`, `foliage.png`, `door.png`) 자동 로드 및 폴백 색상 대응 |
| `res://docs/SPEC_05_LOG.md` | 신규 | 구현 요약, 새 바이옴/텍스처·노멀맵/외부 `.glb` 프롭 추가 가이드 및 검증 결과 기록 |

---

## 2. 새 바이옴 추가 가이드 (예: 사막 `desert`)

코어 빌더(`DungeonBuilder`)나 환경 컨트롤러(`EnvironmentController`) 코드를 수정하지 않고 데이터 추가만으로 새 바이옴을 확장할 수 있습니다.

1. **텍스처 폴더 준비**: `res://assets/textures/desert/` 폴더를 만들고 `floor.png`, `wall.png`, `door.png`, (야외라면 선택적으로 `trunk.png`, `foliage.png`)를 배치합니다. 파일이 없어도 지정한 폴백 색상으로 정상 렌더링됩니다.
2. **`BiomeConfig.BIOMES`에 항목 추가** (`res://scripts/data/biome_config.gd`):
   ```gdscript
   "desert": {
   	"id": "desert",
   	"display_name": "작열하는 사막",
   	"is_outdoor": true,
   	"texture_dir": "res://assets/textures/desert",
   	"wall_height_scale": 0.85,
   	"textures": {
   		"floor": ["res://assets/textures/desert/floor.png"],
   		"wall": ["res://assets/textures/desert/wall.png"],
   		"trunk": ["res://assets/textures/desert/trunk.png"],
   		"foliage": ["res://assets/textures/desert/foliage.png"],
   		"door": ["res://assets/textures/desert/door.png"],
   	},
   	"fallback_colors": {
   		"floor": Color(0.76, 0.65, 0.44, 1.0),
   		"wall": Color(0.62, 0.48, 0.30, 1.0),
   		"trunk": Color(0.45, 0.32, 0.20, 1.0),
   		"foliage": Color(0.32, 0.46, 0.24, 1.0),
   		"door": Color(0.48, 0.34, 0.20, 1.0),
   	},
   	"sky_top_color": Color(0.18, 0.50, 0.88, 1.0),
   	"sky_horizon_color": Color(0.95, 0.82, 0.62, 1.0),
   	"ground_bottom_color": Color(0.42, 0.34, 0.22, 1.0),
   	"ground_horizon_color": Color(0.86, 0.74, 0.56, 1.0),
   	"sky_curve": 0.22,
   	"ambient_light_color": Color(0.84, 0.76, 0.62, 1.0),
   	"ambient_light_energy": 0.65,
   	"ambient_sky_contribution": 0.55,
   	"fog_enabled": true,
   	"fog_color": Color(0.86, 0.76, 0.60, 1.0),
   	"fog_light_energy": 1.0,
   	"fog_density": 0.85,
   	"fog_depth_begin": 8.0,
   	"fog_depth_end": 28.0,
   	"fog_sky_affect": 0.25,
   	"sun_enabled": true,
   	"sun_color": Color(1.0, 0.92, 0.74, 1.0),
   	"sun_energy": 1.55,
   	"sun_rotation_degrees": Vector3(-52.0, -24.0, 0.0),
   	"sun_shadow_enabled": true,
   	"torch_enabled": false,
   	"torch_energy": 0.0,
   	"god_ray_color": Color(1.0, 0.90, 0.64, 0.10),
   },
   ```
3. **`MapData.FLOORS`에 새 층 추가** (`res://scripts/map_data.gd`):
   새 층 ID(예: `4`)의 딕셔너리에 `"biome": "desert"`와 20×20 `grid`, `events`를 작성하면 입장 시 `DungeonBuilder`와 `EnvironmentController`가 자동으로 사막 테마를 적용합니다.

---

## 3. 고해상도 2D 텍스처 & 노멀맵(`*_normal.png`) 적용 가이드

### 3.1 텍스처 배치 규칙
- **실내 던전 (`dungeon`)**: `res://assets/textures/` (`floor.png`, `wall.png`, `ceiling.png`, `door.png`) — 기존 경로 100% 유지.
- **야외 숲 (`forest`)**: `res://assets/textures/forest/`
  - `floor.png` — 바닥 (`FloorMesh`, 폴백 `Color(0.24, 0.30, 0.18)`)
  - `wall.png` — 덤불/석축 벽 (`WallMesh`, 폴백 `Color(0.14, 0.24, 0.14)`)
  - `trunk.png` — 나무줄기 기둥 (`TrunkMultiMesh`, 폴백 `Color(0.28, 0.20, 0.14)`)
  - `foliage.png` — 상단 수관·덩굴 알파 카드 (`FoliageMultiMesh`, 투명 PNG 권장, 폴백 `Color(0.18, 0.34, 0.16)`)
  - `door.png` — 숲 나무문/아치 (`DoorMesh`, 폴백 `Color(0.34, 0.24, 0.15)`)

### 3.2 선택적 노멀맵 자동 연결
- 각 알베도 텍스처와 같은 폴더에 `<파일명>_normal.png`를 추가하기만 하면 코드 수정 없이 자동 활성화됩니다.
  - 예: `res://assets/textures/forest/wall.png` 옆에 `res://assets/textures/forest/wall_normal.png` 배치
  - `DungeonBuilder`가 자동으로 `StandardMaterial3D.normal_enabled = true` 및 `normal_texture`를 할당하며, `SurfaceTool.generate_tangents()`로 탄젠트도 자동 생성합니다.
  - 파일이 없으면 무시되고 기본 매핑으로 렌더링됩니다.

### 3.3 텍스처 필터링 전환
- 기본값은 `use_pixel_filter = false`로, 3D 표면은 `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC`, 전투 2D 몬스터는 `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`를 사용합니다.
- 픽셀 아트 스타일로 되돌리려면 인스펙터에서 `DungeonBuilder.use_pixel_filter` 및 `CombatUI.use_pixel_filter`를 `true`로 켜면 즉시 `TEXTURE_FILTER_NEAREST`로 전환됩니다.

---

## 4. 외부 3D 프롭(`.glb` / `.tscn`) 교체 가이드

Blender(`bpy`), KayKit, Quaternius, Meshy 등에서 제작·다운로드한 3D 나무/바위 프롭으로 절차적 나무줄기·수관을 손쉽게 교체할 수 있습니다.

1. `.glb` / `.gltf` 파일을 프로젝트(예: `res://assets/models/forest/`)에 복사하고, 필요 시 상속 씬(`.tscn`)으로 저장하여 원점(바닥 중심 `y = 0`)과 스케일(`tile_size = 2.0` 기준)을 맞춥니다.
2. `res://scenes/main.tscn`에서 `Main/DungeonBuilder` 노드를 선택합니다.
3. 인스펙터의 **`Outdoor Prop Scenes` (`outdoor_prop_scenes`)** 배열에 하나 이상의 `.glb` 또는 `.tscn` (`PackedScene`)을 드래그 앤 드롭으로 등록합니다.
4. 동작 규칙:
   - `outdoor_prop_scenes`가 **비어 있으면**: 절차적 팔각 `TrunkMultiMesh` + `FoliageMultiMesh`가 자동 생성됩니다.
   - `outdoor_prop_scenes`에 **1개 이상 등록되면**: 절차적 나무 대신 등록된 프롭들이 통로에 인접한 벽(`1`) 타일에 좌표 해시 기반으로 **90° 단위 회전 + 미세 스케일(0.92~1.08)**을 적용해 `OutdoorProps` 하위에 자동 인스턴싱됩니다.
   - 햇살 빛줄기는 `Enable God Rays` (`enable_god_rays`) 토글로 독립적으로 켜고 끌 수 있습니다.

---

## 5. 검증 결과 (`Godot v4.7.2-stable`)

- **자동화 테스트 (`--headless`)**: 총 **71개 항목 전부 통과 (71 passed, 0 failed)**
  1. `main.tscn` 로드, `EnvironmentController` / `DirectionalLight3D` 노드 및 경로 바인딩, `use_pixel_filter = false` 기본값 및 `true` 토글 검증.
  2. 마을 `[던전으로 출발]` 진입 시 B1F 실내 천장(`CeilingMesh`), `BG_COLOR`, 횃불(`TorchLight`) 활성화, 태양광 비활성화, 기존 `res://assets/textures/*.png` 하위 호환 확인.
  3. 마을 `[숲의 미궁 출발 (야외)]` 진입 시 Floor 3(`F1`, `biome="forest"`) 천장 생략, `ProceduralSkyMaterial` 하늘, `DirectionalLight3D` 그림자 활성화, 거리 안개(`Color(0.55, 0.68, 0.66)`), `TorchLight` 비활성화, `TrunkMultiMesh`(팔각 원기둥, 191개), `FoliageMultiMesh`(양면 `ALPHA_SCISSOR` 0.5, 764개), `GodRayMesh`(`BLEND_MODE_ADD`, `DEPTH_DRAW_DISABLED`) 생성 확인.
  4. 누락 텍스처 폴백 색상 및 임시 `*_normal.png` 노멀맵 자동 연결(`normal_enabled = true`) 확인.
  5. `outdoor_prop_scenes`에 테스트 `PackedScene` 등록 시 절차적 나무 대체, 90° 단위 회전, `0.92~1.08` 스케일 및 배열 해제 시 원복 확인.
  6. Floor 3 20×20 전 통로(201칸) BFS 연결성, `W/A/S/D` 이동, 문(`(4,1)` 등 3곳), 반복 석판(`(3,1)`), 고정 조우(`(1,2)`) 및 전투 UI 고해상도 필터, 오토맵(`MAP - F1 [M]` 토글), 세이브/불러오기, `town_exit`(`(1,1)`) 귀환 및 B1F 재진입 시 실내 복구까지 검증 완료.
- **실렌더링 시각 확인 (Forward+ D3D12)**: 마을 6버튼 레이아웃, B1F 고해상도 실내 던전, F1 야외 숲 입구 및 숲 빈터 렌더링 캡처 확인.
