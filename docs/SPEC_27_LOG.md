# SPEC-27 구현 로그 (지하 저수조 `dungeon`, B1F 레퍼런스 비주얼 매칭 — 아치 볼트·쿨톤 2K PBR·랜턴 국소 조명)

- **작성일**: 2026-12-14
- **기준 스펙**: `docs/SPEC_27_Dungeon_Cistern_Visual_Match.md`
- **엔진 / 툴 환경**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`, 단일 `WorldEnvironment` · `background_canvas_max_layer = 2`) · Blender 5.3.1 · Python 3 (Pillow 13.0.0 / NumPy 2.5.5)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://tools/blender/build_dungeon_modules.py` | 수정 | `bank_a/b/c`, `corner_outer` 높이를 `2.55m` (`min_y = -0.06m`, `size.y = 2.61m`)로 상향하고 `Y = 2.10~2.55m` 아치 시작 코벨 보강(`Y < 2.10m` 돌출 `≤ 0.24m` 엄수), `prop_lantern_a` 유리 발광 `#ff8c24` / `Emission Strength = 2.4` 강화, 11개 쐐기석(Voussoir)+중앙 쐐기돌(Keystone)+스팬드럴을 포함한 **`vault_rib.glb`** 신규 생성 추가 (`pbr_2k/rock_diff.jpg` 우선 참조) |
| `res://assets/models/dungeon/*.glb` | 갱신/신규 | `bank_a/b/c.glb`, `corner_outer.glb`, `prop_lantern_a.glb` 재생성 + **`vault_rib.glb`** 신규 추가 (총 6종) 및 Godot 4.7.2 임포트 완료 |
| `res://assets/textures/dungeon/pbr_2k/*.jpg` | 보존/재임포트 | 사용자 배치 쿨 슬레이트 2K PBR v2 6장(`rock_{diff,nor_gl,rough}.jpg`, `floor_{diff,nor_gl,rough}.jpg`, 모두 `2048 × 2048`)을 덮어쓰지 않고 100% 무변경 보존 후 3D 밉맵·OpenGL `+Y` 노멀맵으로 재임포트 완료 |
| `res://tools/generate_pbr_maps.py` | 수정 | `SLOT_PRESETS["floor"]` 거칠기 출력 범위를 젖은 판석 기준(`0.20~0.45`)으로 조정 (`rock` 매트 범위 `0.75~0.95` 유지) |
| `res://scripts/data/biome_config.gd` | 수정 | `indoor_ceiling_height`, `enable_modular_vault_ribs`, `modular_vault_rib_paths`, `vault_rib_stride`, `lantern_lights_enabled`, `lantern_light_{color,energy,range,stride,max_count}`, `water_floor_emission_{color,energy}`, `pbr_wall_rock_scale` `@export` 추가 및 `dungeon` 프리셋 SPEC-27 §4 수치 반영 (`forest` 회귀 무변경, `pbr_wall_rock_scale = 1.8`) |
| `res://scripts/core/asset_registry.gd` | 기존 호환 확인 | `load_pbr_material()`가 이미 선택적 `triplanar_scale` 파라미터(기본 `1.8`, `dungeon` `1.4` → `uv1_scale = Vector3.ONE / triplanar_scale`)를 완벽 지원해 코드 변경 없이 연동 완료 |
| `res://scripts/systems/dungeon_edge_planner.gd` | 수정 | `generate()`에 `enable_modular_vault_ribs`/`vault_rib_stride`/`vault_rib_variant_count` 옵션 추가 및 양벽 통로 비-문 타일 대상 결정론적 `vault_ribs: Array[Dictionary]` 산출 구현 (`forest` 빈 배열) |
| `res://scripts/dungeon_builder.gd` | 수정 | 실내 `CeilingMesh` 높이 `indoor_ceiling_height` (`2.55m`) 적용, 문 높이 `2.20m` 유지 + 상단 `2.20~2.55m` 인방 마감 `DoorLintelMesh`(2K `rock` PBR 공유, 틈새 0건), `OutdoorProps/ModularVaultRibs` 빌드(`rock` PBR `pbr_wall_rock_scale` 적용), 그림자 없는 경량 `LanternLights` (`OmniLight3D`, `shadow_enabled = false`, 최대 `24`개, 층 전환 시 완전 정리), `WaterFloorMesh` 저거칠기(`0.06`)·메탈릭(`0.08`)·약발광(`#167a82`, `0.35`) 적용 |
| `res://scripts/environment_controller.gd` | 수정 | `_apply_torch_light()`에 `torch_range` (`5.5m`) 적용 및 `dungeon` 청회색 환경광(`#466e85`, `0.62`), 중성 보조 `TorchLight`(`#ffe2c4`, `0.62`, `5.5m`), 근거리 청록 안개(`#2d6375`, `3.5~15.0m`), `SSAO`(`0.72`/`1.35`) 반영 (`background_canvas_max_layer = 2` 및 단일 `WorldEnvironment` 엄격 보존) |
| `res://tools/validate_3d_modules.gd` | 수정 | `vault*` 접두사 모듈 검수(`_validate_vault_module()`: 폭 `2.0m ± 0.02`, `min_y >= 1.80m`, `max_y <= 2.60m`, `0.05 < size.z <= 0.60`, UV+재질) 추가 및 `dungeon` 6종(`2.55m` 벽/코너 포함) 검수 완료 |
| `res://scripts/tests/test_runner.gd` | 수정 | 기존 SPEC-23/26 던전 회귀 단언을 SPEC-27 기준(`2.55m`, 근거리 청록 안개, SSAO `0.72/1.35`)으로 갱신 + SPEC-27 신규 스위트 4종(Suites 107~110, 신규 10 assertions) 추가 → 총 **110 suites / 1173 passed, 0 failed** |
| `res://docs/SPEC_27_LOG.md` | 신규 | 본 SPEC-27 구현 및 검증 로그 작성 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | SPEC-27 마일스톤, `vault_rib.glb`, `2.55m` 실내 아치 천장·`DoorLintelMesh`, `LanternLights`, 쿨톤 2K PBR·근거리 청록 안개 및 최신 기준선(`110 suites / 1173 assertions`) 반영 |

