# SPEC-22 구현 로그 (숲 바이옴 Floor 3 Blender 5.3 CLI 모듈 제작·정규화 파이프라인 Phase 3)

- **작성일**: 2026-12-12
- **기준 스펙**: `docs/SPEC_22_Forest_Blender_Asset_Pipeline.md`
- **엔진 / 툴 환경**: Godot 4.7.2 (Forward+ D3D12, `use_pixel_filter = false`, 단일 Autoload `LocalizationManager`) · Blender 5.3.1 (`D:\Blender Foundation\Blender 5.3\blender.exe`)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://tools/blender/common_rules.py` | 신규 | Blender 5.3 CLI 공용 규칙 라이브러리: 백그라운드 모드 강제(`ensure_background_mode`), 씬 초기화(`reset_scene`), Godot Y-up(`-Z` 정면)↔Blender Z-up 좌표 변환, `assets/textures/forest/*.png` 고해상도 텍스처 임베드(원본 PNG 무변경·인메모리 1024px 스케일) 및 폴백 `Principled BSDF` 머티리얼 생성, 노멀 재계산·삼각화·결정론적 박스/원통 UV 투영, `Y < 2.10m` 절단면 사전 점검 및 Blender 5.3 `export_scene.gltf` 지원 속성 안전 필터 익스포트 |
| `res://tools/blender/build_forest_modules.py` | 신규 | 숲 바이옴 8종 3D 모듈(`bank_a/b/c`, `corner_outer`, `tree_a/b`, `prop_tuft_a`, `event_flower`) 자동 생성 스크립트 (양 끝 단면 100% 일치 벽 3변형, 외각 모서리 이끼 필러, `Y > 2.35m` 상단 아치 가지 고목 2변형, 이끼 바위+풀잎 소품, 발광 푸른 종꽃 3송이 랜드마크) |
| `res://tools/blender/normalize_raw_glb.py` | 신규 | `tools/blender/raw/*.glb` 외부/AI 3D 원재료 자동 정규화 CLI 스크립트 (빈 폴더 시 `SKIP` exit `0`, 접두사별 목표 치수·바닥 중앙 피벗·폴리곤 예산 `DECIMATE`·누락 UV 자동 복구·`Y < 2.10m` 돌출 리포트 후 익스포트) |
| `res://tools/blender/raw/.gitkeep` | 신규 | 외부/AI 3D 원재료 투입 디렉터리 유지 및 안내 주석 |
| `res://tools/build_3d_modules.ps1` | 신규 | Blender 5.3 생성(`-BlenderExe` → `$env:BLENDER_EXE` → 기본 경로 → `PATH` 순 해석) → Godot `--import` → `validate_3d_modules.gd` → `test_runner.gd` → `validate_localization.py` 원클릭 빌드·검증 스크립트 |
| `res://assets/models/forest/*.glb` | 신규/교체 | 구형 무텍스처 `bank.glb`/`tree.glb` 제거 후 8종 신규 GLB 생성 (`bank_a.glb`, `bank_b.glb`, `bank_c.glb`, `corner_outer.glb`, `tree_a.glb`, `tree_b.glb`, `prop_tuft_a.glb`, `event_flower.glb`) |
| `res://scripts/data/biome_config.gd` | 수정 | `forest` 바이옴 기본 모듈 경로를 8종 신규 모듈(`bank_a/b/c`, `corner_outer`, `tree_a/b`, `prop_tuft_a`)로 연결 (`dungeon`은 `use_modular_edges = false` 유지) |
| `res://scripts/dungeon_builder.gd` | 수정 | `event_flower.glb` 등 외부 이벤트 씬 인스턴스화 시 `prop_light_energy > 0`이면 보조 `OmniLight3D`(`EventPropLight`)를 자동 부착하도록 보강 |
| `res://tools/validate_3d_modules.gd` | 수정 | 모든 서페이스에 `ARRAY_TEX_UV`(정점 수 일치) 및 재질 슬롯(`surface_get_material != null`) 존재 여부를 강제 검수(`event*.glb` 하위 모든 `MeshInstance3D` 포함) |
| `res://scripts/tests/test_runner.gd` | 수정 | 기존 SPEC-20/21 테스트(Suites 82, 85, 87)의 8종 모듈 정합성 갱신 + 신규 SPEC-22 헤드리스 테스트 스위트 3종(Suites 88~90: `test_spec22_forest_8_modules_load_uv_and_materials`, `test_spec22_forest_floor3_multi_variant_batches`, `test_spec22_event_flower_glb_replaces_fallback_and_cleanup`, 신규 9개 검증) 추가 → 총 **90개 스위트, 1120개 자동 검증 통과** |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `SPEC-22` 완료 마일스톤, `tools/blender/`·`build_3d_modules.ps1`·8종 GLB 모듈 경로 및 최신 테스트 기준선(`90 suites / 1120 assertions`) 반영 |

---

## 2. Blender 5.3 생성 8종 모듈 검수 명세표

`tools/blender/build_forest_modules.py`로 생성하고 `tools/validate_3d_modules.gd`로 Godot 임포트 후 실측 검증한 8종 모듈 수치:

| 파일명 | 분류 / Floor 3 배치 | 삼각형 / 서페이스 | Godot AABB 크기 `(X, Y, Z)` | 바닥 묻힘 (`min_y`) | `Y < 2.10m` 돌출 (`max_d` / `max_x`) | UV · 재질 |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: |
| `bank_a.glb` | 노출 벽면 (`V0`, 합계 328) | 360 / 1 | `2.0000 × 1.8300 × 0.4643m` | `-0.0600m` | `0.2643m` / `1.0000m` | OK (`wall.png`) |
| `bank_b.glb` | 노출 벽면 (`V1`, 합계 328) | 360 / 1 | `2.0000 × 1.8004 × 0.4682m` | `-0.0600m` | `0.2682m` / `1.0000m` | OK (`wall.png`+틴트) |
| `bank_c.glb` | 노출 벽면 (`V2`, 합계 328) | 360 / 1 | `2.0000 × 1.7758 × 0.4216m` | `-0.0600m` | `0.2216m` / `1.0000m` | OK (`wall.png`+틴트) |
| `corner_outer.glb` | 외각 모서리 (108곳) | 140 / 1 | `0.7000 × 1.7600 × 0.7142m` | `-0.0600m` | `0.3171m` / `0.3815m` | OK (`wall.png`+틴트) |
| `tree_a.glb` | 나무+뿌리 (`V0`, 합계 88) | 332 / 1 | `1.6540 × 4.4590 × 1.4750m` | `-0.1024m` | `0.3499m` / `0.8026m` | OK (`trunk.png`, 가지 `Y>2.35m`) |
| `tree_b.glb` | 나무+뿌리 (`V1`, 합계 88) | 364 / 1 | `1.6327 × 4.6662 × 1.4604m` | `-0.1103m` | `0.3400m` / `0.8442m` | OK (`trunk.png`+틴트, 가지 `Y>2.35m`) |
| `prop_tuft_a.glb` | 벽 하단 소품 (132곳) | 304 / 2 | `0.6400 × 0.4792 × 0.3253m` | `-0.0400m` | `0.1600m` / `0.3200m` | OK (`wall.png` + `floor.png`) |
| `event_flower.glb` | `(3, 1)` 이벤트 랜드마크 | 758 / 3 | `0.7636 × 1.2094 × 0.7233m` | `-0.0400m` | 이벤트 씬 규격 통과 | OK (기저+줄기+발광 `#5ce1e6` 종꽃) |

- **이음새 0 보장**: `bank_a`, `bank_b`, `bank_c` 모두 `u = 0` (`x = -1.0m`) 및 `u = 1` (`x = +1.0m`)에서 `env(u) = sin(pi * u)^1.45 == 0`을 강제해 3개 변형이 어떤 순서로 인접해도 단면 좌표가 100% 일치한다.
- **비목표 준수**: Phase 4 GPU 프로파일링/`EnvironmentController` 조명 튜닝, `dungeon` 석조 바이옴 모듈화, UI/로컬라이제이션/Autoload 변경은 수행하지 않았다. `tools/blender/*`는 `export_presets.cfg`의 `tools/*` 제외 규칙으로 릴리즈 빌드에서 자동 배제된다.

---

## 3. 자동화 검증 결과 (`Blender 5.3.1` · `Godot v4.7.2-stable` · `Python 3.13.7`)

- **원클릭 파이프라인 (`powershell -ExecutionPolicy Bypass -File tools/build_3d_modules.ps1`)**: 전체 5단계 연속 실행 통과 (exit code `0`)
  1. **Blender 5.3 생성 (`build_forest_modules.py`)**: 8종 GLB 생성, 전 항목 UV·재질·치수·상단 가지 통과 (exit code `0`)
  2. **Godot 헤드리스 임포트 (`--import`)**: 8종 GLB 임포트 및 전역 클래스 등록 오류 0건 (exit code `0`)
  3. **3D 규격 검수 (`validate_3d_modules.gd`)**: `OK: Validated 8 3D module(s) under res://assets/models/forest (0 violations).` (exit code `0`)
  4. **헤드리스 테스트 러너 (`test_runner.gd`)**: **1120 / 1120 항목 통과 (90개 스위트, 0 failed, 0 script errors, 0 ObjectDB leaks, exit code `0`)**
  5. **로컬라이제이션 검증 (`validate_localization.py`)**: `OK: Checked 660 string keys across 7 CSV files, 1 dialog files, and 12 master files.` (exit code `0`)
- **외부 원재료 정규화기 점검 (`normalize_raw_glb.py`)**:
  - 빈 `tools/blender/raw` 입력 시 `SKIP: No raw GLB files found.` 출력 및 exit code `0` 확인.
  - 임시 복사본(`bank_raw_test.glb`, `event_raw_test.glb`) 대상 정규화 스모크 테스트(피벗 정렬·치수 정규화·다중 재질 보존·익스포트) exit code `0` 통과.

---

## 4. 수동 확인 체크리스트 (에디터 / 런타임 실행용)

- [ ] `(7, 3)` 동쪽: 벽 3변형(`bank_a/b/c`)의 이음새 틈 없이 텍스처가 자연스럽게 이어지고, 나무 2변형(`tree_a/b`)·하단 소품(`prop_tuft_a`)·습지 바닥(`SwampFloorMesh`)이 조화롭게 표시되는지 확인.
- [ ] `(2, 2)` 세 통로: `corner_outer.glb`가 북서·남서 외각 모서리 직각 빈틈을 자연스럽게 메우는지 확인.
- [ ] `(3, 1)` 이벤트 앞: `event_flower.glb`가 푸른 발광 종꽃 3송이(HDR Glow + `EventPropLight`)로 입체감 있게 표시되고 카메라 클리핑이 없는지 확인.
