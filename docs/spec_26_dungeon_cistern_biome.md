# SPEC-26: 지하 저수조 바이옴(`dungeon`, B1F) JRPG 3D 모듈·2K PBR·조명 통합

- **작성일**: 2026-12-14
- **대상 엔진 / 툴**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`, 단일 `WorldEnvironment` · `background_canvas_max_layer = 2`) · Blender 5.3.1 (`D:\Blender Foundation\Blender 5.3\blender.exe`) · Python 3
- **선행 완료 기준**: `SPEC-25` (`test_runner.gd` **102 suites / 1155 assertions**, `validate_localization.py` **660 keys**, `--biome dungeon` CLI 준비 완료)
- **아트 디렉션**: 레퍼런스(`고요한 지하 저수조 탐험.png`)를 *세계수의 미궁* / *갈레리아의 지하미궁과 마녀의 여단* 스타일의 **단순화된 핸드페인팅 JRPG 구아슈 텍스처 + 따뜻한 호박색 랜턴 vs 차가운 청록 안개 대비**로 재해석

---

## 1. 목표, 범위 및 명시적 비목표

### 1.1 구현 목표
`SPEC-25`에서 일반화한 바이옴 파이프라인의 첫 번째 실전 적용으로, 실내 지하 던전(`dungeon`, `floor_id = 1` B1F)을 **레퍼런스 기반 JRPG 지하 저수조 기본 틀**(석조 벽 3변형·각진 코너 석주·벽걸이 호박색 랜턴·2K PBR 석조/판석 텍스처·청록 수로 바닥·따뜻한 횃불 vs 차가운 청록 안개 조명)로 업그레이드한다.

### 1.2 포함 범위
1. **2K PBR 맵 자동 생성 유틸리티 (`res://tools/generate_pbr_maps.py`)**:
   - `_diff.{png|jpg}` 기본색 원화 1장만 넣으면 `2048 × 2048` 리샘플 + 동일 UV 기준 OpenGL `+Y` 노멀맵(`_nor_gl.jpg`) + 거칠기맵(`_rough.jpg`)을 결정론적으로 생성하는 Python 스크립트(Pillow/NumPy 기반, 향후 모든 신규 바이옴에서 재사용).
   - `res://assets/textures/dungeon/pbr_2k/`에 `rock_{diff,nor_gl,rough}.jpg`, `floor_{diff,nor_gl,rough}.jpg` 2K PBR 6장을 준비(원화 미배치 시에도 기존 `assets/textures/` 기반 안전 폴백 동작).
2. **Blender 5.3 CLI 지하 저수조 5종 모듈 생성기 (`res://tools/blender/build_dungeon_modules.py`)**:
   - `tools/blender/common_rules.py`를 재사용해 실내 천장 높이(`2.20m`)에 맞춘 건축형 석조 모듈 5종을 `res://assets/models/dungeon/`에 생성:
     - `bank_a.glb`: 표준 석조 벽(`2.0 × 2.2m`) + 하단 주춧돌(Plinth) + 상단 아치형 코니스 몰딩 + 양 끝 얇은 필라스터 단면(3변형 양 끝 단면 100% 일치)
     - `bank_b.glb`: 중앙에 갈레리아풍 **원형 석조 부조(Medallion)** 음각이 들어간 변형 벽
     - `bank_c.glb`: 하단 습기·이끼 턱과 석재 요철 리듬 변형 벽
     - `corner_outer.glb`: 외각 모서리 직각 이음새를 마감하는 **각진 석조 기둥(Corner Pilaster, `2.20m`)**
     - `prop_lantern_a.glb`: 벽걸이 **주철 브래킷 + 따뜻한 호박색 발광(`Emission #ffaa44`) 유리 랜턴** (`Y = 1.30~1.72m` 벽면 부착, `-Z ≤ 0.28m`)
3. **벽면 프롭 부착 높이 설정 & `"water"` 바닥 표면 태그 지원 (`DungeonEdgePlanner` + `BiomeConfig` + `DungeonBuilder`)**:
   - `BiomeConfig`에 `modular_edge_prop_height_offset: float = 0.0` (`forest`는 `0.0` 바닥 유지, `dungeon`은 `1.42` 벽걸이 랜턴 높이) 및 `water_floor_color`/`water_floor_roughness` 추가.
   - `DungeonBuilder`가 `MapData.get_surface_tag(p, floor_id) == "water"`인 칸을 기본 `FloorMesh`에서 제외하고 별도 `WaterFloorMesh`(동일 평면 중복 0건, 청록 반사 `#2b8a8e`, `roughness = 0.12`)로 생성(기존 `SwampFloorMesh` 100% 유지).
   - `MapData` `floor_id = 1` 통로 일부(2~4칸)에 저수조 수로 확인용 샘플 `"water"` 태그 추가(이동 규칙·문·기존 이벤트 불변).
