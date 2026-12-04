# SPEC-08: 추상 마스터 데이터 DB (`DataDB`), 폴백 에셋 로더 (`AssetRegistry`), 파티 공유 인벤토리 및 1~6인 가변 파티

- **문서 위치**: `res://docs/SPEC_08_DataDB_PartyInventory.md`
- **선행 기준선**: `SPEC-01` ~ `SPEC-07.8.1`
- **상위 기준서**: `dungeon_crawler_system_spec.md`
- **대상 환경**: Godot 4.7.2 / GDScript (Forward+ D3D12, 정적 타이핑 필수)

---

## 1. 목표 및 범위 (Scope)

본 스펙은 `SPEC-07.8.1` 위에 세계관 비의존 **데이터 주도(Data-Driven) 기반 인프라**를 구축하는 것을 목표로 한다.

### 1.1 구현 대상 (In-Scope)
1. **`DataDB` (`res://scripts/core/data_db.gd`)**: `res://data/master/*.json` 마스터 테이블 로드, `O(1)` ID 조회, 참조 무결성 검증(`validate_all()`).
2. **추상 마스터 JSON 스키마 및 최소 검증 샘플 (`res://data/master/`)**:
   - `races.json`, `classes.json`, `skills.json`, `alignments.json`, `genders.json`, `growth_weights.json`, `monsters_combat.json`
3. **`AssetRegistry` (`res://scripts/core/asset_registry.gd`)**: ID 기반 텍스처/오디오 조회 및 누락 시 안전 폴백(`use_pixel_filter = false` 유지).
4. **`PartyInventory` (`res://scripts/data/party_inventory.gd`)**: 개별 인벤토리 폐지 및 파티 전체 공유 단일 인벤토리 컨테이너 구현.
5. **`PartyManager` 1~6인 가변 파티 일반화**: 기존 6인 고정 파티 전제를 `1~6인` 동적 배열(`party_members`) 기반으로 리팩터링(UI 로테이션, 타겟 선택, 전멸 판정 등).
6. **헤드리스 자동 테스트 러너 (`res://scripts/tests/test_runner.gd`)**: `godot --headless` 환경에서 도메인 로직을 검증하는 단위 테스트 스위트 구축.

### 1.2 비목표 (Out-of-Scope)
- 실제 세계관 전체 종족·직업·스킬·몬스터 콘텐츠 대량 입력 (검증용 최소 샘플만 작성)
- 캐릭터 성장/전직 로직(`SPEC-09` 범위) 및 전투 엔진 개편(`SPEC-10` 범위)
- 상점, 연금, 장비 단야, 감정 포인트 UI

---

## 2. 아키텍처 및 프로젝트 제약 준수 사항

- **Autoload 남발 금지**: `LocalizationManager` 외 신규 Autoload를 추가하지 않는다.
  - `DataDB`, `AssetRegistry`, `PartyInventory`의 순수 데이터/규칙 로직은 `RefCounted` 기반으로 작성하여 `godot --headless` 테스트에서 씬 트리 없이도 독립 실행 가능하게 한다.
  - 런타임 주입이 필요한 경우 `res://scenes/main.tscn` 내 노드 구성 + `@export` NodePath 주입 또는 `GameState`/매니저 소유 패턴을 따른다.
- **정적 타이핑**: 모든 신규·수정 GDScript 파일은 명시적 타입 힌트(`var`, 매개변수, 반환 타입)를 준수한다.
- **렌더링 규칙**: `AssetRegistry`가 로드하는 모든 2D 텍스처는 고해상도 기준(`use_pixel_filter = false`, `LINEAR_WITH_MIPMAPS`)을 유지하며 픽셀 아트 필터를 재도입하지 않는다.
- **로컬라이제이션 규격**: 신규 마스터 데이터의 `name_key`, `desc_key` 등은 `res://data/localization/`의 도메인별 CSV에 `<CATEGORY>_<ENTITY_ID>_<FIELD>` 규칙(`NAME_*` 금지)으로 등록하고 `res://tools/validate_localization.py` 검증을 통과해야 한다.
- **세이브 하위 호환성**: `SaveManager.from_dict()`가 구버전 `user://save.json`을 로드할 때 `party_inventory` 등 신규 필드가 누락되어 있어도 크래시 없이 안전 기본값으로 마이그레이션해야 한다.

---

## 3. 상세 구현 명세

### 3.1 추상 마스터 JSON 데이터 (`res://data/master/`)

각 JSON 파일은 최상위 루트에 `"version": 1`과 `"items": [...]` (또는 테이블형 딕셔너리) 구조를 사용한다. 모든 ID는 `snake_case` 문자열로 통일한다.

1. **`alignments.json`** (최소 3종 샘플: `lawful`, `neutral`, `evil` — 추후 9종 확장 가능)
   - 필드: `id`, `name_key`, `short_key`
2. **`genders.json`** (최소 3종 샘플: `male`, `female`, `neutral`)
   - 필드: `id`, `name_key`
