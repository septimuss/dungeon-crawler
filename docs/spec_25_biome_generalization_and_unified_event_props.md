# SPEC-25: 바이옴 일반화(의도적 생략 vs 폴백 분리) 및 실내외 공통 이벤트 3D 오브젝트 배치 파이프라인

- **작성일**: 2026-12-14
- **대상 엔진 / 툴**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`, 단일 `WorldEnvironment` · `background_canvas_max_layer = 2`)
- **선행 완료 기준**: `SPEC-24` (`test_runner.gd` **98 suites / 1145 assertions**, `validate_localization.py` **660 keys**, `validate_3d_modules.gd` **8 modules OK**)
- **목표 워크플로**: 레퍼런스 이미지 기반으로 임의의 신규 바이옴(석조·동굴·유적·사막 등) 기본 틀을 조립한 뒤, 사용자가 실내·실외 구분 없이 이벤트용 3D 오브젝트를 별도로 설계·배치할 수 있는 기반 구조 완성

---

## 1. 목표, 범위 및 명시적 비목표

### 1.1 구현 목표
1. `DungeonBuilder`에 남아 있는 **숲 전용 폴백 하드코딩**(나무 GLB가 비어 있으면 무조건 절차적 숲 원기둥·수관이 생성되는 문제)을 제거하여, `BiomeConfig` 설정만으로 **의도적 레이어 생략(OFF)**과 **파일 누락 폴백**을 명확히 분리한다.
2. 현재 야외(`use_modular_edges`) 경로에 묶여 있던 **이벤트 3D 오브젝트(`EventProps`) 생성·조회·가시성 제어·바닥 마커 자동 숨김** 로직을 **실내(`dungeon`)·실외(`forest`) 공통 단계**로 승격한다.
3. 사용자가 한 이벤트 칸에 여러 개의 3D 오브젝트(예: 제단 + 양옆 화로)를 위치·회전·스케일·광원과 함께 선언적으로 배치할 수 있도록 확장하고, 1회성 완료 이벤트(`triggered_events`)의 표시 상태 복원 및 다중 바이옴 검수 CLI(`--biome`)를 지원한다.

### 1.2 포함 범위
1. **`BiomeConfig` 레이어별 명시적 토글 확장**:
   - `enable_modular_walls: bool = true`
   - `enable_modular_corners: bool = true`
   - `enable_modular_trees: bool = false` (`forest`만 `true`)
   - `enable_procedural_tree_fallback: bool = false` (`forest`만 `true` — 타 바이옴에서 숲 원기둥 누출 원천 차단)
   - `enable_procedural_canopy: bool = false` (`forest`만 `true` — 타 바이옴에서 숲 수관 누출 원천 차단)
   - `enable_modular_edge_props: bool = true`
   - `modular_bank_foliage_enabled: bool = false` (기본값 `false`, `forest`만 `true`)
2. **`DungeonBuilder` 실내·실외 공통 `EventProps` 파이프라인 승격**:
   - `EventProps` 컨테이너(`event_props_root: Node3D`, 이름 `"EventProps"`)를 `DungeonBuilder` 직속 공통 노드로 배치하고, `build_floor()` 시 실내(`is_outdoor == false`)와 실외(`is_outdoor == true`) 모두에서 한 번만 실행하며 층 전환 시 동기 `free()`로 완전 정리.
   - 기존 단일 프롭 필드(`prop_scene`, `prop_fallback`, `prop_offset`, `prop_rotation_degrees`, `prop_scale`, `prop_light_color`, `prop_light_energy`, `prop_light_range`) 100% 하위 호환 유지 + 신규 다중 프롭 배열 **`props: Array[Dictionary]`** 및 **`hide_when_triggered: bool = false`** 지원.
   - 실내·실외 무관하게 3D `EventProp`이 1개 이상 생성된 이벤트 칸은 기존 바닥 임시 평면 마커 패드를 자동 생략(중복 생성 0건).
   - `get_event_prop_node(event_id: String) -> Node3D`, `set_event_prop_visible(event_id: String, is_visible: bool) -> void`, `sync_triggered_event_props(triggered_ids: Dictionary) -> void` API 제공.
3. **`MapData` 예약 칸 확장 (`extra_reserved_cells`)**:
   - 이벤트 칸 외에 사용자가 층 데이터에 추가 비움 좌표(`extra_reserved_cells: Array[Vector2i]`, 기본 빈 배열)를 지정할 수 있게 하고, `DungeonEdgePlanner.generate()`에 자동 전달해 주변 자동 장식만 깔끔하게 비워주도록 연동.
4. **다중 바이옴 검수 CLI 확장 (`tools/validate_3d_modules.gd` & `tools/build_3d_modules.ps1`)**:
   - `validate_3d_modules.gd`가 `-- --biome <name>` (기본값 `"forest"`) 인자를 받아 `res://assets/models/<biome>/`를 검수하도록 일반화(해당 폴더 미존재 시 `SKIP`, exit `0`).
   - `build_3d_modules.ps1`에 `-Biome <name>` (기본값 `"forest"`) 파라미터 추가.
