# SPEC-24 구현 로그 (숲 바이옴 2K PBR 재질 오버라이드, GLB 보호 파이프라인 및 바이옴별 태양 각도 데이터화)

- **작성일**: 2026-12-14
- **기준 스펙**: `docs/SPEC_24_Forest_2K_PBR_And_GLB_Protection.md`
- **엔진 / 툴 환경**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`, 단일 `WorldEnvironment` · `background_canvas_max_layer = 2`) · Blender 5.3.1 · Python 3

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://assets/textures/forest/pbr_2k/*` | 신규 | `D:\Forest_AB\maps\`의 2048×2048 PBR 텍스처 9장(`bark_{diff,nor_gl,rough}.jpg`, `rock_{diff,nor_gl,rough}.jpg`, `floor_{diff,nor_gl,rough}.jpg`) 배치 및 3D 밉맵·노멀맵 임포트(`.import` 9종) 완료 |
| `res://assets/textures/forest/floor.png.import`, `foliage.png.import` | 수정 | 3D 텍스처 밉맵 생성(`mipmaps/generate=true`) 활성화 및 재임포트 |
| `res://scripts/data/biome_config.gd` | 수정 | 2K PBR 재질 슬롯 `@export` 7종(`pbr_floor_base_path`, `pbr_wall_rock_base_path`, `pbr_tree_bark_base_path`, `pbr_normal_scale = 0.80`, `pbr_rock_triplanar_scale = 1.8`, `pbr_rock_triplanar_sharpness = 4.0`, `pbr_bark_uv_scale = Vector2(1.0, 2.2)`) 및 태양 각도·그림자 거리 `@export` 2종(`sun_rotation_degrees = Vector3(-42.0, -32.0, 0.0)`, `sun_shadow_max_distance = 0.0`) 추가; `forest` 프리셋에 2K PBR 경로 및 `sun_rotation_degrees = Vector3(-60.0, -32.0, 0.0)` 적용 (`dungeon` 무영향) |
| `res://scripts/core/asset_registry.gd` | 수정 | `load_pbr_material(config: Dictionary) -> StandardMaterial3D` 및 `_pbr_material_cache` 추가 (`clear_cache()` 연동, `.png` → `.jpg` 순 `ResourceLoader.exists()` 탐색, Diffuse sRGB / OpenGL Normal `+Y` / Roughness `TEXTURE_CHANNEL_RED` / `metallic = 0.0` / `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC`, 미존재 시 경고 스팸 없이 `null` 안전 폴백) |
| `res://scripts/dungeon_builder.gd` | 수정 | `FloorMesh`(일반 통로 바닥만, `SwampFloorMesh` 완전 분리 유지), `ModularWalls`, `ModularCorners`(공유 2K rock, 월드 3축 투영 `1.8m`/sharpness `4.0`), `ModularTrees`(공유 2K bark, `uv1_scale = (1.0, 2.2, 1.0)`)에 `material_override` 비파괴 적용 (원본 `.glb` 및 캐시 `Mesh` 서페이스 재질 무변경; `ModularEdgeProps`/`ModularBankFoliage`/`FoliageMultiMesh`/`EventProps` 고유 재질 보존; 미존재/빈 경로 시 기존 재질 폴백) |
| `res://scripts/environment_controller.gd` | 수정 | `BiomeConfig.sun_rotation_degrees` 및 선택적 `sun_shadow_max_distance > 0.0`(미지정 시 엔진 기본값 보존·복원)를 `DirectionalLight3D`에 적용 (`background_canvas_max_layer = 2` 및 단일 `WorldEnvironment` 엄격 보존) |
| `res://tools/build_3d_modules.ps1` | 수정 | 기본 실행을 **GLB 무변경 검증 전용**(`--import` → `validate_3d_modules.gd` → `test_runner.gd` → `validate_localization.py`, Blender 미실행)으로 개편하고, `-RebuildBase`(경고 출력 후 기본 8종 재생성) 및 `-NormalizeRaw`(`RebuildBase → NormalizeRaw` 우선순위 보장) 스위치 분리 |
| `res://scripts/tests/test_runner.gd` | 수정 | SPEC-24 신규 헤드리스 테스트 스위트 4종(Suites 95~98, 신규 13개 assertions) 추가 → 총 **98개 스위트, 1145개 자동 검증 통과** |
| `res://docs/SPEC_24_LOG.md` | 신규 | 본 SPEC-24 구현 및 검증 로그 작성 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | SPEC-24 완료 마일스톤, `pbr_2k/`·`load_pbr_material()`·GLB 보호 파이프라인 및 최신 검증 기준선(`98 suites / 1145 assertions`) 반영 |

