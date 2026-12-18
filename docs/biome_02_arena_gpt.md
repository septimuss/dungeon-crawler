# BIOME_02 · Arena_GPT (`dungeon_arena`) — 경기장 진입 회랑

**Antigravity 구현 지시서 · Godot 4.7.2 Forward+ D3D12 · Blender 5.3.1**  
- **신규 던전 이름**: `Arena_GPT` (`floor_id = 4`, `dungeon_id = "arena_gpt"`)  
- **바이옴 ID**: `dungeon_arena` (실내 건축형)  
- **사전 배치 텍스처 패키지**: `dungeon_arena_pbr_2k.zip` → 프로젝트 루트 해제 (`res://assets/textures/dungeon_arena/pbr_2k/`, 18장)  
- **기준선**: `SPEC-29` + `BIOME-01` + `BIOME-01.1` 이후 (`122+ suites / 1210+ assertions`, `673` 현지화 키, `forest` 8 GLBs / `1,867` instances, `dungeon` 14 GLBs)

---

## 1. Scope, Prerequisites & Non-Goals

### 1.1 구현 목표
- 감방 철창이 늘어선 어두운 석조 회랑에서 아치 너머의 밝은 모래 바닥(`arena_sand`)으로 시선을 유도하는 실내형 바이옴 `dungeon_arena`를 구축하고, 이를 사용하는 신규 던전 **`Arena_GPT`**(`floor_id = 4`)를 마을 월드맵(`TOWN_WORLD_MAP`)에서 진입·귀환 가능하도록 연동한다.
- 세계수의 미궁·루프란 계열 JRPG 과슈 2K PBR 텍스처 6종(`rock`, `floor`, `ceiling`, `trim`, `forged_iron`, `arena_sand` × `_diff`/`_nor_gl`/`_rough`, 총 18장)과 전용 모듈형 3D 구조물 6개(`bank_a`, `bank_b`, `bank_c`, `bank_grate`, `corner_outer`, `vault_rib`)를 연결한다.
- 입구와 회랑의 명암 대비는 중립 알베도 + 차가운 환경광/안개(`#969FC5` / `#726F89`) + 따뜻한 국소 벽 광원(`#FFAE60`)으로만 구현한다. 실내형이므로 경기장 홀 영역도 천장을 유지한다.

### 1.2 사전 조건 (Pre-staged Assets)
- 구현 시작 전 `res://assets/textures/dungeon_arena/pbr_2k/` 하위에 6개 접두어 × 3개 접미어 = **18장**의 `2048×2048` JPG가 존재해야 한다:
  - `rock`, `floor`, `ceiling`, `trim`, `forged_iron`, `arena_sand`
  - 각 `_diff.jpg`(sRGB), `_nor_gl.jpg`(Linear OpenGL `+Y`), `_rough.jpg`(Linear 1ch `L`)
- 원본 텍스처가 이미 존재할 경우 덮어쓰지 않고 그대로 사용한다.

### 1.3 Non-Goals (엄격 제외)
- 인물, 횃불 3D 모델(`enable_modular_edge_props = false`), 사슬, 깃발, 방패, 상자, 권양기, 가동 철문, 3D `EventProps`, `DecorProps`는 이번 단계에서 구현하지 않는다.
- 전투, 저장 포맷, 이동 로직, 신규 BGM/SFX 추가는 다루지 않는다.
- **신규 Autoload 추가 금지** (`LocalizationManager` 단독 유지), **제2의 `WorldEnvironment` 추가 금지** (`background_canvas_max_layer = 2` 유지), **기존 `dungeon`(1–2층) 및 `forest`(3층) 회귀 0건**.
- **Global No-Scrollbar Policy (`SPEC-19`)** 및 **Unified Top-Center Navigation Bar (`SPEC-18`)** 준수.

---

## 2. File Change Table

