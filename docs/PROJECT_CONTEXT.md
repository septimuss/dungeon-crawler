# PROJECT_CONTEXT — Godot 4 1인칭 그리드 던전 크롤러

- **저장소**: `https://github.com/septimuss/dungeon-crawler`
- **엔진 / 언어**: Godot 4.7.2 / GDScript (정적 타이핑, `StandardMaterial3D`, `HDR 2D` 활성화)
- **장르**: 위저드리 / 세계수의 미궁 스타일 1인칭 그리드 기반 3D 던전 탐험 + 턴제 RPG
- **개발 워크플로우**: 스펙 문서(`docs/SPEC_XX_*.md`) 기반 구현 → 완료 시 `docs/SPEC_XX_LOG.md` 및 본 문서 최신화

## 1. 확정된 아트 및 렌더링 방향
- **고해상도 2D 텍스처 기반** (`use_pixel_filter = false`, `LINEAR_WITH_MIPMAPS`)
  - **실내 던전 (`dungeon`)**: 고딕 판타지 석조 텍스처, 어두운 환경광 + 플레이어 `TorchLight`(`OmniLight3D`) + 천장 있음
  - **야외 바이옴 (`forest` 등)**: 세계수의 미궁 스타일 손그림 고해상도 텍스처, 천장 제거 + `ProceduralSkyMaterial` + `DirectionalLight3D` + 거리 안개 + 나무줄기/수관 알파 카드 + 외부 3D 프롭(`.glb`/`.tscn`) 교체 슬롯
- **전투 화면**: 3D 던전과 분리된 별도 풀스크린 전투 배경(`battle_<biome>.png`) 위에 대형 투명 PNG 몬스터(최대 3체), 우측 하단 밀착 대형 캐릭터 스탠딩, 하단 6인 Face 초상화 바 배치
- **VFX 표준**: 4×4 스프라이트 시트 + `VFXPreset`(`.tres`) + 공용 셰이더(`vfx_master.gdshader` / `vfx_master_add.gdshader`, HDR Glow + 검은 배경 제거) + `base_vfx.tscn`(스케일 펀치 + `GPUParticles2D` 스파크) + `VFXPreview.tscn` 실시간 튜닝

## 2. 핵심 폴더 및 아키텍처 구조