5. **헤드리스 자동 회귀 테스트 (`test_runner.gd` Suites 99~102) 추가**.

### 1.3 명시적 비목표 (Non-Goals — 본 스펙에서 절대 구현 금지)
- 신규 바이옴(석조 던전·동굴·사막 등)의 실제 3D `.glb` 모델이나 2K 텍스처 제작은 본 스펙 범위가 아니다(`floor_id = 1, 2` `dungeon`은 `use_modular_edges = false` 유지).
- 개별 자동 배치 항목(328개 벽·132개 풀 등)을 수동 숨김/교체하는 `overrides.json` / `DungeonPlacementResolver`는 구현하지 않는다.
- `PlayerController`, `AutomapUI`, `EnvironmentController`, `SaveManager`, UI 및 로컬라이제이션 CSV(`660 keys`), 단일 Autoload(`LocalizationManager`), 단일 `WorldEnvironment`(`background_canvas_max_layer = 2`), `use_pixel_filter = false`는 변경하지 않는다.

---

## 2. 파일 변경 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/biome_config.gd` | 수정 | 레이어별 명시적 활성화/생략 `@export` 필드 추가 (`enable_modular_walls`, `enable_modular_corners`, `enable_modular_trees`, `enable_procedural_tree_fallback`, `enable_procedural_canopy`, `enable_modular_edge_props`); `forest` 프리셋에만 나무/수관/덤불/절차적 폴백 `true` 명시 |
| `res://scripts/map_data.gd` | 수정 | 층별 선택적 `extra_reserved_cells` 조회 헬퍼 `get_floor_extra_reserved_cells(floor_id: int) -> Array[Vector2i]` 추가 (기존 층 데이터 100% 하위 호환) |
| `res://scripts/dungeon_builder.gd` | 수정 | 숲 전용 폴백 하드코딩 제거(바이옴 명시 토글 준수), `EventProps`를 실내·실외 공통 `DungeonBuilder/EventProps` 단계로 승격, 단일+다중 `props` 배열·`prop_rotation_degrees`/`prop_scale`/`hide_when_triggered` 지원, 실내·실외 공통 바닥 마커 자동 생략, `sync_triggered_event_props()` 추가 |
| `res://scripts/event_manager.gd` | 수정 | 1회성 이벤트 완료(`triggered_events` 기록) 시 해당 이벤트의 `hide_when_triggered == true`이면 `dungeon_builder.set_event_prop_visible(event_id, false)` 안전 호출 (미연결 시 무시) |
| `res://tools/validate_3d_modules.gd` | 수정 | `-- --biome <name>` CLI 인자 지원 (기본값 `"forest"`, 대상 폴더/GLB 미존재 시 `SKIP` exit `0`) |
| `res://tools/build_3d_modules.ps1` | 수정 | `-Biome <name>` (기본값 `"forest"`) 파라미터 추가 및 `validate_3d_modules.gd` / `-NormalizeRaw` 경로에 연동 (Verify-Only 기본 보호 유지) |
| `res://scripts/tests/test_runner.gd` | 수정 | 기존 `OutdoorProps/EventProps` 경로 참조가 있다면 공통 `EventProps` API(`get_event_prop_node` / `event_props_root`)로 정합성 갱신 + SPEC-25 신규 테스트 스위트 4종(Suites 99~102) 추가 |
| `res://docs/SPEC_25_LOG.md` | 신규 | 구현 완료 후 Antigravity가 자동 작성하는 SPEC-25 구현 및 검증 로그 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | 구현 완료 후 Antigravity가 SPEC-25 마일스톤 및 최신 기준선으로 갱신 |

---

## 3. 바이옴 일반화 규칙 (`BiomeConfig` & `DungeonBuilder`)

### 3.1 의도적 생략(OFF) vs 에셋 누락 폴백 구분표

