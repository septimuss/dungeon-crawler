# SPEC-23: 숲 바이옴(Floor 3) 비주얼 폴리싱 및 Forward+ 라이팅·구역 최적화 (Phase 4)

- **작성일**: 2026-12-12
- **대상 엔진 / 툴**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`) · Blender 5.3 (`D:\Blender Foundation\Blender 5.3\blender.exe`)
- **선행 완료 기준**: `SPEC-22` (`test_runner.gd` **90 suites / 1120 assertions**, `validate_localization.py` **660 keys**, `validate_3d_modules.gd` **8 modules OK**)
- **기준 설계 문서**: `Forest_Polygon_Pipeline.md` (4장·6장), `SPEC_22_LOG.md`, 에디터 실측 비교 스크린샷

---

## 1. 목표, 범위 및 명시적 비목표

### 1.1 구현 목표
`SPEC-22` 에디터 실행 결과에서 확인된 4가지 비주얼 개선 포인트(상단 수관 밀도 저하, 벽 윗선 둥근 튜브감, 발광 종꽃 화이트아웃 + 바닥 초록 임시 마커 잔존, 균일한 밝기)를 일괄 폴리싱하고, `Forest_Polygon_Pipeline.md` Phase 4의 **Forward+ SSAO·그림자 대비 튜닝 및 구역 크기(4×4 / 5×5 / 층 전체) 프로파일링**을 완료한다.

### 1.2 포함 범위 (Phase 4)
1. **상단 수관(Canopy) 울창함 복원 & 숲 터널 아치 보강**:
   - `BiomeConfig`에 수관 카드 수·스케일·통로 안쪽 걸침 오프셋 파라미터 추가(`modular_canopy_cards_per_tree = 8`, `modular_canopy_scale_multiplier = 1.45`, `modular_canopy_corridor_inward_offset = 0.45`, `modular_canopy_height_offset = 2.85`).
   - `DungeonBuilder._build_procedural_canopy_for_trees()`가 `plan.trees`(88그루) 기준으로 `88 × 8 = 704`장의 풍성한 아치형 잎 카드를 생성하되, 모든 카드 중심 높이를 `2.45m+`(하단 여유 `> 2.30m`)로 유지해 시야(`1.144m`)를 가리지 않고 울창한 숲 터널을 형성.
2. **벽 윗선·밑동 알파 컷아웃 덤불/풀 레이어(`ModularBankFoliage`) 추가**:
   - `bank_a/b/c`의 둥근 윗면 실루엣을 자연스럽게 깨기 위해, 기존 숲 수관/덤불 알파 컷아웃 텍스처를 재사용한 경량 `MultiMeshInstance3D` 레이어(`OutdoorProps/ModularBankFoliage`)를 벽 윗선(`Y ≈ 1.48~1.72m`)과 밑동(`Y ≈ 0.0~0.25m`, `-Z ≤ 0.30m`)에 결정론적으로 배치.
3. **발광 종꽃(`event_flower.glb`) 화이트아웃 완화 & 3D 이벤트 칸 바닥 초록 마커 자동 숨김**:
   - `tools/blender/build_forest_modules.py`의 `event_flower.glb` 꽃봉오리 `Emission Strength`를 `2.2 → 0.95`로 낮추고, `Base Color`(`#2c86b8`)와 `Emission Color`(`#45c7d9`) 대비를 조정해 HDR Glow 하에서도 꽃잎 형태가 또렷하게 보이도록 재생성.
   - `DungeonBuilder`에서 `OutdoorProps/EventProps/<event_id>`가 성공적으로 생성된 이벤트 칸은 **기존 바닥의 평면 초록색 임시 이벤트 마커 패드를 자동으로 생략/숨김** 처리(3D 랜드마크가 없는 이벤트 칸은 기존 마커 유지).
4. **Forward+ 라이팅·SSAO·그림자 대비 튜닝 (`EnvironmentController`)**:
   - 기존 단일 `WorldEnvironment` 내부에서만 설정(`background_canvas_max_layer = 2` 절대 유지):
     - `forest` 바이옴에 `SSAO` 활성화(`ssao_enabled = true`, `ssao_radius = 0.85`, `ssao_intensity = 1.6`, `ssao_power = 1.5`, `ssao_detail = 0.4`)하여 벽 굴곡·나무 뿌리·바닥 이음새에 입체 음영 부여.
     - `DirectionalLight3D` 소프트 섀도우(`shadow_blur = 1.4`)와 환경광 에너지 밸런스를 조정해 수관 그림자와 햇빛 대비 강화.
