# SPEC-14: 캐릭터/몬스터 검정 배경 투명화 및 오디오(BGM·SFX·볼륨 설정) 시스템

본 문서는 `dungeon-crawler-spec` 프로젝트의 **SPEC-14**(캐릭터/몬스터 에셋 투명화 마이너 수정 및 독립 오디오 도메인 신설)을 위한 상세 구현 명세서입니다.

---

## 1. 범위, 전제 조건 및 비목표 (Non-Goals)

### 1.1 구현 범위
1. **마이너 수정 — 캐릭터/몬스터 검정 배경 투명 처리**
   - `res://assets/characters/` 및 `res://assets/monsters/` 에셋에 대해 VFX와 동일한 방식의 검정 배경 투명화(Black-Key Alpha) 셰이더를 적용한다.
   - 이미 알파 채널이 존재하는 투명 PNG는 기존 투명도를 그대로 유지한다.
2. **오디오 도메인 신설 (BGM / SFX / 볼륨 설정)**
   - **BGM**: 마을별·던전 층별로 BGM ID를 지정할 수 있으며 자동 반복(Loop) 재생한다.
   - **전투 SFX**: 스킬(`skills.json`), 스펠(`spells.json`), 일반 공격(`items.json`, `monsters_combat.json`) 모두 **발동 SFX**와 **피격 SFX**를 분리한다. 회피 또는 `0 HIT / MISS` 판정 시 피격 SFX는 출력하지 않는다.
   - **설정 UI 및 세이브**: `마을 > 설정` 화면에 **BGM 볼륨**과 **SFX 볼륨(0~10, 10단계)** 조절 항목을 추가하고 `user://save.json`에 저장한다.

### 1.2 아키텍처 전제 조건
- **Autoload 정책 준수**: `LocalizationManager`를 유일한 Autoload로 유지한다. `AudioManager`는 Autoload로 등록하지 않고 `res://scenes/main.tscn`의 직속 노드로 배치한다.
- **데이터 주도 원칙**: 오디오 매핑 테이블은 `res://data/master/audio.json`으로 관리하며, 모든 오디오 리소스 로딩은 `AssetRegistry`를 통해 안전하게 폴백(파일 부재 시 무음, 크래시 금지)한다.
- **UI 표준 준수**: `1280 × 720` 고정 레이아웃, `MenuStyleHelper` (`▶`), `Enter`(확인) / `Space`(취소), `GameState.is_transitioning` 입력 차단 규칙을 준수한다.

### 1.3 비목표 (Non-Goals)
- 3D 공간 음향(`AudioStreamPlayer3D`), 발소리(Footstep), UI 클릭음 전체 일괄 적용, 보이스(Voice) 시스템은 본 스펙 범위에서 제외한다.
- 픽셀 아트 필터(`use_pixel_filter = true`)는 도입하지 않는다.

---

## 2. 파일 변경 목록