| 레이어 | `enable_* == false` (의도적 생략) | `enable_* == true` + GLB 존재 | `enable_* == true` + GLB 누락 |
| :--- | :--- | :--- | :--- |
| **벽체 (`ModularWalls`)** | 평면 벽 유지 (모듈 생략) | 구역별 `MultiMesh` + 평면 생략 | 평면 벽 유지 (폴백) |
| **외각 코너 (`ModularCorners`)** | 생성 안 함 | 구역별 `MultiMesh` | 오류 없이 생략 |
| **나무 (`ModularTrees`)** | **생성 안 함 (숲 원기둥 절대 미생성)** | 구역별 `MultiMesh` | `enable_procedural_tree_fallback == true`일 때만 절차적 원기둥 생성, `false`면 생략 |
| **수관 (`FoliageMultiMesh` / `ModularCanopy`)** | **생성 안 함** | `plan.trees` 기준 수관 생성 | `enable_procedural_canopy == true`일 때만 절차적 수관 생성 |
| **벽면 덤불 (`ModularBankFoliage`)** | **생성 안 함** (`modular_bank_foliage_enabled == false`) | 구역별 알파 카드 생성 | 텍스처 미존재 시 생략 |
| **하단 소품 (`ModularEdgeProps`)** | 생성 안 함 | 구역별 `MultiMesh` | 오류 없이 생략 |

- 기존 `forest` 바이옴은 `enable_modular_trees = true`, `enable_procedural_tree_fallback = true`, `enable_procedural_canopy = true`, `modular_bank_foliage_enabled = true`를 유지하므로 **기존 `floor_id = 3`의 동작과 수량(1867 인스턴스)은 100% 동일하게 보존**된다.

---

## 4. 실내·실외 공통 `EventProps` 배치 스키마 (`MapData` & `DungeonBuilder`)

### 4.1 이벤트 딕셔너리 지원 포맷 (단일 + 다중 하위 호환)
1. **기존 단일 포맷 (SPEC-21/22 호환)**:
   ```gdscript
   {
       "id": "f1_plaque_01",
       "type": "message",
       "prop_scene": "res://assets/models/forest/event_flower.glb",
       "prop_fallback": "glow_flower",
       "prop_offset": Vector3(0.42, 0.0, -0.38),
       "prop_rotation_degrees": Vector3.ZERO, # 신규 선택
       "prop_scale": Vector3.ONE,             # 신규 선택
       "prop_light_color": Color("#5ce1e6"),
       "prop_light_energy": 0.65,
       "prop_light_range": 3.2,
       "hide_when_triggered": false           # 신규 선택
   }
   ```
2. **신규 다중 오브젝트 포맷 (`props` 배열 — 한 이벤트 칸에 여러 3D 오브젝트 배치)**:
   ```gdscript
   {
       "id": "b1_altar_01",
       "type": "message",
       "hide_when_triggered": false,
       "props": [
           {
               "name": "altar",
               "prop_scene": "res://assets/models/dungeon/event_altar.glb",
               "prop_fallback": "glow_flower",
               "prop_offset": Vector3(0.0, 0.0, -0.35),
               "prop_rotation_degrees": Vector3(0.0, 180.0, 0.0),
               "prop_scale": Vector3(1.0, 1.0, 1.0)
           },
           {
               "name": "brazier_l",
               "prop_scene": "res://assets/models/dungeon/event_brazier.glb",
               "prop_offset": Vector3(-0.55, 0.0, -0.25),
               "prop_light_color": Color("#ffaa55"),
               "prop_light_energy": 0.8,
               "prop_light_range": 3.5
           }
       ]
   }
   ```
   - `props` 배열이 비어 있지 않으면 배열의 각 항목을 `EventProps/<event_id>/<name 또는 prop_i>`로 생성한다. `props`와 단일 `prop_scene`이 동시에 있더라도 중복 생성하지 않도록 `props` 우선 규칙을 적용한다.