4. **`BiomeConfig` `dungeon` 프리셋 활성화 & `EnvironmentController` 청록 안개/호박색 횃불 대비**:
   - `dungeon`: `use_modular_edges = true`, `enable_modular_walls = true`, `enable_modular_corners = true`, `enable_modular_edge_props = true`, `enable_modular_trees = false`, `enable_procedural_tree_fallback = false`, `enable_procedural_canopy = false`, `modular_bank_foliage_enabled = false`.
   - `dungeon` 조명·안개: 따뜻한 호박색 `TorchLight`(`#ffba6b`), 차가운 청회색 환경광(`#2c4254`, 에너지 `0.42`), 청록 깊이 안개(`#1b3140`, `7.0~24.0m`), `SSAO` (`radius = 0.75`, `intensity = 1.45`).
   - `CeilingMesh`에도 `pbr_wall_rock_base_path` 2K 재질(또는 기존 천장 텍스처)을 공유 적용해 벽·기둥·천장 톤 통일.
5. **`tools/validate_3d_modules.gd` 실내 벽 높이(`2.2m`)·벽걸이 프롭(`prop_lantern*`) 검수 정합성 확보 & `tools/build_3d_modules.ps1 -Biome dungeon -RebuildBase` 연동**.
6. **헤드리스 자동 회귀 테스트 (`test_runner.gd` Suites 103~106) 추가**.

### 1.3 명시적 비목표 (Non-Goals — 본 스펙에서 절대 구현 금지)
- 레퍼런스의 **중앙 우물(Well), 나무 통·벤치·물병 세트, 천장 채광창**은 사용자 별도 배치용 `EventProps` 영역이며 본 스펙(기본 틀)에서 자동 생성하지 않는다.
- `floor_id = 3` (`forest`)의 8종 모듈, 2K PBR 9장, 1867 인스턴스 수량, `profile_forest_regions.gd` 결과는 일절 변경하지 않는다.
- `PlayerController`, `AutomapUI`, `SaveManager`, UI 및 로컬라이제이션 CSV(`660 keys`), 단일 Autoload(`LocalizationManager`), 단일 `WorldEnvironment`(`background_canvas_max_layer = 2`), `use_pixel_filter = false`는 변경하지 않는다.

---

## 2. 파일 변경 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://tools/generate_pbr_maps.py` | 신규 | 임의의 `_diff.{png|jpg}` 1장에서 2048² `_diff.jpg`, OpenGL `+Y` `_nor_gl.jpg`, `_rough.jpg`를 결정론적으로 생성하는 공용 PBR 변환 스크립트 |
| `res://tools/blender/build_dungeon_modules.py` | 신규 | Blender 5.3 CLI 지하 저수조 석조 모듈 5종(`bank_a/b/c`, `corner_outer`, `prop_lantern_a`) 생성 스크립트 |
| `res://assets/models/dungeon/*.glb` | 신규 | 생성된 지하 저수조 5종 GLB (`bank_a.glb`, `bank_b.glb`, `bank_c.glb`, `corner_outer.glb`, `prop_lantern_a.glb`) |
| `res://assets/textures/dungeon/pbr_2k/*` | 신규 | 2K PBR 석조/판석 텍스처 6장 (`rock_{diff,nor_gl,rough}.jpg`, `floor_{diff,nor_gl,rough}.jpg`) |
| `res://scripts/data/biome_config.gd` | 수정 | `modular_edge_prop_height_offset`, `water_floor_color`, `water_floor_roughness` 추가 및 `dungeon` 프리셋 모듈·2K PBR·조명/안개 활성화 (`forest` 무변경) |
| `res://scripts/systems/dungeon_edge_planner.gd` | 수정 | `edge_prop_height_offset: float = 0.0` 파라미터 지원 (벽걸이 랜턴 `Y` 높이 오프셋 결정론적 적용) |
| `res://scripts/map_data.gd` | 수정 | `floor_id = 1` 통로 일부(2~4칸)에 샘플 `"water"` `surface_tags` 추가 (기존 통행·문·이벤트 무변경) |
| `res://scripts/dungeon_builder.gd` | 수정 | `WaterFloorMesh` 비중복 분리(`"water"` 태그), 실내 `ModularWalls`/`ModularCorners`/`ModularEdgeProps` 생성(기존 `OutdoorProps` 또는 `BiomeProps` 정리 일관성 유지), `CeilingMesh` 2K PBR 선택 적용, 숲 폴백 0 누출 유지 |
| `res://scripts/environment_controller.gd` | 수정 | `dungeon` 프리셋의 청록 깊이 안개(`#1b3140`, `7~24m`), 호박색 `TorchLight`, 청회색 환경광, `SSAO` 반영 (`background_canvas_max_layer = 2` 엄격 보존) |
| `res://tools/validate_3d_modules.gd` | 수정 | 실내 2.2m 벽·코너 및 벽걸이 프롭(`prop_lantern*`, 높이 오프셋 고려 `box.size.y <= 1.2`) 검증 통과 보장 |
| `res://tools/build_3d_modules.ps1` | 수정 | `-Biome dungeon -RebuildBase` 시 `build_dungeon_modules.py` 호출 연동 (기본 Verify-Only GLB 보호 유지) |
| `res://scripts/tests/test_runner.gd` | 수정 | SPEC-26 신규 헤드리스 테스트 스위트 4종(Suites 103~106) 추가 (기존 102 suites / 1155 assertions 회귀 유지) |
| `res://docs/SPEC_26_LOG.md` | 신규 | 구현 완료 후 Antigravity가 자동 작성하는 SPEC-26 구현 및 검증 로그 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | 구현 완료 후 Antigravity가 SPEC-26 마일스톤 및 최신 기준선으로 갱신 |

