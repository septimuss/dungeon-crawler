# BIOME-01.1 구현 로그 (`EventProps` & `DecorProps` 비파괴 2K PBR 텍스처 매핑 패치)

- **작성일**: 2026-12-14
- **기준 스펙**: `docs/BIOME_01_1_Prop_PBR_Textures.md`
- **엔진 / 툴 환경**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`, 단일 `WorldEnvironment` · `background_canvas_max_layer = 2`)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://assets/textures/props/pbr_2k/*.jpg` (+ `.import`) | 배치/임포트 | 사용자 배치 목재(`wood`), 철/청동(`metal`), 도기(`terracotta`) 2K(2048×2048) PBR 9장(`_diff`, `_nor_gl`, `_rough`)을 스펙 경로 `res://assets/textures/props/pbr_2k/`에 정리하고 전량 `mipmaps/generate=true` + OpenGL `+Y` 노멀(`compress/normal_map=1`, `invert_y=false`) 임포트 완료 |
| `res://scripts/dungeon_builder.gd` | 수정 | `EventProps`·`DecorProps` 인스턴스화 직후 단색(`orig_mat.albedo_texture == null`) 서페이스에 재질명 키워드 기반 2K PBR(`wood` / `metal` / `terracotta` / 현재 바이옴 `trim`) 비파괴 오버라이드(`set_surface_override_material`) 적용, 원본 명도·색조 차이 부드러운 틴트 보정(`0.85..1.05` 클램프), 수면 발광·어두운 상자 내부(`water`/`glow`/`emissive`/`interior`/`cavity`/`shadow`/`wood_dark`)·자체 텍스처 프롭(`event_flower.glb`) 보존, `_prop_pbr_cache` 캐시 및 `clear_dungeon()` 정리 |
| `res://tools/generate_pbr_maps.py` | 수정 | `SLOT_PRESETS`에 `wood`(`3.2`, `0.68..0.88`), `metal`(`3.6`, `0.34..0.62`), `terracotta`(`2.6`, `0.72..0.90`) 3종 프리셋 등록 |
| `res://scripts/tests/test_runner.gd` | 수정 | `BIOME-01.1` 스위트 2종(Suites 123~124, 신규 5 assertions) 추가 → 총 **124 suites / 1215 passed, 0 failed** |
| `res://docs/BIOME_01_1_LOG.md` | **신규** | 본 BIOME-01.1 패치 구현 및 검증 보고서 작성 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `BIOME-01.1` 프롭 비파괴 2K PBR 파이프라인(`assets/textures/props/pbr_2k/` 9장), `DungeonBuilder` 프롭 PBR 오버라이드 및 최신 테스트 기준선(`124 suites / 1215 assertions`) 반영 |

---

## 2. 프롭 2K PBR 텍스처 & 매핑 요약

### 2.1 `res://assets/textures/props/pbr_2k/` 9장 임포트 검수
| 슬롯 | 파일 3종 (`_diff` / `_nor_gl` / `_rough`) | 해상도 / 밉맵 / 노멀 | 적용 파라미터 | 적용 대상 프롭 |
| :--- | :--- | :--- | :--- | :--- |
| **`wood`** | `wood_diff.jpg` (`1.30 MB`) · `wood_nor_gl.jpg` · `wood_rough.jpg` | `2048²` / `mipmaps=true` / OpenGL `+Y` | `roughness=1.0`, `metallic=0.0`, `normal_scale=1.0`, `uv1_scale=(1.5,1.5,1.5)` | `event_chest_closed/open` 목재 외피 (`Mat_Prop_Wood`; 내부 어두운 공동 `Mat_Prop_Wood_Dark`는 원본 유지) |
| **`metal`** | `metal_diff.jpg` (`1.63 MB`) · `metal_nor_gl.jpg` · `metal_rough.jpg` | `2048²` / `mipmaps=true` / OpenGL `+Y` | `roughness=1.0`, `metallic=0.45`, `normal_scale=1.0`, `uv1_scale=(1.5,1.5,1.5)` | 상자 철띠/자물쇠(`Mat_Prop_Iron`/`Bronze`), `event_lock_seal`, `decor_wall_medallion` 청동 링·보스 |
| **`terracotta`** | `terracotta_diff.jpg` (`1.62 MB`) · `terracotta_nor_gl.jpg` · `terracotta_rough.jpg` | `2048²` / `mipmaps=true` / OpenGL `+Y` | `roughness=1.0`, `metallic=0.0`, `normal_scale=1.0`, `uv1_scale=(1.5,1.5,1.5)` | `decor_urn_cluster` 대·중·소 항아리 3종(`Mat_Prop_Ceramic_A/B/C`) |
| **`trim`** (기존 공유) | `res://assets/textures/dungeon/pbr_2k/trim_*` | `2048²` / `mipmaps=true` / OpenGL `+Y` | `roughness=1.0`, `metallic=0.0`, `normal_scale=1.0`, `uv1_scale=(1.2,1.2,1.2)` | `event_plaque_stone`, `event_spring_basin/dry` 석조 수반, `decor_wall_medallion` 석판, `event_lock_seal`/`urn` 석재 디테일 |

