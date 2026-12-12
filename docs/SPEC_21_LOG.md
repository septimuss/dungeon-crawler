# SPEC-21 구현 로그 (숲 바이옴 Floor 3 입체 디테일 레이어 Phase 2 — 코너·수관 재연결·이벤트 3D 랜드마크·바닥 표면 분리)

- **작성일**: 2026-12-12
- **기준 스펙**: `docs/SPEC_21_Forest_Detail_Layers.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/systems/dungeon_edge_planner.gd` | 수정 | 외각 모서리(`outer_corners`: 직교 인접 2면 통로 공유 꼭짓점·대각선 단독 접촉 배제), 내각 모서리 플래그(`inner_corner_left`/`inner_corner_right`), 확장 예약 클리어런스(`min_event_clearance = 0.85`, 인접 나무 돌출 방향 침범 배제), 벽 하단 소형 프롭 부착점(`edge_props`: `jitter_x ∈ [-0.55, +0.55]m`, `jitter_z ∈ [0.10, 0.25]m`) 산출 추가 |
| `res://scripts/data/biome_config.gd` | 수정 | Phase 2 `@export` 7종(`modular_outer_corner_paths`, `modular_canopy_paths`, `modular_canopy_height_offset = 3.1`, `modular_base_prop_paths`, `modular_base_prop_density_pct = 38`, `swamp_floor_color = #4d6b52`, `swamp_floor_roughness = 0.22`) 및 `BIOMES`·`from_biome_dict()` 연동 추가 |
| `res://scripts/map_data.gd` | 수정 | 층별 선택적 `surface_tags` 조회 API(`get_floor_surface_tags()`, `get_surface_tag()`) 추가, `floor_id = 3` `(7, 3)` 동쪽 통로 4칸(`(8, 3)`, `(9, 3)`, `(10, 3)`, `(10, 4)`)에 `"swamp"` 샘플 태그 등록, `(3, 1)` `f1_plaque_01` 이벤트에 3D 랜드마크 선택 메타데이터(`prop_scene`, `prop_fallback: "glow_flower"`, `prop_offset: Vector3(0.42, 0.0, -0.38)`, `prop_light_color/energy/range`) 연결 |
| `res://scripts/core/asset_registry.gd` | 수정 | 이벤트 3D 랜드마크 개별 씬용 `load_prop_scene(path: String) -> PackedScene`, `_prop_scene_cache`, `has_logged_prop_scene_warning()` 추가 및 `clear_cache()` 연동 (미존재·빈 경로는 경고 없이 `null` 캐시/반환) |
| `res://scripts/dungeon_builder.gd` | 수정 | `OutdoorProps/ModularCorners`·`ModularCanopy`·`ModularEdgeProps` 구역별 `MultiMeshInstance3D` 배치(미존재 GLB 안전 생략/폴백), 기존 절차적 숲 생성을 `_build_procedural_trunks()`와 `_build_procedural_canopy()`로 완전 분리하고 `ModularTrees` 활성 시 `plan.trees` 좌표·가지 높이(`>= 2.35m`)에 재연결된 `_build_procedural_canopy_for_trees()` 적용(`custom_aabb` 포함), `OutdoorProps/EventProps/<event_id>` 개별 씬/절차적 `"glow_flower"` 폴백 생성 및 `get_event_prop_node()`/`set_event_prop_visible()` API 제공, `FloorMesh` vs `SwampFloorMesh` 비중복 분리 및 `OutdoorProps/SurfaceEffects/SwampBubbles`(`CPUParticles3D`) 구현 |
| `res://tools/validate_3d_modules.gd` | 수정 | 파일명 접두사별(`bank*`, `tree*`, `corner*`, `canopy*`, `prop*`, `event*`) Model Contract 자동 분류 검증 규칙 확장 (선택 접두사 파일 미존재 시 정상 통과) |
| `res://scripts/tests/test_runner.gd` | 수정 | SPEC-21 `OutdoorProps` 호스팅 반영(Suite 81 item 3 갱신) + 신규 SPEC-21 헤드리스 테스트 스위트 5종(Suites 83~87: `test_spec21_corner_classification_and_invariants`, `test_spec21_canopy_snapped_to_modular_trees`, `test_spec21_event_prop_spawn_clearance_and_visibility`, `test_spec21_swamp_surface_partition_zero_overlap`, `test_spec21_roundtrip_cleanup_and_optional_fallbacks`, 신규 21개 검증) 추가 → 총 **87개 스위트, 1111개 자동 검증 통과** |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `SPEC-21` 완료 마일스톤, 코너/수관/이벤트 3D 랜드마크/습지 표면 분리 기능 및 최신 테스트 기준선(`87 suites / 1111 assertions`) 반영 |

