# SPEC-28 구현 로그 (바이옴별 건축 재질 전략 일반화 — 수직 웨더링 벽·전용 천장·석재 트림 3-재질 분리)

- **작성일**: 2026-12-14
- **기준 스펙**: `docs/spec_28_dungeon_architectural_materials.md`
- **엔진 / 툴 환경**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`, 단일 `WorldEnvironment` · `background_canvas_max_layer = 2`) · Blender 5.3.1 · Python 3 (Pillow 13.0.0 / NumPy 2.5.5)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/biome_config.gd` | 수정 | `pbr_wall_use_triplanar: bool = true`, `pbr_ceiling_base_path: String = ""`, `pbr_trim_base_path: String = ""` `@export` 추가 및 `dungeon` 프리셋 설정(`pbr_wall_use_triplanar = false`, `ceiling`/`trim` 경로 지정; `forest`는 `triplanar = true`, 신규 경로 빈 문자열로 100% 회귀 보존) |
| `res://scripts/core/asset_registry.gd` | 수정 | `load_pbr_material()`에 `use_triplanar: bool = true` 옵션 지원(기존 `triplanar` 키 하위 호환 유지) — `false` 시 `uv1_triplanar = false`, `uv1_world_triplanar = false`, `uv1_scale = Vector3.ONE` 표준 UV1 1:1 매핑 적용 |
| `res://tools/blender/build_dungeon_modules.py` | 수정 | `bank_a/b/c.glb` 벽체 Surface 0에 수평 `U ∈ [0, 1]`·수직 `V ∈ [0, 1]`(`Y = 0..2.55m`, Godot `uv.y = 1.0` 바닥 이끼 / `0.0` 상단 코니스) 정렬 UV 기록, `bank_b.glb` 중앙 원형 부조(Medallion)를 별도 3D 조각 서페이스 **Surface 1 (`Mat_Cistern_Trim`)**으로 분리, `corner_outer.glb`·`vault_rib.glb`에 `Mat_Cistern_Trim` 및 균등 석재 스케일 UV(`0.625 UV/m`) 적용 |
| `res://assets/models/dungeon/*.glb` | 갱신 | `bank_a/b/c.glb`, `corner_outer.glb`, `vault_rib.glb` 재생성 (`prop_lantern_a.glb` 해시 `790F4ACA073C...` 무변경 유지, 총 6종) |
| `res://assets/textures/dungeon/pbr_2k/*` | 보존/임포트 | 사용자 배치 `Dungeon_Cistern_Arch_2K_PBR_v3` 12장(`rock`/`floor`/`ceiling`/`trim` 각 `_diff`, `_nor_gl`, `_rough` 2048×2048) 무변경 보존 및 전량 `mipmaps/generate=true` + OpenGL `+Y` 노멀맵(`compress/normal_map=1`, `invert_y=false`) 임포트 완료 |
| `res://scripts/dungeon_builder.gd` | 수정 | `_resolve_pbr_ceiling_material()`·`_resolve_pbr_trim_material()` 추가, `ModularWalls` 다중 서페이스 모듈(`bank_b.glb`)에 변형당 1회 `mesh.duplicate()` + `surface_set_material(0, wall_mat)` / `(1, trim_mat)` 비파괴 적용(원본 GLB·캐시 메시 무변경), `ModularCorners`·`ModularVaultRibs`·`DoorLintelMesh`(비례 UV `0.625 UV/m`)에 `trim` 2K PBR 공유 적용, `CeilingMesh`에 `ceiling` 2K PBR(`use_triplanar = false`, 타일 1칸 `0..1` 1:1 매핑) 적용 및 빈 경로 시 `wall` 안전 폴백 |
| `res://tools/generate_pbr_maps.py` | 수정 | `SLOT_PRESETS`에 `ceiling`(normal `1.8`, rough `0.78~0.94`) 및 `trim`(normal `1.4`, rough `0.62~0.82`) 프리셋 추가 |
| `res://tools/validate_3d_modules.gd` | 검수 확인 | 기존 전 서페이스 UV+재질 검수로 `bank_b.glb` 2서페이스(`surfs=2 uv+mat=OK`) 포함 6종 전량 0 위반 통과 확인 |
| `res://scripts/tests/test_runner.gd` | 수정 | SPEC-26/27 던전 3-재질 정합 단언 갱신 + SPEC-28 신규 헤드리스 테스트 스위트 4종(Suites 111~114, 신규 9 assertions) 추가 → 총 **114 suites / 1182 passed, 0 failed** |
| `res://docs/SPEC_28_LOG.md` | 신규 | 본 SPEC-28 구현 및 검증 로그 작성 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | SPEC-28 완료 마일스톤, 바이옴별 재질 전략 매트릭스(`wall`/`ceiling`/`trim`/`floor` 4종 12장 2K PBR), `bank_b` 2서페이스 비파괴 매핑 및 최신 검증 기준선(`114 suites / 1182 assertions`) 반영 |