### 2.2 비목표 및 비파괴 보호 확인
- **원본 `.glb` 무변경**: `assets/models/dungeon/` 14종 및 `assets/models/forest/` 8종 GLB 전량 SHA-256 100% 불변.
- **특수·자체 텍스처 서페이스 보존**:
  - 회복 샘 수면(`Mat_Prop_Water`): `emission_enabled == true` 원본 유지 (`get_surface_override_material == null`).
  - 열린/닫힌 상자 내부 공동(`Mat_Prop_Wood_Dark`): 원본 어두운 공동 유지.
  - Floor 3 `forest` `event_flower.glb`: 자체 임베디드 텍스처(`albedo_texture != null`) 및 발광 꽃봉오리(`glow`) 3서페이스 전량 무덮어쓰기(`0` overrides).
- **상태 전환 연동**: `set_event_prop_state()`로 `event_chest_open.glb` / `event_spring_dry.glb`로 교체될 때도 `_populate_event_prop_holder()`가 동일 비파괴 2K PBR 오버라이드를 즉시 적용.

---

## 3. 신규 테스트 스위트 및 자동화 검증 결과 (전부 exit code `0`)

### 3.1 신규 `BIOME-01.1` 스위트 (Suites 123 ~ 124, +5 assertions)
- **Suite 123** (`test_biome01_1_props_pbr_2k_9_maps_load_and_fallback`): `wood`/`metal`/`terracotta` 9장 2048² 밉맵·노멀·거칠기 RED 채널 로드 및 미존재 경로 `null` 안전 폴백 검증.
- **Suite 124** (`test_biome01_1_nondestructive_prop_pbr_overrides_and_zero_leaks`): Floor 1 8종 중 6종(비석, 상자 닫힘/열림, 회복 샘, 잠긴 문 봉인, 벽면 문장, 코너 항아리) + Floor 2 활성/고갈 회복 샘·동쪽 문장의 정확한 오버라이드/보존 서페이스 수, 원본 GLB 무변형, `albedo_color` `[0.85..1.05]` 범위, Floor 3 `event_flower.glb` 0 오버라이드, 미존재 `pbr_trim_base_path` 안전 폴백, 3회 왕복 0 누수 및 `clear_dungeon()` `_prop_pbr_cache` 초기화 검증.

### 3.2 필수 검증 명령 5종 결과

| 명령 | 검증 결과 | exit code |
| :--- | :--- | :---: |
| `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon` | `--import` OK → `validate_3d_modules.gd --biome dungeon` **14 modules OK (0 violations)** → `test_runner.gd` **124 suites / 1215 passed, 0 failed** → `validate_localization.py` **673 keys OK** | `0` |
| `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome forest` | `--import` OK → `validate_3d_modules.gd --biome forest` **8 modules OK (0 violations)** → `test_runner.gd` **124 suites / 1215 passed, 0 failed** → `validate_localization.py` **673 keys OK** | `0` |
| `godot --headless --path . --script res://scripts/tests/test_runner.gd` | **`=== TEST SUMMARY: 1215 passed, 0 failed ===`** (124 suites, 위 파이프라인에서 2회 연속 전량 통과) | `0` |
| `python tools/validate_localization.py` | **`OK: Checked 673 string keys across 7 CSV files, 1 dialog files, and 12 master files.`** | `0` |
| `godot --headless --path . --script res://tools/profile_forest_regions.gd` | `4x4` `415.76ms` / `5x5` `416.35ms` / `20x20` `411.67ms`, `1,867` 인스턴스·`206,310` 삼각형 불변, 5회 왕복 `builder_children=11`, `outdoor_nodes=133`, `orphan_delta=0` | `0` |

---

## 4. 수동 확인 체크리스트 (에디터 실행 시)

- [ ] **B1F (`floor_id = 1`)**:
  - 보물상자(`(1, 3)`)의 목재 판자 결(`wood` PBR), 철/청동 보강 띠(`metal` PBR, `metallic = 0.45`) 및 개봉 시 어두운 내부 공동 보존 확인.
  - 비석(`(3, 1)`), 회복 샘 수반(`(3, 3)`), 벽면 문장(`(2, 1)`)이 주변 기둥·아치 리브(`trim` 2K PBR)와 통일된 석재 질감 + 밝은 림/어두운 음각 패널 대비를 보이는지 확인.
  - 회복 샘 수면의 청록 발광(`emission`) 및 코너 항아리 3종(`terracotta` PBR)의 질감·색조 차이 확인.
- [ ] **B2F (`floor_id = 2`) & Floor 3 (`에메랄드 숲`)**:
  - B2F 2회 한정 회복 샘 고갈 후 마른 수반의 석재 2K PBR 유지 및 수면 소멸 확인.
  - Floor 3 `event_flower.glb` 및 `forest` 8종 외관 100% 회귀 유지 확인.
