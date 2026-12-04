# SPEC-09: 캐릭터 6축 스탯, 성장/BP 배분, 전직 시스템 및 세이브 v2 마이그레이션

- **문서 위치**: `res://docs/SPEC_09_Character_Growth_ClassChange.md`
- **선행 기준선**: `SPEC-08` (`DataDB`, `AssetRegistry`, `PartyInventory`, 1~6인 가변 파티, `test_runner.gd` 완료)
- **상위 기준서**: `dungeon_crawler_system_spec.md` (`Q01`~`Q13`)
- **대상 환경**: Godot 4.7.2 / GDScript (Forward+ D3D12, 정적 타이핑 필수)

---

## 1. 목표 및 범위 (Scope)

본 스펙은 `SPEC-08`에서 구축한 `DataDB`와 `PartyManager` 위에 **세계관 비의존 캐릭터 데이터 모델, 고정 BP 기반 성장·레벨업, `basic`/`advanced` 태그 기반 전직, 세이브 v2 하위 호환 마이그레이션 및 필드 진입 스냅샷 훅**을 구현하는 것을 목표로 한다.

### 1.1 구현 대상 (In-Scope)
1. **`CharacterData` 확장 (`res://scripts/data/character_data.gd`)**:
   - 6축 스탯(`str`, `int`, `pie`, `vit`, `agi`, `luc`), 종족/직업/성향/성별/범용 태그(`tags`), `unspent_bp`, `class_change_count`, 계통별 횟수제 `spell_slots`, `equipped_slots`, 생사 2단계(`ALIVE` / `DEAD`).
   - 나이(`age`)·노화·`ASH`·`LOST` 완전 배제.
2. **`GrowthSystem` (`res://scripts/systems/growth_system.gd`, `RefCounted`)**:
   - 캐릭터 생성(BP 배분 0, 종족 `base_stats` 시작), 거점(여관) 휴식 시 레벨업 정산, 고정 BP 적립 및 상한 내 배분 검증, 종족×직업 `MHP` 누적 가산, 초고레벨(Lv 1000+) 스케일링(`$\sqrt{\text{Lv} - \text{unlock\_lv}}$`), 레벨 하락 역연산(`Lv - N`).
3. **`ClassChangeSystem` (`res://scripts/systems/class_change_system.gd`, `RefCounted`)**:
   - `tier_tag` (`"basic"` | `"advanced"`) 기반 요구 스탯·성향·성별·태그 조건 검사.
   - 전직 실행(`level = 1`, `exp = 0`, `mhp` 유지, `stats = 종족 base_stats` 복원, `class_change_count += 1`).
4. **`SaveManager` v2 마이그레이션 & 필드 진입 스냅샷 훅 (`res://scripts/save_manager.gd`)**:
   - `version = 2` 직렬화 및 구버전(`version = 1`) `user://save.json` 무손실 마이그레이션.
   - `SPEC-10` 전멸 처리용 필드 진입 스냅샷 저장/복원 인터페이스(`save_field_entry_snapshot` / `restore_field_entry_snapshot`).
5. **최소 코드 기반 BP 배분 / 전직 테스트 UI**:
   - 거점(`TownUI`)에서 진입 가능한 코드 기반 `Control` 패널(`WASD`/방향키, `Enter` 확정, `Space` 취소, `GameState.is_transitioning` 잠금 준수).
6. **헤드리스 테스트 스위트 확장 (`res://scripts/tests/test_runner.gd`)**:
   - `SPEC-08` 기존 테스트(96개) 유지 + `SPEC-09` 성장/전직/세이브 v2 단위·통합 테스트 추가.

### 1.2 비목표 (Out-of-Scope)
- 캠프 자동 회복 / 요리 UI
- 장비 단야(AP), 감정 포인트, 상점/연금 시스템
- 전투 엔진 개편 (`SPEC-10` 범위)

---

## 2. 아키텍처 및 프로젝트 제약 준수 사항

