# SPEC-22: 숲 바이옴(Floor 3) Blender 5.3 CLI 모듈 제작·정규화 파이프라인 (Phase 3)

- **작성일**: 2026-12-12
- **대상 엔진 / 툴**: Godot 4.7.2 (Forward+ D3D12, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`) · **Blender 5.3** (`D:\Blender Foundation\Blender 5.3\blender.exe`)
- **선행 완료 기준**: `SPEC-21` (`test_runner.gd` **87 suites / 1111 assertions**, `validate_localization.py` **660 keys**, `validate_3d_modules.gd` OK)
- **기준 설계 문서**: `Forest_Polygon_Pipeline.md` (4장), `SPEC_20_LOG.md`, `SPEC_21_LOG.md`

---

## 1. 목표, 범위 및 명시적 비목표

### 1.1 구현 목표
로컬에 설치된 **Blender 5.3 CLI(`-b --factory-startup -P`)**를 이용해, `SPEC-20`/`SPEC-21`이 준비한 모든 숲 바이옴 슬롯(벽 3변형, 외각 코너, 나무 2변형, 하단 소품, 이벤트 3D 종꽃)에 **UV 매핑·재질이 적용된 1차 모듈 세트(`.glb` 8종)**를 재현 가능하게 생성하고, 향후 외부 CC0/AI 3D 원재료(`.glb`)를 규격에 맞게 일괄 변환할 수 있는 **정규화 스크립트 및 원클릭 검증 파이프라인**을 구축한다.

### 1.2 포함 범위 (Phase 3)
1. **공용 Blender 5.3 모듈 규칙 라이브러리 (`tools/blender/common_rules.py`)**:
   - 단위(`1m`), 바닥 중앙 피벗 `(0, 0, 0)`, 정면 `-Z`, Y-up, 노멀 재계산, 삼각형 분할, UV 언랩/투영, 기존 `res://assets/textures/forest/` 고해상도 2D 텍스처를 바인딩한 `Principled BSDF` 재질 생성, GLB 임베드 익스포트 공통 유틸리티.
2. **숲 바이옴 8종 모듈 자동 생성기 (`tools/blender/build_forest_modules.py`)**:
   - 기존 `res://assets/textures/forest/` 내 실제 존재하는 텍스처(벽/이끼/나무껍질/바닥 등, 없을 시 프로시저럴 베이스 컬러 폴백)를 탐색해 UV 매핑된 8종 `.glb`를 `res://assets/models/forest/`에 생성:
     - `bank_a.glb`, `bank_b.glb`, `bank_c.glb` (양 끝 단면 100% 동일, 중앙 굴곡·돌출 변형 3종)
     - `corner_outer.glb` (외각 모서리 108곳 직각 이음새 필러 1종)
     - `tree_a.glb`, `tree_b.glb` (굽은 줄기·밑동 뿌리·`Y > 2.35m` 상단 가지 변형 2종)
     - `prop_tuft_a.glb` (벽 하단 132곳 부착용 이끼 바위/풀뭉치 소품 1종)
     - `event_flower.glb` (`(3, 1)` 이벤트용 휘어진 줄기·잎·발광 푸른 종꽃 3D 랜드마크 1종)
3. **외부/AI 3D 원재료 정규화기 (`tools/blender/normalize_raw_glb.py`)**:
   - 사용자가 `tools/blender/raw/`에 넣은 외부 `.glb`(접두사 `bank*`, `tree*`, `corner*`, `prop*`, `event*`)를 읽어 목표 치수 스케일링, 바닥 중앙 피벗·`-Z` 정면 정렬, `Decimate` 폴리곤 경량화, `Y < 2.10m` 돌출 리포트 후 `res://assets/models/forest/`로 익스포트.
4. **원클릭 빌드·검증 스크립트 (`tools/build_3d_modules.ps1`)**:
   - 기본 경로 `D:\Blender Foundation\Blender 5.3\blender.exe` (환경변수 `BLENDER_EXE` 또는 `PATH`의 `blender` 오버라이드 지원)로 생성 → `godot --headless --import` → `validate_3d_modules.gd` → `test_runner.gd` 일괄 실행.
5. **`BiomeConfig` (`forest`) 모듈 경로 연결 & `tools/validate_3d_modules.gd` UV/재질 검수 강화**:
   - `forest` 바이옴 기본 설정을 위 8종 모듈 경로로 연결(기존 테스트용 무텍스처 `bank.glb`/`tree.glb`는 `bank_a`/`tree_a` 전환 후 정리하거나 하위 호환 처리).
   - `validate_3d_modules.gd`에 UV(`ARRAY_TEX_UV`) 및 재질 슬롯 유무 검증 추가.
6. **`test_runner.gd` SPEC-22 회귀 및 통합 검증 스위트 추가**.

### 1.3 명시적 비목표 (Non-Goals — 본 스펙에서 절대 구현 금지)
- **Phase 4 (Windows Forward+ GPU 프로파일링, 구역 크기 4×4/5×5/전체 벤치마크, `EnvironmentController` 조명·안개·SSAO 튜닝)**는 본 스펙에서 수행하지 않는다.
- **`dungeon` 석조 바이옴용 3D 모듈 생성**은 후속 스펙 범위이며 `dungeon`은 `use_modular_edges = false`를 유지한다.
- `PlayerController`, `AutomapUI`, `EnvironmentController`, `SaveManager`, UI, 로컬라이제이션 CSV(`660 keys`), 단일 `WorldEnvironment`, 단일 Autoload(`LocalizationManager`), `use_pixel_filter = false`는 변경하지 않는다.
- `tools/blender/` 및 `tools/blender/raw/`는 기존 `export_presets.cfg`의 `tools/*` 제외 규칙을 유지해 릴리즈 빌드에 포함되지 않게 한다.

---

## 2. 파일 변경 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://tools/blender/common_rules.py` | 신규 | Blender 5.3 전용 공용 유틸리티 (씬 초기화, `bmesh` 노멀·삼각화·UV 투영, 텍스처 임베드 `Principled BSDF` 머티리얼, AABB/절단면 사전 점검, GLB 익스포트) |
| `res://tools/blender/build_forest_modules.py` | 신규 | 숲 바이옴 8종 모듈(`bank_a/b/c`, `corner_outer`, `tree_a/b`, `prop_tuft_a`, `event_flower`) 생성 스크립트 |
| `res://tools/blender/normalize_raw_glb.py` | 신규 | `tools/blender/raw/*.glb` 외부/AI 3D 원재료를 규격·피벗·폴리곤 예산에 맞춰 정규화·익스포트하는 CLI 스크립트 |
| `res://tools/blender/raw/.gitkeep` | 신규 | 향후 외부/AI 3D 원재료 투입용 디렉터리 유지 (대용량 원본 `.glb`는 `.gitignore` 권장 안내 포함) |
| `res://tools/build_3d_modules.ps1` | 신규 | Blender 5.3 생성 → Godot 임포트 → `validate_3d_modules.gd` → `test_runner.gd` 원클릭 검증 파이프라인 스크립트 |
| `res://assets/models/forest/*.glb` | 신규/교체 | `bank_a.glb`, `bank_b.glb`, `bank_c.glb`, `corner_outer.glb`, `tree_a.glb`, `tree_b.glb`, `prop_tuft_a.glb`, `event_flower.glb` (8종 생성 산출물) |
| `res://scripts/data/biome_config.gd` | 수정 | `forest` 바이옴 기본 모듈 경로를 신규 8종(`bank_a/b/c`, `corner_outer`, `tree_a/b`, `prop_tuft_a`)으로 연결 |
| `res://tools/validate_3d_modules.gd` | 수정 | 모든 `.glb` 모듈의 UV(`ARRAY_TEX_UV` 비어있지 않음) 및 재질 슬롯(`surface_get_material != null`) 검수 추가, 8종 전체 통과 확인 |
| `res://scripts/tests/test_runner.gd` | 수정 | SPEC-22 신규 헤드리스 테스트 스위트 3종(Suites 88~90) 추가 (기존 87 suites / 1111 assertions 회귀 유지) |
| `res://docs/SPEC_22_LOG.md` | 신규 | 구현 완료 후 Antigravity가 자동 작성하는 SPEC-22 구현 및 검증 로그 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | 구현 완료 후 Antigravity가 SPEC-22 마일스톤 및 최신 기준선으로 갱신 |

---

## 3. Blender 5.3 CLI 구현 및 호환성 규칙

### 3.1 실행 환경 및 호출 규칙
- 기본 Blender 실행 파일 경로: `D:\Blender Foundation\Blender 5.3\blender.exe`
- 스크립트 및 `build_3d_modules.ps1`는 다음 우선순위로 실행 파일을 해석한다:
  1. CLI 인자 `-BlenderExe` (있는 경우)
  2. 환경변수 `$env:BLENDER_EXE`
  3. `"D:\Blender Foundation\Blender 5.3\blender.exe"` (존재 시)
  4. `PATH`의 `blender`
- 모든 Blender Python 스크립트는 반드시 백그라운드 모드(`if not bpy.app.background: raise RuntimeError(...)`)와 `--factory-startup`으로 실행되도록 작성한다.

### 3.2 Blender 5.3 Python API 주의사항
- `bpy.ops.export_scene.gltf(...)` 호출 시:
  - `export_format="GLB"`, `use_selection=True`, `export_yup=True`, `export_materials="EXPORT"`, `export_normals=True`, `export_texcoords=True`, `export_cameras=False`, `export_lights=False`를 사용한다.
  - Blender 5.3에서 지원하지 않는 구버전 키워드 인자가 있을 경우, `bpy.ops.export_scene.gltf.get_rna_type().properties.keys()`로 지원 파라미터를 확인해 안전하게 필터링하여 전달한다.
- 텍스처 임베드:
  - `res://assets/textures/forest/`에 실제 존재하는 PNG 텍스처(예: 벽/나무껍질/이끼/풀)를 `bpy.data.images.load(path, check_existing=True)`로 로드해 `Principled BSDF`의 `Base Color`에 연결한다(GLB 익스포트 시 자동 임베드됨).
  - 해당 텍스처 파일이 없더라도 스크립트가 중단되지 않도록 자연스러운 숲 팔레트(`Roughness = 0.85~0.92`)의 `Principled BSDF` 기본 색상으로 폴백한다.
  - 발광 꽃봉오리(`event_flower.glb`)는 `Principled BSDF`의 `Emission Color` (`#5ce1e6` 계열) 및 `Emission Strength` (`2.2`)를 설정해 `WorldEnvironment` HDR Glow와 자연스럽게 연동한다.
- 노멀 및 UV:
  - `bmesh.ops.recalc_face_normals()` 및 `bmesh.ops.triangulate()` 적용 후, `bmesh.loops.layers.uv.verify()`를 사용해 모든 면에 결정론적 박스/원통형 UV 좌표를 반드시 기록한다(단색 프로시저럴 셰이더 노드 단독 사용 금지).
- 정적 모듈 변환 규칙:
  - `bank*`, `corner*`, `tree*`, `prop*`는 `AssetRegistry.load_static_module_mesh()` 규격에 맞춰 **단일 메시, 항등 변환(`Transform3D.IDENTITY`), 스킨 없음**으로 익스포트한다.
  - `event_flower.glb`는 `AssetRegistry.load_prop_scene()`으로 로드되므로 다중 재질 슬롯(줄기/잎 vs 발광 꽃봉오리)을 가진 단일 또는 계층 `MeshInstance3D`로 익스포트한다.

---

## 4. 숲 바이옴 8종 모듈 제작 명세 (`build_forest_modules.py`)

| 파일명 | 용도 / 배치 수량(Floor 3) | 치수·돌출 규격 (`validate_3d_modules.gd` 통과 필수) | 형태 및 변형 포인트 |
| :--- | :--- | :--- | :--- |
| `bank_a.glb` | 노출 벽면 (328면 중 ~1/3) | `X: -1.0 ~ +1.0m` (`size.x == 2.0 ± 0.002`), `min_y < 0`, `Y < 2.10m` 돌출 `≤ 0.30m` | 양 끝 단면 고정(이음새 0), 중앙이 완만히 솟은 이끼 언덕 벽 |
| `bank_b.glb` | 노출 벽면 (~1/3) | 위와 동일 (`bank_a`와 양 끝 단면 좌표 100% 일치) | 좌우 비대칭 바위 턱·이끼 층 굴곡 변형 |
| `bank_c.glb` | 노출 벽면 (~1/3) | 위와 동일 (`bank_a`와 양 끝 단면 좌표 100% 일치) | 상단 능선이 2단으로 출렁이는 덤불·흙벽 변형 |
| `corner_outer.glb` | 외각 모서리 (108곳) | `size.x <= 1.1m`, `size.z <= 1.1m`, `Y < 2.10m` 돌출 `< 0.44m`, `min_y < 0` | 직각 벽 이음새를 가리는 둥근 이끼 바위·뿌리 기둥 필러 |
| `tree_a.glb` | 나무+뿌리 (88그루 중 ~1/2) | `Y < 2.10m` `max_d ≤ 0.39m`·`max_x ≤ 1.0m`, 상단 가지(`-Z > 0.4m`) `Y > 2.35m` | 굽은 고목 줄기 + 좌우 뻗은 뿌리 + 통로 위로 아치형 가지 |
| `tree_b.glb` | 나무+뿌리 (~1/2) | 위와 동일 | 반대 방향 굴곡 + 쌍갈래 상단 가지 + 두꺼운 밑동 변형 |
| `prop_tuft_a.glb` | 벽 하단 소품 (132곳) | `size.x <= 0.8m`, `size.y <= 0.65m`, `size.z <= 0.45m`, `min_y <= 0` | 벽 밑동 경계를 흐리는 이끼 바위 + 겹친 풀잎 클러스터 |
| `event_flower.glb` | `(3, 1)` 이벤트 랜드마크 | `size.x <= 0.9m`, `size.z <= 0.9m`, `size.y <= 1.35m` | 휘어진 줄기 + 잎 + 발광(`Emission`) 푸른 종꽃 3송이 군집 |

---

## 5. 외부 원재료 정규화기 명세 (`tools/blender/normalize_raw_glb.py`)

향후 사용자가 CC0 팩이나 AI 3D 툴(Tripo/Meshy/Rodin)에서 구한 원본 `.glb`를 `tools/blender/raw/`에 넣었을 때 아래 명령으로 자동 정규화할 수 있어야 한다:

```sh
"D:\Blender Foundation\Blender 5.3\blender.exe" -b --factory-startup -P tools/blender/normalize_raw_glb.py -- --input tools/blender/raw --output assets/models/forest
```

- **동작 규칙**:
  1. `--input` 폴더에 `.glb`가 없으면 에러 없이 `SKIP: No raw GLB files found.` 출력 후 종료(`0`).
  2. 파일명 접두사(`bank*`, `tree*`, `corner*`, `prop*`, `event*`)에 따라 목표 치수와 폴리곤 예산(`bank ≤ 3500`, `tree ≤ 5000`, `corner/prop ≤ 1500`, `event ≤ 4000` tris)을 자동 선택.
  3. 모든 하위 메시를 결합(`event*`는 다중 재질 유지)·Transform Apply → 바닥 중앙 `(0, 0, 0)` 피벗 정렬 → 목표 폭/높이 리스케일 → 예산 초과 시 `DECIMATE` 모디파이어 적용 → UV 누락 시 자동 Smart UV Project.
  4. `Y < 2.10m` 통로 돌출 수치를 콘솔에 리포트하고 `--output`에 GLB 익스포트.

---

## 6. `BiomeConfig` 연동 & `validate_3d_modules.gd` 강화

1. **`BiomeConfig` (`res://scripts/data/biome_config.gd`)**:
   - `forest` 바이옴 기본 설정을 아래 8종 경로로 갱신:
     - `modular_wall_paths`: `["res://assets/models/forest/bank_a.glb", "res://assets/models/forest/bank_b.glb", "res://assets/models/forest/bank_c.glb"]`
     - `modular_outer_corner_paths`: `["res://assets/models/forest/corner_outer.glb"]`
     - `modular_tree_paths`: `["res://assets/models/forest/tree_a.glb", "res://assets/models/forest/tree_b.glb"]`
     - `modular_base_prop_paths`: `["res://assets/models/forest/prop_tuft_a.glb"]`
   - 구형 테스트 파일 `res://assets/models/forest/bank.glb`, `tree.glb`는 `bank_a.glb`/`tree_a.glb`로 대체되었으므로 제거하고, `test_runner.gd`의 기존 SPEC-20/21 테스트가 경로를 동적으로(`BiomeConfig` 기준) 또는 `bank_a.glb`/`tree_a.glb` 기준으로 참조하도록 정합성을 맞춘다.
2. **`tools/validate_3d_modules.gd`**:
   - 기존 치수·`Y = 2.10m` 절단면 돌출·상단 가지 검수에 더해:
     - 모든 서페이스에 `ARRAY_TEX_UV` 배열이 존재하고 길이가 정점 수와 일치하는지 확인.
     - 모든 서페이스에 재질(`surface_get_material(s) != null`)이 할당되어 있는지 확인.
     - `event*.glb`의 경우 최소 1개 `MeshInstance3D` 및 모든 메시의 UV·재질 존재 여부 확인.

---

## 7. 수락 기준 및 자동화 검증

### 7.1 신규 헤드리스 테스트 스위트 (`res://scripts/tests/test_runner.gd`)
기존 **87 suites / 1111 assertions**에 아래 3개 스위트(Suites 88~90)를 추가한다.
1. **`test_spec22_forest_8_modules_load_uv_and_materials`**: `res://assets/models/forest/`의 8종 GLB(`bank_a/b/c`, `corner_outer`, `tree_a/b`, `prop_tuft_a`, `event_flower`)가 모두 `AssetRegistry`로 정상 로드되고, UV 및 재질 슬롯이 0 누락임을 검증.
2. **`test_spec22_forest_floor3_multi_variant_batches`**: `floor_id = 3` 빌드 시 `ModularWalls`(3변형 합계 328인스턴스), `ModularCorners`(108인스턴스), `ModularTrees`(2변형 합계 `plan.trees.size()` 인스턴스), `ModularEdgeProps`(`plan.edge_props.size()` 인스턴스)가 모두 `OutdoorProps` 하위에 생성되고 `custom_aabb.has_volume()`을 만족함을 검증.
3. **`test_spec22_event_flower_glb_replaces_fallback_and_cleanup`**: `floor_id = 3`의 `(3, 1)` `f1_plaque_01`이 절차적 폴백이 아닌 실제 `event_flower.glb` 씬으로 인스턴스화되고, `floor_id = 3 → 1 → 3` 왕복 전환 시 노드 및 `ObjectDB` 누수가 0임을 검증.

### 7.2 필수 검증 명령 (전부 exit code `0` 필수)
```powershell
& "D:\Blender Foundation\Blender 5.3\blender.exe" -b --factory-startup -P tools/blender/build_forest_modules.py
godot --headless --path . --import
godot --headless --path . --script res://tools/validate_3d_modules.gd
godot --headless --path . --script res://scripts/tests/test_runner.gd
python tools/validate_localization.py
```
(또한 `powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1` 단독 실행 통과 확인)

### 7.3 수동 확인 체크리스트 (에디터 실행 시)
- `(7, 3)` 동쪽: 벽 3변형(`bank_a/b/c`)의 이음새 틈이 없고 텍스처가 자연스럽게 이어지며, 나무 2변형(`tree_a/b`)·하단 소품(`prop_tuft_a`)·습지 바닥(`SwampFloorMesh`)이 조화롭게 표시되는지 확인.
- `(2, 2)` 세 통로: `corner_outer.glb`가 북서·남서 외각 모서리 빈틈을 자연스럽게 메우는지 확인.
- `(3, 1)` 이벤트 앞: `event_flower.glb`가 푸른 발광 꽃봉오리로 입체감 있게 표시되는지 확인.

### 7.4 완료 보고 의무 (Antigravity 필수)
구현 및 위 검증 명령 통과 후, 반드시 아래 두 문서를 갱신한다:
1. `res://docs/SPEC_22_LOG.md` 신규 작성 (Blender 5.3 실행 결과, 8종 모듈별 삼각형·치수·돌출 표, 자동화 검증 결과, 수동 체크리스트 포함)
2. `res://docs/PROJECT_CONTEXT.md` 갱신 (`SPEC-22` 완료 마일스톤, `tools/blender/`·`build_3d_modules.ps1`·8종 모듈 경로, 최신 스위트·검증 수량 반영)
