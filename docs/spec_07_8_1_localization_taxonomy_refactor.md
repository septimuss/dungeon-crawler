# SPEC-07.8.1: 로컬라이제이션 CSV 도메인 분리 및 키 네이밍 리팩토링 (Localization Taxonomy Refactor)

> **위치**: SPEC-07.8 직후 패치 스펙 (SPEC-08 착수 전)  
> **대상 엔진**: Godot 4.7.2 / GDScript (Static Typing)  
> **목적**: 단일 `ui_strings.csv`에 혼재된 몬스터·NPC·장소·스킬 키를 도메인별 CSV로 분리하고, 복수 타운·복수 던전 확장을 가로막던 `NAME_*` 및 단일 마을/던전 하드코딩 문장을 `<카테고리>_<고유ID>_<필드>` 표준과 플레이스홀더 기반으로 리팩토링한다.

---

## 1. 범위, 선행 조건 및 비목표 (Scope & Non-Goals)

### 선행 조건
- SPEC-07.8 구현 완료 (`LocalizationManager`, `DialogManager`, `DialogUI`, `ui_strings.csv`, `dialog_strings.csv`, `tools/validate_localization.py`).

### 포함 범위 (In-Scope)
1. **도메인별 CSV 파일 분리 (`res://data/localization/`)**
   - `ui_strings.csv` (UI 메뉴·버튼·전투 로그·공통 시스템/탐색 메시지)
   - `monster_strings.csv` (몬스터 이름·설명 전용)
   - `character_strings.csv` (NPC·향후 파티 캐릭터·직업 이름/칭호 전용)
   - `world_strings.csv` (복수 타운·복수 던전·층 이름·지역 고유 탐색 이벤트 전용)
   - `skill_strings.csv` (스킬 이름·설명 전용; SPEC-08에서 `item_strings.csv`를 동일 패턴으로 추가 예정)
   - `dialog_strings.csv` (대사 본문·선택지 전용 — 기존 유지)
2. **키 네이밍 표준화 (`<카테고리>_<고유ID>_<필드>`)**
   - 범용 `NAME_*` 접두사 전면 제거 및 `MONSTER_*`, `NPC_*`, `TOWN_*`, `DUNGEON_*` 체계로 이관.
   - 지역 고유 이벤트 키(`EVENT_B1F_*`, `EVENT_F1_*`)에 던전 ID 네임스페이스 부여.
3. **복수 타운·복수 던전 대응 플레이스홀더 일반화**
   - `UI_TOWN_TITLE` → `TOWN_TREBOR_NAME`으로 분리.
   - 마을/던전 이름이 박혀 있던 문장(`UI_TOWN_WELCOME`, `UI_TOWN_RETURNED`, `EVENT_TOWN_RETURN_DEFAULT`, `EVENT_FOREST_RETURN`)을 `{town}`, `{dungeon}` 플레이스홀더로 일반화.
   - 던전 출발 버튼(`UI_TOWN_DEPART_DUNGEON`, `UI_TOWN_DEPART_FOREST`)을 `UI_TOWN_DEPART_TO` (`{dungeon} 출발`) 템플릿으로 통합.
4. **자동 검증 스크립트 확장 (`res://tools/validate_localization.py`)**
   - `data/localization/*.csv` 전체 자동 탐색, 파일 간 중복 키 검사, 파일별 허용 접두사(Prefix Ownership) 규칙 및 폐기된 `NAME_*` 접두사 금지 검사 추가.

### 비목표 (Non-Goals — 절대 임의 구현 금지)
- 실제 신규 마을/던전/몬스터 콘텐츠 추가 (기존 1개 마을 + 2개 던전[B1F~B2F, 에메랄드 숲 F1]의 데이터 구조만 확장 가능하게 정비).
- 일본어/중국어 번역 컬럼 추가 (`ko,en` 2개 언어 유지).
- `SaveManager` (`user://save.json`), `user://settings.json`, `ScreenTransition`, `DialogUI` 레이아웃, 전투 공식 변경 금지.

