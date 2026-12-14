# SPEC-24: 숲 바이옴 2K PBR 재질 오버라이드, GLB 보호 파이프라인 및 바이옴별 태양 각도 데이터화

- **작성일**: 2026-12-14
- **대상 엔진 / 툴**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`, 단일 `WorldEnvironment` · `background_canvas_max_layer = 2`) · Blender 5.3.1
- **선행 완료 기준**: `SPEC-23` (`test_runner.gd` **94 suites / 1132 assertions**, `validate_localization.py` **660 keys**, `validate_3d_modules.gd` **8 modules OK**)
- **기준 테스트 자료**: `Forest_AB.zip` (`maps/` 2048² PBR 9장, `Forest_AB.gd`, `Implementation_KO.md`, `README_KO.md`)

---

## 1. 목표, 범위 및 명시적 비목표

### 1.1 구현 목표
`Forest_AB` 실험에서 검증된 **2K PBR 텍스처 3종(`bark`, `rock`, `floor` — Diffuse + OpenGL Normal + Roughness)**을 원본 `.glb` 파일을 변형하지 않는 **비파괴 공유 재질 오버라이드 구조**로 본편에 통합하고, `tools/build_3d_modules.ps1`에서 검증과 기본 모델 재생성을 분리해 교체된 GLB가 실수로 덮어쓰이지 않도록 보호한다. 동시에 태양 회전 각도(`sun_rotation_degrees`)를 `BiomeConfig` 데이터로 일반화하여 `forest` 바이옴에만 검증된 `-60°` 햇빛 각도를 적용한다.

### 1.2 포함 범위
1. **단일 표준 GLB 정합성 확보 & 2K PBR 텍스처 9장 배치**:
   - 임시 교체 테스트용 2×2 아틀라스 GLB(`Forest_Swap` `Emerald_` 버전)가 로컬에 남아 있는 경우 `SPEC-22/23` 단일 표준 8종 GLB 구조로 정리(이중 아틀라스 분기 제거).
   - `Forest_AB.zip/maps/`의 2048² 텍스처 9장을 `res://assets/textures/forest/pbr_2k/`에 배치(`bark_{diff,nor_gl,rough}.jpg`, `rock_{diff,nor_gl,rough}.jpg`, `floor_{diff,nor_gl,rough}.jpg`).
   - 3D 텍스처 임포트 시 밉맵(`mipmaps/generate = true`) 활성화 및 머티리얼 이방성 필터링(`TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC`) 적용.
2. **데이터 드리븐 2K PBR 재질 슬롯 (`BiomeConfig` + `AssetRegistry` + `DungeonBuilder`)**:
   - `BiomeConfig`에 바이옴별 선택적 PBR 재질 설정 필드 추가(`pbr_floor_base_path`, `pbr_wall_rock_base_path`, `pbr_tree_bark_base_path`, `pbr_normal_scale = 0.80`, `pbr_rock_triplanar_scale = 1.8`, `pbr_rock_triplanar_sharpness = 4.0`, `pbr_bark_uv_scale = Vector2(1.0, 2.2)`).
   - `AssetRegistry`에 `load_pbr_material(spec: Dictionary) -> StandardMaterial3D` 캐시 로더 추가 (Diffuse sRGB, OpenGL Normal `+Y` 선형, Roughness `TEXTURE_CHANNEL_RED` 선형, `metallic = 0.0`, 텍스처 미존재 시 경고 스팸 없이 `null` 안전 폴백).
   - `DungeonBuilder`가 `FloorMesh`(습지 `SwampFloorMesh` 제외), `ModularWalls`, `ModularCorners`, `ModularTrees`에 공유 2K `StandardMaterial3D`를 비파괴 적용(`MultiMeshInstance3D.material_override` 또는 원본 메시 복제 없는 표면 오버라이드). `ModularBankFoliage`, `FoliageMultiMesh`, `ModularEdgeProps`, `EventProps`는 고유 재질 보존.