5. **구역 크기 프로파일링 도구 (`res://tools/profile_forest_regions.gd`)**:
   - `edge_region_size ∈ [4, 5, 20]`(4×4, 5×5, 층 전체)별 층 빌드 시간(ms), `MultiMeshInstance3D` 배치 수, 총 인스턴스 수, 예상 삼각형 수, 5회 왕복 전환(`3 ↔ 1`) 노드·`ObjectDB` 누수를 계측해 콘솔 리포트 출력.
6. **헤드리스 자동 회귀 테스트 (`test_runner.gd` Suites 91~94) 추가**.

### 1.3 명시적 비목표 (Non-Goals — 본 스펙에서 절대 구현 금지)
- 외부 유료 에셋 다운로드나 신규 2D 텍스처 파일 창작은 하지 않는다(기존 `res://assets/textures/forest/` 자산만 재사용).
- `dungeon` 석조 바이옴(`floor_id = 1, 2`)은 `use_modular_edges = false`를 유지하며 본 스펙에서 변경하지 않는다.
- `PlayerController`, `AutomapUI`, `SaveManager`, UI 및 로컬라이제이션 CSV(`660 keys`), 단일 Autoload(`LocalizationManager`), 단일 `WorldEnvironment`, `background_canvas_max_layer = 2`, `use_pixel_filter = false`는 변경하지 않는다.

---

## 2. 파일 변경 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/biome_config.gd` | 수정 | 수관·덤불·SSAO 튜닝 `@export` 필드 추가 (`modular_canopy_cards_per_tree`, `modular_canopy_scale_multiplier`, `modular_canopy_corridor_inward_offset`, `modular_bank_foliage_enabled`, `modular_bank_foliage_density_pct`, `ssao_enabled`, `ssao_radius`, `ssao_intensity`) |
| `res://scripts/dungeon_builder.gd` | 수정 | `_build_procedural_canopy_for_trees()` 울창함·아치 걸침 강화, `OutdoorProps/ModularBankFoliage` 구역별 `MultiMeshInstance3D` 추가, 3D `EventProps`가 배치된 이벤트 칸의 기존 바닥 임시 초록 마커 자동 생략 |
| `res://scripts/environment_controller.gd` | 수정 | 단일 `WorldEnvironment` 내 바이옴별 `SSAO` 파라미터 적용 및 `forest` `DirectionalLight3D` 소프트 섀도우·환경광 명암 대비 튜닝 (`background_canvas_max_layer = 2` 엄격 보존) |
| `res://tools/blender/build_forest_modules.py` | 수정 | `event_flower.glb` 꽃봉오리 `Emission Strength` `2.2 → 0.95` 하향 및 푸른 꽃잎 색 대비 보정 후 GLB 재생성 |
| `res://assets/models/forest/event_flower.glb` | 교체 | Blender 5.3 CLI로 재생성된 발광 보정 종꽃 3D 랜드마크 |
| `res://tools/profile_forest_regions.gd` | 신규 | `edge_region_size` 4×4 / 5×5 / 층 전체(20) 빌드 시간·배치 수·인스턴스 수·5회 층 왕복 누수 헤드리스 계측 스크립트 |
| `res://scripts/tests/test_runner.gd` | 수정 | SPEC-23 신규 헤드리스 테스트 스위트 4종(Suites 91~94) 추가 (기존 90 suites / 1120 assertions 회귀 유지) |
| `res://docs/SPEC_23_LOG.md` | 신규 | 구현 완료 후 Antigravity가 자동 작성하는 SPEC-23 구현·프로파일링 결과 로그 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | 구현 완료 후 Antigravity가 SPEC-23 마일스톤 및 최신 기준선으로 갱신 |

---

## 3. 비주얼 폴리싱 상세 설계

### 3.1 상단 수관(Canopy) 울창함 복원 (`DungeonBuilder`)
- `BiomeConfig` `forest` 기본값:
  - `modular_canopy_height_offset = 2.85` (기존 `3.10`에서 소폭 낮춰 시야 상단 프레임에 잎사귀가 풍성하게 걸리도록 조정)
  - `modular_canopy_cards_per_tree = 8` (기존 4장 → 8장, 88그루 기준 **704장**)
  - `modular_canopy_scale_multiplier = 1.45`
  - `modular_canopy_corridor_inward_offset = 0.45` (각 나무의 정면 `-Z` 통로 안쪽 방향으로 4~5장의 상단 카드를 `0.20~0.45m` 전진 배치해 통로 위를 덮는 자연스러운 숲 아치 형성)