| 경로 | 구분 | 역할 |
| :--- | :---: | :--- |
| `res://vfx/shaders/sprite_black_key.gdshader` | 신규 | 캐릭터/몬스터 전용 검정 배경 투명화 셰이더 (HDR Glow·Additive 없음) |
| `res://data/master/audio.json` | 신규 | BGM/SFX ID-경로 매핑 및 전역 기본값(`default_attack_*`) 정의 |
| `res://default_bus_layout.tres` | 신규/수정 | `Master`, `BGM`, `SFX` 오디오 버스 레이아웃 정의 |
| `res://scripts/systems/audio_config.gd` | 신규 | 순수 `RefCounted` — 볼륨 단계(0~10)↔dB 변환, SFX/BGM ID 해석 및 MISS 억제 판정 로직 |
| `res://scripts/audio_manager.gd` | 신규 | `main.tscn` 노드 — BGM 루프/크로스페이드 재생, SFX 풀 재생, 버스 볼륨 적용 |
| `res://scenes/main.tscn` | 수정 | `AudioManager` 노드 추가 및 `TownUI`·`CombatManager`·`SaveManager` 연결 |
| `res://scripts/core/data_db.gd` | 수정 | `audio.json` 로드 및 `validate_all()` 오디오 ID 검증 추가 |
| `res://scripts/core/asset_registry.gd` | 수정 | `load_audio_stream(path)` 안전 폴백 로더 추가 |
| `res://scripts/map_data.gd` | 수정 | 층별 `bgm_id` 필드 추가 |
| `res://data/master/skills.json` | 수정 | 선택 필드 `cast_sfx_id`, `hit_sfx_id` 지원 |
| `res://data/master/spells.json` | 수정 | 선택 필드 `cast_sfx_id`, `hit_sfx_id` 지원 |
| `res://data/master/items.json` | 수정 | 무기 선택 필드 `attack_vfx_id`, `attack_cast_sfx_id`, `attack_hit_sfx_id` 지원 |
| `res://data/master/monsters_combat.json` | 수정 | 몬스터 선택 필드 `attack_vfx_id`, `attack_cast_sfx_id`, `attack_hit_sfx_id` 지원 |
| `res://scripts/ui/standing_portrait_ui.gd` | 수정 | `sprite_black_key.gdshader` 머티리얼 적용 |
| `res://scripts/ui/party_bar_ui.gd` | 수정 | 페이스 포트레이트에 `sprite_black_key.gdshader` 적용 |
| `res://scripts/ui/dialog_ui.gd` | 수정 | 대화 포트레이트에 `sprite_black_key.gdshader` 적용 |
| `res://scripts/combat/combat_ui.gd` | 수정 | 몬스터 스프라이트에 `sprite_black_key.gdshader` 적용 |
| `res://scripts/combat/combat_manager.gd` | 수정 | 발동/피격 SFX 트리거 및 MISS/회피 시 피격 SFX 차단 연동 |
| `res://scripts/town/town_ui.gd` | 수정 | `설정` 메뉴에 BGM/SFX 10단계 볼륨 UI 추가 및 마을 진입 시 BGM 재생 |
| `res://scripts/save_manager.gd` | 수정 | `user://save.json` v2에 `audio_settings` 저장/로드 (구버전 세이브 하위 호환) |
| `res://data/localization/ui_strings.csv` | 수정 | 볼륨 설정 UI 로컬라이제이션 키 추가 (`ko`, `en`) |
| `res://scripts/tests/test_runner.gd` | 수정 | SPEC-14 헤드리스 단위 테스트 추가 |

---

## 3. 마이너 수정: 캐릭터/몬스터 검정 배경 투명 처리

### 3.1 셰이더 사양 (`res://vfx/shaders/sprite_black_key.gdshader`)
- `canvas_item` 셰이더로 작성하며 `CanvasItemMaterial`과 혼용하지 않는다.
- **알파 처리 규칙**:
  - `uniform bool enable_black_key = true;`
  - `uniform float black_threshold : hint_range(0.0, 0.25) = 0.05;`
  - `uniform float black_softness : hint_range(0.001, 0.2) = 0.04;`
  - 픽셀의 휘도 또는 최대 채널값 `max(tex.r, max(tex.g, tex.b))`를 기준으로 `smoothstep(black_threshold, black_threshold + black_softness, lum)`를 계산한다.
  - 최종 알파는 `tex.a * key_alpha`로 산출하여, 기존 투명 PNG의 알파 채널을 훼손하지 않는다.
  - `MODULATE`(`COLOR`)와 정상 합성되어 피격 플래시·사망 페이드 연출이 그대로 동작해야 한다.

### 3.2 적용 대상
- `res://assets/characters/` 및 `res://assets/monsters/` 텍스처를 표시하는 모든 `TextureRect` / `Sprite2D`:
  - `StandingPortraitUI` (전투·마을·캠프 공용)
  - `PartyBarUI` (하단 6인 페이스 포트레이트)
  - `DialogUI` (대화창 캐릭터 포트레이트)
  - `CombatUI` (전투 화면 몬스터 스프라이트)

---

## 4. 사운드 시스템 설계

### 4.1 데이터 스키마 (`res://data/master/audio.json`)
```json
{
  "defaults": {
    "town_bgm_id": "bgm_town_default",
    "battle_bgm_id": "bgm_battle_default",
    "attack_vfx_id": "vfx_slash",
    "attack_cast_sfx_id": "sfx_attack_swing",
    "attack_hit_sfx_id": "sfx_attack_hit"
  },
  "bgm": {
    "bgm_town_default": "res://assets/audio/bgm/town_default.ogg",
    "bgm_dungeon_crypt_f1": "res://assets/audio/bgm/crypt_f1.ogg",
    "bgm_dungeon_crypt_f2": "res://assets/audio/bgm/crypt_f2.ogg",
    "bgm_dungeon_forest_f3": "res://assets/audio/bgm/forest_f3.ogg",
    "bgm_battle_default": "res://assets/audio/bgm/battle_default.ogg"
  },
  "sfx": {
    "sfx_attack_swing": "res://assets/audio/sfx/attack_swing.wav",
    "sfx_attack_hit": "res://assets/audio/sfx/attack_hit.wav",
    "sfx_spell_cast": "res://assets/audio/sfx/spell_cast.wav",
    "sfx_fireball_hit": "res://assets/audio/sfx/fireball_hit.wav",
    "sfx_heal_hit": "res://assets/audio/sfx/heal_hit.wav"
  }
}
```
- `assets/audio/bgm/` 및 `assets/audio/sfx/`에 실제 파일이 아직 없더라도 `AssetRegistry.load_audio_stream()`이 `null`을 반환하고 `AudioManager`가 경고 1회 이하로 무음 처리해야 한다.