| 경로 | 작업 | 역할 |
| :--- | :--- | :--- |
| `docs/BIOME_02_Arena_GPT.md` | 신규 | 본 구현 지시서 배치 |
| `assets/textures/dungeon_arena/pbr_2k/*.jpg` | 사전 배치(18장) | 6종 2K PBR 텍스처 세트 검증 및 Godot 임포트 |
| `tools/blender/build_dungeon_arena_structure.py` | 신규 | `dungeon_arena` 전용 독립 Blender 5.3 구조 빌더 (기존 빌더 무수정) |
| `assets/models/dungeon_arena/{bank_a,bank_b,bank_c,bank_grate,corner_outer,vault_rib}.glb` | 신규(6개) | `dungeon_arena` 전용 3D 모듈 출력 |
| `scripts/data/biome_config.gd` | 수정 | `dungeon_arena` 바이옴 등록 + 신규 옵셔널 필드 추가 (기존 키명 준수) |
| `scripts/environment_controller.gd` | 수정 | `fog_depth_curve` 옵셔널 적용 (기본값 `1.0`, 기존 바이옴 불변) |
| `scripts/systems/dungeon_edge_planner.gd` | 수정 | `MapData`의 `wall_overrides`를 읽어 특정 `(x, y, dir)` 벽면에 특수 모듈(`bank_grate`) 지정 |
| `scripts/dungeon_builder.gd` | 수정 | `arena_sand` 바닥 분리, `enable_arched_ceiling` 배럴 볼트 천장, 멀티서피스 키워드 PBR 오버라이드(`forged_iron`/`trim`/`rock`), `edge_props` 미사용 시 벽면+입구 `LanternLights` 배치 |
| `scripts/map_data.gd` | 수정 | `ARENA_GPT_FLOOR = 4` 및 `FLOORS[4]` (`Arena_GPT`, 20×20, `surface_tags`, `wall_overrides`, `(9,17)` `town_exit`) 추가 |
| `scripts/town/town_ui.gd` | 수정 | `ScreenState.TOWN_WORLD_MAP`에 `depart_arena_gpt` 메뉴 항목 및 `on_depart_arena_gpt_pressed()` 추가 |
| `data/localization/world_strings.csv` | 수정 | `DUNGEON_ARENA_GPT_NAME`, `DUNGEON_ARENA_GPT_F1_NAME` 2개 키 추가 (`673` → `675`키) |
| `scripts/tests/test_runner.gd` | 수정 | `BIOME-02` / `Arena_GPT` 단위·통합·전환 누수 테스트 추가 |
| `docs/BIOME_02_LOG.md`, `docs/PROJECT_CONTEXT.md` | 신규/수정 | 구현 결과, 검증 종료 코드, 테스트 수, 확정 ID·경로 기록 |

---

## 3. Blender 5.3 모듈 스펙 (`tools/blender/build_dungeon_arena_structure.py`)

`tools/blender/common_rules.py`의 좌표계·내보내기 계약을 그대로 따른다. 기존 `build_dungeon_modules.py`와 `build_forest_modules.py`, 그리고 `tools/build_3d_modules.ps1`의 기본 **Verify-Only** 동작은 절대 변경하지 않는다.

### 3.1 공통 계약 및 보호 규칙
- 기본 실행 시 출력 대상 `.glb`가 이미 존재하면 덮어쓰지 않고 중단한다 (`--overwrite` CLI 인자를 명시한 경우에만 재생성 허용).
- 규격: `TILE = 2.0m`, 시선 `1.144m`, FOV `75°`, 내보낸 좌표 **Y-up**, 로컬 **`-Z`가 복도 정면**, 원점은 경계 하단 중앙 `(0, 0, 0)`.
- **단일 비스키닝 `MeshInstance3D` + Identity Transform**으로 내보내어 `AssetRegistry.load_static_module_mesh()`가 정상 로드되도록 한다.
- 모든 서피스에 `ARRAY_TEX_UV`와 non-null 머티리얼을 부여한다.

### 3.2 모듈별 치수 및 머티리얼 네이밍 (6개)
Godot의 비파괴 PBR 오버라이드가 서피스별로 정확히 매칭되도록 Blender 머티리얼 이름을 아래와 같이 고정한다.

