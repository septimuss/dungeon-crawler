# SPEC-07.8: 로컬라이제이션(CSV) 및 하이브리드 대사 시스템 (Localization & Dialog Foundation)

> **위치**: SPEC-07.7(다이아몬드 화면 전환 시스템) 완료 직후, SPEC-08(상점·장비·인벤토리) 착수 전 선행 기반 스펙  
> **대상 엔진**: Godot 4.7.2 / GDScript (Static Typing, Forward+ D3D12, `rendering/viewport/hdr_2d = true`)  
> **목적**: Godot 네이티브 CSV 번역(`TranslationServer`)과 JSON 기반 대사 흐름(`DialogManager` / `DialogUI`)을 분리 구축하여, 향후 SPEC-08+(아이템·상점·NPC·퀘스트)의 모든 텍스트와 대사를 데이터 드리븐으로 관리할 수 있는 기반을 마련한다.

---

## 1. 범위, 선행 조건 및 비목표 (Scope & Non-Goals)

### 선행 조건
- SPEC-01 ~ SPEC-07.7 구현 완료 (`main.tscn`, `GameState` + `is_transitioning`, `ScreenTransition` [`layer = 120`], `EventManager`, `PartyManager`, `CombatManager`, `CombatUI`, `TownUI`, `MessageLogUI`, `SaveManager`, `SkillData`, `EnemyData`).

### 포함 범위 (In-Scope)
1. **Godot 네이티브 CSV 로컬라이제이션 구축**
   - `res://data/localization/ui_strings.csv` (UI, 버튼, 전투 로그, 탐색 메시지, 스킬/적/NPC 이름·설명)
   - `res://data/localization/dialog_strings.csv` (대사 본문 및 선택지 텍스트)
   - 초기 지원 언어: **`ko`, `en` 2개 언어** (추후 `ja`, `zh_TW`, `zh_CN` 등 컬럼만 추가하면 코드 변경 없이 확장 가능한 구조).
2. **`LocalizationManager` Autoload 구현**
   - `TranslationServer` 래핑, 네임드 플레이스홀더(`{actor}`, `{damage}` 등) 포맷팅, 런타임 언어 전환 시그널(`locale_changed`), `user://settings.json` 영구 저장.
3. **기존 하드코딩 텍스트 마이그레이션**
   - `TownUI`, `CombatUI`, `CombatManager`, `EventManager`, `SkillData`, `EnemyData`의 주요 하드코딩 한글을 스트링 키 기반으로 전환 (키 미등록 시 원문 폴백 보장).
   - `TownUI`에 런타임 언어 전환 메뉴(`[언어: 한국어]` / `[Language: English]`) 추가.
4. **하이브리드 대사 시스템 (`DialogManager` + `DialogUI`)**
   - 대사 흐름·화자·표정·선택지·이벤트 액션은 `res://data/dialogs/<group_id>.json`에서 관리하고, 텍스트는 `dialog_strings.csv` 키를 참조.
   - `ScreenTransition`(`layer = 120`) 및 `GameState.is_transitioning` 입력 잠금 규약과 완전 연동.
   - `EventManager`에 `type: "dialog"` 이벤트 연동 및 1층 테스트용 샘플 대사 이벤트 1종 추가.
5. **로컬라이제이션 자동 검증 스크립트**
   - `res://tools/validate_localization.py`로 중복 키, 번역 누락, BBCode 태그 미닫힘, 플레이스홀더 불일치, JSON 대사 키 깨짐을 검사.

### 비목표 (Non-Goals — 절대 임의 구현 금지)
- 일본어/중국어(`ja`, `zh_TW`, `zh_CN`) 번역 데이터 작성 (확장 구조만 준비).
- Dialogic 등 외부 써드파티 애드온 도입.
- 상점/장비/인벤토리/퀘스트 UI 구현 (SPEC-08+ 범위).
- 픽셀 아트 필터(`TEXTURE_FILTER_NEAREST`) 도입 금지 — 기존 고해상도 2D 방향(`use_pixel_filter = false`, `LINEAR_WITH_MIPMAPS`) 유지.
- `WorldEnvironment` 중복 생성, 3D 던전 라이팅, 전투 공식, `ScreenTransition` 프리셋/셰이더 변경 금지.
- `Space` 키를 `ui_accept`에 바인딩 금지 (통일 UI 조작계: `Enter` 확인, `Space` 취소/스킵).

