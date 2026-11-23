# SPEC-04 구현 로그 (마을 허브, 여관·레벨업, 골드 및 JSON 저장/불러오기)

- **작성일**: 2026-11-23
- **기준 스펙**: `docs/spec_04_town_and_save.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/character_data.gd` | 수정 | 누적 경험치 기준 `get_required_exp_for_next_level()`, `can_level_up()`, 고정 수치 `apply_level_up()` 및 `to_dict()` / `from_dict()` 직렬화 추가 |
| `res://scripts/data/enemy_data.gd` | 수정 | `@export var gold_reward: int = 10` 필드 추가 |
| `res://resources/enemies/slime.tres` | 수정 | `gold_reward = 12` 설정 |
| `res://resources/enemies/goblin.tres` | 수정 | `gold_reward = 22` 설정 |
| `res://scripts/party_manager.gd` | 수정 | 공용 `gold: int = 100`, `add_gold()`, `spend_gold()`, `heal_alive_members()` / `revive_dead_members()` 분리, `try_level_up_all()`, `to_dict()` / `from_dict()` 구현 |
| `res://scripts/save_manager.gd` | 신규 | `user://save.json` 기반 `save_game()`, `load_game()`, `delete_save()`, `has_save_file()` 및 버전·손상 JSON 방어 로직 구현 |
| `res://scripts/town/town_ui.gd` | 신규 | 마을 허브 UI (`"트레보르의 마을"`): 6인 파티 카드, 보유 골드/세이브 상태, `[던전으로 출발]`, `[여관 숙박]`, `[저장하기]`, `[불러오기]`, `[새 게임 (초기화)]` |
| `res://scripts/game_state.gd` | 수정 | 초기 모드를 `Mode.TOWN`으로 변경, `reset_progress()` 및 `explored_tiles` / `triggered_events` 직렬화(`to_dict` / `from_dict`) 추가 |
| `res://scripts/map_data.gd` | 수정 | B1F `(1, 1)`에 지상 귀환 계단 이벤트(`b1f_town_exit_01`, `type: "town_exit"`, `trigger: "on_interact"`, `once: false`) 추가 |
| `res://scripts/dungeon_builder.gd` | 수정 | `town_exit` 타일(B1F `(1, 1)`)에 상승 계단 3D 표식(`StairsUpMesh`) 배치 |
| `res://scripts/automap_ui.gd` | 수정 | `town_exit` 상승 계단 색상 표기, `Mode.TOWN`일 때 오토맵 자동 숨김 및 `M` 키 입력 차단 |
| `res://scripts/event_manager.gd` | 수정 | `"town_exit"` 핸들러 구현 (로그 출력 후 `GameState.Mode.TOWN` 전환) |
| `res://scripts/combat/combat_manager.gd` | 수정 | 전투 승리 시 `gold_reward` 합계 지급 추가, 파티 전멸 시 B1F 대신 마을(`Mode.TOWN`)로 이송하도록 변경 |
| `res://scripts/player_controller.gd` | 수정 | `enter_dungeon(floor_id)` 메서드 추가, `Mode.TOWN`일 때 `StatusLabel`·`MessageLogUI` 자동 숨김 처리 |
| `res://scenes/main.tscn` | 수정 | `SaveManager`, `DebugHUD/TownUI` 노드 배치 및 참조 연결 |
| `res://docs/SPEC_04_LOG.md` | 신규 | 구현 요약, 레벨업 공식/고정 성장치, `save.json` 스키마, 테스트 절차 기록 |

---

## 2. 레벨업 공식 및 고정 스탯 성장치

전투 종료 시에는 경험치(`exp`)만 누적되며, **마을 여관 숙박 시** `PartyManager.try_level_up_all()`이 실행되어 조건을 충족한 캐릭터가 레벨업합니다(누적 EXP가 충분하면 다중 레벨업 지원).

- **다음 레벨 필요 누적 EXP (`CharacterData.get_required_exp_for_next_level`)**:
  - 공식: `level * (level + 1) * 50`
  - 예시: Lv1 → Lv2: `100 EXP`, Lv2 → Lv3: `300 EXP`, Lv3 → Lv4: `600 EXP`
- **레벨당 고정 상승치 (`CharacterData.apply_level_up`)**:
  - `level += 1`
  - `mhp += 6` (및 `chp = mhp` 전액 회복)
  - `atk += 2`
  - `dex += 1`
