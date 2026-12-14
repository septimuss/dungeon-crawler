# SPEC-26 구현 로그 (지하 저수조 바이옴 `dungeon`, B1F — JRPG 3D 모듈·2K PBR·조명 통합)

- **작성일**: 2026-12-14
- **기준 스펙**: `docs/spec_26_dungeon_cistern_biome.md`
- **엔진 / 툴 환경**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`, 단일 `WorldEnvironment` · `background_canvas_max_layer = 2`) · Blender 5.3.1 · Python 3 (Pillow 13.0.0 / NumPy 2.5.5)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://tools/generate_pbr_maps.py` | 신규 | 임의의 `<slot>_diff.{png\|jpg}` 1장에서 2048² `_diff.jpg`, 멀티스케일 Sobel OpenGL `+Y` `_nor_gl.jpg`, 단일 채널 `_rough.jpg`를 결정론적으로 생성하는 공용 PBR 변환 스크립트 (`--fallback-dir` 안전 폴백 지원) |
| `res://tools/pbr_source/dungeon/.gitkeep` | 신규 | 추후 사용자 JRPG 핸드페인팅 원화(`rock_diff.png`, `floor_diff.png`) 투입 폴더 안내 파일 |
| `res://assets/textures/dungeon/pbr_2k/*` | 신규 | 2048×2048 지하 저수조 2K PBR 6장(`rock_{diff,nor_gl,rough}.jpg`, `floor_{diff,nor_gl,rough}.jpg`) 생성 및 3D 밉맵(`mipmaps/generate=true`)·OpenGL 노멀맵(`compress/normal_map=1`, `invert_y=false`) 임포트 완료 |
| `res://tools/blender/common_rules.py` | 수정 | `DUNGEON_TEX_DIR`/`DUNGEON_MODEL_DIR` 상수 및 `create_pbr_material(..., texture_dir=...)` 선택 파라미터 추가 (`forest` 100% 하위 호환) |
| `res://tools/blender/build_dungeon_modules.py` | 신규 | Blender 5.3 CLI 지하 저수조 석조 모듈 5종(`bank_a/b/c`, `corner_outer`, `prop_lantern_a`) 생성기 |
| `res://assets/models/dungeon/*.glb` | 신규 | 생성된 지하 저수조 5종 GLB (`bank_a.glb`, `bank_b.glb`, `bank_c.glb`, `corner_outer.glb`, `prop_lantern_a.glb`) 및 임포트 메타데이터 |
| `res://scripts/data/biome_config.gd` | 수정 | `modular_edge_prop_height_offset`, `water_floor_color`, `water_floor_roughness` `@export` 추가 및 `dungeon` 프리셋 활성화 (`use_modular_edges = true`, 5종 모듈·2K PBR·랜턴 높이 `1.42m`·청록 수로 `#2b8a8e`/`0.12`·호박색 횃불 `#ffba6b`·청회색 환경광 `#2c4254`/`0.42`·청록 깊이 안개 `#1b3140`/`7~24m`·SSAO `0.75`/`1.45`; `forest` 무변경) |
| `res://scripts/systems/dungeon_edge_planner.gd` | 수정 | `edge_prop_height_offset: float = 0.0` 파라미터 지원 (벽걸이 프롭 `Y = 1.42m`, 벽면 밀착 `Z = -0.06m` 적용; 바닥 프롭 `0.0` 기존 동작 100% 보존) |
| `res://scripts/map_data.gd` | 수정 | `floor_id = 1` (B1F) 통로 4칸(`(6,3)`, `(7,3)`, `(7,4)`, `(7,5)`)에 저수조 수로 확인용 `"water"` `surface_tags` 추가 (기존 통행·문·이벤트·`(8,3)` 불변) |
| `res://scripts/dungeon_builder.gd` | 수정 | `WaterFloorMesh` 비중복 분리(`"water"` 태그, 동일 평면 중복 0건, 기존 `SwampFloorMesh` 보존), `edge_prop_height_offset` 플래너 연동, 실내 `CeilingMesh`에 `pbr_wall_rock_base_path` 2K 재질 공유 적용 (벽·기둥·천장 톤 통일, 숲 요소 0 누출 유지) |
| `res://scripts/environment_controller.gd` | 수정 | `_apply_torch_light()`에서 `BiomeConfig`의 `torch_color`(`#ffba6b`)를 `TorchLight`에 적용 (`background_canvas_max_layer = 2` 및 단일 `WorldEnvironment` 엄격 보존) |
| `res://tools/validate_3d_modules.gd` | 수정 | 벽걸이 랜턴(`prop_lantern*`) 규격(`size.x <= 0.45`, `size.y <= 0.65`, `size.z <= 0.32`, `-min_z <= 0.28`) 검수 강화 및 실내 2.2m 벽/코너 정합성 확인 |
| `res://tools/build_3d_modules.ps1` | 수정 | `-Biome dungeon -RebuildBase` 시 `tools/blender/build_dungeon_modules.py` 호출 연동 (기본 Verify-Only GLB 보호 유지) |
| `res://scripts/tests/test_runner.gd` | 수정 | Floor 1 모듈화·SSAO·2K PBR 반영에 맞춘 기존 회귀 단언 정합성 갱신 + SPEC-26 신규 헤드리스 테스트 스위트 4종(Suites 103~106, 신규 8개 assertions) 추가 → 총 **106개 스위트, 1163개 자동 검증 통과** |
| `res://docs/SPEC_26_LOG.md` | 신규 | 본 SPEC-26 구현 및 검증 로그 작성 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | SPEC-26 완료 마일스톤, `generate_pbr_maps.py`·`build_dungeon_modules.py`·`assets/models/dungeon/`·`assets/textures/dungeon/pbr_2k/` 및 최신 검증 기준선(`106 suites / 1163 assertions`) 반영 |

