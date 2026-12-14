# SPEC-27: 지하 저수조(`dungeon`, B1F) 레퍼런스 비주얼 매칭 — 아치 볼트·쿨톤 2K PBR·랜턴 국소 조명

- **작성일**: 2026-12-14
- **대상 엔진 / 툴**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`, 단일 `WorldEnvironment` · `background_canvas_max_layer = 2`) · Blender 5.3.1 (`D:\Blender Foundation\Blender 5.3\blender.exe`) · Python 3
- **선행 완료 기준**: `SPEC-26` (`test_runner.gd` **106 suites / 1163 assertions**, `validate_localization.py` **660 keys**, `validate_3d_modules.gd` 숲 8종 + 던전 5종 OK)
- **목적**: `SPEC-26` 적용 스크린샷(`image_797b89.jpg`)과 레퍼런스(`고요한 지하 저수조 탐험.png`) 간의 5대 시각 격차(황토색 쏠림, 평면 박스 천장, 횃불 일괄 주황광, 원거리 청록 안개 부족, 매트한 바닥)를 해소해 **차가운 청회색 석조 아치 + 랜턴 주변 국소 호박색 하이라이트 + 근거리 청록 물안개 + 젖은 판석 반사**를 구현한다.

## 1. 목표, 범위 및 명시적 비목표

### 1.1 구현 목표
1. **아치형 천장 볼트·리브 구조 (`2.55m` 천장 + `vault_rib.glb`)**:
   - `dungeon` 실내 천장 높이를 `2.20m → 2.55m`로 상향(문 높이 `2.20m` 유지, 문 상단 `2.20~2.55m` 인방 석재 마감으로 틈새 0건).
   - `build_dungeon_modules.py`의 `bank_a/b/c`, `corner_outer` 높이를 `2.55m`로 맞추고 벽 상단(`Y = 1.95~2.55m`)에 아치 시작부 코벨(Corbel)을 보강하며, 통로를 가로지르는 **석조 아치 리브(`vault_rib.glb`)**를 신규 생성한다.
   - `DungeonEdgePlanner`가 양옆이 벽으로 막힌 통로 타일에 결정론적 간격(`vault_rib_stride = 2`)으로 `vault_ribs` 배치 목록을 산출하고, `DungeonBuilder`가 `ModularVaultRibs`(`MultiMeshInstance3D`)로 일괄 렌더링한다.
2. **난색(랜턴) vs 한색(석벽·안개) 조명 분리**:
   - 플레이어 `TorchLight`의 과도한 주황빛을 낮춰 부드러운 중성 보조광(`#ffe2c4`, `energy = 0.62`, `range = 5.5`)으로 조정하고, 차가운 청회색 환경광(`#466e85`, `energy = 0.62`)으로 기본 석벽 톤을 차갑게 잡는다.
   - `DungeonBuilder`가 `LanternLights` 컨테이너 아래에 그림자 없는 경량 `OmniLight3D` (`shadow_enabled = false`, `#ff9430`, `energy = 1.15`, `range = 3.2`)를 결정론적 간격(`lantern_light_stride = 2`, 최대 `24`개 상한)으로 배치해 랜턴 주변 벽면과 젖은 바닥에만 따뜻한 호박색 빛이 고이게 한다.
   - `prop_lantern_a.glb` 유리 발광을 `#ff8c24` / `emission_energy_multiplier = 2.4`로 강화해 HDR Glow의 은은한 난색 후광을 유도한다.
3. **청록 물안개 근거리화 & 쿨톤 2K PBR·젖은 바닥 반사**:
   - `dungeon` 안개를 `#2d6375`, `fog_depth_begin = 3.5m`, `fog_depth_end = 15.0m`로 당겨 3~6칸 앞 복도가 레퍼런스처럼 밝은 청록빛 안개에 잠기게 한다.
   - `BiomeConfig`에 `pbr_wall_rock_scale: float = 1.8` (`dungeon = 1.4`, `forest = 1.8`)을 추가해 던전 석재 블록 크기를 레퍼런스 비율에 맞춘다.
   - `tools/generate_pbr_maps.py`의 `floor` 거칠기 범위를 젖은 판석 기준(`0.20~0.45`)으로 조정하고, 사용자가 배치할 쿨 슬레이트 2K 원화(`Dungeon_Cistern_2K_PBR_v2.zip`)를 `res://assets/textures/dungeon/pbr_2k/`에 비파괴 적용한다.