---

## 2. 파일 변경 목록 (File Change Map)

| 경로 | 구분 | 역할 |
| :--- | :---: | :--- |
| `res://data/localization/ui_strings.csv` | 신규 | UI·전투·탐색·스킬·적·NPC 이름/설명 번역 테이블 (`keys,ko,en`) |
| `res://data/localization/dialog_strings.csv` | 신규 | 대사 본문·선택지 번역 테이블 (`keys,ko,en`) |
| `res://data/dialogs/sample_floor1_guide.json` | 신규 | 1층 검증용 샘플 대사 스크립트 (화자, 표정, 선택지, 플래그 액션 포함) |
| `res://scripts/localization_manager.gd` | 신규 | `LocalizationManager` Autoload (로케일 전환, `t()`, `user://settings.json` 저장) |
| `res://scripts/dialog_manager.gd` | 신규 | JSON 대사 로더, 노드 상태 머신, 조건/액션 실행기 |
| `res://scripts/ui/dialog_ui.gd` | 신규 | 하단 대사창 UI (화자명, 초상화/표정 폴백, 타이핑 연출, 선택지, `is_transitioning` 가드) |
| `res://scenes/ui/dialog_ui.tscn` | 신규 | `DialogUI` 전용 `CanvasLayer` (`layer = 50`) 씬 |
| `res://tools/validate_localization.py` | 신규 | CSV/JSON 정합성·BBCode·플레이스홀더 검증 Python 3 스크립트 |
| `res://project.godot` | 수정 | `LocalizationManager` Autoload 등록, `.translation` 리소스 등록, `Space` 분리 확인 |
| `res://scenes/main.tscn` | 수정 | `DialogManager`, `DialogUI` 인스턴스 배치 및 `GameState`/`EventManager` 참조 연결 (단일 `WorldEnvironment` 유지) |
| `res://scripts/event_manager.gd` | 수정 | `try_trigger()` 내 `type: "dialog"` 이벤트 분기 추가 (`is_transitioning` 가드 유지) 및 기존 메시지 키 전환 |
| `res://scripts/map_data.gd` | 수정 | 1층 시작 인근에 `sample_floor1_guide` 대사 이벤트 1개 배치 |
| `res://scripts/town/town_ui.gd` | 수정 | `LocalizationManager.t()` 적용, 언어 전환 메뉴 추가, `locale_changed` 구독 (`is_transitioning` 가드 유지) |
| `res://scripts/combat/combat_ui.gd` | 수정 | 커맨드 라벨·인카운터 배너(`ENCOUNTER_INTRO`)·`INPUT_PHASE` UI 텍스트 키 전환 및 `locale_changed` 대응 |
| `res://scripts/combat/combat_manager.gd` | 수정 | 전투 로그 포맷을 네임드 플레이스홀더 스트링 키로 전환 |
| `res://resources/enemies/*.tres` | 수정 | `display_name`에 스트링 키 적용 (`NAME_SLIME`, `NAME_GOBLIN` 등) |
| `res://resources/skills/*.tres` | 수정 | `display_name`, `description`에 스트링 키 적용 (`SKILL_*_NAME`, `SKILL_*_DESC`) |

---

## 3. CSV 로컬라이제이션 규격 및 확장 규칙

### 3.1 파일 포맷
- **인코딩**: UTF-8 (표준 RFC-4180 쉼표 구분 CSV, 쉼표나 줄바꿈이 포함된 셀은 큰따옴표 `"`로 감쌈).
- **헤더**:
  ```csv
  keys,ko,en
  ```
- 숫자 `Index` 컬럼은 두지 않는다(Godot CSV 임포터가 첫 열 외의 모든 열을 로케일로 인식하기 때문). `keys` 문자열 자체가 고유 ID 역할을 한다.

