# SPEC-25 구현 로그 (바이옴 일반화 · 의도적 생략 vs 폴백 분리 및 실내외 공통 이벤트 3D 오브젝트 배치 파이프라인)

- **작성일**: 2026-12-14
- **기준 스펙**: `docs/SPEC_25_Biome_Generalization_And_Unified_Event_Props.md`
- **엔진 / 툴 환경**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`, 단일 `WorldEnvironment` · `background_canvas_max_layer = 2`) · Python 3

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/biome_config.gd` | 수정 | 레이어별 명시적 활성화/생략 `@export` 6종(`enable_modular_walls = true`, `enable_modular_corners = true`, `enable_modular_trees = false`, `enable_procedural_tree_fallback = false`, `enable_procedural_canopy = false`, `enable_modular_edge_props = true`) 추가 및 `modular_bank_foliage_enabled` 기본값 `false`로 전환; `forest` 프리셋에만 나무/절차적 폴백/수관/덤불 `true` 명시 (`dungeon`은 `use_modular_edges = false` 유지) |
| `res://scripts/map_data.gd` | 수정 | 층별 선택적 추가 비움 좌표 조회 헬퍼 `get_floor_extra_reserved_cells(floor_id: int) -> Array[Vector2i]` 및 테스트/런타임 오버라이드 훅(`set_floor_extra_reserved_cells_override`, `set_floor_events_override`, 각 `clear_*`) 추가 (기존 `FLOORS` 100% 하위 호환) |
| `res://scripts/systems/dungeon_edge_planner.gd` | 수정 | `DungeonEdgePlanner.generate()`가 `MapData.get_floor_extra_reserved_cells(floor_id)`를 예약 집합(`reserved`) 및 클리어런스 대상에 자동 병합하도록 연동 |
| `res://scripts/dungeon_builder.gd` | 수정 | 숲 전용 절차적 원기둥/수관 폴백 하드코딩 제거(`BiomeConfig` 명시 토글 준수), `EventProps`(`event_props_root`)를 `DungeonBuilder` 직속 실내·실외 공통 단계로 승격 및 동기 `free()` 정리, 단일 + 다중 `props: Array[Dictionary]`(`props` 우선·중복 방지)·`prop_rotation_degrees`/`prop_scale`/`hide_when_triggered` 지원, 실내·실외 공통 바닥 평면 마커 자동 생략, `sync_triggered_event_props(triggered_ids)` 추가 및 `build_floor()` 시 `GameState.triggered_events` 자동 동기화 |
| `res://scripts/event_manager.gd` | 수정 | 1회성 이벤트 완료(`triggered_events` 기록 — 일반 이벤트 및 `dialog` 완료 모두) 시 `hide_when_triggered == true`이면 `dungeon_builder.set_event_prop_visible(event_id, false)` 안전 호출 (`dungeon_builder == null` 시 무시) |
| `res://tools/validate_3d_modules.gd` | 수정 | `-- --biome <name>` (기본값 `"forest"`) CLI 인자 파싱 추가; `res://assets/models/<biome>/` 대상 폴더 또는 `.glb` 미존재 시 `SKIP: No 3D modules under res://assets/models/<biome>` 출력 후 exit `0` |
| `res://tools/build_3d_modules.ps1` | 수정 | `-Biome <name>` (기본값 `"forest"`) 파라미터 추가 및 `validate_3d_modules.gd -- --biome <Biome>` / `-NormalizeRaw` 경로 연동 (Verify-Only 기본 GLB 보호 유지) |
| `res://scripts/tests/test_runner.gd` | 수정 | 기존 SPEC-20/21 테스트의 `EventProps` 공통 경로(`event_props_root`) 및 명시적 폴백 플래그 정합성 갱신 + SPEC-25 신규 테스트 스위트 4종(Suites 99~102, 신규 10개 assertions) 추가 → 총 **102개 스위트, 1155개 자동 검증 통과** |
| `res://docs/SPEC_25_LOG.md` | 신규 | 본 SPEC-25 구현 및 검증 로그 작성 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | SPEC-25 완료 마일스톤, 바이옴 명시 토글·실내외 공통 `EventProps`·`--biome` CLI 및 최신 검증 기준선(`102 suites / 1155 assertions`) 반영 |

---

## 2. 핵심 기능 검증 결과