4. **수로(`WaterFloorMesh`) 시인성 강화**:
   - `WaterFloorMesh` 재질에 청록 반사·약발광(`albedo #1f9e9e`, `emission #167a82`, `emission_energy = 0.35`, `roughness = 0.06`, `metallic = 0.08`)을 적용해 어두운 복도에서도 수로가 선명히 빛나게 한다.

### 1.2 명시적 비목표 (Non-Goals — 본 스펙에서 절대 구현 금지)
- 레퍼런스의 중앙 우물, 나무 통·벤치·물병, 천장 채광창(`EventProps`)은 본 스펙에서 자동 생성하지 않는다(사용자 별도 배치 영역 유지).
- `floor_id = 3` (`forest`)의 8종 모듈, 2K PBR 9장, 1867 인스턴스 수량, `sun_rotation_degrees`, `SwampFloorMesh`, `profile_forest_regions.gd` 결과는 일절 변경하지 않는다.
- `PlayerController`, `AutomapUI`, `SaveManager`, UI/로컬라이제이션 CSV(`660 keys`), 단일 Autoload(`LocalizationManager`), 단일 `WorldEnvironment`(`background_canvas_max_layer = 2`), `use_pixel_filter = false`는 변경하지 않는다.

## 2. 파일 변경 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://tools/blender/build_dungeon_modules.py` | 수정 | `bank_a/b/c`, `corner_outer` 높이 `2.55m` + 상단 아치 코벨 보강, `prop_lantern_a` 발광 강화(`#ff8c24`, `2.4`), `vault_rib.glb` 신규 생성 추가 |
| `res://assets/models/dungeon/*.glb` | 갱신/신규 | `bank_a/b/c`, `corner_outer`, `prop_lantern_a` 재생성 + `vault_rib.glb` 신규 추가 (총 6종) |
| `res://tools/generate_pbr_maps.py` | 수정 | `floor` 거칠기 맵 출력 범위를 젖은 판석(`0.20~0.45`)으로 조정 (기존 `rock` 매트 범위 유지) |
| `res://scripts/data/biome_config.gd` | 수정 | `indoor_ceiling_height`, `enable_modular_vault_ribs`, `vault_rib_stride`, `pbr_wall_rock_scale`, `lantern_light_*`, `water_floor_emission_*` 필드 추가 및 `dungeon` 프리셋 수치 갱신 (`forest` 무변경) |
| `res://scripts/core/asset_registry.gd` | 수정 | `load_pbr_material()`에 선택적 `triplanar_scale` 파라미터 지원 (기본 `1.8`, `dungeon` `1.4`) |
| `res://scripts/systems/dungeon_edge_planner.gd` | 수정 | `plan_edges()`에 `vault_ribs: Array[Dictionary]` 산출 추가 (양벽 통로 타일 감지 + `vault_rib_stride` 결정론적 배치) |
| `res://scripts/dungeon_builder.gd` | 수정 | `CeilingMesh` 높이 `indoor_ceiling_height` 반영, 실내 문 상단 `2.20~2.55m` 인방 마감, `ModularVaultRibs` 빌드, `LanternLights` 경량 `OmniLight3D`(최대 24개, 층 전환 시 완전 정리), `WaterFloorMesh` 약발광·저거칠기 적용 |
| `res://scripts/environment_controller.gd` | 수정 | `dungeon` 청회색 환경광(`#466e85`, `0.62`), 중성 보조 `TorchLight`(`#ffe2c4`, `0.62`, `5.5m`), 밝은 청록 안개(`#2d6375`, `3.5~15.0m`), `SSAO`(`0.72`/`1.35`) 반영 (`background_canvas_max_layer = 2` 엄격 보존) |
| `res://tools/validate_3d_modules.gd` | 수정 | `dungeon` 6종(`vault_rib.glb` 포함) 및 `2.55m` 실내 벽/코너 높이 규격 검수 지원 |
| `res://scripts/tests/test_runner.gd` | 수정 | SPEC-27 신규 헤드리스 테스트 스위트 4종(Suites 107~110) 추가 (기존 106 suites / 1163 assertions 회귀 유지) |
| `res://docs/SPEC_27_LOG.md` | 신규 | 구현 완료 후 Antigravity가 자동 작성하는 SPEC-27 구현 및 검증 로그 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | 구현 완료 후 Antigravity가 SPEC-27 마일스톤 및 최신 기준선으로 갱신 |

