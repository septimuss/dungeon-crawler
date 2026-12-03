# SPEC-07 구현 로그 (데이터 주도 스킬·마법 시스템 및 MP 도입)

- **작성일**: 2026-12-02
- **기준 스펙**: `docs/SPEC_07_Skill_System.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://scripts/data/skill_data.gd` | 신규 | `SkillData` 리소스 클래스 (`EffectType: DAMAGE / HEAL`, `TargetType: ENEMY_SINGLE / ENEMY_ALL / ALLY_SINGLE / ALLY_ALL`, `id`, `display_name`, `mp_cost`, `power`, `description`) |
| `res://resources/skills/power_strike.tres` | 신규 | `강타` (`mp_cost = 3`, `DAMAGE`, `ENEMY_SINGLE`, `power = 18`) |
| `res://resources/skills/fireball.tres` | 신규 | `파이어볼` (`mp_cost = 5`, `DAMAGE`, `ENEMY_ALL`, `power = 14`) |
| `res://resources/skills/heal.tres` | 신규 | `치유` (`mp_cost = 4`, `HEAL`, `ALLY_SINGLE`, `power = 20`) |
| `res://resources/skills/party_heal.tres` | 신규 | `전체 치유` (`mp_cost = 8`, `HEAL`, `ALLY_ALL`, `power = 14`) |
| `res://scripts/data/character_data.gd` | 수정 | `mmp`, `cmp`, `skills: Array[SkillData]` 추가, `has_mp()` / `spend_mp()` / `heal_hp()` / `has_skills()` / `heal_full()`(HP+MP) 구현, 레벨업 시 `mmp > 0`이면 `mmp += 3` 및 `cmp = mmp` 적용, `to_dict()` / `from_dict()` 세이브 직렬화 및 기존 `save.json`(MP·스킬 키 없음) 하위 호환 복원 구현 |
| `res://scripts/party_manager.gd` | 수정 | 초기 6인 파티 기본 MP 및 `.tres` 스킬 배정(`전사1/전사2/도적`: MP 6 + `강타`, `성기사`: MP 10 + `강타/치유`, `마법사`: MP 16 + `파이어볼`, `승려`: MP 16 + `치유/전체 치유`), 여관 회복(`heal_alive_members`)·부활 시 MP 완전 복원, 레벨업 결과에 `mmp_gain` 포함 |
| `res://scripts/combat/combat_manager.gd` | 수정 | `ActionType.SKILL` 및 `ally_healed` 시그널 추가, `submit_command()`에 선택적 `skill_data: SkillData` 파라미터 추가, 실행 시점 MP 확인(`"MP 부족"` 스킵)·차감 및 `match skill.effect_type:`(`DAMAGE` 단일 자동 타겟 전환/전체, `HEAL` 생존 아군 단일/전체) 실행과 좌상단 간략 배틀 로그 출력 구현 |
| `res://scripts/combat/combat_ui.gd` | 수정 | 좌측 커맨드 스택에 `[스킬]` 추가(스킬 미보유 시 비활성), 스킬 선택 서브 메뉴(`SKILL_SELECT`: `MP: CMP/MMP` + `스킬명 (MP X)` + MP 부족 비활성 + 설명), `InputSubMode` 기반 타겟팅 분기(`ENEMY_SINGLE` / `ALLY_SINGLE` 하단 파티 바 강조 테두리+`▼`+우상단 아군 이름 / `ENEMY_ALL`·`ALLY_ALL` 즉시 확정), 아군 회복 초록 플래시 피드백 구현 |
| `res://scripts/town/town_ui.gd` | 수정 | 마을 6인 파티 카드에 `MP: CMP / MMP` 표기 추가 및 여관 레벨업 안내에 `MMP +3` 반영 |
| `res://docs/SPEC_07_LOG.md` | 신규 | 구현 요약, 새 스킬 `.tres` 제작 가이드 및 검증 결과 기록 |

---

## 2. 새 스킬 `.tres` 제작 및 배정 가이드

코드 수정 없이 Godot 인스펙터 또는 `.tres` 파일 추가만으로 새 공격/회복 스킬을 확장할 수 있습니다.