### 3.2 추후 언어 확장 절차 (코드 수정 최소화)
추후 일본어(`ja`), 번체(`zh_TW`), 간체(`zh_CN`)를 추가할 때:
1. `ui_strings.csv`, `dialog_strings.csv` 헤더에 `,ja,zh_TW,zh_CN` 컬럼과 번역 텍스트 추가.
2. Godot 에디터(`--import`)가 자동 생성한 `*.ja.translation` 등을 `project.godot`의 `[internationalization]`에 등록.
3. `LocalizationManager.SUPPORTED_LOCALES` 배열과 `LOCALE_DISPLAY_NAMES` 딕셔너리에 해당 로케일 코드 추가.
- 기존 UI, 리소스, 대사 JSON 코드는 수정하지 않는다.

### 3.3 키 네이밍 컨벤션
| 접두사 | 파일 | 용도 | 예시 |
| :--- | :--- | :--- | :--- |
| `UI_*` | `ui_strings.csv` | 마을/전투/시스템 메뉴 및 버튼 | `UI_TOWN_INN`, `UI_CMD_ATTACK`, `UI_LANG_LABEL` |
| `COMBAT_*` | `ui_strings.csv` | 전투 배너 및 1줄 전투 로그 포맷 | `COMBAT_LOG_ATTACK`, `COMBAT_LOG_DEFEAT` |
| `EVENT_*` | `ui_strings.csv` | 탐색 메시지, 문/계단/함정 안내 | `EVENT_DOOR_OPEN`, `EVENT_STAIRS_DOWN` |
| `NAME_*` | `ui_strings.csv` | 적, NPC, 파티 직업/이름 | `NAME_SLIME`, `NAME_NPC_GUIDE` |
| `SKILL_*` | `ui_strings.csv` | 스킬 이름 및 설명 | `SKILL_FIREBALL_NAME`, `SKILL_FIREBALL_DESC` |
| `ITEM_*` | `ui_strings.csv` | (SPEC-08 예약) 아이템 이름 및 설명 | `ITEM_POTION_NAME`, `ITEM_POTION_DESC` |
| `DLG_<GROUP>_*` | `dialog_strings.csv` | 대사 본문 및 선택지 | `DLG_GUIDE_001`, `DLG_GUIDE_CHOICE_YES` |

### 3.4 텍스트 마크업 및 포맷 규칙
- **리치 텍스트**: Godot `RichTextLabel` **BBCode**만 사용 (`[color=#f5d061]...[/color]`, `[color=#e05252]...[/color]`). Unity 스타일 `<color=...>` 금지.
- **줄바꿈**: `\n`으로 통일 (`/`를 줄바꿈 구분자로 쓰지 않는다). 대사 페이지를 나누고 싶을 때는 JSON에서 별도 노드로 분리한다.
- **치환 변수**: GDScript `String.format()`의 **네임드 플레이스홀더**만 사용 (`{actor}`, `{target}`, `{skill}`, `{damage}`, `{heal}`, `{gold}`, `{floor}`). 위치 기반 `{0}`, `{1}` 금지.
  - 예:
    - `COMBAT_LOG_DAMAGE` (ko): `{actor} → {skill} → {target}에게 {damage} 피해`
    - `COMBAT_LOG_DAMAGE` (en): `{actor} -> {skill} -> {damage} dmg to {target}`

---

## 4. `LocalizationManager` 설계 (`res://scripts/localization_manager.gd`)

Autoload 이름: `LocalizationManager`

```gdscript
extends Node

signal locale_changed(new_locale: String)

const SUPPORTED_LOCALES: Array[String] = ["ko", "en"]
const DEFAULT_LOCALE: String = "ko"
const SETTINGS_PATH: String = "user://settings.json"

const LOCALE_DISPLAY_NAMES: Dictionary = {
	"ko": "한국어",
	"en": "English",
}

var current_locale: String = DEFAULT_LOCALE
```

### 필수 메서드 및 동작
1. `_ready()`:
   - `load_settings()`를 호출해 `user://settings.json`에서 `locale`을 읽고 `TranslationServer.set_locale(current_locale)` 적용.
   - 파일이 없거나 손상되었거나 지원 목록에 없는 값이면 `DEFAULT_LOCALE`로 안전 폴백.