---

## 2. 파일 변경 목록 (File Change Map)

| 경로 | 구분 | 역할 |
| :--- | :---: | :--- |
| `res://data/localization/monster_strings.csv` | 신규 | 몬스터 이름/설명 전용 (`MONSTER_*`) |
| `res://data/localization/character_strings.csv` | 신규 | NPC/캐릭터/직업 전용 (`NPC_*`, 향후 `CHAR_*`, `CLASS_*`) |
| `res://data/localization/world_strings.csv` | 신규 | 타운/던전/층/지역 고유 이벤트 전용 (`TOWN_*`, `DUNGEON_*`, `EVENT_<DUNGEON>_*`) |
| `res://data/localization/skill_strings.csv` | 신규 | 스킬 이름/설명 전용 (`SKILL_*`) |
| `res://data/localization/ui_strings.csv` | 수정 | 분리된 키 제거, 타운/던전 플레이스홀더 및 `UI_TOWN_DEPART_TO` 반영 |
| `res://project.godot` | 수정 | 신규 CSV에서 자동 생성된 `.ko.translation` / `.en.translation` 리소스 모두 `[internationalization]`에 등록 |
| `res://resources/enemies/slime.tres`, `goblin.tres` | 수정 | `display_name`을 `MONSTER_SLIME_NAME`, `MONSTER_GOBLIN_NAME`으로 변경 |
| `res://data/dialogs/sample_floor1_guide.json` | 수정 | `speaker_name_key`를 `NPC_GUIDE_NAME`으로 변경 |
| `res://scripts/map_data.gd` | 수정 | 층별 `name_key`, `dungeon_id`, `dungeon_name_key` 구조화 및 지역 이벤트 키 갱신 |
| `res://scripts/town/town_ui.gd` | 수정 | `current_town_name_key` 기반 타이틀·환영·귀환 문구 포맷팅 및 `UI_TOWN_DEPART_TO` 버튼 적용 |
| `res://scripts/event_manager.gd` | 수정 | `EVENT_DUNGEON_RETURN` / `UI_TOWN_RETURNED` 플레이스홀더(`{dungeon}`, `{town}`) 적용 |
| `res://tools/validate_localization.py` | 수정 | `data/localization/*.csv` 동적 스캔, 파일별 허용 접두사 검증, `NAME_*` 금지 규칙 추가 |

---

## 3. CSV 파일별 소유권 및 키 규격

모든 CSV는 UTF-8, RFC-4180 쉼표 구분, 헤더 `keys,ko,en`을 사용한다.

| CSV 파일 | 허용 키 접두사 | 용도 |
| :--- | :--- | :--- |
| `monster_strings.csv` | `MONSTER_` | 몬스터 이름(`_NAME`), 도감 설명(`_DESC`) |
| `character_strings.csv` | `NPC_`, `CHAR_`, `CLASS_` | NPC 이름/칭호, 파티 캐릭터 이름, 직업명 |
| `world_strings.csv` | `TOWN_`, `DUNGEON_`, `EVENT_<DUNGEON_ID>_` | 복수 타운, 복수 던전 및 층 이름, 특정 던전 고유 탐색 이벤트 |
| `skill_strings.csv` | `SKILL_` | 스킬 이름(`_NAME`), 설명(`_DESC`) |
| `ui_strings.csv` | `UI_`, `COMBAT_`, `EVENT_` *(공통)* | UI 메뉴/버튼, 전투 로그, 던전 무관 공통 탐색 메시지 |
| `dialog_strings.csv` | `DLG_` | 대사 본문 및 선택지 |
| *(SPEC-08 예정)* `item_strings.csv` | `ITEM_` | 아이템/장비 이름(`_NAME`), 설명(`_DESC`) |