| 파일명 | 치수·형태 규격 | UV & 머티리얼 슬롯 |
| :--- | :--- | :--- |
| `bank_a.glb`, `bank_b.glb`, `bank_c.glb` | 폭 `2.000m` (`±0.002m`), `y = -0.04 .. 2.56m` (`min_y < 0`), 최대 복도 돌출 `-v.z` 각각 `0.12 / 0.16 / 0.20m` (`<= 0.24m`). 양 끝 단면(`x = ±1.0m`) 일치, 모서리 마모·굴곡만 차별화, 고유 장식 금지. | 슬롯 0: `ArenaWallRock`. 폭당 `U ∈ [0, 1]`, 상단 `V = 0` → 바닥 `V = 1` (지하 `-0.04..0` 구간은 마지막 행으로 클램프, 반 텍셀 안쪽 `[0.5/2048, 1 - 0.5/2048]` 제한으로 세로 래핑 방지). |
| `bank_grate.glb` | 폭 `2.000m` (`±0.002m`), `y = -0.04 .. 2.56m` (`min_y < 0`), 최대 돌출 `0.22m` (`<= 0.24m`). 뒤쪽이 막힌 석재 벽에 폭 `1.48m × 높이 1.78m`의 얕은 감방 홈을 파고, 지름 `0.045m` 세로 단철 봉 **9개** + 가로 띠 **2개**를 고정. | 3개 서피스 분리: 벽체 `ArenaWallRock`, 홈 프레임/내벽 `ArenaTrim` (어두운 내부 깊이는 `ArenaCavity` 또는 `ArenaTrim` 분리 가능 — `cavity` 키워드는 원본 어두운 재질 보존됨), 단철 봉·띠 `ArenaForgedIron` (`0.8m` 단위 UV). |
| `corner_outer.glb` | 양쪽 벽 경계에서 `0.18m` 이내의 절석 외곽 모서리 기둥 (`size.x, size.z <= 1.2m`, `Y < 2.10m`에서 `-v.z < 0.401m`, `y = -0.04 .. 2.56m`). | 슬롯 0: `ArenaTrim` (무줄눈 절석, `1.5m` 단위 UV). |
| `vault_rib.glb` | 폭 `2.000m` (`±0.02m`), 지지점 `y = 1.90m`, 정점 `y = 2.56m` (`min_y >= 1.80m`, `end_y <= 2.60m`), 두께 `size.z = 0.09m` (`(0.05, 0.60]`). 아치 내측 곡선 `y = 1.90 + 0.66 * sqrt(1 - x^2)`에 밀착. | 슬롯 0: `ArenaTrim` (무줄눈 절석, `1.5m` 단위 UV). |

---

## 4. `BiomeConfig` & `EnvironmentController` 규격

### 4.1 기존 키명 우선 사용 + 신규 옵셔널 필드 추가
실제 `scripts/data/biome_config.gd`의 기존 키명을 **정확히** 사용하고, 엔진에 없는 항목만 기존 바이옴(`dungeon`, `forest`) 동작에 영향 없는 기본값으로 추가한다.

- **신규 `@export` 필드 (`BiomeConfig` 기본값)**:
  - `pbr_grate_base_path: String = ""`
  - `pbr_sand_base_path: String = ""`
  - `modular_grate_wall_path: String = ""`
  - `enable_arched_ceiling: bool = false`
  - `arched_ceiling_spring_y: float = 1.90`
  - `arched_ceiling_segments: int = 16`
  - `lantern_light_height: float = 1.44`
  - `lantern_light_corridor_inset: float = 0.32`
  - `lantern_light_entrance_energy: float = 0.0` (`> 0`일 때 입구 강조 광원 활성화)
  - `lantern_light_entrance_range: float = 4.2`
  - `fog_depth_curve: float = 1.0` (`EnvironmentController._apply_world_environment()`에서 `env.fog_depth_curve = float(biome.get("fog_depth_curve", 1.0))` 적용)

### 4.2 `BIOMES["dungeon_arena"]` 확정 설정값 (`scripts/data/biome_config.gd`)