### 2.1 Godot 에디터에서 추가하기
1. 파일시스템 독에서 `res://resources/skills/` 폴더 우클릭 → **새 리소스(New Resource)** → **`SkillData`** 선택.
2. 파일명(예: `ice_lance.tres`)을 입력하고 저장합니다.
3. 인스펙터에서 각 필드를 설정합니다:
   - `Id`: 고유 문자열 ID (예: `"ice_lance"`, 파일명과 동일하게 맞추면 직렬화·조회가 가장 빠름)
   - `Display Name`: UI 및 배틀 로그에 표시될 스킬명 (예: `"아이스 랜스"`)
   - `Mp Cost`: 소모 MP (예: `4`)
   - `Effect Type`: `DAMAGE` (`0`) 또는 `HEAL` (`1`)
   - `Target Type`:
     - `ENEMY_SINGLE` (`0`): 적 단일 선택 (실행 시 대상 사망 시 생존 적 자동 전환)
     - `ENEMY_ALL` (`1`): 적 전체 (개별 타겟 선택 없이 즉시 확정)
     - `ALLY_SINGLE` (`2`): 생존 아군 단일 선택 (하단 파티 바에서 `←`/`→` 선택)
     - `ALLY_ALL` (`3`): 생존 아군 전체 (개별 타겟 선택 없이 즉시 확정)
   - `Power`: 확정 피해량 또는 회복량
   - `Description`: 스킬 선택 메뉴 하단에 표시될 한 줄 설명

### 2.2 텍스트 `.tres` 예시 (`res://resources/skills/ice_lance.tres`)
```ini
[gd_resource type="Resource" script_class="SkillData" load_steps=2 format=3]

[ext_resource type="Script" path="res://scripts/data/skill_data.gd" id="1_skill_data"]

[resource]
script = ExtResource("1_skill_data")
id = "ice_lance"
display_name = "아이스 랜스"
mp_cost = 4
effect_type = 0
target_type = 0
power = 22
description = "적 1체에게 얼음 창을 날려 22의 피해를 입힌다."
```

### 2.3 캐릭터에 스킬 배정하기
- 초기 파티 배정: `res://scripts/party_manager.gd`의 `init_default_party()` 스킬 ID 배열에 새 `id`를 추가합니다(필요 시 `CharacterData.DEFAULT_MEMBER_SKILL_IDS`에도 동기화).
- 런타임/인스펙터 배정: `CharacterData.skills` 배열에 해당 `.tres`를 추가하면 전투 `[스킬]` 메뉴에 즉시 반영됩니다.

---

## 3. 검증 결과 (`Godot v4.7.2-stable`)

- **SPEC-07 자동화 검증 (`--headless`)**: **56 / 56 항목 통과 (0 failed)**
  1. 4종 스킬 `.tres`(`강타`, `파이어볼`, `치유`, `전체 치유`) 속성 및 초기 6인 파티 MP·스킬 배정 확인.
  2. 마을 파티 카드 `MP: CMP / MMP` 표기, 여관 숙박 시 HP가 가득 차 있어도 MP 완전 복원(`cmp = mmp`), 부활 시 MP 복원 및 레벨업 시 `mmp += 3` / `cmp = mmp` 반영 확인.
  3. 전투 `[스킬]` 미보유 시 비활성, `SKILL_SELECT` 남은 MP 및 MP 부족 스킬 비활성, `Space` 취소 복귀 확인.
  4. `ENEMY_SINGLE` / `ALLY_SINGLE`(사망 아군 자동 스킵, 하단 강조 테두리+`▼`+우상단 이름) / `ENEMY_ALL` / `ALLY_ALL`(즉시 확정) 타겟팅 분기 확인.
  5. 실행 단계 4종 스킬 MP 차감·피해/회복 적용(`ally_healed` 시그널, 사망 아군 회복 제외), `강타` 자동 타겟 전환, 실행 시점 `"MP 부족"` 스킵 및 좌상단 간략 배틀 로그(`18 데미지` / `전원 14 데미지` / `전사1 20 회복` / `전원 14 회복`) 확인.
  6. 신규 `save.json` MP·스킬 저장/불러오기 및 기존 구버전 `save.json`(`mmp`/`cmp`/`skill_ids` 누락) 하위 호환 복원 확인.
- **SPEC-06.1 회귀 검증 (`--headless`)**: **22 / 22 항목 통과 (0 failed)**
- **실렌더링 시각 확인 (Forward+ D3D12)**: 마을 MP 카드, 성기사 스킬 선택 서브 메뉴(`MP: 10 / 10` + 스탠딩), 아군 단일 타겟 선택(초록 테두리+`▼`+우상단 이름), 파이어볼 좌상단 간략 배틀 로그 캡처 확인 완료.