- **안전 불변량**:
  - 모든 수관 카드의 중심 `Y`는 최소 `2.50m` 이상, 카드 하단 여유는 시선(`1.144m`) 및 통로 상단(`2.30m`)을 침범하지 않도록 클램프한다.
  - 수관 `MultiMeshInstance3D`는 그림자 캐스팅(`cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON`)을 활성화해 바닥과 벽에 나뭇잎 틈새 그림자(Dappled Sunlight)가 떨어지도록 한다.

### 3.2 벽 윗선·밑동 알파 컷아웃 덤불 (`OutdoorProps/ModularBankFoliage`)
- `biome.use_modular_edges == true`이고 `biome.modular_bank_foliage_enabled == true`일 때 생성.
- 기존 숲 수관/풀 알파 컷아웃 텍스처(`res://assets/textures/forest/` 내 기존 알파 텍스처 재사용)와 `ALPHA_SCISSOR` `StandardMaterial3D`(`cull_mode = CULL_DISABLED`, `roughness = 0.90`)를 사용한다.
- `plan.edges`의 각 노출면(문·예약 칸 제외) 중 결정론적 시드(`salt = 307`, `modular_bank_foliage_density_pct = 65`)를 통과한 면에:
  - **윗선 덤불 카드 1~2장**: 로컬 `Y = 1.52~1.72m`, `X ∈ [-0.65, +0.65]m`, `Z = -0.08~-0.18m`, 약간의 기울기(`±18°`)로 배치해 `bank_a/b/c`의 둥근 윗선 실루엣을 유기적으로 깬다.
  - **밑동 풀 카드 1장**: 로컬 `Y = 0.14~0.24m`, `X ∈ [-0.60, +0.60]m`, `Z = -0.18~-0.28m` (통로 돌출 `≤ 0.30m` 엄수).
- 구역별 `MultiMeshInstance3D`로 `OutdoorProps/ModularBankFoliage` 하위에 배치하고 `custom_aabb`를 설정한다. 텍스처가 없으면 오류 없이 생략한다.

### 3.3 `event_flower.glb` 발광 보정 & 임시 이벤트 마커 자동 숨김
1. **Blender `event_flower.glb` 보정 (`tools/blender/build_forest_modules.py`)**:
   - 꽃봉오리 재질의 `Base Color`를 선명한 청록/푸른색(`(0.17, 0.53, 0.72, 1.0)`), `Emission Color`를 `(0.27, 0.78, 0.85, 1.0)`, `Emission Strength`를 `0.95`(기존 `2.2`)로 하향 조정.
   - `DungeonBuilder`의 `EventPropLight` 기본 `prop_light_energy`도 과포화를 막도록 `0.65` 수준으로 자연스럽게 보정(명시된 이벤트 값이 있으면 우선).
2. **바닥 임시 초록 이벤트 마커 자동 생략 (`DungeonBuilder`)**:
   - `DungeonBuilder`가 바닥/이벤트 마커(기존 녹색 사각 패드)를 생성할 때, 해당 좌표의 이벤트가 `OutdoorProps/EventProps`에 3D 랜드마크(외부 GLB 또는 `prop_fallback`)를 생성하는 대상이면 **임시 바닥 사각 마커를 생성하지 않는다**.
   - 3D 랜드마크가 없는 이벤트(예: 지하 던전 B1F/B2F의 기존 이벤트)는 기존 동작을 100% 보존한다.

### 3.4 Forward+ SSAO & 조명 대비 튜닝 (`EnvironmentController`)
- `EnvironmentController`가 관리하는 기존 단일 `WorldEnvironment`의 `Environment` 리소스에 바이옴별 SSAO 설정 적용:
  - `forest`: `ssao_enabled = true`, `ssao_radius = 0.85`, `ssao_intensity = 1.6`, `ssao_power = 1.5`, `ssao_detail = 0.4`, `ssao_horizon = 0.06`.
  - `dungeon`: `ssao_enabled = true`, `ssao_radius = 0.70`, `ssao_intensity = 1.2` (또는 `BiomeConfig` 값 따름).
  - `forest` `DirectionalLight3D`: `shadow_enabled = true`, `shadow_blur = 1.4`, `light_color = Color("#fff0cf")`, `light_energy = 1.45`; `ambient_light_energy`를 `0.50~0.55` 범위로 살짝 낮춰 수관 그림자 아래가 지나치게 하얗게 뜨지 않고 깊이감이 생기도록 조정.
  - **필수 불변량**: `environment.background_canvas_max_layer`는 반드시 `2`를 유지하고, 새 `WorldEnvironment` 노드를 절대 생성하지 않는다.

---

## 4. 구역 크기 프로파일링 도구 (`res://tools/profile_forest_regions.gd`)

