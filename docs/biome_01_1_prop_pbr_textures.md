# BIOME-01.1: `EventProps` & `DecorProps` 비파괴 2K PBR 텍스처 매핑 패치

## 1. 목표, 범위 및 선행 조건

### 1.1 구현 목표
`BIOME-01`에서 생성한 지하 저수조(`dungeon`) 8종 프롭 GLB의 단색(`Principled BSDF` 솔리드 컬러) 외관을 해결하기 위해, **원본 GLB 파일을 수정하지 않고** Godot 런타임(`DungeonBuilder`)에서 재질 슬롯별 **비파괴 2K PBR 텍스처 매핑**을 자동 적용한다.

- **석재 계열** (비석, 벽면 문장 릴리프, 회복 샘 수반, 석조 항아리 등): 기존 `res://assets/textures/dungeon/pbr_2k/trim` 2K PBR을 공유해 주변 기둥·아치 리브와 질감·톤을 100% 통일한다.
- **목재·금속·도기 계열** (보물상자 목재, 철/청동 띠·자물쇠, 도기 항아리): 사용자가 배치한 `res://assets/textures/props/pbr_2k/`의 2K JRPG 과슈 PBR 3세트(`wood`, `metal`, `terracotta`)를 적용한다.

### 1.2 선행 조건 (사용자 배치 파일)
Antigravity 실행 전, 전달된 `props_pbr_2k.zip`의 9개 파일을 `res://assets/textures/props/pbr_2k/`에 배치한다.
- `wood_diff.jpg`, `wood_nor_gl.jpg`, `wood_rough.jpg`
- `metal_diff.jpg`, `metal_nor_gl.jpg`, `metal_rough.jpg`
- `terracotta_diff.jpg`, `terracotta_nor_gl.jpg`, `terracotta_rough.jpg`

### 1.3 명시적 비목표 (Non-Goals)
- **원본 `.glb` 재빌드·덮어쓰기 금지**: `assets/models/dungeon/`의 14종 GLB와 `assets/models/forest/`의 8종 GLB는 수정하지 않는다(SHA-256 100% 불변).
- **수면·발광·어두운 내부 공동 재질 덮어쓰기 금지**: 회복 샘의 청록 발광 수면(`water`)이나 열린 상자 내부 어두운 공동(`interior`/`dark`/`cavity`) 등 특수 재질은 원본 `StandardMaterial3D`를 유지한다.
- **기존 `forest` 3층 회귀 금지**: `event_flower.glb` 및 `forest` 8종 모듈은 건드리지 않는다.

---

## 2. 파일 변경 목록

| 경로 | 구분 | 역할 |
| :--- | :---: | :--- |
| `res://assets/textures/props/pbr_2k/*.jpg` | 사용자 배치 | 목재(`wood`), 철/청동(`metal`), 도기(`terracotta`) 2K PBR 맵 9장 (`_diff`, `_nor_gl`, `_rough`) |
| `res://scripts/dungeon_builder.gd` | 수정 | `EventProps`·`DecorProps` 인스턴스화 직후 재질명 기반 비파괴 2K PBR 서페이스 오버라이드(`_apply_prop_pbr_overrides`) 적용 및 캐시 관리 |
| `res://tools/generate_pbr_maps.py` | 수정 | `SLOT_PRESETS`에 `wood`, `metal`, `terracotta` 3종 프리셋 등록 (추후 재생성 일관성 유지) |
| `res://scripts/tests/test_runner.gd` | 수정 | `BIOME-01.1` 테스트 스위트 추가 (8종 프롭 PBR 텍스처 바인딩, 수면 발광 보존, 미존재 텍스처 안전 폴백, 0 누수 검증) |
| `res://docs/BIOME_01_1_LOG.md` | **신규** | Antigravity 패치 구현 보고서 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `BIOME-01.1` 프롭 2K PBR 파이프라인 및 최신 테스트 수 갱신 |

---

## 3. 비파괴 2K PBR 매핑 규칙 (`scripts/dungeon_builder.gd`)

### 3.1 재질 슬롯 매칭 테이블
`DungeonBuilder`는 `_populate_event_prop_holder()` 및 `_build_decor_props()`에서 `PackedScene.instantiate()` 직후 자식 `MeshInstance3D`를 재귀 순회하여 각 서페이스의 원본 재질 이름(`mat.resource_name.to_lower()`)과 `build_biome01_props.py`가 부여한 재질명을 검사해 아래 PBR 세트를 `set_surface_override_material(surf_idx, pbr_mat)`으로 비파괴 적용한다.