| 경로 | 역할 |
| :--- | :--- |
| `res://scenes/main.tscn` | 메인 씬 (`WorldEnvironment`, `EnvironmentController`, `DungeonBuilder`, `PlayerController`, `GameState`, `AudioManager`, `EventManager`, `DialogManager`, `PartyManager`, `CombatManager`, `SaveManager`, `DialogUI`, `ScreenTransition`, UI 일체) |
| `res://scenes/ui/dialog_ui.tscn` | 하이브리드 대사창 씬 (`CanvasLayer layer = 50`, 초상화·화자명·BBCode 타이핑·선택지) |
| `res://scenes/ui/screen_transition.tscn` | 최상위 다이아몬드 화면 전환 씬 (`CanvasLayer layer = 120`, `PROCESS_MODE_ALWAYS`, 풀스크린 `Overlay`) |
| `res://scenes/vfx/` | `base_vfx.tscn` (공용 스프라이트 시트 VFX 씬), `vfx_slash.tscn`, `vfx_fireball.tscn`, `vfx_heal.tscn` (개별 스킬 VFX 씬) |
| `res://scripts/localization_manager.gd` | `LocalizationManager` Autoload (`TranslationServer` 래핑, 네임드 플레이스홀더 `t()`, `locale_changed`, `user://settings.json` 저장) |
| `res://scripts/dialog_manager.gd` | `DialogManager`: JSON 대사 로더, 노드·선택지 상태 머신, 액션 실행기(`set_flag`, `give_gold`, `start_encounter`) |
| `res://scripts/game_state.gd` | `Mode` enum (`EXPLORE`, `EVENT`, `COMBAT`, `TOWN`, `CAMP`), `current_floor`, `is_transitioning` 전환 가드, `data_db`(`DataDB`)·`asset_registry`(`AssetRegistry`) 소유, 층별 `explored_tiles`, 1회성 `triggered_events` |
| `res://scripts/map_data.gd` | 다층 20×20 맵 (`1, 2: dungeon[crypt]`, `3: forest[emerald_forest]`), 층별 `dungeon_id`/`dungeon_name_key`/`name_key`/`bgm_id`, 타일 코드(`0: 통로`, `1: 벽`, `2: 문`), 층별 `events` 딕셔너리 분리 |
| `res://scripts/dungeon_builder.gd` | `SurfaceTool`/`ArrayMesh` 기반 3D 던전 빌드, 바이옴별 텍스처/노멀맵 자동 로드, 야외 프롭 레이어 |
| `res://scripts/environment_controller.gd` | 바이옴별 실내/야외 하늘·안개·조명 전환 및 `WorldEnvironment` Glow 관리 |
| `res://scripts/event_manager.gd` | 범용 이벤트 디스패처 (`message`, `stairs`, `town_exit`, `encounter`, `dialog` 구현 + `npc`/`trap` 확장 분기) |
| `res://scripts/player_controller.gd` | 1인칭 카메라, 그리드 논리 WASD 이동·트윈 스냅, 인스펙터 관리형 랜덤 인카운터, 화면 흔들림 |
| `res://scripts/party_manager.gd` | 고정 6슬롯 파티(`party_slots` 길이 6 `null` 허용·이탈 시 앞당김 없음, 전열 `0..2`/후열 `3..5`, 빈 슬롯 스왑 허용, 초기 파티 6인 직업별 기본 무기·갑옷 자동 장착), 대기 보관함(`reserve_members`, 초기 3명, `move_to_reserve`/`add_from_reserve`), 파티 공유 `party_inventory`, 공용 `gold`, 회복/부활 분리, 여관 일괄 레벨업 |
| `res://scripts/save_manager.gd` | `user://save.json` v2 직렬화 (v1→v2 무손실 마이그레이션, 고정 6슬롯 `null` 포함 파티·구버전 압축 배열 `null` 패딩 하위 호환, `reserve_members`, `party_inventory`, `audio_settings` 볼륨 저장·복원 및 구버전 기본값 폴백, 필드 진입 스냅샷 훅) |
| `res://scripts/audio_manager.gd` | `AudioManager` (`main.tscn` 직속 노드, Autoload 금지): `BGM`/`SFX` 버스 관리, BGM 자동 리피트·짧은 페이드 전환(`GameState` 모드/층 자동 동기화), 8슬롯 SFX 동시 재생 풀, 10단계 볼륨/음소거 제어, 음원 부재 시 무음 안전 폴백 |
| `res://scripts/automap_ui.gd` | `Control._draw()` 기반 20×20 오토맵 렌더러 및 `M` 키 토글 |
| `res://scripts/message_log_ui.gd` | 탐험 화면 하단 스크롤형 메시지 로그창 (최대 50줄) |
| `res://scripts/core/` | `data_db.gd` (`DataDB` 추상 마스터 DB + `audio.json`·`vfx.json` 및 `spells.json` `vfx_id` 참조 무결성 검증), `asset_registry.gd` (`AssetRegistry` 폴백 에셋·`load_audio_stream`·`load_vfx_scene`·`load_vfx_preset` 로더, `RefCounted`) |
| `res://scripts/systems/` | `growth_system.gd` (`GrowthSystem` 6축 생성/BP/누적 MHP/Lv1000+ 스케일링/레벨 하락), `class_change_system.gd` (`ClassChangeSystem` `basic`/`advanced` 전직), `skill_modifier_engine.gd` (`SkillModifierEngine` 데이터 주도 `S01`~`S07` + 장비 `equip_tag`·`allow_dual_wield`·`ignore_curse_penalty`·`granted_skill_ids` 연동), `spell_system.gd` (`SpellSystem` `M01`~`M06` 계통·습득·전직 슬롯 압축·9종 주문 및 아이템 무슬롯 시전), `camp_auto_heal_system.gd` (`CampAutoHealSystem` `M07`~`M08` 캠프 원버튼 자동 회복·식사 훅), `equipment_system.gd` (`EquipmentSystem` `I01`~`I06` 8부위·양손·이도류·복합 장착 조건·원작식 저주 파기+면제 훅·전투 스탯 합산·소모품/장비 특수사용), `identify_service.gd` (`IdentifyService` 귀환 시 일괄 감정 및 필드 감정 확장 훅), `audio_config.gd` (`AudioConfig` 볼륨 10단계↔dB·SFX/BGM 해석·MISS 피격음 억제, 모두 `RefCounted`) |
| `res://scripts/data/` | `character_data.gd` (6축 스탯/BP/전직/주문 슬롯·`learned_spells`/`ALIVE·DEAD`/8부위 `equipped_slots`+`equipped_items`), `enemy_data.gd`, `biome_config.gd`, `vfx_preset.gd`, `transition_preset.gd`, `party_inventory.gd` (`PartyInventory` 장비 독립 인스턴스 + 소모품 스택 합산 통합) |
| `res://scripts/tests/test_runner.gd` | `godot --headless --script res://scripts/tests/test_runner.gd` 자동 단위·통합 테스트 러너 (`SPEC-08` ~ `SPEC-15` + 단독 Windows 빌드 파이프라인 검증, 780 assertions) |
| `res://scripts/combat/` | 순수 `RefCounted` 전투 코어 (`combat_unit.gd`, `damage_calculator.gd`, `status_system.gd`, `steal_system.gd`, `combat_engine.gd`), 어댑터·UI (`combat_manager.gd` — 발동/피격 SFX·MISS 억제·스펠/아이템 `vfx_id`·기본 공격 임시 `impact_gold.tres`[`TODO(VFX-CLEANUP)`] VFX 연동, `combat_ui.gd` — `[아이템]` 커맨드·`VfxCanvasLayer layer = 2` VFX 스폰 및 공용 `PartyBarUI`/`StandingPortraitUI`/`MenuStyleHelper` 사용), `skill_vfx_base.gd`, `base_vfx.gd`, `vfx/` (`vfx_slash.gd`, `vfx_fireball.gd`, `vfx_heal.gd`) |
| `res://scripts/town/` | `town_ui.gd` (`1280 × 720` 고정 사이즈 마을·주점 통합 UI, `[스펠]`·`[장비]` 활성화, `마을 > 설정` 10단계 BGM/SFX 볼륨 UI, 귀환 시 자동 감정·마을 BGM, 공용 `PartyBarUI`/`StandingPortraitUI`/`MenuStyleHelper` 사용, `P` 키 디버그 바 — `OS.is_debug_build()` 전용·릴리즈 빌드 비활성화), `party_manage_ui.gd` (`SPEC-09.5` 호환 3탭 패널) |
| `res://scripts/ui/` | `camp_ui.gd` (`CampUI` 던전 `C` 키 `1280 × 720` 고정 캠프 UI — 자동 회복·규칙 설정·상태/스펠·인벤토리 소모품 사용), `party_bar_ui.gd` (`PartyBarUI` 공용 하단 고정 6슬롯 바), `standing_portrait_ui.gd` (`StandingPortraitUI` 공용 우측 하단 스탠딩), `menu_style_helper.gd` (`MenuStyleHelper` 좌측 메뉴 `▶` 스타일 통일), `modal_popup.gd` (`ModalPopup` `CenterContainer` 중앙 정렬 Notice/Confirm), `stat_pip_panel.gd` (`StatPipPanel` 공용 20칸 스탯 Pip), `dialog_ui.gd` (`DialogUI`), `screen_transition_manager.gd` (`ScreenTransitionManager`) |
| `res://data/` | `localization/` (`ui_strings.csv`, `monster_strings.csv`, `character_strings.csv`, `world_strings.csv`, `skill_strings.csv`, `dialog_strings.csv`, `item_strings.csv` — `ko`/`en`, `<카테고리>_<고유ID>_<필드>` 규격), `dialogs/` (`sample_floor1_guide.json`), `master/` 12종 (`alignments.json`, `genders.json`, `races.json`, `classes.json`, `skills.json`, `spell_schools.json`, `spells.json`[선택 `vfx_id`], `growth_weights.json`, `monsters_combat.json`, `items.json`, `audio.json`, `vfx.json`) |
| `res://resources/` | `enemies/` (`slime.tres`, `goblin.tres`), `vfx/` (`fireball.tres`, `impact_gold.tres`, `lightning_orb.tres`), `transitions/` (`default.tres`, `town_to_dungeon.tres`, `dungeon_to_town.tres`, `dungeon_to_combat.tres`, `combat_to_dungeon.tres`, `dungeon_floor_change.tres`) |
| `res://assets/` | `textures/`, `textures/forest/`, `backgrounds/` (`town_bg`, `battle_dungeon`, `battle_forest`), `characters/` (`<id>_standing.png`, `<id>_face.png`), `monsters/`, `vfx/`, `audio/` (`bgm/`, `sfx/` — 부재 시 무음 폴백) |
| `res://vfx/` | `shaders/vfx_master.gdshader`, `shaders/vfx_master_add.gdshader`, `shaders/diamond_transition.gdshader`, `VFXPreview.tscn`, `vfx_preview.gd` |
| `res://default_bus_layout.tres` | `Master`, `BGM`, `SFX` 오디오 버스 레이아웃 |
| `res://export_presets.cfg` | Windows Desktop(`x86_64`) 릴리즈/디버그 내보내기 프리셋 (`*.json, *.csv` 포함, `docs/*`·`tools/*`·`scripts/tests/*`·`VFXPreview` 제외, `embed_pck=true`, D3D12 자동 패키징) |
| `res://tools/build_windows.ps1` | 단독 Windows 빌드·배포 파이프라인 스크립트 (사전 테스트 `test_runner.gd`·`validate_localization.py` 실행 → 헤드리스 내보내기 → 산출물 검증 → 선택 `-Zip` 패키징, 산출물 `build/`는 `.gitignore` 제외) |
| `res://tools/validate_localization.py` | `data/localization/*.csv` 동적 스캔, 중복·누락·로케일 헤더 일치·접두사 소유권(`NAME_` 금지)·BBCode·플레이스홀더 및 JSON 대사/마스터 키 참조 무결성 자동 검증 스크립트 |

