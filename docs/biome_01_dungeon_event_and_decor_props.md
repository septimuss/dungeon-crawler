# BIOME-01: 지하 저수조(`dungeon` 1~2층) 1차 `EventProps` & `DecorProps` 3D 에셋 제작 및 배치

## 1. 목표, 범위 및 명시적 비목표

### 1.1 구현 목표
`SPEC-29`에서 구축한 확장 이벤트 뼈대(`event_states`, `state_scenes`, `conditions`, `decor_props`)와 기본 기믹 3종(`chest`, `locked_door`, `healing_spring`)을 실제 3D 던전 환경에서 시각적으로 검증하고 플레이 가능하게 만들기 위해, **지하 저수조(`dungeon` 바이옴, 1~2층) 전용 3D 프롭 8종**을 Blender 5.3으로 제작하고 `MapData`에 배치한다.

### 1.2 포함 범위
1. **Blender 5.3 전용 프롭 빌더 스크립트 (`tools/blender/build_biome01_props.py`)**:
   - 기존 `dungeon` 구조 모듈 6종(`bank_a/b/c`, `corner_outer`, `prop_lantern_a`, `vault_rib`)을 **절대 덮어쓰지 않는 독립 스크립트**로 8종 프롭 GLB를 `res://assets/models/dungeon/`에 생성한다.
   - 모든 메시는 프로젝트 3D 모듈 계약(원점 바닥 중앙 `(0, 0, 0)`, Y-up, 로컬 `-Z` 정면, 전 서페이스 UV `ARRAY_TEX_UV` 및 재질 슬롯 필수, 베이킹된 오렌지 조명 금지)을 준수한다.
2. **검증기 확장 (`tools/validate_3d_modules.gd`)**:
   - `decor*` 접두사 GLB 전용 검증 함수(`_validate_decor_module`)를 추가해 `dungeon` 바이옴 전체 14종(기존 구조 6종 + 신규 프롭 8종)을 0 violations로 자동 검수한다.
3. **1~2층 `MapData` 배치 (`scripts/map_data.gd`)**:
   - **1층(`B1F`)**: 기존 `b1f_plaque_01`에 석판 프롭 연결 + 신규 `chest`(녹슨 열쇠+골드, 닫힘/열림 상태 스왑), `locked_door`(기존 문 타일 `(12, 5)`에 봉인 프롭), 영구 `healing_spring` 배치 + 비로직 수동 장식 `decor_props` 3곳(벽면 문장 릴리프, 코너 항아리 묶음).
   - **2층(`B2F`)**: 2회 한정 `healing_spring`(활성/고갈 상태 스왑) 배치 + 동쪽 벽면 `decor_props` 1곳.
4. **헤드리스 회귀 테스트 (`scripts/tests/test_runner.gd`)**:
   - 1~2층 실제 `MapData` 배치 기준 `EventProps`·`DecorProps` 생성, `state_scenes` 실제 GLB 로드 및 상태 전환, 층 전환 `ObjectDB` 누수 `0`을 검증하는 `BIOME-01` 테스트 스위트 추가.

### 1.3 명시적 비목표 (Non-Goals — 본 스펙에서 절대 구현 금지)
- **`forest` (3층) 무변경**: 3층 맵·이벤트·`DecorProps`·GLB 8종을 수정하지 않는다(`1,867` 인스턴스, `builder_children == 11`, `outdoor_nodes == 133` 불변식 유지).
- **기존 `dungeon` 구조 모듈 6종 및 2K PBR 무변경**: `bank_a/b/c`, `corner_outer`, `prop_lantern_a`, `vault_rib` 및 `res://assets/textures/dungeon/pbr_2k/`를 수정하거나 덮어쓰지 않는다.
- **다이제스틱 심볼(`MapSymbols`, SPEC-30) 및 신규 게임 로직 금지**: `EventManager`, `GameState`, `SaveManager`의 핵심 로직은 변경하지 않는다.
- **신규 Autoload / 추가 `WorldEnvironment` / UI 변경 금지**.

---

## 2. 파일 변경 목록