3. **교체 GLB 보호 파이프라인 (`tools/build_3d_modules.ps1`)**:
   - 기본 실행(`tools/build_3d_modules.ps1`)은 **기존 `.glb` 파일을 일절 덮어쓰지 않고** 검증 전용(`Godot --import → validate_3d_modules.gd → test_runner.gd → validate_localization.py`)으로 동작하도록 변경.
   - 프로시저럴 기본 모델 재생성은 명시적 `-RebuildBase` 스위치를 지정했을 때만 실행, 외부 `tools/blender/raw/` 정규화는 `-NormalizeRaw` 스위치를 지정했을 때만 실행.
4. **바이옴별 태양 각도 데이터화 (`BiomeConfig` + `EnvironmentController`)**:
   - `BiomeConfig`에 `@export var sun_rotation_degrees: Vector3 = Vector3(-42.0, -32.0, 0.0)` 및 `@export var sun_shadow_max_distance: float = 0.0` (`0.0` = 엔진 기본값 유지) 추가.
   - `forest` 프리셋에만 `sun_rotation_degrees = Vector3(-60.0, -32.0, 0.0)` 적용하여 기존 704장 수관 카드가 통로 바닥에 자연스러운 나뭇잎 그림자를 드리우도록 개선 (`dungeon` 등 타 바이옴 무영향).
5. **헤드리스 자동 회귀 테스트 (`test_runner.gd` Suites 95~98) 추가**.

### 1.3 명시적 비목표 (Non-Goals — 본 스펙에서 절대 구현 금지)
- **`Forest_Swap` 2×2 `Emerald_` 아틀라스 사분면 UV 분할/리매핑(`_remap`) 이중 구조는 본편에 도입하지 않는다.**
- **특정 월드 좌표(`(3.48, 3.0, 3.47)`) 하드코딩 `SHADOWS_ONLY` 테스트 카드는 본편에 넣지 않는다.**
- **바이옴 일반화(의도적 레이어 생략 vs 폴백 분리) 및 실내외 공통 `EventProps` 분리**는 후속 **SPEC-25** 범위이며 본 스펙에서 구현하지 않는다.
- `DungeonPlacementResolver` / `overrides.json` 수동 개별 장식 편집 엔진은 구현하지 않는다.
- `PlayerController`, `AutomapUI`, `SaveManager`, UI 및 로컬라이제이션 CSV(`660 keys`), 단일 Autoload(`LocalizationManager`), 단일 `WorldEnvironment`(`background_canvas_max_layer = 2`), `use_pixel_filter = false`는 변경하지 않는다.

---

## 2. 파일 변경 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://assets/textures/forest/pbr_2k/*` | 신규 | `Forest_AB.zip/maps/`의 2048² 텍스처 9장 (`bark_{diff,nor_gl,rough}.jpg`, `rock_{diff,nor_gl,rough}.jpg`, `floor_{diff,nor_gl,rough}.jpg`) 배치 및 3D 밉맵 임포트 |
| `res://scripts/data/biome_config.gd` | 수정 | 2K PBR 재질 슬롯 필드(`pbr_floor_base_path`, `pbr_wall_rock_base_path`, `pbr_tree_bark_base_path`, `pbr_normal_scale`, `pbr_rock_triplanar_scale`, `pbr_rock_triplanar_sharpness`, `pbr_bark_uv_scale`) 및 바이옴별 태양 각도(`sun_rotation_degrees`, `sun_shadow_max_distance`) 추가; `forest`에 2K 경로 및 `sun_rotation_degrees = Vector3(-60, -32, 0)` 설정 |
| `res://scripts/core/asset_registry.gd` | 수정 | `load_pbr_material(config: Dictionary) -> StandardMaterial3D` 및 `_pbr_material_cache` 추가 (`clear_cache()` 연동, `.png`/`.jpg` 안전 탐색, 미존재 시 `null` 폴백) |
| `res://scripts/dungeon_builder.gd` | 수정 | `FloorMesh`(일반 바닥만, `SwampFloorMesh` 분리 유지), `ModularWalls`, `ModularCorners`, `ModularTrees`에 바이옴 2K PBR `StandardMaterial3D` 비파괴 적용 (원본 GLB/메시 무변경, `null` 시 기존 재질 폴백) |
| `res://scripts/environment_controller.gd` | 수정 | `BiomeConfig.sun_rotation_degrees` 및 선택적 `sun_shadow_max_distance`를 `DirectionalLight3D`에 적용 (`background_canvas_max_layer = 2` 및 단일 `WorldEnvironment` 엄격 보존) |
| `res://tools/build_3d_modules.ps1` | 수정 | 기본 모드를 **GLB 비파괴 검증 전용**으로 변경하고, `-RebuildBase` / `-NormalizeRaw` 명시적 스위치 분리로 교체 GLB 덮어쓰기 원천 차단 |
| `res://scripts/tests/test_runner.gd` | 수정 | SPEC-24 신규 헤드리스 테스트 스위트 4종(Suites 95~98) 추가 (기존 94 suites / 1132 assertions 회귀 유지) |
| `res://docs/SPEC_24_LOG.md` | 신규 | 구현 완료 후 Antigravity가 자동 작성하는 SPEC-24 구현 및 검증 로그 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | 구현 완료 후 Antigravity가 SPEC-24 마일스톤 및 최신 기준선으로 갱신 |