2. `set_locale(locale: String) -> void`:
   - `SUPPORTED_LOCALES`에 없는 로케일이면 경고 출력 후 무시.
   - `current_locale = locale`, `TranslationServer.set_locale(locale)`, `save_settings()`, `locale_changed.emit(locale)`.
3. `cycle_locale() -> String`:
   - 현재 인덱스의 다음 로케일로 순환 전환(`ko` → `en` → `ko`)하고 새 로케일 반환.
4. `t(key: String, params: Dictionary = {}) -> String`:
   - `key.is_empty()`이면 `""` 반환.
   - `var text: String = tr(key)`
   - 리터럴 `\\n`이 들어온 경우 `\n`으로 정규화 (`text = text.replace("\\n", "\n")`).
   - `not params.is_empty()`이면 `text = text.format(params)`.
   - **안전 폴백**: `key`가 CSV에 등록되지 않은 경우 `tr(key)`가 원문 `key`를 그대로 반환하므로, 개발 중 임시 한글 문자열이 들어가도 크래시나 빈 문자열이 발생하지 않는다.
5. `get_locale_display_name(locale: String = "") -> String`:
   - 현재(또는 지정) 로케일의 표시명 반환.

### 설정 파일 저장 (`user://settings.json`)
- 게임 세이브(`user://save.json`)와 분리하여, 세이브 초기화(Reset) 시에도 언어 설정이 유지되도록 한다.
- 포맷: `{"locale": "ko"}` (추후 SPEC-10 오디오 볼륨 설정 확장 시 동일 파일 재사용).

---

## 5. 하이브리드 대사 시스템 설계 (`DialogManager` & JSON 스키마)

### 5.1 대사 JSON 스키마 (`res://data/dialogs/<group_id>.json`)
```json
{
  "group_id": "sample_floor1_guide",
  "nodes": {
    "start": {
      "speaker_id": "npc_guide",
      "speaker_name_key": "NAME_NPC_GUIDE",
      "emotion": "normal",
      "portrait_side": "right",
      "text_key": "DLG_GUIDE_001",
      "next": "ask_help"
    },
    "ask_help": {
      "speaker_id": "npc_guide",
      "speaker_name_key": "NAME_NPC_GUIDE",
      "emotion": "normal",
      "portrait_side": "right",
      "text_key": "DLG_GUIDE_002",
      "choices": [
        { "text_key": "DLG_GUIDE_CHOICE_CONTROLS", "next": "explain_controls" },
        { "text_key": "DLG_GUIDE_CHOICE_OK", "next": "farewell" }
      ]
    },
    "explain_controls": {
      "speaker_id": "npc_guide",
      "speaker_name_key": "NAME_NPC_GUIDE",
      "emotion": "normal",
      "portrait_side": "right",
      "text_key": "DLG_GUIDE_003",
      "next": "farewell"
    },
    "farewell": {
      "speaker_id": "npc_guide",
      "speaker_name_key": "NAME_NPC_GUIDE",
      "emotion": "happy",
      "portrait_side": "right",
      "text_key": "DLG_GUIDE_004",
      "actions": [
        { "type": "set_flag", "flag": "met_floor1_guide" }
      ],
      "next": null
    }
  }
}
```

### 5.2 노드 필드 명세
| 필드 | 타입 | 필수 | 설명 |
| :--- | :--- | :---: | :--- |
| `speaker_id` | `String` | 선택 | 문자열 화자 ID (`""`이면 내레이션 모드, 초상화 숨김) |
| `speaker_name_key` | `String` | 선택 | `ui_strings.csv` 키 (`""`이면 이름표 숨김) |
| `emotion` | `String` | 선택 | 기본값 `"normal"` (예: `"normal"`, `"anger"`, `"happy"`, `"sad"`) |
| `portrait_side` | `String` | 선택 | `"right"`(기본) / `"left"` / `"none"` |
| `text_key` | `String` | 필수 | `dialog_strings.csv` 키 |
| `text_params` | `Dictionary` | 선택 | `LocalizationManager.t(text_key, text_params)` 전달용 |
| `choices` | `Array[Dictionary]` | 선택 | 각 항목: `text_key`, `next`, 선택적 `condition_flag`, `actions` |
| `actions` | `Array[Dictionary]` | 선택 | 노드 종료 시 실행할 액션 배열 |
| `next` | `String \| null` | 필수* | 다음 노드 ID (`null`이면 대사 종료; `choices`가 있으면 생략 가능) |

