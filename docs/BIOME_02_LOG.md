# BIOME-02 구현 로그 (`dungeon_arena` 바이옴 & 신규 던전 `Arena_GPT`, `floor_id = 4`)

- **작성일**: 2026-12-18
- **기준 스펙**: `docs/BIOME_02_Arena_GPT.md`
- **배정 ID / 층**: `floor_id = 4` (`MapData.ARENA_GPT_FLOOR = 4`), `dungeon_id = "arena_gpt"`, `biome = "dungeon_arena"`, 표시명 `Arena_GPT` / `Arena_GPT (F1)`
- **엔진 / 툴 환경**: Godot 4.7.2 (Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`, 단일 `WorldEnvironment` · `background_canvas_max_layer = 2`) · Blender 5.3.1

---

## 1. 실제 변경 및 추가 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://assets/textures/dungeon_arena/pbr_2k/*.jpg` (+ `.import`) | 검증/임포트 | 사전 배치 6종 × 3맵 = **18장** `2048×2048` 2K PBR(`rock`, `floor`, `ceiling`, `trim`, `forged_iron`, `arena_sand` × `_diff`/`_nor_gl`/`_rough`) 원본 무변경 검증 + 전량 `mipmaps/generate=true`·OpenGL `+Y` 노멀(`compress/normal_map=1`, `invert_y=false`) 임포트 완료 |
| `res://tools/blender/build_dungeon_arena_structure.py` | **신규** | `dungeon_arena` 전용 독립 Blender 5.3 CLI 6종 구조 모듈 빌더 (기본 실행 시 기존 `.glb` 보호 중단, `-- --overwrite` 명시 시에만 재생성, 기존 `build_dungeon_modules.py`/`build_forest_modules.py`/`build_3d_modules.ps1` 무수정) |
| `res://assets/models/dungeon_arena/{bank_a,bank_b,bank_c,bank_grate,corner_outer,vault_rib}.glb` (+ `.import`) | **신규(6개)** | `dungeon_arena` 전용 정적 단일 `MeshInstance3D` + Identity Transform 3D 모듈 6종 생성 및 임포트 |
| `res://scripts/core/asset_registry.gd` | 수정 | `load_pbr_material()`에 옵셔널 `"metallic"` 파라미터(기본값 `0.0`, 캐시 키 분리) 지원 추가 |
| `res://scripts/data/biome_config.gd` | 수정 | 신규 옵셔널 `@export` 11종(`pbr_grate_base_path`, `pbr_sand_base_path`, `modular_grate_wall_path`, `enable_arched_ceiling`, `arched_ceiling_spring_y`, `arched_ceiling_segments`, `lantern_light_height`, `lantern_light_corridor_inset`, `lantern_light_entrance_energy`, `lantern_light_entrance_range`, `fog_depth_curve`) + `BIOMES["dungeon_arena"]` 등록 및 `from_biome_dict()` 연동 |
| `res://scripts/environment_controller.gd` | 수정 | `_apply_world_environment()`에 `env.fog_depth_curve = float(biome.get("fog_depth_curve", 1.0))` 적용 (`dungeon`/`forest` 기본값 `1.0` 불변) |
| `res://scripts/systems/dungeon_edge_planner.gd` | 수정 | `MapData.get_floor_wall_overrides(floor_id)` 연동으로 벽면 `(gx, gy, dir)`의 `"grate"` 지정분을 `grate_walls` 리스트로 분리 (통행 가능 인접 셀 방향 배제, 기존 1~3층 결과 100% 불변) |
| `res://scripts/dungeon_builder.gd` | 수정 | `ArenaSandFloorMesh` 비중복 바닥 분리(`arena_sand` 20셀), `enable_arched_ceiling` 배럴/코브 볼트 아치 천장(`1.90..2.56m`, `16`분할, 호 길이/진행 방향 `2.0m` UV), `ModularGrateWalls` 멀티서피스 비파괴 키워드 PBR(`forged_iron` `metallic=0.64` / `trim` / `rock` / `cavity` 원본 보존), `edge_props` 미사용 시 벽면+모래 입구 강조(`(9, 8)` 좌우 2개, `2.65`/`4.2m`)+회랑 교대+홀 보조 `LanternLights`(`<=24`, `shadow_enabled=false`) 배치 및 `_clear_existing_meshes()` 완전 정리 |
| `res://scripts/map_data.gd` | 수정 | `const ARENA_GPT_FLOOR: int = 4`, `get_floor_wall_overrides()`(+ override API) 및 `FLOORS[4]`(`Arena_GPT`, 20×20, 통행 52셀, `arena_sand` 20셀, `wall_overrides` 6면, `(9, 17)` `town_exit`, `decor_props = []`) 추가 |
| `res://data/localization/world_strings.csv` | 수정 | `DUNGEON_ARENA_GPT_NAME`, `DUNGEON_ARENA_GPT_F1_NAME` 2개 키 추가 (`673` → **`675`키**) |
| `res://scripts/town/town_ui.gd` | 수정 | `ScreenState.TOWN_WORLD_MAP` 3번째 메뉴 항목 `depart_arena_gpt` 및 `on_depart_arena_gpt_pressed()` 추가 (스크롤바 0개, `ko`↔`en` 0px 시프트 유지) |
| `res://scripts/tests/test_runner.gd` | 수정 | `TOWN_WORLD_MAP` 메뉴 수 단언(`2 → 3`) 갱신 + `BIOME-02 / Arena_GPT` 스위트 4종(Suites 125~128, +12 assertions) 추가 → 총 **128 suites / 1227 passed, 0 failed** |
| `res://docs/BIOME_02_LOG.md` | **신규** | 본 BIOME-02 구현·검증·시각 검수 보고서 작성 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `dungeon_arena` 바이옴, `Arena_GPT`(`floor_id = 4`), 신규 `BiomeConfig`/`MapData`/`DungeonEdgePlanner`/`DungeonBuilder` 확장, `675` 현지화 키 및 최신 검증 기준선(`128 suites / 1227 assertions`) 반영 |

---

## 2. 신규 생성 6종 구조 GLB 검수 표 (`res://assets/models/dungeon_arena/`)

| 파일명 | 분류 | 삼각형 수 | 서페이스 / 재질명 | 실측 치수 (`W × H × D`, m) | `min_y` / `max_d` (m) | 크기 / SHA-256 앞 12자리 | `validate_3d_modules.gd` |
| :--- | :---: | ---: | :--- | :---: | :---: | :--- | :---: |
| `bank_a.glb` | `bank` | `1,424` | `1` (`ArenaWallRock`) | `2.0000 × 2.6000 × 0.3303` | `-0.0400` / `0.1103` | `308,876 B` · `4766E401F2AC` | **OK** (`uv+mat=OK`) |
| `bank_b.glb` | `bank` | `1,424` | `1` (`ArenaWallRock`) | `2.0000 × 2.6000 × 0.3739` | `-0.0400` / `0.1539` | `308,968 B` · `5658F18B2B47` | **OK** (`uv+mat=OK`) |
| `bank_c.glb` | `bank` | `1,424` | `1` (`ArenaWallRock`) | `2.0000 × 2.6000 × 0.4093` | `-0.0400` / `0.1893` | `306,284 B` · `90197D2B1933` | **OK** (`uv+mat=OK`) |
| `bank_grate.glb` | `bank` | `840` | `4` (`ArenaWallRock`, `ArenaTrim`, `ArenaForgedIron`, `ArenaCavity`) | `2.0000 × 2.6000 × 0.4350` | `-0.0400` / `0.2150` | `745,620 B` · `81DEC7672764` | **OK** (`uv+mat=OK`) |
| `corner_outer.glb` | `corner` | `156` | `1` (`ArenaTrim`) | `0.3500 × 2.6000 × 0.3500` | `-0.0400` / `0.1570` | `245,000 B` · `546A29328CFB` | **OK** (`uv+mat=OK`) |
| `vault_rib.glb` | `vault` | `132` | `1` (`ArenaTrim`) | `2.0000 × 0.6600 × 0.0900` | `+1.9000..2.5600` / `0.0450` | `242,380 B` · `CC2358FCB24F` | **OK** (`uv+mat=OK`) |

- **덮어쓰기 보호 확인**: 기본 실행 재호출 시 `[PROTECTED] Existing GLB(s) detected; refusing to overwrite without --overwrite` 출력 후 즉시 중단하며 6종 GLB SHA-256 100% 불변(`exit code 0`).
- **기존 바이옴 GLB 보호 확인**: `dungeon` 14종 및 `forest` 8종 무접촉·무변경.

---

## 3. 섹션 8 필수 검증 커맨드 실행 결과 (7종 전량 exit code `0`)

| # | 실행 커맨드 | 검증 결과 요약 | exit code |
| :-: | :--- | :--- | :---: |
| 1 | `& "D:\Blender Foundation\Blender 5.3\blender.exe" --background --factory-startup --python-exit-code 1 --python tools/blender/build_dungeon_arena_structure.py` | 1차 실행 6종 GLB 생성 OK / 재실행 덮어쓰기 보호(`[PROTECTED]`) SHA-256 100% 불변 확인 | **`0`** |
| 2 | `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon_arena` | `--import` OK → `validate_3d_modules.gd --biome dungeon_arena` **6 modules OK (0 violations)** → `test_runner.gd` **128 suites / 1227 passed, 0 failed (0 leaks)** → `validate_localization.py` **675 keys OK** | **`0`** |
| 3 | `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome dungeon` | `--import` OK → `validate_3d_modules.gd --biome dungeon` **14 modules OK (0 violations)** → `test_runner.gd` **128 suites / 1227 passed, 0 failed (0 leaks)** → `validate_localization.py` **675 keys OK** | **`0`** |
| 4 | `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1 -Biome forest` | `--import` OK → `validate_3d_modules.gd --biome forest` **8 modules OK (0 violations)** → `test_runner.gd` **128 suites / 1227 passed, 0 failed (0 leaks)** → `validate_localization.py` **675 keys OK** | **`0`** |
| 5 | `godot --headless --path . --script res://scripts/tests/test_runner.gd` | **`=== TEST SUMMARY: 1227 passed, 0 failed ===`** (128 suites, `BIOME-02` 격리 `--verbose` 0 누수 확인; 아래 누수 검사 노트 참조) | **`0`** |
| 6 | `python tools/validate_localization.py` | **`OK: Checked 675 string keys across 7 CSV files, 1 dialog files, and 12 master files.`** | **`0`** |
| 7 | `godot --headless --path . --script res://tools/profile_forest_regions.gd` | `4x4` `417.83ms` / `5x5` `416.72ms` / `20x20` `416.64ms`, `1,867` 인스턴스·`206,310` 삼각형 불변, 5회 왕복 `builder_children=11`, `outdoor_nodes=133`, `orphan_delta=0` | **`0`** |

### 누수 검사 기록
- `build_3d_modules.ps1` 파이프라인 3회 연속 실행(`dungeon_arena` / `dungeon` / `forest`) 및 `profile_forest_regions.gd` 5회 왕복, `BIOME-02` Suite 127의 3회 전환(`dungeon(1) → arena_gpt(4) → forest(3) → arena_gpt(4)`), `BIOME-02` 격리 `--verbose` 실행에서 **ObjectDB 누수 0건**을 확인했다.
- 단독 `test_runner.gd` 실행 종료 직전 간헐적으로 출력된 `4 ObjectDB instances were leaked at exit`를 `--verbose`로 추적한 결과, `BIOME-02` 코드가 아닌 기존 최종 스위트(`test_windows_release_build_pipeline`)의 `town_default.ogg`(`AudioStreamOggVorbis` / `OggPacketSequence`) 오디오 스레드 종료 타이밍에 기인한 기존 현상으로 확인되었다.

---

## 4. 신규 `BIOME-02 / Arena_GPT` 테스트 스위트 요약 (Suites 125 ~ 128, +12 assertions)

- **Suite 125** (`test_biome02_arena_config_6_glbs_and_18_pbr_maps`): `BiomeConfig.has_biome("dungeon_arena")` 및 확정 파라미터, 6종 GLB 로드·치수·반 텍셀 클램핑 UV·`bank_grate` 3+서페이스·`vault_rib` `0.09m` 두께, 18장 2K PBR `2048×2048` 밉맵·노멀·거칠기 RED·`forged_iron` `metallic = 0.64` 로드 검증.
- **Suite 126** (`test_biome02_arena_gpt_map_surfaces_grates_and_vault_build`): `ARENA_GPT_FLOOR == 4`, `52` 통행 셀(`20` `arena_sand` + `32` 일반 판석, Z-fighting `0`건), `WaterFloorMesh`/`SwampFloorMesh`/`EventProps`/`DecorProps == null`, `6`면 철창 비파괴 멀티서피스 키워드 PBR(`iron=0.64`/`trim=0.0`/`rock=0.0`/`cavity` 원본 보존 및 원천 GLB 무변경), 통행 방향 `wall_override` 거부, `5`개 `trim` 볼트 리브, `1.90..2.56m` 아치 천장, `TownUI` `TOWN_WORLD_MAP` 3번째 항목(`ko`↔`en` 0px 시프트, 스크롤바 0개) 및 출정 검증.
- **Suite 127** (`test_biome02_arena_env_lantern_lights_and_3x_roundtrip_zero_leaks`): 단일 `WorldEnvironment`(`background_canvas_max_layer == 2`), `torch_enabled == false`, `#969FC5` 환경광 / `#726F89` 안개(`3.5..16.0m`, `fog_depth_curve == 1.25`) 및 기존 바이옴 복귀 시 `1.0` 복원, `22`개(`1..24`) 그림자 없는 `#FFAE60` `LanternLights` + `(9, 8)` 입구 강조 광원 2개(`energy = 2.65`, `range = 4.2m`, 최소 간격 `1.36m >= 0.5m`), `dungeon(1) → arena_gpt(4) → forest(3) → arena_gpt(4)` 3회 전환 누수 `0` 검증.
- **Suite 128** (`test_biome02_existing_biomes_zero_regression`): `forest`(`floor_id = 3`: `1,867` 인스턴스, `builder_children == 11`, `DecorProps == null`, `SwampFloorMesh`, `1.8m` 트라이플래너) 및 `dungeon`(`floor_id = 1`: `2.55m` 평면 천장, `DoorLintelMesh`, `24`개 `LanternLights`, `WaterFloorMesh`) 0 회귀 검증.

---

## 5. 시각 검수 결과 (Godot 4.7.2 D3D12 Forward+ `1280 × 720` 실렌더)

마을(`TOWN_WORLD_MAP`) → `Arena_GPT` 출정 후 1인칭 시점으로 `(9, 17)`, `(9, 15)`, `(9, 13)`(동쪽 철창 근접), `(9, 9)`, `(9, 6)`을 실제 D3D12 Forward+ 렌더링으로 캡처·검수했다:
- **벽 이음선 & 수직 방향**: `bank_a/b/c`와 `bank_grate` 양 끝 단면이 100% 일치해 수직 틈 0건. 하단(`y = 0`)에 어두운 습기/이끼 석조, 상단으로 갈수록 건조 석조가 자연스럽게 배치됨.
- **아치 천장 틈**: 직선 회랑의 `16`분할 배럴 볼트 + `vault_rib.glb` 5개 밀착 확인. 1차 검수에서 발견된 홀 중앙 교차 볼트 하향 꼭짓점을 코브 볼트(`2.56m` 홀 천장 + 벽면/입구 곡면 접합)로 보정해 홀과 회랑 입구 모두 틈·돌출 없이 깔끔히 마감됨.
- **철창 실루엣**: `(9, 15)`·`(9, 13)` 양측 `bank_grate.glb` 6면에서 9개 세로 단철 봉(`metallic = 0.64`)·2개 가로 띠·절석 프레임·어두운 감방 내부(`ArenaCavity`)가 뚜렷한 실루엣으로 표현됨.
- **모래 경계 & 명암 대비**: `(9, 9)` 아치 입구 양측 `corner_outer.glb` 기둥과 입구 강조 광원(`2.65`, `4.2m`) 너머로 `(9, 6)`의 밝은 모래 바닥(`ArenaSandFloorMesh`, 20셀)과 주변 판석(`FloorMesh`, 32셀)이 Z-fighting 없이 선명히 구분됨.
- **마을 귀환**: `(9, 17)`에서 `town_exit` 상호작용 실행 시 `GameState.Mode.TOWN` 및 `TownUI.visible == true`로 정상 복귀 확인.

---

## 6. 미해결 사항 / 비목표(Non-Goals) 메모
- 본 단계 스펙(섹션 1.3)에 따라 인물, 횃불 3D 모델(`enable_modular_edge_props = false`), 사슬·깃발·방패·상자·가동 철문, 3D `EventProps`/`DecorProps`, 신규 전투/BGM/SFX는 의도적으로 미포함 상태이며 후속 `BIOME-02.x` 단계에서 확장 가능하다.
- `test_runner.gd` 단독 실행 시 기존 마지막 스위트(`test_windows_release_build_pipeline`)의 `town_default.ogg` 비동기 정리 타이밍으로 간헐적 4건 경고가 남을 수 있으나(`BIOME-02`와 무관, 격리 검증 및 파이프라인 3회 연속 0 누수 확인), 필요 시 별도 오디오 테스트 정리 패치에서 `AudioManager` 정지 대기 프레임을 보강할 수 있다.
