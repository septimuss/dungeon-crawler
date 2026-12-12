# SPEC-20 구현 로그 (숲 바이옴 Floor 3 모듈형 3D 경계 배치 파이프라인 Phase 1)

- **작성일**: 2026-12-12
- **기준 스펙**: `docs/SPEC_20_Forest_Modular_Edges.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/systems/dungeon_edge_planner.gd` | 신규 | 순수 `RefCounted` 결정론적 경계·나무 배치 플래너(`DungeonEdgePlanner`): `SEED_VERSION = 1` 고정 해시(`seed_for`), `MapData` 직접 연동, 노출 벽면 앵커/정면 `Transform3D` 산출(`Basis.looking_at(front, Vector3.UP)`), 5×5 구역(`area`) 분류, 문(`cell == 2`)·`MapData` 층 이벤트·사용자 전달 예약 칸 제외, 벽 칸당 최대 1나무 승자 선택, 결정론적 `(wall.y, wall.x)` 순서 밀도·최소 수평 간격(`min_tree_spacing`) 필터링, 평면 벽 O(1) 생략 조회용 `edge_lookup` 반환 |
| `res://scripts/core/asset_registry.gd` | 수정 | `load_static_module_mesh(path: String) -> Mesh`, `_static_module_mesh_cache`, `has_logged_static_module_warning()` 추가 및 `clear_cache()` 정리 연동. 미존재·빈 경로는 경고 없이 `null` 캐시/반환, 단일 비스킨 항등 변환 `MeshInstance3D`만 허용하고 규격 위반 시 경로당 최초 1회 `push_warning` 후 `null` 반환, 임시 인스턴스화 노드는 즉시 `free()`하여 `ObjectDB` 누수 차단 |
| `res://scripts/data/biome_config.gd` | 수정 | 기존 `BIOMES` 필드·정적 API를 100% 보존하면서 `extends Resource`로 확장하고 SPEC-20 `@export` 7종(`use_modular_edges`, `edge_region_size`, `modular_wall_paths`, `modular_tree_paths`, `modular_tree_density_pct`, `modular_tree_min_spacing`, `keep_procedural_canopy_with_modular_trees`) 및 `from_biome_dict()`/`get_modular_config()` 헬퍼 추가. `dungeon`은 `use_modular_edges = false` 유지, `forest`는 `bank.glb`/`tree.glb` 슬롯 및 모듈 경계 활성화 구성 |
| `res://scripts/dungeon_builder.gd` | 수정 | 야외 벽 높이(`outdoor_wall_height`)와 문 높이(`door_height`) 변수 분리로 숲 벽 높이 변경·평면 생략 시에도 문 높이/위치(`1.87m`) 100% 불변 보장. `use_modular_edges` 분기 추가(`false` 시 기존 경로 무변경 보존, `true` 시 `DungeonEdgePlanner` 연동·노출면 평면 벽 생략·`OutdoorProps/ModularWalls` 및 `OutdoorProps/ModularTrees` 하위 구역별 `MultiMeshInstance3D`(`Area_<rx>_<ry>_V<v>`) 배치 및 `custom_aabb = bounds.grow(0.01)` 설정, 벽/나무/수관 레이어별 독립 폴백, 층 전환 시 동기적 `free()` 정리) |
| `res://tools/validate_3d_modules.gd` | 신규 | 헤드리스 GLB 규격 검수 러너(`godot --headless --path . --script res://tools/validate_3d_modules.gd`): `res://assets/models/forest/` 하위 `.glb` 파일 미존재 시 `SKIP`(exit `0`), 존재 시 `AssetRegistry.load_static_module_mesh()` 검증, `bank*.glb` 폭 `2.0m ± 0.002` 및 바닥 묻힘 `position.y < 0`, `Y < 2.10m` 정점 및 교차 삼각형 변 절단점 `max_d < 0.401`·`max_x <= 1.001`, 상단 가지(`Y >= 2.10m`, `-z > 0.4`) `Y > 2.3` 엄격 검증 |
| `res://scripts/tests/test_runner.gd` | 수정 | SPEC-20 신규 헤드리스 테스트 스위트 4종(Suites 79~82: `test_spec20_edge_planner_floor3_invariants`, `test_spec20_edge_planner_tree_exclusions_and_spacing`, `test_spec20_dungeon_builder_modular_toggle_and_fallbacks`, `test_spec20_asset_registry_static_module_mesh_safety`, 신규 28개 검증) 추가 → 총 **82개 스위트, 1090개 자동 검증 통과** |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `SPEC-20` 완료 마일스톤, `DungeonEdgePlanner`·`validate_3d_modules.gd`·`assets/models/forest/` 경로 및 최신 테스트 기준선(`82 suites / 1090 assertions`) 반영 |

---

## 2. 핵심 구현 상세 및 설계 노트