---

## 2. 핵심 구현 상세 및 설계 노트

- **모서리 분류(`outer_corners` / `inner_corner_*`) & 벽면 소형 프롭(`edge_props`)**:
  - `floor_id = 3` 기준 직교 인접 2면이 통로와 맞닿은 벽 꼭짓점 **108개**를 결정론적으로 산출한다. 벽 칸 `(2, 2)`는 정확히 북서(`corner_id = 3`, `(3, 0, 3)`)·남서(`corner_id = 2`, `(3, 0, 5)`) 2개의 외각 모서리를 생성하며, 대각선 단독 접촉 벽(16칸)은 제외된다.
  - 328개 모든 노출면에 `inner_corner_left` / `inner_corner_right` 불리언을 기록해 Phase 3 내각 전용 모듈 분기를 즉시 지원한다.
  - 문·예약 칸을 제외한 노출면에 결정론적 하단 프롭 부착점 **132개**(`|local_x| ≤ 0.55m`, 통로 돌출 `0.10~0.25m`)를 산출하고, GLB 미존재 시 조용히 생략한다.
- **수관 생성 분리 & `plan.trees` 가지 높이 재연결**:
  - `_build_procedural_trunks()`와 `_build_procedural_canopy()`를 분리하고, `use_modular_edges = true` + `ModularTrees` 활성 시 기존 191칸 벽 중심(764카드) 대신 실제 배치된 `plan.trees`(88그루 × 4 = **352카드**)의 좌표와 가지 높이에 맞춰 수관을 생성한다.
  - 기본 `modular_canopy_height_offset = 3.1m`(실측 최저 중심 높이 `2.951m`) 및 자동 모드(`offset <= 0.0` → `clampf(tree_aabb.end.y * 0.72, 2.4, 3.8)`, 실측 최저 `3.023m`) 모두 `2.30m` 통로 여유 위쪽을 보장한다. 외부 수관 GLB(`canopy*.glb`) 제공 시 `OutdoorProps/ModularCanopy`로 자동 전환된다.
- **이벤트 3D 랜드마크 & `min_event_clearance` 확장 클리어런스**:
  - `floor_id = 3` `(3, 1)`(`f1_plaque_01`)에 `prop_scene: "res://assets/models/forest/event_flower.glb"` 및 `prop_fallback: "glow_flower"`, `prop_offset: Vector3(0.42, 0.0, -0.38)`을 연결했다. GLB 부재 시 휘어진 줄기 + 발광 꽃봉오리(`emission_enabled = true`) + `OmniLight3D` 절차적 3D 종꽃을 생성하며, `get_event_prop_node()` / `set_event_prop_visible()` API로 제어할 수 있다.
  - `min_event_clearance = 0.85m` 기본 설정에서 Floor 3 나무 밀도(88그루)를 보존하면서도, 확장 클리어런스 시 예약/문 칸 방향으로 돌출하는 인접 나무를 정확히 배제한다.