---

## 3. 2K PBR 재질 시스템 상세 설계

### 3.1 텍스처 배치 및 임포트 규칙
- 배치 경로: `res://assets/textures/forest/pbr_2k/`
  - 수피(Bark): `bark_diff.jpg`, `bark_nor_gl.jpg`, `bark_rough.jpg`
  - 암석·이끼 벽(Rock): `rock_diff.jpg`, `rock_nor_gl.jpg`, `rock_rough.jpg`
  - 일반 바닥(Floor): `floor_diff.jpg`, `floor_nor_gl.jpg`, `floor_rough.jpg`
- 임포트 확인: `godot --headless --path . --import` 후 `pbr_2k/*.jpg.import` 및 기존 `res://assets/textures/forest/floor.png.import`, `foliage.png.import`의 3D 텍스처 밉맵(`mipmaps/generate=true`) 상태를 확인한다(노멀/거칠기 맵은 `compress/normal_map` 및 선형 데이터 유지).

### 3.2 `AssetRegistry.load_pbr_material(config: Dictionary) -> StandardMaterial3D`
- `config` 필수/선택 키:
  - `base_path: String` (예: `"res://assets/textures/forest/pbr_2k/rock"` — 내부에서 `_diff`, `_nor_gl`, `_rough`에 `.png` → `.jpg` 순으로 `ResourceLoader.exists()` 탐색)
  - `normal_scale: float` (기본 `0.80`)
  - `triplanar: bool` (기본 `false`)
  - `triplanar_scale: float` (기본 `1.8` → `uv1_scale = Vector3.ONE / 1.8`)
  - `triplanar_sharpness: float` (기본 `4.0`)
  - `uv1_scale: Vector3` (기본 `Vector3.ONE`; `triplanar == false`일 때 적용)
  - `cull_mode: int` (기본 `BaseMaterial3D.CULL_DISABLED`)
- 머티리얼 생성 규칙 (`Forest_AB.gd` 검증 수치 계승):
  - `albedo_texture`: `<base_path>_diff.{png|jpg}` (미존재 시 `null` 반환하여 호출부 기존 재질 폴백)
  - `albedo_color = Color.WHITE`, `metallic = 0.0`
  - `texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC`
  - `texture_repeat = true`
  - `normal_texture`: `<base_path>_nor_gl.{png|jpg}` 존재 시 `normal_enabled = true`, `normal_scale = 0.80`
  - `roughness_texture`: `<base_path>_rough.{png|jpg}` 존재 시 `roughness = 1.0`, `roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED` (미존재 시 `roughness = 0.86`)
  - `triplanar == true` (`rock`): `uv1_triplanar = true`, `uv1_world_triplanar = true`, `uv1_scale = Vector3.ONE / triplanar_scale`, `uv1_triplanar_sharpness = triplanar_sharpness`
  - `triplanar == false` (`bark`/`floor`): `uv1_scale = config.uv1_scale` (`bark`는 `Vector3(1.0, 2.2, 1.0)`, `floor`는 `Vector3.ONE`)
- 동일한 `config` 키에 대해 `_pbr_material_cache`에서 단일 `StandardMaterial3D` 인스턴스를 공유한다.

### 3.3 `DungeonBuilder` 비파괴 재질 적용 범위