- **여관 숙박 규칙 (`TownUI.inn_cost = 30`)**:
  - 기본 비용 `30 GOLD`로 `heal_alive_members()` → `revive_dead_members()` → `try_level_up_all()`을 순차 수행합니다.
  - 추후 사원(Temple) 시설 분리를 대비해 생존자 회복과 사망자 부활 메서드가 분리되어 있습니다.
  - **소프트락 방지**: 파티 전원이 사망(`is_wiped_out()`)하고 보유 골드가 `30 GOLD` 미만이면 **무료 긴급 치료(`0 GOLD`)**로 회복·부활할 수 있습니다.

---

## 3. 세이브 파일 스키마 (`user://save.json`)

```json
{
	"version": 1,
	"gold": 116,
	"party": [
		{
			"id": "fighter_1",
			"display_name": "전사1",
			"level": 2,
			"exp": 120,
			"mhp": 48,
			"chp": 48,
			"atk": 12,
			"dex": 10
		}
	],
	"explored_tiles": {
		"1": [[1, 1], [2, 1], [3, 1]],
		"2": [[5, 3], [5, 4]]
	},
	"triggered_events": [
		"b1f_enter_notice_01"
	]
}
```

- `version`이 `1`과 다르거나 JSON 문법/필수 필드가 손상된 경우 `SaveManager.load_game()`이 크래시 없이 경고 로그 후 `false`를 반환하며 기존 게임 상태를 보존합니다.

---

## 4. 테스트 절차

1. **마을 시작 및 출발/귀환 확인**:
   - Godot에서 `F5` 실행 시 **트레보르의 마을** 화면이 열리고 초기 6인 파티와 `보유 골드: 100 GOLD`가 표시됩니다(던전 HUD·오토맵·메시지 로그 숨김).
   - `[던전으로 출발]`을 클릭하면 `B1F (1, 1) DIR: E`로 진입합니다.
   - `(1, 1)` 자리에서 바로 `E` 또는 `Space`를 누르면 상승 계단(`town_exit`)을 통해 마을로 복귀합니다.
2. **전투 보상(EXP + GOLD) 및 여관 회복/부활/레벨업 확인**:
   - B1F `(1, 1)`에서 남쪽 1칸 이동한 `(1, 2)`에서 `E`/`Space`로 고정 조우 전투(`슬라임·고블린·슬라임`, 총 `46 GOLD` / `75 EXP`)를 승리합니다.
   - 마을로 돌아와 `[여관 숙박 (30 GOLD)]`을 누르면 골드 차감 후 HP 회복·사망자 부활 및 누적 EXP가 `100` 이상인 캐릭터의 레벨업 결과가 안내창에 표시됩니다.
3. **전멸 이송 및 무료 긴급 치료 확인**:
   - 파티가 전투에서 전멸하면 `"파티가 전멸했습니다! 구조대에 의해 마을로 이송됩니다."` 로그 후 마을로 전환됩니다.
   - 전멸 상태에서는 `[던전으로 출발]`이 차단되며, 골드가 부족해도 `[여관 숙박 (무료 긴급 치료)]`으로 0 GOLD 회복·부활 후 다시 출발할 수 있습니다.
4. **저장 / 불러오기 / 새 게임 초기화 확인**:
   - 마을에서 `[저장하기]`를 누른 뒤 게임을 재실행하거나 `[새 게임 (초기화)]` 후 `[불러오기]`를 클릭하면 골드, 파티원 레벨·EXP·HP·스탯, 층별 오토맵 탐험 타일, 1회성 이벤트 완료 기록이 모두 복원됩니다.

---

## 5. 검증 결과 (`Godot v4.7.2-stable` headless)
- `--import` 및 `main.tscn` 로드 에러·경고 없음, 전체 12개 전역 클래스 정상 등록 확인.
- 마을 초기 진입 및 던전 UI/입력 격리, `[던전으로 출발]` ↔ B1F `(1, 1)` `town_exit` 왕복, 전투 승리 시 `46 GOLD` + EXP 지급(전투 중 미레벨업), 여관 숙박(회복·부활·Lv1→Lv3 다중 고정 레벨업), 전멸 시 마을 이송 및 0 GOLD 무료 긴급 치료, `save.json` 저장·초기화·불러오기(다층 오토맵·1회성 이벤트 포함) 및 손상/구버전 JSON 방어 테스트(총 41개 항목)를 모두 통과했습니다.