---

## 3. 지하 저수조 5종 모듈 규격 (`build_dungeon_modules.py`)

| 파일명 | 배치 슬롯 | 치수·돌출 규격 (`validate_3d_modules.gd --biome dungeon` 통과 필수) | 형태 포인트 |
| :--- | :--- | :--- | :--- |
| `bank_a.glb` | `ModularWalls` (`V0`) | `size.x == 2.0 ± 0.002`, `size.y ≈ 2.26m` (`min_y = -0.06`, `max_y = 2.20`), `Y < 2.10m` `max_d ≤ 0.24m` | 하단 주춧돌 + 평탄 석벽 + 상단 아치형 코니스 + 양 끝 필라스터 단면 |
| `bank_b.glb` | `ModularWalls` (`V1`) | 위와 동일 (`bank_a`와 양 끝 단면 100% 일치) | 중앙 원형 석조 부조(Medallion) 릴리프 추가 |
| `bank_c.glb` | `ModularWalls` (`V2`) | 위와 동일 (`bank_a`와 양 끝 단면 100% 일치) | 하단 습기 턱·요철 석재 블록 강조 변형 |
| `corner_outer.glb` | `ModularCorners` | `size.x <= 0.85m`, `size.z <= 0.85m`, `size.y ≈ 2.26m`, `Y < 2.10m` `max_d < 0.36m` | 꺾이는 코너를 마감하는 각진 석조 기둥(주춧돌+주두 몰딩) |
| `prop_lantern_a.glb` | `ModularEdgeProps` | `size.x <= 0.45m`, `size.y <= 0.65m`, `size.z <= 0.32m` | 주철 벽 브래킷 + 따뜻한 호박색 발광(`Emission #ffaa44`, Strength `1.3`) 유리 랜턴 |

- **주의 (`bank_a/b/c` 높이)**: 실내는 천장(`Y = 2.20m`)이 있으므로 벽 상단이 정확히 `2.20m`에 맞닿아 천장 사이에 틈이 생기지 않게 한다. 상단 아치형 코니스 몰딩은 `Y = 1.92~2.20m` 구간에서 완만히 돌출하되 `-Z ≤ 0.24m`를 지켜 통로 시야를 확보한다.

---

## 4. 2K PBR 텍스처 파이프라인 (`tools/generate_pbr_maps.py`)

- 실행 예시:
  ```powershell
  python tools/generate_pbr_maps.py --input tools/pbr_source/dungeon --output assets/textures/dungeon/pbr_2k
  ```
- 입력 폴더의 `rock_diff.{png|jpg}`, `floor_diff.{png|jpg}`를 읽어:
  1. `2048 × 2048` LANCZOS 리샘플 후 `<name>_diff.jpg` (품질 92) 저장
  2. 루미넌스 + 멀티스케일 Sobel 필터로 **OpenGL `+Y` 노멀맵** `<name>_nor_gl.jpg` 생성 (`rock`은 깊이감 강하게, `floor`는 중간)
  3. 명도·채도·엣지 대비로 **단일 채널 거칠기맵** `<name>_rough.jpg` 생성 (`rock`은 매트 `0.78~0.94`, `floor`는 습기 판석 `0.38~0.68`)