| 대상 레이어 | 적용 2K PBR 슬롯 | 투영 방식 | 폴백 동작 (`null` 시) |
| :--- | :--- | :--- | :--- |
| `FloorMesh` (일반 통로 바닥) | `pbr_floor_base_path` (`floor`) | 기존 바닥 UV (`1.0 × 1.0`) | 기존 `_create_surface_material()` 유지 |
| `SwampFloorMesh` (습지 바닥) | 미적용 (기존 습지 재질 분리 유지) | 기존 UV | 기존 습지 재질 유지 |
| `ModularWalls` (`bank_a/b/c`) | `pbr_wall_rock_base_path` (`rock`) | **월드 3축 투영 (Triplanar, `1.8m`, sharpness `4.0`)** | GLB 내장 재질 유지 |
| `ModularCorners` (`corner_outer`) | `pbr_wall_rock_base_path` (`rock`) | **월드 3축 투영 (Triplanar, `1.8m`, sharpness `4.0`)** | GLB 내장 재질 유지 |
| `ModularTrees` (`tree_a/b`) | `pbr_tree_bark_base_path` (`bark`) | 기존 UV (`uv1_scale = (1.0, 2.2, 1.0)`) | GLB 내장 재질 유지 |
| `ModularEdgeProps` / `ModularBankFoliage` / `FoliageMultiMesh` / `EventProps` | 미적용 (고유 재질 보존) | 기존 유지 | 기존 유지 |

- **원본 보호 원칙**: `MultiMeshInstance3D.material_override`를 사용하여 `AssetRegistry`가 캐시한 원본 `Mesh` 리소스와 디스크의 `.glb` 파일을 전혀 수정하지 않는다.

---

## 4. GLB 보호 파이프라인 (`tools/build_3d_modules.ps1`)

기존 `tools/build_3d_modules.ps1`는 기본 실행 시 `build_forest_modules.py`를 무조건 돌려 사용자 교체 GLB를 덮어쓰는 위험이 있었다. 이를 아래 CLI 계약으로 개편한다:

- **기본 실행 (`tools/build_3d_modules.ps1`) — 검증 전용 (GLB 무변경)**:
  1. `godot --headless --path . --import`
  2. `godot --headless --path . --script res://tools/validate_3d_modules.gd`
  3. `godot --headless --path . --script res://scripts/tests/test_runner.gd`
  4. `python tools/validate_localization.py`
- **`-RebuildBase` 스위치 명시 시**: 위 검증 전에 `build_forest_modules.py`를 실행해 기본 프로시저럴 8종 GLB를 재생성한다(실행 시 콘솔에 `[WARN] Rebuilding base procedural GLBs...` 안내 출력).
- **`-NormalizeRaw` 스위치 명시 시**: `tools/blender/normalize_raw_glb.py`를 실행해 `tools/blender/raw/*.glb`를 정규화 후 `assets/models/forest/`에 반영한다(`-RebuildBase`와 함께 주면 `RebuildBase → NormalizeRaw` 순으로 실행되어 `raw/` 교체본이 우선권 유지).

---

## 5. 바이옴별 태양 각도 데이터화 (`BiomeConfig` & `EnvironmentController`)

- `BiomeConfig` 추가 필드:
  - `@export var sun_rotation_degrees: Vector3 = Vector3(-42.0, -32.0, 0.0)`
  - `@export var sun_shadow_max_distance: float = 0.0` (`> 0.0`일 때만 `DirectionalLight3D.directional_shadow_max_distance` 덮어쓰기)
- `forest` 프리셋 설정:
  - `sun_rotation_degrees = Vector3(-60.0, -32.0, 0.0)` (`Forest_AB` 실험에서 직사광 도달률 `8.2% → 51.2%` 확보 + 기존 704장 수관 카드 그림자와 조합)
  - `sun_shadow_max_distance = 0.0` (기본 원거리 그림자 보존; 필요 시 인스펙터에서 18~100m 즉시 튜닝 가능)
- `EnvironmentController.apply_floor()`가 `biome.sun_rotation_degrees`를 `directional_light.rotation_degrees`에 적용한다. `dungeon` 등 야외 태양이 없는 바이옴에는 영향을 주지 않으며, `background_canvas_max_layer = 2`와 단일 `WorldEnvironment`를 엄격히 유지한다.

