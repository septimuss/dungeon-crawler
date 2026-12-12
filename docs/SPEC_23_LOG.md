# SPEC-23 구현 로그 (숲 바이옴 Floor 3 비주얼 폴리싱 및 Forward+ 라이팅·구역 최적화 Phase 4)

- **작성일**: 2026-12-12
- **기준 스펙**: `docs/SPEC_23_Forest_Visual_Polish_And_ForwardPlus.md`
- **엔진 / 툴 환경**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`, 단일 `WorldEnvironment` · `background_canvas_max_layer = 2`) · Blender 5.3.1

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/biome_config.gd` | 수정 | 수관·덤불·SSAO 튜닝 `@export` 필드 8종(`modular_canopy_cards_per_tree = 8`, `modular_canopy_scale_multiplier = 1.45`, `modular_canopy_corridor_inward_offset = 0.45`, `modular_bank_foliage_enabled = true`, `modular_bank_foliage_density_pct = 65`, `ssao_enabled = true`, `ssao_radius = 0.85`, `ssao_intensity = 1.6`) 및 `forest` 수관 높이(`2.85m`)·조명/그림자(`sun_color = #fff0cf`, `sun_energy = 1.45`, `sun_shadow_blur = 1.4`, `ambient_light_energy = 0.50`)·SSAO 파라미터 추가 (`dungeon` `use_modular_edges = false` 유지) |
| `res://scripts/dungeon_builder.gd` | 수정 | `_build_procedural_canopy_for_trees()`를 `88 × 8 = 704`장 풍성한 숲 터널 아치(4장 통로 안쪽 `0.20~0.45m` 천장 아치 + 4장 상단 크라운, `min_y = 2.731m >= 2.45m`, 그림자 캐스팅 ON)로 업그레이드, `OutdoorProps/ModularBankFoliage` 구역별 `MultiMeshInstance3D`(기존 `foliage.png` 알파 컷아웃 재사용, 벽 윗선 `Y = 1.52~1.72m` + 밑동 `Y = 0.14~0.24m`/`-Z ≤ 0.28m`, 507인스턴스/16구역) 추가, 3D `EventProps`가 생성되는 이벤트 칸(`(3, 1)`)의 기존 바닥 임시 초록 패드 자동 생략(`_will_spawn_3d_event_prop()`) 및 `EventPropLight` 기본 에너지 `0.65` 보정 |
| `res://scripts/environment_controller.gd` | 수정 | 기존 단일 `WorldEnvironment` 내부에 바이옴별 `SSAO`(`forest`: `radius=0.85, intensity=1.6, power=1.5, detail=0.4, horizon=0.06` / `dungeon`: `radius=0.70, intensity=1.2`) 적용 및 `DirectionalLight3D` 소프트 섀도우(`shadow_blur = 1.4`)·햇빛 대비 튜닝 (`background_canvas_max_layer = 2` 엄격 보존) |
| `res://tools/blender/build_forest_modules.py` | 수정 | `event_flower.glb` 꽃봉오리 재질 화이트아웃 완화를 위해 `Base Color` `#2c86b8`, `Emission Color` `#45c7d9`, `Emission Strength` `2.2 → 0.95`로 보정 |
| `res://assets/models/forest/event_flower.glb` | 교체 | Blender 5.3 CLI로 재생성된 발광 보정 푸른 종꽃 3D 랜드마크 (`758 tris`, `uv+mat=OK`) |
| `res://tools/profile_forest_regions.gd` | 신규 | `edge_region_size` 4×4 / 5×5 / 20×20(층 전체) 빌드 시간·배치 노드 수·총 인스턴스 수·예상 삼각형 수 및 5회 연속 층 왕복(`3 ↔ 1`) 누수 계측 헤드리스 러너 |
| `res://scripts/tests/test_runner.gd` | 수정 | Suite 84의 `modular_canopy_cards_per_tree` 동적 정합성 갱신 + SPEC-23 신규 헤드리스 테스트 스위트 4종(Suites 91~94: `test_spec23_canopy_density_and_overhang_clearance`, `test_spec23_bank_foliage_and_event_pad_suppression`, `test_spec23_environment_ssao_and_glow_layer_preserved`, `test_spec23_region_sizes_and_5x_roundtrip_zero_leaks`, 신규 12개 검증) 추가 → 총 **94개 스위트, 1132개 자동 검증 통과** |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `SPEC-23` 완료 마일스톤, `profile_forest_regions.gd` 경로 및 최신 테스트 기준선(`94 suites / 1132 assertions`) 반영 |

