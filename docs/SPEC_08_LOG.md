# SPEC-08 구현 로그 (추상 마스터 데이터 DB, 폴백 에셋 로더, 파티 공유 인벤토리 및 1~6인 가변 파티)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/spec_08_datadb_assetregistry_partyinventory.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://data/master/alignments.json` | 신규 | 성향 마스터 샘플 3종 (`lawful`, `neutral`, `evil`) |
| `res://data/master/genders.json` | 신규 | 성별 마스터 샘플 3종 (`male`, `female`, `neutral`) |
| `res://data/master/skills.json` | 신규 | 추상 스킬 마스터 샘플 2종 (`skill_phys_mastery`, `skill_basic_strike`) |
| `res://data/master/races.json` | 신규 | 종족 마스터 샘플 2종 (`origin_01`, `origin_02` — 6축 스탯/상한, 태그, 패시브 스킬 참조) |
| `res://data/master/classes.json` | 신규 | 직업 마스터 샘플 2종 (`class_01` basic / `class_02` advanced) |
| `res://data/master/growth_weights.json` | 신규 | 종족×직업 MHP 가중치 보정 및 EXP 테이블 메타(`table_a`, `class_fighter`, `class_vanguard`) |
| `res://data/master/monsters_combat.json` | 신규 | 기존 몬스터 ID(`slime`, `goblin`)와 매핑되는 전투용 추상 스탯 2종 |
| `res://scripts/core/data_db.gd` | 신규 | `DataDB` (`RefCounted`): 7개 마스터 JSON 로드, `O(1)` ID 조회, `get_all_*()`, 인메모리 주입(`load_from_dicts`), 스키마·참조 무결성 검사(`validate_all()`) |
| `res://scripts/core/asset_registry.gd` | 신규 | `AssetRegistry` (`RefCounted`): 논리 ID 기반 텍스처/오디오 조회 및 캐싱, 누락 시 플레이스홀더 `ImageTexture` 또는 `null` 폴백(최초 1회 경고), `use_pixel_filter = false` (`LINEAR_WITH_MIPMAPS`) 유지 |
| `res://scripts/data/party_inventory.gd` | 신규 | `PartyInventory` (`RefCounted`): 파티 전체 공유 단일 인벤토리(`max_capacity = 100`), `add_item`/`remove_item`/`get_item`/`find_items_by_id`/`has_space`/`clear`, `inventory_changed` 시그널, `to_dict()`/`from_dict()` 직렬화 |
| `res://scripts/party_manager.gd` | 수정 | 1~6인 가변 파티 일반화(`MIN_PARTY_SIZE = 1`, `MAX_PARTY_SIZE = 6`, `party_members` + `members` 하위 호환 별칭), `add_member`/`remove_member`/`swap_members`/`is_front_row`/`is_back_row`/`is_party_wiped`, `party_inventory` 소유 및 구버전 세이브 하위 호환 복원 |
| `res://scripts/save_manager.gd` | 수정 | `to_dict()`/`from_dict()` 메서드 분리 및 `party_inventory` 직렬화 통합, `party_inventory` 누락 구버전 세이브 무중단 빈 인벤토리 마이그레이션 |
| `res://scripts/game_state.gd` | 수정 | 신규 Autoload 없이 런타임 `data_db: DataDB` 및 `asset_registry: AssetRegistry` 소유·초기화 |
| `res://scripts/town/town_ui.gd` | 수정 | 1~6인 가변 파티 카드 표시(미사용 슬롯 숨김 및 그리드 열 수 `1..3` 동적 보정) |
| `res://scripts/combat/combat_ui.gd` | 수정 | 1~6인 가변 파티 바 표시(미사용 슬롯 숨김 및 `MOUSE_FILTER_IGNORE`, 피해/회복/VFX 인덱스 방어) |
| `res://scripts/tests/test_runner.gd` | 신규 | `SceneTree` 상속 헤드리스 단위·통합 테스트 러너 (`godot --headless --script res://scripts/tests/test_runner.gd`) |
| `res://data/localization/character_strings.csv`, `skill_strings.csv` | 수정 | 신규 마스터 데이터 키 17종 등록 (`ALIGNMENT_*`, `GENDER_*`, `RACE_*`, `CLASS_*`, `SKILL_*`, `ko`/`en`) |
| `res://tools/validate_localization.py` | 수정 | `character_strings.csv`에 `RACE_`, `ALIGNMENT_`, `GENDER_` 접두사 허용 및 `res://data/master/*.json`의 `name_key`/`desc_key`/`short_key` 참조 무결성 검사 추가 |

---

## 2. 아키텍처 제약 준수 확인

- **Autoload 억제**: `LocalizationManager` 외 신규 Autoload를 추가하지 않았으며, `DataDB`, `AssetRegistry`, `PartyInventory` 모두 `RefCounted` 기반으로 작성해 씬 트리 없이 헤드리스 독립 실행이 가능하다.
- **렌더링 규칙**: `AssetRegistry.use_pixel_filter = false`, `LINEAR_WITH_MIPMAPS` 및 mipmap 생성을 준수하며 픽셀 아트 필터를 재도입하지 않았다.
- **세이브 하위 호환성**: `party_inventory` 필드가 없는 기존 `version = 1` `user://save.json` 로드 시 `PartyInventory`를 크래시 없이 빈 상태로 초기화하며, 저장 시에는 `party_inventory`를 포함해 왕복 복원한다.

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 120 string keys across 6 CSV files, 1 dialog files, and 7 master files.` (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **96 / 96 항목 통과 (0 failed, exit code `0`)**
  1. `test_data_db_load_and_validate`: 7개 JSON 로드, `validate_all()` 0 에러, `O(1)` 조회 및 미존재 ID 안전 반환 확인.
  2. `test_data_db_integrity_error_detection`: 존재하지 않는 `skill_id`/`alignment`/`gender`/`exp_table`, 6축 스탯 누락(`luc`), `basic` 직업 비어있지 않은 `req_stats` 8건 오류 탐지 확인.
  3. `test_asset_registry_fallback`: 실존 텍스처(`monsters/slime`) 로드, 누락 텍스처 플레이스홀더/`null` 폴백, 최초 1회 경고 캐시, 누락 오디오 `null` 폴백, `use_pixel_filter == false` 확인.
  4. `test_party_inventory_crud_and_serialization`: 아이템 추가·고유 `instance_id`·용량 초과 거부·수량 차감/삭제·`to_dict()`↔`from_dict()` 라운드트립 및 `inventory_changed` 시그널 확인.
  5. `test_variable_party_size_1_to_6`: 1인·3인·6인 파티 전열/후열 판정, `MIN_PARTY_SIZE=1` / `MAX_PARTY_SIZE=6`(7인 거부), `swap_members`, `remove_member`, 전멸 판정 확인.
  6. `test_save_backward_compatibility`: `party_inventory` 누락 구버전 세이브 안전 복원 및 신규 포맷 라운드트립 확인.
  7. `test_variable_party_ui_rendering`: `main.tscn` 실인스턴스에서 6인→3인→1인 `TownUI`·`CombatUI` 카드 표시 수 일치 및 1인 파티 전투 진입/도주 무오류 확인.
- **SPEC-07.8.1 회귀 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed, exit code `0`)**
