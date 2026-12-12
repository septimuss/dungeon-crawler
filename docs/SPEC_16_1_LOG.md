# SPEC-16.1 구현 로그 (루프란/갈레리아 스타일 초상화 우선 PartyBarUI & SPEC-06 순차 배틀 로그)

- **작성일**: 2026-12-11
- **기준 스펙**: `docs/spec_16_1_battle_log_and_galleria_partybar.md`
- **엔진 환경**: Godot 4.7.2 (GDScript, 정적 타이핑, Forward+ D3D12, `1280 × 720` 고정 뷰포트, `use_pixel_filter = false`)

---

## 1. 추가 및 수정 파일 목록

| 경로 | 구분 | 역할 및 변경 사항 |
| :--- | :---: | :--- |
| `res://assets/ui/common/party_card_frame.png` | 신규 | `188 × 124` 45° 모따기 얇은 오버레이 프레임(`#403E3C` + `#D0A215` 코너 틱 + 중앙 투명 + 하단 `#100F0F` 그라디언트 스크림) 임포트 완료 |
| `res://assets/ui/common/party_card_frame_focus.png` | 신규 | `188 × 124` 포커스/활성 턴 액터용 오버레이 프레임(`#D0A215` 골드 헤어라인 + 상단 코너 다이아몬드 + 중앙 투명 + 하단 스크림) 임포트 완료 |
| `res://assets/ui/common/party_card_empty.png` | 수정 | `188 × 124` 오목 빈 슬롯 프레임(`#100F0F @ 0.78`, `#343331` 모따기 보더, 중앙 속빈 다이아몬드 `◇`) 재임포트 완료 |
| `res://assets/ui/common/party_portrait_mask.png` | 수정 | `188 × 124` 풀블리드 45° 모따기 알파 클립 마스크(`CLIP_CHILDREN_ONLY`) 재임포트 완료 |
| `res://assets/ui/common/hp_bar_{track,fill_ok,fill_low}.png` | 수정 | `172 × 8` 슬림 수평 HP 바 트랙(`#282726`), 정상 게이지(`#879A39`), 위험 게이지(`#D14D41`) 3종 재임포트 완료 |
| `res://scripts/ui/ui_style_kit.gd` | 수정 | `ASSET_FILENAMES`에서 구 `party_active`를 `party_frame`(`party_card_frame.png`)·`party_frame_focus`(`party_card_frame_focus.png`)로 교체(고유 공용 UI PNG 총 **18종** 등록), `party_frame`/`party_frame_focus`용 Flexoki Dark 안전 폴백 스타일 추가 |
| `res://scripts/ui/party_bar_ui.gd` | 수정 | 좌측 마름모 카드(`196 × 112`)를 루프란/갈레리아 스타일 풀블리드 초상화 우선 카드(`188 × 124`, `1240 × 124` 내 6슬롯 × `12px` 간격 × 좌우 `26px` 중앙 정렬)로 전면 재구성: `PortraitMask`(`CLIP_CHILDREN_ONLY`) → `FacePortrait`(`KEEP_ASPECT_COVERED`) → `CardFrameOverlay`(`party_card_frame.png` / `party_card_frame_focus.png`) → 우측 정렬 현재 HP 숫자 단독(`HpValueLabel`, **캐릭터 이름 완전 제거**) → 하단 텍스트 없는 `172 × 8` `TextureProgressBar`(`HpBar`, `nine_patch_stretch = true`); `@export var portrait_rect` / `hp_value_rect` / `hp_bar_rect` 실시간 정렬 튜닝 노출; 사망 시 초상화 `Color(0.34, 0.34, 0.33, 1.0)` 감쇠·HP `0`(`#D14D41`), `EMPTY` 고정 6슬롯 및 `SPEC-15` `get_slot_control()`/`get_slot_frame()` 보존, PNG 부재 시 Flexoki Dark 폴백(`FallbackScrim`/`FallbackFrameBorder`/`HpFallbackBar`) 유지 |
| `res://scripts/combat/combat_log_formatter.gd` | 수정 | `SPEC-06` 4.4 규격 `format_lines(entry, translator) -> Array[String]` 및 Flexoki Dark 라인별 강조 색상을 포함한 `format_colored_lines()` 추가 (`actor_name` → `action_name` → `"{hits} HIT"`[`has_hit_roll == true`일 때만, `#DA702C`] → `result_text`[`#CECDC3` 기본 / `#879A39` 회복·부활·흡수 / `#4385BE` 도주 성공 / `#D14D41` 즉사] → `"{targets} 사망"`[`died_targets` 존재 시만, `#D14D41`]); `format_entry()`는 하위 호환을 위해 `"\n".join(format_lines(...))`로 위임 |
| `res://scripts/combat/combat_engine.gd` | 수정 | 물리/기습/스킬/주문/아이템/방어/장벽/숨기/장비해제/훔치기/도주 전 12개 행동 결과에 `log_lines: Array[String]` 추가 부착, `format_attack_log_lines()` 정적 헬퍼 추가 |
| `res://scripts/combat/combat_manager.gd` | 수정 | `format_attack_log_lines()` 위임 및 `_emit_sequential_action_log()` 코루틴 추가 — 모든 전투 행동(아군/적/스킬/주문/아이템/방어/숨기/기습/장비해제/훔치기/도주) 시작 시 `battle_log_cleared`로 이전 행동자 로그를 지운 뒤 `log_lines` 각 줄을 순차적으로 `battle_log_line` 송출(`log_line_delay` 준수, 헤드리스 0초), 탐험 메시지 로그에는 `" / "` 요약 유지, `SPEC-14` SFX 및 `SPEC-15` VFX 트리거 타이밍 무손실 보존 |
| `res://scripts/combat/combat_ui.gd` | 수정 | 좌상단 `BATTLE LOG` 패널(`460px` 폭, `panel_box_9slice.png` `TILE`) 높이를 최대 5줄 순차 출력에 맞춰 `offset_bottom = 200.0`으로 조정, `get_battle_log_line_labels()` 조회 헬퍼 추가, `_on_ally_damaged()` 플래시 종료 색상을 `Color.WHITE`로 정리하여 `PartyBarUI`의 사망 초상화 디밍(`DEAD_PORTRAIT_MODULATE`)과 빨간 `0` HP 라벨 이중 암전 방지 |
| `res://scripts/tests/test_runner.gd` | 수정 | `PartyManageUI`/`FixedUI`/`PartyBarUI` 테스트를 `188 × 124` 갈레리아 카드·이름 제거·`party_card_frame`/`focus`·`@export portrait_rect`/`hp_bar_rect`·사망 디밍·폴백·18종 UI PNG 기준으로 갱신하고, `SPEC-13.1`/`SPEC-16.1` 전투 로그 테스트를 `format_lines()`/`format_colored_lines()`·`CombatEngine.log_lines`·`CombatManager`/`CombatUI` 행동자별 `battle_log_cleared` + 순차 멀티라인 출력 기준으로 전면 갱신 → 총 **64개 스위트, 929개 자동 검증 통과** |
| `res://docs/PROJECT_CONTEXT.md` | 수정 | `SPEC-16.1` 갈레리아 스타일 `188 × 124` 초상화 우선 `PartyBarUI`(이름 미표시, 18종 공용 UI PNG) 및 `SPEC-06` 4.4 행동자별 클리어·순차 멀티라인 배틀 로그를 최신 기준선으로 반영 |