---

## 2. 구역 크기 프로파일링 실측 결과 (`tools/profile_forest_regions.gd`, Floor 3)

`godot --headless --path . --script res://tools/profile_forest_regions.gd` 계측 결과 (워밍업 후 순수 빌드 시간, `walls=328`, `corners=108`, `trees=88`, `edge_props=132`, `bank_foliage=507`, `canopy=704` 총 **1867 인스턴스**):

| 구역 크기 (`edge_region_size`) | 빌드 시간 (`build_ms`) | `OutdoorProps` MMI 배치 수 | 레이어별 배치 수 (`W / C / T / P / BF`) | 총 인스턴스 수 | 예상 삼각형 수 |
| :--- | ---: | ---: | :--- | ---: | ---: |
| `4x4` | `352.85 ms` | `192` | `75 / 25 / 42 / 25 / 25` | `1867` | `206,310` |
| **`5x5` (기본값)** | **`350.58 ms`** | **`125`** | **`48 / 16 / 29 / 16 / 16`** | **`1867`** | **`206,310`** |
| `20x20` (층 전체) | `348.92 ms` | `8` | `3 / 1 / 2 / 1 / 1` | `1867` | `206,310` |

- **5회 연속 왕복 전환 누수 검증 (`region_size = 5`, `Floor 3 ↔ Floor 1`)**:
  - `After 5x round-trips: builder_children=10 (expected 10), outdoor_nodes=138 (expected 138), orphan_delta=0` (고아 노드·잔존 프롭 **0건**, exit code `0`).
- **권장 구역 크기 판단**: 기본 `5×5` (`125` 배치)는 20×20 맵을 16개 프러스텀 컬링 셀로 분할해 1인칭 시야 밖 기하를 효과적으로 컬링하면서도 빌드 시간(`~350ms`)과 드로우콜 균형이 가장 우수하다.

---

## 3. 자동화 검증 결과 (`Blender 5.3.1` · `Godot v4.7.2-stable` · `Python 3.13.7`)

- **원클릭 빌드·검증 파이프라인 (`powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1`)**: exit code `0`
  1. **Blender 5.3 재생성 (`build_forest_modules.py`)**: 발광 보정 `event_flower.glb` 포함 8종 GLB 생성 통과 (exit code `0`)
  2. **Godot 헤드리스 임포트 (`--import`)**: 스크립트 오류 0건, 8종 GLB 임포트 완료 (exit code `0`)
  3. **3D 규격 검수 (`validate_3d_modules.gd`)**: `OK: Validated 8 3D module(s) under res://assets/models/forest (0 violations).` (exit code `0`)
  4. **헤드리스 테스트 러너 (`test_runner.gd`)**: **1132 / 1132 항목 통과 (94개 스위트, 0 failed, 0 script errors, exit code `0`)**
  5. **로컬라이제이션 검증 (`validate_localization.py`)**: `OK: Checked 660 string keys across 7 CSV files, 1 dialog files, and 12 master files.` (exit code `0`)
- **구역 크기 프로파일러 (`godot --headless --path . --script res://tools/profile_forest_regions.gd`)**:
  - `OK: Region profiling and 5x round-trip leak verification passed (0 leaks).` (exit code `0`)

---

## 4. 수동 확인 체크리스트 (에디터 실행 시 — 이전 스크린샷과 직접 비교)

- [ ] `(1, 1)` 동쪽 시점:
  - 상단 파란 하늘이 휑하게 비지 않고 `704`장 수관 아치와 나뭇잎 틈새 그림자(`Dappled Sunlight`)가 울창하게 복원되었는지 확인.
  - 양옆 `bank_a/b/c` 벽 윗선과 밑동에 `ModularBankFoliage`(507장 알파 컷아웃 덤불/풀)가 얹혀 둥근 튜브감이 해소되었는지 확인.
  - `(3, 1)` 발광 종꽃(`event_flower.glb`, `Emission Strength = 0.95`)이 하얗게 날아가지 않고 푸른 종꽃 3송이 디테일이 또렷하며, 바닥의 임시 초록색 네모 패드가 사라졌는지 확인.
  - Forward+ `SSAO` 활성화 후 벽 굴곡·나무 뿌리·바닥 이음새에 입체 음영이 또렷하게 잡혔는지 확인.
- [ ] `1280 × 720` 탐험·전투 전환 시 `CombatHudLayer` / `DialogUI` / `ScreenTransition`에 Glow 번짐이 없고 `background_canvas_max_layer == 2`가 유지되는지 확인.