```gdscript
"dungeon_arena": {
	"id": "dungeon_arena",
	"display_name": "Arena_GPT",
	"is_outdoor": false,
	"texture_dir": "res://assets/textures/dungeon_arena",
	"wall_height_scale": 1.0,
	"textures": {
		"floor": ["res://assets/textures/dungeon_arena/pbr_2k/floor_diff.jpg"],
		"wall": ["res://assets/textures/dungeon_arena/pbr_2k/rock_diff.jpg"],
		"ceiling": ["res://assets/textures/dungeon_arena/pbr_2k/ceiling_diff.jpg"],
		"door": ["res://assets/textures/door.png"],
	},
	"fallback_colors": {
		"floor": Color(0.54, 0.49, 0.45, 1.0),
		"wall": Color(0.52, 0.47, 0.43, 1.0),
		"ceiling": Color(0.39, 0.36, 0.37, 1.0),
		"door": Color(0.32, 0.22, 0.14, 1.0),
	},
	"background_color": Color.html("#4A485B"),
	"ambient_light_color": Color.html("#969FC5"),
	"ambient_light_energy": 0.48,
	"ambient_sky_contribution": 0.0,
	"fog_enabled": true,
	"fog_color": Color.html("#726F89"),
	"fog_light_energy": 0.62,
	"fog_density": 1.0,
	"fog_depth_begin": 3.5,
	"fog_depth_end": 16.0,
	"fog_depth_curve": 1.25,
	"fog_sky_affect": 1.0,
	"sun_enabled": false,
	"sun_energy": 0.0,
	"sun_shadow_enabled": false,
	"torch_enabled": false,
	"torch_energy": 0.0,
	"use_modular_edges": true,
	"edge_region_size": 5,
	"enable_modular_walls": true,
	"enable_modular_corners": true,
	"enable_modular_trees": false,
	"enable_procedural_tree_fallback": false,
	"enable_procedural_canopy": false,
	"enable_modular_edge_props": false,
	"indoor_ceiling_height": 2.56,
	"enable_arched_ceiling": true,
	"arched_ceiling_spring_y": 1.90,
	"arched_ceiling_segments": 16,
	"enable_modular_vault_ribs": true,
	"modular_vault_rib_paths": [
		"res://assets/models/dungeon_arena/vault_rib.glb",
	],
	"vault_rib_stride": 2,
	"lantern_lights_enabled": true,
	"lantern_light_color": Color.html("#FFAE60"),
	"lantern_light_energy": 2.15,
	"lantern_light_range": 3.8,
	"lantern_light_stride": 2,
	"lantern_light_max_count": 24,
	"lantern_light_height": 1.68,
	"lantern_light_corridor_inset": 0.32,
	"lantern_light_entrance_energy": 2.65,
	"lantern_light_entrance_range": 4.2,
	"modular_wall_paths": [
		"res://assets/models/dungeon_arena/bank_a.glb",
		"res://assets/models/dungeon_arena/bank_b.glb",
		"res://assets/models/dungeon_arena/bank_c.glb",
	],
	"modular_grate_wall_path": "res://assets/models/dungeon_arena/bank_grate.glb",
	"modular_outer_corner_paths": [
		"res://assets/models/dungeon_arena/corner_outer.glb",
	],
	"modular_base_prop_paths": [],
	"ssao_enabled": true,
	"ssao_radius": 0.72,
	"ssao_intensity": 1.35,
	"ssao_power": 1.4,
	"ssao_detail": 0.35,
	"ssao_horizon": 0.06,
	"pbr_floor_base_path": "res://assets/textures/dungeon_arena/pbr_2k/floor",
	"pbr_wall_rock_base_path": "res://assets/textures/dungeon_arena/pbr_2k/rock",
	"pbr_wall_use_triplanar": false,
	"pbr_ceiling_base_path": "res://assets/textures/dungeon_arena/pbr_2k/ceiling",
	"pbr_trim_base_path": "res://assets/textures/dungeon_arena/pbr_2k/trim",
	"pbr_grate_base_path": "res://assets/textures/dungeon_arena/pbr_2k/forged_iron",
	"pbr_sand_base_path": "res://assets/textures/dungeon_arena/pbr_2k/arena_sand",
	"pbr_tree_bark_base_path": "",
	"pbr_normal_scale": 0.80,
	"pbr_wall_rock_scale": 1.0,
}
```

> **주의**: `torch_enabled = false`로 두어 플레이어 횃불이 알베도 위에 균일한 주황빛을 덮어쓰지 않도록 한다. `WorldEnvironment`는 기존 단일 노드를 유지하고 `background_canvas_max_layer = 2`, `1280×720`, `use_pixel_filter = false`를 보존한다.

---

## 5. `DungeonBuilder` & `DungeonEdgePlanner` 재사용 확장 규격