- **금지 접두사**: `NAME_` (어떤 CSV에서도 사용 불가 — 검증 스크립트에서 오류 처리).

---

## 4. 키 마이그레이션 상세 매핑 (Before → After)

### 4.1 `monster_strings.csv` (신규 이관)
| 기존 키 (`ui_strings.csv`) | 신규 키 | `ko` | `en` |
| :--- | :--- | :--- | :--- |
| `NAME_SLIME` | `MONSTER_SLIME_NAME` | `슬라임` | `Slime` |
| `NAME_GOBLIN` | `MONSTER_GOBLIN_NAME` | `고블린` | `Goblin` |

### 4.2 `character_strings.csv` (신규 이관)
| 기존 키 (`ui_strings.csv`) | 신규 키 | `ko` | `en` |
| :--- | :--- | :--- | :--- |
| `NAME_NPC_GUIDE` | `NPC_GUIDE_NAME` | `미궁 안내인` | `Labyrinth Guide` |

### 4.3 `skill_strings.csv` (신규 이관 — 키 이름 유지)
- 기존 `ui_strings.csv`의 `SKILL_POWER_STRIKE_NAME/DESC`, `SKILL_FIREBALL_NAME/DESC`, `SKILL_HEAL_NAME/DESC`, `SKILL_PARTY_HEAL_NAME/DESC` 8개 행을 그대로 이동한다.

### 4.4 `world_strings.csv` (신규 이관 및 확장)
| 기존 키 (`ui_strings.csv`) | 신규 키 | `ko` | `en` |
| :--- | :--- | :--- | :--- |
| `UI_TOWN_TITLE` | `TOWN_TREBOR_NAME` | `트레보르의 마을` | `Village of Trebor` |
| *(신규)* | `DUNGEON_CRYPT_NAME` | `트레보르 지하 미궁` | `Trebor Crypt` |
| `NAME_FLOOR_1` | `DUNGEON_CRYPT_B1F_NAME` | `지하 1층 (B1F)` | `Basement 1F (B1F)` |
| `NAME_FLOOR_2` | `DUNGEON_CRYPT_B2F_NAME` | `지하 2층 (B2F)` | `Basement 2F (B2F)` |
| *(신규)* | `DUNGEON_EMERALD_FOREST_NAME` | `에메랄드 숲` | `Emerald Forest` |
| `NAME_FLOOR_3` | `DUNGEON_EMERALD_FOREST_F1_NAME` | `에메랄드 숲 외곽 (F1)` | `Emerald Forest Outskirts (F1)` |
| `EVENT_B1F_NOTICE` | `EVENT_CRYPT_B1F_NOTICE` | `[알림] B1F 입구 복도에 진입했습니다.` | `[Notice] Entered the B1F entrance corridor.` |
| `EVENT_B1F_PLAQUE` | `EVENT_CRYPT_B1F_PLAQUE` | `[석판] 앞의 문을 지나 남쪽으로 내려가면 B2F로 이어지는 계단이 있습니다.` | `[Plaque] Pass through the door ahead and head south to find the stairs to B2F.` |
| `EVENT_F1_PLAQUE` | `EVENT_EMERALD_FOREST_F1_PLAQUE` | `[숲의 이정표] 동쪽 나무문을 지나면 햇살이 내리쬐는 에메랄드 숲의 빈터로 이어집니다.` | `[Forest Signpost] Pass through the eastern wooden door to reach the sunlit clearing of the Emerald Forest.` |

