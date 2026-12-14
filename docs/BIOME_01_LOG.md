# BIOME-01 구현 로그 (지하 저수조 `dungeon` 1~2층 1차 `EventProps` & `DecorProps` 3D 에셋 제작 및 배치)

- **작성일**: 2026-12-14
- **기준 스펙**: `docs/biome_01_dungeon_event_and_decor_props.md`
- **엔진 / 툴 환경**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`, 단일 `WorldEnvironment` · `background_canvas_max_layer = 2`) · Blender 5.3.1

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://tools/blender/build_biome01_props.py` | **신규** | Blender 5.3 CLI 전용 `BIOME-01` 8종 프롭 GLB 생성기 (기존 던전 구조 6종 GLB 무접촉, 중립 JRPG 과슈 톤 `Principled BSDF` + 전 서페이스 UV) |
| `res://assets/models/dungeon/event_chest_closed.glb` | **신규** | 닫힌 보물상자 (`0.8600 × 0.6200 × 0.5520m`, `316` tris, `4` surfs) |
| `res://assets/models/dungeon/event_chest_open.glb` | **신규** | 열린 보물상자 (`0.8600 × 0.9069 × 0.7351m`, `388` tris, `4` surfs, 뚜껑 개방·어두운 빈 내부) |
| `res://assets/models/dungeon/event_spring_basin.glb` | **신규** | 맑은 청록 수면 팔각 석조 회복 샘 (`1.0399 × 0.7800 × 1.0399m`, `314` tris, `4` surfs, 수면 roughness `0.15` / emission `0.25`) |
| `res://assets/models/dungeon/event_spring_dry.glb` | **신규** | 마른 팔각 석조 회복 샘 (`1.0399 × 0.7800 × 1.0399m`, `228` tris, `3` surfs, `depleted` 상태용) |
| `res://assets/models/dungeon/event_lock_seal.glb` | **신규** | 잠긴 문용 교차 철제 빗장·청동 자물쇠 봉인 (`0.7411 × 0.9600 × 0.2200m`, `168` tris, `3` surfs, 양면 돌출) |
| `res://assets/models/dungeon/event_plaque_stone.glb` | **신규** | 아치형 석조 비석·음각 비문 패널 (`0.6800 × 1.2800 × 0.2600m`, `148` tris, `3` surfs) |
| `res://assets/models/dungeon/decor_wall_medallion.glb` | **신규** | 벽면 부착용 고대 저수조 문장 릴리프 (`0.7258 × 0.7258 × 0.1200m`, `418` tris, `4` surfs, 원점 중심, 뒷면 평면 밀착) |
| `res://assets/models/dungeon/decor_urn_cluster.glb` | **신규** | 코너 배치용 대·중·소 석조·도기 항아리 3개 비대칭 군집 (`0.7800 × 0.7200 × 0.7242m`, `892` tris, `4` surfs) |
| `res://tools/validate_3d_modules.gd` | 수정 | `decor*` 접두사 전용 검증 함수 `_validate_decor_module()` (`DECOR_MAX_SIZE_XZ = 1.2`, `DECOR_MAX_SIZE_Y = 2.2`, 전 서페이스 `ARRAY_TEX_UV` 및 재질 슬롯 검사) 추가 |
| `res://scripts/map_data.gd` | 수정 | 1층(`B1F`) `b1f_plaque_01` 석비 부착 + 신규 기믹 3종(`b1f_chest_01`, `b1f_healing_spring_01`, `b1f_locked_door_01`) 및 `decor_props` 3건 배치, 2층(`B2F`) `b2f_healing_spring_01`(2회 한정) 및 `decor_props` 1건 배치 (3층 `forest` 무변경) |
| `res://scripts/tests/test_runner.gd` | 수정 | Suite 92 Floor 1 `(3, 1)` 3D 프롭 부착에 따른 바닥 마커 생략 단언 갱신 + `BIOME-01` 스위트 3종(Suites 120~122, 신규 5 assertions) 추가 → 총 **122 suites / 1210 passed, 0 failed** |
| `res://docs/BIOME_01_LOG.md` | **신규** | 본 BIOME-01 구현 및 검증 완료 보고서 작성 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `BIOME-01` 완료 내역, `dungeon` GLB 수(`6 → 14`), `validate_3d_modules.gd` `decor*` 지원 및 최신 테스트 기준선(`122 suites / 1210 assertions`) 반영 |

---

## 2. 신규 생성 8종 프롭 GLB 검수 표 (`res://assets/models/dungeon/`)