| 경로 | 구분 | 역할 |
| :--- | :---: | :--- |
| `res://tools/blender/build_biome01_props.py` | **신규** | Blender 5.3 CLI로 `BIOME-01` 8종 프롭 GLB 생성 (기존 구조 6종 무접촉, 전 서페이스 UV·중립 JRPG 과슈 톤 재질 포함) |
| `res://assets/models/dungeon/event_chest_closed.glb` | **신규** | 닫힌 보물상자 (금속 보강 띠 + 아치형 목재 뚜껑) |
| `res://assets/models/dungeon/event_chest_open.glb` | **신규** | 열린 보물상자 (`state_scenes["opened"]`용) |
| `res://assets/models/dungeon/event_spring_basin.glb` | **신규** | 맑은 수면이 담긴 석조 회복 샘 (`state_scenes["default"]`) |
| `res://assets/models/dungeon/event_spring_dry.glb` | **신규** | 물이 마른 석조 회복 샘 (`state_scenes["depleted"]`) |
| `res://assets/models/dungeon/event_lock_seal.glb` | **신규** | 잠긴 문용 철제 자물쇠·사슬 봉인 (`state_scenes["default"]`, 해금 시 숨김) |
| `res://assets/models/dungeon/event_plaque_stone.glb` | **신규** | 각인된 석조 비석/안내판 (`b1f_plaque_01`용) |
| `res://assets/models/dungeon/decor_wall_medallion.glb` | **신규** | 벽면 부착용 고대 저수조 문장 릴리프 (`north_wall` / `east_wall` 앵커용) |
| `res://assets/models/dungeon/decor_urn_cluster.glb` | **신규** | 코너 배치용 풍화된 석조·도기 항아리 3개 묶음 (`nw_corner` / `ne_corner` 앵커용) |
| `res://tools/validate_3d_modules.gd` | 수정 | `decor*` 접두사 검증(`_validate_decor_module`, `DECOR_MAX_SIZE_XZ = 1.2`, `DECOR_MAX_SIZE_Y = 2.2`) 추가 |
| `res://scripts/map_data.gd` | 수정 | 1층(`B1F`)·2층(`B2F`)에 `EventProps` 연결·기믹 샘플 4종 및 `decor_props` 4건 배치 |
| `res://scripts/tests/test_runner.gd` | 수정 | `BIOME-01` 스위트 추가 (8종 GLB 로드, 1~2층 `EventProps`/`DecorProps` 배치 및 상태 전환, 0 누수 검증) |
| `res://docs/BIOME_01_LOG.md` | **신규** | Antigravity 구현 완료 보고서 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `BIOME-01` 완료 상태 및 `dungeon` GLB 수(`6 → 14`), 테스트 수 갱신 |

---

## 3. Blender 5.3 프롭 8종 제작 규격 (`tools/blender/build_biome01_props.py`)

### 3.1 공통 3D 계약 및 재질 규칙
- **좌표·원점**: Y-up (Blender Z-up에서 glTF Export `+Y Up` 적용), 원점은 바닥 중앙 `(0, 0, 0)`, 정면은 Godot 로컬 `-Z` 방향.
- **크기 한계 (`validate_3d_modules.gd` 준수)**:
  - `event_*.glb`: X/Z 각 `<= 1.20m`, Y `<= 2.20m`.
  - `decor_*.glb`: X/Z 각 `<= 1.20m`, Y `<= 2.20m`. 벽면 부착형(`decor_wall_medallion.glb`)은 바닥 기준이 아니라 앵커 오프셋(`prop_offset.y = 1.35`)으로 높이를 맞추므로 메시 자체는 원점 `(0, 0, 0)` 중심(두께 Z `<= 0.14m`, 반폭 X `<= 0.42m`, 높이 Y `<= 0.84m`)으로 제작한다.
- **재질 및 색감 (중립 고유색 원칙)**:
  - 베이킹된 주황/노란 조명을 절대 넣지 않고, 지하 저수조(`dungeon`)의 차가운 석조 톤과 어울리는 **무광~저광택 중립 고유색(JRPG 과슈 톤)** `Principled BSDF` 재질 + 모든 메시 스마트 UV 언랩(`ARRAY_TEX_UV` 100% 보장)을 적용한다.
  - 거칠기(`Roughness`): 석재 `0.78~0.88`, 목재 `0.72~0.82`, 낡은 철/청동 `0.42~0.55`, 회복 샘 수면 `0.15`(약한 청록 Emission `0.25` 허용).

### 3.2 8종 개별 모델 사양