### 4.2 실내·실외 공통 실행 및 상태 복원
- `DungeonBuilder.build_floor(floor_id)`는 실내(`dungeon`)·실외(`forest`) 구분 없이 **공통 단계에서 1회 `_build_event_props(floor_id)`를 호출**한다.
- `DungeonBuilder` 직속 `EventProps` 노드(`event_props_root`) 하위에 이벤트 ID 이름의 `Node3D`를 생성하고, 층 전환 시 `_clear_existing_meshes()`에서 동기 `free()`로 완전히 정리한다.
- `EventProps/<event_id>`가 1개 이상의 3D 자식을 생성한 경우, 해당 좌표의 기존 평면 바닥 이벤트 마커는 실내·실외 모두 자동 생략한다.
- `sync_triggered_event_props(triggered_ids: Dictionary)`를 호출하면(층 빌드 직후 `GameState.triggered_events`가 존재할 때 자동 연동), `hide_when_triggered == true`이고 이미 완료된 이벤트의 `EventProps/<event_id>`를 `visible = false`로 숨긴다.

---

## 5. 다중 바이옴 검수 CLI (`validate_3d_modules.gd` & `build_3d_modules.ps1`)

- `godot --headless --path . --script res://tools/validate_3d_modules.gd` → 기본 `forest` (`res://assets/models/forest/`) 검수 (기존 100% 호환).
- `godot --headless --path . --script res://tools/validate_3d_modules.gd -- --biome dungeon` → `res://assets/models/dungeon/` 검수 (폴더 또는 `.glb` 미존재 시 `SKIP: No 3D modules under res://assets/models/dungeon` 출력 후 exit `0`).
- `tools/build_3d_modules.ps1 -Biome forest` (기본값 `"forest"`): Verify-Only 기본 보호를 유지하며 지정된 바이옴으로 검증 및 `-NormalizeRaw` 대상 폴더를 연결한다.

---

## 6. 수락 기준 및 자동화 검증

### 6.1 신규 헤드리스 테스트 스위트 (`res://scripts/tests/test_runner.gd`)
기존 **98 suites / 1145 assertions**에 아래 4개 스위트(Suites 99~102)를 추가한다.
1. **`test_spec25_biome_intentional_omission_no_forest_leak`**: `use_modular_edges = true`, `enable_modular_trees = false`, `enable_procedural_tree_fallback = false`, `enable_procedural_canopy = false`, `modular_bank_foliage_enabled = false`로 설정한 비-숲 바이옴을 빌드했을 때 절차적 나무 줄기(`TrunkMultiMesh`), 수관(`FoliageMultiMesh`), 숲 덤불(`ModularBankFoliage`)이 **0개** 생성되고, 모듈 벽체·2K PBR만 정상 동작함을 검증.
2. **`test_spec25_unified_indoor_outdoor_event_props`**: 실내 `floor_id = 1` (`dungeon`, `use_modular_edges = false`)에 단일 3D 이벤트 프롭 및 다중 `props` 배열(`prop_rotation_degrees`, `prop_scale` 포함)을 주입해 빌드했을 때 `DungeonBuilder/EventProps`에 정상 생성되고, 해당 칸의 평면 바닥 마커가 자동 생략되며 `get_event_prop_node()` / `set_event_prop_visible()`가 동작함을 검증.
3. **`test_spec25_event_prop_triggered_visibility_and_cleanup`**: `hide_when_triggered = true` 이벤트가 `sync_triggered_event_props()`로 숨김 복원되고, `floor_id = 1 → 3 → 1` 왕복 전환 시 `EventProps` 잔존 노드 및 `ObjectDB` 누수가 `0`임을 검증.
4. **`test_spec25_extra_reserved_cells_and_forest_regression`**: `MapData`의 `extra_reserved_cells`가 `DungeonEdgePlanner` 예약 목록에 정상 병합되어 해당 위치의 자동 나무/소품을 비우면서도, 기본 `floor_id = 3` (`forest`)의 기존 1867 인스턴스·328 벽면·108 코너·88 나무 수량이 100% 보존됨을 검증.

### 6.2 필수 검증 명령 (전부 exit code `0` 필수)
```powershell
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1
godot --headless --path . --script res://tools/validate_3d_modules.gd -- --biome dungeon
godot --headless --path . --script res://tools/profile_forest_regions.gd
```

### 6.3 완료 보고 의무 (Antigravity 필수)
구현 및 위 검증 명령 통과 후, 반드시 아래 두 문서를 갱신한다:
1. `res://docs/SPEC_25_LOG.md` 신규 작성 (변경 파일 표, 바이옴 생략 검증·실내외 공통 `EventProps` 검증·다중 바이옴 CLI 검증 결과 포함)
2. `res://docs/PROJECT_CONTEXT.md` 갱신 (`SPEC-25` 완료 마일스톤, 공통 `EventProps`·바이옴 명시 토글·`--biome` CLI 및 최신 스위트·검증 수량 반영)
