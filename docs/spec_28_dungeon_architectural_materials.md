# SPEC-28: 바이옴별 건축 재질 전략 일반화 — 수직 웨더링 벽·전용 천장·석재 트림 3-재질 분리

- **작성일**: 2026-12-14
- **대상 엔진 / 툴**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`, 단일 `WorldEnvironment` · `background_canvas_max_layer = 2`) · Blender 5.3.1 (`D:\Blender Foundation\Blender 5.3\blender.exe`) · Python 3
- **선행 완료 기준**: `SPEC-27` (`test_runner.gd` **110 suites / 1173 assertions**, `validate_localization.py` **660 keys**, `validate_3d_modules.gd` 숲 8종 + 던전 6종 OK)
- **핵심 배경**: `SPEC-27`에서 청록 안개·랜턴 국소 조명 대비는 확보되었으나, 자연 지형(`forest`)용 **단일 벽돌 World Triplanar**를 실내 건축(`dungeon`)의 벽·천장·코너 기둥·아치 리브·원형 부조에 일괄 적용하면서 (1) 벽의 수직 방향성(하단 습기·이끼·오염, 상단 음영)이 사라지고, (2) 천장이 벽과 동일한 벽돌로 덮이며, (3) 기둥·아치·부조의 3D 입체감이 벽돌 무늬에 묻히는 문제가 발생했다. 본 스펙은 **바이옴의 아트 컨셉에 따라 재질 매핑 전략을 `BiomeConfig`에서 개별 선택**할 수 있게 일반화하고, `dungeon`에 **3-재질 분리(수직 웨더링 `wall` + 전용 `ceiling` + 깎은 석재 `trim`)**를 적용한다.

## 1. 목표, 범위 및 명시적 비목표

### 1.1 구현 목표
1. **바이옴별 재질 매핑 전략 데이터화 (`BiomeConfig` + `AssetRegistry`)**:
   - `BiomeConfig`에 아래 3개 필드를 추가해 각 바이옴이 아트 컨셉(자연 지형 vs 실내 건축 vs 혼합형)에 맞게 자유롭게 조합할 수 있게 한다:
     - `pbr_wall_use_triplanar: bool = true` (`forest = true` 유기적 자연 지형 유지, `dungeon = false` 수직 `0..1` 웨더링 벽 UV 사용)
     - `pbr_ceiling_base_path: String = ""` (비어 있으면 기존 `pbr_wall_rock_base_path`/레거시 폴백, `dungeon`은 `"res://assets/textures/dungeon/pbr_2k/ceiling"`)
     - `pbr_trim_base_path: String = ""` (비어 있으면 `pbr_wall_rock_base_path` 폴백, `dungeon`은 `"res://assets/textures/dungeon/pbr_2k/trim"`)
   - `AssetRegistry.load_pbr_material()`에 `use_triplanar: bool = true` 옵션을 지원해, `false`일 때 `uv1_triplanar = false`, `uv1_world_triplanar = false`, `uv1_scale = Vector3(1, 1, 1)`로 표준 UV를 그대로 사용한다.
2. **지하 저수조 6종 모듈의 수직 UV 정렬 및 부조 트림 슬롯 분리 (`build_dungeon_modules.py`)**:
   - `bank_a/b/c.glb`의 벽면 주 서페이스(Surface 0)가 **수평 `U ∈ [0, 1]`(`X = -1..+1`), 수직 `V ∈ [0, 1]`(`Y = 0.0..2.55m`)**으로 정확히 1:1 매핑되게 UV를 정렬해, 2K 벽 텍스처의 하단 습기·이끼 → 중단 석벽 → 상단 코니스 음영이 모든 벽에 일관되게 안착하게 한다.
   - `bank_b.glb`의 중앙 원형 부조(Medallion) 및 하단 주춧돌/상단 코니스 트림부를 **별도 2번 재질 슬롯(Surface 1, `trim`)**으로 분리해, 벽돌 무늬가 부조 위를 덮어 얼룩처럼 보이는 현상을 원천 해소한다.
   - `corner_outer.glb`, `vault_rib.glb`는 `trim` 재질을 적용받도록 구성해 벽돌 배경에서 코너 석주와 천장 아치 리브가 또렷하게 도드라지게 한다.
3. **`DungeonBuilder` 3-재질 비파괴 적용 (`wall` / `ceiling` / `trim`)**:
   - `ModularWalls`: `mesh` 서페이스별 비파괴 재질 적용(Surface 0 → `wall` 2K PBR, Surface 1 존재 시 → `trim` 2K PBR; `MultiMeshInstance3D.material_override`로 단일 덮어쓰기하는 대신 `mesh.duplicate()`의 `surface_set_material(idx, mat)` 또는 슬롯별 분기 적용으로 원형 부조와 벽돌이 각자 고유 재질을 유지).
   - `ModularCorners`, `ModularVaultRibs`, `DoorLintelMesh`: `trim` 2K PBR 적용(`pbr_trim_base_path` 미설정 시 `wall` 폴백).
   - `CeilingMesh`: `ceiling` 2K PBR 적용(`use_triplanar = false`, 타일 1칸 `2.0 × 2.0m`당 `0..1` UV 1패널 매핑으로 교차 리브 천장 패턴 선명화).
4. **`tools/generate_pbr_maps.py` 확장 (`ceiling`, `trim` 프리셋 추가)**:
   - 향후 모든 실내 바이옴에서 `rock`/`floor`/`ceiling`/`trim` 4종을 한 번에 변환할 수 있도록 `SLOT_PRESETS`에 `ceiling`(normal `1.8`, rough `0.78~0.94`)과 `trim`(normal `1.4`, rough `0.62~0.82`)을 추가한다.

### 1.2 명시적 비목표 (Non-Goals — 본 스펙에서 절대 구현 금지)
- `SPEC-27`에서 검증된 조명·안개·`LanternLights`(24개)·`WaterFloorMesh`·`indoor_ceiling_height = 2.55m` 수치는 변경하지 않는다.
- `floor_id = 3` (`forest`)의 8종 모듈, 2K PBR 9장, `pbr_wall_use_triplanar = true`, `1,867` 인스턴스, `profile_forest_regions.gd` 결과는 일절 변경하지 않는다.
- `PlayerController`, `AutomapUI`, `SaveManager`, UI/로컬라이제이션 CSV(`660 keys`), 단일 Autoload(`LocalizationManager`), 단일 `WorldEnvironment`(`background_canvas_max_layer = 2`), `use_pixel_filter = false`, 기본 Verify-Only GLB 보호 정책은 변경하지 않는다.

## 2. 파일 변경 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/biome_config.gd` | 수정 | `pbr_wall_use_triplanar: bool = true`, `pbr_ceiling_base_path: String = ""`, `pbr_trim_base_path: String = ""` 추가 및 `dungeon` 프리셋 설정 (`forest`는 `triplanar=true`, 신규 경로 빈 문자열로 100% 회귀 유지) |
| `res://scripts/core/asset_registry.gd` | 수정 | `load_pbr_material()`에 `use_triplanar: bool = true` 옵션 추가 (`false` 시 표준 `UV1` 1:1 매핑, `true` 시 기존 World Triplanar 유지) |
| `res://tools/blender/build_dungeon_modules.py` | 수정 | `bank_a/b/c` 벽면 수직 `0..1` UV 정렬, `bank_b` 원형 부조(및 트림부)를 Surface 1(`trim`) 재질 슬롯으로 분리, `corner_outer`/`vault_rib` UV 정리 |
| `res://assets/models/dungeon/*.glb` | 갱신 | `bank_a/b/c.glb`, `corner_outer.glb`, `vault_rib.glb` 재생성 (`prop_lantern_a.glb` 유지, 총 6종) |
| `res://assets/textures/dungeon/pbr_2k/*` | 갱신/추가 | 사용자 제공 `Dungeon_Cistern_Arch_2K_PBR_v3.zip`의 `rock_{diff,nor_gl,rough}.jpg` (수직 웨더링 벽), `ceiling_{diff,nor_gl,rough}.jpg` (전용 천장), `trim_{diff,nor_gl,rough}.jpg` (석재 트림) 배치 (기존 `floor_*` 3장 유지, 총 12장) |
| `res://scripts/dungeon_builder.gd` | 수정 | `ModularWalls` 서페이스별(`0: wall`, `1: trim`) 비파괴 재질 적용(메시 복제본 서페이스 오버라이드, 원본 GLB 무변경), `ModularCorners`/`ModularVaultRibs`/`DoorLintelMesh`에 `trim` PBR 적용, `CeilingMesh`에 `ceiling` PBR(`use_triplanar = false`) 적용 |
| `res://tools/generate_pbr_maps.py` | 수정 | `SLOT_PRESETS`에 `ceiling`, `trim` 프리셋 추가 |
| `res://tools/validate_3d_modules.gd` | 확인/수정 | `bank_b.glb` 다중 서페이스(2 슬롯) UV+재질 정상 통과 확인 |
| `res://scripts/tests/test_runner.gd` | 수정 | SPEC-28 신규 헤드리스 테스트 스위트 4종(Suites 111~114) 추가 (기존 110 suites / 1173 assertions 회귀 유지) |
| `res://docs/SPEC_28_LOG.md` | 신규 | 구현 완료 후 Antigravity가 자동 작성하는 SPEC-28 구현 및 검증 로그 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | 구현 완료 후 Antigravity가 SPEC-28 마일스톤 및 최신 기준선으로 갱신 |