---

## 2. 지하 저수조 5종 석조 모듈 검수 표 (`validate_3d_modules.gd --biome dungeon`)

| 모듈 파일 | 배치 슬롯 | 삼각형 수 | 치수 (`size.x × size.y × size.z`) | `min_y` / `Y<2.10 max_d` | 서페이스 / 규격 판정 | Verify-Only 무변경 해시 |
| :--- | :--- | ---: | :--- | :--- | :---: | :--- |
| `bank_a.glb` | `ModularWalls` (`V0`) | `1,340` | `2.0000 × 2.2600 × 0.4100` | `-0.0600` / `0.2133m` | `1` / **OK** (`uv+mat=OK`) | `C3BE1BA16EFD...` (`300,464 B`) |
| `bank_b.glb` | `ModularWalls` (`V1`, 원형 부조) | `1,340` | `2.0000 × 2.2600 × 0.4100` | `-0.0600` / `0.2133m` | `1` / **OK** (`uv+mat=OK`) | `77A4D34508A9...` (`283,760 B`) |
| `bank_c.glb` | `ModularWalls` (`V2`, 습기 턱·요철) | `1,340` | `2.0000 × 2.2600 × 0.4100` | `-0.0600` / `0.2133m` | `1` / **OK** (`uv+mat=OK`) | `E403B0175667...` (`303,152 B`) |
| `corner_outer.glb` | `ModularCorners` (각진 석주) | `140` | `0.5600 × 2.2600 × 0.5600` | `-0.0600` / `0.2517m` | `1` / **OK** (`uv+mat=OK`) | `0AC99C788166...` (`244,504 B`) |
| `prop_lantern_a.glb` | `ModularEdgeProps` (`Y=1.42m`) | `320` | `0.1571 × 0.3700 × 0.2685` | `-0.1200` / `0.2085m` | `2` (주철+호박색 발광) / **OK** | `EE80FA305803...` (`18,120 B`) |

- **B1F (`floor_id = 1`) 실배치 수량**: `ModularWalls = 342` (3변형 `bank_a/b/c`), `ModularCorners = 115`, `ModularEdgeProps = 87` (벽걸이 랜턴 전량 `Y = 1.42m`, `custom_aabb.position.y > 1.0m`), `FloorMesh = 195` + `WaterFloorMesh = 4` (`== 199` 이동 가능 칸, 중복 `0`건), 숲 요소(`TrunkMultiMesh`/`FoliageMultiMesh`/`ModularTrees`/`ModularBankFoliage`/`SwampFloorMesh`) **0개**.

