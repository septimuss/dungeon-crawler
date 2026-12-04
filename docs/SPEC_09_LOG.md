# SPEC-09 구현 로그 (캐릭터 6축 스탯, 성장/BP 배분, 전직 시스템 및 세이브 v2 마이그레이션)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/SPEC_09_Character_Growth_ClassChange.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/character_data.gd` | 수정 | 6축 스탯(`str`, `int`, `pie`, `vit`, `agi`, `luc`), `race_id`/`class_id`/`alignment_id`/`gender_id`/`tags`, `unspent_bp`, `class_change_count`, `LifeState { ALIVE, DEAD }`, 계통별 1~7단계(최대 9회) `spell_slots`(`consume_spell_slot` + `forgets_on_use` + `restore_all_spell_slots`), `equipped_slots`, `is_innocent()`/`set_dead()`/`revive()`/`get_stat_cap()` 및 v1→v2 직렬화·역직렬화 구현 (`age`/`ASH`/`LOST` 완전 배제, 기존 `hp`/`name`/`chp`/`display_name` 호환 유지) |
| `res://scripts/systems/growth_system.gd` | 신규 | `GrowthSystem` (`RefCounted`): `create_character()`(BP 0 + 종족 `base_stats` 시작, `advanced` 요구치 엄격 검증), Lv 1000+ 안전 `get_required_exp_for_level()`, `calc_mhp_gain()`(누적 가산, 재굴림 없음), `process_inn_level_up()`(고정 BP 적립), `allocate_bp()`(종족 상한 검사), `calc_mastery_bonus()`(`sqrt(Lv - unlock_lv) * coeff` + 선택 cap), `apply_level_drain()`(Lv ≥ 1 하한 + EXP/마스터리 재평가) |
| `res://scripts/systems/class_change_system.gd` | 신규 | `ClassChangeSystem` (`RefCounted`): `can_change_class()`(`basic` 무요구 스탯 / `advanced` `req_stats` + 성향·성별·태그 검증 및 사유 반환), `change_class()`(`level=1`, `exp=0`, `mhp` 유지, `stats=종족 base_stats` 복원, `class_change_count += 1`, `unspent_bp` 유지) |
| `res://scripts/save_manager.gd` | 수정 | `SAVE_VERSION = 2` 상향, v1→v2 무손실 하위 호환 마이그레이션(`version` 1..2 허용), `SPEC-10` 전멸 복귀용 필드 진입 스냅샷 훅(`save_field_entry_snapshot`, `has_field_entry_snapshot`, `restore_field_entry_snapshot`, `clear_field_entry_snapshot`) 추가 |
| `res://scripts/party_manager.gd` | 수정 | `try_level_up_all(data_db)`에 `GrowthSystem.process_inn_level_up()` 연동 (미연결 시 레거시 폴백 유지) |
| `res://scripts/town/growth_class_ui.gd` | 신규 | `GrowthClassUI` (`Control`): 코드 기반 1~6인 파티원 선택·6축 BP 배분·전직 패널(`WASD`/방향키, `Enter` 확정, `Space` 뒤로/닫기, `GameState.is_transitioning` 입력 차단, `locale_changed` 실시간 갱신) |
| `res://scripts/town/town_ui.gd` | 수정 | `[성장 / 전직]`(`UI_TOWN_GROWTH_CLASS`) 버튼 및 `GrowthClassUI` 오버레이 연동, 여관 휴식 시 `GrowthSystem` 기반 BP/MHP 레벨업 반영, 던전 출발 시 `save_field_entry_snapshot()` 자동 호출, 파티 카드에 잔여 `BP` 및 `GrowthSystem` 기준 EXP 표시 |
| `res://data/localization/ui_strings.csv` | 수정 | 성장/전직 UI 로컬라이제이션 키 20종(`UI_TOWN_GROWTH_CLASS`, `UI_GROWTH_*`) `ko`/`en` 추가 및 Godot `--import` 반영 |
| `res://scripts/tests/test_runner.gd` | 수정 | 기존 `SPEC-08` 테스트(96개) 유지 + `SPEC-09` 단위·통합 테스트 7개 함수(73개 assertion) 추가 → 총 169개 검증 |

---

## 2. 아키텍처 제약 준수 확인

- **Autoload 억제**: `LocalizationManager` 외 신규 Autoload를 추가하지 않았으며, `GrowthSystem`과 `ClassChangeSystem`은 순수 `RefCounted`로 `DataDB`만 주입받아 헤드리스 독립 실행된다.
- **통합 UI 조작 및 전환 잠금**: `GrowthClassUI`는 `WASD`/방향키 이동, `Enter` 확정, `Space` 뒤로/닫기 규약을 따르며 `GameState.is_transitioning == true` 동안 입력을 차단한다.
- **노화/영구 소실 배제**: `CharacterData`에 `age`, `ASH`, `LOST` 필드를 두지 않고 `ALIVE`/`DEAD` 2단계 무패널티 전환만 유지했다.

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 140 string keys across 6 CSV files, 1 dialog files, and 7 master files.` (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **169 / 169 항목 통과 (0 failed, exit code `0`)**
  - 기존 `SPEC-08` 7개 스위트(96 assertions) 전부 회귀 통과 + 신규 `SPEC-09` 7개 스위트(73 assertions) 전부 통과:
    1. `test_character_creation_no_bp`: BP 0 생성, 6축 `base_stats` 일치, `ALIVE`, `is_innocent()`, 요구 스탯 미달 `advanced` 생성 거부 확인.
    2. `test_inn_level_up_and_bp_allocation`: 여관 다중 레벨업(`1 -> 4`), 고정 BP 적립, 누적 MHP 가산, BP 배분 및 종족 상한(`base + max_increase`) 초과 거부 확인.
    3. `test_high_level_mastery_and_level_drain`: Lv 1000+ EXP 단조 증가(오버플로우 없음), `sqrt(Lv - unlock_lv) * coeff` + cap 계산, `apply_level_drain` Lv ≥ 1 하한·EXP·마스터리 재평가 확인.
    4. `test_class_change_basic_and_advanced`: `advanced` 요구 스탯·성향 검증 → BP 배분 후 전직 성공(`level=1`, `exp=0`, `mhp` 유지, `stats=base_stats` 복원, `class_change_count=1`, `is_innocent=false`) → `basic` 무요구 스탯 전직 확인.
    5. `test_life_state_and_spell_slots`: `ALIVE ↔ DEAD` 무패널티 전환, 계통별 1~7단계(최대 9 클램프) 슬롯 소비/복원 및 `forgets_on_use` 영구 감소 확인.
    6. `test_save_v1_to_v2_migration_and_field_snapshot`: `SAVE_VERSION == 2`, v1→v2 무손실 마이그레이션, v2 JSON 라운드트립(주문 슬롯 정수 티어 포함), 필드 진입 스냅샷 저장→전멸 변조→원복 확인.
    7. `test_growth_class_ui_controls`: `TownUI`에서 `GrowthClassUI` 열기, `is_transitioning` 입력 차단, `Enter` BP 배분, `Space` 뒤로/닫기 동작 확인.
- **SPEC-07.8.1 회귀 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed, exit code `0`)**