---

## 2. 2K PBR 텍스처 9장 배치·임포트 및 로드 검증 결과

| 슬롯 | 파일명 (3종) | 해상도 | 임포트 설정 (`*.import`) | 적용 대상 및 투영 방식 |
| :--- | :--- | :---: | :--- | :--- |
| **Bark (수피)** | `bark_diff.jpg`, `bark_nor_gl.jpg`, `bark_rough.jpg` | `2048 × 2048` | `mipmaps/generate=true`, `_nor_gl`: `compress/normal_map=1`·`invert_y=false`, `_diff`/`_rough`: `compress/normal_map=2` | `ModularTrees` (`tree_a/b`), `uv1_scale = (1.0, 2.2, 1.0)` |
| **Rock (암석·이끼)** | `rock_diff.jpg`, `rock_nor_gl.jpg`, `rock_rough.jpg` | `2048 × 2048` | `mipmaps/generate=true`, `_nor_gl`: `compress/normal_map=1`·`invert_y=false`, `_diff`/`_rough`: `compress/normal_map=2` | `ModularWalls` (`bank_a/b/c`) + `ModularCorners` (`corner_outer`), 월드 3축 투영(`triplanar_scale = 1.8m`, `sharpness = 4.0`) |
| **Floor (일반 바닥)** | `floor_diff.jpg`, `floor_nor_gl.jpg`, `floor_rough.jpg` | `2048 × 2048` | `mipmaps/generate=true`, `_nor_gl`: `compress/normal_map=1`·`invert_y=false`, `_diff`/`_rough`: `compress/normal_map=2` | `FloorMesh` (일반 바닥만, `uv1_scale = (1.0, 1.0, 1.0)`, `SwampFloorMesh` 격리 유지) |
| **기존 3D 텍스처** | `forest/floor.png`, `forest/foliage.png` | 기존 유지 | `mipmaps/generate=true` 활성화 및 재임포트 | 습지/폴백 바닥, `FoliageMultiMesh`, `ModularBankFoliage` |

- `AssetRegistry.load_pbr_material()` 헤드리스 검증(Suite 95): 9장 모두 `2048 × 2048` + `img.has_mipmaps() == true` + `normal_scale = 0.80` + `roughness_texture_channel = RED` + `metallic = 0.0` + `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC` 로드 및 캐시 동일 인스턴스 공유 통과.
- `DungeonBuilder` 비파괴 검증(Suite 96): 원본 `bank_a.glb` / `corner_outer.glb` / `tree_a.glb`의 `surface_get_material(0)` 참조 무변형 확인 및 `SwampFloorMesh`·`ModularEdgeProps`·`ModularBankFoliage`·`FoliageMultiMesh`·`EventProps` 격리 보존 확인.

---

## 3. GLB 보호 파이프라인 (`tools/build_3d_modules.ps1`) 검증 결과

1. **명시적 기본 재생성 (`powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -RebuildBase`)**: exit code `0`
   - `[WARN] Rebuilding base procedural GLBs...` 경고 출력 후 Blender 5.3.1로 표준 8종 GLB 생성 및 전체 검증 통과.