### 5.3 지원 액션 (`actions`) — 확장 가능 구조
- `{"type": "set_flag", "flag": "<flag_id>"}`: `GameState.triggered_events`에 기록하여 `SaveManager` 저장과 연동 (`GameState.to_dict()` 기존 스키마 호환 유지).
- `{"type": "give_gold", "amount": 50}`: `PartyManager.gold` 가산 + 탐색 로그 출력.
- `{"type": "start_encounter", "enemies": ["slime"]}`: 대사 종료 직후 `CombatManager.start_combat(...)` 호출 (기존 SPEC-07.7의 `&"dungeon_to_combat"` 다이아몬드 전환 자동 연동).
- 미정의 액션 타입이 들어오면 `push_warning()`만 출력하고 크래시 없이 통과한다.

### 5.4 `DialogManager` (`res://scripts/dialog_manager.gd`)
- 시그널:
  - `signal dialog_started(group_id: String)`
  - `signal dialog_node_changed(node_data: Dictionary)`
  - `signal dialog_finished(group_id: String, end_action: Dictionary)`
- 주요 메서드:
  - `start_dialog(group_id: String, start_node: String = "start") -> bool`: `GameState.is_transitioning`이면 차단, `res://data/dialogs/<group_id>.json` 로드 및 파싱 실패 시 안전하게 `false` 반환.
  - `advance() -> void`: 현재 노드의 `actions` 실행 후 `next`로 이동, `null`이면 종료 시그널 발행.
  - `select_choice(choice_index: int) -> void`: 선택된 항목의 `actions` 실행 후 해당 `next`로 이동.

---

## 6. `DialogUI` 레이아웃, 레이어 규칙, 초상화 폴백 및 통일 조작계

### 6.1 씬 계층 및 레이어 규칙 (`res://scenes/ui/dialog_ui.tscn`, `res://scripts/ui/dialog_ui.gd`)
- **CanvasLayer 계층**: `DialogUI`는 `CanvasLayer` (`layer = 50`)로 구성한다.
  - `layer = 50` > `WorldEnvironment.background_canvas_max_layer` (`2`): 전투/던전 HDR Glow가 대사 텍스트나 초상화에 번지지 않는다.
  - `layer = 50` < `ScreenTransition` (`layer = 120`): 대사 종료 후 전투나 타운 전환 시 다이아몬드 화면 전환이 대사창 위를 깔끔하게 덮는다.
- **전환 중 입력 차단**: `game_state.is_transitioning == true` 동안 `DialogUI`의 모든 키보드·마우스 입력을 차단한다 (`SPEC-07.7` 규약 준수).
- **초상화 레이어**: 대사창 뒤쪽 좌/우 하단 정렬 (`TextureRect`, `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`, 픽셀 필터 사용 금지).
  - **초상화 안전 폴백 탐색 순서**:
    1. `res://assets/characters/<speaker_id>_<emotion>.png`
    2. `res://assets/characters/<speaker_id>_standing.png`
    3. `res://assets/characters/<speaker_id>_face.png`
    4. 모두 없거나 `speaker_id == ""`이면 `TextureRect.visible = false` (에러 없이 정상 진행).
- **하단 대사 패널**:
  - 상단 좌측: 화자 이름표 (`PanelContainer` + `Label`, `speaker_name_key`가 비어 있으면 숨김).
  - 본문: `RichTextLabel` (`bbcode_enabled = true`, `scroll_active = false`), 타이핑 효과(초당 약 45자).
  - 우측 하단: 다음 진행 표시 아이콘(`▼`, 타이핑 완료 & 선택지 없을 때만 표시).