---

## 2. 지하 저수조 6종 석조 모듈 검수 표 (`validate_3d_modules.gd --biome dungeon`)

| 모듈 파일 | 배치 슬롯 | 삼각형 수 | 치수 (`size.x × size.y × size.z`) | 수직 범위 / `Y<2.10 max_d` | 서페이스 / 재질 구성 | Verify-Only 무변경 해시 |
| :--- | :--- | ---: | :--- | :--- | :--- | :--- |
| `bank_a.glb` | `ModularWalls` (`V0`) | `1,508` | `2.0000 × 2.6100 × 0.5300` | `[-0.0600..2.5500]` / `0.2183m` | `1` (`Mat_Cistern_Wall`, 수직 `0..1` UV) / **OK** | `6C4662E282BD...` (`331,368 B`) |
| `bank_b.glb` | `ModularWalls` (`V1`, 원형 부조) | `2,036` | `2.0000 × 2.6100 × 0.5300` | `[-0.0600..2.5500]` / `0.2183m` | **`2`** (`S0: Wall` + `S1: Trim` 원형 부조) / **OK** | `529F33EBAB61...` (`559,336 B`) |
| `bank_c.glb` | `ModularWalls` (`V2`, 습기 턱·요철) | `1,508` | `2.0000 × 2.6100 × 0.5300` | `[-0.0600..2.5500]` / `0.2183m` | `1` (`Mat_Cistern_Wall`, 수직 `0..1` UV) / **OK** | `F02DCE43FA5A...` (`333,000 B`) |
| `corner_outer.glb` | `ModularCorners` (각진 석주+코벨) | `172` | `0.7200 × 2.6100 × 0.7200` | `[-0.0600..2.5500]` / `0.2457m` | `1` (`Mat_Cistern_Trim`, `0.625 UV/m`) / **OK** | `E38B45BB8FCD...` (`210,772 B`) |
| `prop_lantern_a.glb` | `ModularEdgeProps` (`Y=1.42m`) | `320` | `0.1571 × 0.3700 × 0.2685` | `[-0.1200..0.2500]` / `0.2085m` | `2` (주철 + `#ff8c24` `2.4`) / **OK** | `790F4ACA073C...` (`18,120 B`) |
| `vault_rib.glb` | `ModularVaultRibs` (`stride=2`) | `264` | `2.0000 × 0.6700 × 0.2900` | `[+1.8800..2.5500]` (중앙 여유 `2.310m`) | `1` (`Mat_Cistern_Trim`, `0.625 UV/m`) / **OK** | `4C959E42E42B...` (`215,188 B`) |

---

## 3. 지하 저수조 12장 2K PBR 텍스처(4세트) 검증 요약 (`res://assets/textures/dungeon/pbr_2k/`)

| 슬롯 | 파일 3종 (`_diff` / `_nor_gl` / `_rough`) | 해상도 / 밉맵 / 노멀 | 거칠기 범위 / 특징 | 적용 대상 (B1F `floor_id = 1`) |
| :--- | :--- | :--- | :--- | :--- |
| **`rock`** (수직 웨더링 벽) | `rock_diff.jpg` (`0A9CEBC2B1DC...`) · `rock_nor_gl.jpg` · `rock_rough.jpg` | `2048²` / `mipmaps=true` / OpenGL `+Y` | `0.70..0.96` · 하단 습기 이끼 → 중단 석벽 → 상단 코니스 프리즈 (`use_triplanar = false`, `UV 1:1`) | `ModularWalls` (`bank_a/c` 전체, `bank_b` Surface 0) |
| **`ceiling`** (전용 천장) | `ceiling_diff.jpg` (`EC796DCD2BF8...`) · `ceiling_nor_gl.jpg` · `ceiling_rough.jpg` | `2048²` / `mipmaps=true` / OpenGL `+Y` | `0.80..0.96` · 교차 리브 볼트 + 중앙 로제트 키스톤 (`use_triplanar = false`, 타일당 `0..1` 1:1) | `CeilingMesh` (`Y = 2.55m`) |
| **`trim`** (깎은 석재 트림) | `trim_diff.jpg` (`7312EF2C0D9A...`) · `trim_nor_gl.jpg` · `trim_rough.jpg` | `2048²` / `mipmaps=true` / OpenGL `+Y` | `0.63..0.82` · 밝은 쿨 슬레이트 절단 석재 (`use_triplanar = false`, `0.625 UV/m`) | `bank_b` Surface 1 (원형 부조), `ModularCorners`, `ModularVaultRibs`, `DoorLintelMesh` |
| **`floor`** (젖은 판석 바닥) | `floor_diff.jpg` (`5BD0D437A903...`) · `floor_nor_gl.jpg` · `floor_rough.jpg` | `2048²` / `mipmaps=true` / OpenGL `+Y` | `0.18..0.48` · 젖은 반사 판석 (SPEC-27 v2 무변경 보존) | `FloorMesh` (`195`칸; `WaterFloorMesh` `4`칸 격리 유지) |