2. **기본 검증 전용 실행 (`powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1`)**: exit code `0`
   - `Mode : Verify-Only (default, existing .glb files are NOT modified)` 출력, Blender 미호출.
   - 실행 전후 `assets/models/forest/*.glb` 8종 전체 **SHA-256 해시 및 UTC 수정 시각 100% 일치(무변경)** 검증 완료:
     - `bank_a.glb` (`372,840 B`, `2CC5F519CE32...`), `bank_b.glb` (`372,920 B`, `2335EFFE85B7...`), `bank_c.glb` (`372,920 B`, `7906043DD055...`), `corner_outer.glb` (`367,104 B`, `16AE0F9CE006...`), `event_flower.glb` (`679,432 B`, `96491F1C3405...`), `prop_tuft_a.glb` (`659,124 B`, `A6CC25443CF3...`), `tree_a.glb` (`303,572 B`, `C8EB3D4131BD...`), `tree_b.glb` (`304,548 B`, `9B87B2935811...`).

---

## 4. 자동화 검증 결과 (`Godot v4.7.2-stable` · `Blender 5.3.1` · `Python 3`)

- **Godot 헤드리스 임포트 (`--import`)**: 스크립트 오류 0건 (exit code `0`)
- **3D 규격 검수 (`validate_3d_modules.gd`)**: `OK: Validated 8 3D module(s) under res://assets/models/forest (0 violations).` (exit code `0`)
- **헤드리스 테스트 러너 (`test_runner.gd`)**: **1145 / 1145 항목 통과 (98개 스위트, 0 failed, exit code `0`)**
  - Suite 95 (`test_spec24_pbr_2k_material_loader_and_fallback`): 4 assertions 통과
  - Suite 96 (`test_spec24_dungeon_builder_pbr_overrides_and_swamp_isolation`): 4 assertions 통과
  - Suite 97 (`test_spec24_environment_biome_sun_rotation_and_glow_preserved`): 3 assertions 통과
  - Suite 98 (`test_spec24_roundtrip_pbr_cleanup_and_zero_leaks`): 2 assertions 통과
- **로컬라이제이션 검증 (`validate_localization.py`)**: `OK: Checked 660 string keys across 7 CSV files, 1 dialog files, and 12 master files.` (exit code `0`)
- **구역 크기 프로파일러 (`profile_forest_regions.gd`, Floor 3)**: exit code `0`
  - `4x4`: `423.22 ms` (`192` 배치) / `5x5`: `434.03 ms` (`125` 배치) / `20x20`: `425.39 ms` (`8` 배치), 총 `1867` 인스턴스 / `206,310` 삼각형 불변
  - 5회 왕복 누수 검증: `After 5x round-trips: builder_children=10 (expected 10), outdoor_nodes=138 (expected 138), orphan_delta=0` (0 누수)

---

## 5. 수동 확인 체크리스트 (에디터 실행 시)

- [ ] `(1, 1)` 동쪽, `(2, 1)` 동쪽, `(7, 3)` 동쪽 시점:
  - 양옆 `bank_a/b/c`와 `corner_outer`의 둥근 윗면에서 UV 늘어짐 없이 2K 이끼 암반 텍스처(월드 3축 투영 `1.8m`, sharpness `4.0`)가 선명하게 표시되는지 확인.
  - `tree_a/b` 줄기에서 2K 붓결 수피가 세로 `2.2` 반복으로 선명하게 보이고, 일반 바닥(`FloorMesh`)이 2K 흙·낙엽 텍스처로 교체되며 습지(`SwampFloorMesh`)와 자연스럽게 구분되는지 확인.
  - `-60°` 태양 각도(`Vector3(-60, -32, 0)`)에서 704장 수관 카드가 통로 바닥에 자연스러운 나뭇잎 그늘과 햇빛 얼룩을 만드는지 확인.
  - `floor_id = 3 ↔ 1` 왕복 및 전투 화면 진입 시 실내·UI Glow(`background_canvas_max_layer = 2`)에 이상이 없는지 확인.
