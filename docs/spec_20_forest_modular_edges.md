# SPEC-20: 숲 바이옴(Floor 3) 모듈형 3D 경계 배치 파이프라인 (Phase 1 — 코어 플래너·빌더·레이어 폴백·자동 검증)

- **작성일**: 2026-12-12
- **대상 엔진**: Godot 4.7.2 / GDScript (정적 타이핑, Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`)
- **선행 완료 기준**: `SPEC-19` (`test_runner.gd` **78 suites / 1062 assertions**, `validate_localization.py` **660 keys**)
- **기준 설계 문서**: `Forest_Polygon_Pipeline.md` 및 기술 검증판 `Forest_Edge_Lab`

---

## 1. 목표, 범위 및 명시적 비목표

### 1.1 구현 목표
기존 20×20 그리드 이동·충돌·오토맵·1인칭 카메라(`TILE = 2.0m`, 눈높이 `1.144m`, FOV `75°`, `near = 0.05m`)를 100% 보존하면서, 야외 숲 바이옴(`floor_id = 3`, `emerald_forest`)의 노출 벽면(328면 / 175개 벽 칸)에 **면 단위 입체 벽 모듈과 벽 칸 단위 나무 모듈을 구역별 `MultiMeshInstance3D`로 배치하는 코어 파이프라인**을 본편에 통합한다.

### 1.2 포함 범위 (Phase 1)
1. 순수 `RefCounted` 경계·나무 배치 계산기 `DungeonEdgePlanner` 신설 (`MapData` 직접 연동, 결정론적 시드, 문·이벤트 예약 칸 배제, 인접 줄기 최소 간격 검사).
2. `AssetRegistry`에 정적 3D 모듈 메시 안전 로더(`load_static_module_mesh`) 추가.
3. `BiomeConfig`에 모듈형 경계 배치 토글 및 레이어별(벽체·나무·수관) 리소스 슬롯 추가.
4. `DungeonBuilder` 리팩터링:
   - 야외 벽 높이(`outdoor_wall_height`)와 문 높이(`door_height`) 변수 분리.
   - `use_modular_edges == false`일 때 기존 빌드 경로 100% 무변경 보존.
   - `use_modular_edges == true`일 때 완성된 모듈 벽면의 1.87m 평면 벽 생략, `OutdoorProps` 하위 구역별 `MultiMeshInstance3D` 배치, 레이어별 독립 폴백, 층 전환(`forest ↔ dungeon`) 시 완벽한 노드 정리.
5. GLB 치수·통로 돌출 자동 검수 스크립트 `res://tools/validate_3d_modules.gd` 신설.
6. `res://scripts/tests/test_runner.gd`에 SPEC-20 신규 헤드리스 테스트 스위트 추가.

### 1.3 명시적 비목표 (Non-Goals — 본 스펙에서 절대 구현 금지)
- **코너 전용 모듈(`corner_inner`/`corner_outer`), 하부 풀/덩굴 프롭, 바닥 `swamp` 표면 태그/거품 입자, 이벤트 ID별 3D 랜드마크 씬(빛나는 종꽃) 바인딩**은 후속 **SPEC-20B (Phase 2)** 범위이며 본 스펙에서 구현하지 않는다.
- **최종 텍스처링/Blender 에셋 양산**은 Phase 3 범위이며, 본 스펙은 1차 검증용 플레이스홀더 GLB(`res://assets/models/forest/bank.glb`, `tree.glb`) 또는 파일 부재 시 레이어 폴백 동작을 기준으로 검증한다.
- `PlayerController`(이동·회전·충돌·카메라), `AutomapUI`, `EnvironmentController`(조명·안개·하늘·단일 `WorldEnvironment`), `SaveManager`, UI 및 로컬라이제이션 키는 변경하지 않는다.
- 신규 Autoload, 신규 `WorldEnvironment`, 픽셀 아트(`use_pixel_filter = true`) 추가를 금지한다.

---

## 2. 파일 변경 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/systems/dungeon_edge_planner.gd` | 신규 | 순수 `RefCounted` 경계·나무 배치 계산기 (`DungeonEdgePlanner`): 노출 벽면 앵커/정면 `Transform3D` 산출, 5×5 구역 분류, 벽 칸당 최대 1나무 후보 선택, 문·이벤트 예약 칸 제외, 인접 줄기 최소 간격 검사, 버전 고정 결정론적 변형 인덱스 산출 |
| `res://scripts/core/asset_registry.gd` | 수정 | `load_static_module_mesh(path: String) -> Mesh` 및 `_static_module_mesh_cache` 추가 (미존재·실패 시 크래시 없이 `null` 안전 폴백) |
| `res://scripts/data/biome_config.gd` | 수정 | 모듈형 경계 배치용 `@export` 설정 필드 추가 (`use_modular_edges`, `edge_region_size`, `modular_wall_paths`, `modular_tree_paths`, `modular_tree_density_pct`, `modular_tree_min_spacing`, `keep_procedural_canopy_with_modular_trees`) |
| `res://scripts/dungeon_builder.gd` | 수정 | 야외 벽 높이와 문 높이(`door_height`) 변수 분리, `use_modular_edges` 분기 추가, 모듈 벽 활성 시 해당 노출면 평면 벽 생략, `OutdoorProps` 하위 구역별 `MultiMeshInstance3D` 배치 및 레이어별(벽/나무/수관) 독립 폴백 구현 |
| `res://tools/validate_3d_modules.gd` | 신규 | 헤드리스 GLB 규격 검수 러너 (`godot --headless --path . --script res://tools/validate_3d_modules.gd`): 폭 `2.0m ± 0.002`, 바닥 피벗 `Y < 0`, `Y < 2.10m` 돌출 `≤ 0.401m` 및 `|X| ≤ 1.001`, 상단 가지 `Y > 2.3m` 검증 |
| `res://scripts/tests/test_runner.gd` | 수정 | SPEC-20 신규 헤드리스 테스트 스위트 4종 이상 추가 (기존 78 suites / 1062 assertions 회귀 유지) |
| `res://docs/SPEC_20_LOG.md` | 신규 | 구현 완료 후 Antigravity가 자동 작성하는 SPEC-20 구현 및 검증 로그 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | 구현 완료 후 Antigravity가 SPEC-20 마일스톤 및 최신 테스트 기준선으로 갱신 |

---

## 3. 3D 모듈 에셋 규격 계약 (Model Contract)

본편(`res://assets/models/<biome>/*.glb`)에 투입되는 모든 정적 경계 모듈은 아래 규격을 따른다.

1. **단위 및 축**: Godot 1 unit = `1.0m`, Y-up, 원점 `(0, 0, 0)`은 **벽 경계 하단 중앙**, 로컬 **`-Z`가 통로 쪽 정면**.
2. **벽체 모듈 (`bank*.glb`)**:
   - X 폭: `-1.0m ~ +1.0m` (`abs(aabb.size.x - 2.0) < 0.002`). 배치 시 폭 방향 스케일 변경 및 임의 회전 금지.
   - 땅 묻힘: `aabb.position.y < 0.0` 허용(바닥 틈 방지).
3. **통로 여유 폭 및 상단 가지 규격 (`bank*.glb`, `tree*.glb` 공통)**:
   - 높이 `Y < 2.10m` 구간(경사진 삼각형 변이 `Y = 2.10m` 평면과 교차하는 절단점 포함)에서 통로 방향 돌출 `-v.z <= 0.401m`, 좌우 폭 `abs(v.x) <= 1.001m` 준수.
   - 통로 위로 `0.40m` 이상 뻗는 가지는 반드시 `Y > 2.30m` 높이에 위치해야 함.
4. **변환 규칙**: GLB 루트 및 단일 `MeshInstance3D` 노드는 항등 변환(`Transform3D.IDENTITY`)과 스킨 없음(`skin == null`)을 기본으로 하며, 비항등 변환 또는 다중 메시 GLB는 `AssetRegistry.load_static_module_mesh()`의 처리 규칙(섹션 6.1)을 따른다.

---

## 4. `DungeonEdgePlanner` (`RefCounted`) 상세 설계

파일 경로: `res://scripts/systems/dungeon_edge_planner.gd` (`class_name DungeonEdgePlanner extends RefCounted`)

### 4.1 상수 및 시드 정책
- `const SEED_VERSION: int = 1`
- `const DEFAULT_TILE_SIZE: float = 2.0`
- `const DEFAULT_REGION_SIZE: int = 5`
- `const DEFAULT_TREE_DENSITY_PCT: int = 52`
- `const DEFAULT_MIN_TREE_SPACING: float = 1.2`
- 결정론적 해시 함수:
  ```gdscript
  static func seed_for(floor_id: int, p: Vector2i, facing: int, salt: int) -> int:
      return hash([SEED_VERSION, floor_id, p.x, p.y, facing, salt]) & 0x7fffffff
  ```
- 버전 간 및 층 재진입 시 동일한 `floor_id`와 옵션에 대해 100% 동일한 `plan` 결과를 반환해야 한다.

### 4.2 핵심 API: `generate(...) -> Dictionary`
```gdscript
static func generate(
    floor_id: int,
    tile_size: float = DEFAULT_TILE_SIZE,
    region_size: int = DEFAULT_REGION_SIZE,
    tree_density_pct: int = DEFAULT_TREE_DENSITY_PCT,
    min_tree_spacing: float = DEFAULT_MIN_TREE_SPACING,
    reserved_cells: Array[Vector2i] = [],
    wall_variant_count: int = 1,
    tree_variant_count: int = 1
) -> Dictionary
```

### 4.3 계산 규칙
1. **이동 가능 칸 순회**: `MapData`의 해당 층 20×20 그리드를 `(y: 0..height-1, x: 0..width-1)` 순으로 순회한다. 벽(`1`)이 아닌 모든 칸(일반 바닥 `0`, 문 `2`)을 `ground`에 수집한다.
2. **예약 칸 자동 수집**:
   - 호출자가 `reserved_cells`를 전달한 경우 그대로 포함하고, 추가로 `MapData`의 해당 층 `events` 딕셔너리에 등록된 모든 이벤트 좌표를 예약 칸 집합에 합산한다.
3. **노출 벽면 산출**:
   - 각 이동 가능 칸 `p`에서 `MapData.DIR_VECTORS` 4방향(`i = 0..3`, `d = MapData.DIR_VECTORS[i]`)을 검사한다.
   - `wall = p + d`가 `MapData.is_wall(wall, floor_id)`이면 노출면으로 기록한다:
     ```gdscript
     var toward_wall := Vector3(d.x, 0.0, d.y)
     var front := -toward_wall
     var anchor := MapData.grid_to_world(p, tile_size) + toward_wall * (tile_size * 0.5)
     var frame := Transform3D(Basis.looking_at(front, Vector3.UP), anchor)
     var area := Vector2i(floori(float(p.x) / float(maxi(region_size, 1))), floori(float(p.y) / float(maxi(region_size, 1))))
     ```
   - 각 `edge` 딕셔너리 필드:
     - `p: Vector2i`, `wall: Vector2i`, `dir: int`, `xf: Transform3D`, `area: Vector2i`, `variant: int` (`seed_for(floor_id, p, i, 17) % maxi(wall_variant_count, 1)`), `edge_key: Vector3i(p.x, p.y, i)`
   - `counts[wall]`에 해당 벽 칸의 노출면 수를 누적한다.
4. **나무 후보 선택 (벽 칸당 최대 1개)**:
   - 통로 칸 `p`가 문(`cell == 2`)이거나 예약 칸 집합에 속하면 나무 후보에서 즉시 제외한다.
   - 같은 벽 칸 `wall`에 소속된 유효 노출면 중 `seed_for(floor_id, p, i, 42)` 점수가 가장 작은 1개 면을 승자 후보로 선택한다.
   - 모든 승자 후보를 결정론적 순서(예: `(wall.y, wall.x)` 오름차순)로 순회하며:
     - `seed_for(floor_id, wall, 0, 97) % 100 < clampi(tree_density_pct, 0, 100)`를 통과하고,
     - 이미 채택된 `trees` 목록의 모든 `xf.origin`과 수평 거리(`Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))`)가 `min_tree_spacing` 이상인 경우에만 `trees`에 채택한다.
   - 채택된 각 `tree` 항목은 `edge` 필드에 `variant: int` (`seed_for(floor_id, wall, edge.dir, 131) % maxi(tree_variant_count, 1)`)를 포함한다.
5. **반환 딕셔너리 구조**:
   - `ground: Array[Vector2i]`
   - `edges: Array[Dictionary]`
   - `trees: Array[Dictionary]`
   - `counts: Dictionary` (`Vector2i -> int`)
   - `reserved: Array[Vector2i]`
   - `edge_lookup: Dictionary` (`Vector3i(p.x, p.y, dir) -> true`, `DungeonBuilder` 평면 벽 생략 O(1) 조회용)

### 4.4 `floor_id = 3` (`emerald_forest`) 기준 불변량
- `ground.size() == 201` (바닥 198 + 문 3)
- `edges.size() == 328`
- `counts.size() == 175` (1면 61, 2면 75, 3면 39)
- `counts[Vector2i(2, 2)] == 3`
- 모든 `edge`의 `xf.origin`과 `-xf.basis.z`가 기존 `DungeonBuilder` 평면 벽의 바닥 중심 및 노멀 방향과 `is_equal_approx` 일치.

---

## 5. `BiomeConfig` 및 `DungeonBuilder` 연동 설계

### 5.1 `BiomeConfig` (`res://scripts/data/biome_config.gd`) 추가 필드
기존 필드를 일절 삭제·개명하지 않고 아래 `@export` 필드를 추가한다.
- `@export var use_modular_edges: bool = false` (기본 `false` — 기존 바이옴 무영향. `forest` 바이옴 설정에서만 필요 시 `true` 활성화, 또는 런타임 테스트에서 토글 가능)
- `@export var edge_region_size: int = 5`
- `@export var modular_wall_paths: PackedStringArray = PackedStringArray()` (예: `["res://assets/models/forest/bank.glb"]`)
- `@export var modular_tree_paths: PackedStringArray = PackedStringArray()` (예: `["res://assets/models/forest/tree.glb"]`)
- `@export_range(0, 100) var modular_tree_density_pct: int = 52`
- `@export var modular_tree_min_spacing: float = 1.2`
- `@export var keep_procedural_canopy_with_modular_trees: bool = true`

### 5.2 `DungeonBuilder` (`res://scripts/dungeon_builder.gd`) 리팩터링 규칙
1. **문 높이(`door_height`)와 야외 벽 높이 분리 (필수 버그 예방)**:
   - 기존 코드에서 `wall_height * outdoor_wall_height_scale`로 계산한 `h`가 문 생성에도 그대로 전달되는 문제를 수정한다.
   - `door_height`를 별도 변수로 분리하여, 숲 벽 높이를 조정하거나 모듈 벽으로 평면을 생략하더라도 문 프레임/문짝 높이와 위치가 1px도 변하지 않게 보존한다.
2. **토글 분기 (`biome.use_modular_edges`)**:
   - `false`인 경우: 기존 `SurfaceTool` 평면 벽 및 기존 야외 프롭 경로를 100% 그대로 실행한다.
   - `true`인 경우:
     1. `AssetRegistry.load_static_module_mesh()`로 `modular_wall_paths`와 `modular_tree_paths` 중 유효한 메시 목록(`wall_meshes`, `tree_meshes`)을 먼저 로드한다.
     2. `DungeonEdgePlanner.generate(...)`를 호출해 `plan`을 생성한다.
     3. **평면 벽 생략 조건**: `wall_meshes.size() > 0`인 경우, `plan.edge_lookup`에 포함된 노출면의 1.87m 평면 벽 쿼드 생성을 생략한다. 반대로 `wall_meshes.is_empty()`이면 기존 평면 벽을 그대로 생성한다(벽 레이어 폴백).
     4. **모듈 배치 (`OutdoorProps` 하위)**:
        - `OutdoorProps` 컨테이너 하위에 `ModularWalls`, `ModularTrees` 노드를 생성하고, `(variant_index, region)` 단위로 `MultiMeshInstance3D`(`Area_<rx>_<ry>_V<v>`)를 배치한다.
        - 각 `MultiMesh`는 모든 인스턴스의 `xf * mesh.get_aabb()`를 병합한 `custom_aabb = bounds.grow(0.01)`을 반드시 설정한다.
     5. **레이어별 독립 폴백 규칙**:

| 레이어 | GLB 로드 성공 시 | GLB 누락 / 로드 실패 시 |
| :--- | :--- | :--- |
| **벽체 (`ModularWalls`)** | 노출면 328개에 구역별 `MultiMesh` 배치 + 기존 1.87m 평면 생략 | 기존 1.87m 평면 벽 쿼드 자동 유지 |
| **나무 (`ModularTrees`)** | `plan.trees`에 구역별 `MultiMesh` 배치 (기존 대각선 벽 포함 원기둥 생략) | 기존 절차적 팔각 원기둥 줄기 생성 유지 (벽체 모듈은 그대로 보존) |
| **수관 (Canopy)** | `keep_procedural_canopy_with_modular_trees == true`이면 기존 수관 카드 유지 | 기존 동작 유지 |

3. **층 전환 정리 보장**:
   - `build_floor()` 시작 시 기존과 동일하게 `OutdoorProps`를 완전히 정리(`queue_free()` / `free()`)하여, `floor_id = 3 (forest) → floor_id = 1 (dungeon) → floor_id = 3 (forest)` 반복 전환 시 노드 수·메모리·`ObjectDB` 누수가 0이어야 한다.

---

## 6. `AssetRegistry` 로더 및 헤드리스 GLB 검수 도구

### 6.1 `AssetRegistry.load_static_module_mesh(path: String) -> Mesh`
- `path.is_empty()` 또는 `not ResourceLoader.exists(path)`이면 에러 없이 `null` 반환.
- 캐시(`_static_module_mesh_cache: Dictionary`) 히트 시 즉시 반환.
- `load(path) as PackedScene`으로 인스턴스화한 뒤 모든 `MeshInstance3D`를 수집한다.
  - 단일 `MeshInstance3D`이고, 루트까지 모든 조상 `Node3D.transform`이 `Transform3D.IDENTITY`에 근사하며 `skin == null`이면 `part.mesh`를 캐시 후 반환한다.
  - 조건 불일치(다중 메시, 비항등 변환, 스킨 메시 등) 시 `push_warning(...)` 1회 기록 후 `null` 반환(호출부에서 레이어 폴백 동작).
  - 임시 인스턴스화 노드는 반드시 `node.free()`로 즉시 해제해 `ObjectDB` 누수를 방지한다.

### 6.2 `res://tools/validate_3d_modules.gd` (신규)
- 실행 명령: `godot --headless --path . --script res://tools/validate_3d_modules.gd`
- `res://assets/models/forest/` 하위의 `.glb` 파일을 검사한다(파일이 아직 하나도 없으면 `SKIP` 메시지와 exit code `0` 출력, 파일이 존재하면 엄격 검증 수행).
- 검증 항목 (`Forest_Edge_Lab/check.gd` 기준 계승):
  1. `AssetRegistry.load_static_module_mesh(path)` 로드 성공 여부
  2. `bank*.glb`: `abs(box.size.x - 2.0) < 0.002` 및 `box.position.y < 0.0`
  3. 모든 모듈: 모든 정점 및 `y = 2.10m` 평면과 교차하는 삼각형 변 절단점에서 `max_d (-v.z) < 0.401`, `max_x (abs(v.x)) <= 1.001`
  4. `y >= 2.10m`에서 `-v.z > 0.4`인 상단 가지 정점은 반드시 `v.y > 2.3`
- 위반 항목이 1건이라도 있으면 구체적인 파일명·수치를 출력하고 `quit(1)`로 종료.

---

## 7. 수락 기준 및 자동화 검증

### 7.1 신규 헤드리스 테스트 스위트 (`res://scripts/tests/test_runner.gd`)
최소 아래 4개 스위트를 추가하여 기존 **78 suites / 1062 assertions**에 편입한다.
1. **`test_spec20_edge_planner_floor3_invariants`**: `floor_id = 3`에서 `ground == 201`, `edges == 328`, `counts.size() == 175`, `counts[Vector2i(2,2)] == 3`, 중복 `edge_key` 0건, 모든 앵커·정면 방향 수학적 일치, 동일 입력 2회 호출 시 완전 재현성 확인.
2. **`test_spec20_edge_planner_tree_exclusions_and_spacing`**: 벽 칸당 나무 최대 1개, 문 칸(`cell == 2`) 및 이벤트 예약 칸(`MapData` 이벤트 + 사용자 전달 예약 칸) 배제, 모든 채택 나무 쌍의 수평 거리 `>= min_tree_spacing` 확인.
3. **`test_spec20_dungeon_builder_modular_toggle_and_fallbacks`**:
   - `use_modular_edges = false`일 때 기존 평면 벽 수(328면) 및 문 높이 100% 보존.
   - `use_modular_edges = true` + 누락된 GLB 경로 지정 시 크래시 없이 레이어별 폴백 동작 확인.
   - 유효한 `BoxMesh` 또는 GLB를 주입한 상태에서 벽체 평면 생략, `OutdoorProps` 하위 구역별 `MultiMeshInstance3D` 생성·`custom_aabb.has_volume()` 확인, 문 높이 불변 확인.
   - `floor_id = 3 → 1 → 3` 왕복 빌드 후 `OutdoorProps` 자식 수 및 노드 누수 0 확인.
4. **`test_spec20_asset_registry_static_module_mesh_safety`**: 존재하지 않는 경로·빈 문자열에 대해 `null` 반환 및 `ObjectDB` 누수 없음 확인.

### 7.2 필수 검증 명령 (전부 exit code `0` 필수)
```sh
godot --headless --path . --import
godot --headless --path . --script res://scripts/tests/test_runner.gd
python tools/validate_localization.py
godot --headless --path . --script res://tools/validate_3d_modules.gd
```

### 7.3 수동 확인 체크리스트 (에디터 실행 시)
- `res://assets/models/forest/`에 `Forest_Edge_Lab`의 `bank.glb`·`tree.glb`를 넣고 `forest` 바이옴 `use_modular_edges = true`로 실행:
  - `(7, 3)` 동쪽, `(2, 2)` 세 통로, `(3, 1)` 이벤트 앞, `(4, 1)` 문 앞에서 전진·후진·90° 회전 시 시차와 문 높이가 정상인지 확인.
  - `floor_id = 3` ↔ `floor_id = 1` 계단 왕복 시 잔존 프롭이 남지 않는지 확인.

### 7.4 완료 보고 의무 (Antigravity 필수)
구현 및 위 4개 검증 명령 통과 후, 반드시 아래 두 문서를 갱신한다:
1. `res://docs/SPEC_20_LOG.md` 신규 작성 (변경 파일 표, 핵심 설계 노트, 자동화 검증 결과, 수동 확인 체크리스트 포함)
2. `res://docs/PROJECT_CONTEXT.md` 갱신 (`SPEC-20` 완료 마일스톤, 신규 파일 경로, 최신 스위트/검증 수량 반영)