- **Autoload 억제**: `LocalizationManager` 외 신규 Autoload를 추가하지 않는다. `GrowthSystem`과 `ClassChangeSystem`은 순수 `RefCounted`로 구현하여 `DataDB` 인스턴스를 인자로 받아 씬 트리 없이도 `godot --headless` 테스트가 가능하게 한다.
- **정적 타이핑**: 모든 신규·수정 GDScript는 명시적 타입 힌트를 준수한다.
- **통합 UI 조작 및 전환 잠금**: 신규 BP 배분/전직 UI는 `WASD`/방향키 이동, `Enter` 확정, `Space` 취소/뒤로를 따르며, `GameState.is_transitioning == true` 동안 모든 입력을 무시한다.
- **로컬라이제이션**: 신규 UI 문자열은 하드코딩하지 않고 `res://data/localization/ui_strings.csv` 등에 `<CATEGORY>_<ENTITY_ID>_<FIELD>` 규칙(`ko`/`en`)으로 등록하고 `python tools/validate_localization.py`를 통과해야 한다.
- **기존 기능 하위 호환**: `CharacterData`의 기존 프로퍼티(`name`, `hp`, `mhp`, `level`, `exp` 등)를 참조하는 `CombatUI`/`TownUI`가 깨지지 않도록 호환 인터페이스를 유지한다.

---

## 3. 상세 구현 명세

### 3.1 `CharacterData` 확장 (`res://scripts/data/character_data.gd`)

- **상수 및 Enum**:
  - `const STAT_KEYS: Array[String] = ["str", "int", "pie", "vit", "agi", "luc"]`
  - `enum LifeState { ALIVE, DEAD }` (`ASH`, `LOST`, `age` 필드 금지)
- **신규/확장 필드**:
  - `race_id: String = "origin_01"`
  - `class_id: String = "class_01"`
  - `alignment_id: String = "neutral"`
  - `gender_id: String = "neutral"`
  - `tags: Array[String] = []`
  - `stats: Dictionary = { "str": 8, "int": 8, "pie": 7, "vit": 9, "agi": 8, "luc": 9 }`
  - `unspent_bp: int = 0`
  - `class_change_count: int = 0`
  - `life_state: LifeState = LifeState.ALIVE`
  - `spell_slots: Dictionary = {}`
    - 구조: `{ "<school_id>": { 1: { "current": int, "max": int }, ..., 7: { "current": int, "max": int } } }` (각 단계 최대치 `9`)
    - 사용 시 망각(`forgets_on_use: bool`) 처리를 위한 헬퍼 `consume_spell_slot(school: String, tier: int, forgets_on_use: bool = false) -> bool` 및 `restore_all_spell_slots() -> void` 제공.
  - `equipped_slots: Dictionary = {}` (장착된 아이템 `instance_id` 또는 `item_id` 매핑용, 인벤토리는 `PartyInventory`에 단일 귀속)
- **주요 헬퍼 메서드**:
  - `is_alive() -> bool`: `life_state == LifeState.ALIVE and hp > 0`
  - `is_innocent() -> bool`: `class_change_count == 0`
  - `set_dead() -> void` / `revive(restore_hp: int = 1) -> void`: 실패·패널티 없이 `ALIVE ↔ DEAD` 전환
  - `get_stat(stat_id: String) -> int`
  - `get_stat_cap(stat_id: String, data_db: DataDB) -> int`: 종족 데이터의 `base_stats[stat_id] + max_increase_stats[stat_id]` 반환
  - `to_dict() -> Dictionary` / `from_dict(data: Dictionary) -> void`: 구버전 캐릭터 딕셔너리 로드 시 누락 필드를 안전 기본값으로 채워 복원.

### 3.2 `GrowthSystem` (`res://scripts/systems/growth_system.gd`)