| 파일명 | 분류 | 삼각형 수 | 서페이스 | 실측 치수 (`W × H × D`, m) | `min_y` (m) | 크기 / SHA-256 앞 12자리 | `validate_3d_modules.gd` |
| :--- | :---: | ---: | :---: | :---: | ---: | :--- | :---: |
| `event_chest_closed.glb` | `event` | `316` | `4` | `0.8600 × 0.6200 × 0.5520` | `0.0000` | `24,792 B` · `B013D781368B...` | **OK** (`uv+mat=OK`) |
| `event_chest_open.glb` | `event` | `388` | `4` | `0.8600 × 0.9069 × 0.7351` | `0.0000` | `29,800 B` · `9A56885941C8...` | **OK** (`uv+mat=OK`) |
| `event_spring_basin.glb` | `event` | `314` | `4` | `1.0399 × 0.7800 × 1.0399` | `0.0000` | `25,488 B` · `2A39D0BF3551...` | **OK** (`uv+mat=OK`) |
| `event_spring_dry.glb` | `event` | `228` | `3` | `1.0399 × 0.7800 × 1.0399` | `0.0000` | `18,564 B` · `08C785B925D5...` | **OK** (`uv+mat=OK`) |
| `event_lock_seal.glb` | `event` | `168` | `3` | `0.7411 × 0.9600 × 0.2200` | `0.0000` | `15,204 B` · `C08FABF6FF45...` | **OK** (`uv+mat=OK`) |
| `event_plaque_stone.glb` | `event` | `148` | `3` | `0.6800 × 1.2800 × 0.2600` | `0.0000` | `13,292 B` · `C94272DCA432...` | **OK** (`uv+mat=OK`) |
| `decor_wall_medallion.glb` | `decor` | `418` | `4` | `0.7258 × 0.7258 × 0.1200` | `-0.3629` | `28,484 B` · `8CADF9EA3A7F...` | **OK** (`uv+mat=OK`) |
| `decor_urn_cluster.glb` | `decor` | `892` | `4` | `0.7800 × 0.7200 × 0.7242` | `0.0000` | `36,208 B` · `E1A524782137...` | **OK** (`uv+mat=OK`) |

- **기존 던전 구조 6종 GLB 무변경 보호 확인 (SHA-256 전후 100% 일치)**:
  - `bank_a.glb` (`6C4662E282BD...`), `bank_b.glb` (`659D9F62667C...`), `bank_c.glb` (`F02DCE43FA5A...`), `corner_outer.glb` (`D02748EFA17C...`), `prop_lantern_a.glb` (`790F4ACA073C...`), `vault_rib.glb` (`E1BAEF290086...`).

---

## 3. 1~2층 `MapData` 배치 요약

### 3.1 1층 (`B1F`, `floor_id = 1`)
- **`EventProps` (4종)**:
  - `(3, 1)` `b1f_plaque_01`: `event_plaque_stone.glb` (`prop_offset = (0, 0, -0.62)`, `rot_y = 180°`, 북쪽 벽면 측 배치).
  - `(1, 3)` `b1f_chest_01` (`chest`): `"default"` → `event_chest_closed.glb`, `"opened"` → `event_chest_open.glb` (보상: `50G` + `item_rusty_key` ×1).
  - `(3, 3)` `b1f_healing_spring_01` (`healing_spring`): `event_spring_basin.glb` + 시안 `OmniLight3D` (`energy = 0.75`, `range = 3.4`), `heal_mode = "alive_full"`, `max_uses = 0`.
  - `(12, 5)` `b1f_locked_door_01` (`locked_door`, 기존 문 타일 `tile = 2`): `conditions.required_item_id = "item_rusty_key"`, `consume_key = false`, `"default"` → `event_lock_seal.glb` (`prop_offset = (0, 0.75, 0)`, `rot_y = 90°` 동서 통로 문 패널 정렬), `"unlocked"` → `""` (숨김).
- **`DecorProps` (3종)**:
  - `b1f_decor_medallion_01` `(2, 1)` `north_wall` (`y = 1.35m`), `b1f_decor_urns_01` `(1, 1)` `nw_corner`, `b1f_decor_urns_02` `(5, 1)` `ne_corner`.

### 3.2 2층 (`B2F`, `floor_id = 2`)
- **`EventProps` (1종)**:
  - `(5, 1)` `b2f_healing_spring_01` (`healing_spring`, `heal_mode = "hp_only"`, `max_uses = 2`): `"default"` → `event_spring_basin.glb` + 시안 `OmniLight3D` (`energy = 0.75`), `"depleted"` → `event_spring_dry.glb` (라이트 제거).
- **`DecorProps` (1종)**:
  - `b2f_decor_medallion_01` `(5, 2)` `east_wall` (`y = 1.35m`).

---

## 4. 신규 테스트 스위트 및 자동화 검증 결과 (전부 exit code `0`)