- **선택지 패널**:
  - `choices`가 존재하고 타이핑이 완료되면 대사 패널 우측 상단에 세로 목록(`VBoxContainer`) 표시, 현재 커서 항목 강조(`▶ `).
- **로케일 변경 대응**: 대사 표시 중 `LocalizationManager.locale_changed`가 발생해도 현재 노드 텍스트와 선택지가 즉시 갱신된다.

### 6.2 통일 UI 조작 규칙 (필수 준수)
| 상태 | `Enter` | `Space` | `W/S` 또는 `↑/↓` |
| :--- | :--- | :--- | :--- |
| 타이핑 진행 중 | 현재 문장 즉시 전체 표시 | 현재 문장 즉시 전체 표시 | 무시 |
| 타이핑 완료 (일반 대사) | 다음 노드로 진행 / 종료 | 다음 노드로 진행 / 종료 | 무시 |
| 타이핑 완료 (선택지 표시 중) | 현재 강조된 선택지 **확정** | **아무 동작 안 함** (확정 금지) | 선택지 커서 이동 |

- `Space` 키가 Godot 기본 `ui_accept`로 동작하지 않도록 `project.godot` 및 `_unhandled_input`에서 `KEY_ENTER`/`KEY_KP_ENTER`와 `KEY_SPACE`를 명시적으로 분리 처리한다.

---

## 7. `EventManager` 연동 및 기존 시스템 마이그레이션

### 7.1 `EventManager` 확장 (`res://scripts/event_manager.gd`)
- `try_trigger()` 내 기존 `is_transitioning` 가드를 유지한 상태에서 `"dialog"` 타입 추가:
  ```gdscript
  "dialog":
      var dialog_id: String = str(event_data.get("dialog_id", ""))
      if dialog_manager.start_dialog(dialog_id):
          game_state.set_mode(GameState.Mode.EVENT)
          await dialog_manager.dialog_finished
          if event_data.get("once", false):
              game_state.mark_event_triggered(event_key)
          # 대사 액션이 COMBAT/TOWN 또는 화면 전환으로 넘어가지 않았다면 EXPLORE 복귀
          if game_state.current_mode == GameState.Mode.EVENT and not game_state.is_transitioning:
              game_state.set_mode(GameState.Mode.EXPLORE)
  ```
- `map_data.gd` 1층 시작 타일 인근(복도 타일)에 `{"type": "dialog", "dialog_id": "sample_floor1_guide", "once": true}` 1개 배치하여 즉시 테스트 가능하게 한다.

### 7.2 기존 UI 및 리소스 마이그레이션 체크리스트
- **`TownUI`**: 던전 출발, 숲 출발, 여관 휴식, 저장, 불러오기, 초기화, 상태 메시지 모두 `LocalizationManager.t()` 사용. 하단에 **`[언어: 한국어]` / `[Language: English]`** 전환 항목 추가 (`Enter`로 `cycle_locale()` 호출 → 즉시 UI 전체 갱신, `is_transitioning` 중에는 입력 차단 유지).
- **`CombatUI` / `CombatManager`**:
  - 커맨드(`[공격]`, `[스킬]`, `[방어]`, `[도주]`, `[취소]` → `UI_CMD_*`).
  - `ENCOUNTER_INTRO` 배너 및 1줄 전투 로그 포맷(`COMBAT_LOG_*` + `{actor}`, `{target}`, `{skill}`, `{damage}`, `{heal}`).
- **`EnemyData` / `SkillData` (`.tres`)**:
  - `display_name`, `description` 필드에 키(`NAME_SLIME`, `SKILL_FIREBALL_NAME` 등)를 넣고, UI 표시 시 `LocalizationManager.t(enemy.display_name)` 호출.
- **`SaveManager`**:
  - 기존 `user://save.json` 스키마(`GameState.to_dict()`/`from_dict()`) 하위 호환성 100% 유지.

---

## 8. 자동 검증 스크립트 (`res://tools/validate_localization.py`)