### 5.1 `"arena_sand"` 표면 태그 전용 바닥 (`ArenaSandFloorMesh`)
- `build_floor()`의 바닥 분기에서 `surface_tag == "arena_sand"`인 셀을 별도 `SurfaceTool`(`arena_sand_floor_st`)로 분리해 `ArenaSandFloorMesh`로 생성한다.
- 일반 판석(`FloorMesh`)과 동일 평면 중복(Z-fighting)이 **0개**여야 한다.
- `pbr_sand_base_path`가 비어 있지 않으면 2m 타일링(`uv1_scale = Vector3(1, 1, 1)` on 2m tile quad) 2K PBR 머티리얼을 바인딩한다 (`metallic = 0.0`).
- 이동 비용 및 충돌은 일반 통로(`TILE_FLOOR`)와 동일하다.

### 5.2 아치형 천장 (`enable_arched_ceiling = true`일 때만 활성)
- `enable_arched_ceiling == false`인 기존 `dungeon` 층은 기존의 평면 `CeilingMesh` 코드를 100% 그대로 유지한다.
- `enable_arched_ceiling == true`인 경우:
  - 직선 통로(남북 또는 동서 양측이 막힌 타일): 횡단면 `x ∈ [-1, 1]`에서 `y(x) = 1.90 + 0.66 * sqrt(1.0 - x * x)`를 `16`분할하여 배럴 볼트 하단 메시를 생성하고, **호 길이(arc length)와 진행 방향 각각 `2.0m`마다 1회 반복**되도록 `ceiling` UV를 편다.
  - 교차부 및 홀 타일(양측 중 하나 이상이 열린 타일): 4방향 아치 중 가장 높은 면(`max(y_ns, y_ew)`)을 취해 틈 없이 접합하고, 교차부/홀에서는 `vault_rib` 배치를 생략한다.
  - 직선 통로에는 `vault_rib_stride = 2` (`4.0m` 간격)으로 아치 표면 아래에 `vault_rib.glb`를 배치하고 무줄눈 `trim` PBR (`1.5m` 반복)만 적용한다.

### 5.3 특수 벽면 `bank_grate.glb` 선택 & 비파괴 멀티서피스 PBR 바인딩
- `MapData`에 정적 헬퍼 `MapData.get_floor_wall_overrides(floor_id) -> Dictionary`를 추가한다 (`Vector3i(gx, gy, dir) -> "grate"` 형식, `dir`: `0=N, 1=E, 2=S, 3=W`).
- `DungeonEdgePlanner`는 해당 `(gx, gy, dir)`가 벽면이고 `wall_overrides`에 `"grate"`가 지정된 경우 별도 `grate_walls` 리스트로 분리(또는 전용 variant 인덱스 할당)하며, 통행 가능한 인접 셀 방향에는 절대 생성하지 않는다.
- `DungeonBuilder`는 `bank_grate.glb`의 각 서피스 머티리얼 이름을 검사해 **원본 GLB를 수정하지 않고** `mesh.duplicate()` + `surface_set_material()`로 바인딩한다:
  - 이름에 `iron` / `grate` / `bar` 포함 → `pbr_grate_base_path` (`forged_iron`, `0.8m` 반복, **`metallic = 0.64`**)
  - 이름에 `trim` / `frame` 포함 → `pbr_trim_base_path` (`trim`, `1.5m` 반복, `metallic = 0.0`)
  - 이름에 `glow` / `interior` / `cavity` 포함 → 원본 재질 보존
  - 그 외 기본 석재 벽 → `pbr_wall_rock_base_path` (`rock`, `metallic = 0.0`)
- `bank_a/b/c`, `corner_outer`, `vault_rib`, `DoorLintelMesh` 모두 `metallic = 0.0`이며, 회색 기본 재질로 출하하지 않는다.

