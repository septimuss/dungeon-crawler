# SPEC-14 구현 로그 (오디오 BGM·SFX·볼륨 설정 시스템 — 검정 배경 투명화 롤백 반영)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/spec_14_audio_sprite_alpha.md` (※ 캐릭터/몬스터 검정 배경 투명화 셰이더는 사용자 요청으로 롤백)
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 기준)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://data/master/audio.json` | 신규 | BGM/SFX ID-리소스 경로 매핑 및 전역 기본값(`town_bgm_id`, `battle_bgm_id`, `attack_vfx_id`, `attack_cast_sfx_id`, `attack_hit_sfx_id`) 정의 |
| `res://default_bus_layout.tres` | 신규 | `Master`, `BGM` → `Master`, `SFX` → `Master` 오디오 버스 레이아웃 정의 |
| `res://scripts/systems/audio_config.gd` | 신규 | 순수 `RefCounted` — 볼륨 10단계(`0..10`)↔dB 변환(`step_to_db`, `0` 음소거 `-80.0dB`), BGM ID 해석, 스킬·스펠·무기·몬스터 SFX/VFX 해석 및 `defaults` 폴백, 단일/다중 대상 `MISS`/회피 피격 SFX 억제 판정(`should_play_hit_sfx`, `should_play_multi_target_hit_sfx`) |
| `res://scripts/audio_manager.gd` | 신규 | `main.tscn` 직속 노드 (Autoload 금지) — 런타임 `BGM`/`SFX` 버스 안전 초기화, BGM 자동 리피트(Ogg/MP3 `loop=true` + `finished` 시그널 폴백)·동일 트랙 유지·짧은 크로스페이드(0.30초), 8슬롯 SFX 동시 재생 풀, 10단계 볼륨/음소거 제어, `GameState.mode_changed`/`floor_changed` 자동 동기화 |
| `res://scenes/main.tscn` | 수정 | `Main` 직속 `AudioManager` 노드 배치 및 `SaveManager`·`CombatManager`·`TownUI` 연결 |
| `res://scripts/core/data_db.gd` | 수정 | `audio.json` 로드, O(1) 조회(`get_audio_config`/`get_audio_default`/`get_bgm_path`/`get_sfx_path`/`has_bgm`/`has_sfx`), `validate_all()`에 `_validate_audio()` 및 `skills`/`spells`/`items`/`monsters_combat` 선택 SFX ID 참조 무결성 검증 추가 |
| `res://scripts/core/asset_registry.gd` | 수정 | 명시적 경로 기반 안전 폴백 오디오 로더 `load_audio_stream(path)` 추가 (부재 시 최초 1회 경고 후 `null` 무음 반환) |
| `res://scripts/map_data.gd` | 수정 | 층별 `bgm_id` 필드(`bgm_dungeon_crypt_f1`, `bgm_dungeon_crypt_f2`, `bgm_dungeon_forest_f3`) 및 `get_floor_bgm_id()` 추가 |
| `res://data/master/skills.json` | 수정 | 선택 필드 `cast_sfx_id`, `hit_sfx_id` 지원 및 대표 스킬(`skill_blood_slash`, `skill_aegis_ward`) 매핑 |
| `res://data/master/spells.json` | 수정 | 선택 필드 `cast_sfx_id`, `hit_sfx_id` 지원 및 대표 주문(`spell_fire_bolt`, `spell_cataclysm_wish`, `spell_minor_heal`, `spell_major_heal`, `spell_miracle_heal`) 매핑 |
| `res://data/master/items.json` | 수정 | 무기 선택 필드 `attack_vfx_id`, `attack_cast_sfx_id`, `attack_hit_sfx_id` 지원 및 대표 무기(`eq_wpn_001`, `item_flame_staff`) 매핑 |
| `res://data/master/monsters_combat.json` | 수정 | 몬스터 선택 필드 `attack_vfx_id`, `attack_cast_sfx_id`, `attack_hit_sfx_id` 지원 및 `goblin` 매핑 (`slime`은 `defaults` 폴백 검증용 미지정) |
| `res://scripts/combat/combat_manager.gd` | 수정 | 아군 일반 공격·기습·스킬·주문·아이템 및 적 공격 전 경로에 발동 SFX(무조건 1회) 및 피격 SFX(명중/효과 적용 시 1회, `0 HIT / MISS`·회피·전원 미명중 시 절대 미재생) 연동 |
| `res://scripts/town/town_ui.gd` | 수정 | `마을 > 설정`(`TOWN_CONFIG`) 고정 패널(`560 × 380`, `MenuStyleHelper` `▶` 포커스, `clip_text` + `OVERRUN_TRIM_ELLIPSIS`)에 **BGM 볼륨**·**SFX 볼륨(0~10, 10단계)** 항목 추가(`A/D` 증감 즉시 반영 + SFX 조절 시 프리뷰 테스트 SFX 재생 + `is_transitioning` 입력 차단) 및 마을 진입/귀환 시 BGM 재생 |
| `res://scripts/save_manager.gd` | 수정 | `user://save.json` v2에 `audio_settings` (`bgm_volume`, `sfx_volume`) 직렬화·복원 및 로드 즉시 `AudioManager.apply_volumes()` 호출, 누락된 구버전 세이브 기본값(`8, 8`) 하위 호환 보장 |
| `res://data/localization/ui_strings.csv` | 수정 | `UI_SETTINGS_BGM_VOLUME`, `UI_SETTINGS_SFX_VOLUME`, `UI_SETTINGS_VOLUME_MUTE` (`ko`/`en`) 3키 추가 |
| `res://scripts/tests/test_runner.gd` | 수정 | `TOWN_CONFIG` 6행 기댓값 반영 및 `SPEC-14` 신규 4개 스위트(#55~#58) 추가 → 총 58개 스위트, **725개 자동 검증 통과** |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `audio.json`, `default_bus_layout.tres`, `AudioConfig`, `AudioManager`, `SaveManager` `audio_settings`, `test_runner.gd` 725 assertions 및 `SPEC-14` 완료 마일스톤 최신화 |

---

## 2. 아키텍처 준수 확인

- **Autoload 정책 엄수**: `LocalizationManager` 단일 Autoload 유지. `AudioManager`는 `scenes/main.tscn`의 `Main` 직속 노드로 배치하고, 순수 계산·정책 로직은 `AudioConfig` (`RefCounted`)로 분리.
- **데이터 주도 & 무음 안전 폴백**: 모든 BGM/SFX 매핑을 `res://data/master/audio.json`에서 관리하고 `AssetRegistry.load_audio_stream()`을 통해 실제 음원 파일이 없더라도 경로당 최초 1회 경고 후 크래시 없이 무음 처리.
- **전역 UI 통일 규격 유지 (`SPEC-09.6.1`)**: `TownUI` 설정 패널은 고정 `560 × 380` 프레임, `MenuStyleHelper` `▶` 포커스, `clip_text = true` + `TextServer.OVERRUN_TRIM_ELLIPSIS`, `W/S` 이동·`A/D` 증감·`Enter` 확인·`Space` 닫기, `GameState.is_transitioning` 입력 차단을 준수.
- **렌더링 기조 보존**: `use_pixel_filter = false` (`LINEAR_WITH_MIPMAPS`), 단일 `WorldEnvironment`, 레이어 계층(`VfxCanvasLayer=2`, `CombatHudLayer=10`, `DialogUI=50`, `ScreenTransition=120`) 유지.

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 477 string keys across 7 CSV files, 1 dialog files, and 11 master files.` (exit code `0`)
- **헤드리스 리소스 임포트 (`godot --headless --path . --import`)**:
  - `AudioConfig`, `AudioManager`, `default_bus_layout.tres`, `ui_strings.csv` 임포트 완료, 오류 0건 (exit code `0`)
- **메인 씬 헤드리스 부팅 점검 (`godot --headless --path . --quit-after 5`)**:
  - 스크립트 오류 0건, 음원 미배치 상태의 1회 경고 무음 폴백 정상 동작 및 정상 종료 (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **725 / 725 항목 통과 (0 failed, 0 script errors, exit code `0`)**
  - 기존 54개 스위트 전량 회귀 통과 + 신규 `SPEC-14` 4개 스위트 통과:
    1. `test_audio_config_volume_and_sfx_resolution`: `step_to_db(0/5/10)` 및 범위 외 클램프(`-4 → 0`, `99 → 10`), 스킬·스펠·무기·몬스터 지정 SFX 및 `audio.json` `defaults` 폴백 검증.
    2. `test_audio_miss_suppression_and_db_validation`: 단일 대상 `hits==0`/`evaded==true` 피격 SFX 차단, 다단 히트·효과 적용 시 허용, 다중 대상 일부 명중 허용 / 전원 MISS·회피 차단, `DataDB.validate_all()` 0 에러 및 미등록 BGM/SFX ID 오류 탐지, `AssetRegistry.load_audio_stream()` 무음 안전 폴백, `MapData` 층별 BGM ID 검증.
    3. `test_audio_save_manager_and_legacy_compat`: `SaveManager` `audio_settings` (`3, 9`) 저장·복원 및 `AudioManager`/`AudioServer` 버스 볼륨·음소거 즉시 반영, `audio_settings` 누락 구버전 세이브 로드 시 기본값(`8, 8`) 복원 검증.
    4. `test_town_combat_audio_ui_integration`: `AudioManager` `Main` 직속 노드 및 8슬롯 풀 확인, `TownUI` `TOWN_CONFIG`(`560 × 380`, 6행) `A/D` 볼륨 조절·`0` 음소거 표기·SFX 프리뷰 재생·`is_transitioning` 입력 차단·`Space` 닫기 보존, 마을→B1F→F1→전투→전투 종료 층 BGM 복원 및 물리 공격 발동·피격 SFX 트리거 검증.
- **SPEC-07.8.1 회귀 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed, exit code `0`)**
