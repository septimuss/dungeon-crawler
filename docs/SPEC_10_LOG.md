# SPEC-10 구현 로그 (추상 전투 코어 엔진 `CombatEngine` 및 4단계 전투 UI 어댑터 연결)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/SPEC_10_Combat_Core_Engine.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 기준)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/combat/combat_unit.gd` | 신규 | `CombatUnit` (`RefCounted`): 고정 6슬롯 파티원(`PARTY_MEMBER`), 전투 한정 `+1` 소환수(`SUMMON`), 적 몬스터(`ENEMY_MONSTER`, 최대 4그룹)를 단일 인터페이스로 래핑. 역방향 AC(음수 허용), 사거리 `S/M/L`, 숨기(`is_hidden`)·방어(`is_guarding`), 상태이상/버프/방어 장벽(`drain`, `breath`), 2단계 훔치기 상태(`stealable_items`, `equipment_unlocked`), 소환수 규칙(`item`/`flee` 제외, HP 0 시 `DEAD` 없이 즉시 `is_unsummoned = true`) 구현 (`C01`, `C09`) |
| `res://scripts/combat/damage_calculator.gd` | 신규 | `DamageCalculator` (`RefCounted`): 사거리 `S/M/L` 전·후열 도달 필터(`can_reach_target`, `C01`), 역방향 AC(음수 허용) 기반 다단 타수(`base_hits`) 개별 명중 판정(`resolve_physical_hits`, 치명타 배율 없음, `C03`), 속성 공·방%(100% 무효 / 100% 초과 흡수) 및 종족 배가 배율표(`×:0.5`, `△:0.75`, `-:1.0`, `○:1.5`, `☆:2.0`, `S:2.5`, `!:3.0`) 파이프라인(`apply_element_and_race_multipliers`, `C04`) 구현 |
| `res://scripts/combat/status_system.gd` | 신규 | `StatusSystem` (`RefCounted`): 상태이상 8종(`SLEEP`, `POISON`, `PARALYZE`, `SILENCE`, `CONFUSE`, `CHARM`, `PETRIFY`, `FEAR`) + `DEAD` 적용 및 턴 종료 시 종족 `status_recovery_pct`·스탯 기반 자연 회복(`C05`), 전투 종료까지 지속되는 버프/디버프 중첩·상한 클램프·일괄 초기화(`C06`), 특수공격(`instant_death`, `behead`, `level_drain` → `GrowthSystem.apply_level_drain()` 연동) 내성 및 드레인/브레스 방어 장벽 스택 소모 무효화(`C07`) 구현 |
| `res://scripts/combat/steal_system.gd` | 신규 | `StealSystem` (`RefCounted`): 1단계 `attempt_disarm()`(`equipment_unlocked = true`) → 2단계 `attempt_steal()`(`PartyInventory.add_item()` 직행) 2단계 훔치기 프로세스 및 행동 불가 상태이상 대상 저항 무시(확정 성공) 구현 (`C10`) |
| `res://scripts/combat/combat_engine.gd` | 신규 | `CombatEngine` (`RefCounted`): 시그널(`combat_log_emitted`, `round_started`, `unit_acted`, `combat_ended`), `PriorityTier`(`QUICK`/`BARRIER`/`NORMAL`/`SLOW`) → `AGI`(+편차) 턴 정렬(`C02`), 전투 개시 선제/기습(경계 `party_alert_active` 시 적 기습 원천 차단) 및 전투 중 `숨기(Hide)` → `기습(Ambush)` 루프(`C08`), 전투 한정 `+1` 소환수 `summon_ally()` 및 전투 종료 자동 해제(`C09`), 일반/확정 도주(`attempt_flee`) 및 소환수 제외 파티 전멸 `"wiped"` 판정(`C11`), 적 기습·행동불가 턴 경과 후에도 `_last_player_commands` 보존하는 `apply_repeat_commands()` 및 `apply_auto_attack_commands()` 구현 (`C12`) |
| `res://scripts/combat/combat_manager.gd` | 수정 | `CombatEngine` 인스턴스 연결 및 기존 4단계 전투 흐름 어댑터 통합. `ActionType`에 `HIDE`/`AMBUSH`/`DISARM`/`STEAL` 추가, `has_repeat_commands()`/`submit_repeat_commands()`/`submit_auto_attack_commands()`/`is_member_hidden()` 제공, `on_party_wiped()` 훅에서 `SaveManager.restore_field_entry_snapshot()` 호출 연동 (`C08`, `C10`, `C11`, `C12`) |
| `res://scripts/combat/combat_ui.gd` | 수정 | 기존 4단계 전투 화면(`VfxCanvasLayer=2`, `CombatHudLayer=10`, `ScreenTransition=120`) 및 공용 `PartyBarUI`/`StandingPortraitUI`/`MenuStyleHelper`(`▶` 화살표 + 전진)·`Enter`/`Space`/`GameState.is_transitioning` 규격을 유지하면서 좌측 커맨드 메뉴에 `[숨기/기습]`, `[훔치기]`, `[리피트]`, `[자동 공격]` 버튼 확장 연결 (기존 0..4 인덱스 호환 유지) |
| `res://scenes/main.tscn` | 수정 | `CombatManager` 노드에 `save_manager = NodePath("../SaveManager")` 경로 바인딩 추가 (전멸 시 필드 진입 스냅샷 복원 연결) |
| `res://data/localization/ui_strings.csv` | 수정 | 신규 전투 커맨드·상태이상·선제/기습·전투 로그 문자열 키 30종(`UI_CMD_HIDE`, `UI_CMD_AMBUSH`, `UI_CMD_DISARM`, `UI_CMD_STEAL`, `UI_CMD_REPEAT`, `UI_CMD_AUTO_ATTACK`, `COMBAT_STATUS_*`, `COMBAT_AMBUSH_*`, `COMBAT_LOG_*`) `ko`/`en` 등록 |
| `res://scripts/tests/test_runner.gd` | 수정 | `SPEC-10` 핵심 규칙 `C01`~`C12` 전 시나리오를 검증하는 6개 스위트 추가 → 총 31개 스위트, 416개 자동 검증 통과 |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `scripts/combat/` 신규 코어 파일 목록, `test_runner.gd` 검증 수량(416 assertions), `SPEC-10` 완료 마일스톤 및 차기 로드맵(`SPEC-11`) 최신화 |