| 파일명 | 카테고리 | 목표 크기 (W × H × D, m) | 조형 포인트 |
| :--- | :---: | :---: | :--- |
| `event_chest_closed.glb` | `EventProps` | `0.86 × 0.62 × 0.56` | 사각 목재 몸통 + 아치형 뚜껑 + 양측/중앙 철제 보강 띠 3줄 + 정면(`-Z`) 자물쇠 걸쇠 |
| `event_chest_open.glb` | `EventProps` | `0.86 × 0.88 × 0.68` | 동일 몸통 + 뚜껑을 뒤쪽(`+Z`)으로 약 `105°` 열어젖힌 형태 + 빈 내부 음영 처리 |
| `event_spring_basin.glb` | `EventProps` | `1.04 × 0.78 × 1.04` | 팔각형 석조 받침대 + 홈이 파인 석조 수반 + 맑은 청록색 수면 디스크 + 상단 림 베벨 |
| `event_spring_dry.glb` | `EventProps` | `1.04 × 0.78 × 1.04` | 동일 팔각 석조 수반에서 수면을 제거하고 마른 어두운 석재 바닥만 노출 (`depleted` 상태용) |
| `event_lock_seal.glb` | `EventProps` | `0.72 × 0.96 × 0.22` | 교차된 철제 빗장 2본 + 중앙 대형 자물쇠 문장 (문 타일 중앙 눈높이 부근 배치용, `prop_offset.y = 0.75`) |
| `event_plaque_stone.glb` | `EventProps` | `0.68 × 1.28 × 0.26` | 받침석 + 상단 아치형 석비 + 정면(`-Z`) 음각 프레임 패널 |
| `decor_wall_medallion.glb` | `DecorProps` | `0.74 × 0.74 × 0.12` | 팔각/원형 석조 외곽 링 + 중앙 양각 마름모(Astrolabe 모티프) + 뒷면 평면 밀착 |
| `decor_urn_cluster.glb` | `DecorProps` | `0.78 × 0.72 × 0.74` | 대/중/소 도기·석조 항아리 3개 비대칭 군집 (코너 바닥 안정 접지) |

---

## 4. `validate_3d_modules.gd` 확장 규격

- `_validate_module()` 분기에 `if file_name.begins_with("decor"): return _validate_decor_module(path, registry)`를 추가한다.
- `_validate_decor_module()`은 `_validate_event_scene()`과 동일한 방식으로 `PackedScene` 로드, `MeshInstance3D` 존재 확인, 전 서페이스 `ARRAY_TEX_UV` 및 `surface_get_material != null` 검증, 바운딩 크기(`size.x <= 1.2`, `size.z <= 1.2`, `size.y <= 2.2`)를 검증한다.

---

## 5. `MapData` 1~2층 배치 사양 (`res://scripts/map_data.gd`)

기존 1~2층 이벤트 ID와 기능은 모두 유지하며, 통로 이동과 기존 테스트 회귀를 일으키지 않는 검증된 좌표에만 프롭과 기믹을 배치한다.

### 5.1 1층 (`floor_id = 1`, `B1F` 지하 저수조)

**`events` 갱신 및 추가**:

| 좌표 | 이벤트 ID | 타입 / 트리거 | 상태 및 프롭 연결 (`state_scenes` / `prop_scene`) | 비고 |
| :--- | :--- | :--- | :--- | :--- |
| `(3, 1)` | `b1f_plaque_01` (기존) | `message` / `on_interact` | `prop_scene`: `event_plaque_stone.glb`, `prop_offset`: `(0.0, 0.0, -0.62)`, `prop_rotation_degrees`: `(0, 180, 0)` | 기존 비석 이벤트에 3D 석비 부착 (북쪽 벽 측) |
| `(1, 3)` | `b1f_chest_01` (**신규**) | `chest` / `on_interact` | `state_scenes`: `"default"` → `event_chest_closed.glb`, `"opened"` → `event_chest_open.glb` (`prop_offset`: `(0.0, 0.0, 0.0)`, `prop_rotation_degrees`: `(0, 0, 0)`) | 시작점 서쪽 복도. 보상: `gold: 50`, `items: [{ "item_id": "item_rusty_key", "quantity": 1, "identified": true }]` |
| `(3, 3)` | `b1f_healing_spring_01` (**신규**) | `healing_spring` / `on_interact` | `state_scenes`: `"default"` → `event_spring_basin.glb` + 시안 `OmniLight3D` (`energy: 0.75`, `range: 3.4`) | 영구 회복 샘 (`heal_mode: "alive_full"`, `max_uses: 0`) |
| `(12, 5)` | `b1f_locked_door_01` (**신규**) | `locked_door` / `on_interact` | `conditions`: `{ "required_item_id": "item_rusty_key" }`, `data`: `{ "consume_key": false }`, `state_scenes`: `"default"` → `event_lock_seal.glb` (`prop_offset`: `(0.0, 0.75, 0.0)`), `"unlocked"` → `""` | 기존 문 타일(`tile = 2`) 활용. `b1f_chest_01`의 열쇠로 해금 테스트 가능 |