### 5.4 `LanternLights` (횃불 모델 없이 광원 배치 + 입구 강조 광원)
- 현재 `dungeon_builder.gd`의 `if modular_cfg.lantern_lights_enabled and not modular_base_prop_meshes.is_empty():` 조건을 확장하여, `lantern_lights_enabled == true`이면 `modular_base_prop_meshes`가 비어 있을 때도 벽면 기반 배치를 수행한다 (기존 `dungeon` 층처럼 `edge_props`가 있으면 기존 로직 그대로 사용).
- `dungeon_arena` 배치 규칙:
  1. **모래 입구 강조 광원 2개 우선 배정**: `arena_sand` 영역으로 진입하는 열린 경계 `(9, 8)`의 좌우 벽(`x = 9*2.0 ± (1.0 - 0.32)`, `z = 8*2.0`, `y = 1.68m`)에 `#FFAE60`, `energy = 2.65`, `range = 4.2m`, `shadow_enabled = false`인 `OmniLight3D` 2개를 먼저 생성한다.
  2. **중앙 회랑 교대 배치**: 직선 통로 벽면에서 `0.32m` 안쪽, 높이 `y = 1.68m`에 `4.0m`(`2`타일) 간격으로 좌우 번갈아 `#FFAE60`, `energy = 2.15`, `range = 3.8m`, `shadow_enabled = false` 광원을 배치한다.
  3. 근접 중복 위치(`distance < 0.5m`)를 제거하고 **합계 `<= 24`개**로 제한한다.
  4. 층 이탈 시 `_clear_existing_meshes()`에서 `LanternLights` 노드와 참조를 완전 해제해 `ObjectDB` 누수 `0`을 보장한다.

---

## 6. `MapData`, `TownUI` & `Localization` (`Arena_GPT` 신규 던전)

### 6.1 `scripts/map_data.gd` — `ARENA_GPT_FLOOR = 4`
- 상수 추가: `const ARENA_GPT_FLOOR: int = 4`
- `FLOORS[4]` 정의:
  - `"dungeon_id": "arena_gpt"`
  - `"dungeon_name_key": "DUNGEON_ARENA_GPT_NAME"`
  - `"name_key": "DUNGEON_ARENA_GPT_F1_NAME"`
  - `"short_name": "F1"`
  - `"biome": "dungeon_arena"`
  - `"bgm_id": "bgm_dungeon_crypt_f1"`
  - `"start_pos": Vector2i(9, 17)`
  - `"start_facing": 0` (북향 `-Z`)
- **20×20 그리드 (0-indexed `(x, z)`, 외곽·미지정 셀은 모두 `1` 벽)**:
  - 통로: `x = 9`, `z = 8 .. 17` (**10셀**, `TILE_FLOOR = 0`)
  - 경기장 홀: `x = 6 .. 12`, `z = 2 .. 7` (**42셀**, `TILE_FLOOR = 0`)
  - `(9, 8)` ↔ `(9, 7)` 경계는 열린 아치 통로(`0` ↔ `0`, 문 없음)로 유지
  - 총 통행 셀 = **52셀**
- **`surface_tags`**: `x = 7 .. 11`, `z = 3 .. 6` (**20셀**)만 `"arena_sand"` 지정 (나머지 **32셀**은 일반 판석). `water`, `swamp`, `lava` 없음.
- **`wall_overrides`**:
  - `Vector3i(9, 11, 1): "grate"`, `Vector3i(9, 11, 3): "grate"`
  - `Vector3i(9, 13, 1): "grate"`, `Vector3i(9, 13, 3): "grate"`
  - `Vector3i(9, 15, 1): "grate"`, `Vector3i(9, 15, 3): "grate"`
  - 총 **6면**에 `bank_grate.glb` 배치.
- **`events`**:
  - 시작 타일 `Vector2i(9, 17)`에 마을 귀환용 `town_exit` 이벤트만 배치 (`"id": "arena_gpt_town_exit_01"`, `"type": "town_exit"`, `"trigger": "on_interact"`, `"once": false`, `"data": {"target_town_key": "TOWN_TREBOR_NAME"}`). `prop_scene`을 두지 않으므로 3D `EventProps` 노드는 생성되지 않는다.
- **`decor_props`**: `[]` (비움).

### 6.2 `scripts/town/town_ui.gd` & `data/localization/world_strings.csv`
- `data/localization/world_strings.csv`에 아래 2줄 추가 (총 `675`키):
  ```csv
  DUNGEON_ARENA_GPT_NAME,Arena_GPT,Arena_GPT
  DUNGEON_ARENA_GPT_F1_NAME,Arena_GPT (F1),Arena_GPT (F1)
  ```
- `scripts/town/town_ui.gd`:
  - `ScreenState.TOWN_WORLD_MAP`의 `_menu_entries`에 3번째 항목 추가:
    ```gdscript
    {"id": "depart_arena_gpt", "label": _format_depart_button_text("DUNGEON_ARENA_GPT_NAME"), "disabled": false},
    ```
  - 메뉴 확정 분기에 `"depart_arena_gpt": on_depart_arena_gpt_pressed()` 연결.
  - `func on_depart_arena_gpt_pressed() -> void: _depart_to_floor(MapData.ARENA_GPT_FLOOR)` 추가.
  - 스크롤바 추가 금지, `ko`↔`en` 0px 레이아웃 시프트 유지.

