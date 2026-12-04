# SPEC-12.1: 레거시 MP·구 스킬 시스템 완전 제거 및 던전 캠프(`C` 키) UI 구축 패치

* **문서 위치**: `res://docs/SPEC_12_1_MP_Removal_And_Camp_UI.md`
* **선행 기준선**: `SPEC-12` (`SpellSystem`, `CampAutoHealSystem`, 548 assertions PASS, `SPEC-09.6.1` 공용 UI 규격 완료)
* **대상 환경**: Godot 4.7.2 / GDScript (Forward+ D3D12, 정적 타이핑, `1280 × 720` 기준)

---

## 1. 목표 및 범위 (Scope)

`SPEC-11`(`skills.json`)과 `SPEC-12`(`spells.json` + 횟수제 `spell_slots`) 완료 이후에도 잔존해 있는 레거시 MP 시스템과 구 `SkillData`(`.tres`)를 코드베이스·데이터에서 완전히 제거한다. 아울러 던전 탐색 중 `C` 키로 진입하는 **캠프 메뉴(`CampUI`)**를 공용 UI 규격으로 구축해 `CampAutoHealSystem` 자동 회복, 자동 회복 규칙 설정, 상태·스펠 열람을 실제 플레이에서 바로 조작할 수 있도록 정비한다.

### 1.1 구현 대상 (In-Scope)

1. **레거시 MP 및 구 `SkillData` 완전 삭제**:
   * `CharacterData`에서 `mp`, `max_mp`, `skills: Array[SkillData]` 및 관련 메서드 전부 삭제.
   * `PartyManager`, `GrowthSystem`, `CombatManager`, `CombatUI`, `TownUI` 등 전 스크립트에서 MP 회복·소모·표시 및 구 `SkillData` 분기 제거.
   * `res://scripts/data/skill_data.gd` 및 `res://resources/skills/*.tres` 삭제 (VFX 참조가 남아있을 경우 `spells.json` 또는 `skills.json`의 VFX ID/경로로 이관).
   * `SaveManager`: 저장 시 `mp`, `max_mp`, 구 `skills` 미기록. 단, 구버전 `save.json`에 해당 키가 남아 있어도 로드 시 크래시 없이 무시(하위 호환).
2. **던전 탐색 `C` 키 캠프 진입 및 키 힌트 추가**:
   * 탐색 모드(`Mode.EXPLORE`)에서 `KEY_C` 입력 시 캠프 메뉴 진입(`GameState.is_transitioning == true`, 대화/팝업 활성 중에는 차단).
   * 탐색 HUD 키 힌트에 `C: 캠프` 표기 추가.
3. **공용 규격 기반 `CampUI` (`res://scripts/ui/camp_ui.gd`) 구현**:
   * 메뉴 4종: `[자동 회복]`, `[자동 회복 설정]`, `[상태 / 스펠]`, `[닫기]`.
   * `SPEC-09.6.1` 공용 컴포넌트(`PartyBarUI`, `StandingPortraitUI`, `MenuStyleHelper` `▶`, `ModalPopup`) 전면 재사용.
4. **회귀 테스트 정비 및 `SPEC-12.1` 검증 추가**:
   * 기존 테스트 스위트(`test_runner.gd`, `SPEC-07.8.1` 회귀)에서 MP/구 `SkillData` 참조 제거 및 `SPEC-12.1` 검증 스위트 추가.

### 1.2 비목표 (Out-of-Scope)

* 캠프 식사/요리 실제 회복 로직 및 장비/감정 메뉴 구현 (`SPEC-13` 이후 확장)
* 신규 Autoload 추가 금지 (`LocalizationManager` 외 Autoload 추가 불가)

---

## 2. 상세 구현 명세

### 2.1 레거시 MP 및 구 `SkillData` 완전 제거

* **`CharacterData` (`res://scripts/data/character_data.gd`)**:
  * 프로퍼티 삭제: `mp`, `max_mp`, `skills` (구 `Array[SkillData]`).
  * 메서드 삭제: `restore_mp()`, `consume_mp()`, 구 `SkillData` 조회/추가 메서드.
  * 유지: `spell_slots`(1~7단계 횟수제), `learned_spells: Array[String]`, `skills.json` 연동 구조.