**`decor_props` 추가 (비로직 수동 장식)**:

| ID | 좌표 | `anchor` | `prop_scene` | `prop_offset` |
| :--- | :---: | :---: | :--- | :---: |
| `b1f_decor_medallion_01` | `(2, 1)` | `"north_wall"` | `res://assets/models/dungeon/decor_wall_medallion.glb` | `Vector3(0.0, 1.35, 0.0)` |
| `b1f_decor_urns_01` | `(1, 1)` | `"nw_corner"` | `res://assets/models/dungeon/decor_urn_cluster.glb` | `Vector3.ZERO` |
| `b1f_decor_urns_02` | `(5, 1)` | `"ne_corner"` | `res://assets/models/dungeon/decor_urn_cluster.glb` | `Vector3.ZERO` |

### 5.2 2층 (`floor_id = 2`, `B2F` 지하 저수조)

**`events` 추가**:

| 좌표 | 이벤트 ID | 타입 / 트리거 | 상태 및 프롭 연결 (`state_scenes`) | 비고 |
| :--- | :--- | :--- | :--- | :--- |
| `(5, 1)` | `b2f_healing_spring_01` (**신규**) | `healing_spring` / `on_interact` | `state_scenes`: `"default"` → `event_spring_basin.glb` (시안 라이트 `energy: 0.75`), `"depleted"` → `event_spring_dry.glb` (라이트 없음) | 2회 한정 회복 샘 (`heal_mode: "hp_only"`, `max_uses: 2`) — 고갈 시 모델·조명 전환 검증 |

**`decor_props` 추가**:

| ID | 좌표 | `anchor` | `prop_scene` | `prop_offset` |
| :--- | :---: | :---: | :--- | :---: |
| `b2f_decor_medallion_01` | `(5, 2)` | `"east_wall"` | `res://assets/models/dungeon/decor_wall_medallion.glb` | `Vector3(0.0, 1.35, 0.0)` |

---

## 6. 수락 기준 및 자동화 검증

### 6.1 신규 헤드리스 테스트 스위트 (`res://scripts/tests/test_runner.gd`)
기존 `119 suites / 1205 assertions` 전량 통과에 더해 아래 `BIOME-01` 스위트를 추가한다.

1. **8종 GLB 로드 검증**: `AssetRegistry.load_prop_scene()`로 신규 8종 GLB가 모두 `null` 없이 로드되는지 확인.
2. **1층·2층 실제 배치 및 상태 전환 검증**:
   - Floor 1 빌드 시 `EventProps`에 `b1f_plaque_01`, `b1f_chest_01`, `b1f_healing_spring_01`, `b1f_locked_door_01` 4종, `DecorProps`에 3종이 생성됨을 확인.
   - `b1f_chest_01` 상호작용 → `"opened"` 전이 + `event_chest_open.glb` 교체 확인 → 획득한 `item_rusty_key`로 `b1f_locked_door_01` 해금 → `"unlocked"` 전이 + `event_lock_seal.glb` 숨김 확인.
   - Floor 2 빌드 시 `b2f_healing_spring_01` 2회 사용 후 `"depleted"` 전이 + `event_spring_dry.glb` 교체 및 `DecorProps` 1종 생성 확인.
3. **회귀 및 누수 검증**: Floor 1 ↔ Floor 2 ↔ Floor 3 왕복 시 `ObjectDB` 누수 `0`, Floor 3(`forest`) `DecorProps == null` 및 `builder_children == 11` 불변 확인.

### 6.2 필수 검증 명령 (전부 exit code `0` 필수)
```powershell
& "D:\Blender Foundation\Blender 5.3\blender.exe" --background --python tools/blender/build_biome01_props.py
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon
powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome forest
godot --headless --path . --script res://scripts/tests/test_runner.gd
python tools/validate_localization.py
godot --headless --path . --script res://tools/profile_forest_regions.gd
```

### 6.3 완료 보고 의무 (Antigravity 필수)
- 빌드 및 검증 완료 후 `res://docs/BIOME_01_LOG.md`를 작성하여 생성된 8종 GLB 목록, `validate_3d_modules.gd` 출력(`dungeon` 14종 / `forest` 8종 0 violations), 신규 테스트 결과를 기록한다.
- `res://docs/PROJECT_CONTEXT.md`에 `BIOME-01` 완료 내역과 갱신된 `dungeon` GLB 수(`14`), 테스트 수를 반영한다.