---

## 6. 수락 기준 및 자동화 검증

### 6.1 신규 헤드리스 테스트 스위트 (`res://scripts/tests/test_runner.gd`)
기존 **94 suites / 1132 assertions**에 아래 4개 스위트(Suites 95~98)를 추가한다.
1. **`test_spec24_pbr_2k_material_loader_and_fallback`**: `AssetRegistry.load_pbr_material()`이 `bark`/`rock`/`floor` 2K 텍스처 9장(Diffuse+Normal+Roughness)을 정상 로드하고(`albedo_texture` 크기 `2048×2048`, `normal_scale == 0.80`, `rock` `uv1_triplanar == true`, `bark` `uv1_scale.y == 2.2`, 캐시 동일 인스턴스 반환), 미존재 경로에 대해 `null` 안전 폴백함을 검증.
2. **`test_spec24_dungeon_builder_pbr_overrides_and_swamp_isolation`**: `floor_id = 3` 빌드 시 `FloorMesh`, `ModularWalls`, `ModularCorners`, `ModularTrees`에 2K PBR `material_override`가 적용되고 `SwampFloorMesh`·`EventProps`·`FoliageMultiMesh`는 덮어쓰이지 않으며, 원본 GLB 메시 서페이스 재질이 변형되지 않음을 검증.
3. **`test_spec24_environment_biome_sun_rotation_and_glow_preserved`**: `EnvironmentController.apply_floor(3)` 후 `directional_light.rotation_degrees`가 `Vector3(-60, -32, 0)`으로 적용되고, `floor_id = 1` 전환 시 실내 환경이 정상 복원되며 `background_canvas_max_layer == 2` 및 단일 `WorldEnvironment`가 유지됨을 검증.
4. **`test_spec24_roundtrip_pbr_cleanup_and_zero_leaks`**: `floor_id = 3 → 1 → 3` 왕복 빌드 시 2K PBR 재질 캐시와 노드 정리가 정상 동작하고 `ObjectDB` 누수가 `0`임을 검증.

### 6.2 필수 검증 명령 (전부 exit code `0` 필수)
```powershell
# (최초 1회: 로컬에 Forest_Swap 임시 GLB가 남아 있다면 표준 8종으로 정리)
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -RebuildBase

# 이후 기본 검증 전용 실행 (GLB 무변경 확인)
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1
godot --headless --path . --script res://tools/profile_forest_regions.gd
```

### 6.3 수동 확인 체크리스트 (에디터 실행 시)
- `(1, 1)` 동쪽, `(2, 1)` 동쪽, `(7, 3)` 동쪽:
  - 양옆 `bank_a/b/c`와 `corner_outer`의 둥근 윗면에서 UV 늘어짐 없이 2K 이끼 암반 텍스처(월드 3축 투영)가 선명하게 표시되는지 확인.
  - `tree_a/b` 줄기에서 2K 붓결 수피가 세로 `2.2` 반복으로 선명하게 보이고, 일반 바닥(`FloorMesh`)이 2K 흙·낙엽 텍스처로 교체되며 습지(`SwampFloorMesh`)와 자연스럽게 구분되는지 확인.
  - `-60°` 태양 각도에서 704장 수관 카드가 통로 바닥에 자연스러운 나뭇잎 그늘과 햇빛 얼룩을 만드는지 확인.
  - `floor_id = 3 ↔ 1` 왕복 및 전투 화면 진입 시 실내·UI Glow에 이상이 없는지 확인.

### 6.4 완료 보고 의무 (Antigravity 필수)
구현 및 위 검증 명령 통과 후, 반드시 아래 두 문서를 갱신한다:
1. `res://docs/SPEC_24_LOG.md` 신규 작성 (변경 파일 표, 2K PBR 9장 로드·임포트 검증 결과, `build_3d_modules.ps1` 비파괴 검증 결과, 자동화 테스트 결과, 수동 체크리스트 포함)
2. `res://docs/PROJECT_CONTEXT.md` 갱신 (`SPEC-24` 완료 마일스톤, `assets/textures/forest/pbr_2k/`·`load_pbr_material()` 경로 및 최신 스위트·검증 수량 반영)