---

## 2. 아키텍처 준수 확인

- **신규 Autoload 없음**: `LocalizationManager` 외 신규 Autoload를 추가하지 않았으며, 5개 전투 코어 클래스(`CombatUnit`, `DamageCalculator`, `StatusSystem`, `StealSystem`, `CombatEngine`)는 모두 순수 `RefCounted`로 씬 트리 없이 헤드리스 실행 가능.
- **기존 4단계 화면 및 레이어 유지**: `ENCOUNTER_INTRO` → `INPUT_PHASE` → `TARGETING` → `BATTLE LOG`, `VfxCanvasLayer=2`, `CombatHudLayer=10`, `DialogUI=50`, `ScreenTransition=120`, 단일 `WorldEnvironment` 및 `GameState.is_transitioning` 입력 차단 유지.
- **전역 UI 통일 규격 유지**: 공용 `PartyBarUI`(간결 6슬롯 유지, AC/스탯 미표시), `StandingPortraitUI`, `MenuStyleHelper`(`▶` 화살표 + 전진), `WASD`/방향키 + `Enter` 확인 + `Space` 취소 분리 유지.

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 253 string keys across 6 CSV files, 1 dialog files, and 7 master files.` (exit code `0`)
- **메인 씬 헤드리스 부팅 점검 (`godot --headless --path . --quit-after 5`)**:
  - 스크립트 오류·경고 0건, 정상 종료 (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **416 / 416 항목 통과 (0 failed, 0 script errors, exit code `0`)**
  - 기존 25개 스위트 전량 회귀 통과 + 신규 `SPEC-10` 6개 스위트 통과:
    1. `test_combat_range_and_priority_order`: 전·후열 + `S/M/L` 사거리 필터(`C01`) 및 `PriorityTier` → `AGI` 턴 순서 정렬(`C02`) 확인.
    2. `test_combat_reverse_ac_multihit_element_race`: 역방향 AC(음수 `-10` 포함) 다단 타수 개별 명중(`C03`), 속성 100% 무효·150% 흡수 및 종족 배가 7단계 배율표(`×/△/-/○/☆/S/!`, `C04`) 확인.
    3. `test_combat_status_buffs_and_specials`: 8종 상태이상 + `DEAD` 및 턴 종료 자연 회복(`C05`), 버프 중첩·상한 클램프·일괄 초기화(`C06`), 즉사·목베기·레벨 드레인(`GrowthSystem.apply_level_drain()` 연동) 및 드레인/브레스 장벽 스택 무효화(`C07`) 확인.
    4. `test_combat_ambush_hide_and_summon`: 경계(`party_alert_active`) 시 적 기습 원천 차단 및 `숨기(Hide)` → `기습(Ambush)` 보너스 루프(`C08`), 전투 한정 `+1` 소환수(`item`/`flee` 제외, HP 0 시 `DEAD` 없이 즉시 `unsummon`, 전투 종료 자동 해제, `C09`) 확인.
    5. `test_combat_two_step_steal_and_flee_wipe`: 2단계 `장비해제 → 훔치기`, 상태이상 대상 저항 무시, 탈취 아이템 `PartyInventory` 직행(`C10`), 일반/확정 도주 및 소환수 제외 파티 전멸 시 `on_party_wiped()` → `SaveManager.restore_field_entry_snapshot()` 스냅샷 복원(`C11`) 확인.
    6. `test_combat_repeat_preserved_after_enemy_ambush_and_auto`: 적 기습/행동불가 턴이 경과해도 직전 플레이어 커맨드 히스토리 보존 + 사망 타겟 자동 보정 리피트 및 사거리 내 자동 공격 일괄 배정(`C12`) 확인.
- **SPEC-07.8.1 회귀 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed, exit code `0`)**