---

## 7. Headless 테스트 (`scripts/tests/test_runner.gd`)

신규 테스트 스위트(`BIOME-02 / Arena_GPT`)를 추가해 아래 항목을 모두 단언한다:
1. **바이옴·에셋 계약**: `BiomeConfig.has_biome("dungeon_arena")`, 설정값, 전용 GLB 6개 로드 및 UV·재질·치수, 18개 `Texture2D` 로드 및 `2048×2048` 크기, `bank_grate` 단철 서피스 `metallic ≈ 0.64`, `vault_rib`의 `trim` 바인딩 확인.
2. **맵·표면·철창 계약**: `MapData.ARENA_GPT_FLOOR == 4`, `dungeon_id == "arena_gpt"`, `MapData.get_dungeon_name(4) == "Arena_GPT"`, 통행 셀 `52`개, `arena_sand` `20`개(`ArenaSandFloorMesh` 존재, 이중 평면 0개), 일반 판석 `32`개, 철창 `6`면, `(9,8)`↔`(9,7)` 연결, 3D `EventProps` 0개 / `DecorProps` 0개 / `WaterFloorMesh == null` / `SwampFloorMesh == null`.
3. **환경·광원·누수 회귀**: 단일 `WorldEnvironment` (`background_canvas_max_layer == 2`), `LanternLights` `1..24`개 + 모두 `shadow_enabled == false` + 입구 강조 광원(`energy ≈ 2.65`, `range ≈ 4.2`) 존재 + `fog_depth_begin == 3.5` / `fog_depth_end == 16.0` / `fog_depth_curve == 1.25`. `dungeon(1)` → `arena_gpt(4)` → `forest(3)` → `arena_gpt(4)` 전환을 **3회** 반복하고 해제 프레임 후 이전 광원 잔존 `0` 및 `ObjectDB` 누수 `0` 확인.
4. **기존 바이옴 무회귀**:
   - `forest` (`floor_id = 3`): GLB `8`개, PBR 맵 `9`장, `1,867` 인스턴스, `builder_children == 11`, `DecorProps == null`, `SwampFloorMesh`, `1.8m` 트라이플래너 유지.
   - `dungeon` (`floor_id = 1–2`): GLB `14`개, PBR 맵 `12`장, `2.55m` 평면 천장, `DoorLintelMesh`, `LanternLights` `24`개, `WaterFloorMesh` 유지.
   - 기존 `122+ suites / 1210+ assertions` 및 `675`개 현지화 키 100% 통과.

---

## 8. 필수 검증 커맨드 및 완료 기록

프로젝트 루트에서 아래 순서대로 실행하고, **각 명령 직후 `$LASTEXITCODE`가 모두 `0`**인지 확인한다 (누수 경고 별도 검사).

```powershell
& "D:\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python-exit-code 1 --python tools/blender/build_dungeon_arena_structure.py
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon_arena
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome forest
godot --headless --path . --script res://scripts/tests/test_runner.gd
python tools/validate_localization.py
godot --headless --path . --script res://tools/profile_forest_regions.gd
```

### 시각 검수 및 문서 갱신
- 마을 → 월드맵 → **`Arena_GPT`** 진입 후 1인칭 시점으로 `(9, 15)`, `(9, 9)`, `(9, 6)`에서 벽 이음선, 벽 상하 방향(하단 습기/이끼), 아치 천장 틈, 철창 실루엣, 모래 경계, `(9, 17)` 마을 귀환을 점검한다.
- **`docs/BIOME_02_LOG.md`** 작성: 실제 변경 파일 목록, 배정 층(`floor_id = 4`), 각 검증 커맨드 종료 코드, 총 테스트 수(`suites / assertions`), 누수 여부, 시각 검수 결과, 미해결 사항 기록.
- **`docs/PROJECT_CONTEXT.md`** 갱신: `dungeon_arena` 바이옴, `Arena_GPT` (`floor_id = 4`), 신규 `BiomeConfig`/`MapData` 옵션, `675` 현지화 키, 최신 검증 기준선 반영.