## 3. 확정된 조작 및 UI 규칙 (변경 금지 원칙)
- **전역 UI 통일 규격 원칙**: 향후 모든 UI 작업은 특별한 케이스가 아닌 이상 앞서 작업된 사양과 공용 컴포넌트(`PartyBarUI`, `StandingPortraitUI`, `ModalPopup`, `StatPipPanel`, `MenuStyleHelper`)를 먼저 확인하고 통일된 규격(고정 사이즈, `▶` 화살표 + 전진 좌측 메뉴, 하단 6슬롯 고정 파티 바, `CenterContainer` 중앙 팝업)을 유지한다.
- **던전 탐험 (`Mode.EXPLORE`)**: `W/S`(전·후진), `A/D`(좌·우 90° 회전), `E`/`Space`(상호작용·문 열기), `M`(오토맵 토글), `C`(던전 캠프 열기) — `physical_keycode` 기준
- **모든 UI 통일 조작 (`Mode.TOWN`, `Mode.COMBAT`, `Mode.CAMP`)**: 방향키/`WASD`(커서 이동), **`Enter`(확인)**, **`Space`(취소/뒤로가기)** — `Space`가 확인으로 오작동하지 않도록 분리 유지
- **전투 4단계 화면 구성**:
  1. `ENCOUNTER`: 3D 던전 위 가로 조우 배너 → 입력 없이 일정 시간 후 자동 진입
  2. `COMMAND`: 좌상단 캐릭터 이름, 좌측 세로 커맨드(`[공격]`, `[스킬]`, `[방어]`, `[도주]`, `[취소]`), 우측 하단 밀착 대형 스탠딩(몬스터 앞·파티 바 뒤), 하단 6인 Face + 현재 HP/Bar(AC·EXP 미표시). 미니맵·기존 탐험 로그창 OFF
  3. `TARGETING`: 커맨드·스탠딩 OFF, 적 상단 커서(`▼`) + 우상단 적 이름(아군 스킬 시 하단 파티 바 선택)
  4. `BATTLE LOG`: 좌상단 소형 패널에 물리/다단 공격은 `{캐릭터명} / {스킬명} / {hit 수} HIT / {데미지}`(0타 시 `0 HIT / MISS`), 비공격 행동은 행동자 → 행동명 → 결과 → (사망 시) 대상 사망 순으로 간략 출력