- **상속**: `RefCounted`
- **주요 메서드**:
  1. `create_character(char_name: String, race_id: String, class_id: String, alignment_id: String, gender_id: String, data_db: DataDB) -> CharacterData`
     - 종족 `base_stats`를 복사해 초기 스탯 설정, `unspent_bp = 0` (생성 시 BP 배분 없음).
     - `class_id`가 `basic`이거나 종족 초기 스탯으로 요구 조건을 충족하는 `advanced`인지 검증(불충족 시 `push_warning` 후 기본값 폴백 또는 `null` 반환 정책 명시).
     - 초기 `level = 1`, `mhp` 산출, `hp = mhp`, `life_state = ALIVE`.
  2. `get_required_exp_for_level(level: int, race_id: String, class_id: String, data_db: DataDB) -> int`
     - `growth_weights.json`의 EXP 테이블 메타를 참조하며, `level >= 1000` 초고레벨 구간에서도 정수 오버플로우 없이 단조 증가하도록 안전 계산.
  3. `calc_mhp_gain(race_id: String, class_id: String, vit: int, data_db: DataDB) -> int`
     - 재굴림 없이 레벨업당 **누적 가산**할 MHP 상승량을 `races.hp_weight`, `classes.hp_weight`, `growth_weights.json` 보정치 및 `vit` 기반으로 산출(최소 `1` 보장).
  4. `process_inn_level_up(character: CharacterData, data_db: DataDB) -> Dictionary`
     - 거점(여관) 휴식 시 호출. 누적 `exp`가 다음 레벨 요구치 이상이면 반복 레벨업 수행.
     - 레벨업 1회당: `level += 1`, `unspent_bp += class_def.bp_per_level`, `mhp += calc_mhp_gain(...)`, `hp = mhp` (생존 시).
     - 반환: `{ "leveled_up": bool, "levels_gained": int, "bp_gained": int, "mhp_gained": int, "new_level": int }`.
  5. `allocate_bp(character: CharacterData, stat_id: String, amount: int, data_db: DataDB) -> bool`
     - `amount > 0`, `character.unspent_bp >= amount`, `character.stats[stat_id] + amount <= character.get_stat_cap(stat_id, data_db)` 검증 후 적용.
  6. `calc_mastery_bonus(level: int, unlock_lv: int, coeff: float, cap: Variant = null) -> float`
     - `level < unlock_lv`이면 `0.0`, 아니면 `$\sqrt{\text{level} - \text{unlock\_lv}} \times \text{coeff}$` 계산(`cap != null`이면 `min(result, float(cap))`).
  7. `apply_level_drain(character: CharacterData, levels_lost: int, data_db: DataDB) -> Dictionary`
     - `levels_lost > 0`에 대해 `new_level = max(1, character.level - levels_lost)`로 감소.
     - `exp`를 `new_level` 기준 최소 필요 경험치로 보정하고, 레벨 기반 해금 마스터리·파생치 재평가 결과를 반환.

### 3.3 `ClassChangeSystem` (`res://scripts/systems/class_change_system.gd`)

- **상속**: `RefCounted`
- **주요 메서드**:
  1. `can_change_class(character: CharacterData, target_class_id: String, data_db: DataDB) -> Dictionary`
     - 반환 형식: `{ "ok": bool, "reasons": Array[String] }`
     - 검사 항목:
       - `target_class_id` 존재 여부 및 현재 `character.class_id != target_class_id`
       - `tier_tag == "basic"`이면 `req_stats` 검사 생략, `tier_tag == "advanced"`이면 `req_stats`의 모든 스탯 충족 여부 검사
       - `allowed_alignments`: `"all"` 또는 `character.alignment_id` 포함 여부
       - `allowed_genders`: `"all"` 또는 `character.gender_id` 포함 여부
       - `required_tags`: 모든 요구 태그가 `character.tags` 또는 종족 `tags`에 포함되어 있는지 검사
  2. `change_class(character: CharacterData, target_class_id: String, data_db: DataDB) -> bool`
     - `can_change_class()` 통과 시 실행:
       - `character.class_id = target_class_id`
       - `character.level = 1`
       - `character.exp = 0`
       - `character.mhp` **유지** (`character.hp = min(character.hp, character.mhp)`)
       - `character.stats`를 종족 `base_stats`로 복원
       - `character.class_change_count += 1`
       - (`unspent_bp`는 유지하거나 0으로 초기화하지 않고 기존 보유분 유지)

### 3.4 `SaveManager` v2 마이그레이션 & 필드 진입 스냅샷 (`res://scripts/save_manager.gd`)

- **세이브 포맷 버전 상향**: `SAVE_VERSION = 2`
- **v1 → v2 하위 호환 마이그레이션**:
  - `from_dict()`가 `version < 2`인 구버전 `save.json`을 로드할 때, 각 파티원의 누락 필드(`race_id`, `class_id`, `alignment_id`, `gender_id`, `stats`, `unspent_bp`, `class_change_count`, `life_state`, `spell_slots`, `equipped_slots`)를 안전 기본값으로 채워 크래시 없이 복원한다.