## 3. 바이옴별 재질 전략 매트릭스 (`BiomeConfig`)

| 바이옴 유형 예시 | `pbr_wall_use_triplanar` | `pbr_wall_rock_base_path` | `pbr_ceiling_base_path` | `pbr_trim_base_path` |
| :--- | :---: | :--- | :--- | :--- |
| **자연 지형 (`forest`, 동굴 등)** | `true` (`1.8m`) | `forest/pbr_2k/rock` | `""` (하늘/수관) | `""` (`rock` 공유) |
| **실내 건축 (`dungeon` 저수조 등)** | **`false`** (`UV 0..1`) | `dungeon/pbr_2k/rock` (수직 웨더링) | **`dungeon/pbr_2k/ceiling`** | **`dungeon/pbr_2k/trim`** |
| **혼합형 (향후 수몰 동굴 유적 등)** | 선택 가능 | 동굴 암벽 또는 석벽 | 선택(빈 문자열 시 벽 공유) | 유적 기둥·아치만 `trim` 지정 |

## 4. 수직 UV 및 다중 서페이스 계약

1. **`bank_a/b/c.glb` 벽면 UV (`build_dungeon_modules.py`)**:
   - 벽체 주 서페이스(Surface 0)의 모든 버텍스 `(x, y, z)`에 대해 `u = (x + 1.0) / 2.0`, `v = clamp(y / 2.55, 0.0, 1.0)` (Godot UV V=0 상단 / V=1 하단 좌표계에 맞춰 Blender UV `v_blender = clamp(y / 2.55, 0.0, 1.0)` 적용 시 하단 이끼·습기가 바닥 `Y = 0`에, 상단 코니스 음영이 천장 `Y = 2.55`에 정확히 위치함을 시각·수치 검증).
   - `bank_b.glb`의 중앙 원형 부조(Medallion)는 Surface 1(`Mat_Cistern_Trim`)에 할당한다.