3. **`races.json`** (최소 2종 샘플: `origin_01`, `origin_02`)
   - 필드: `id`, `name_key`, `unlock_flag`, `exp_table_id`, `base_ac`, `base_stats` (`str`, `int`, `pie`, `vit`, `agi`, `luc`), `max_increase_stats` (동일 6축), `hp_weight`, `spell_resist`, `status_resist_base_pct`, `status_recovery_pct`, `tags` (`Array[String]`), `passive_skill_ids` (`Array[String]`)
4. **`classes.json`** (최소 2종 샘플: `basic` 1종 `class_01`, `advanced` 1종 `class_02`)
   - 필드: `id`, `name_key`, `tier_tag` (`"basic"` | `"advanced"`), `req_stats` (`basic`은 `{}`), `allowed_alignments`, `allowed_genders`, `required_tags`, `hp_weight`, `bp_per_level`, `attack_step_lv`, `exp_table_id`, `spell_schools`, `mastery_unlock_lv`, `base_skill_ids`, `mastery_skill_ids`
5. **`skills.json`** (최소 2종 샘플: 패시브 모디파이어 1종 `skill_phys_mastery`, 액티브/기본 1종)
   - 필드: `id`, `name_key`, `desc_key`, `trigger_phase`, `unlock_lv`, `modifiers` (`Array[Dictionary]` — `op`, `formula`, `coeff`, `lv_offset`, `cap`)
6. **`growth_weights.json`**
   - 종족×직업 MHP 가중치 보정 및 기본 EXP 테이블 메타(`table_a`, `class_fighter` 등 최소 샘플) 정의.
7. **`monsters_combat.json`** (최소 2종 검증 샘플)
   - 기존 몬스터 ID와 매핑 가능한 전투용 추상 스탯(`id`, `name_key`, `race_tags`, `ac`, `hp_range`, `agi`, `attacks`, `element_resists`, `status_resists`, `drop_table_id`) 정의.

### 3.2 `DataDB` (`res://scripts/core/data_db.gd`)

- **상속**: `RefCounted`
- **주요 메서드**:
  - `load_all(base_dir: String = "res://data/master") -> Error`: 7개 마스터 JSON 파일을 파싱해 내부 딕셔너리(`_races`, `_classes`, `_skills`, `_alignments`, `_genders`, `_growth_weights`, `_monsters_combat`)에 `id -> Dictionary` 형태로 인덱싱.
  - `get_race(id: String) -> Dictionary` / `get_class_def(id: String) -> Dictionary` / `get_skill(id: String) -> Dictionary` / `get_alignment(id: String) -> Dictionary` / `get_gender(id: String) -> Dictionary` / `get_monster_combat(id: String) -> Dictionary` (존재하지 않는 ID 조회 시 빈 `Dictionary` 반환 및 `push_warning`).
  - `get_all_races() -> Array[Dictionary]` 등 목록 조회 헬퍼.
  - `validate_all() -> Array[String]`: 에러 메시지 배열 반환(0건이면 정상).
    - 필수 키 누락 검사 (`id`, `name_key`, `tier_tag` 등)
    - 참조 무결성 검사:
      - `races.passive_skill_ids` → `skills`에 존재 여부
      - `classes.base_skill_ids`, `classes.mastery_skill_ids` → `skills`에 존재 여부
      - `classes.allowed_alignments` → `"all"` 또는 `alignments`에 존재 여부
      - `classes.allowed_genders` → `"all"` 또는 `genders`에 존재 여부
      - `classes.tier_tag == "basic"`일 때 `req_stats`가 비어있는지 검사
      - `races.base_stats` 및 `max_increase_stats`에 6축(`str`, `int`, `pie`, `vit`, `agi`, `luc`) 키 존재 여부

### 3.3 `AssetRegistry` (`res://scripts/core/asset_registry.gd`)

- **상속**: `RefCounted`
- **역할**: 몬스터 스프라이트, 캐릭터 초상화, 아이템 아이콘, 오디오 리소스를 논리 ID로 조회하되, 파일이 누락되어도 절대 크래시하지 않고 안전 폴백을 반환한다.
- **주요 메서드**:
  - `get_texture(category: String, asset_id: String, allow_null: bool = false) -> Texture2D`
    - 경로 규칙(예: `res://assets/textures/{category}/{asset_id}.png`) 확인 후 `ResourceLoader.exists()` 검사.
    - 누락 시 `allow_null == true`면 `null` 반환(숨김 처리용), `false`면 캐싱된 1x1 또는 단색 플레이스홀더 `ImageTexture` 폴백 반환 + 최초 1회만 `push_warning`.
  - `get_audio(category: String, asset_id: String) -> AudioStream`
    - 누락 시 `null` 반환(무음 폴백) + 최초 1회만 `push_warning`.
  - 내부 캐시(`_texture_cache`, `_audio_cache`, `_missing_logged`) 관리 및 `clear_cache()`.

### 3.4 `PartyInventory` (`res://scripts/data/party_inventory.gd`)