- **순수 결정론적 플래너 (`DungeonEdgePlanner`) & Floor 3 불변량**:
  - `floor_id = 3`(`emerald_forest`) 기준 `ground == 201`(바닥 198 + 문 3), `edges == 328`, `counts.size() == 175`(1면 61 / 2면 75 / 3면 39, `counts[(2, 2)] == 3`)를 정확히 산출한다.
  - 모든 노출면의 `xf.origin`과 `-xf.basis.z`는 기존 `DungeonBuilder` 평면 벽의 바닥 중심 및 통로 방향 법선(`BACK`/`LEFT`/`FORWARD`/`RIGHT`)과 `is_equal_approx`로 일치한다.
  - 문 타일(`cell == 2`), `MapData` 이벤트 좌표(`(1, 1)`, `(1, 2)`, `(3, 1)`), 호출자 `reserved_cells`를 나무 후보에서 배제하고, 벽 칸당 최소 해시(`salt = 42`) 승자 1개만 선택한 뒤 `(wall.y, wall.x)` 결정론적 순서로 밀도(`salt = 97`)와 수평 최소 간격(`min_tree_spacing`)을 검사한다(기본 밀도 `52%` / 간격 `1.2m` 기준 88그루 배치).
- **문 높이 분리 & 레이어별 독립 폴백 (`DungeonBuilder`)**:
  - 기존 코드에서 `wall_height * outdoor_wall_height_scale`이 문 생성까지 공유되던 문제를 해결해 `outdoor_wall_height`와 `door_height`를 분리했다. `outdoor_wall_height_scale`을 변경하거나 모듈 벽으로 평면을 생략해도 문 높이(`1.87m`)와 위치가 1px도 변하지 않는다.
  - 벽체(`ModularWalls`)·나무(`ModularTrees`)·수관(`FoliageMultiMesh`)이 서로 독립 폴백된다: 벽 GLB 누락 시 1.87m 평면 벽 유지, 나무 GLB 누락 시 절차적 팔각 원기둥 줄기(`TrunkMultiMesh`) 유지, 수관은 `keep_procedural_canopy_with_modular_trees` 토글을 따른다.
  - 각 구역별 `MultiMeshInstance3D`(`Area_<rx>_<ry>_V<v>`)는 모든 인스턴스의 `xf * mesh.get_aabb()`를 병합해 `bounds.grow(0.01)`을 `MultiMesh.custom_aabb`와 `MultiMeshInstance3D.custom_aabb` 모두에 설정해 프러스텀 컬링 안정성을 확보했다.
  - `_clear_existing_meshes()`는 `remove_child()` 후 동기 `free()`로 `OutdoorProps` 하위 트리를 즉시 해제하여 `floor_id = 3 → 1 → 3` 왕복 전환 시 노드 수·`ObjectDB` 고아 노드 누수 0을 보장한다.
- **비목표 준수**:
  - 코너 전용 모듈, 하부 풀/덩굴 프롭, `swamp` 바닥 태그, 이벤트별 3D 랜드마크 바인딩(Phase 2), 최종 에셋 양산(Phase 3)은 구현하지 않았다.
  - `PlayerController`, `AutomapUI`, `EnvironmentController`, `SaveManager`, UI, 로컬라이제이션 키(`660 keys`), 단일 `WorldEnvironment`, 단일 Autoload(`LocalizationManager`), `use_pixel_filter = false`는 변경하지 않았다.

---

## 3. 자동화 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **헤드리스 리소스 임포트 (`godot --headless --path . --import`)**:
  - `bank.glb`, `tree.glb` 임포트 및 `DungeonEdgePlanner` 전역 클래스 등록 완료, 스크립트 파싱 오류 0건 (exit code `0`)
- **헤드리스 3D 모듈 규격 검수 (`godot --headless --path . --script res://tools/validate_3d_modules.gd`)**:
  - `[OK] res://assets/models/forest/bank.glb | size=(2.0000, 1.5900, 0.3900) min_y=-0.0500 | Y<2.10: max_d=0.2000 max_x=1.0000 | tris=140`
  - `[OK] res://assets/models/forest/tree.glb | size=(1.6691, 4.4916, 1.5365) min_y=-0.0863 | Y<2.10: max_d=0.3790 max_x=0.7047 | tris=420`
  - `OK: Validated 2 3D module(s) under res://assets/models/forest (0 violations).` (exit code `0`)
- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 660 string keys across 7 CSV files, 1 dialog files, and 12 master files.` (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **1090 / 1090 항목 통과 (82개 스위트, 0 failed, 0 script errors, 0 ObjectDB leaks, exit code `0`)**
  - 기존 SPEC-08 ~ SPEC-19 및 Windows 빌드 파이프라인 78개 스위트(1062 assertions) 전수 회귀 통과 + SPEC-20 신규 4개 스위트(28 assertions) 전수 통과.

---

## 4. 수동 확인 체크리스트 (에디터 / 런타임 실행용)

- [ ] `res://assets/models/forest/bank.glb`·`tree.glb`가 배치된 기본 `forest` 바이옴(`use_modular_edges = true`)으로 게임 실행 후 `[숲의 미궁 출발 (야외)]` 진입.
- [ ] `(7, 3)` 동쪽, `(2, 2)` 세 통로, `(3, 1)` 이벤트 앞, `(4, 1)` 문 앞에서 전진·후진·90° 회전 시 통로 돌출/클리핑 없이 입체 시차와 문 높이(`1.87m`)가 정상 표시되는지 확인.
- [ ] `floor_id = 3` (숲) ↔ `floor_id = 1` (지하 던전) 왕복 전환 시 실내 던전에 잔존 `OutdoorProps`/숲 프롭이 남지 않고 천장·벽·2.2m 문이 정상 복원되는지 확인.