- 사용자가 생성된 JRPG 원화(`rock_diff.png`, `floor_diff.png`)를 `tools/pbr_source/dungeon/`에 넣어 실행하면 즉시 6장 2K PBR이 완성되며, 원화가 아직 없는 초기 실행 시에도 기존 `assets/textures/`의 석조/바닥 텍스처로 안전하게 폴백 생성하거나 기존 재질을 유지할 수 있다.

---

## 5. 수락 기준 및 자동화 검증

### 5.1 신규 헤드리스 테스트 스위트 (`res://scripts/tests/test_runner.gd`)
기존 **102 suites / 1155 assertions**에 아래 4개 스위트(Suites 103~106)를 추가한다.
1. **`test_spec26_dungeon_5_modules_load_uv_and_materials`**: `res://assets/models/dungeon/`의 5종 GLB(`bank_a/b/c`, `corner_outer`, `prop_lantern_a`)가 모두 `AssetRegistry.load_static_module_mesh()`로 정상 로드되고 UV·재질 슬롯이 0 누락임을 검증.
2. **`test_spec26_dungeon_floor1_modular_build_and_zero_forest_leak`**: `floor_id = 1` (`dungeon`, `use_modular_edges = true`) 빌드 시 `ModularWalls`, `ModularCorners`, `ModularEdgeProps`(벽걸이 랜턴 `Y > 1.0m`)가 생성되고, 숲 요소(`TrunkMultiMesh`, `FoliageMultiMesh`, `ModularTrees`, `ModularBankFoliage`)가 **0개**이며 천장(`CeilingMesh`)과 문(`2.2m`)이 정상 보존됨을 검증.
3. **`test_spec26_dungeon_water_floor_partition_and_2k_pbr`**: `floor_id = 1`에서 `FloorMesh` + `WaterFloorMesh` 쿼드 합이 이동 가능 칸 수와 일치(동일 평면 중복 0건)하고, `res://assets/textures/dungeon/pbr_2k/` 2K PBR 재질이 `FloorMesh`·`ModularWalls`·`ModularCorners`에 비파괴 적용됨을 검증.
4. **`test_spec26_dungeon_forest_roundtrip_and_environment_contrast`**: `floor_id = 1 (dungeon) ↔ floor_id = 3 (forest)` 왕복 전환 시 노드/광원/`ObjectDB` 누수가 0이고, `forest`의 기존 1867 인스턴스와 `background_canvas_max_layer == 2`가 100% 보존됨을 검증.

### 5.2 필수 검증 명령 (전부 exit code `0` 필수)
```powershell
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon -RebuildBase
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome forest
godot --headless --path . --script res://tools/profile_forest_regions.gd
```

### 5.3 수동 확인 체크리스트 (에디터 실행 시)
- `B1F` (`floor_id = 1`) 진입:
  - 석조 벽 3변형(`bank_a/b/c` — 주춧돌·원형 부조·상단 아치 몰딩)과 각진 코너 석주(`corner_outer`)가 천장(`2.2m`)과 빈틈없이 맞물리는지 확인.
  - 벽걸이 호박색 랜턴(`prop_lantern_a`)이 통로 시야를 가리지 않고 따뜻한 발광 포인트를 만들며, 원거리 청록 안개(`#1b3140`)와 보색 대비를 이루는지 확인.
  - `"water"` 태그 구간이 청록빛 반사 바닥으로 자연스럽게 구분되고, `B1F ↔ 숲(Floor 3)` 왕복 시 서로의 프롭·조명·안개가 완벽히 전환되는지 확인.

### 5.4 완료 보고 의무 (Antigravity 필수)
구현 및 위 검증 명령 통과 후, 반드시 아래 두 문서를 갱신한다:
1. `res://docs/SPEC_26_LOG.md` 신규 작성 (변경 파일 표, 5종 석조 모듈 검수 표, 2K PBR 검증 결과, 자동화 검증 결과, 수동 체크리스트 포함)
2. `res://docs/PROJECT_CONTEXT.md` 갱신 (`SPEC-26` 완료 마일스톤, `build_dungeon_modules.py`·`generate_pbr_maps.py`·`assets/models/dungeon/`·`assets/textures/dungeon/pbr_2k/` 및 최신 스위트·검증 수량 반영)