- 실행 명령: `godot --headless --path . --script res://tools/profile_forest_regions.gd`
- 동작:
  1. `DungeonBuilder` 인스턴스를 생성해 `floor_id = 3` (`forest`, `use_modular_edges = true`)을 `edge_region_size = 4`, `5`, `20` 세 조건으로 각각 빌드.
  2. 각 조건별 측정 항목을 표 형태로 출력:
     - `region_size` (`4x4`, `5x5`, `20x20`)
     - 빌드 소요 시간 (`build_ms`)
     - `OutdoorProps` 하위 총 `MultiMeshInstance3D` 배치 노드 수 (레이어별 내역 포함)
     - 총 인스턴스 수 (`walls + corners + trees + edge_props + canopy + bank_foliage`)
     - 예상 총 삼각형 수
  3. `edge_region_size = 5` 기준으로 `floor_id = 3 → 1 → 3` 왕복을 **5회 연속** 수행한 뒤, 최종 `OutdoorProps` 자식 수 및 `Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)` 변화량이 `0`인지 검증(`!= 0`이면 `quit(1)`).
  4. 측정 결과를 `SPEC_23_LOG.md`에 표로 기록한다.

---

## 5. 수락 기준 및 자동화 검증

### 5.1 신규 헤드리스 테스트 스위트 (`res://scripts/tests/test_runner.gd`)
기존 **90 suites / 1120 assertions**에 아래 4개 스위트(Suites 91~94)를 추가한다.
1. **`test_spec23_canopy_density_and_overhang_clearance`**: `forest` 빌드 시 `FoliageMultiMesh` 인스턴스 수가 `plan.trees.size() * modular_canopy_cards_per_tree`(기본 `88 × 8 = 704`)와 일치하고, 모든 수관 카드 중심 `Y >= 2.45m`임을 검증.
2. **`test_spec23_bank_foliage_and_event_pad_suppression`**: `OutdoorProps/ModularBankFoliage` 생성 및 `custom_aabb.has_volume()` 확인, `(3, 1)` 3D 이벤트 랜드마크 칸에 기존 임시 바닥 초록 패드가 중복 생성되지 않음을 검증.
3. **`test_spec23_environment_ssao_and_glow_layer_preserved`**: `EnvironmentController`의 `forest` 적용 후 `ssao_enabled == true`, 단일 `WorldEnvironment` 유지, `background_canvas_max_layer == 2` 불변 검증.
4. **`test_spec23_region_sizes_and_5x_roundtrip_zero_leaks`**: `edge_region_size` `4`, `5`, `20` 모두 동일한 총 인스턴스 수를 생성하고, `3 ↔ 1` 5회 왕복 후 고아 노드/잔존 자식 누수가 `0`임을 검증.

### 5.2 필수 검증 명령 (전부 exit code `0` 필수)
```powershell
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1
godot --headless --path . --script res://tools/profile_forest_regions.gd
```
(`build_3d_modules.ps1` 내부에서 Blender 5.3 재생성 → Godot `--import` → `validate_3d_modules.gd` → `test_runner.gd` → `validate_localization.py` 일괄 실행 포함)

### 5.3 수동 확인 체크리스트 (에디터 실행 시 — 이전 스크린샷과 직접 비교)
- `(1, 1)` 동쪽(이전 비교 시점):
  - 상단 파란 하늘이 휑하게 비지 않고 울창한 숲 수관 터널과 나뭇잎 그림자가 복원되었는지 확인.
  - 양옆 `bank_a/b/c` 벽 윗선과 밑동에 덤불/풀 실루엣이 얹혀 둥근 튜브감이 줄었는지 확인.
  - `(3, 1)` 발광 종꽃이 하얗게 날아가지 않고 푸른 종꽃 디테일이 살아 있으며, 바닥의 임시 초록색 네모 패드가 사라졌는지 확인.
  - SSAO 활성화 후 벽 굴곡과 나무 뿌리 밑동에 입체 음영이 또렷하게 잡혔는지 확인.
- `1280 × 720` 탐험·전투 전환 시 `CombatHudLayer`/`DialogUI`/`ScreenTransition`에 Glow 번짐이 없는지 확인.

### 5.4 완료 보고 의무 (Antigravity 필수)
구현 및 위 검증 명령 통과 후, 반드시 아래 두 문서를 갱신한다:
1. `res://docs/SPEC_23_LOG.md` 신규 작성 (변경 파일 표, `profile_forest_regions.gd` 구역 크기 4/5/20 실측 표, 자동화 검증 결과, 수동 비교 체크리스트 포함)
2. `res://docs/PROJECT_CONTEXT.md` 갱신 (`SPEC-23` 완료 마일스톤, `profile_forest_regions.gd`, 최신 스위트·검증 수량 반영)