---

## 2. 핵심 구현 상세 및 설계 노트

- **초상화 셰이더 비부착 확인**: `sprite_black_key.gdshader`는 `SPEC-14`에서 롤백되어 프로젝트에 존재하지 않으므로 `PartyBarUI`의 `FacePortrait`는 `PortraitMask`(`CLIP_CHILDREN_ONLY`, `party_portrait_mask.png`) 내부의 표준 `TextureRect`(`EXPAND_IGNORE_SIZE`, `STRETCH_KEEP_ASPECT_COVERED`)로 구성해 셰이더 누락 오류 없이 가장자리까지 깨끗하게 클리핑된다.
- **인스펙터 아트 스왑 튜닝(`@export`)**: `PartyBarUI`에 `portrait_rect`, `hp_value_rect`, `hp_bar_rect` 3개 `Rect2` 프로퍼티를 노출하고 `HpBar`(`TextureProgressBar`)에 `nine_patch_stretch = true`를 적용해 기본 `172 × 8` 픽셀 1:1 출력과 인스펙터 임의 크기 튜닝을 모두 충족했다.
- **SPEC-16 및 기존 계약 무손실 보존**:
  - 최상위 전투 커맨드 6종(`공격 / 스킬 / 스펠 / 아이템 / 방어 / 도주`), `SKILL_SELECT`/`SPELL_SELECT` 독립 비활성화, `CombatInputActions`(`Space`/`R`/`T`), `MenuStyleHelper`, `StatPipPanel`, `ModalPopup`, `DialogUI`(`layer = 50`), `StandingPortraitUI` 레이어 순서, `LocalizationManager` 단일 Autoload, `SPEC-14` SFX 및 `SPEC-15` `VfxCanvasLayer`(`layer = 2`)·`get_slot_control()`/`get_slot_frame()` 좌표 조회 전부를 그대로 유지했다.