### 4.5 `ui_strings.csv` (수정·통합 및 삭제)
| 기존 키 | 변경 방식 | 신규/수정 키 | `ko` | `en` |
| :--- | :---: | :--- | :--- | :--- |
| `UI_TOWN_WELCOME` | 수정 | `UI_TOWN_WELCOME` | `{town}에 오신 것을 환영합니다. 방향키/WASD + Enter(확인) 또는 마우스로 메뉴를 선택하세요.` | `Welcome to {town}. Use Arrows/WASD + Enter (Confirm) or Mouse to select a menu.` |
| `UI_TOWN_RETURNED` | 수정 | `UI_TOWN_RETURNED` | `{town}(으)로 귀환했습니다.` | `Returned to {town}.` |
| `UI_TOWN_DEPART_DUNGEON`<br>`UI_TOWN_DEPART_FOREST` | 통합 | `UI_TOWN_DEPART_TO` | `{dungeon} 출발` | `Enter {dungeon}` |
| `EVENT_TOWN_RETURN_DEFAULT`<br>`EVENT_FOREST_RETURN` | 통합 | `EVENT_DUNGEON_RETURN` | `{dungeon}을(를) 벗어나 {town}(으)로 귀환했습니다.` | `Left {dungeon} and returned to {town}.` |

- `ui_strings.csv`의 나머지 `UI_*`, `COMBAT_*`, 공통 `EVENT_*`(`EVENT_ENTER_FLOOR`, `EVENT_DOOR_OPEN`, `EVENT_STAIRS_MOVE`, `EVENT_GOLD_GAINED`, `EVENT_UNIMPLEMENTED`)는 그대로 유지한다.

---

## 5. 스크립트 및 리소스 수정 명세

### 5.1 `res://scripts/map_data.gd`
- 각 층 정의에 `dungeon_id`, `dungeon_name_key`, `name_key`를 명시적으로 보관한다.
  - Floor 1: `dungeon_id: "crypt"`, `dungeon_name_key: "DUNGEON_CRYPT_NAME"`, `name_key: "DUNGEON_CRYPT_B1F_NAME"`
  - Floor 2: `dungeon_id: "crypt"`, `dungeon_name_key: "DUNGEON_CRYPT_NAME"`, `name_key: "DUNGEON_CRYPT_B2F_NAME"`
  - Floor 3: `dungeon_id: "emerald_forest"`, `dungeon_name_key: "DUNGEON_EMERALD_FOREST_NAME"`, `name_key: "DUNGEON_EMERALD_FOREST_F1_NAME"`
- 헬퍼 메서드(예: `get_floor_name(floor_num)`, `get_dungeon_name(floor_num)`)는 `LocalizationManager.t(...)`를 통해 현재 로케일 문자열을 반환한다.
- Floor 1/3 이벤트 정의의 메시지 키를 `EVENT_CRYPT_B1F_NOTICE`, `EVENT_CRYPT_B1F_PLAQUE`, `EVENT_EMERALD_FOREST_F1_PLAQUE`로 갱신한다.
- `town_exit` 이벤트에는 선택적 `target_town_key` (기본값 `"TOWN_TREBOR_NAME"`)를 둘 수 있게 하여 향후 복수 마을 귀환을 지원한다.

### 5.2 `res://scripts/town/town_ui.gd`
- `@export var current_town_name_key: String = "TOWN_TREBOR_NAME"` 프로퍼티 추가.
- 타이틀, 환영 문구, 귀환 문구 렌더링 시 `var town_name: String = LocalizationManager.t(current_town_name_key)`를 `{town}` 파라미터로 전달한다.
- 출발 버튼 2개는 `LocalizationManager.t("UI_TOWN_DEPART_TO", {"dungeon": LocalizationManager.t("DUNGEON_CRYPT_NAME")})` 및 `DUNGEON_EMERALD_FOREST_NAME`으로 동적 생성하며 `locale_changed` 시 즉시 갱신한다.

### 5.3 `res://scripts/event_manager.gd`
- `town_exit` 처리 시 현재 층의 던전 이름과 목적지 마을 이름을 조합해 `LocalizationManager.t("EVENT_DUNGEON_RETURN", {"dungeon": dungeon_name, "town": town_name})`을 출력한다.