* **전투 (`CombatManager`, `CombatUI`, `CombatEngine`)**:
  * `CombatUI`의 MP 게이지/수치 표시 및 구 `SkillData` 분기 전면 삭제.
  * 좌측 `[스킬]`(또는 `[스킬]`/`[주문]`) 커맨드는 오직 `skills.json`(`ACTIVE`)과 `spells.json`(`spell_slots`)만 참조한다.
* **마을·여관 (`TownUI`, `PartyManager`, `GrowthSystem`)**:
  * 여관 휴식 시 MP 회복 코드 제거(HP 회복 + `spell_slots` 회복만 유지).
  * `TownUI` 상태창에서 MP 표기 제거.
* **세이브 (`SaveManager`)**:
  * `to_dict()`에서 `mp`, `max_mp`, 구 `skills` 키를 출력하지 않는다.
  * `from_dict()`는 구버전 세이브 파일에 `mp`, `max_mp`, `skills` 키가 존재하더라도 오류 없이 무시하고 정상 로드한다.
* **파일 삭제**:
  * `res://scripts/data/skill_data.gd` 및 `res://resources/skills/*.tres` 삭제.
  * 프로젝트 전체에서 `skill_data.gd`, `max_mp`, `.mp` 참조가 0건이 되도록 정리한다.

### 2.2 던전 탐색 `C` 키 캠프 진입 및 HUD 힌트

* **진입 조건**:
  * 현재 모드가 탐색(`Mode.EXPLORE`)이고, `GameState.is_transitioning == false`, `ModalPopup` 및 `DialogUI`가 비활성 상태일 때 `KEY_C` 입력을 소비(`set_input_as_handled()`)하고 캠프 모드로 전환한다.
  * 캠프 활성 중에는 탐색 이동(`W/S/A/D`), 상호작용(`E/Space`), 오토맵(`M`) 입력을 차단한다.
* **탐색 HUD 키 힌트**:
  * 기존 탐색 키 힌트에 `C: 캠프`(`UI_HINT_CAMP`) 항목을 추가한다.

### 2.3 공용 규격 기반 `CampUI` (`res://scripts/ui/camp_ui.gd`)

* **레이아웃 및 통일 규격 (`1280 × 720` 고정)**:
  * 기존 마을/주점·전투와 동일하게 `PartyBarUI`(하단 6슬롯 고정), `StandingPortraitUI`(우측 하단, 세부 패널 하위 레이어), `MenuStyleHelper`(`▶` 화살표 + 텍스트 전진), `ModalPopup`(중앙 정렬)을 재사용한다.
  * 조작 통일: `W/S`(메뉴 이동), `A/D`(슬롯/설정값 조절), `Enter`(확정), `Space`(뒤로/닫기).
* **상태 머신 및 메뉴 기능**:
  1. **`CAMP_MAIN` (좌측 메뉴)**:
     * `[자동 회복]`: `CampAutoHealSystem.execute_auto_heal(party_slots, party_manager.camp_auto_heal_rule, data_db)` 즉시 실행 → `PartyBarUI` 갱신 → `ModalPopup(Notice)`로 회복 횟수 및 총 회복량(또는 회복 대상/슬롯 없음 안내) 표시.
     * `[자동 회복 설정]` → `CAMP_HEAL_CONFIG` 진입.
     * `[상태 / 스펠]` → `CAMP_STATUS_SELECT` 진입.
     * `[닫기]` (또는 `Space`): 캠프 종료 및 탐색 모드 복귀.
  2. **`CAMP_HEAL_CONFIG` (자동 회복 규칙 설정 패널, 고정 사이즈)**:
     * `hp_threshold_pct`: `10% ~ 100%` (`10%` 단위 `A/D` 조절).
     * `priority_mode`: `low_tier_first`(저티어 우선) ↔ `high_tier_first`(고티어 우선) ↔ `preferred_ids`(지정 주문 우선) 순환.
     * `reserve_slots_by_tier`: 1~7단계별 최소 보존 슬롯(`0 ~ 9`) 조절.
     * 변경 즉시 `PartyManager.camp_auto_heal_rule`에 반영(`SaveManager` 저장 연동), `Space`로 `CAMP_MAIN` 복귀.
  3. **`CAMP_STATUS_SELECT` → `CAMP_STATUS_VIEW` (파티원 상태 및 스펠 열람)**:
     * 하단 `PartyBarUI`에서 `A/D`로 파티원 선택(`StandingPortraitUI` 실시간 동기화), `Enter`로 고정 패널(`760 × 450`)에 기본 스탯·상태이상 및 계통별 1~7단계 `spell_slots`(`current / max`)·습득 주문 목록 표시(`Space`로 복귀).