- **필드 진입 스냅샷 훅 (`SPEC-10` 전멸 처리 사전 기반)**:
  - `save_field_entry_snapshot() -> void`: 현재 게임 상태(`to_dict()`)를 메모리(및 선택적으로 `user://field_snapshot.json`)에 깊은 복사(`duplicate(true)`)로 보관.
  - `has_field_entry_snapshot() -> bool`
  - `restore_field_entry_snapshot() -> bool`: 보관된 스냅샷을 `from_dict()`로 복원.

### 3.5 최소 코드 기반 BP 배분 / 전직 테스트 UI

- 거점(`TownUI`) 메뉴에 `[성장 / 전직]`(로컬라이제이션 키 사용) 진입 항목을 추가한다.
- 코드 기반 `Control` 패널(`res://scripts/town/growth_class_ui.gd`)로 구현하며, 추후 `.tscn` 아트워크 UI로 교체 가능하도록 `GrowthSystem`/`ClassChangeSystem` 호출과 View 렌더링을 분리한다.
- **기능**:
  - 파티원 선택 (`1~6인` 가변 길이 대응)
  - 잔여 `unspent_bp` 확인 및 6축 스탯(`STR`~`LUC`) `+1` 배분 (상한 도달 시 비활성화 표시)
  - 전직 가능 직업 목록 표시(`basic`/`advanced` 구분, 불가 사유 표시) 및 전직 확정
- **입력 규칙**: `WASD`/방향키 이동, `Enter` 확정, `Space` 취소/닫기, `GameState.is_transitioning == true` 동안 입력 차단.

### 3.6 헤드리스 테스트 확장 (`res://scripts/tests/test_runner.gd`)

기존 `SPEC-08` 테스트를 유지하고 아래 `SPEC-09` 검증 케이스를 추가한다:
1. `test_character_creation_no_bp()`: 생성 시 `unspent_bp == 0`, 종족 `base_stats` 일치, `life_state == ALIVE`, `is_innocent() == true` 확인.
2. `test_inn_level_up_and_bp_allocation()`: 여관 레벨업 시 고정 BP 적립, `MHP` 누적 가산(감소 없음), BP 배분 및 `base_stat + max_increase_stat` 상한 초과 거부 확인.
3. `test_high_level_mastery_and_level_drain()`: Lv 1000+ EXP/마스터리 `sqrt` 스케일링 정상 계산 및 `apply_level_drain()` 시 `Lv >= 1` 하한·경험치 보정 확인.
4. `test_class_change_basic_and_advanced()`: `basic` 무요구 스탯 전직, `advanced` 요구 스탯 미달 거부 → BP 배분 충족 후 전직 성공 → `level == 1`, `mhp` 유지, `stats == base_stats` 복원, `class_change_count == 1`(`is_innocent() == false`) 확인.
5. `test_life_state_and_spell_slots()`: `ALIVE ↔ DEAD` 무패널티 전환, 계통별 1~7단계(최대 9회) 슬롯 소비 및 `forgets_on_use` 동작 확인.
6. `test_save_v1_to_v2_migration_and_field_snapshot()`: 구버전(v1) 세이브 무손실 로드, v2 라운드트립 일치, `save_field_entry_snapshot()` → 상태 변경 → `restore_field_entry_snapshot()` 원복 확인.

---

## 4. 완료 기준 (Definition of Done)

- [ ] `CharacterData` 6축 스탯·`unspent_bp`·`spell_slots`·`class_change_count`·`ALIVE/DEAD` 확장 완료
- [ ] `GrowthSystem` 및 `ClassChangeSystem` 구현 완료 (신규 Autoload 없음)
- [ ] `SaveManager` v2 하위 호환 마이그레이션 및 필드 진입 스냅샷 훅 구현 완료
- [ ] 거점(`TownUI`) 내 코드 기반 BP 배분/전직 테스트 UI 동작 (`Enter`/`Space`/`is_transitioning` 준수)
- [ ] `godot --headless --path . --script res://scripts/tests/test_runner.gd` 전체 PASS (exit code 0, 기존 `SPEC-08` 회귀 없음)
- [ ] 신규 UI 문자열 로컬라이제이션 등록 및 `python tools/validate_localization.py` 통과
- [ ] `res://docs/SPEC_09_LOG.md` 구현 로그 작성 및 `res://docs/PROJECT_CONTEXT.md` 최신화 완료