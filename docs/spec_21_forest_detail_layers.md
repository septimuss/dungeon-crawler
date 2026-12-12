# SPEC-21: 숲 바이옴(Floor 3) 입체 디테일 레이어 (Phase 2 — 코너·수관 재연결·이벤트 3D 랜드마크·바닥 표면 분리)

- **작성일**: 2026-12-12
- **대상 엔진**: Godot 4.7.2 / GDScript (정적 타이핑, Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`)
- **선행 완료 기준**: `SPEC-20` (`test_runner.gd` **82 suites / 1090 assertions**, `validate_localization.py` **660 keys**, `validate_3d_modules.gd` **2 modules OK**)
- **기준 설계 문서**: `Forest_Polygon_Pipeline.md` (1·3·4·6장) 및 `SPEC_20_LOG.md`

---

## 1. 목표, 범위 및 명시적 비목표

### 1.1 구현 목표
`SPEC-20`에서 구축한 `DungeonEdgePlanner` + `DungeonBuilder` 모듈러 경계 파이프라인 위에, 영상 하단(Astra 6.3)의 입체감과 공간감을 구성하는 **4개 디테일 레이어(모서리 처리, 나무 기반 수관 재연결, 이벤트 ID별 3D 랜드마크, `floor`/`swamp` 바닥 표면 분리)**를 레이어별 폴백과 함께 본편에 통합한다.

### 1.2 포함 범위 (Phase 2)
1. **꺾이는 모서리(Corner) 분류 및 코너 모듈 배치**:
   - `DungeonEdgePlanner`가 노출면 끝점의 인접 2×2 칸을 분석해 **외각 모서리(`outer_corners`)**와 **내각 모서리 플래그(`inner_corner_left`/`inner_corner_right`)**를 산출(대각선 단독 접촉은 별도 취급).
   - `DungeonBuilder`가 `OutdoorProps/ModularCorners`에 외각 코너 모듈을 구역별 `MultiMeshInstance3D`로 배치(GLB 미존재 시 안전 생략 또는 내장 폴백).
2. **수관(Canopy) 생성 분리 및 새 나무 모듈 부착점 재연결**:
   - 기존 절차적 알파 카드 수관 생성을 기존 191칸 벽 중심이 아니라 **`plan.trees`(실제 배치된 나무 모듈)의 좌표와 가지 높이**에 맞춰 재연결.
   - 선택적 외부 수관 GLB 슬롯(`modular_canopy_paths`) 지원 + 미존재 시 재연결된 절차적 알파 카드로 자동 폴백.
3. **벽 하단 소형 부착 프롭(풀/덩굴) 슬롯 및 배치**:
   - `DungeonEdgePlanner`가 문·예약 칸을 제외한 노출면 하단/상단에 결정론적 `edge_props` 부착점 산출(`Y < 2.10m`, 돌출 `≤ 0.35m`).
   - `OutdoorProps/ModularEdgeProps` 구역별 `MultiMeshInstance3D` 배치(GLB 미존재 시 조용히 생략).
4. **상호작용 이벤트 3D 랜드마크 씬 바인딩**:
   - `MapData` 층 이벤트에 선택적 3D 프롭 메타데이터(`prop_scene`, `prop_fallback`, `prop_offset`, `prop_light_color`, `prop_light_energy`) 지원.
   - `DungeonEdgePlanner`의 예약 영역 검사를 **인접 나무의 돌출 공간까지 확장**하여 이벤트 칸 침범 방지.
   - `DungeonBuilder`가 `OutdoorProps/EventProps/<event_id>`에 개별 씬(또는 미존재 시 `"glow_flower"` 절차적 3D 폴백 랜드마크)을 생성하고, 접근 시 가림 방지 오프셋 및 `set_event_prop_visible(event_id, visible)` API 제공.
5. **바닥 표면 태그 분리 (`floor` vs `swamp`)**:
   - `MapData`에 층별 선택적 `surface_tags` (`Vector2i -> String`, 예: `"swamp"`) 추가 및 `floor_id = 3` 비교 경로(`(7, 3)` 동쪽 구간)에 샘플 `"swamp"` 구역 배치.
   - `DungeonBuilder`가 `"swamp"` 칸을 기본 `FloorMesh`에서 제외하고 별도 `SwampFloorMesh`(동일 높이 평면 중복 0개) + 습지 재질 + 경량 거품 `GPUParticles3D`(`OutdoorProps/SurfaceEffects`)로 생성.
6. **검수 도구 및 자동 회귀 테스트 확장**:
   - `tools/validate_3d_modules.gd`가 선택적 `corner*.glb`, `canopy*.glb`, `prop*.glb`, `event*.glb`도 자동 검수하도록 확장.
   - `test_runner.gd`에 SPEC-21 신규 헤드리스 테스트 스위트 5종 추가.

### 1.3 명시적 비목표 (Non-Goals — 본 스펙에서 절대 구현 금지)
- **최종 Blender PBR 텍스처링/에셋 양산**은 Phase 3 범위이며 본 스펙에서 외부 유료 에셋이나 새 바이너리 텍스처를 임의로 생성하지 않는다.
- **Windows Forward+ 구역 크기(4×4/5×5/전체) GPU 프로파일링 및 `EnvironmentController` 조명 튜닝**은 Phase 4 범위이며 본 스펙에서 `EnvironmentController` 설정을 변경하지 않는다.
- `PlayerController` 이동/충돌/카메라 규칙, `AutomapUI`, `SaveManager`, UI 및 로컬라이제이션 CSV(`660 keys`)는 변경하지 않는다.
- 신규 Autoload, 신규 `WorldEnvironment`, 픽셀 아트(`use_pixel_filter = true`) 추가를 금지한다.

---

## 2. 파일 변경 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/systems/dungeon_edge_planner.gd` | 수정 | `outer_corners`·`inner_corner_left`/`right` 판별, 인접 나무 돌출 영역과 예약 칸 충돌 배제(`min_event_clearance`), 벽면 소형 프롭(`edge_props`) 부착점 생성 추가 |
| `res://scripts/data/biome_config.gd` | 수정 | Phase 2 `@export` 필드 추가 (`modular_outer_corner_paths`, `modular_canopy_paths`, `modular_canopy_height_offset`, `modular_base_prop_paths`, `modular_base_prop_density_pct`, `swamp_floor_color`, `swamp_floor_roughness`) |
| `res://scripts/map_data.gd` | 수정 | 층별 선택적 `surface_tags: Dictionary` (`get_surface_tag(pos, floor_id) -> String`) 추가, `floor_id = 3` `(3, 1)` 이벤트에 3D 랜드마크 선택 메타데이터(`prop_fallback: "glow_flower"`, `prop_scene: "res://assets/models/forest/event_flower.glb"`, `prop_offset`) 추가 및 `(7, 3)` 동쪽 통로 일부에 `"swamp"` 샘플 태그 추가 |
| `res://scripts/dungeon_builder.gd` | 수정 | 외각 코너 `ModularCorners` 배치, 수관 생성 분리 및 `plan.trees` 가지 높이 재연결(`ModularCanopy` / `FoliageMultiMesh`), `ModularEdgeProps` 배치, `EventProps` 개별 씬/폴백 생성 및 `set_event_prop_visible()`, `FloorMesh` vs `SwampFloorMesh` 비중복 분리 및 `SurfaceEffects` 거품 입자 생성 |
| `res://scripts/core/asset_registry.gd` | 수정 | 이벤트 개별 씬용 `load_prop_scene(path: String) -> PackedScene` 안전 로더(미존재 시 `null`, 캐시 포함) 추가 |
| `res://tools/validate_3d_modules.gd` | 수정 | `corner*.glb`, `canopy*.glb`, `prop*.glb`, `event*.glb` 접두사별 치수·돌출 검증 규칙 확장 (파일 미존재 시 정상 통과) |
| `res://scripts/tests/test_runner.gd` | 수정 | SPEC-21 신규 헤드리스 테스트 스위트 5종(Suites 83~87) 추가 (기존 82 suites / 1090 assertions 회귀 유지) |
| `res://docs/SPEC_21_LOG.md` | 신규 | 구현 완료 후 Antigravity가 자동 작성하는 SPEC-21 구현 및 검증 로그 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | 구현 완료 후 Antigravity가 SPEC-21 마일스톤 및 최신 테스트 기준선으로 갱신 |

---

## 3. 모서리(Corner) 분류 및 인접 충돌 규칙 (`DungeonEdgePlanner`)

### 3.1 외각 모서리 (`outer_corners`) 판별
- 같은 벽 칸 `wall`이 인접한 두 직교 방향(`(N, E)`, `(E, S)`, `(S, W)`, `(W, N)`) 모두 통로(`cell != 1`)와 면을 공유할 때, 두 노출면이 만나는 벽 칸의 꼭짓점을 **외각 모서리**로 판정한다.
  - 예: `floor_id = 3`의 벽 칸 `(2, 2)`는 북`(2,1)`·서`(1,2)`·남`(2,3)` 3면이 노출되므로, **북서 꼭짓점**과 **남서 꼭짓점** 2개의 외각 모서리가 산출된다.
- 꼭짓점 월드 좌표(`anchor`):
  ```gdscript
  # d1, d2는 wall에서 두 통로를 향하는 직교 단위 벡터 (예: N=(0,-1), W=(-1,0))
  var corner_dir := Vector3(float(d1.x + d2.x), 0.0, float(d1.y + d2.y))
  var anchor := MapData.grid_to_world(wall, tile_size) + corner_dir * (tile_size * 0.5)
  var front := corner_dir.normalized() # 벽 꼭짓점에서 통로 대각선 바깥을 향하는 방향
  var frame := Transform3D(Basis.looking_at(front, Vector3.UP), anchor)
  ```
- 각 `outer_corners` 항목 필드: `wall: Vector2i`, `corner_id: int` (`0..3`), `xf: Transform3D`, `area: Vector2i`, `variant: int`.
- **대각선 단독 접촉 벽**(면 공유 0개, 대각선 통로만 인접)은 `outer_corners`에 포함하지 않는다.

### 3.2 내각 모서리 (`inner_corner_left` / `inner_corner_right`) 표시
- 각 노출면 `edge` (`p`, `dir`, `wall = p + d`)에 대해:
  - 통로에서 벽을 바라볼 때 왼쪽 방향 벡터 `left_d`, 오른쪽 방향 벡터 `right_d`를 구한다.
  - `MapData.is_wall(p + left_d, floor_id)`이면 `edge["inner_corner_left"] = true` (좌측 끝점이 오목 코너).
  - `MapData.is_wall(p + right_d, floor_id)`이면 `edge["inner_corner_right"] = true` (우측 끝점이 오목 코너).
- 추후 Phase 3에서 내각 전용 변형 모듈이 추가될 때 즉시 분기할 수 있도록 `edge` 딕셔너리에 불리언 필드로 상시 기록한다.

### 3.3 나무 배치 예약 영역 확장 (`min_event_clearance`)
- 기존 `SPEC-20`은 예약 칸 `p`에 직접 맞닿은 노출면만 나무 후보에서 제외했다.
- `SPEC-21`에서는 `min_event_clearance: float = 0.85` 파라미터를 추가하여, 후보 노출면의 `xf.origin`이 **임의의 예약 칸(문 `cell == 2` 또는 이벤트 칸) 중심 좌표와 수평 거리 `tile_size * 0.5 + min_event_clearance` 미만**이면서, 해당 나무의 통로 돌출 영역이 예약 칸 방향으로 향하는 경우에도 나무 후보에서 배제한다.
- 단, 기본 `floor_id = 3`의 일반 통로 나무 밀도(기존 ~80~90그루)가 과도하게 줄어들지 않도록 예약 칸(문 3칸 + 이벤트 3칸) 주변에만 적용한다.

### 3.4 벽면 소형 프롭 (`edge_props`) 부착점
- 문·예약 칸을 제외한 노출면 중 `seed_for(floor_id, p, dir, 211) % 100 < base_prop_density_pct`를 통과한 면에 1개의 하단 프롭 부착점을 생성한다.
- 부착 좌표: `edge.xf.translated_local(Vector3(jitter_x, 0.0, -jitter_z))`
  - `jitter_x ∈ [-0.55, +0.55]m` (시드 결정론적)
  - `jitter_z ∈ [0.10, 0.25]m` (통로 쪽 돌출 합계가 `0.35m` 이하 유지)
- 반환 딕셔너리에 `outer_corners: Array[Dictionary]`, `edge_props: Array[Dictionary]`를 추가한다(기존 `ground`/`edges`/`trees`/`counts`/`reserved`/`edge_lookup` 키 100% 유지).

---

## 4. 수관 재연결, 이벤트 3D 랜드마크, 바닥 표면 분리 (`DungeonBuilder`)

### 4.1 수관(Canopy) 생성 분리 및 나무 모듈 재연결
- `DungeonBuilder`에서 기존 절차적 나무 생성 로직을 **줄기(`_build_procedural_trunks`)**와 **수관(`_build_procedural_canopy`)**으로 완전히 분리한다.
- `use_modular_edges == true`이고 `ModularTrees`가 활성화된 경우:
  - 기존 191칸 벽 중심이 아니라 **`plan.trees`의 실제 배치 좌표**를 기준으로 수관을 생성한다.
  - 수관 높이(`canopy_y`):
    - `biome.modular_canopy_height_offset > 0.0`이면 해당 값 사용(기본 `3.1m`), 아니면 `clampf(tree_mesh.get_aabb().end.y * 0.72, 2.4, 3.8)` 사용.
    - 눈높이(`1.144m`) 및 통로 상단 여유(`2.30m`) 위쪽에 위치해 전진 시 시야를 가리지 않고 머리 위로 아치형 수관이 지나가도록 보장.
  - `modular_canopy_paths`에 유효한 GLB가 있으면 `OutdoorProps/ModularCanopy`에 구역별 `MultiMeshInstance3D`로 배치하고, 비어 있거나 로드 실패 시 위 좌표·높이에 맞춘 **절차적 교차 알파 카드 `FoliageMultiMesh`**로 자동 폴백한다.

### 4.2 상호작용 이벤트 3D 랜드마크 (`OutdoorProps/EventProps`)
- `MapData` 이벤트 딕셔너리의 선택 필드(모두 생략 가능, 구 이벤트 100% 호환):
  - `prop_scene: String` (예: `"res://assets/models/forest/event_flower.glb"`)
  - `prop_fallback: String` (예: `"glow_flower"` — `prop_scene` 파일이 아직 없을 때 사용할 절차적 3D 폴백)
  - `prop_offset: Vector3` (기본 `Vector3(0.0, 0.0, 0.0)` — 통로 진입 가능한 칸은 카메라 `near = 0.05m` 클리핑 방지를 위해 측면 예: `Vector3(0.45, 0.0, -0.35)` 또는 접근 시 숨김 적용)
  - `prop_light_color: Color` (기본 `Color("#5ce1e6")`), `prop_light_energy: float` (기본 `0.85`), `prop_light_range: float` (기본 `3.2`)
- `floor_id = 3`의 `(3, 1)` 이벤트에 위 선택 메타데이터를 연결한다(`prop_scene = "res://assets/models/forest/event_flower.glb"`, `prop_fallback = "glow_flower"`, `prop_offset = Vector3(0.42, 0.0, -0.38)`).
- `DungeonBuilder`는 `OutdoorProps/EventProps` 하위에 이벤트 ID 이름의 `Node3D`를 생성한다:
  - `AssetRegistry.load_prop_scene(prop_scene)`가 유효하면 인스턴스화, `null`이고 `prop_fallback == "glow_flower"`이면 간단한 절차적 3D 종꽃 실루엣(휘어진 줄기 + 발광 꽃봉오리 `StandardMaterial3D` `emission_enabled = true` + `OmniLight3D`)을 생성한다.
  - 공개 메서드 `get_event_prop_node(event_id: String) -> Node3D` 및 `set_event_prop_visible(event_id: String, is_visible: bool) -> void`를 제공한다.

### 4.3 바닥 표면 태그 분리 (`floor` vs `swamp`)
- `MapData`에 `static func get_surface_tag(pos: Vector2i, floor_id: int) -> String` 추가(미지정 칸은 `"default"` 반환).
- `floor_id = 3`의 추천 비교 경로인 `(7, 3)` 동쪽 통로 일부(예: `(8, 3)`, `(9, 3)`, `(10, 3)` — 실제 `MapData`의 Floor 3 이동 가능 바닥 칸으로 확인 후 3~5칸 지정)에 `"swamp"` 태그를 등록한다.
- `DungeonBuilder.build_floor()` 바닥 메시 생성 규칙:
  - `get_surface_tag(p, floor_id) == "swamp"`인 칸은 **기본 `FloorMesh` 쿼드에서 제외**하고, 별도의 **`SwampFloorMesh`**에만 생성한다.
  - **핵심 불변량**: 동일 좌표 `(x, z)`의 `Y = 0` 평면에 기본 바닥과 습지 바닥 두 쿼드가 절대 중복 생성되지 않는다(`default_floor_quads + swamp_floor_quads == walkable_tile_count`).
  - `SwampFloorMesh`는 기존 바닥 텍스처(있을 경우)에 짙은 습지 녹색 틴트(`biome.swamp_floor_color`, 기본 `Color("#4d6b52")`)와 낮은 거칠기(`biome.swamp_floor_roughness`, 기본 `0.22`)를 적용한 별도 `StandardMaterial3D`를 사용한다.
  - `swamp` 칸이 1개 이상일 때 `OutdoorProps/SurfaceEffects` 하위에 경량 거품 `GPUParticles3D`(또는 `CPUParticles3D` — 헤드리스/호환 안전)를 배치해 미세한 거품 상승 연출을 제공하고, 층 전환 시 `OutdoorProps`와 함께 완전 해제한다.

### 4.4 레이어별 폴백 요약

| 레이어 | 노드 위치 | 외부 GLB 존재 시 | 외부 GLB 누락 시 |
| :--- | :--- | :--- | :--- |
| 외각 코너 | `OutdoorProps/ModularCorners` | 구역별 `MultiMeshInstance3D` | 오류 없이 안전 생략 |
| 수관 | `OutdoorProps/ModularCanopy` / `FoliageMultiMesh` | `plan.trees` 기준 구역별 `MultiMesh` | `plan.trees` 가지 높이에 맞춘 절차적 알파 카드 |
| 하단 소형 프롭 | `OutdoorProps/ModularEdgeProps` | 구역별 `MultiMeshInstance3D` | 오류 없이 안전 생략 |
| 이벤트 랜드마크 | `OutdoorProps/EventProps/<id>` | `PackedScene` 인스턴스 | `prop_fallback` 지정 시 절차적 발광 3D 폴백 |
| 습지 바닥/효과 | `SwampFloorMesh` + `OutdoorProps/SurfaceEffects` | 기본 `FloorMesh` 대체 + 입자 | 태그 없는 층에서는 미생성 |

---

## 5. `tools/validate_3d_modules.gd` 확장 규칙

`res://assets/models/forest/` 하위 `.glb` 파일을 파일명 접두사로 자동 분류해 검증한다:
- `bank*.glb`: 기존 SPEC-20 규칙 유지 (`size.x ≈ 2.0`, `min_y < 0`, `Y < 2.10m`에서 `max_d < 0.401`·`max_x <= 1.001`).
- `tree*.glb`: 기존 SPEC-20 규칙 유지 (`Y < 2.10m`에서 `max_d < 0.401`·`max_x <= 1.001`, 상단 가지 `Y > 2.3`).
- `corner*.glb`: `Y < 2.10m`에서 `max_d < 0.45`, `box.size.x <= 1.2`, `box.size.z <= 1.2`.
- `canopy*.glb`: `box.position.y >= -0.5`, 로드 가능성 및 비빈 메시 검증.
- `prop*.glb`: `box.size.y <= 1.2`, `box.size.x <= 1.0`, `box.size.z <= 0.6`.
- `event*.glb`: `PackedScene` 로드 가능, 최소 1개 `MeshInstance3D` 포함, `box.size.x <= 1.2`, `box.size.z <= 1.2`, `box.size.y <= 2.2`.
- 존재하지 않는 선택 접두사 파일은 실패로 처리하지 않는다.

---

## 6. 수락 기준 및 자동화 검증

### 6.1 신규 헤드리스 테스트 스위트 (`res://scripts/tests/test_runner.gd`)
기존 **82 suites / 1090 assertions**에 아래 5개 스위트(Suites 83~87)를 추가한다.
1. **`test_spec21_corner_classification_and_invariants`**: `floor_id = 3`에서 벽 칸 `(2, 2)`가 정확히 2개의 외각 모서리(북서·남서)를 산출하고, 대각선 단독 접촉 벽이 `outer_corners`에 포함되지 않으며, 오목 코너 엣지의 `inner_corner_left`/`right` 플래그가 정확하고, 동일 입력 2회 호출 시 100% 결정론적임을 검증.
2. **`test_spec21_canopy_snapped_to_modular_trees`**: `use_modular_edges = true` + `tree.glb` 활성 시 수관 인스턴스 수가 기존 191칸 기준(764카드)이 아니라 `plan.trees.size()` 기준(×4카드)으로 생성되며, 모든 수관 중심 높이가 `2.3m` 이상에 위치함을 검증.
3. **`test_spec21_event_prop_spawn_clearance_and_visibility`**: `floor_id = 3` 빌드 시 `OutdoorProps/EventProps`에 `(3, 1)` 이벤트 랜드마크가 생성되고, `set_event_prop_visible()` 토글이 동작하며, 예약 이벤트 칸 주변 나무 침범 배제(`min_event_clearance`)가 적용됨을 검증.
4. **`test_spec21_swamp_surface_partition_zero_overlap`**: `floor_id = 3`에서 `MapData.get_surface_tag()` `"swamp"` 칸이 1개 이상 존재하며, `FloorMesh` 쿼드 수 + `SwampFloorMesh` 쿼드 수 == 이동 가능 칸 수(`201`)이고 동일 좌표 중복 생성이 0건임을 검증.
5. **`test_spec21_roundtrip_cleanup_and_optional_fallbacks`**: `floor_id = 3 (forest) → floor_id = 1 (dungeon) → floor_id = 3 (forest)` 반복 전환 시 `SwampFloorMesh`, `ModularCorners`, `ModularEdgeProps`, `EventProps`, `SurfaceEffects`가 모두 잔존 없이 정리되고 `ObjectDB` 누수가 0임을 검증.

### 6.2 필수 검증 명령 (전부 exit code `0` 필수)
```sh
godot --headless --path . --import
godot --headless --path . --script res://scripts/tests/test_runner.gd
python tools/validate_localization.py
godot --headless --path . --script res://tools/validate_3d_modules.gd
```

### 6.3 수동 확인 체크리스트 (에디터 실행 시)
- `(7, 3)` 동쪽: 전진 시 습지 바닥(`swamp`)의 질감·거품 효과와 머리 위 재연결된 수관이 시야를 가리지 않고 자연스럽게 통과하는지 확인.
- `(2, 2)` 세 통로: 북·서·남 통로를 돌며 외각 코너와 벽 이음새, 시차를 확인.
- `(3, 1)` 이벤트 앞: 빛나는 종꽃 3D 랜드마크(또는 폴백)가 통로 중앙 카메라를 클리핑하지 않고 입체적으로 표시되는지 확인.
- `(4, 1)` 문 앞 & 계단 왕복: 문 높이(`1.87m`) 불변 및 `forest ↔ dungeon` 왕복 시 습지 바닥·거품·이벤트 프롭이 실내 던전에 남지 않는지 확인.

### 6.4 완료 보고 의무 (Antigravity 필수)
구현 및 위 4개 검증 명령 통과 후, 반드시 아래 두 문서를 갱신한다:
1. `res://docs/SPEC_21_LOG.md` 신규 작성 (변경 파일 표, 핵심 설계 노트, 자동화 검증 결과, 수동 확인 체크리스트 포함)
2. `res://docs/PROJECT_CONTEXT.md` 갱신 (`SPEC-21` 완료 마일스톤, 신규 기능/경로, 최신 스위트·검증 수량 반영)