---

## 2. 지하 저수조 6종 석조 모듈 검수 표 (`validate_3d_modules.gd --biome dungeon`)

| 모듈 파일 | 배치 슬롯 | 삼각형 수 | 치수 (`size.x × size.y × size.z`) | 수직 범위 / `Y<2.10 max_d` | 서페이스 / 규격 판정 | Verify-Only 무변경 해시 |
| :--- | :--- | ---: | :--- | :--- | :---: | :--- |
| `bank_a.glb` | `ModularWalls` (`V0`) | `1,508` | `2.0000 × 2.6100 × 0.5300` | `[-0.0600..2.5500]` / `0.2183m` | `1` / **OK** (`uv+mat=OK`) | `E6C1011A6070...` (`330,480 B`) |
| `bank_b.glb` | `ModularWalls` (`V1`, 원형 부조) | `1,508` | `2.0000 × 2.6100 × 0.5300` | `[-0.0600..2.5500]` / `0.2183m` | `1` / **OK** (`uv+mat=OK`) | `4DA67AEFFBD5...` (`314,228 B`) |
| `bank_c.glb` | `ModularWalls` (`V2`, 습기 턱·요철) | `1,508` | `2.0000 × 2.6100 × 0.5300` | `[-0.0600..2.5500]` / `0.2183m` | `1` / **OK** (`uv+mat=OK`) | `559602E128AC...` (`332,116 B`) |
| `corner_outer.glb` | `ModularCorners` (각진 석주+상단 코벨) | `172` | `0.7200 × 2.6100 × 0.7200` | `[-0.0600..2.5500]` / `0.2457m` | `1` / **OK** (`uv+mat=OK`) | `E695B1725C9C...` (`273,068 B`) |
| `prop_lantern_a.glb` | `ModularEdgeProps` (`Y=1.42m`) | `320` | `0.1571 × 0.3700 × 0.2685` | `[-0.1200..0.2500]` / `0.2085m` | `2` (주철+`#ff8c24` `2.4`) / **OK** | `790F4ACA073C...` (`18,120 B`) |
| `vault_rib.glb` | `ModularVaultRibs` (`stride=2`) | `264` | `2.0000 × 0.6700 × 0.2900` | `[+1.8800..2.5500]` (중앙 여유 `2.310m`) | `1` / **OK** (`uv+mat=OK`) | `4C7B939AF975...` (`277,480 B`) |

---

## 3. B1F (`floor_id = 1`) 실배치 수량 및 조명·재질 검증 요약

- **모듈형 3D 구조물**:
  - `ModularWalls = 342` (3변형 `bank_a/b/c`, 2K `rock` PBR `triplanar_scale = 1.4`)
  - `ModularCorners = 115` (`corner_outer`, 2K `rock` PBR 공유)
  - **`ModularVaultRibs = 29`** (양벽 비-문 통로 `(x + y) % 2 == 0` 결정론적 배치, 2K `rock` PBR 공유)
  - `ModularEdgeProps = 87` (벽걸이 호박색 발광 랜턴 `Y = 1.42m`, 발광 강도 `2.40 >= 2.0`)
- **국소 랜턴 조명 (`DungeonBuilder/LanternLights`)**:
  - **`24`개** 그림자 없는 `OmniLight3D` (`shadow_enabled = false`, `#ff9430`, `energy = 1.15`, `omni_range = 3.2m`, `stride = 2`, 상한 `24`개 준수).
  - `Floor 1 ↔ Floor 3` 3회 연속 왕복 시 Floor 3에서 `LanternLights` / `ModularVaultRibs` / `DoorLintelMesh` 잔존 0건, 복귀 시 동일 수량(`24` / `29`) 및 `ObjectDB` 누수 `0`건 확인.