## 3. 지하 저수조 6종 모듈 및 아치 볼트 규격

### 3.1 `vault_rib.glb` 설계 계약 (`build_dungeon_modules.py`)
- **역할**: 통로 천장을 가로지르는 석조 배럴 볼트 아치 리브(Segmental Stone Arch Rib).
- **좌표계 및 치수**:
  - 원점 `(0, 0, 0)` = 해당 타일 바닥 중앙, Y-up.
  - 폭 `X`: `-1.00m ~ +1.00m` (`size.x == 2.00m ± 0.02`, 양쪽 벽 상단에 빈틈없이 맞물림).
  - 높이 `Y`: 양쪽 끝(하부 스프링잉) `Y = 1.88m`에서 부드럽게 아치 곡선을 그리며 중앙 정점(Crown) `Y = 2.55m`에 도달(`min_y >= 1.85m`, `max_y <= 2.58m`). 중앙부 하단 내경은 `Y >= 2.30m` 이상을 유지해 `Y = 1.144m` 카메라 시야를 전혀 가리지 않는다.
  - 두께 `Z`: `-0.14m ~ +0.14m` (`size.z ≈ 0.28m`), 쐐기석(Voussoir) 분할 베벨과 중앙 쐐기돌(Keystone) 실루엣 포함.
  - UV 매핑 및 `rock` 재질 슬롯 1개 이상 필수 (`DungeonBuilder`가 `rock` 2K PBR `material_override` 비파괴 적용).

### 3.2 `bank_a/b/c`, `corner_outer`, `prop_lantern_a` 갱신 규격
- `bank_a/b/c.glb`, `corner_outer.glb`: `min_y = -0.06m`, `max_y = 2.55m` (`size.y ≈ 2.61m`).
- `Y < 2.10m` 구간 돌출 상한(`bank* ≤ 0.24m`, `corner_outer < 0.36m`)은 기존과 동일하게 엄수하고, `Y = 2.10~2.55m` 상단 코벨/아치 받침만 최대 `0.36m`까지 완만히 돌출시켜 `vault_rib.glb`와 자연스럽게 이어지게 한다.
- `prop_lantern_a.glb`: 유리부 `Emission #ff8c24`, `emission_energy_multiplier = 2.4`로 상향(부착 높이 `Y = 1.42m`, `-Z ≤ 0.30m` 유지).

### 3.3 `DungeonEdgePlanner.plan_edges()` 아치 리브 배치 규칙
- `enable_modular_vault_ribs == true`일 때만 실행(`forest`에서는 빈 배열).
- 각 이동 가능 타일 `(x, y)` 중 문(`DOOR`)이 아닌 칸에 대해:
  - 남북이 벽(`is_wall(x, y-1) && is_wall(x, y+1)`)이고 동서가 열린 통로 → `rot_y = PI * 0.5` (동서 통로를 가로지르는 아치)
  - 동서가 벽(`is_wall(x-1, y) && is_wall(x+1, y)`)이고 남북이 열린 통로 → `rot_y = 0.0` (남북 통로를 가로지르는 아치)
  - 결정론적 간격 필터: `(x + y) % max(1, vault_rib_stride) == 0` (`dungeon` 기본 `stride = 2`).

## 4. 조명·안개·재질 정합성 수치 (`dungeon` 프리셋)