### 2.4 로컬라이제이션

* `res://data/localization/ui_strings.csv`에 캠프 타이틀, 메뉴 4종, `C: 캠프` 힌트, 자동 회복 설정 라벨(`UI_CAMP_*`, `UI_HINT_CAMP`) `ko`/`en` 키를 등록한다.
* `python tools/validate_localization.py` 통과(0 에러) 필수.

---

## 3. 헤드리스 테스트 및 완료 기준 (Definition of Done)

`res://scripts/tests/test_runner.gd`의 기존 테스트에서 레거시 MP/`SkillData` 참조를 제거하고, 아래 `SPEC-12.1` 검증 스위트를 추가한다:

1. `test_mp_and_legacy_skill_removed()`:
   * `CharacterData`에 `mp`, `max_mp`, 구 `skills` 프로퍼티가 존재하지 않음(`not ("mp" in char)` 등)을 확인.
   * `res://scripts/data/skill_data.gd` 파일이 존재하지 않음을 확인.
   * 구버전 세이브 딕셔너리(`mp`, `max_mp`, `skills` 키 포함)를 `CharacterData.from_dict()` / `SaveManager`로 로드할 때 크래시 없이 안전하게 무시됨을 확인.
2. `test_camp_ui_open_close_and_transition_lock()`:
   * 탐색 모드에서 `C` 키 입력으로 `CampUI`가 열리고 `Space`/`[닫기]`로 닫히며, `GameState.is_transitioning == true`일 때 `C` 키가 차단됨을 확인.
3. `test_camp_ui_auto_heal_and_config()`:
   * `CampUI`에서 `[자동 회복 설정]`으로 `hp_threshold_pct`와 `reserve_slots_by_tier`를 변경한 뒤 `[자동 회복]` 실행 시, 변경된 규칙대로 HP가 회복되고 `ModalPopup(Notice)`가 표시됨을 확인.
4. `test_camp_ui_status_and_spells_view()`:
   * `CampUI`의 `[상태 / 스펠]`에서 파티원 선택 시 `StandingPortraitUI`가 하위 레이어에 표시되고, 1~7단계 `spell_slots` 및 `learned_spells`가 정상 렌더링됨을 확인.

### 완료 체크리스트

* [ ] `CharacterData`, `PartyManager`, `CombatManager`, `CombatUI`, `TownUI`, `SaveManager`에서 MP 및 구 `SkillData` 완전 제거 완료
* [ ] `res://scripts/data/skill_data.gd` 및 `res://resources/skills/*.tres` 삭제 완료
* [ ] 구버전 세이브(`mp`/`max_mp` 포함) 하위 호환 로드 확인
* [ ] 탐색 모드 `C` 키 캠프 진입, HUD `C: 캠프` 힌트 및 공용 규격 `CampUI`(`[자동 회복]`, `[자동 회복 설정]`, `[상태 / 스펠]`, `[닫기]`) 구현 완료
* [ ] `python tools/validate_localization.py` 통과 (exit code 0)
* [ ] `godot --headless --path . --quit-after 5` 0 에러 부팅 및 `godot --headless --path . --script res://scripts/tests/test_runner.gd` 전체 PASS (exit code 0)
* [ ] `SPEC-07.8.1` 회귀 검증(MP 참조 정리 후) 전체 PASS
* [ ] `res://docs/SPEC_12_1_LOG.md` 작성 및 `res://docs/PROJECT_CONTEXT.md` 최신화 완료