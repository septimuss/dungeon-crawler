# SPEC-07.8 구현 로그 (로컬라이제이션 CSV 및 하이브리드 대사 시스템)

- **작성일**: 2026-12-04
- **기준 스펙**: `docs/SPEC_07_8_Localization_Dialog.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `rendering/viewport/hdr_2d = true`)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://data/localization/ui_strings.csv` | 신규 | UI·전투·탐색·스킬·적·NPC 이름/설명 번역 테이블 (`keys,ko,en`, 97개 키) |
| `res://data/localization/dialog_strings.csv` | 신규 | 대사 본문·선택지 번역 테이블 (`keys,ko,en`, 6개 키) |
| `res://data/dialogs/sample_floor1_guide.json` | 신규 | 1층 검증용 샘플 대사 스크립트 (`start` → `ask_help` 선택지 분기 → `explain_controls`/`farewell`, `set_flag: met_floor1_guide`) |
| `res://scripts/localization_manager.gd` | 신규 | `LocalizationManager` Autoload (`TranslationServer` 래핑, 네임드 플레이스홀더 `t(key, params)`, `\\n` 정규화, `cycle_locale()`, `locale_changed` 시그널, `user://settings.json` 병합 저장·복원) |
| `res://scripts/dialog_manager.gd` | 신규 | `DialogManager`: JSON 대사 로더, 노드/선택지 상태 머신(`condition_flag` 지원), 액션 실행기(`set_flag`, `give_gold`, `start_encounter`, 미정의 액션 안전 경고) |
| `res://scripts/ui/dialog_ui.gd` | 신규 | `DialogUI` (`CanvasLayer layer = 50`): 화자 이름표, 초상화 3단계 안전 폴백(`_emotion` → `_standing` → `_face` → 숨김, `LINEAR_WITH_MIPMAPS`), `RichTextLabel` BBCode 타이핑(초당 45자), 선택지 패널(`▶ ` 강조), 실시간 `locale_changed` 갱신, `is_transitioning` 입력 차단, 통일 조작계(`Enter` 확인 / 선택지 중 `Space` 확정 금지) |
| `res://scenes/ui/dialog_ui.tscn` | 신규 | `DialogUI` 전용 `CanvasLayer (layer = 50)` 씬 |
| `res://tools/validate_localization.py` | 신규 | Python 3 표준 라이브러리 전용 CSV/JSON 검증 스크립트 (컬럼/빈 키, 중복 키, 번역 누락, BBCode 짝·Unity 태그 금지, 플레이스홀더 일치, JSON 키/노드 참조 무결성 검사) |
| `res://project.godot` | 수정 | `LocalizationManager` Autoload 등록 및 `[internationalization]`에 `.ko.translation` / `.en.translation` 4종 등록 (`Space` 분리 유지) |
| `res://scenes/main.tscn` | 수정 | `DialogManager`, `DialogUI (layer = 50)` 배치 및 `GameState`/`PartyManager`/`CombatManager`/`MessageLogUI`/`EventManager` 참조 연결 (단일 `WorldEnvironment` 유지) |
| `res://scripts/event_manager.gd` | 수정 | `type: "dialog"` 분기 및 `DialogManager` 연동(`Mode.EVENT` 전환 → `dialog_finished` 대기 → `once` 마킹 및 `Mode.EXPLORE` 복귀, `is_transitioning` 가드 유지), 메시지·계단·귀환 로그 `LocalizationManager.t()` 전환 |
| `res://scripts/map_data.gd` | 수정 | 층 이름(`NAME_FLOOR_1~3`) 번역 연동 및 1층 시작 인근 `Vector2i(2, 1)`에 `sample_floor1_guide` 대사 이벤트(`on_enter`, `once: true`) 배치 (기존 알림 이벤트는 `Vector2i(5, 1)`로 이동) |
| `res://scripts/player_controller.gd` | 수정 | 층 입장/문 통과 메시지 `LocalizationManager.t()` 전환 |
| `res://scripts/town/town_ui.gd` | 수정 | 전체 UI 텍스트 `LocalizationManager.t()` 마이그레이션, `[언어: 한국어]` / `[Language: English]` 순환 버튼 추가, `locale_changed` 구독 및 `is_transitioning` 가드 유지 |
| `res://scripts/combat/combat_ui.gd` | 수정 | 커맨드 5종, 조우 배너, 스킬명·설명·MP 부족 문구 `LocalizationManager.t()` 전환 및 `locale_changed` 실시간 갱신 |
| `res://scripts/combat/combat_manager.gd` | 수정 | `EnemyInstance.display_name` 실시간 로케일 번역 프로퍼티화, 기본 행동명 및 전투 로그 전체를 네임드 플레이스홀더 스트링 키로 전환 |
| `res://resources/enemies/slime.tres`, `goblin.tres` | 수정 | `display_name`에 `NAME_SLIME`, `NAME_GOBLIN` 키 적용 |
| `res://resources/skills/power_strike.tres`, `fireball.tres`, `heal.tres`, `party_heal.tres` | 수정 | `display_name`, `description`에 `SKILL_*_NAME`, `SKILL_*_DESC` 키 적용 |