- **수직 UV 수치 검증 (Suite 113)**: `bank_a.glb` Surface 0의 수평 범위 `U = [0.00..1.00]`, 바닥 `Y = 0.0m` 정점 `uv.y = 1.0`(하단 이끼), 천장 `Y = 2.55m` 정점 `uv.y = 0.0`(상단 코니스 음영) 일치 확인.
- **원본 GLB 비파괴 검증 (Suite 113)**: `bank_b.glb` `MultiMesh`는 `material_override == null` 및 `mesh.duplicate()` 서페이스 오버라이드(`S0 == wall_mat`, `S1 == trim_mat`)를 사용하며, `AssetRegistry`에 캐시된 원본 `bank_b.glb` 서페이스 0/1 재질은 일절 변형되지 않음.
- **회귀 보존 (Suite 114)**: `Floor 1 ↔ Floor 3` 3회 왕복 `ObjectDB` 누수 `0`건, `forest` `pbr_wall_use_triplanar == true` / `1,867` 인스턴스 / 단일 `WorldEnvironment` / `background_canvas_max_layer == 2` 100% 보존.

---

## 4. 자동화 검증 결과 (필수 6종 전부 exit code `0`, 스크립트 오류 0건)

| 명령 | 검증 결과 | exit code |
| :--- | :--- | :---: |
| `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon -RebuildBase` | Blender 5.3 6종 GLB 생성 → Godot `--import` 0오류 → `validate_3d_modules.gd --biome dungeon` **6 modules OK (`bank_b` 2서페이스 포함, 0 violations)** → `test_runner.gd` **114 suites / 1182 passed, 0 failed (0 leaks)** → `validate_localization.py` **660 keys OK** | `0` |
| `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon` | Verify-Only 모드: 6종 `.glb` 및 12장 2K PBR **SHA-256 해시·수정 시각 100% 무변경**, 6 modules OK, **1182 / 1182 passed (0 leaks)**, 660 keys OK | `0` |
| `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome forest` | Verify-Only 모드: 숲 8종 GLB **8 modules OK (0 violations)**, **1182 / 1182 passed**, 660 keys OK | `0` |
| `godot --headless --path . --script res://scripts/tests/test_runner.gd` | **114 suites / 1182 passed, 0 failed** (신규 Suites 111~114 통과, `Floor 1 ↔ 3` 3회 왕복 `orphan_delta = 0`) | `0` |
| `python tools/validate_localization.py` | **660 string keys OK** (7 CSV, 1 dialog, 12 master JSON 무결성 통과) | `0` |
| `godot --headless --path . --script res://tools/profile_forest_regions.gd` | `4x4` `428.68ms`(192배치) / `5x5` `419.60ms`(125배치) / `20x20` `415.20ms`(8배치), `1,867` 인스턴스·`206,310` 삼각형 불변, 5회 왕복 `builder_children=11`, `outdoor_nodes=133`, `orphan_delta=0` (0 누수) | `0` |

---

## 5. 수동 확인 체크리스트 (에디터 실행 시)

- [ ] `B1F` (`floor_id = 1`) 진입 시:
  - 모든 벽면(`bank_a/b/c`)의 하단에 청록 습기·이끼가 바닥(`Y = 0`)에, 중단에 쿨 슬레이트 석벽이, 상단에 어두운 코니스 프리즈 음영이 천장(`Y = 2.55m`)에 정방향으로 맞물리는지 확인.
  - `bank_b` 벽면 중앙의 3D 원형 석조 부조(Medallion)가 벽돌 무늬에 덮이지 않고 밝은 깎은 석재(`trim`)로 또렷하게 도드라지는지 확인.
  - `CeilingMesh`가 교차 리브 볼트 천장 패널(`ceiling_diff.jpg`, 타일당 1:1)로 선명하게 렌더링되고, 코너 석주(`corner_outer`)·아치 리브(`vault_rib`)·문 상단 인방(`DoorLintelMesh`)이 `trim` 재질로 벽과 뚜렷한 명도·질감 대비를 이루는지 확인.
  - SPEC-27 조명·안개(`LanternLights` 24개, 청록 물안개 `3.5~15.0m`, `WaterFloorMesh` 약발광)가 그대로 유지되는지 확인.
- [ ] `B1F ↔ 에메랄드 숲(Floor 3)` 왕복 시:
  - Floor 3 숲의 유기적 월드 3축 투영(`pbr_wall_use_triplanar = true`, `1.8m`), 8종 모듈, `1,867` 인스턴스 및 전투 진입 시 `background_canvas_max_layer = 2`가 100% 보존되는지 확인.