- **바닥 표면 태그 분리 (`FloorMesh` vs `SwampFloorMesh`) & 습지 거품 효과**:
  - Floor 3 `(7, 3)` 동쪽 통로 4칸(`(8,3)`, `(9,3)`, `(10,3)`, `(10,4)`)에 `"swamp"` 태그를 배치했다.
  - `FloorMesh`(197쿼드)와 `SwampFloorMesh`(4쿼드)가 이동 가능 칸 201칸을 **동일 평면 중복 0건**으로 완전 분할하며, `SwampFloorMesh`는 `#4d6b52` 틴트와 낮은 거칠기(`0.22`), `OutdoorProps/SurfaceEffects/SwampBubbles`(`CPUParticles3D`) 상승 거품 연출을 함께 생성한다.
  - `floor_id = 3 → 1 → 3` 반복 전환 시 `SwampFloorMesh`와 `OutdoorProps` 하위 5개 컨테이너(`ModularWalls`/`ModularTrees`/`ModularCorners`/`ModularEdgeProps`/`EventProps`/`SurfaceEffects`)가 0 고아 누수로 완전히 정리된다.
- **비목표 준수**:
  - Phase 3 Blender PBR 텍스처링/에셋 양산, Phase 4 구역 크기 GPU 프로파일링·`EnvironmentController` 조명 튜닝은 변경하지 않았다.
  - `PlayerController`, `AutomapUI`, `SaveManager`, UI, 로컬라이제이션 CSV(`660 keys`), 단일 `WorldEnvironment`, 단일 Autoload(`LocalizationManager`), `use_pixel_filter = false`는 그대로 보존했다.

---

## 3. 자동화 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **헤드리스 리소스 임포트 (`godot --headless --path . --import`)**:
  - 전체 스크립트 파싱 및 전역 클래스 등록 오류 0건 (exit code `0`)
- **헤드리스 3D 모듈 규격 검수 (`godot --headless --path . --script res://tools/validate_3d_modules.gd`)**:
  - `[OK] res://assets/models/forest/bank.glb | size=(2.0000, 1.5900, 0.3900) min_y=-0.0500 | Y<2.10: max_d=0.2000 max_x=1.0000 | tris=140`
  - `[OK] res://assets/models/forest/tree.glb | size=(1.6691, 4.4916, 1.5365) min_y=-0.0863 | Y<2.10: max_d=0.3790 max_x=0.7047 | tris=420`
  - `OK: Validated 2 3D module(s) under res://assets/models/forest (0 violations).` (exit code `0`, 선택 접두사 미존재 시 정상 통과)
- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 660 string keys across 7 CSV files, 1 dialog files, and 12 master files.` (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **1111 / 1111 항목 통과 (87개 스위트, 0 failed, 0 script errors, 0 3D/node orphan leaks, exit code `0`)**
  - 기존 SPEC-08 ~ SPEC-20 및 Windows 빌드 파이프라인 82개 스위트(1090 assertions) 전수 회귀 통과 + SPEC-21 신규 5개 스위트(21 assertions) 전수 통과.

---

## 4. 수동 확인 체크리스트 (에디터 / 런타임 실행용)

- [ ] `(7, 3)` 동쪽(`(8, 3)` ~ `(10, 4)`): 전진 시 습지 바닥(`SwampFloorMesh`, 거칠기 `0.22`)의 질감·거품 입자(`SwampBubbles`)와 머리 위 재연결된 수관(`2.95m+`)이 시야를 가리지 않고 자연스럽게 통과하는지 확인.
- [ ] `(2, 2)` 세 통로: 북·서·남 통로를 돌며 벽 이음새와 시차를 확인(추후 `corner.glb` 추가 시 외각 모서리 2곳 자동 장착 확인).
- [ ] `(3, 1)` 이벤트 앞: 빛나는 종꽃 3D 폴백 랜드마크(`f1_plaque_01`, 오프셋 `(0.42, 0.0, -0.38)`)가 통로 중앙 카메라(`near = 0.05m`)를 클리핑하지 않고 입체적으로 발광 표시되는지 확인.
- [ ] `(4, 1)` 문 앞 & `forest ↔ dungeon` 계단 왕복: 문 높이(`1.87m`) 불변 및 지하 던전(B1F) 복귀 시 습지 바닥·거품·이벤트 프롭이 전혀 남지 않고 천장·2.2m 문이 정상 복원되는지 확인.
