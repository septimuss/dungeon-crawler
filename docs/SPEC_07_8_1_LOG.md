# SPEC-07.8.1 구현 로그 (로컬라이제이션 CSV 도메인 분리 및 키 네이밍 리팩토링)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/SPEC_07_8_1_Localization_Taxonomy_Refactor.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://data/localization/monster_strings.csv` | 신규 | 몬스터 도메인 전용 (`MONSTER_SLIME_NAME`, `MONSTER_GOBLIN_NAME`) |
| `res://data/localization/character_strings.csv` | 신규 | NPC·캐릭터·직업 도메인 전용 (`NPC_GUIDE_NAME`) |
| `res://data/localization/skill_strings.csv` | 신규 | 스킬 도메인 전용 (`SKILL_POWER_STRIKE_*`, `SKILL_FIREBALL_*`, `SKILL_HEAL_*`, `SKILL_PARTY_HEAL_*` 8개 키 이관) |
| `res://data/localization/world_strings.csv` | 신규 | 타운·던전·층·지역 고유 이벤트 전용 (`TOWN_TREBOR_NAME`, `DUNGEON_CRYPT_*`, `DUNGEON_EMERALD_FOREST_*`, `EVENT_CRYPT_B1F_*`, `EVENT_EMERALD_FOREST_F1_*`) |
| `res://data/localization/ui_strings.csv` | 수정 | 분리된 키 및 폐기된 `NAME_*`·하드코딩 키 제거, `{town}`/`{dungeon}` 플레이스홀더 일반화(`UI_TOWN_WELCOME`, `UI_TOWN_RETURNED`, `UI_TOWN_DEPART_TO`, `EVENT_DUNGEON_RETURN`) |
| `res://project.godot` | 수정 | 6개 CSV × 2개 언어(`.ko.translation` / `.en.translation`) 총 12종 리소스를 `[internationalization]`에 등록 |
| `res://resources/enemies/slime.tres`, `goblin.tres` | 수정 | `display_name`을 `MONSTER_SLIME_NAME`, `MONSTER_GOBLIN_NAME`으로 변경 |
| `res://data/dialogs/sample_floor1_guide.json` | 수정 | 모든 노드의 `speaker_name_key`를 `NPC_GUIDE_NAME`으로 변경 |
| `res://scripts/map_data.gd` | 수정 | 층별 `dungeon_id`, `dungeon_name_key`, `name_key` 구조화, `get_floor_name_key()`/`get_dungeon_id()`/`get_dungeon_name_key()`/`get_dungeon_name()` 추가, 지역 이벤트 키 및 `town_exit.target_town_key` 적용 |
| `res://scripts/town/town_ui.gd` | 수정 | `@export var current_town_name_key: String = "TOWN_TREBOR_NAME"` 추가, `{town}` 포맷팅 및 `UI_TOWN_DEPART_TO` 동적 출발 버튼 적용 |
| `res://scripts/event_manager.gd` | 수정 | `town_exit` 처리 시 현재 층 던전명(`{dungeon}`)과 대상 마을명(`{town}`)을 조합해 `EVENT_DUNGEON_RETURN` 출력 |
| `res://tools/validate_localization.py` | 수정 | `data/localization/*.csv` 동적 탐색, 파일 간 전역 중복 키 검사, `FILE_PREFIX_RULES` 접두사 소유권 검사, `NAME_` 폐기 접두사 금지, 전체 CSV 로케일 헤더 일치 검사 추가 |

---

## 2. 키 분류 및 소유권 요약 (`<카테고리>_<고유ID>_<필드>`)

| CSV 파일 | 키 수 | 허용 접두사 |
| :--- | :---: | :--- |
| `ui_strings.csv` | 77 | `UI_`, `COMBAT_`, `EVENT_` *(공통)* |
| `world_strings.csv` | 9 | `TOWN_`, `DUNGEON_`, `EVENT_` *(지역 고유)* |
| `skill_strings.csv` | 8 | `SKILL_` |
| `dialog_strings.csv` | 6 | `DLG_` |
| `monster_strings.csv` | 2 | `MONSTER_` |
| `character_strings.csv` | 1 | `NPC_`, `CHAR_`, `CLASS_` |
| **합계** | **103** | *(금지 접두사: `NAME_`)* |

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 103 string keys across 6 CSV files and 1 dialog files.` (exit code `0`)
- **폐기 키 잔존 참조 전수 감사 (`*.csv`, `*.gd`, `*.tres`, `*.json`)**:
  - `NAME_SLIME`, `NAME_GOBLIN`, `NAME_NPC_GUIDE`, `NAME_FLOOR_*`, `UI_TOWN_TITLE`, `UI_TOWN_DEPART_DUNGEON`, `UI_TOWN_DEPART_FOREST`, `EVENT_TOWN_RETURN_DEFAULT`, `EVENT_FOREST_RETURN`, `EVENT_B1F_*`, `EVENT_F1_*` 잔존 참조 **0건** 확인.
- **Godot CSV 임포트 및 12종 `.translation` 로드 (`--headless --import` / `--quit-after 5`)**:
  - 6개 CSV × 2개 언어(`.ko.translation`, `.en.translation`) 12종 생성 및 로드 에러·경고 **0건**.
- **SPEC-07.8.1 자동화 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed)**
  1. 12종 `.translation` 존재 및 도메인 키(`MONSTER_*`, `NPC_*`, `TOWN_*`, `DUNGEON_*`, `SKILL_*`) `ko`/`en` 번역 검증.
  2. `TownUI`: `current_town_name_key`, 타이틀·환영·귀환 문구(`{town}` 치환), 출발 버튼 2종(`트레보르 지하 미궁 출발` / `Enter Trebor Crypt`, `에메랄드 숲 출발` / `Enter Emerald Forest`) 플레이스홀더 원문 노출 없음 확인.
  3. `EventManager`: B1F·F1 `town_exit` 귀환 문구(`{dungeon}`, `{town}` 치환) 및 지역 이벤트(`EVENT_CRYPT_B1F_PLAQUE`, `EVENT_EMERALD_FOREST_F1_PLAQUE`) `ko`/`en` 정상 출력 확인.
  4. `CombatManager` / `DialogUI`: `MONSTER_SLIME_NAME`, `MONSTER_GOBLIN_NAME`, `NPC_GUIDE_NAME` `ko`↔`en` 실시간 전환 및 `Space` 비확정·플래그 저장 확인.
  5. 회귀 검증: 단일 `WorldEnvironment`, `ScreenTransition`(`town_to_dungeon`), `SaveManager` 저장/로드, `Space` 분리 규약 정상 동작 확인.