Python 3 표준 라이브러리(`csv`, `json`, `re`, `pathlib`, `sys`)만 사용하여 외부 의존성 없이 실행 가능하도록 작성한다.

### 검증 항목
1. **CSV 구조 검사**: `ui_strings.csv`, `dialog_strings.csv`의 컬럼 수 일치 여부 및 빈 키 검사.
2. **중복 키 검사**: 파일 내 및 두 CSV 간 중복 `keys` 탐지.
3. **번역 누락 검사**: 헤더에 선언된 모든 로케일 컬럼(`ko`, `en` 등) 중 빈 셀 탐지.
4. **BBCode & 금지 태그 검사**:
   - `[color=...]`, `[b]`, `[i]` 등의 열림/닫힘 태그 짝 일치 확인.
   - Unity 레거시 태그(`<color=...>`, `<sprite ...>`) 혼입 탐지.
5. **플레이스홀더 일치 검사**: 동일 행의 모든 언어 컬럼에서 `{var}` 집합이 동일한지 검증 (예: `ko`에 `{damage}`가 있는데 `en`에 빠진 경우 오류).
6. **JSON 대사 참조 무결성 검사**:
   - `res://data/dialogs/*.json`의 모든 `text_key`, `speaker_name_key`, `choices[].text_key`가 CSV에 실존하는지 확인.
   - 모든 `next` 값이 해당 JSON의 `nodes` 안에 존재하는지 확인(`null` 제외).

실행 예:
```bash
python3 tools/validate_localization.py
```
- 오류 없음: `OK: Checked <N> string keys and <M> dialog files.` 출력 후 exit code `0`.
- 오류 발견: 파일명, 행/노드, 키, 원인을 목록으로 출력 후 exit code `1`.

---

## 9. 완료 기준 및 Antigravity 작업 후속 지침 (Acceptance Criteria)

### 완료 기준 (Acceptance Criteria)
1. 게임 실행 시 `ui_strings.csv`, `dialog_strings.csv`가 Godot `TranslationServer`로 정상 로드되며, 오류/경고 없이 `ko` 기본 언어로 시작한다.
2. `TownUI`에서 언어 전환 항목을 `Enter`로 선택하면 `ko` ↔ `en`이 즉시 전환되고, 게임을 재시작해도 `user://settings.json`에서 마지막 언어가 복원된다.
3. 전투 화면(`ENCOUNTER_INTRO`, `INPUT_PHASE` 커맨드·타겟팅, `BATTLE LOG`)에서 커맨드, 스킬명, 적 이름, 1줄 전투 로그가 선택한 언어(`ko`/`en`)로 올바르게 포맷되어 출력된다.
4. 1층 샘플 대사 이벤트(`sample_floor1_guide`) 진입 시 `DialogUI`(`layer = 50`)가 열리고, 타이핑 연출 → 선택지 이동(`W/S`, `↑/↓`) → `Enter` 확정 → 플래그 저장 → `Mode.EXPLORE` 복귀까지 매끄럽게 동작한다. (선택지 표시 중 `Space`가 확정을 트리거하지 않아야 하며, `is_transitioning` 동안 모든 입력이 차단되어야 한다.)
5. 초상화 파일이 없는 화자 ID(`npc_guide` 등)에서도 크래시 없이 초상화 영역만 숨김 처리된다.
6. `main.tscn` 단일 `WorldEnvironment` 유지, `ScreenTransition`(`layer = 120`) 전환 5종 정상 동작, 기존 `user://save.json` 불러오기/저장 하위 호환 유지.
7. `python3 tools/validate_localization.py` 실행 시 exit code `0`으로 통과한다.

### Antigravity 필수 후속 작업
- 구현 완료 후 반드시 `res://docs/SPEC_07_8_LOG.md`에 실제 변경 파일, 구현 세부사항, 테스트 결과를 기록한다.
- `res://docs/PROJECT_CONTEXT.md`를 업데이트하여 `LocalizationManager`, `DialogManager`, `DialogUI`, `res://data/localization/`, `res://data/dialogs/`, `res://tools/validate_localization.py`를 최신 프로젝트 구조에 반영한다.