- **상속**: `RefCounted`
- **시그널**: `inventory_changed()`
- **데이터 구조**:
  - `max_capacity: int = 100` (데이터/설정 확장 가능)
  - `items: Array[Dictionary]` — 각 항목은 `{ "instance_id": String, "item_id": String, "quantity": int, "identified": bool, "meta": Dictionary }` 형태.
- **주요 메서드**:
  - `add_item(item_id: String, quantity: int = 1, identified: bool = true, meta: Dictionary = {}) -> String` (성공 시 `instance_id` 반환, 용량 초과 시 빈 문자열 `""`)
  - `remove_item(instance_id: String, quantity: int = 1) -> bool`
  - `get_item(instance_id: String) -> Dictionary`
  - `find_items_by_id(item_id: String) -> Array[Dictionary]`
  - `get_used_slots() -> int` / `has_space(slots_needed: int = 1) -> bool`
  - `clear() -> void`
  - `to_dict() -> Dictionary` / `from_dict(data: Dictionary) -> void` (세이브 직렬화/역직렬화)

### 3.5 `PartyManager` 1~6인 가변 파티 전환

- 기존 `PartyManager` 및 연관 UI/전투 참조 코드에서 파티 크기를 `6`으로 하드코딩한 부분을 전수 조사하여 `party_members.size()` 기반으로 일반화한다.
- **필수 제약**:
  - 파티 최소 인원 `1`, 최대 인원 `6` (`MIN_PARTY_SIZE = 1`, `MAX_PARTY_SIZE = 6`).
  - `add_member(member)` / `remove_member(index)` / `swap_members(idx_a, idx_b)` 지원.
  - 전열(`0..min(2, size-1)`), 후열(`3..min(5, size-1)`) 판정 헬퍼 `is_front_row(index: int) -> bool` 제공.
  - 전멸 판정 `is_party_wiped() -> bool`: `party_members.is_empty()`이거나 모든 생존 멤버의 `hp <= 0`일 때 `true`.
  - `PartyManager`가 `party_inventory: PartyInventory` 인스턴스를 소유하도록 연결하고, `SaveManager`의 `to_dict()` / `from_dict()`에 통합한다(구버전 세이브에 `party_inventory` 키가 없으면 빈 `PartyInventory`로 안전 초기화).
  - 기존 4단계 전투 HUD(`CombatUI`) 및 캠프/상태 UI가 1인~6인 어느 크기에서도 인덱스 초과 에러(`Out of bounds`) 없이 렌더링·커서 이동(`Enter`/`Space`)되도록 보정한다.

### 3.6 헤드리스 테스트 러너 (`res://scripts/tests/test_runner.gd`)

- `SceneTree` 상속 스크립트로 작성하여 아래 명령으로 실행 가능하게 한다:
  ```bash
  godot --headless --script res://scripts/tests/test_runner.gd
  ```
- **필수 검증 케이스**:
  1. `test_data_db_load_and_validate()`: `DataDB.load_all()` 성공 및 `validate_all()` 에러 0건 확인.
  2. `test_data_db_integrity_error_detection()`: 잘못된 참조(`존재하지 않는 skill_id` 등)가 포함된 인메모리 데이터에서 `validate_all()`이 정상적으로 에러를 잡아내는지 확인.
  3. `test_asset_registry_fallback()`: 존재하지 않는 텍스처/오디오 ID 조회 시 크래시 없이 폴백 `Texture2D` / `null`을 반환하는지 확인.
  4. `test_party_inventory_crud_and_serialization()`: 아이템 추가, 수량 차감/삭제, 용량 초과 거부, `to_dict()` ↔ `from_dict()` 라운드트립 일치 확인.
  5. `test_variable_party_size_1_to_6()`: 1인, 3인, 6인 파티 구성 시 전열/후열 판정, 멤버 추가(7인 거부), 멤버 제거, 전멸 판정 정상 동작 확인.
  6. `test_save_backward_compatibility()`: `party_inventory` 키가 없는 구버전 세이브 딕셔너리 로드 시 크래시 없이 기본값으로 복원되는지 확인.
- 모든 테스트 통과 시 종료 코드 `0`, 1건이라도 실패 시 실패 상세 로그 출력 후 종료 코드 `1`로 종료(`quit(1)`).

---

## 4. 완료 기준 (Definition of Done)

- [ ] `res://data/master/` 7개 추상 마스터 JSON 생성 및 `DataDB.validate_all()` 0 에러 통과
- [ ] `AssetRegistry` 누락 에셋 폴백 동작 확인 (`use_pixel_filter = false` 준수)
- [ ] `PartyInventory` 구현 및 `SaveManager` 하위 호환 마이그레이션 검증 완료
- [ ] `PartyManager` 및 관련 UI의 1~6인 가변 파티 동작 확인 (기존 `SPEC-07.8.1` 기능 회귀 없음)
- [ ] `godot --headless --script res://scripts/tests/test_runner.gd` 전체 PASS (exit code 0)
- [ ] 신규 로컬라이제이션 키 등록 및 `python res://tools/validate_localization.py` 통과
- [ ] `res://docs/SPEC_08_LOG.md` 구현 로그 작성 및 `res://docs/PROJECT_CONTEXT.md` 최신화 완료