| 재질명 키워드 (소문자 부분 일치) | 적용 PBR 베이스 경로 | 재질 파라미터 보정 |
| :--- | :--- | :--- |
| `water`, `glow`, `emissive`, `interior`, `cavity`, `shadow` | **(덮어쓰지 않음 — 원본 유지)** | 수면 발광(`emission`) 및 상자 내부 음영 보존 |
| `wood`, `plank`, `oak`, `timber` | `res://assets/textures/props/pbr_2k/wood` | `roughness = 1.0`, `metallic = 0.0`, `uv1_scale = Vector3(1.5, 1.5, 1.5)` |
| `iron`, `metal`, `bronze`, `brass`, `lock`, `band`, `chain`, `steel` | `res://assets/textures/props/pbr_2k/metal` | `roughness = 1.0`, `metallic = 0.45`, `uv1_scale = Vector3(1.5, 1.5, 1.5)` |
| `clay`, `terracotta`, `ceramic`, `pottery`, `urn` | `res://assets/textures/props/pbr_2k/terracotta` | `roughness = 1.0`, `metallic = 0.0`, `uv1_scale = Vector3(1.5, 1.5, 1.5)` |
| `stone`, `rock`, `plaque`, `tablet`, `basin`, `medallion`, `relief`, `carved`, `marble`, `trim`, `dry` | 현재 바이옴의 `pbr_trim_base_path` (기본 `res://assets/textures/dungeon/pbr_2k/trim`) | `roughness = 1.0`, `metallic = 0.0`, `uv1_scale = Vector3(1.2, 1.2, 1.2)` |

### 3.2 구현 세부 규칙
1. **원본 틴트(색조) 조화**: 원본 `StandardMaterial3D`에 밝기·색조 차이(예: 비석 본체 vs 음각 패널, 큰 항아리 vs 작은 항아리)가 있는 경우, 오버라이드 `StandardMaterial3D.albedo_color`에 원본 색상의 명도 비율을 부드럽게 반영(`Color(0.85..1.05)` 범위 클램프)해 입체감과 파트 구분을 살린다.
2. **텍스처 필터링**: 모든 PBR 머티리얼은 프로젝트 표준(`TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC`, `normal_enabled = true`, `normal_scale = 1.0`)을 따른다.
3. **안전 폴백**: `AssetRegistry.load_pbr_material()`이 `null`을 반환하거나 텍스처 파일이 없는 경우 에러 없이 원본 GLB 재질을 그대로 유지한다.
4. **바이옴 스코프 안전성**: `forest`의 `event_flower.glb`처럼 자체 임베디드 텍스처(`albedo_texture != null`)를 이미 가진 서페이스는 덮어쓰지 않고 건너뛴다. 즉, **`orig_mat.albedo_texture == null`인 단색 서페이스에만** 비파괴 PBR 오버라이드를 적용한다.
5. **메모리·누수 방지**: 생성된 PBR 머티리얼은 `DungeonBuilder`의 경량 캐시 딕셔너리(`_prop_pbr_cache`)에서 재사용하고 `clear_dungeon()` 시 정리하여 `ObjectDB` 누수 `0`을 보장한다.

---

## 4. `tools/generate_pbr_maps.py` 프리셋 동기화

`SLOT_PRESETS`에 아래 3종을 추가한다.
- `"wood"`: `normal_strength = 3.2`, `rough_min = 0.68`, `rough_max = 0.88`
- `"metal"`: `normal_strength = 3.6`, `rough_min = 0.34`, `rough_max = 0.62`
- `"terracotta"`: `normal_strength = 2.6`, `rough_min = 0.72`, `rough_max = 0.90`

---

## 5. 수락 기준 및 자동화 검증

### 5.1 신규 헤드리스 테스트 스위트 (`res://scripts/tests/test_runner.gd`)
1. `res://assets/textures/props/pbr_2k/` 9종 텍스처(`wood`, `metal`, `terracotta` × `_diff`/`_nor_gl`/`_rough`)가 `AssetRegistry.load_pbr_material()`로 정상 로드됨을 확인.
2. Floor 1 & Floor 2 빌드 후 `EventProps`(비석, 상자 닫힘/열림, 회복 샘 활성/고갈, 잠긴 문 봉인) 및 `DecorProps`(벽면 문장, 코너 항아리)의 단색 서페이스에 `albedo_texture != null` 및 `normal_texture != null`이 비파괴 오버라이드됨을 확인.
3. 회복 샘 수면(`water`) 서페이스의 `emission_enabled == true` 보존 및 Floor 3 `event_flower.glb`(자체 텍스처 보유) 무덮어쓰기 검증.
4. Floor 1 ↔ 2 ↔ 3 왕복 시 `ObjectDB` 누수 `0` 확인.

### 5.2 필수 검증 명령 (전부 exit code `0` 필수)
```powershell
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome forest
godot --headless --path . --script res://scripts/tests/test_runner.gd
python tools/validate_localization.py
godot --headless --path . --script res://tools/profile_forest_regions.gd
```

### 5.3 완료 보고 의무 (Antigravity 필수)
- 구현 및 검증 통과 후 `res://docs/BIOME_01_1_LOG.md`를 작성하고 `res://docs/PROJECT_CONTEXT.md`에 반영한다.