### 2.1 바이옴 의도적 생략(OFF) vs 에셋 누락 폴백 분리 (Suite 99)
- `BiomeConfig.new()` 및 `dungeon` 기본값에서 `enable_modular_trees`, `enable_procedural_tree_fallback`, `enable_procedural_canopy`, `modular_bank_foliage_enabled`가 모두 `false`이고, `forest` 프리셋만 `true`임을 검증.
- 비-숲 모듈형 바이옴(`use_modular_edges = true`, 나무/폴백/수관/덤불/하단소품 `false`) 빌드 시 `TrunkMultiMesh`·`FoliageMultiMesh`·`ModularTrees`·`ModularCanopy`·`ModularBankFoliage`·`ModularEdgeProps`가 **0개** 생성되고, 모듈 벽체(328 인스턴스)·코너 및 2K PBR 오버라이드만 정상 동작함을 확인.
- `enable_modular_trees = true` + 누락 GLB + `enable_procedural_tree_fallback = false` 조합에서도 숲 원기둥이 누출되지 않음을 확인.

### 2.2 실내·실외 공통 `EventProps` 및 완료 상태 복원 (Suites 100 ~ 101)
- 실내 `floor_id = 1` (`dungeon`, `use_modular_edges = false`)에서 단일 프롭(`prop_offset`, `prop_rotation_degrees`, `prop_scale`)과 다중 `props` 배열(`altar` + `brazier_l`, 상위 `prop_scene` 동시 기재 시 `props` 우선·중복 0건)이 `DungeonBuilder/EventProps/<event_id>`로 생성되고, 3D 프롭이 배치된 칸(`(3, 1)`, `(5, 1)`)의 평면 바닥 마커가 자동 생략되며 일반 이벤트 칸(`(1, 2)`)은 유지됨을 확인.
- `EventManager.try_trigger()` 1회성 완료 시 `hide_when_triggered = true` 프롭만 즉시 숨겨지고 `hide_when_triggered = false` 프롭은 유지되며, 층 재빌드 시 `GameState.triggered_events` 기반 `sync_triggered_event_props()` 자동 복원 및 `1 → 3 → 1` 왕복 전환 0 누수 확인.

### 2.3 `extra_reserved_cells` 병합 및 기존 숲 100% 회귀 (Suite 102)
- `MapData.get_floor_extra_reserved_cells()`에 지정된 좌표가 `DungeonEdgePlanner`의 `reserved` 목록에 병합되어 해당 위치 자동 소품/나무를 깨끗이 비움을 확인.
- 기본 `floor_id = 3` (`forest`) 빌드 시 `ModularWalls = 328`, `ModularCorners = 108`, `ModularTrees = 88`, `ModularEdgeProps = 132`, `ModularBankFoliage = 507`, `FoliageMultiMesh = 704` 총 **1867 인스턴스** 및 공통 `DungeonBuilder/EventProps/f1_plaque_01`가 100% 동일 보존됨을 확인.

---

## 3. 자동화 검증 및 다중 바이옴 CLI 실행 결과 (`Godot v4.7.2-stable` · `Python 3`)

| 명령 | 결과 | exit code |
| :--- | :--- | :---: |
| `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1` | Verify-Only (`biome=forest`), `--import` 0오류, `validate_3d_modules.gd` **8 modules OK (0 violations)**, `test_runner.gd` **102 suites / 1155 passed, 0 failed (0 script errors, 0 exit leaks)**, `validate_localization.py` **660 keys OK** | `0` |
| `godot --headless --path . --script res://tools/validate_3d_modules.gd -- --biome dungeon` | `SKIP: No 3D modules under res://assets/models/dungeon` | `0` |
| `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon -SkipTests` | Verify-Only (`biome=dungeon`), `--import` + `--biome dungeon` `SKIP` + `validate_localization.py` 660 keys OK | `0` |
| `godot --headless --path . --script res://tools/profile_forest_regions.gd` | `4x4` `427.87ms`(192배치) / `5x5` `427.57ms`(125배치) / `20x20` `428.26ms`(8배치), `1867` 인스턴스·`206,310` 삼각형 불변, 5회 왕복 `builder_children=11 (expected 11), outdoor_nodes=133 (expected 133), orphan_delta=0` (0 누수) | `0` |