---

## 3. 검증 결과 (`Godot v4.7.2-stable` & `Python 3.13.7`)

- **헤드리스 리소스 임포트 (`godot --headless --path . --import`)**:
  - 신규/갱신 7종 PNG(`party_card_frame`, `party_card_frame_focus`, `party_card_empty`, `party_portrait_mask`, `hp_bar_{track,fill_ok,fill_low}`) 정상 임포트, 오류 0건 (exit code `0`)
- **로컬라이제이션 검증기 (`python tools/validate_localization.py`)**:
  - `OK: Checked 497 string keys across 7 CSV files, 1 dialog files, and 12 master files.` (exit code `0`)
- **메인 씬 헤드리스 부팅 점검 (`godot --headless --path . --quit-after 5`)**:
  - 스크립트 오류 0건, 정상 종료 (exit code `0`)
- **헤드리스 테스트 러너 (`godot --headless --path . --script res://scripts/tests/test_runner.gd`)**:
  - **929 / 929 항목 통과 (64개 스위트, 0 failed, 0 script errors, exit code `0`)**
  - 검증 범위:
    - 18종 공용 UI PNG 로드, `188 × 124` 6슬롯 고정 기하·`party_card_frame.png`↔`party_card_frame_focus.png` 전환·`party_portrait_mask.png`(`CLIP_CHILDREN_ONLY`)·`172 × 8` 텍스트 없는 `TextureProgressBar`·캐릭터 이름 완전 제거·`@export portrait_rect`/`hp_bar_rect` 동적 적용·사망 초상화 `Color(0.34, 0.34, 0.33, 1.0)` 및 HP `0`(`#D14D41`)·PNG 부재 폴백·`SPEC-15` 슬롯 좌표 조회.
    - `CombatLogFormatter.format_lines()`/`format_colored_lines()`/`format_entry()` 전 매트릭스(`ko`/`en` 대표 예제 + 15종 결과 타입 + `#CECDC3`/`#DA702C`/`#879A39`/`#D14D41` 색상), `CombatEngine` `log_lines` 부착, `CombatManager` + `CombatUI` 실전 라운드 행동자별 `battle_log_cleared` 분리 및 3~5줄 순차 출력(비명중 `HIT` 생략, 치명타 5번째 사망 라인) 확인.