### 4.2 BGM 재생 및 자동 리피트 규칙
- **설정 위치**:
  - **마을**: `TownUI` 진입 시 마을 ID 기준 `bgm_id` (미지정 시 `defaults.town_bgm_id`).
  - **던전 층**: `map_data.gd`의 각 층 데이터에 `bgm_id` 필드를 추가하여 층 진입/이동 시 자동 전환.
  - **전투**: 전투 진입 시 `defaults.battle_bgm_id` (추후 몬스터/보스별 오버라이드 확장 가능 구조). 전투 종료 후 복귀 시 현재 던전 층 BGM으로 복원.
- **자동 리피트**:
  - `AudioStreamOggVorbis` / `AudioStreamMP3`의 `loop = true`를 기본으로 하되, 루프 플래그가 꺼진 파일(예: WAV)에 대비해 `AudioStreamPlayer.finished` 시그널에서도 현재 BGM이 활성 상태이면 재시작한다.
- **동일 트랙 유지**:
  - 현재 재생 중인 `current_bgm_id`와 요청된 `bgm_id`가 같고 재생 중이라면 곡을 처음부터 다시 재생하지 않는다.
- **트랙 전환**:
  - 다른 `bgm_id`로 변경 시 짧은 페이드(0.25~0.4초) 후 전환한다. `ScreenTransitionManager` 전환 중에도 안전하게 동작해야 한다.

### 4.3 스킬·스펠·일반 공격 SFX 분리 및 MISS 처리
- **SFX 리소스 해석 우선순위 (`AudioConfig` pure `RefCounted`)**:
  1. **스킬 (`skills.json`) / 스펠 (`spells.json`)**: 해당 엔트리의 `cast_sfx_id`, `hit_sfx_id` 사용 (없으면 생략).
  2. **아군 일반 공격**: `main_hand` 장착 무기(`items.json`)의 `attack_cast_sfx_id` / `attack_hit_sfx_id` → 없으면 `audio.json`의 `defaults.attack_cast_sfx_id` / `defaults.attack_hit_sfx_id`. (VFX도 동일하게 `attack_vfx_id` → `defaults.attack_vfx_id` 폴백).
  3. **몬스터 일반 공격**: `monsters_combat.json`의 `attack_cast_sfx_id` / `attack_hit_sfx_id` → 없으면 `defaults` 폴백.
- **재생 타이밍 및 MISS/회피 차단 규칙**:
  - **발동 SFX (`cast_sfx_id`)**: 공격·스킬·스펠 실행 시점에 무조건 1회 재생.
  - **피격 SFX (`hit_sfx_id`)**:
    - 단일 대상: 명중(`hits > 0` 또는 상태이상/회복/버프 적용 성공)일 때만 피격 VFX와 함께 1회 재생. **회피 또는 `0 HIT / MISS` 판정 시 절대 재생하지 않는다.**
    - 다단 히트(`hits > 1`): 피격 SFX는 1회 재생을 기본으로 한다(사운드 중첩 찢어짐 방지).
    - 광역/다중 대상: 대상 중 **1명 이상 명중/적용 성공**한 경우에만 피격 SFX를 1회 재생한다. 전원 회피/MISS 시 재생하지 않는다.
- **SFX 동시 재생**: `AudioManager` 내부에 `AudioStreamPlayer` 풀(최소 8개, `SFX` 버스 할당)을 두어 동시 출력 시 이전 효과음이 끊기지 않게 한다.

### 4.4 볼륨 단계(10단계) 및 버스 제어
- **단계 범위**: 정수 `0` ~ `10` (총 11개 상태: `0 = 음소거`, `1 ~ 10 = 10% ~ 100%`, 기본값 `8`).
- **dB 변환 공식 (`AudioConfig.step_to_db(step: int) -> float`)**:
  - `step <= 0`: 버스 음소거(`AudioServer.set_bus_mute(idx, true)`), `-80.0 dB` 반환.
  - `1 <= step <= 10`: 음소거 해제(`false`), `linear_to_db(clampf(float(step) / 10.0, 0.0, 1.0))` 적용.