### 5.4 `res://resources/enemies/*.tres` 및 `res://data/dialogs/sample_floor1_guide.json`
- `slime.tres` → `display_name = "MONSTER_SLIME_NAME"`
- `goblin.tres` → `display_name = "MONSTER_GOBLIN_NAME"`
- `sample_floor1_guide.json` → 모든 노드의 `speaker_name_key = "NPC_GUIDE_NAME"`

---

## 6. 검증 스크립트 업데이트 (`res://tools/validate_localization.py`)

기존 검증 항목을 유지하면서 아래 규칙을 추가한다.
1. **동적 CSV 탐색**: `data/localization/*.csv`를 모두 자동 스캔(향후 `item_strings.csv` 추가 시 스크립트 수정 불필요).
2. **전역 중복 키 검사**: 서로 다른 CSV 파일 간에도 동일한 키가 존재하면 오류.
3. **파일별 접두사 소유권 검사 (`FILE_PREFIX_RULES`)**:
   - `monster_strings.csv` → `("MONSTER_",)`
   - `character_strings.csv` → `("NPC_", "CHAR_", "CLASS_")`
   - `world_strings.csv` → `("TOWN_", "DUNGEON_", "EVENT_")`
   - `skill_strings.csv` → `("SKILL_",)`
   - `ui_strings.csv` → `("UI_", "COMBAT_", "EVENT_")`
   - `dialog_strings.csv` → `("DLG_",)`
   - `item_strings.csv` *(예약)* → `("ITEM_",)`
4. **폐기 접두사 금지**: 어떤 CSV에서든 `NAME_`로 시작하는 키가 발견되면 오류 반환.
5. **로케일 헤더 일치 검사**: `data/localization/*.csv`의 모든 파일이 동일한 로케일 컬럼 집합(`ko, en` 등)을 가지는지 확인.

---

## 7. 완료 기준 및 Antigravity 후속 작업

### 완료 기준 (Acceptance Criteria)
1. `res://data/localization/`에 6개 CSV(`ui_strings`, `monster_strings`, `character_strings`, `world_strings`, `skill_strings`, `dialog_strings`)가 분리되고, Godot `--headless --import` 후 생성된 모든 `.translation` 리소스(12종)가 `project.godot`에 등록되어 에러/경고 0건으로 로드된다.
2. 프로젝트 전체(`*.csv`, `*.gd`, `*.tres`, `*.json`)에서 폐기된 `NAME_SLIME`, `NAME_GOBLIN`, `NAME_NPC_GUIDE`, `NAME_FLOOR_*`, `UI_TOWN_TITLE`, `UI_TOWN_DEPART_DUNGEON`, `UI_TOWN_DEPART_FOREST`, `EVENT_TOWN_RETURN_DEFAULT`, `EVENT_FOREST_RETURN`, `EVENT_B1F_*`, `EVENT_F1_*` 잔존 참조가 0건이다.
3. `TownUI`, `CombatUI`, `DialogUI`, `EventManager`에서 `ko` ↔ `en` 전환 시 마을명, 던전명, 층명, 몬스터명, NPC명, 출발 버튼, 귀환 메시지가 모두 플레이스홀더 치환 오류(`{town}` 등 원문 노출) 없이 정상 출력된다.
4. `python3 tools/validate_localization.py` 실행 시 6개 CSV와 대사 JSON 전체가 exit code `0`으로 통과한다.
5. 기존 SPEC-07.7/07.8 회귀 항목(`ScreenTransition`, `SaveManager`, `user://settings.json`, `Space` 분리, 단일 `WorldEnvironment`)이 모두 정상 동작한다.

### Antigravity 필수 후속 작업
- 구현 완료 후 `res://docs/SPEC_07_8_1_LOG.md`에 변경 파일, 마이그레이션 검증 결과, 자동화 테스트 결과를 기록한다.
- `res://docs/PROJECT_CONTEXT.md`에 분리된 `res://data/localization/*.csv` 구조와 `<카테고리>_<고유ID>_<필드>` 키 규격을 반영한다.