| 파라미터 | `SPEC-26` | `SPEC-27` 확정값 | 비고 |
| :--- | :--- | :--- | :--- |
| `indoor_ceiling_height` | `2.20` | **`2.55`** | 문 높이 `2.20m` 유지 + 상단 인방 마감 |
| `pbr_wall_rock_scale` | `1.8` | **`1.4`** | `forest`는 `1.8` 유지 |
| `ambient_light_color` / `energy` | `#2c4254` / `0.42` | **`#466e85` / `0.62`** | 쿨 슬레이트 기본 톤 확보 |
| `TorchLight` color / energy / range | `#ffba6b` / `1.2` / `8.0` | **`#ffe2c4` / `0.62` / `5.5`** | 벽 전체 주황 과포화 방지 |
| `LanternLights` (`OmniLight3D`) | 없음 | **`#ff9430` / `1.15` / `3.2m`** | `shadow_enabled = false`, `stride = 2`, 최대 `24`개 |
| `fog_light_color` | `#1b3140` | **`#2d6375`** | 밝은 청록 지하 저수조 안개 |
| `fog_depth_begin` / `end` | `7.0` / `24.0` | **`3.5` / `15.0`** | 3~6칸 앞 복도에서 확실한 청록 원근감 |
| `SSAO` radius / intensity | `0.75` / `1.45` | **`0.72` / `1.35`** | 아치·벽돌 틈 음영 자연스럽게 유지 |
| `WaterFloorMesh` | `#2b8a8e`, `rough 0.12` | **`#1f9e9e`, `emit #167a82 (0.35)`, `rough 0.06`** | 청록 수로 시인성·수면 광택 확보 |

## 5. 수락 기준 및 자동화 검증

### 5.1 신규 헤드리스 테스트 스위트 (`res://scripts/tests/test_runner.gd`)
기존 **106 suites / 1163 assertions**에 아래 4개 스위트(Suites 107~110)를 추가한다.
1. **`test_spec27_dungeon_vault_rib_module_and_6_module_validation`**: `res://assets/models/dungeon/`의 6종 GLB(`bank_a/b/c`, `corner_outer`, `prop_lantern_a`, `vault_rib`)가 모두 정상 로드되고, `vault_rib`의 폭(`≈ 2.0m`)·하단 여유(`min_y >= 1.80m`)·UV/재질이 규격에 부합함을 검증.
2. **`test_spec27_dungeon_vault_ribs_plan_and_ceiling_255_build`**: `floor_id = 1` (`dungeon`) 빌드 시 `ModularVaultRibs` 인스턴스가 1개 이상 생성되고, `CeilingMesh`가 `Y = 2.55m`에 위치하며 문 상단 틈새 마감과 `pbr_wall_rock_scale == 1.4`가 적용됨을 검증.
3. **`test_spec27_dungeon_lantern_lights_budget_and_roundtrip_zero_leak`**: `floor_id = 1` 빌드 시 `LanternLights` 하위 `OmniLight3D`가 `1..24`개 범위이며 모두 `shadow_enabled == false`이고, `floor_id = 1 ↔ floor_id = 3` 3회 왕복 전환 시 `LanternLights` 잔존 및 `ObjectDB` 누수가 0임을 검증.
4. **`test_spec27_dungeon_cool_teal_fog_and_forest_regression_guard`**: `dungeon` 환경에 `fog_depth_begin == 3.5`, `fog_depth_end == 15.0`, `background_canvas_max_layer == 2`가 반영되고, `forest`(`floor_id = 3`)의 1867 인스턴스·`pbr_wall_rock_scale == 1.8`·`enable_modular_vault_ribs == false`가 100% 보존됨을 검증.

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
1. `res://docs/SPEC_27_LOG.md` 신규 작성 (변경 파일 표, 6종 던전 모듈 검수 표, `ModularVaultRibs`·`LanternLights` 수량, 자동화 검증 결과, 수동 체크리스트 포함)
2. `res://docs/PROJECT_CONTEXT.md` 갱신 (`SPEC-27` 완료 마일스톤, `vault_rib.glb`, `LanternLights`, `2.55m` 실내 아치 천장 및 최신 스위트·검증 수량 반영)