---

## 3. 2K PBR 텍스처 생성·임포트 검증 (`tools/generate_pbr_maps.py`)

- 초기 기준 6장 생성 (`--fallback-dir assets/textures`):
  - `rock` (`← wall.png`): `rock_diff.jpg` (`1,495,264 B`), `rock_nor_gl.jpg` (`1,651,160 B`, OpenGL `+Y`), `rock_rough.jpg` (`764,761 B`, `0.75..0.95` 매트 석재) — 모두 `2048 × 2048`, `mipmaps/generate=true`
  - `floor` (`← floor.png`): `floor_diff.jpg` (`1,538,789 B`), `floor_nor_gl.jpg` (`1,214,366 B`, OpenGL `+Y`), `floor_rough.jpg` (`1,029,183 B`, `0.35..0.71` 습기 판석) — 모두 `2048 × 2048`, `mipmaps/generate=true`
- 비파괴 적용 검증(Suite 105): `FloorMesh`는 2K `floor`, `ModularWalls`·`ModularCorners`·`CeilingMesh`는 단일 공유 2K `rock`(월드 3축 투영)을 공유하고, `WaterFloorMesh`·`ModularEdgeProps`(호박색 발광 랜턴) 및 원본 `.glb` 서페이스 재질은 변형 없이 보존됨을 확인.
- 추후 사용자 커스텀 JRPG 구아슈 원화 교체 절차: `tools/pbr_source/dungeon/`에 `rock_diff.png`, `floor_diff.png` 배치 후 `python tools/generate_pbr_maps.py --input tools/pbr_source/dungeon --output assets/textures/dungeon/pbr_2k` 실행 → `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon`.

---

## 4. 자동화 검증 결과 (전부 exit code `0`, 스크립트 오류 0건, 종료 누수 0건)

| 명령 | 검증 결과 | exit code |
| :--- | :--- | :---: |
| `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon -RebuildBase` | Blender 5.3 5종 GLB 생성 → Godot `--import` 0오류 → `validate_3d_modules.gd --biome dungeon` **5 modules OK (0 violations)** → `test_runner.gd` **106 suites / 1163 passed, 0 failed** → `validate_localization.py` **660 keys OK** | `0` |
| `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon` | Verify-Only 모드: 5종 `.glb` **SHA-256 해시 및 수정 시각 100% 무변경**, 5 modules OK, **1163 / 1163 passed**, 660 keys OK | `0` |
| `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome forest` | Verify-Only 모드: 숲 8종 GLB **8 modules OK (0 violations)**, **1163 / 1163 passed**, 660 keys OK | `0` |
| `godot --headless --path . --script res://tools/profile_forest_regions.gd` | `4x4` `414.80ms`(192배치) / `5x5` `409.16ms`(125배치) / `20x20` `416.10ms`(8배치), `1867` 인스턴스·`206,310` 삼각형 불변, 5회 왕복 `builder_children=11`, `outdoor_nodes=133`, `orphan_delta=0` (0 누수) | `0` |

---

## 5. 수동 확인 체크리스트 (에디터 실행 시)

- [ ] `B1F` (`floor_id = 1`) 진입 시:
  - 석조 벽 3변형(`bank_a/b/c` — 주춧돌·원형 부조·상단 아치 몰딩)과 각진 코너 석주(`corner_outer`)가 천장(`2.2m`, 동일 2K 석조 재질)과 빈틈없이 맞물리는지 확인.
  - 벽걸이 호박색 랜턴(`prop_lantern_a`, `Y = 1.42m`)이 통로 시야를 가리지 않고 따뜻한 발광 포인트를 만들며, 원거리 청록 안개(`#1b3140`, `7~24m`) 및 호박색 횃불(`#ffba6b`)과 보색 대비를 이루는지 확인.
  - `(6,3)`~`(7,5)` `"water"` 태그 구간이 청록빛 반사 바닥(`#2b8a8e`, `roughness = 0.12`)으로 자연스럽게 구분되고, `B1F ↔ 숲(Floor 3)` 왕복 및 전투 화면 진입 시 프롭·조명·안개·UI Glow(`background_canvas_max_layer = 2`)가 완벽히 전환되는지 확인.
