# SPEC-13.1 구현 로그 (`강타` 스킬 삭제, 전투 공격 로그 `HIT` 표기 및 초기 파티 기본 장비 세팅 패치)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/SPEC_13_1_Combat_Log_And_Starter_Gear.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 기준)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://data/master/skills.json` | 수정 | 불필요한 테스트 스킬 `skill_basic_strike` (`uses_per_battle: 3`) 완전 삭제 |
| `res://data/master/classes.json` | 수정 | `class_01`, `class_02`, `class_03`의 `base_skill_ids`에서 `"skill_basic_strike"` 제거 (`[]`) |
| `res://data/localization/skill_strings.csv` | 수정 | `SKILL_BASIC_STRIKE_NAME`, `SKILL_BASIC_STRIKE_DESC` 삭제 |
| `res://data/localization/ui_strings.csv` | 수정 | 공격 로그 통일 포맷 키 `COMBAT_LOG_ATTACK_HIT` (`{actor} / {action} / {hits} HIT / {damage}`), `COMBAT_LOG_ATTACK_MISS` (`{actor} / {action} / 0 HIT / MISS`) `ko`/`en` 추가 |
| `res://scripts/combat/combat_engine.gd` | 수정 | `CombatEngine.format_attack_log()` 정적 포맷터 추가, `_exec_physical_attack()` 및 물리 액티브 `_exec_data_skill()` 결과 딕셔너리에 통일 포맷 `log_text`와 합산 `hits_landed` 포함 |
| `res://scripts/combat/combat_manager.gd` | 수정 | `ActionType.ATTACK`·`ActionType.AMBUSH`·물리 `ActionType.SKILL`·`_execute_enemy_turn()` 전 경로를 `DamageCalculator.resolve_physical_hits()` 기반으로 통일하고 `format_attack_log()` 포맷(`{actor} / {action} / {hits} HIT / {damage}` 및 `0 HIT / MISS`)을 `battle_log_line` 및 상세 로그에 출력 |
| `res://scripts/combat/combat_ui.gd` | 수정 | 좌상단 간략 배틀 로그창(`_battle_log_panel`) 폭 확장(`392 → 460`, 최소 폭 `440`)으로 한 줄 `HIT` 로그 가독성 개선 |
| `res://data/master/items.json` | 수정 | 초기 파티 기본 장비 6종 추가 — 무기 4종(`eq_wpn_001` 롱소드, `eq_wpn_033` 대거 `sub_weapon` 태그 포함, `eq_wpn_081` 메이스 `M`, `eq_wpn_116` 지팡이 양손 `M`), 갑옷 2종(`eq_arm_250` 가죽갑옷 `AC -2`, `eq_arm_233` 로브 `AC -1`), 기본 타수 `1` 기준 `hits_add: 0` 준수 |
| `res://data/localization/item_strings.csv` | 수정 | 기본 장비 6종의 `name_key`/`desc_key` 및 `ITEM_UNID_MACE_NAME`, `ITEM_UNID_ROBE_NAME` 총 14건(`ko`/`en`) 추가 |
| `res://scripts/party_manager.gd` | 수정 | `init_default_party()`에 `_equip_starter_gear()` 추가 — 전사1/전사2/성기사(`eq_wpn_001`+`eq_arm_250`), 도적(`eq_wpn_033`+`eq_arm_250`), 마법사(`eq_wpn_116` 양손 점유+`eq_arm_233`), 승려(`eq_wpn_081`+`eq_arm_233`)를 감정 완료(`is_identified=true`) 상태로 자동 장착하고 인벤토리는 깨끗하게 유지 |
| `res://scripts/tests/test_runner.gd` | 수정 | 기존 `skill_basic_strike` 검증 대상을 `skill_blood_slash`/`skill_aegis_ward`로 대체하고 주점 `[장비]` 테스트에 초기 롱소드 장착 상태 반영 + `SPEC-13.1` 신규 3개 스위트(`test_basic_strike_removed`, `test_combat_attack_log_hit_format`, `test_starter_party_equipment_loaded`) 추가 → 총 54개 스위트, **682개 자동 검증 통과** |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | 전투 배틀 로그 `HIT` 포맷, 초기 파티 기본 장비 장착, `test_runner.gd` 682 assertions 및 `SPEC-13.1` 완료 마일스톤 최신화 |

---

## 2. 아키텍처 준수 확인

- **`skill_basic_strike` 참조 0건**: 마스터 JSON, 로컬라이제이션 CSV, 프로덕션 GDScript 전체 검색 결과 참조 **0건** 확인 (`test_basic_strike_removed()` 부정 검증만 유지).
- **전투 로그 통일 및 `DamageCalculator` 연동**: 아군 일반 공격·기습·물리 스킬 및 적 일반 공격 모두 `DamageCalculator.resolve_physical_hits()`의 실제 명중 타수(`hits_landed`)를 사용해 `"{actor} / {action} / {hits} HIT / {damage}"` 및 `"{actor} / {action} / 0 HIT / MISS"` 형식으로 출력.
- **신규 Autoload 없음 & UI 통일 규격 유지**: `LocalizationManager` 단일 Autoload, `1280 × 720` 고정 UI 및 공용 컴포넌트 구조 유지.

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 474 string keys across 7 CSV files, 1 dialog files, and 10 master files.` (exit code `0`)
- **헤드리스 리소스 임포트 (`godot --headless --path . --import`)**:
  - `item_strings.csv`, `skill_strings.csv`, `ui_strings.csv` 재임포트 완료, 오류 0건 (exit code `0`)
- **메인 씬 헤드리스 부팅 점검 (`godot --headless --path . --quit-after 5`)**:
  - 스크립트 오류·경고 0건, 정상 종료 (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **682 / 682 항목 통과 (0 failed, 0 script errors, exit code `0`)**
  - 기존 51개 스위트 전량 회귀 통과 + 신규 `SPEC-13.1` 3개 스위트 통과:
    1. `test_basic_strike_removed`: `DataDB.validate_all()` 0 에러, `DataDB.get_skill("skill_basic_strike")` 빈 딕셔너리, `classes.json` 및 초기 파티원 6명 전원 `skill_basic_strike` 미보유 검증.
    2. `test_combat_attack_log_hit_format`: `ko`/`en` 명중·빗나감 포맷 검증, `CombatEngine` 다단 3 HIT 명중(`로그전사 / 공격 / 3 HIT / 9`) 및 0 HIT 빗나감(`로그전사 / 공격 / 0 HIT / MISS`) 검증, `CombatManager` 실전 라운드 `battle_log_line` 출력(`도적 / 공격 / 1 HIT / 12` 등) 검증.
    3. `test_starter_party_equipment_loaded`: 기본 장비 6종 `DataDB` 등록, `init_default_party()` 직후 6인 전원 `main_hand`/`body` 감정 완료 장착(마법사 `sub_hand == __OCCUPIED_BY_MAIN__` 양손 점유 포함), `CombatUnit` 합산 스탯(`S`/`M` 사거리·명중·`hits=1`·역방향 AC·피해) 및 도적 대거 `dagger`/`sub_weapon` 태그 검증.
- **SPEC-07.8.1 회귀 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed, exit code `0`)**