---

## 2. 핵심 구현 세부사항

- **레이어 계층 정합성**:
  - `VfxCanvasLayer` (`layer = 2` ≤ `background_canvas_max_layer = 2`): 전투 HDR Glow 적용
  - `CombatHudLayer` (`layer = 10`): 전투 텍스트 HUD (Glow 비영향)
  - `DialogUI` (`layer = 50`): 대사창·초상화·선택지 (Glow 비영향, `ScreenTransition` 하단)
  - `ScreenTransition` (`layer = 120`): 최상위 다이아몬드 화면 전환
- **세이브/설정 분리**:
  - 언어 설정은 `user://settings.json`에 별도 저장(기존 키 병합 보존)하여 세이브 초기화(Reset) 시에도 언어 설정이 유지되며, `user://save.json` 스키마(`GameState.to_dict()`/`from_dict()`)는 100% 하위 호환된다.
- **초상화 안전 폴백 및 고해상도 유지**:
  - `DialogUI` 초상화는 `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`를 사용하며, `<speaker_id>_<emotion>.png` → `<speaker_id>_standing.png` → `<speaker_id>_face.png` 순으로 탐색하고 모두 없으면 `visible = false`로 에러 없이 숨김 처리한다.
- **`start_encounter` 액션 연동**:
  - 대사 종료 시 `start_encounter`가 예약된 경우 `dialog_finished` 발행 직전에 `CombatManager.start_combat()`을 실행하여 `EventManager`가 `Mode.EXPLORE`로 덮어쓰지 않고 자연스럽게 `ENCOUNTER_INTRO` → `&"dungeon_to_combat"` 전환으로 이어지도록 설계했다.

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **로컬라이제이션 자동 검증 (`python tools/validate_localization.py`)**:
  - `OK: Checked 103 string keys and 1 dialog files.` (exit code `0`)
- **Godot CSV 임포트 및 씬 로드 (`--headless --import` / `--quit-after 5`)**:
  - `ui_strings.csv`, `dialog_strings.csv` → `.ko.translation` / `.en.translation` 4종 정상 생성 및 로드, 콘솔 에러/경고 0건.
- **SPEC-07.8 자동화 검증 (`--headless`)**: **78 / 78 항목 통과 (0 failed)**
  1. `LocalizationManager` 기본 `ko` 로드, `ko`↔`en` 번역·네임드 플레이스홀더·`\\n` 정규화·미등록 키 폴백·미지원 로케일 방어·`user://settings.json` 영구 저장/복원 및 추가 키 보존 검증.
  2. `TownUI` 한글/영문 즉시 전환 및 `is_transitioning` 중 언어 버튼 차단 검증.
  3. 전투(`ENCOUNTER_INTRO`, `INPUT_PHASE`, `BATTLE LOG`) 영문/한글 적 이름(`Slime`/`슬라임`, `Goblin`/`고블린`), 커맨드, 스킬명/설명, 1줄 배틀 로그 및 전투 중 실시간 로케일 전환 검증.
  4. `sample_floor1_guide` 대사 이벤트(`Vector2i(2, 1)`): `Mode.EVENT` 전환, `DialogUI` (`layer = 50`) 표시, 미존재 초상화(`npc_guide`) 안전 숨김, 실존 초상화(`fighter_1`) 폴백·`LINEAR_WITH_MIPMAPS`, 대사 중 실시간 로케일 전환, 타이핑 스킵(`Space`/`Enter`), 선택지 이동(`W`/`S`), **선택지 중 `Space` 확정 금지**, `is_transitioning` 입력 차단, `set_flag` (`met_floor1_guide`) + `once` 이벤트 기록, `Mode.EXPLORE` 복귀, `give_gold` 및 미정의 액션 무중단 통과 검증.
  5. 회귀 검증: 단일 `WorldEnvironment` 유지, `ScreenTransition` (`town_to_dungeon`) 정상 동작, `SaveManager` 저장/로드(`met_floor1_guide` 보존), `Space` 키와 `ui_accept` 분리 유지 검증.
- **Forward+ D3D12 실렌더링 스모크 테스트 (`NVIDIA GeForce RTX 2060`)**:
  - `main.tscn` 기동 및 렌더링 에러·경고 0건 확인.