2. **`DungeonBuilder` 비파괴 서페이스 매핑**:
   - `MultiMeshInstance3D`에 `material_override`를 통째로 걸면 `bank_b.glb`의 Surface 0과 Surface 1이 모두 `wall`로 덮여버린다.
   - 따라서 `mesh.get_surface_count() > 1`이고 `trim_mat != null`인 모듈은 `var styled_mesh := mesh.duplicate()` 후 `styled_mesh.surface_set_material(0, wall_mat)`, `styled_mesh.surface_set_material(1, trim_mat)`을 적용해 `MultiMesh.mesh`에 할당한다(원본 리소스 및 `.glb` 파일은 일절 수정하지 않음).
3. **`CeilingMesh` UV 매핑**:
   - 각 이동 가능 칸(`2.0 × 2.0m`)의 천장 쿼드 4개 정점에 `UV (0,0), (1,0), (1,1), (0,1)`을 부여해 `ceiling_diff.jpg` 교차 리브 볼트 패턴이 타일 경계에 정확히 1:1로 맞물리게 한다.

## 5. 수락 기준 및 자동화 검증

### 5.1 신규 헤드리스 테스트 스위트 (`res://scripts/tests/test_runner.gd`)
기존 **110 suites / 1173 assertions**에 아래 4개 스위트(Suites 111~114)를 추가한다.
1. **`test_spec28_biome_material_strategy_config_and_fallback`**: `dungeon`이 `pbr_wall_use_triplanar == false`, `pbr_ceiling_base_path`, `pbr_trim_base_path`를 가지며, `forest`는 `pbr_wall_use_triplanar == true` 및 빈 문자열 폴백을 유지함을 검증.
2. **`test_spec28_pbr_triplanar_toggle_and_12_dungeon_maps_load`**: `AssetRegistry.load_pbr_material()`에서 `use_triplanar = false` 시 `uv1_triplanar == false` / `uv1_world_triplanar == false`가 적용되고, `dungeon/pbr_2k/`의 `rock`·`floor`·`ceiling`·`trim` 4세트(12장)가 모두 정상 로드됨을 검증.
3. **`test_spec28_dungeon_3_material_split_wall_ceiling_trim`**: `floor_id = 1` 빌드 시 `CeilingMesh`가 `ceiling` 재질을, `ModularCorners`·`ModularVaultRibs`·`DoorLintelMesh`가 `trim` 재질을, `bank_b.glb`가 2개 서페이스(`wall` + `trim`)를 각각 비파괴 적용받음을 검증.
4. **`test_spec28_dungeon_forest_roundtrip_and_zero_regression`**: `Floor 1 ↔ Floor 3` 3회 왕복 시 `ObjectDB` 누수 `0`건이며, `forest`의 `1,867` 인스턴스·`pbr_wall_use_triplanar == true`·`background_canvas_max_layer == 2`가 100% 보존됨을 검증.

### 5.2 필수 검증 명령 (전부 exit code `0` 필수)
```powershell
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon -RebuildBase
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome forest
godot --headless --path . --script res://scripts/tests/test_runner.gd
python tools/validate_localization.py
godot --headless --path . --script res://tools/profile_forest_regions.gd
```

### 5.3 완료 보고 의무 (Antigravity 필수)
구현 및 위 검증 명령 통과 후, 반드시 아래 두 문서를 갱신한다:
1. `res://docs/SPEC_28_LOG.md` 신규 작성 (변경 파일 표, 6종 던전 모듈 검수 표 — `bank_b` 2서페이스 포함, 12장 2K PBR 검증, 자동화 검증 결과, 수동 체크리스트 포함)
2. `res://docs/PROJECT_CONTEXT.md` 갱신 (`SPEC-28` 완료 마일스톤, 바이옴별 재질 전략 및 `wall`/`ceiling`/`trim`/`floor` 4종 PBR 파이프라인, 최신 스위트·검증 수량 반영)