## 4. 완료된 마일스톤 요약
- **SPEC-01 ~ 02**: 20×20 3D 폴리곤 던전, 그리드 이동, 문·다층 계단·오토맵·메시지 로그·범용 이벤트·`GameState`
- **SPEC-03**: 6인 파티, `EnemyData`(`.tres`), 일괄 커맨드 입력 → `DEX` 순 실행 턴제 전투, 자동 타겟 전환, 고정/랜덤 조우
- **SPEC-04 ~ 04.5**: 마을 허브(배경 리소스 포함), 골드, 여관(회복·부활·고정 수치 레벨업), JSON 세이브/로드, 전체 UI 키보드 조작 통일
- **SPEC-05**: 고해상도 2D 텍스처 전환, `BiomeConfig`, 야외 숲(Floor 3) 표현 및 외부 `.glb` 프롭 슬롯
- **SPEC-06 ~ 06.1**: 별도 전투 화면 분리, 조우 배너, 스탠딩(우측 하단 밀착 대형)·Face 연결, 타겟 커서, 좌상단 간략 배틀 로그
- **SPEC-07 ~ 07.6**: `SkillData`(`DAMAGE`/`HEAL`), MP 도입, `VFXPreset` + `BaseVFX` + HDR Glow 공용 셰이더 + `VFXPreview.tscn`
- **SPEC-07.7**: 데이터 드리븐 다이아몬드 화면 전환 시스템 (`diamond_transition.gdshader`, `TransitionPreset`, `ScreenTransitionManager`, 초기 5개 전환 지점 연동 및 전환 중 입력 차단)
- **SPEC-07.8 ~ 07.8.1**: 네이티브 CSV 로컬라이제이션(`ko`/`en`, 6개 도메인별 CSV 분리 및 `<카테고리>_<고유ID>_<필드>` 표준화, `{town}`/`{dungeon}` 플레이스홀더 일반화, `LocalizationManager` Autoload, `user://settings.json` 영구 저장, `TownUI` 런타임 전환) + 하이브리드 JSON 대사 시스템(`DialogManager`, `DialogUI` `layer=50`, 1층 샘플 대사 이벤트, `tools/validate_localization.py`)
- **SPEC-08**: 추상 마스터 데이터 DB(`DataDB` + `res://data/master/*.json` 7종 + `validate_all()`), 폴백 에셋 로더(`AssetRegistry`), 파티 공유 인벤토리(`PartyInventory` + `SaveManager` 하위 호환), `PartyManager`/UI 1~6인 가변 파티 일반화, 헤드리스 테스트 러너(`res://scripts/tests/test_runner.gd`)
- **SPEC-09**: `CharacterData` 6축 스탯·BP·전직·계통별 1~7단계 주문 슬롯·`ALIVE/DEAD` 2단계 확장, `GrowthSystem`·`ClassChangeSystem`(`RefCounted`), `SaveManager` v2 마이그레이션 및 필드 진입 스냅샷 훅, 초기 `GrowthClassUI` 패널
- **SPEC-09.5**: `GrowthClassUI`를 3탭 통합 패널(`PartyManageUI`: `STATUS` · `GROWTH_CLASS` · `PARTY`)로 확장·대체(`TownUI` 연동), 6축 스탯/상한·태그·주문 슬롯 열람, 1~6인 캐릭터 생성(BP=0)·제거·전열/후열 순서 교체, `F1` 검증용 디버그 바(`EXP +1000`, `레벨 -1`, `사망/부활 토글`), `test_runner.gd` 224개 자동 검증 통과
- **SPEC-09.6**: `PartyManager.reserve_members`(초기 대기 3명, 편입/이탈) + `SaveManager` v2 직렬화·하위 호환, `1280 × 720` 고정 사이즈 마을·주점 통합 UI(`TOWN_*`/`TAVERN_*`), 공용 `ModalPopup`(`Notice`/`Confirm`) 및 20칸 `StatPipPanel`(`■`/`▲`/`◆`/`□`), `P` 키 디버그 액션 바(`WASD` 비충돌)
- **SPEC-09.6.1**: 공용 UI 컴포넌트 단일화(`PartyBarUI` 전투 기준 고정 6슬롯/`EMPTY`·`Lv`/`EXP`/`BP`/`MHP`/`▼` 제거, `StandingPortraitUI` 주점 세부 패널 하위 레이어 상시 표시, `MenuStyleHelper` 전투·마을 좌측 메뉴 `▶` 통일), `ModalPopup` `CenterContainer` 화면 중앙 정렬 수정, `PartyManager` 고정 6슬롯(`null` 유지·앞당김 제거)·`SaveManager` 하위 호환 및 `CombatManager` 희소 슬롯 지원, `test_runner.gd` 358개 자동 검증 통과
- **SPEC-10**: 순수 `RefCounted` 추상 전투 코어 엔진 구축(`CombatUnit`, `DamageCalculator`, `StatusSystem`, `StealSystem`, `CombatEngine` — `C01`~`C12`: `S/M/L` 사거리, `PriorityTier`→`AGI` 정렬, 음수 허용 역방향 AC 다단 명중, 속성 무효/흡수·종족 배가, 상태이상 8종+회복·버프 중첩·즉사/목베기/레벨 드레인·방어 장벽, 선제/기습·숨기→기습, 전투 한정 `+1` 소환수, 2단계 훔치기→`PartyInventory`, 일반/확정 도주 및 전멸 시 `SaveManager.restore_field_entry_snapshot()` 복원, 기습 턴 경과 후에도 보존되는 리피트·자동 공격), 기존 4단계 `CombatManager`/`CombatUI` 어댑터 연결, `test_runner.gd` 416개 자동 검증 통과
- **SPEC-11**: 데이터 주도 추상 스킬 모디파이어 엔진(`SkillModifierEngine`, `RefCounted` — `S01`~`S07`: `skills.json` v2 확장 스키마 및 `DataDB.validate_all()` Enum 전수 검증, `trigger_phase` 8종, 원자 `op` 17종, `formula` 4종, `stack_mode` 4종, `conditions` 8종 AND 평가, `cost` 6종 검증·차감), `CombatUnit`/`DamageCalculator`/`StatusSystem`/`CombatEngine` 전 페이즈 훅(연격 상한 3, 반격 및 재반격 금지, 장벽, HP 재생, `unlock_command`) 및 `CombatManager`/`CombatUI` `ACTIVE` 스킬·커맨드 해금 연동, `test_runner.gd` 486개 자동 검증 통과
- **SPEC-12**: 데이터 주도 마법 시스템(`spell_schools.json`, `spells.json`, `DataDB.validate_all()` 검증, `SpellSystem`·`CampAutoHealSystem` `RefCounted` — `M01`~`M08`: 레벨업 자동 습득 및 1~7단계 슬롯 성장 상한 9, 전직 시 `learned_spells` 유지 + 타 계통 슬롯 `min(old_max, 3, learned_count)` 압축 승계, 9종 전투 주문 효과·`spell_dmg_mult_pct`·속성/주문저항 무효·흡수·`forgets_on_use` 영구 슬롯 `-1`·`SILENCE` 차단, `CampAutoHealRule` 원버튼 파티 회복 및 식사/요리 훅 예약), `CombatUI` 주문 시전 및 `TownUI` 상태창 `[스펠]` 메뉴 활성화·세이브 하위 호환, `test_runner.gd` 548개 자동 검증 통과
- **SPEC-12.1**: 레거시 MP(`mmp`/`cmp`) 및 구 `SkillData`(`scripts/data/skill_data.gd`, `resources/skills/*.tres`) 완전 제거·구버전 세이브 안전 무시·`CombatUI`/`CombatManager` `skills.json`+`spells.json` 단일화, `GameState.Mode.CAMP` 및 던전 탐험 `C` 키 캠프 UI(`scripts/ui/camp_ui.gd` — 고정 `1280 × 720`, `PartyBarUI`/`StandingPortraitUI`/`MenuStyleHelper`/`ModalPopup` 재사용, `[자동 회복]`·`[자동 회복 설정]`·`[상태 / 스펠]`·`[닫기]`, HUD `C: 캠프` 힌트), `test_runner.gd` 594개 자동 검증 통과
- **SPEC-13**: 데이터 주도 장비·아이템 시스템(`items.json` 17종 + `item_strings.csv` + `DataDB.validate_all()` 검증, `PartyInventory` 장비 독립 인스턴스·소모품 스택 합산 통합 및 `SaveManager` v2 하위 호환, `EquipmentSystem`·`IdentifyService` `RefCounted` — `I01`~`I09`: 8부위 고정 슬롯·양손 `sub_hand` 점유·`allow_dual_wield` 이도류·복합 장착 조건 필터·원작식 저주 잠금/`uncurse_and_destroy()` 영구 파기 + `curse_immune`/`ignore_curse_penalty` 면제 훅·역방향 AC/공격력/명중/타수/사거리/속성/종족/부여 스킬/`equip_tag` 실연동·마을 귀환 일괄 감정·소모품/장비 `use_spell_id` `SpellSystem` 무슬롯 실행 및 `C09` 소환수 제외), 주점 `[장비]`(`TAVERN_STATUS_EQUIP`)·캠프 `[인벤토리]`(`CAMP_INVENTORY`)·전투 `[아이템]`(`ITEM_SELECT`) UI 연동(공용 UI 통일 규격 준수), `test_runner.gd` 650개 자동 검증 통과
- **SPEC-13.1**: 테스트 스킬 `skill_basic_strike`(`강타 3/3`) 마스터 데이터·로컬라이제이션·코드 참조 전면 삭제, 물리/다단 전투 공격 로그를 `DamageCalculator.resolve_physical_hits()` 실명중 타수 기반 `{actor} / {action} / {hits} HIT / {damage}`(`0 HIT / MISS`) 포맷으로 통일(`COMBAT_LOG_ATTACK_HIT`/`COMBAT_LOG_ATTACK_MISS`), 초기 파티 기본 장비 6종(`eq_wpn_001` 롱소드·`eq_wpn_033` 대거·`eq_wpn_081` 메이스·`eq_wpn_116` 양손 지팡이·`eq_arm_250` 가죽갑옷·`eq_arm_233` 로브) 등록 및 `PartyManager.init_default_party()` 6인 자동 장착 적용, `test_runner.gd` 682개 자동 검증 통과
- **SPEC-14**: 데이터 주도 오디오 도메인 신설(`data/master/audio.json`, `default_bus_layout.tres`, `AudioConfig` `RefCounted`, `AudioManager` `main.tscn` 직속 노드·8슬롯 SFX 풀·자동 리피트·짧은 크로스페이드, `AssetRegistry.load_audio_stream()` 무음 안전 폴백, `MapData` 층별 `bgm_id`, `CombatManager` 발동/피격 SFX 분리 및 `MISS`/회피 피격음 억제, `TownUI` `마을 > 설정` 10단계 BGM/SFX 볼륨 UI 및 `SaveManager` `audio_settings` 저장·하위 호환; 캐릭터/몬스터 검정 배경 투명화 셰이더는 롤백), `test_runner.gd` 725개 자동 검증 통과
- **SPEC-15**: 데이터 주도 스펠 VFX 레지스트리(`data/master/vfx.json` 5종, 마스터 JSON 총 12종) 및 `spells.json` 선택 `vfx_id` 연결(`spell_fire_bolt`·`spell_cataclysm_wish` → `vfx_fireball`, `spell_minor_heal`·`spell_major_heal`·`spell_miracle_heal` → `vfx_heal`), `DataDB` 로드·참조 무결성 검증 및 `AssetRegistry.load_vfx_scene()`/`load_vfx_preset()` 안전 폴백 추가, `CombatManager`/`CombatUI` 전투 스펠·아이템 `use_spell_id` `VfxCanvasLayer`(`layer = 2`) 재생 및 `Mode.CAMP`/`is_transitioning`/`MISS`·무효 억제, 아군·몬스터 기본 물리 공격 임시 `base_vfx.tscn` + `impact_gold.tres` 직결(`# TODO(VFX-CLEANUP)` 표기 — 후속 스펙에서 `attack_vfx_id` 데이터 바인딩으로 교체 예정), `test_runner.gd` 750개 자동 검증 통과

## 5. 예정 로드맵 (다음 작업 후보)
- **SPEC-16 (예정)**: 상점 매매 루프 · 연금/단야(AP/`forged_mods`) · 분해 · 필드 감정 포인트 · 사원 시설 UI 연동 (병행/후속 정리: 기본 공격 임시 `impact_gold.tres` 하드코딩을 `attack_vfx_id` 데이터 바인딩으로 교체 및 `skills.json` VFX 확장)