### 4.1 신규 `BIOME-01` 스위트 (Suites 120 ~ 122, +5 assertions)
- **Suite 120** (`test_biome01_8_dungeon_prop_glbs_load_and_contract`): 신규 8종 GLB `AssetRegistry.load_prop_scene()` 로드, 전 서페이스 UV·재질, `<= 1.2 × 2.2 × 1.2m` 치수, 활성/고갈 수면 발광 대비, 0 누수 검증.
- **Suite 121** (`test_biome01_floor1_floor2_live_placement_and_state_transitions`): 실제 `MapData` Floor 1(`EventProps` 4 + `DecorProps` 3) & Floor 2(`EventProps` 1 + `DecorProps` 1) 빌드, 상자 개봉(`closed → open` GLB 교체 + `50G` + `item_rusty_key`) → `(12, 5)` 잠긴 문 해금(`event_lock_seal.glb` 숨김 + `can_enter_tile == true`) → B1F 영구 샘 회복 → B2F 2회 한정 샘 고갈(`event_spring_dry.glb` 교체 + 라이트 제거 + 3회차 차단) 일괄 검증.
- **Suite 122** (`test_biome01_floor1_floor2_floor3_roundtrip_zero_leaks_and_forest_invariants`): `Floor 1 ↔ 2 ↔ 3` 3회 연속 왕복 0 ObjectDB 누수 및 Floor 3(`forest`) `DecorProps == null`, `builder_children == 11`, `outdoor_nodes == 133` 불변식 검증.

### 4.2 필수 검증 명령 6종 결과

| 명령 | 검증 결과 | exit code |
| :--- | :--- | :---: |
| `& "D:\Blender Foundation\Blender 5.3\blender.exe" --background --python tools/blender/build_biome01_props.py` | 8종 프롭 GLB 생성 완료 (`uv=True mat=True`), 기존 구조 6종 GLB SHA-256 100% 무변경 | `0` |
| `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon` | `--import` OK → `validate_3d_modules.gd --biome dungeon` **14 modules OK (0 violations)** → `test_runner.gd` **122 suites / 1210 passed, 0 failed** → `validate_localization.py` **673 keys OK** | `0` |
| `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome forest` | `--import` OK → `validate_3d_modules.gd --biome forest` **8 modules OK (0 violations)** → `test_runner.gd` **122 suites / 1210 passed, 0 failed** → `validate_localization.py` **673 keys OK** | `0` |
| `godot --headless --path . --script res://scripts/tests/test_runner.gd` | **`=== TEST SUMMARY: 1210 passed, 0 failed ===`** (위 두 파이프라인 내부에서 2회 연속 전량 통과) | `0` |
| `python tools/validate_localization.py` | **`OK: Checked 673 string keys across 7 CSV files, 1 dialog files, and 12 master files.`** | `0` |
| `godot --headless --path . --script res://tools/profile_forest_regions.gd` | `4x4` `418.18ms` / `5x5` `419.70ms` / `20x20` `413.84ms`, `1,867` 인스턴스·`206,310` 삼각형 불변, 5회 왕복 `builder_children=11`, `outdoor_nodes=133`, `orphan_delta=0` | `0` |

---

## 5. 수동 확인 체크리스트 (에디터 실행 시)

- [ ] **B1F (`floor_id = 1`)**:
  - 시작점 `(1, 1)` 북서 코너 항아리 묶음(`b1f_decor_urns_01`), `(2, 1)` 북쪽 벽면 문장 릴리프(`b1f_decor_medallion_01`), `(3, 1)` 북측 석조 비석(`b1f_plaque_01`), `(5, 1)` 북동 코너 항아리 묶음(`b1f_decor_urns_02`)이 벽·바닥에 자연스럽게 밀착되는지 확인.
  - `(1, 3)` 보물상자 상호작용 시 닫힘 → 열림 모델 즉시 교체 및 `50G` + `녹슨 열쇠` 획득 메시지 출력 확인.
  - `(3, 3)` 시안 발광 회복 샘 상호작용 시 파티 전원 회복 확인.
  - `(12, 5)` 잠긴 문 봉인(`event_lock_seal.glb`)이 문 패널 양면에 깔끔하게 정렬되고, 열쇠 없이 진입 시 범프 차단 / 열쇠 보유 시 해금 및 봉인 소멸 확인.
- [ ] **B2F (`floor_id = 2`) & Floor 3 (`에메랄드 숲`)**:
  - B2F `(5, 2)` 동쪽 벽면 문장 릴리프 및 `(5, 1)` 2회 한정 회복 샘 2회 사용 후 마른 석조 수반 + 시안 라이트 소등 전환 확인.
  - Floor 3 숲 진입 시 기존 8종 모듈·`1,867` 인스턴스·`DecorProps` 미생성 상태 100% 회귀 유지 확인.