- **버스 초기화**: `AudioManager._ready()`에서 `BGM`, `SFX` 버스가 `AudioServer`에 존재하지 않을 경우 런타임에 안전하게 생성하여 헤드리스 테스트나 레이아웃 누락 환경에서도 크래시하지 않도록 한다.

---

## 5. 마을 - 설정 UI 및 세이브 연동

### 5.1 `마을 > 설정` UI 사양 (`town_ui.gd`)
- 기존 `TownUI` 설정 패널(언어 전환 등)에 아래 2개 항목을 추가한다.
  - **BGM 볼륨**: `BGM 볼륨   ◀ ■■■■■■■■□□ 8/10 ▶`
  - **SFX 볼륨**: `SFX 볼륨   ◀ ■■■■■■■■□□ 8/10 ▶`
- **조작 규격 (통일 조작계 준수)**:
  - `W/S` 또는 `↑/↓`: 항목 이동 (`MenuStyleHelper` `▶` 포커스).
  - `A/D` 또는 `←/→`: 선택된 볼륨 항목 1단계 증감 (`0`~`10` 클램프).
    - 변경 즉시 `AudioManager`에 반영한다.
    - SFX 볼륨 조절 시 현재 볼륨을 체감할 수 있도록 테스트 SFX(`defaults.attack_hit_sfx_id` 등)를 1회 재생한다.
  - `Space`: 설정 화면 닫기 (변경 사항 유지).
  - `GameState.is_transitioning == true`일 때 모든 입력 무시.
- 모든 라벨에 `clip_text = true` 및 `TextServer.OVERRUN_TRIM_ELLIPSIS`를 적용하여 `ko`/`en` 전환 시 레이아웃 변동이 없도록 한다.

### 5.2 로컬라이제이션 키 (`res://data/localization/ui_strings.csv`)
| keys | ko | en |
| :--- | :--- | :--- |
| `UI_SETTINGS_BGM_VOLUME` | BGM 볼륨 | BGM Volume |
| `UI_SETTINGS_SFX_VOLUME` | SFX 볼륨 | SFX Volume |
| `UI_SETTINGS_VOLUME_MUTE` | 음소거 | Mute |

### 5.3 세이브 연동 (`res://scripts/save_manager.gd`)
- `user://save.json` (v2) 최상위에 `audio_settings` 객체를 추가한다:
  ```json
  "audio_settings": {
    "bgm_volume": 8,
    "sfx_volume": 8
  }
  ```
- **하위 호환성**: 구버전 `save.json`에 `audio_settings` 키가 없으면 기본값(`bgm_volume = 8`, `sfx_volume = 8`)으로 로드하며 크래시하지 않는다.
- 로드 완료 시 `AudioManager.apply_volumes(bgm_volume, sfx_volume)`를 즉시 호출한다.

---

## 6. 검증 기준 및 마감 지침

### 6.1 헤드리스 자동 테스트 (`res://scripts/tests/test_runner.gd`)
아래 테스트 스위트를 추가하고 기존 682 assertions 포함 전 항목 통과를 확인한다.
1. `AudioConfig.step_to_db()`: `0`(mute / `-80dB`), `5`(`linear_to_db(0.5)`), `10`(`0.0dB`), 범위 외 클램프 검증.
2. `AudioConfig` SFX 해석: 스킬/스펠 지정값, 무기 `attack_cast_sfx_id`/`attack_hit_sfx_id`, 몬스터 지정값, 미지정 시 `defaults` 폴백 검증.
3. MISS/회피 피격 SFX 차단: `hits == 0` 또는 `evaded == true`일 때 `should_play_hit_sfx()`가 `false` 반환, 다중 대상 중 1명 명중 시 `true`, 전원 MISS 시 `false` 검증.
4. `SaveManager` 직렬화/역직렬화: `audio_settings` 저장·복원 및 `audio_settings`가 누락된 구버전 세이브 딕셔너리 로드 시 기본값(`8, 8`) 복원 검증.
5. `DataDB.validate_all()`: `audio.json` 로드 및 스키마 검증 통과.

### 6.2 로컬라이제이션 검증
- `python tools/validate_localization.py` 실행 시 오류 0건.

### 6.3 Antigravity 작업 완료 필수 산출물
구현 및 테스트 통과 후 반드시 아래 두 문서를 갱신한다.
1. `res://docs/SPEC_14_LOG.md` 작성 (변경 파일, 테스트 결과 assertion 수, 검증 내역 기록).
2. `res://docs/PROJECT_CONTEXT.md`를 SPEC-14 기준으로 업데이트.