- **실내 천장·문·바닥·수로**:
  - `CeilingMesh` 높이 `Y = 2.55m`, `DoorMesh` 높이 `2.20m` 유지, `DoorLintelMesh`가 `Y = 2.20..2.55m` 상단 인방을 공유 2K `rock` PBR로 마감 (`last_wall_quad_count == 0`).
  - `FloorMesh = 195` + `WaterFloorMesh = 4` (`== 199` 이동 가능 칸, 중복 `0`건); `WaterFloorMesh`에 `#1f9e9e`, `roughness = 0.06`, `metallic = 0.08`, 발광 `#167a82` (`0.35`) 적용.
  - 사용자 배치 쿨 슬레이트 2K PBR v2 6장(`floor_diff/nor_gl/rough.jpg`, `rock_diff/nor_gl/rough.jpg`)은 `2026-12-14 02:24:54~56` 타임스탬프 및 SHA-256 해시 100% 무변경 보존 확인.
- **환경 대비 및 숲 회귀 보존**:
  - `dungeon`: 환경광 `#466e85` (`0.62`), 중성 보조 `TorchLight` `#ffe2c4` (`0.62`, `5.5m`), 근거리 청록 안개 `#2d6375` (`3.5~15.0m`), `SSAO` (`0.72`/`1.35`), 단일 `WorldEnvironment` 및 `background_canvas_max_layer = 2` 불변.
  - `forest` (`floor_id = 3`): 8종 모듈, 2K PBR 9장, `pbr_wall_rock_scale = 1.8`, `1,867` 인스턴스, `sun_rotation_degrees = (-60, -32, 0)`, `SwampFloorMesh`, `ModularVaultRibs == null`, `LanternLights == null` 100% 보존.

---

## 4. 자동화 검증 결과 (필수 6종 전부 exit code `0`, 스크립트 오류 0건)

| 명령 | 검증 결과 | exit code |
| :--- | :--- | :---: |
| `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon -RebuildBase` | Blender 5.3 6종 GLB 생성 → Godot `--import` 0오류 → `validate_3d_modules.gd --biome dungeon` **6 modules OK (0 violations)** → `test_runner.gd` **110 suites / 1173 passed, 0 failed** → `validate_localization.py` **660 keys OK** | `0` |
| `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon` | Verify-Only 모드: 6종 `.glb` 및 2K PBR 6장 **SHA-256 해시·수정 시각 100% 무변경**, 6 modules OK, **1173 / 1173 passed (0 leaks)**, 660 keys OK | `0` |
| `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome forest` | Verify-Only 모드: 숲 8종 GLB **8 modules OK (0 violations)**, **1173 / 1173 passed**, 660 keys OK | `0` |
| `godot --headless --path . --script res://scripts/tests/test_runner.gd` | **110 suites / 1173 passed, 0 failed** (신규 Suites 107~110 통과, 종료 시 ObjectDB/리소스 누수 0건) | `0` |
| `python tools/validate_localization.py` | **660 string keys OK** (7 CSV, 1 dialog, 12 master JSON 무결성 통과) | `0` |
| `godot --headless --path . --script res://tools/profile_forest_regions.gd` | `4x4` `422.34ms`(192배치) / `5x5` `420.80ms`(125배치) / `20x20` `417.94ms`(8배치), `1,867` 인스턴스·`206,310` 삼각형 불변, 5회 왕복 `builder_children=11`, `outdoor_nodes=133`, `orphan_delta=0` (0 누수) | `0` |

---

## 5. 수동 확인 체크리스트 (에디터 실행 시)

- [ ] `B1F` (`floor_id = 1`) 진입 시:
  - 통로 천장이 `2.55m`로 높아지고 양벽 사이를 가로지르는 배럴 볼트 석조 아치 리브(`vault_rib.glb`, `29`개)가 상단 코벨과 빈틈없이 이어지며 시야(`Y = 1.144m`)를 가리지 않는지 확인.
  - 문 타일(`2.20m`) 상단 `2.20~2.55m`가 `DoorLintelMesh`로 자연스럽게 마감되어 천장 틈새가 보이지 않는지 확인.
  - 기본 석벽·아치·젖은 판석 바닥이 차가운 청회색(`#466e85` 환경광 + 쿨 슬레이트 2K PBR, `pbr_wall_rock_scale = 1.4`)을 유지하고, 벽걸이 랜턴(`prop_lantern_a`, `#ff8c24` `2.4`) 주변 벽과 바닥에만 따뜻한 호박색 하이라이트(`LanternLights` `24`개)가 국소적으로 고이는지 확인.
  - 3~6칸 앞 복도가 밝은 청록 물안개(`#2d6375`, `3.5~15.0m`)에 잠기고, `(6,3)`~`(7,5)` 수로(`WaterFloorMesh`, `#1f9e9e` + `#167a82` 약발광 + `roughness 0.06`)가 또렷하게 빛나는지 확인.
- [ ] `B1F ↔ 에메랄드 숲(Floor 3)` 왕복 및 전투 화면 진입 시:
  - Floor 3 숲의 기존 비주얼(8종 모듈, 2K PBR `1.8m`, `1,867` 인스턴스, 늪지/햇살)이 전혀 변하지 않았는지 확인.
  - 전투 진입 시 `background_canvas_max_layer = 2` HDR Glow 및 UI 가독성이 정상 유지되는지 확인.
