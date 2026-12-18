class_name TownUI
extends Control

## 마을·주점 고정 사이즈 통합 UI (SPEC-09.6, 1280x720 기준).
## - 모든 패널·버튼·라벨·슬롯은 고정 크기(Panel + clip_contents + ellipsis)를 유지해 텍스트/언어 변화 시 흔들리지 않음
## - 마을(TOWN_MAIN / TOWN_CONFIG / TOWN_WORLD_MAP) 및 주점(TAVERN_MAIN / ADD / REMOVE / STATUS / JOB / GROWTH) 통합 상태 머신
## - CombatUI와 통일된 하단 6슬롯 고정 파티 바(1240x124, 슬롯당 196x112 빈 프레임 유지) 및 우측 하단 스탠딩(380x520)
## - 공용 ModalPopup(Notice/Confirm), 공용 20칸 StatPipPanel, P 키 디버그 액션 바(기본 숨김, WASD 비충돌)

@export var game_state: GameState
@export var party_manager: PartyManager
@export var save_manager: SaveManager
@export var audio_manager: AudioManager
@export var dungeon_builder: DungeonBuilder
@export var player_controller: PlayerController
@export var message_log: MessageLogUI
@export var screen_transition: ScreenTransitionManager
@export var current_town_name_key: String = "TOWN_TREBOR_NAME"
@export var current_town_bgm_id: String = ""
@export var inn_cost: int = 30
@export var background_texture: Texture2D

enum ScreenState {
	TOWN_MAIN,
	TOWN_CONFIG,
	TOWN_WORLD_MAP,
	TAVERN_MAIN,
	TAVERN_ADD_LIST,
	TAVERN_ADD_SLOT,
	TAVERN_REMOVE_SELECT,
	TAVERN_STATUS_SELECT,
	TAVERN_STATUS_RESULT,
	TAVERN_JOB_SELECT,
	TAVERN_JOB_CHANGE,
	TAVERN_GROWTH_SELECT,
	TAVERN_GROWTH_ALLOC,
	TAVERN_STATUS_SPELLS,
	TAVERN_STATUS_EQUIP,
}

const DEBUG_ACTIONS_ENABLED: bool = true

const DEFAULT_BG_PATHS: Array[String] = [
	"res://assets/backgrounds/town_bg.png",
	"res://assets/backgrounds/town_bg.jpg",
	"res://assets/backgrounds/town_bg.webp",
]

# 고정 사이즈 규격 (1280 x 720 기준)
const STAGE_SIZE: Vector2 = Vector2(1280.0, 720.0)
const LOCATION_BOX_SIZE: Vector2 = Vector2(280.0, 44.0)
const LEFT_MENU_SIZE: Vector2 = Vector2(260.0, 360.0)
const LEFT_MENU_ROW_HEIGHT: float = 48.0
const ADD_LIST_SIZE: Vector2 = Vector2(520.0, 420.0)
const STATUS_DUMMY_SIZE: Vector2 = Vector2(200.0, 240.0)
const STATUS_DETAIL_SIZE: Vector2 = Vector2(760.0, 450.0)
const JOB_TOP_PLACEHOLDER_SIZE: Vector2 = Vector2(480.0, 150.0)
const JOB_LIST_SIZE: Vector2 = Vector2(480.0, 288.0)
const GROWTH_BP_PANEL_SIZE: Vector2 = Vector2(480.0, 450.0)
const DEBUG_BAR_SIZE: Vector2 = Vector2(1240.0, 42.0)

const FALLBACK_BG_COLOR: Color = UIPalette.BG_DIM
const DIM_OVERLAY_COLOR: Color = Color(UIPalette.BG_DIM.r, UIPalette.BG_DIM.g, UIPalette.BG_DIM.b, 0.62)
const PANEL_BG: Color = Color(UIPalette.SURFACE_MAIN.r, UIPalette.SURFACE_MAIN.g, UIPalette.SURFACE_MAIN.b, UIPalette.PANEL_MAIN_ALPHA)
const PANEL_BG_DARK: Color = Color(UIPalette.SURFACE_SUB.r, UIPalette.SURFACE_SUB.g, UIPalette.SURFACE_SUB.b, UIPalette.PANEL_SUB_ALPHA)
const ROW_BG_NORMAL: Color = UIPalette.SURFACE_SUB
const ROW_BG_SELECTED: Color = UIPalette.ACCENT_GOLD
const ROW_BG_DISABLED: Color = Color(UIPalette.SURFACE_MAIN.r, UIPalette.SURFACE_MAIN.g, UIPalette.SURFACE_MAIN.b, UIPalette.MENU_DISABLED_ALPHA)
const DEBUG_BG: Color = Color(UIPalette.SURFACE_MAIN.r, UIPalette.SURFACE_MAIN.g, UIPalette.SURFACE_MAIN.b, 0.94)

const BORDER_NORMAL: Color = UIPalette.BORDER_STRONG
const BORDER_ACTIVE: Color = UIPalette.ACCENT_GOLD
const BORDER_EMPTY: Color = UIPalette.BORDER_DEFAULT
const BORDER_SLOT_TARGET: Color = UIPalette.STATUS_SUCCESS
const BORDER_DEAD: Color = UIPalette.STATUS_DANGER
const BORDER_LEVELUP: Color = UIPalette.ACCENT_GOLD
const BORDER_DEBUG: Color = UIPalette.STATUS_DANGER

const HP_FILL_HIGH: Color = UIPalette.STATUS_SUCCESS
const HP_FILL_MID: Color = UIPalette.ACCENT_GOLD
const HP_FILL_LOW: Color = UIPalette.STATUS_DANGER
const HP_BG_COLOR: Color = UIPalette.SURFACE_SUB

const MAX_LEFT_MENU_ROWS: int = 5
const MAX_CONFIG_MENU_ROWS: int = 6
const CONFIG_PANEL_SIZE: Vector2 = Vector2(560.0, 380.0)
const ADD_LIST_VISIBLE_ROWS: int = 8
const JOB_LIST_VISIBLE_ROWS: int = 5

var _growth_system: GrowthSystem = GrowthSystem.new()
var _class_change_system: ClassChangeSystem = ClassChangeSystem.new()
var _camp_auto_heal_system: CampAutoHealSystem = CampAutoHealSystem.new()
var _equipment_system: EquipmentSystem = EquipmentSystem.new()
var _identify_service: IdentifyService = IdentifyService.new()
var _skill_engine: SkillModifierEngine = SkillModifierEngine.new()
var _spell_system: SpellSystem = SpellSystem.new()

var _screen_state: ScreenState = ScreenState.TOWN_MAIN
var _selected_menu_idx: int = 0
var _selected_party_idx: int = 0
var _selected_reserve_idx: int = 0
var _reserve_scroll_offset: int = 0
var _selected_empty_slot_idx: int = 0
var _selected_job_idx: int = 0
var _job_scroll_offset: int = 0
var _selected_growth_stat_idx: int = 0
var _pending_bp_alloc: Dictionary = {}
var _status_sub_menu_idx: int = 0 # 0: [스펠], 1: [장비]
var _selected_equip_slot_idx: int = 0
var _selected_equip_cand_idx: int = 0
var _equip_cand_scroll: int = 0
var _equip_focus_pane: int = 0 # 0: 8부위 슬롯, 1: 인벤토리 후보 목록
var _equip_candidates: Array[Dictionary] = []
var _last_town_identify_count: int = 0

var _menu_entries: Array[Dictionary] = []
var _job_classes: Array[Dictionary] = []
var _last_feedback_text: String = ""

# 배경 & 고정 1280x720 캔버스 프레임
var _fallback_bg: ColorRect
var _bg_texture_rect: TextureRect
var _dim_overlay: ColorRect
var _stage_frame: Control

# 공통 고정 프레임 위젯
var _location_panel: Panel
var _title_label: Label
var _hint_panel: Panel
var _hint_label: Label
var _gold_panel: Panel
var _gold_label: Label
var _save_status_label: Label

var _left_menu_panel: Panel
var _left_menu_buttons: Array[Button] = []
var _config_panel: Panel
var _config_buttons: Array[Button] = []

var _standing_ui: StandingPortraitUI
var _party_bar_ui: PartyBarUI
var _party_cards: Array[Dictionary] = []

# 주점 하위 패널들
var _select_prompt_panel: Panel
var _select_prompt_label: Label

var _add_list_panel: Panel
var _add_col_name_lbl: Label
var _add_col_class_lbl: Label
var _add_col_lv_lbl: Label
var _add_rows: Array[Dictionary] = []
var _add_empty_label: Label

var _status_view_root: Control
var _status_dummy_panel: Panel
var _status_dummy_spells_btn: Button
var _status_dummy_equip_btn: Button
var _status_panel_ui: StatusPanelUI
var _spell_detail_panel: SpellDetailPanelUI
var _spell_panel_reset_pending: bool = false
var _last_spell_cast_result: Dictionary = {}
var _status_equip_panel: Panel
var _status_equip_title_lbl: Label
var _status_equip_slot_rows: Array[Dictionary] = []
var _status_equip_cand_rows: Array[Dictionary] = []
var _status_equip_cand_header_lbl: Label
var _equip_compare_bar: EquipmentCompareBarUI
var _equip_detail_panel: EquipmentDetailPanelUI

var _stat_pip_panel: StatPipPanel

var _job_change_root: Control
var _job_top_placeholder: Panel
var _job_list_panel: Panel
var _job_list_title: Label
var _job_list_buttons: Array[Button] = []

var _growth_alloc_root: Control
var _growth_bp_panel: Panel
var _growth_bp_title: Label
var _growth_stat_rows: Array[Dictionary] = []

# P 키 디버그 액션 바
var _debug_bar_allowed_override: Variant = null
var _debug_bar: Panel
var _debug_title_lbl: Label
var _debug_target_lbl: Label
var _debug_exp_btn: Button
var _debug_drain_btn: Button
var _debug_life_btn: Button
var _debug_auto_heal_btn: Button

# 공용 모달 팝업
var _modal_popup: ModalPopup

# 하위 호환 노드 참조 (SPEC-07.8.1 / SPEC-09.5 회귀 테스트 호환 유지, 화면 비표시)
var _compat_holder: Control
var _depart_btn: Button
var _forest_depart_btn: Button
var _party_manage_btn: Button
var _party_manage_ui: PartyManageUI


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_layout()
	_apply_background_texture()
	_connect_signals()

	var in_town: bool = game_state == null or game_state.is_in_town()
	visible = in_town
	_set_feedback(LocalizationManager.t("UI_TOWN_WELCOME", {"town": _get_current_town_name()}))
	_refresh_localized_texts()
	_set_screen_state(ScreenState.TOWN_MAIN)
	if in_town:
		var am: AudioManager = _resolve_audio_manager()
		if am != null:
			am.play_town_bgm(current_town_bgm_id)


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if game_state != null and game_state.is_transitioning:
		return
	if game_state != null and not game_state.is_in_town():
		return
	if not (event is InputEventKey):
		return

	var key_ev: InputEventKey = event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return

	# 레거시 PartyManageUI가 직접 호출되어 열려 있는 경우 입력 위임
	if _party_manage_ui != null and _party_manage_ui.visible:
		return

	# 공용 모달 팝업이 열려 있으면 하위 UI 입력을 전면 차단
	if _modal_popup != null and _modal_popup.is_open():
		_modal_popup.handle_key_event(key_ev)
		get_viewport().set_input_as_handled()
		return

	var code: int = key_ev.physical_keycode

	# SPEC-18: 2페이지 공용 장비 상세 패널이 열려 있으면 하위 장비 관리 입력을 전면 차단
	if _equip_detail_panel != null and _equip_detail_panel.is_open():
		_equip_detail_panel.handle_key_code(code)
		get_viewport().set_input_as_handled()
		return

	# P 키: 디버그 액션 바 토글 (디버그 빌드 전용, 즉시 소비 및 return으로 WASD 충돌 방지)
	if code == KEY_P:
		if not is_debug_bar_enabled():
			return
		toggle_debug_bar()
		get_viewport().set_input_as_handled()
		return

	match _screen_state:
		ScreenState.TOWN_MAIN, ScreenState.TOWN_CONFIG, ScreenState.TOWN_WORLD_MAP, ScreenState.TAVERN_MAIN:
			_handle_left_menu_key(code)
		ScreenState.TAVERN_ADD_LIST:
			_handle_add_list_key(code)
		ScreenState.TAVERN_ADD_SLOT:
			_handle_add_slot_key(code)
		ScreenState.TAVERN_REMOVE_SELECT:
			_handle_party_select_key(code, ScreenState.TAVERN_REMOVE_SELECT)
		ScreenState.TAVERN_STATUS_SELECT:
			_handle_party_select_key(code, ScreenState.TAVERN_STATUS_SELECT)
		ScreenState.TAVERN_STATUS_RESULT:
			_handle_status_result_key(code)
		ScreenState.TAVERN_STATUS_SPELLS:
			_handle_status_spells_key(code)
		ScreenState.TAVERN_STATUS_EQUIP:
			_handle_status_equip_key(code)
		ScreenState.TAVERN_JOB_SELECT:
			_handle_party_select_key(code, ScreenState.TAVERN_JOB_SELECT)
		ScreenState.TAVERN_JOB_CHANGE:
			_handle_job_change_key(code)
		ScreenState.TAVERN_GROWTH_SELECT:
			_handle_party_select_key(code, ScreenState.TAVERN_GROWTH_SELECT)
		ScreenState.TAVERN_GROWTH_ALLOC:
			_handle_growth_alloc_key(code)


## =========================================================
## 공개 상태 조회 / 제어 API (테스트·외부 연동 공용)
## =========================================================

func get_screen_state() -> ScreenState:
	return _screen_state


func get_location_title_text() -> String:
	return _title_label.text if _title_label != null else ""


func get_left_menu_labels() -> Array[String]:
	var labels: Array[String] = []
	for entry: Dictionary in _menu_entries:
		labels.append(String(entry.get("label", "")))
	return labels


func get_selected_menu_index() -> int:
	return _selected_menu_idx


func get_selected_party_index() -> int:
	return _selected_party_idx


func get_selected_empty_slot_index() -> int:
	return _selected_empty_slot_idx


func get_selected_reserve_index() -> int:
	return _selected_reserve_idx


func get_selected_job_index() -> int:
	return _selected_job_idx


func get_selected_growth_stat_index() -> int:
	return _selected_growth_stat_idx


func get_pending_bp_alloc() -> Dictionary:
	return _pending_bp_alloc.duplicate()


func get_modal_popup() -> ModalPopup:
	return _modal_popup


func get_stat_pip_panel() -> StatPipPanel:
	return _stat_pip_panel


func get_party_bar_ui() -> PartyBarUI:
	return _party_bar_ui


func get_standing_portrait_ui() -> StandingPortraitUI:
	return _standing_ui


func get_status_panel_ui() -> StatusPanelUI:
	return _status_panel_ui


func get_spell_detail_panel_ui() -> SpellDetailPanelUI:
	return _spell_detail_panel


func get_last_spell_cast_result() -> Dictionary:
	return _last_spell_cast_result.duplicate(true)


func get_top_nav_hint_text() -> String:
	return _hint_label.text if _hint_label != null else ""


func get_equipment_compare_bar_ui() -> EquipmentCompareBarUI:
	return _equip_compare_bar


func get_equipment_detail_panel_ui() -> EquipmentDetailPanelUI:
	return _equip_detail_panel


func is_debug_bar_enabled() -> bool:
	if _debug_bar_allowed_override != null:
		return bool(_debug_bar_allowed_override)
	return OS.is_debug_build()


func is_debug_bar_visible() -> bool:
	return _debug_bar != null and _debug_bar.visible


func toggle_debug_bar() -> void:
	if not DEBUG_ACTIONS_ENABLED or not is_debug_bar_enabled():
		if _debug_bar != null:
			_debug_bar.visible = false
			_debug_bar.process_mode = Node.PROCESS_MODE_DISABLED
		return
	if game_state != null and game_state.is_transitioning:
		return
	if _modal_popup != null and _modal_popup.is_open():
		return
	if _debug_bar != null:
		_debug_bar.process_mode = Node.PROCESS_MODE_INHERIT
		_debug_bar.visible = not _debug_bar.visible
		_refresh_debug_bar()


func debug_add_exp(amount: int = 1000) -> bool:
	if not DEBUG_ACTIONS_ENABLED or not is_debug_bar_enabled() or (game_state != null and game_state.is_transitioning):
		return false
	var ch: CharacterData = _get_focused_party_member()
	if ch == null or amount <= 0:
		return false
	ch.exp += amount
	_set_feedback(LocalizationManager.t("UI_PM_DEBUG_EXP_DONE", {"name": ch.display_name, "exp": ch.exp}))
	_notify_party_changed()
	return true


func debug_drain_level(levels: int = 1) -> Dictionary:
	if not DEBUG_ACTIONS_ENABLED or not is_debug_bar_enabled() or (game_state != null and game_state.is_transitioning):
		return {"changed": false}
	var ch: CharacterData = _get_focused_party_member()
	if ch == null:
		return {"changed": false}
	var res: Dictionary = _growth_system.apply_level_drain(ch, levels, _get_data_db())
	_set_feedback(LocalizationManager.t("UI_PM_DEBUG_DRAIN_DONE", {
		"name": ch.display_name,
		"old_lv": int(res.get("old_level", ch.level)),
		"new_lv": int(res.get("new_level", ch.level)),
		"exp": int(res.get("new_exp", ch.exp)),
	}))
	_notify_party_changed()
	return res


func debug_toggle_life_state() -> bool:
	if not DEBUG_ACTIONS_ENABLED or not is_debug_bar_enabled() or (game_state != null and game_state.is_transitioning):
		return false
	var ch: CharacterData = _get_focused_party_member()
	if ch == null:
		return false
	if ch.is_alive():
		ch.set_dead()
		_set_feedback(LocalizationManager.t("UI_PM_DEBUG_DEAD_DONE", {"name": ch.display_name}))
	else:
		ch.revive(ch.mhp)
		_set_feedback(LocalizationManager.t("UI_PM_DEBUG_REVIVE_DONE", {"name": ch.display_name, "hp": ch.chp}))
	_notify_party_changed()
	return true


func get_status_detail_text() -> String:
	return _status_panel_ui.get_visible_text() if _status_panel_ui != null else ""


## SPEC-19: 주점 [스펠] 상세·사용 패널 본문 조회
func get_status_spells_text() -> String:
	return _spell_detail_panel.get_visible_text() if _spell_detail_panel != null else ""


## SPEC-12: 캠프/마을 원버튼 자동 회복 트리거 + 공용 ModalPopup(Notice) 결과 표시
func on_camp_auto_heal_pressed() -> Dictionary:
	if game_state != null and game_state.is_transitioning:
		return {"casts": 0, "total_healed": 0, "logs": []}
	if party_manager == null:
		return {"casts": 0, "total_healed": 0, "logs": []}
	var db: DataDB = _get_data_db()
	var res: Dictionary = _camp_auto_heal_system.execute_auto_heal(
		party_manager.get_slots(),
		party_manager.camp_auto_heal_rule,
		db
	)
	var casts: int = int(res.get("casts", 0))
	var healed: int = int(res.get("total_healed", 0))
	var msg: String = (
		LocalizationManager.t("UI_CAMP_AUTO_HEAL_DONE", {"casts": casts, "healed": healed})
		if casts > 0
		else LocalizationManager.t("UI_CAMP_AUTO_HEAL_NONE")
	)
	_set_feedback(msg)
	_notify_party_changed()
	if _modal_popup != null:
		_modal_popup.show_notice(msg)
	return res


func get_fixed_panel_sizes() -> Dictionary:
	return {
		"location_box": _location_panel.size if _location_panel != null else Vector2.ZERO,
		"left_menu": _left_menu_panel.size if _left_menu_panel != null else Vector2.ZERO,
		"standing": _standing_ui.size if _standing_ui != null else Vector2.ZERO,
		"party_bar": _party_bar_ui.size if _party_bar_ui != null else Vector2.ZERO,
		"party_slot_0": _party_bar_ui.get_slot_frame(0).size if (_party_bar_ui != null and _party_bar_ui.get_slot_frame(0) != null) else Vector2.ZERO,
		"add_list": _add_list_panel.size if _add_list_panel != null else Vector2.ZERO,
		"status_dummy": _status_dummy_panel.size if _status_dummy_panel != null else Vector2.ZERO,
		"status_detail": _status_panel_ui.size if _status_panel_ui != null else Vector2.ZERO,
		"stat_pip": _stat_pip_panel.size if _stat_pip_panel != null else Vector2.ZERO,
		"job_top_placeholder": _job_top_placeholder.size if _job_top_placeholder != null else Vector2.ZERO,
		"job_list": _job_list_panel.size if _job_list_panel != null else Vector2.ZERO,
		"growth_bp": _growth_bp_panel.size if _growth_bp_panel != null else Vector2.ZERO,
	}


func has_background_texture() -> bool:
	return _bg_texture_rect != null and _bg_texture_rect.texture != null and _bg_texture_rect.visible


func get_feedback_text() -> String:
	return _last_feedback_text


func get_status_equip_panel() -> Panel:
	return _status_equip_panel


func get_config_panel() -> Panel:
	return _config_panel


func get_config_buttons() -> Array[Button]:
	return _config_buttons


func adjust_config_volume(channel: String, delta: int) -> int:
	var am: AudioManager = _resolve_audio_manager()
	if am == null:
		return AudioConfig.DEFAULT_VOLUME_STEP
	var next_step: int = AudioConfig.DEFAULT_VOLUME_STEP
	if channel == "bgm":
		next_step = AudioConfig.clamp_volume_step(am.get_bgm_volume_step() + delta)
		am.set_bgm_volume_step(next_step)
	elif channel == "sfx":
		next_step = AudioConfig.clamp_volume_step(am.get_sfx_volume_step() + delta)
		am.set_sfx_volume_step(next_step, true)
	_refresh_left_menu()
	return next_step


func get_selected_equip_slot_index() -> int:
	return _selected_equip_slot_idx


func get_equip_focus_pane() -> int:
	return _equip_focus_pane


func get_last_town_identify_count() -> int:
	return _last_town_identify_count


func get_status_equip_text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	if _status_equip_title_lbl != null:
		parts.append(_status_equip_title_lbl.text)
	for row: Dictionary in _status_equip_slot_rows:
		parts.append("%s %s" % [(row["slot_lbl"] as Label).text, (row["item_lbl"] as Label).text])
	for crow: Dictionary in _status_equip_cand_rows:
		var p: Panel = crow["panel"] as Panel
		if p != null and p.visible:
			parts.append((crow["label"] as Label).text)
	if _equip_compare_bar != null:
		parts.append(_equip_compare_bar.get_visible_text())
	return "\n".join(parts)


## =========================================================
## 시그널 연결 및 레이아웃 구축 (1280 x 720 고정 프레임)
## =========================================================

func _connect_signals() -> void:
	if game_state != null:
		if not game_state.mode_changed.is_connected(_on_mode_changed):
			game_state.mode_changed.connect(_on_mode_changed)
		if not game_state.transition_state_changed.is_connected(_on_transition_state_changed):
			game_state.transition_state_changed.connect(_on_transition_state_changed)

	if party_manager != null:
		if not party_manager.party_updated.is_connected(_refresh_all):
			party_manager.party_updated.connect(_refresh_all)
		if not party_manager.gold_changed.is_connected(_on_gold_changed):
			party_manager.gold_changed.connect(_on_gold_changed)

	if LocalizationManager != null and not LocalizationManager.locale_changed.is_connected(_on_locale_changed):
		LocalizationManager.locale_changed.connect(_on_locale_changed)


func _build_layout() -> void:
	# 0. 풀스크린 배경 레이어 (단색 폴백 -> 배경 텍스처 -> 반투명 딤)
	_fallback_bg = ColorRect.new()
	_fallback_bg.name = "FallbackBackground"
	_fallback_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fallback_bg.color = FALLBACK_BG_COLOR
	_fallback_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fallback_bg)

	_bg_texture_rect = TextureRect.new()
	_bg_texture_rect.name = "BackgroundTexture"
	_bg_texture_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg_texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg_texture_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_bg_texture_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_texture_rect.visible = false
	add_child(_bg_texture_rect)

	_dim_overlay = ColorRect.new()
	_dim_overlay.name = "BackgroundDimOverlay"
	_dim_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim_overlay.color = DIM_OVERLAY_COLOR
	_dim_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim_overlay.visible = false
	add_child(_dim_overlay)

	# 1. 중앙 고정 1280 x 720 스테이지 프레임
	_stage_frame = Control.new()
	_stage_frame.name = "FixedStageFrame"
	_stage_frame.anchor_left = 0.5
	_stage_frame.anchor_right = 0.5
	_stage_frame.anchor_top = 0.5
	_stage_frame.anchor_bottom = 0.5
	_stage_frame.offset_left = -STAGE_SIZE.x * 0.5
	_stage_frame.offset_right = STAGE_SIZE.x * 0.5
	_stage_frame.offset_top = -STAGE_SIZE.y * 0.5
	_stage_frame.offset_bottom = STAGE_SIZE.y * 0.5
	_stage_frame.custom_minimum_size = STAGE_SIZE
	_stage_frame.size = STAGE_SIZE
	_stage_frame.clip_contents = true
	_stage_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage_frame)

	# 2. 공용 우측 대형 스탠딩 일러스트 (최하위 레이어 — 모든 세부 패널 및 파티 바 뒤로 비쳐 보임)
	_build_standing_panel()

	# 3. 상단 좌측 위치명 박스 (280 x 44 고정)
	_location_panel = _make_fixed_panel("LocationBox", Vector2(20.0, 16.0), LOCATION_BOX_SIZE, BORDER_NORMAL, PANEL_BG, "panel_box_compact")
	_stage_frame.add_child(_location_panel)

	_title_label = _make_clipped_label(Vector2(14.0, 6.0), Vector2(252.0, 32.0), 20, UIPalette.ACCENT_GOLD)
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_location_panel.add_child(_title_label)

	# 3-B. 상단 중앙 조작 힌트 / 상태 바 (668 x 44 고정)
	_hint_panel = _make_fixed_panel("HintBar", Vector2(316.0, 16.0), Vector2(668.0, 44.0), BORDER_NORMAL, PANEL_BG_DARK, "panel_box_compact")
	_stage_frame.add_child(_hint_panel)

	_hint_label = _make_clipped_label(Vector2(14.0, 8.0), Vector2(640.0, 28.0), 13, UIPalette.TEXT_MUTED)
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_panel.add_child(_hint_label)

	# 3-C. 상단 우측 골드/세이브 상태 박스 (260 x 44 고정)
	_gold_panel = _make_fixed_panel("GoldBox", Vector2(1000.0, 16.0), Vector2(260.0, 44.0), BORDER_NORMAL, PANEL_BG, "panel_box_compact")
	_stage_frame.add_child(_gold_panel)

	_gold_label = _make_clipped_label(Vector2(12.0, 4.0), Vector2(148.0, 36.0), 15, UIPalette.ACCENT_GOLD)
	_gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gold_panel.add_child(_gold_label)

	_save_status_label = _make_clipped_label(Vector2(162.0, 4.0), Vector2(86.0, 36.0), 12, UIPalette.TEXT_MUTED)
	_save_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_save_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gold_panel.add_child(_save_status_label)

	# 4. 좌측 메뉴 패널 (260 x 360, 행당 높이 48px 고정) 및 설정 전용 패널 (560 x 380 고정)
	_build_left_menu_panel()
	_build_config_panel()

	# 5. 주점 하위 작업 영역 패널들 (스탠딩 상위 레이어 — 반투명 배경으로 스탠딩 비쳐 보임)
	_build_select_prompt_panel()
	_build_add_list_panel()
	_build_status_view_panels()
	_build_shared_stat_pip_panel()
	_build_job_change_panels()
	_build_growth_alloc_panels()

	# 6. P 키 디버그 액션 바 (1240 x 42 고정, 기본 숨김)
	_build_debug_bar()

	# 7. 공용 하단 6인 고정 파티 바 (PartyBarUI 단일 소스 재사용 — 1240 x 124)
	_build_party_bar()

	# 8. 공용 모달 팝업 (Notice 480x200 / Confirm 480x220)
	_modal_popup = ModalPopup.new()
	_modal_popup.name = "ModalPopup"
	add_child(_modal_popup)
	_modal_popup.setup(_get_asset_registry())

	# 9. 하위 호환 위젯 (SPEC-07.8.1 / SPEC-09.5 테스트 호환, 평소 숨김)
	_build_compat_nodes()


func _build_standing_panel() -> void:
	_standing_ui = StandingPortraitUI.new()
	_standing_ui.name = "StandingPortraitUI"
	_standing_ui.custom_minimum_size = STAGE_SIZE
	_standing_ui.size = STAGE_SIZE
	_standing_ui.visible = false
	_stage_frame.add_child(_standing_ui)


func _build_left_menu_panel() -> void:
	_left_menu_panel = _make_fixed_panel("LeftMenuPanel", Vector2(20.0, 84.0), LEFT_MENU_SIZE, BORDER_NORMAL, PANEL_BG)
	_stage_frame.add_child(_left_menu_panel)

	_left_menu_buttons.clear()
	for i: int in range(MAX_LEFT_MENU_ROWS):
		var btn: Button = Button.new()
		btn.name = "MenuRow_%d" % i
		btn.position = Vector2(12.0, 16.0 + float(i) * (LEFT_MENU_ROW_HEIGHT + 10.0))
		btn.custom_minimum_size = Vector2(236.0, LEFT_MENU_ROW_HEIGHT)
		btn.size = Vector2(236.0, LEFT_MENU_ROW_HEIGHT)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 16)
		var idx_capture: int = i
		btn.mouse_entered.connect(func() -> void:
			if idx_capture < _menu_entries.size() and not bool(_menu_entries[idx_capture].get("disabled", false)):
				_selected_menu_idx = idx_capture
				_refresh_left_menu_styles()
		)
		btn.pressed.connect(func() -> void:
			if game_state != null and game_state.is_transitioning:
				return
			if _modal_popup != null and _modal_popup.is_open():
				return
			if idx_capture < _menu_entries.size() and not bool(_menu_entries[idx_capture].get("disabled", false)):
				_selected_menu_idx = idx_capture
				_activate_left_menu_item()
		)
		_left_menu_panel.add_child(btn)
		_left_menu_buttons.append(btn)


func _build_config_panel() -> void:
	_config_panel = _make_fixed_panel("TownConfigPanel", Vector2(20.0, 84.0), CONFIG_PANEL_SIZE, BORDER_NORMAL, PANEL_BG)
	_config_panel.visible = false
	_stage_frame.add_child(_config_panel)

	_config_buttons.clear()
	for i: int in range(MAX_CONFIG_MENU_ROWS):
		var btn: Button = Button.new()
		btn.name = "ConfigRow_%d" % i
		btn.position = Vector2(12.0, 16.0 + float(i) * (LEFT_MENU_ROW_HEIGHT + 10.0))
		btn.custom_minimum_size = Vector2(CONFIG_PANEL_SIZE.x - 24.0, LEFT_MENU_ROW_HEIGHT)
		btn.size = Vector2(CONFIG_PANEL_SIZE.x - 24.0, LEFT_MENU_ROW_HEIGHT)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 16)
		var idx_capture: int = i
		btn.mouse_entered.connect(func() -> void:
			if idx_capture < _menu_entries.size() and not bool(_menu_entries[idx_capture].get("disabled", false)):
				_selected_menu_idx = idx_capture
				_refresh_left_menu_styles()
		)
		btn.pressed.connect(func() -> void:
			if game_state != null and game_state.is_transitioning:
				return
			if _modal_popup != null and _modal_popup.is_open():
				return
			if idx_capture < _menu_entries.size() and not bool(_menu_entries[idx_capture].get("disabled", false)):
				_selected_menu_idx = idx_capture
				var act_id: String = String(_menu_entries[idx_capture].get("id", ""))
				if act_id == "bgm_volume":
					var cur_b: int = _get_audio_bgm_step()
					adjust_config_volume("bgm", 1 if cur_b < AudioConfig.MAX_VOLUME_STEP else -AudioConfig.MAX_VOLUME_STEP)
				elif act_id == "sfx_volume":
					var cur_s: int = _get_audio_sfx_step()
					adjust_config_volume("sfx", 1 if cur_s < AudioConfig.MAX_VOLUME_STEP else -AudioConfig.MAX_VOLUME_STEP)
				else:
					_activate_left_menu_item()
		)
		_config_panel.add_child(btn)
		_config_buttons.append(btn)


func _build_select_prompt_panel() -> void:
	_select_prompt_panel = _make_fixed_panel("SelectPromptPanel", Vector2(20.0, 84.0), Vector2(640.0, 48.0), BORDER_ACTIVE, PANEL_BG, "panel_box_compact")
	_select_prompt_panel.visible = false
	_stage_frame.add_child(_select_prompt_panel)

	_select_prompt_label = _make_clipped_label(Vector2(16.0, 8.0), Vector2(608.0, 32.0), 15, UIPalette.ACCENT_GOLD)
	_select_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_select_prompt_panel.add_child(_select_prompt_label)


func _build_add_list_panel() -> void:
	_add_list_panel = _make_fixed_panel("TavernAddListPanel", Vector2(20.0, 84.0), ADD_LIST_SIZE, BORDER_NORMAL, PANEL_BG, "panel_box")
	_add_list_panel.visible = false
	_stage_frame.add_child(_add_list_panel)

	# 3열 헤더: 이름(220) | 직업(180) | Lv(80) — 골드 열 없음
	var header_bg: ColorRect = ColorRect.new()
	header_bg.position = Vector2(14.0, 12.0)
	header_bg.size = Vector2(ADD_LIST_SIZE.x - 28.0, 30.0)
	header_bg.color = UIPalette.SURFACE_SUB
	_add_list_panel.add_child(header_bg)

	_add_col_name_lbl = _make_clipped_label(Vector2(20.0, 14.0), Vector2(220.0, 24.0), 14, UIPalette.ACCENT_GOLD)
	_add_col_class_lbl = _make_clipped_label(Vector2(240.0, 14.0), Vector2(180.0, 24.0), 14, UIPalette.ACCENT_GOLD)
	_add_col_lv_lbl = _make_clipped_label(Vector2(420.0, 14.0), Vector2(80.0, 24.0), 14, UIPalette.ACCENT_GOLD)
	_add_col_lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_add_list_panel.add_child(_add_col_name_lbl)
	_add_list_panel.add_child(_add_col_class_lbl)
	_add_list_panel.add_child(_add_col_lv_lbl)

	_add_rows.clear()
	for i: int in range(ADD_LIST_VISIBLE_ROWS):
		var row_y: float = 48.0 + float(i) * 44.0
		var row_btn: Button = Button.new()
		row_btn.name = "AddRow_%d" % i
		row_btn.position = Vector2(12.0, row_y)
		row_btn.custom_minimum_size = Vector2(496.0, 38.0)
		row_btn.size = Vector2(496.0, 38.0)
		row_btn.focus_mode = Control.FOCUS_NONE
		row_btn.clip_contents = true

		var name_lbl: Label = _make_clipped_label(Vector2(8.0, 7.0), Vector2(220.0, 24.0), 14, Color(0.94, 0.95, 0.98))
		var cls_lbl: Label = _make_clipped_label(Vector2(228.0, 7.0), Vector2(180.0, 24.0), 14, Color(0.82, 0.88, 0.96))
		var lv_lbl: Label = _make_clipped_label(Vector2(408.0, 7.0), Vector2(80.0, 24.0), 14, Color(0.98, 0.90, 0.68))
		lv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row_btn.add_child(name_lbl)
		row_btn.add_child(cls_lbl)
		row_btn.add_child(lv_lbl)

		var vis_idx: int = i
		row_btn.pressed.connect(func() -> void:
			if _screen_state != ScreenState.TAVERN_ADD_LIST:
				return
			var abs_idx: int = _reserve_scroll_offset + vis_idx
			if party_manager != null and abs_idx >= 0 and abs_idx < party_manager.get_reserve_size():
				_selected_reserve_idx = abs_idx
				_enter_add_slot_selection()
		)
		_add_list_panel.add_child(row_btn)
		_add_rows.append({
			"btn": row_btn,
			"name_lbl": name_lbl,
			"class_lbl": cls_lbl,
			"lv_lbl": lv_lbl,
		})

	_add_empty_label = _make_clipped_label(Vector2(20.0, 170.0), Vector2(480.0, 40.0), 15, Color(0.70, 0.75, 0.84))
	_add_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_add_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_add_empty_label.visible = false
	_add_list_panel.add_child(_add_empty_label)


func _build_status_view_panels() -> void:
	_status_view_root = Control.new()
	_status_view_root.name = "TavernStatusView"
	_status_view_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_status_view_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_view_root.visible = false
	_stage_frame.add_child(_status_view_root)

	# 좌측 고정 메뉴 (200 x 240): SPEC-12 스펠 활성화 / 장비 비활성 자리 유지
	_status_dummy_panel = _make_fixed_panel("StatusDummyMenu", Vector2(20.0, 84.0), STATUS_DUMMY_SIZE, BORDER_NORMAL, PANEL_BG)
	_status_view_root.add_child(_status_dummy_panel)

	_status_dummy_spells_btn = _make_dummy_status_button(Vector2(14.0, 20.0), Vector2(172.0, 44.0))
	_status_dummy_spells_btn.disabled = false
	_status_dummy_spells_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_status_dummy_spells_btn.pressed.connect(func() -> void:
		if game_state != null and game_state.is_transitioning:
			return
		if _modal_popup != null and _modal_popup.is_open():
			return
		if _screen_state == ScreenState.TAVERN_STATUS_RESULT:
			_set_screen_state(ScreenState.TAVERN_STATUS_SPELLS)
	)
	_status_dummy_panel.add_child(_status_dummy_spells_btn)

	_status_dummy_equip_btn = _make_dummy_status_button(Vector2(14.0, 76.0), Vector2(172.0, 44.0))
	_status_dummy_equip_btn.disabled = false
	_status_dummy_equip_btn.mouse_filter = Control.MOUSE_FILTER_STOP
	_status_dummy_equip_btn.pressed.connect(func() -> void:
		if game_state != null and game_state.is_transitioning:
			return
		if _modal_popup != null and _modal_popup.is_open():
			return
		if _screen_state == ScreenState.TAVERN_STATUS_RESULT:
			_status_sub_menu_idx = 1
			_set_screen_state(ScreenState.TAVERN_STATUS_EQUIP)
	)
	_status_dummy_panel.add_child(_status_dummy_equip_btn)

	# SPEC-17: 공용 2-페이지 고정 상태창 (810 x 490, 스탠딩 상위 반투명 레이어)
	_status_panel_ui = StatusPanelUI.new()
	_status_panel_ui.name = "StatusPanelUI"
	_status_panel_ui.position = StatusPanelUI.PANEL_POS
	_status_view_root.add_child(_status_panel_ui)
	_status_panel_ui.setup(_get_asset_registry())
	_status_panel_ui.page_changed.connect(func(_new_page: int) -> void: _refresh_top_nav_hint())

	# SPEC-19: 공용 스펠 상세·사용 패널 (810 x 490, (242, 66), alpha = 0.91, 스크롤바 0개, 거점 컨텍스트)
	_spell_detail_panel = SpellDetailPanelUI.new()
	_spell_detail_panel.name = "SpellDetailPanelUI"
	_spell_detail_panel.position = SpellDetailPanelUI.PANEL_POS
	_spell_detail_panel.visible = false
	_status_view_root.add_child(_spell_detail_panel)
	_spell_detail_panel.setup(SpellDetailPanelUI.Context.TOWN, _get_asset_registry())
	_spell_detail_panel.sub_state_changed.connect(_on_spell_detail_sub_state_changed)
	_spell_detail_panel.party_switch_requested.connect(_on_spell_detail_party_switch)
	_spell_detail_panel.target_cursor_changed.connect(_on_spell_detail_target_changed)
	_spell_detail_panel.spell_cast_completed.connect(_on_spell_detail_cast_completed)
	_spell_detail_panel.closed.connect(_on_spell_detail_closed)

	# SPEC-13 + SPEC-18: 중앙 고정 [장비] 관리 패널 (760 x 450, 하단 Before/After 2행 비교 바)
	_status_equip_panel = _make_fixed_panel("StatusEquipPanel", Vector2(240.0, 84.0), STATUS_DETAIL_SIZE, BORDER_ACTIVE, PANEL_BG, "panel_box")
	_status_equip_panel.visible = false
	_status_view_root.add_child(_status_equip_panel)

	_status_equip_title_lbl = _make_clipped_label(Vector2(20.0, 12.0), Vector2(720.0, 28.0), 19, UIPalette.ACCENT_GOLD)
	_status_equip_panel.add_child(_status_equip_title_lbl)

	var eq_div1: ColorRect = ColorRect.new()
	eq_div1.position = Vector2(20.0, 44.0)
	eq_div1.size = Vector2(720.0, 2.0)
	eq_div1.color = UIPalette.BORDER_STRONG
	_status_equip_panel.add_child(eq_div1)

	# 좌측: 8부위 고정 슬롯 (x=20..356)
	_status_equip_slot_rows.clear()
	for i: int in range(EquipmentSystem.SLOT_KEYS.size()):
		var row_y: float = 54.0 + float(i) * 38.0
		var s_panel: Panel = _make_fixed_panel(
			"EquipSlotRow_%d" % i,
			Vector2(20.0, row_y),
			Vector2(336.0, 34.0),
			BORDER_NORMAL,
			ROW_BG_NORMAL
		)
		_status_equip_panel.add_child(s_panel)
		var slot_lbl: Label = _make_clipped_label(Vector2(10.0, 5.0), Vector2(108.0, 24.0), 13, Color(0.76, 0.86, 0.98))
		slot_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		s_panel.add_child(slot_lbl)
		var item_lbl: Label = _make_clipped_label(Vector2(120.0, 5.0), Vector2(208.0, 24.0), 13, Color(0.94, 0.95, 0.98))
		item_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		s_panel.add_child(item_lbl)
		_status_equip_slot_rows.append({
			"panel": s_panel,
			"slot_lbl": slot_lbl,
			"item_lbl": item_lbl,
		})

	# 우측: 선택 슬롯 장착 후보 인벤토리 목록 (x=372..740)
	_status_equip_cand_header_lbl = _make_clipped_label(Vector2(372.0, 52.0), Vector2(368.0, 24.0), 14, Color(0.68, 0.92, 1.0))
	_status_equip_panel.add_child(_status_equip_cand_header_lbl)

	_status_equip_cand_rows.clear()
	for j: int in range(7):
		var cy: float = 82.0 + float(j) * 39.0
		var c_panel: Panel = _make_fixed_panel(
			"EquipCandRow_%d" % j,
			Vector2(372.0, cy),
			Vector2(368.0, 35.0),
			BORDER_NORMAL,
			ROW_BG_NORMAL
		)
		_status_equip_panel.add_child(c_panel)
		var c_lbl: Label = _make_clipped_label(Vector2(10.0, 5.0), Vector2(348.0, 25.0), 13, Color(0.92, 0.94, 0.98))
		c_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		c_panel.add_child(c_lbl)
		_status_equip_cand_rows.append({
			"panel": c_panel,
			"label": c_lbl,
		})

	var eq_div2: ColorRect = ColorRect.new()
	eq_div2.position = Vector2(20.0, 362.0)
	eq_div2.size = Vector2(720.0, 2.0)
	eq_div2.color = UIPalette.BORDER_STRONG
	_status_equip_panel.add_child(eq_div2)

	# SPEC-18: 2행 고정 그리드 Before / After 비교 바 (높이 68px, panel_box_sub)
	_equip_compare_bar = EquipmentCompareBarUI.new()
	_equip_compare_bar.name = "EquipmentCompareBarUI"
	_equip_compare_bar.position = Vector2(20.0, 368.0)
	_equip_compare_bar.set_bar_width(720.0)
	_status_equip_panel.add_child(_equip_compare_bar)
	_equip_compare_bar.setup(_get_asset_registry())

	# SPEC-18: 2페이지 공용 장비 상세 패널 (810 x 490, (242, 66), alpha = 0.91)
	_equip_detail_panel = EquipmentDetailPanelUI.new()
	_equip_detail_panel.name = "EquipmentDetailPanelUI"
	_equip_detail_panel.position = EquipmentDetailPanelUI.PANEL_POS
	_equip_detail_panel.visible = false
	_status_view_root.add_child(_equip_detail_panel)
	_equip_detail_panel.setup(_get_asset_registry())
	_equip_detail_panel.page_changed.connect(func(_new_page: int) -> void: _refresh_top_nav_hint())
	_equip_detail_panel.closed.connect(_on_equip_detail_closed)


func _make_dummy_status_button(pos: Vector2, sz: Vector2) -> Button:
	var btn: Button = Button.new()
	btn.position = pos
	btn.custom_minimum_size = sz
	btn.size = sz
	btn.disabled = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.add_theme_font_size_override("font_size", 15)
	MenuStyleHelper.apply_item_style(btn, MenuStyleHelper.ItemState.DISABLED, null, _get_asset_registry())
	return btn


func _build_shared_stat_pip_panel() -> void:
	_stat_pip_panel = StatPipPanel.new()
	_stat_pip_panel.name = "SharedStatPipPanel"
	_stat_pip_panel.position = Vector2(20.0, 84.0)
	_stat_pip_panel.visible = false
	_stage_frame.add_child(_stat_pip_panel)
	_stat_pip_panel.setup(_get_asset_registry())


func _build_job_change_panels() -> void:
	_job_change_root = Control.new()
	_job_change_root.name = "TavernJobChangeView"
	_job_change_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_job_change_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_job_change_root.visible = false
	_stage_frame.add_child(_job_change_root)

	# 우측 상단 빈 예약 박스 (480 x 150 고정, 내용 비움)
	_job_top_placeholder = _make_fixed_panel("JobTopPlaceholder", Vector2(500.0, 84.0), JOB_TOP_PLACEHOLDER_SIZE, BORDER_NORMAL, PANEL_BG_DARK)
	_job_change_root.add_child(_job_top_placeholder)

	# 우측 하단 직업 목록 패널 (480 x 288 고정)
	_job_list_panel = _make_fixed_panel("JobListPanel", Vector2(500.0, 246.0), JOB_LIST_SIZE, BORDER_NORMAL, PANEL_BG)
	_job_change_root.add_child(_job_list_panel)

	_job_list_title = _make_clipped_label(Vector2(16.0, 10.0), Vector2(448.0, 26.0), 15, Color(1.0, 0.90, 0.62))
	_job_list_panel.add_child(_job_list_title)

	_job_list_buttons.clear()
	for i: int in range(JOB_LIST_VISIBLE_ROWS):
		var btn: Button = Button.new()
		btn.name = "JobRow_%d" % i
		btn.position = Vector2(14.0, 44.0 + float(i) * 46.0)
		btn.custom_minimum_size = Vector2(452.0, 40.0)
		btn.size = Vector2(452.0, 40.0)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.clip_text = true
		btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_size_override("font_size", 14)
		var vis_idx: int = i
		btn.pressed.connect(func() -> void:
			if _screen_state != ScreenState.TAVERN_JOB_CHANGE:
				return
			var abs_idx: int = _job_scroll_offset + vis_idx
			if abs_idx >= 0 and abs_idx < _job_classes.size():
				_selected_job_idx = abs_idx
				_refresh_job_change_view()
				_confirm_selected_job_change()
		)
		_job_list_panel.add_child(btn)
		_job_list_buttons.append(btn)


func _build_growth_alloc_panels() -> void:
	_growth_alloc_root = Control.new()
	_growth_alloc_root.name = "TavernGrowthAllocView"
	_growth_alloc_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_growth_alloc_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_growth_alloc_root.visible = false
	_stage_frame.add_child(_growth_alloc_root)

	# 우측 BP 조작 패널 (480 x 450 고정)
	_growth_bp_panel = _make_fixed_panel("GrowthBpPanel", Vector2(500.0, 84.0), GROWTH_BP_PANEL_SIZE, BORDER_NORMAL, PANEL_BG)
	_growth_alloc_root.add_child(_growth_bp_panel)

	_growth_bp_title = _make_clipped_label(Vector2(16.0, 14.0), Vector2(448.0, 30.0), 18, Color(1.0, 0.92, 0.66))
	_growth_bp_panel.add_child(_growth_bp_title)

	var divider: ColorRect = ColorRect.new()
	divider.position = Vector2(16.0, 50.0)
	divider.size = Vector2(448.0, 2.0)
	divider.color = Color(0.36, 0.42, 0.54, 0.85)
	_growth_bp_panel.add_child(divider)

	_growth_stat_rows.clear()
	for i: int in range(CharacterData.STAT_KEYS.size()):
		var row_y: float = 66.0 + float(i) * 60.0
		var row_panel: Panel = _make_fixed_panel(
			"GrowthRow_%d" % i,
			Vector2(16.0, row_y),
			Vector2(448.0, 50.0),
			BORDER_NORMAL,
			ROW_BG_NORMAL
		)
		_growth_bp_panel.add_child(row_panel)

		var stat_lbl: Label = _make_clipped_label(Vector2(12.0, 11.0), Vector2(80.0, 28.0), 15, Color(0.96, 0.96, 0.98))
		stat_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row_panel.add_child(stat_lbl)

		var detail_lbl: Label = _make_clipped_label(Vector2(96.0, 11.0), Vector2(226.0, 28.0), 14, Color(0.84, 0.90, 0.98))
		detail_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row_panel.add_child(detail_lbl)

		var minus_btn: Button = Button.new()
		minus_btn.text = "-"
		minus_btn.position = Vector2(330.0, 9.0)
		minus_btn.custom_minimum_size = Vector2(48.0, 32.0)
		minus_btn.size = Vector2(48.0, 32.0)
		minus_btn.focus_mode = Control.FOCUS_NONE
		var stat_idx_m: int = i
		minus_btn.pressed.connect(func() -> void:
			_selected_growth_stat_idx = stat_idx_m
			_adjust_pending_bp(-1)
		)
		row_panel.add_child(minus_btn)

		var plus_btn: Button = Button.new()
		plus_btn.text = "+"
		plus_btn.position = Vector2(386.0, 9.0)
		plus_btn.custom_minimum_size = Vector2(48.0, 32.0)
		plus_btn.size = Vector2(48.0, 32.0)
		plus_btn.focus_mode = Control.FOCUS_NONE
		var stat_idx_p: int = i
		plus_btn.pressed.connect(func() -> void:
			_selected_growth_stat_idx = stat_idx_p
			_adjust_pending_bp(1)
		)
		row_panel.add_child(plus_btn)

		_growth_stat_rows.append({
			"panel": row_panel,
			"stat_lbl": stat_lbl,
			"detail_lbl": detail_lbl,
			"minus_btn": minus_btn,
			"plus_btn": plus_btn,
		})


func _build_debug_bar() -> void:
	_debug_bar = _make_fixed_panel("DebugActionBar", Vector2(20.0, 538.0), DEBUG_BAR_SIZE, BORDER_DEBUG, DEBUG_BG)
	_debug_bar.visible = false
	if not is_debug_bar_enabled():
		_debug_bar.process_mode = Node.PROCESS_MODE_DISABLED
	_stage_frame.add_child(_debug_bar)

	_debug_title_lbl = _make_clipped_label(Vector2(14.0, 8.0), Vector2(90.0, 26.0), 14, Color(1.0, 0.56, 0.56))
	_debug_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_debug_bar.add_child(_debug_title_lbl)

	_debug_target_lbl = _make_clipped_label(Vector2(108.0, 8.0), Vector2(220.0, 26.0), 13, Color(1.0, 0.90, 0.72))
	_debug_target_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_debug_bar.add_child(_debug_target_lbl)

	_debug_exp_btn = _make_debug_button(Vector2(340.0, 6.0), Vector2(200.0, 30.0))
	_debug_exp_btn.pressed.connect(func() -> void: debug_add_exp(1000))
	_debug_bar.add_child(_debug_exp_btn)

	_debug_drain_btn = _make_debug_button(Vector2(554.0, 6.0), Vector2(220.0, 30.0))
	_debug_drain_btn.pressed.connect(func() -> void: debug_drain_level(1))
	_debug_bar.add_child(_debug_drain_btn)

	_debug_life_btn = _make_debug_button(Vector2(788.0, 6.0), Vector2(220.0, 30.0))
	_debug_life_btn.pressed.connect(func() -> void: debug_toggle_life_state())
	_debug_bar.add_child(_debug_life_btn)

	_debug_auto_heal_btn = _make_debug_button(Vector2(1022.0, 6.0), Vector2(204.0, 30.0))
	_debug_auto_heal_btn.pressed.connect(func() -> void: on_camp_auto_heal_pressed())
	_debug_bar.add_child(_debug_auto_heal_btn)


func _make_debug_button(pos: Vector2, sz: Vector2) -> Button:
	var btn: Button = Button.new()
	btn.position = pos
	btn.custom_minimum_size = sz
	btn.size = sz
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 13)
	var style: StyleBoxFlat = UIStyleKit.make_flat_accent_style(UIPalette.SURFACE_SUB, UIPalette.STATUS_DANGER, 1)
	btn.add_theme_stylebox_override("normal", style)
	btn.add_theme_stylebox_override("hover", UIStyleKit.make_flat_accent_style(UIPalette.SURFACE_SUB, UIPalette.ACCENT_GOLD, 2))
	btn.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	return btn


func _build_party_bar() -> void:
	_party_bar_ui = PartyBarUI.new()
	_party_bar_ui.name = "PartyBarUI"
	_party_bar_ui.position = Vector2(20.0, 584.0)
	_party_bar_ui.slot_clicked.connect(_on_party_slot_clicked)
	_party_bar_ui.slot_hovered.connect(_on_party_slot_hovered)
	_stage_frame.add_child(_party_bar_ui)
	_party_bar_ui.setup(_get_asset_registry())
	_party_cards = _party_bar_ui.get_slot_cards()


func _build_compat_nodes() -> void:
	# 기존 SPEC-07.8.1 / SPEC-09.5 테스트와의 무손실 회귀 호환을 위한 비표시 참조 노드
	_compat_holder = Control.new()
	_compat_holder.name = "CompatHolder"
	_compat_holder.visible = false
	add_child(_compat_holder)

	_depart_btn = Button.new()
	_forest_depart_btn = Button.new()
	_party_manage_btn = Button.new()
	_compat_holder.add_child(_depart_btn)
	_compat_holder.add_child(_forest_depart_btn)
	_compat_holder.add_child(_party_manage_btn)

	_party_manage_ui = PartyManageUI.new()
	_party_manage_ui.name = "PartyManageUI"
	_party_manage_ui.setup(game_state, party_manager)
	_party_manage_ui.closed.connect(_on_party_manage_closed)
	add_child(_party_manage_ui)


## =========================================================
## 상태 전환 및 화면 갱신
## =========================================================

func _set_screen_state(new_state: ScreenState) -> void:
	var prev_state: ScreenState = _screen_state
	if _equip_detail_panel != null and _equip_detail_panel.is_open() and new_state != ScreenState.TAVERN_STATUS_EQUIP:
		_equip_detail_panel.close_panel()
	_screen_state = new_state
	_selected_menu_idx = 0
	_ensure_valid_party_slot()

	if _screen_state == ScreenState.TAVERN_ADD_LIST:
		_selected_reserve_idx = clampi(_selected_reserve_idx, 0, maxi(0, _get_reserve_size() - 1))
	elif _screen_state == ScreenState.TAVERN_ADD_SLOT:
		_selected_empty_slot_idx = _find_first_empty_slot()
	elif _screen_state == ScreenState.TAVERN_JOB_CHANGE:
		_selected_job_idx = 0
		_job_scroll_offset = 0
		_reload_job_classes()
	elif _screen_state == ScreenState.TAVERN_GROWTH_ALLOC:
		_selected_growth_stat_idx = 0
		_pending_bp_alloc.clear()
	elif _screen_state == ScreenState.TAVERN_STATUS_RESULT:
		_status_sub_menu_idx = 0
		if _status_panel_ui != null and not (prev_state in [ScreenState.TAVERN_STATUS_SPELLS, ScreenState.TAVERN_STATUS_EQUIP]):
			_status_panel_ui.reset_view_state()
	elif _screen_state == ScreenState.TAVERN_STATUS_SPELLS:
		if prev_state != ScreenState.TAVERN_STATUS_SPELLS:
			_spell_panel_reset_pending = true
	elif _screen_state == ScreenState.TAVERN_STATUS_EQUIP:
		_selected_equip_slot_idx = 0
		_selected_equip_cand_idx = 0
		_equip_cand_scroll = 0
		_equip_focus_pane = 0

	_refresh_all()


func _refresh_all() -> void:
	if _title_label == null:
		return

	_refresh_header()
	_refresh_visibility()
	_refresh_left_menu()
	_refresh_standing_panel()
	_refresh_party_cards()
	_refresh_debug_bar()

	match _screen_state:
		ScreenState.TAVERN_ADD_LIST, ScreenState.TAVERN_ADD_SLOT:
			_refresh_add_list_view()
		ScreenState.TAVERN_REMOVE_SELECT, ScreenState.TAVERN_STATUS_SELECT, ScreenState.TAVERN_JOB_SELECT, ScreenState.TAVERN_GROWTH_SELECT:
			_refresh_select_prompt()
		ScreenState.TAVERN_STATUS_RESULT:
			_refresh_status_result_view()
		ScreenState.TAVERN_STATUS_SPELLS:
			_refresh_status_result_view()
			_refresh_status_spells_view()
		ScreenState.TAVERN_STATUS_EQUIP:
			_refresh_status_result_view()
			_refresh_status_equip_view()
		ScreenState.TAVERN_JOB_CHANGE:
			_refresh_job_change_view()
		ScreenState.TAVERN_GROWTH_ALLOC:
			_refresh_growth_alloc_view()


func _refresh_header() -> void:
	# 상단 좌측 위치명 박스: TOWN_* -> 마을명, TAVERN_* -> 임시 주점명 (숨기지 않고 유지)
	if _is_tavern_state(_screen_state):
		_title_label.text = LocalizationManager.t("UI_TAVERN_NAME")
	else:
		_title_label.text = _get_current_town_name()

	_refresh_top_nav_hint()

	var current_gold: int = party_manager.gold if party_manager != null else 0
	_gold_label.text = LocalizationManager.t("UI_TOWN_GOLD", {"gold": current_gold})

	var has_save: bool = save_manager != null and save_manager.has_save_file()
	_save_status_label.text = LocalizationManager.t("UI_TOWN_SAVE_EXISTS" if has_save else "UI_TOWN_SAVE_NONE")


## SPEC-18: 상단 중앙 단일 네비게이션 바 동적 갱신 (상태/페이지/포커스/디버그 빌드 분기 일원화).
func _refresh_top_nav_hint() -> void:
	if _hint_label == null:
		return
	if _equip_detail_panel != null and _equip_detail_panel.is_open():
		var is_p2: bool = (_equip_detail_panel.get_current_page() == EquipmentDetailPanelUI.Page.AFFINITY)
		_hint_label.text = LocalizationManager.t("UI_NAV_EQUIP_DETAIL_P2" if is_p2 else "UI_NAV_EQUIP_DETAIL_P1")
		return

	match _screen_state:
		ScreenState.TOWN_MAIN, ScreenState.TAVERN_MAIN:
			var base_hint: String = LocalizationManager.t("UI_NAV_TOWN_MAIN")
			if is_debug_bar_enabled():
				base_hint += LocalizationManager.t("UI_NAV_DEBUG_SUFFIX")
			_hint_label.text = base_hint
		ScreenState.TOWN_CONFIG:
			_hint_label.text = LocalizationManager.t("UI_NAV_TOWN_CONFIG")
		ScreenState.TOWN_WORLD_MAP:
			_hint_label.text = LocalizationManager.t("UI_NAV_WORLD_MAP")
		ScreenState.TAVERN_ADD_LIST:
			_hint_label.text = LocalizationManager.t("UI_NAV_ADD_LIST")
		ScreenState.TAVERN_ADD_SLOT:
			_hint_label.text = LocalizationManager.t("UI_NAV_ADD_SLOT")
		ScreenState.TAVERN_REMOVE_SELECT, ScreenState.TAVERN_STATUS_SELECT, ScreenState.TAVERN_JOB_SELECT, ScreenState.TAVERN_GROWTH_SELECT:
			_hint_label.text = LocalizationManager.t("UI_NAV_PARTY_SELECT")
		ScreenState.TAVERN_STATUS_RESULT:
			var on_p2: bool = _status_panel_ui != null and _status_panel_ui.get_current_page() == StatusPanelUI.Page.MATRIX
			_hint_label.text = LocalizationManager.t("UI_NAV_STATUS_P2" if on_p2 else "UI_NAV_STATUS_P1")
		ScreenState.TAVERN_STATUS_SPELLS:
			var sub_st: int = _spell_detail_panel.get_sub_state() if _spell_detail_panel != null else SpellDetailPanelUI.SubState.TIER_SELECT
			if sub_st == SpellDetailPanelUI.SubState.TARGET_SELECT:
				_hint_label.text = LocalizationManager.t("UI_NAV_SPELL_TARGET")
			elif sub_st == SpellDetailPanelUI.SubState.SPELL_SELECT:
				_hint_label.text = LocalizationManager.t("UI_NAV_SPELL_LIST")
			else:
				_hint_label.text = LocalizationManager.t("UI_NAV_SPELL_TIER")
		ScreenState.TAVERN_STATUS_EQUIP:
			_hint_label.text = LocalizationManager.t(
				"UI_NAV_EQUIP_CANDIDATE" if _equip_focus_pane == 1 else "UI_NAV_EQUIP_SLOT"
			)
		ScreenState.TAVERN_JOB_CHANGE:
			_hint_label.text = LocalizationManager.t("UI_NAV_JOB_CHANGE")
		ScreenState.TAVERN_GROWTH_ALLOC:
			_hint_label.text = LocalizationManager.t("UI_NAV_BP_ALLOC")
		_:
			_hint_label.text = LocalizationManager.t("UI_NAV_TOWN_MAIN")


func _refresh_visibility() -> void:
	var show_left_menu: bool = _screen_state in [
		ScreenState.TOWN_MAIN,
		ScreenState.TOWN_WORLD_MAP,
		ScreenState.TAVERN_MAIN,
	]
	var show_config_panel: bool = (_screen_state == ScreenState.TOWN_CONFIG)
	var show_select_prompt: bool = _screen_state in [
		ScreenState.TAVERN_REMOVE_SELECT,
		ScreenState.TAVERN_STATUS_SELECT,
		ScreenState.TAVERN_JOB_SELECT,
		ScreenState.TAVERN_GROWTH_SELECT,
	]
	var show_add_list: bool = _screen_state in [ScreenState.TAVERN_ADD_LIST, ScreenState.TAVERN_ADD_SLOT]
	var show_status_result: bool = _screen_state in [ScreenState.TAVERN_STATUS_RESULT, ScreenState.TAVERN_STATUS_SPELLS, ScreenState.TAVERN_STATUS_EQUIP]
	var show_job_change: bool = (_screen_state == ScreenState.TAVERN_JOB_CHANGE)
	var show_growth_alloc: bool = (_screen_state == ScreenState.TAVERN_GROWTH_ALLOC)
	# 주점 선택·상태·스펠·전직·성장 하위 화면에서는 스탠딩을 항상 하위 레이어에 표시
	var show_standing: bool = (
		show_select_prompt
		or show_add_list
		or show_status_result
		or show_job_change
		or show_growth_alloc
	)

	_location_panel.visible = true
	_party_bar_ui.visible = true
	_left_menu_panel.visible = show_left_menu
	if _config_panel != null:
		_config_panel.visible = show_config_panel
	_select_prompt_panel.visible = show_select_prompt
	_standing_ui.visible = show_standing
	_add_list_panel.visible = show_add_list
	_status_view_root.visible = show_status_result
	if _status_panel_ui != null:
		_status_panel_ui.visible = (_screen_state == ScreenState.TAVERN_STATUS_RESULT)
	if _spell_detail_panel != null:
		_spell_detail_panel.visible = (_screen_state == ScreenState.TAVERN_STATUS_SPELLS)
	if _status_equip_panel != null:
		var detail_open: bool = _equip_detail_panel != null and _equip_detail_panel.is_open()
		_status_equip_panel.visible = (_screen_state == ScreenState.TAVERN_STATUS_EQUIP) and not detail_open
	_stat_pip_panel.visible = show_job_change or show_growth_alloc
	_job_change_root.visible = show_job_change
	_growth_alloc_root.visible = show_growth_alloc


func _refresh_left_menu() -> void:
	_menu_entries.clear()
	var has_save: bool = save_manager != null and save_manager.has_save_file()

	match _screen_state:
		ScreenState.TOWN_MAIN:
			_menu_entries = [
				{"id": "tavern", "label": LocalizationManager.t("UI_TOWN_MENU_TAVERN"), "disabled": false},
				{"id": "inn", "label": LocalizationManager.t("UI_TOWN_MENU_INN"), "disabled": false},
				{"id": "config", "label": LocalizationManager.t("UI_TOWN_MENU_CONFIG"), "disabled": false},
				{"id": "world_map", "label": LocalizationManager.t("UI_TOWN_MENU_WORLD_MAP"), "disabled": false},
			]
		ScreenState.TOWN_CONFIG:
			_menu_entries = [
				{"id": "save", "label": LocalizationManager.t("UI_TOWN_SAVE"), "disabled": false},
				{"id": "load", "label": LocalizationManager.t("UI_TOWN_LOAD"), "disabled": not has_save},
				{"id": "reset", "label": LocalizationManager.t("UI_TOWN_RESET"), "disabled": false},
				{"id": "language", "label": _format_language_button_text(), "disabled": false},
				{"id": "bgm_volume", "label": _format_volume_row_text("UI_SETTINGS_BGM_VOLUME", _get_audio_bgm_step()), "disabled": false},
				{"id": "sfx_volume", "label": _format_volume_row_text("UI_SETTINGS_SFX_VOLUME", _get_audio_sfx_step()), "disabled": false},
			]
		ScreenState.TOWN_WORLD_MAP:
			_menu_entries = [
				{"id": "depart_crypt", "label": _format_depart_button_text("DUNGEON_CRYPT_NAME"), "disabled": false},
				{"id": "depart_forest", "label": _format_depart_button_text("DUNGEON_EMERALD_FOREST_NAME"), "disabled": false},
				{"id": "depart_arena_gpt", "label": _format_depart_button_text("DUNGEON_ARENA_GPT_NAME"), "disabled": false},
			]
		ScreenState.TAVERN_MAIN:
			_menu_entries = [
				{"id": "tavern_add", "label": LocalizationManager.t("UI_TAVERN_MENU_ADD"), "disabled": false},
				{"id": "tavern_remove", "label": LocalizationManager.t("UI_TAVERN_MENU_REMOVE"), "disabled": false},
				{"id": "tavern_status", "label": LocalizationManager.t("UI_TAVERN_MENU_STATUS"), "disabled": false},
				{"id": "tavern_job", "label": LocalizationManager.t("UI_TAVERN_MENU_JOB"), "disabled": false},
				{"id": "tavern_growth", "label": LocalizationManager.t("UI_TAVERN_MENU_GROWTH"), "disabled": false},
			]

	if not _menu_entries.is_empty():
		_selected_menu_idx = clampi(_selected_menu_idx, 0, _menu_entries.size() - 1)
		if bool(_menu_entries[_selected_menu_idx].get("disabled", false)):
			for i: int in range(_menu_entries.size()):
				if not bool(_menu_entries[i].get("disabled", false)):
					_selected_menu_idx = i
					break

	_refresh_left_menu_styles()


func _refresh_left_menu_styles() -> void:
	var reg: AssetRegistry = _get_asset_registry()
	var target_buttons: Array[Button] = _config_buttons if _screen_state == ScreenState.TOWN_CONFIG else _left_menu_buttons
	for i: int in range(target_buttons.size()):
		var btn: Button = target_buttons[i]
		if i >= _menu_entries.size():
			btn.visible = false
			continue
		btn.visible = true
		var entry: Dictionary = _menu_entries[i]
		var is_disabled: bool = bool(entry.get("disabled", false))
		var is_selected: bool = (i == _selected_menu_idx) and not is_disabled
		MenuStyleHelper.apply_menu_button_style(btn, String(entry.get("label", "")), is_selected, is_disabled, null, reg)


func _refresh_standing_panel() -> void:
	if _standing_ui == null or not _standing_ui.visible:
		return

	var ch: CharacterData = null
	if _screen_state in [ScreenState.TAVERN_ADD_LIST, ScreenState.TAVERN_ADD_SLOT]:
		ch = _get_selected_reserve_member()
	else:
		ch = _get_focused_party_member()

	_standing_ui.setup(game_state.asset_registry if game_state != null else null)
	_standing_ui.set_character(ch)


func _refresh_party_cards() -> void:
	if party_manager == null or _party_bar_ui == null:
		return

	_ensure_valid_party_slot()
	var in_party_select: bool = _screen_state in [
		ScreenState.TAVERN_REMOVE_SELECT,
		ScreenState.TAVERN_STATUS_SELECT,
		ScreenState.TAVERN_JOB_SELECT,
		ScreenState.TAVERN_GROWTH_SELECT,
	]
	var in_add_slot: bool = (_screen_state == ScreenState.TAVERN_ADD_SLOT)
	var highlight_member: bool = in_party_select or _screen_state in [
		ScreenState.TAVERN_STATUS_RESULT,
		ScreenState.TAVERN_STATUS_SPELLS,
		ScreenState.TAVERN_STATUS_EQUIP,
		ScreenState.TAVERN_JOB_CHANGE,
		ScreenState.TAVERN_GROWTH_ALLOC,
	] or is_debug_bar_visible()

	var focused_slot: int = -1
	var focus_border_col: Color = PartyBarUI.BORDER_ACTIVE
	var in_spell_target: bool = (
		_screen_state == ScreenState.TAVERN_STATUS_SPELLS
		and _spell_detail_panel != null
		and _spell_detail_panel.get_sub_state() == SpellDetailPanelUI.SubState.TARGET_SELECT
	)
	if in_add_slot:
		focused_slot = _selected_empty_slot_idx
		focus_border_col = PartyBarUI.BORDER_HEAL
	elif in_spell_target:
		focused_slot = _spell_detail_panel.get_selected_target_slot()
		focus_border_col = PartyBarUI.BORDER_HEAL
	elif highlight_member:
		focused_slot = _selected_party_idx
		focus_border_col = PartyBarUI.BORDER_ACTIVE

	_party_bar_ui.setup(game_state.asset_registry if game_state != null else null)
	_party_bar_ui.refresh_slots(party_manager.get_slots(), focused_slot, focus_border_col)


func _refresh_select_prompt() -> void:
	match _screen_state:
		ScreenState.TAVERN_REMOVE_SELECT:
			_select_prompt_label.text = LocalizationManager.t("UI_TAVERN_REMOVE_PROMPT")
		ScreenState.TAVERN_STATUS_SELECT:
			_select_prompt_label.text = LocalizationManager.t("UI_TAVERN_STATUS_PROMPT")
		ScreenState.TAVERN_JOB_SELECT:
			_select_prompt_label.text = LocalizationManager.t("UI_TAVERN_JOB_PROMPT")
		ScreenState.TAVERN_GROWTH_SELECT:
			_select_prompt_label.text = LocalizationManager.t("UI_TAVERN_GROWTH_PROMPT")


func _refresh_add_list_view() -> void:
	_add_col_name_lbl.text = LocalizationManager.t("UI_TAVERN_ADD_COL_NAME")
	_add_col_class_lbl.text = LocalizationManager.t("UI_TAVERN_ADD_COL_CLASS")
	_add_col_lv_lbl.text = LocalizationManager.t("UI_TAVERN_ADD_COL_LV")

	var reserves: Array[CharacterData] = party_manager.get_reserve_members() if party_manager != null else []
	var count: int = reserves.size()
	_add_empty_label.visible = (count == 0)
	_add_empty_label.text = LocalizationManager.t("UI_TAVERN_RESERVE_EMPTY")

	if count == 0:
		_selected_reserve_idx = 0
		_reserve_scroll_offset = 0
	else:
		_selected_reserve_idx = clampi(_selected_reserve_idx, 0, count - 1)
		if _selected_reserve_idx < _reserve_scroll_offset:
			_reserve_scroll_offset = _selected_reserve_idx
		elif _selected_reserve_idx >= _reserve_scroll_offset + ADD_LIST_VISIBLE_ROWS:
			_reserve_scroll_offset = _selected_reserve_idx - ADD_LIST_VISIBLE_ROWS + 1

	var db: DataDB = _get_data_db()
	for i: int in range(ADD_LIST_VISIBLE_ROWS):
		var row: Dictionary = _add_rows[i]
		var btn: Button = row["btn"] as Button
		var abs_idx: int = _reserve_scroll_offset + i
		if abs_idx >= count:
			btn.visible = false
			continue
		btn.visible = true
		var ch: CharacterData = reserves[abs_idx]
		var is_sel: bool = (abs_idx == _selected_reserve_idx)
		(row["name_lbl"] as Label).text = ("▶ " if is_sel else "   ") + ch.display_name
		(row["class_lbl"] as Label).text = _get_class_display_name(ch.class_id, db)
		(row["lv_lbl"] as Label).text = "Lv.%d" % ch.level
		(row["name_lbl"] as Label).add_theme_color_override("font_color", UIPalette.BG_DIM if is_sel else UIPalette.TEXT_PRIMARY)
		(row["class_lbl"] as Label).add_theme_color_override("font_color", UIPalette.BG_DIM if is_sel else UIPalette.TEXT_MUTED)
		(row["lv_lbl"] as Label).add_theme_color_override("font_color", UIPalette.BG_DIM if is_sel else UIPalette.ACCENT_GOLD)
		MenuStyleHelper.apply_item_style(
			btn,
			MenuStyleHelper.ItemState.FOCUSED if is_sel else MenuStyleHelper.ItemState.NORMAL,
			null,
			_get_asset_registry()
		)


func _refresh_status_result_view() -> void:
	var reg: AssetRegistry = _get_asset_registry()
	MenuStyleHelper.apply_menu_button_style(
		_status_dummy_spells_btn,
		LocalizationManager.t("UI_TAVERN_STATUS_SPELLS"),
		_status_sub_menu_idx == 0,
		false,
		null,
		reg
	)
	MenuStyleHelper.apply_menu_button_style(
		_status_dummy_equip_btn,
		LocalizationManager.t("UI_TAVERN_STATUS_EQUIP"),
		_status_sub_menu_idx == 1,
		false,
		null,
		reg
	)

	var ch: CharacterData = _get_focused_party_member()
	if ch == null or _status_panel_ui == null:
		return
	_status_panel_ui.setup(reg)
	_status_panel_ui.set_character(ch, _get_data_db(), _equipment_system, _skill_engine, _spell_system)


## SPEC-19: 주점 상태창 [스펠] 공용 SpellDetailPanelUI 갱신 (거점 컨텍스트)
func _refresh_status_spells_view() -> void:
	if _spell_detail_panel == null or party_manager == null:
		return
	var ch: CharacterData = _get_focused_party_member()
	if ch == null:
		return
	var should_reset: bool = _spell_panel_reset_pending
	_spell_panel_reset_pending = false
	_spell_detail_panel.setup(SpellDetailPanelUI.Context.TOWN, _get_asset_registry())
	_spell_detail_panel.set_character(ch, _get_data_db(), party_manager.get_slots(), _spell_system, should_reset)
	_refresh_top_nav_hint()
	_refresh_party_cards()


## SPEC-13 I09: 주점 상태창 [장비] 관리 패널 갱신 (8부위 슬롯 + 후보 목록 + 스탯 변화/불가 사유 미리보기)
func _refresh_status_equip_view() -> void:
	if _status_equip_panel == null or party_manager == null:
		return
	var ch: CharacterData = _get_focused_party_member()
	if ch == null:
		return
	var db: DataDB = _get_data_db()
	_status_equip_title_lbl.text = LocalizationManager.t("UI_EQUIP_PANEL_TITLE", {"name": ch.display_name})
	_refresh_top_nav_hint()

	# 1. 좌측 8부위 슬롯 렌더링
	_selected_equip_slot_idx = clampi(_selected_equip_slot_idx, 0, EquipmentSystem.SLOT_KEYS.size() - 1)
	for i: int in range(EquipmentSystem.SLOT_KEYS.size()):
		var sk: String = EquipmentSystem.SLOT_KEYS[i]
		var row: Dictionary = _status_equip_slot_rows[i]
		var pnl: Panel = row["panel"] as Panel
		var slot_lbl: Label = row["slot_lbl"] as Label
		var item_lbl: Label = row["item_lbl"] as Label
		var is_sel: bool = (i == _selected_equip_slot_idx)
		var active_pane: bool = (_equip_focus_pane == 0)
		var prefix: String = MenuStyleHelper.ARROW_PREFIX if is_sel else MenuStyleHelper.IDLE_PREFIX
		slot_lbl.text = prefix + LocalizationManager.t(EquipmentSystem.get_slot_name_key(sk))

		var slot_token: String = String(ch.equipped_slots.get(sk, ""))
		var inst: Dictionary = ch.get_equipped_instance(sk)
		if sk == "sub_hand" and slot_token == EquipmentSystem.OCCUPIED_BY_MAIN:
			item_lbl.text = LocalizationManager.t("UI_EQUIP_OCCUPIED_BY_MAIN")
			item_lbl.add_theme_color_override("font_color", UIPalette.BG_DIM if (is_sel and active_pane) else UIPalette.TEXT_DISABLED)
		elif inst.is_empty():
			item_lbl.text = LocalizationManager.t("UI_EQUIP_EMPTY_SLOT")
			item_lbl.add_theme_color_override("font_color", UIPalette.BG_DIM if (is_sel and active_pane) else UIPalette.TEXT_MUTED)
		else:
			var disp: String = LocalizationManager.t(_identify_service.get_display_name_key(inst, db))
			var cursed_locked: bool = _equipment_system.is_slot_cursed_locked(ch, sk, _skill_engine, db)
			if cursed_locked:
				item_lbl.text = "%s %s" % [disp, LocalizationManager.t("UI_EQUIP_CURSED_TAG")]
				item_lbl.add_theme_color_override("font_color", UIPalette.BG_DIM if (is_sel and active_pane) else UIPalette.STATUS_CURSE)
			else:
				item_lbl.text = disp
				item_lbl.add_theme_color_override("font_color", UIPalette.BG_DIM if (is_sel and active_pane) else UIPalette.TEXT_PRIMARY)

		slot_lbl.add_theme_color_override("font_color", UIPalette.BG_DIM if (is_sel and active_pane) else (UIPalette.STATUS_SUCCESS if is_sel else UIPalette.TEXT_MUTED))
		if is_sel and active_pane:
			MenuStyleHelper.apply_item_style(pnl, MenuStyleHelper.ItemState.FOCUSED, null, _get_asset_registry())
		elif is_sel:
			pnl.add_theme_stylebox_override("panel", UIStyleKit.make_flat_accent_style(UIPalette.SURFACE_SUB, UIPalette.STATUS_SUCCESS, 2))
		else:
			MenuStyleHelper.apply_item_style(pnl, MenuStyleHelper.ItemState.NORMAL, null, _get_asset_registry())

	# 2. 선택 슬롯의 후보 목록 구성
	var cur_slot: String = EquipmentSystem.SLOT_KEYS[_selected_equip_slot_idx]
	_status_equip_cand_header_lbl.text = LocalizationManager.t("UI_EQUIP_CAND_HEADER", {
		"slot": LocalizationManager.t(EquipmentSystem.get_slot_name_key(cur_slot)),
	})
	_equip_candidates.clear()

	var cur_inst: Dictionary = ch.get_equipped_instance(cur_slot)
	if not cur_inst.is_empty():
		var is_cursed: bool = _equipment_system.is_slot_cursed_locked(ch, cur_slot, _skill_engine, db)
		_equip_candidates.append({
			"kind": "unequip",
			"cursed_locked": is_cursed,
			"ok": true,
			"reason_key": "",
			"instance": {},
		})

	if db != null and db.is_loaded():
		var dual_ok: bool = _equipment_system.has_dual_wield(ch, _skill_engine, db)
		for inv_entry: Dictionary in party_manager.party_inventory.items:
			var it_id: String = String(inv_entry.get("item_id", ""))
			if it_id.is_empty() or not db.has_item(it_id):
				continue
			var it_def: Dictionary = db.get_item(it_id)
			if String(it_def.get("category", "")) != "equipment":
				continue
			# 해당 슬롯 타입과 일치하거나 sub_hand 한손무기(이도류 안내 포함) 후보로 노출
			var stype: String = String(it_def.get("slot_type", ""))
			var slot_match: bool = _equipment_system.is_slot_compatible(cur_slot, it_def, true)
			if not slot_match:
				continue
			var check: Dictionary = _equipment_system.can_equip(ch, it_def, _skill_engine, db, cur_slot)
			# 이도류 미보유 시 sub_hand 한손무기도 비활성(사유 안내)로 표시
			if cur_slot == "sub_hand" and stype == "main_hand" and not dual_ok and bool(check.get("ok", false)):
				check = {"ok": false, "reason_key": "ERR_EQUIP_NEED_DUAL_WIELD"}
			_equip_candidates.append({
				"kind": "equip",
				"instance": inv_entry,
				"item_def": it_def,
				"ok": bool(check.get("ok", false)),
				"reason_key": String(check.get("reason_key", "")),
			})

	var cand_count: int = _equip_candidates.size()
	if cand_count == 0:
		_selected_equip_cand_idx = 0
		_equip_cand_scroll = 0
	else:
		_selected_equip_cand_idx = clampi(_selected_equip_cand_idx, 0, cand_count - 1)
		if _selected_equip_cand_idx < _equip_cand_scroll:
			_equip_cand_scroll = _selected_equip_cand_idx
		elif _selected_equip_cand_idx >= _equip_cand_scroll + _status_equip_cand_rows.size():
			_equip_cand_scroll = _selected_equip_cand_idx - _status_equip_cand_rows.size() + 1

	for j: int in range(_status_equip_cand_rows.size()):
		var crow: Dictionary = _status_equip_cand_rows[j]
		var cpnl: Panel = crow["panel"] as Panel
		var clbl: Label = crow["label"] as Label
		var abs_j: int = _equip_cand_scroll + j
		if abs_j >= cand_count:
			cpnl.visible = false
			continue
		cpnl.visible = true
		var cand: Dictionary = _equip_candidates[abs_j]
		var is_sel_c: bool = (_equip_focus_pane == 1 and abs_j == _selected_equip_cand_idx)
		var is_ok: bool = bool(cand.get("ok", false))
		var prefix_c: String = MenuStyleHelper.ARROW_PREFIX if is_sel_c else MenuStyleHelper.IDLE_PREFIX
		if String(cand.get("kind", "")) == "unequip":
			var key_u: String = "UI_EQUIP_ACTION_UNCURSE" if bool(cand.get("cursed_locked", false)) else "UI_EQUIP_ACTION_UNEQUIP"
			clbl.text = prefix_c + LocalizationManager.t(key_u)
			clbl.add_theme_color_override("font_color", UIPalette.BG_DIM if is_sel_c else (UIPalette.STATUS_CURSE if bool(cand.get("cursed_locked", false)) else UIPalette.STATUS_INFO))
		else:
			var c_inst: Dictionary = cand["instance"] as Dictionary
			var c_name: String = LocalizationManager.t(_identify_service.get_display_name_key(c_inst, db))
			if not is_ok:
				clbl.text = "%s%s [%s]" % [prefix_c, c_name, LocalizationManager.t(String(cand.get("reason_key", "ERR_EQUIP_INVALID")))]
				clbl.add_theme_color_override("font_color", UIPalette.BG_DIM if is_sel_c else UIPalette.TEXT_DISABLED)
			else:
				clbl.text = prefix_c + c_name
				clbl.add_theme_color_override("font_color", UIPalette.BG_DIM if is_sel_c else UIPalette.TEXT_PRIMARY)

		var cand_state: MenuStyleHelper.ItemState = (
			MenuStyleHelper.ItemState.FOCUSED if is_sel_c
			else (MenuStyleHelper.ItemState.NORMAL if is_ok else MenuStyleHelper.ItemState.DISABLED)
		)
		MenuStyleHelper.apply_item_style(cpnl, cand_state, null, _get_asset_registry())

	# 3. SPEC-18: 하단 Before / After 2행 고정 그리드 비교 바 갱신
	if _equip_compare_bar != null:
		var before_entry: Dictionary = cur_inst
		if cur_slot == "sub_hand" and String(ch.equipped_slots.get("sub_hand", "")) == EquipmentSystem.OCCUPIED_BY_MAIN:
			before_entry = {"is_two_handed_occupied": true}

		var after_entry: Dictionary = before_entry
		if _equip_focus_pane == 1 and cand_count > 0:
			var sel_cand: Dictionary = _equip_candidates[_selected_equip_cand_idx]
			if String(sel_cand.get("kind", "")) == "unequip":
				after_entry = {}
			else:
				after_entry = sel_cand.get("instance", {}) as Dictionary

		_equip_compare_bar.setup(_get_asset_registry())
		_equip_compare_bar.set_comparison(cur_slot, before_entry, after_entry, db)


func _open_equipment_detail(item_entry: Dictionary) -> void:
	if item_entry.is_empty() or _equip_detail_panel == null:
		return
	var db: DataDB = _get_data_db()
	var item_id: String = String(item_entry.get("item_id", ""))
	if item_id.is_empty():
		return
	var item_def: Dictionary = db.get_item(item_id) if (db != null and db.is_loaded() and db.has_item(item_id)) else {}
	if item_def.is_empty():
		return
	_equip_detail_panel.setup(_get_asset_registry())
	_equip_detail_panel.open_item(item_entry, item_def, db)
	_refresh_visibility()
	_refresh_top_nav_hint()


func _on_equip_detail_closed() -> void:
	_refresh_visibility()
	_refresh_top_nav_hint()


func _fmt_signed(v: int) -> String:
	return "+%d" % v if v > 0 else str(v)


func _execute_selected_equip_candidate() -> void:
	if party_manager == null or _equip_candidates.is_empty():
		return
	var ch: CharacterData = _get_focused_party_member()
	var db: DataDB = _get_data_db()
	if ch == null or db == null or not db.is_loaded():
		return
	var cur_slot: String = EquipmentSystem.SLOT_KEYS[_selected_equip_slot_idx]
	var cand: Dictionary = _equip_candidates[clampi(_selected_equip_cand_idx, 0, _equip_candidates.size() - 1)]

	if String(cand.get("kind", "")) == "unequip":
		if bool(cand.get("cursed_locked", false)):
			var slot_capture: String = cur_slot
			var ch_capture: CharacterData = ch
			_modal_popup.show_confirm(
				LocalizationManager.t("UI_EQUIP_CURSE_CONFIRM"),
				func() -> void:
					var u_res: Dictionary = _equipment_system.uncurse_and_destroy(
						ch_capture,
						slot_capture,
						_skill_engine,
						_get_data_db(),
						party_manager.party_inventory
					)
					if bool(u_res.get("ok", false)):
						party_manager.party_updated.emit()
						_equip_focus_pane = 0
						_refresh_all()
			)
			return
		var un_res: Dictionary = _equipment_system.unequip_to_inventory(
			ch,
			party_manager.party_inventory,
			cur_slot,
			_skill_engine,
			db
		)
		if bool(un_res.get("ok", false)):
			party_manager.party_updated.emit()
			_equip_focus_pane = 0
			_refresh_all()
		else:
			_modal_popup.show_notice(LocalizationManager.t(String(un_res.get("reason_key", "ERR_EQUIP_INVALID"))))
		return

	if not bool(cand.get("ok", false)):
		_modal_popup.show_notice(LocalizationManager.t(String(cand.get("reason_key", "ERR_EQUIP_INVALID"))))
		return

	var inst: Dictionary = cand["instance"] as Dictionary
	var eq_res: Dictionary = _equipment_system.equip_from_inventory(
		ch,
		party_manager.party_inventory,
		String(inst.get("instance_id", "")),
		cur_slot,
		_skill_engine,
		db
	)
	if bool(eq_res.get("ok", false)):
		party_manager.party_updated.emit()
		_equip_focus_pane = 0
		_refresh_all()
	else:
		_modal_popup.show_notice(LocalizationManager.t(String(eq_res.get("reason_key", "ERR_EQUIP_INVALID"))))


func _reload_job_classes() -> void:
	_job_classes.clear()
	var db: DataDB = _get_data_db()
	if db == null or not db.is_loaded():
		return
	var all_cls: Array[Dictionary] = db.get_all_classes()
	all_cls.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return String(a.get("id", "")) < String(b.get("id", ""))
	)
	_job_classes = all_cls


func _refresh_job_change_view() -> void:
	_job_list_title.text = LocalizationManager.t("UI_TAVERN_JOB_LIST_TITLE")
	if _job_classes.is_empty():
		_reload_job_classes()

	var ch: CharacterData = _get_focused_party_member()
	var db: DataDB = _get_data_db()
	if ch == null:
		return

	if not _job_classes.is_empty():
		_selected_job_idx = clampi(_selected_job_idx, 0, _job_classes.size() - 1)
		if _selected_job_idx < _job_scroll_offset:
			_job_scroll_offset = _selected_job_idx
		elif _selected_job_idx >= _job_scroll_offset + JOB_LIST_VISIBLE_ROWS:
			_job_scroll_offset = _selected_job_idx - JOB_LIST_VISIBLE_ROWS + 1

		var sel_cls: Dictionary = _job_classes[_selected_job_idx]
		var req_raw: Variant = sel_cls.get("req_stats", {})
		var req_stats: Dictionary = req_raw as Dictionary if req_raw is Dictionary else {}
		_stat_pip_panel.set_job_change_preview(ch, req_stats, db)
	else:
		_stat_pip_panel.set_job_change_preview(ch, {}, db)

	for i: int in range(JOB_LIST_VISIBLE_ROWS):
		var btn: Button = _job_list_buttons[i]
		var abs_idx: int = _job_scroll_offset + i
		if abs_idx >= _job_classes.size():
			btn.visible = false
			continue
		btn.visible = true
		var cls_def: Dictionary = _job_classes[abs_idx]
		var cls_id: String = String(cls_def.get("id", ""))
		var cls_name: String = _get_class_display_name(cls_id, db)
		var tier_tag: String = String(cls_def.get("tier_tag", "basic"))
		var check: Dictionary = _class_change_system.can_change_class(ch, cls_id, db)
		var ok: bool = bool(check.get("ok", false))
		var is_sel: bool = (abs_idx == _selected_job_idx)

		var row_text: String
		if ch.class_id == cls_id:
			row_text = LocalizationManager.t("UI_GROWTH_CLASS_CURRENT", {"class_name": cls_name, "tier": tier_tag})
		elif ok:
			row_text = LocalizationManager.t("UI_GROWTH_CLASS_AVAIL", {"class_name": cls_name, "tier": tier_tag})
		else:
			row_text = LocalizationManager.t("UI_GROWTH_CLASS_LOCKED", {
				"class_name": cls_name,
				"tier": tier_tag,
				"reason": _format_reasons(check.get("reasons", []) as Array),
			})

		MenuStyleHelper.apply_menu_button_style(btn, row_text, is_sel, false, null, _get_asset_registry())
		if not is_sel and not ok:
			btn.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
			btn.add_theme_color_override("font_hover_color", UIPalette.TEXT_MUTED)


func _refresh_growth_alloc_view() -> void:
	var ch: CharacterData = _get_focused_party_member()
	var db: DataDB = _get_data_db()
	if ch == null:
		return

	var rem_bp: int = _get_remaining_pending_bp(ch)
	_growth_bp_title.text = LocalizationManager.t("UI_TAVERN_GROWTH_PANEL_TITLE", {"bp": rem_bp})
	_stat_pip_panel.set_growth_preview(ch, _pending_bp_alloc, _selected_growth_stat_idx, db)

	for i: int in range(CharacterData.STAT_KEYS.size()):
		var stat_id: String = CharacterData.STAT_KEYS[i]
		var row: Dictionary = _growth_stat_rows[i]
		var row_panel: Panel = row["panel"] as Panel
		var stat_lbl: Label = row["stat_lbl"] as Label
		var detail_lbl: Label = row["detail_lbl"] as Label
		var minus_btn: Button = row["minus_btn"] as Button
		var plus_btn: Button = row["plus_btn"] as Button

		var base_val: int = ch.get_stat(stat_id)
		var cap_val: int = ch.get_stat_cap(stat_id, db)
		var delta: int = maxi(0, int(_pending_bp_alloc.get(stat_id, 0)))
		var is_sel: bool = (i == _selected_growth_stat_idx)

		MenuStyleHelper.apply_item_style(
			row_panel,
			MenuStyleHelper.ItemState.FOCUSED if is_sel else MenuStyleHelper.ItemState.NORMAL,
			null,
			_get_asset_registry()
		)
		stat_lbl.text = ("▶ " if is_sel else "   ") + stat_id.to_upper()
		stat_lbl.add_theme_color_override("font_color", UIPalette.BG_DIM if is_sel else UIPalette.TEXT_PRIMARY)
		if delta > 0:
			detail_lbl.text = "%d → %d / %d (+%d)" % [base_val, base_val + delta, cap_val, delta]
			detail_lbl.add_theme_color_override("font_color", UIPalette.BG_DIM if is_sel else UIPalette.STATUS_TAG)
		else:
			detail_lbl.text = "%d / %d" % [base_val, cap_val]
			detail_lbl.add_theme_color_override("font_color", UIPalette.BG_DIM if is_sel else UIPalette.TEXT_MUTED)

		minus_btn.disabled = (delta <= 0)
		plus_btn.disabled = (rem_bp <= 0) or (base_val + delta >= cap_val)


func _refresh_debug_bar() -> void:
	if _debug_title_lbl == null:
		return
	_debug_title_lbl.text = LocalizationManager.t("UI_PM_DEBUG_TITLE")
	_debug_exp_btn.text = LocalizationManager.t("UI_PM_DEBUG_EXP")
	_debug_drain_btn.text = LocalizationManager.t("UI_PM_DEBUG_DRAIN")
	_debug_life_btn.text = LocalizationManager.t("UI_PM_DEBUG_LIFE")
	if _debug_auto_heal_btn != null:
		_debug_auto_heal_btn.text = LocalizationManager.t("UI_CAMP_AUTO_HEAL_BTN")
	var ch: CharacterData = _get_focused_party_member()
	var target_name: String = ch.display_name if ch != null else "-"
	_debug_target_lbl.text = LocalizationManager.t("UI_DEBUG_TARGET", {"name": target_name})


## =========================================================
## 입력 핸들러 (상태별 명확한 분리)
## =========================================================

func _handle_left_menu_key(code: int) -> void:
	match code:
		KEY_UP, KEY_W:
			_move_left_menu_cursor(-1)
			get_viewport().set_input_as_handled()
		KEY_DOWN, KEY_S:
			_move_left_menu_cursor(1)
			get_viewport().set_input_as_handled()
		KEY_LEFT, KEY_A:
			if _screen_state == ScreenState.TOWN_CONFIG and _try_adjust_selected_config_volume(-1):
				get_viewport().set_input_as_handled()
				return
			_move_party_cursor(-1)
			get_viewport().set_input_as_handled()
		KEY_RIGHT, KEY_D:
			if _screen_state == ScreenState.TOWN_CONFIG and _try_adjust_selected_config_volume(1):
				get_viewport().set_input_as_handled()
				return
			_move_party_cursor(1)
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			_activate_left_menu_item()
			get_viewport().set_input_as_handled()
		KEY_SPACE, KEY_ESCAPE:
			if _screen_state in [ScreenState.TOWN_CONFIG, ScreenState.TOWN_WORLD_MAP, ScreenState.TAVERN_MAIN]:
				_set_screen_state(ScreenState.TOWN_MAIN)
			get_viewport().set_input_as_handled()


func _move_left_menu_cursor(step: int) -> void:
	var count: int = _menu_entries.size()
	if count == 0:
		return
	for offset: int in range(1, count + 1):
		var cand: int = posmod(_selected_menu_idx + step * offset, count)
		if not bool(_menu_entries[cand].get("disabled", false)):
			_selected_menu_idx = cand
			_refresh_left_menu_styles()
			return


func _activate_left_menu_item() -> void:
	if _selected_menu_idx < 0 or _selected_menu_idx >= _menu_entries.size():
		return
	var entry: Dictionary = _menu_entries[_selected_menu_idx]
	if bool(entry.get("disabled", false)):
		return

	var action_id: String = String(entry.get("id", ""))
	match action_id:
		"tavern":
			_set_screen_state(ScreenState.TAVERN_MAIN)
		"inn":
			on_inn_pressed()
		"config":
			_set_screen_state(ScreenState.TOWN_CONFIG)
		"world_map":
			_set_screen_state(ScreenState.TOWN_WORLD_MAP)
		"save":
			on_save_pressed()
		"load":
			on_load_pressed()
		"reset":
			_request_reset_confirm()
		"language":
			on_language_pressed()
		"depart_crypt":
			on_depart_pressed()
		"depart_forest":
			on_depart_forest_pressed()
		"depart_arena_gpt":
			on_depart_arena_gpt_pressed()
		"tavern_add":
			if party_manager != null and party_manager.get_party_size() >= PartyManager.MAX_PARTY_SIZE:
				_modal_popup.show_notice(LocalizationManager.t("UI_TAVERN_ADD_FULL"))
			else:
				_selected_reserve_idx = 0
				_reserve_scroll_offset = 0
				_set_screen_state(ScreenState.TAVERN_ADD_LIST)
		"tavern_remove":
			_set_screen_state(ScreenState.TAVERN_REMOVE_SELECT)
		"tavern_status":
			_set_screen_state(ScreenState.TAVERN_STATUS_SELECT)
		"tavern_job":
			_set_screen_state(ScreenState.TAVERN_JOB_SELECT)
		"tavern_growth":
			_set_screen_state(ScreenState.TAVERN_GROWTH_SELECT)


func _handle_add_list_key(code: int) -> void:
	var count: int = _get_reserve_size()
	match code:
		KEY_UP, KEY_W:
			if count > 0:
				_selected_reserve_idx = posmod(_selected_reserve_idx - 1, count)
				_refresh_add_list_view()
				_refresh_standing_panel()
			get_viewport().set_input_as_handled()
		KEY_DOWN, KEY_S:
			if count > 0:
				_selected_reserve_idx = posmod(_selected_reserve_idx + 1, count)
				_refresh_add_list_view()
				_refresh_standing_panel()
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			_enter_add_slot_selection()
			get_viewport().set_input_as_handled()
		KEY_SPACE, KEY_ESCAPE:
			_set_screen_state(ScreenState.TAVERN_MAIN)
			get_viewport().set_input_as_handled()


func _enter_add_slot_selection() -> void:
	if party_manager == null:
		return
	if party_manager.get_party_size() >= PartyManager.MAX_PARTY_SIZE:
		_modal_popup.show_notice(LocalizationManager.t("UI_TAVERN_ADD_FULL"))
		return
	if party_manager.get_reserve_size() <= 0:
		_modal_popup.show_notice(LocalizationManager.t("UI_TAVERN_RESERVE_EMPTY"))
		return
	_set_screen_state(ScreenState.TAVERN_ADD_SLOT)


func _handle_add_slot_key(code: int) -> void:
	match code:
		KEY_LEFT, KEY_A:
			_move_empty_slot_cursor(-1)
			get_viewport().set_input_as_handled()
		KEY_RIGHT, KEY_D:
			_move_empty_slot_cursor(1)
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			_confirm_add_from_reserve()
			get_viewport().set_input_as_handled()
		KEY_SPACE, KEY_ESCAPE:
			_set_screen_state(ScreenState.TAVERN_ADD_LIST)
			get_viewport().set_input_as_handled()


func _move_empty_slot_cursor(step: int) -> void:
	if party_manager == null:
		return
	var empties: Array[int] = party_manager.get_empty_slot_indices()
	if empties.is_empty():
		return
	var pos: int = empties.find(_selected_empty_slot_idx)
	if pos < 0:
		_selected_empty_slot_idx = empties[0]
	else:
		_selected_empty_slot_idx = empties[posmod(pos + step, empties.size())]
	_refresh_party_cards()


func _confirm_add_from_reserve() -> void:
	if party_manager == null:
		return
	if party_manager.get_party_size() >= PartyManager.MAX_PARTY_SIZE:
		_modal_popup.show_notice(LocalizationManager.t("UI_TAVERN_ADD_FULL"))
		_set_screen_state(ScreenState.TAVERN_ADD_LIST)
		return
	if _selected_reserve_idx < 0 or _selected_reserve_idx >= party_manager.get_reserve_size():
		_set_screen_state(ScreenState.TAVERN_ADD_LIST)
		return
	party_manager.add_from_reserve(_selected_reserve_idx, _selected_empty_slot_idx)
	_selected_reserve_idx = clampi(_selected_reserve_idx, 0, maxi(0, party_manager.get_reserve_size() - 1))
	_set_screen_state(ScreenState.TAVERN_ADD_LIST)


func _handle_party_select_key(code: int, state: ScreenState) -> void:
	match code:
		KEY_LEFT, KEY_A, KEY_UP, KEY_W:
			_move_party_cursor(-1)
			get_viewport().set_input_as_handled()
		KEY_RIGHT, KEY_D, KEY_DOWN, KEY_S:
			_move_party_cursor(1)
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			_confirm_party_select(state)
			get_viewport().set_input_as_handled()
		KEY_SPACE, KEY_ESCAPE:
			_set_screen_state(ScreenState.TAVERN_MAIN)
			get_viewport().set_input_as_handled()


func _move_party_cursor(step: int) -> void:
	if party_manager == null:
		return
	var occupied: Array[int] = party_manager.get_occupied_slot_indices()
	if occupied.is_empty():
		return
	var pos: int = occupied.find(_selected_party_idx)
	if pos < 0:
		_selected_party_idx = occupied[0]
	else:
		_selected_party_idx = occupied[posmod(pos + step, occupied.size())]
	_refresh_standing_panel()
	_refresh_party_cards()
	_refresh_debug_bar()


func _confirm_party_select(state: ScreenState) -> void:
	if party_manager == null or party_manager.get_party_size() <= 0:
		return
	match state:
		ScreenState.TAVERN_REMOVE_SELECT:
			if party_manager.get_party_size() <= PartyManager.MIN_PARTY_SIZE:
				_modal_popup.show_notice(LocalizationManager.t("UI_TAVERN_REMOVE_MIN_GUARD"))
				return
			# 확인 팝업 없이 즉시 이탈 (앞당김 없음) -> 직후 다음 점유 슬롯으로 자동 포커스
			var removed_slot: int = _selected_party_idx
			if party_manager.move_to_reserve(removed_slot):
				_selected_party_idx = _find_next_occupied_slot(removed_slot)
				_refresh_all()
		ScreenState.TAVERN_STATUS_SELECT:
			_set_screen_state(ScreenState.TAVERN_STATUS_RESULT)
		ScreenState.TAVERN_JOB_SELECT:
			_set_screen_state(ScreenState.TAVERN_JOB_CHANGE)
		ScreenState.TAVERN_GROWTH_SELECT:
			_set_screen_state(ScreenState.TAVERN_GROWTH_ALLOC)


func _handle_status_result_key(code: int) -> void:
	# SPEC-17: Q/E 페이지 전환, Page 2 Tab 16종족 그리드 토글, A/D(←/→) 파티원 전환,
	# 좌측 [스펠](0) / [장비](1) W/S 전환 + Enter 진입, Space -> TAVERN_STATUS_SELECT
	if _status_panel_ui != null and _status_panel_ui.handle_key_code(code):
		get_viewport().set_input_as_handled()
		return
	match code:
		KEY_TAB:
			get_viewport().set_input_as_handled()
		KEY_UP, KEY_W, KEY_DOWN, KEY_S:
			_status_sub_menu_idx = posmod(_status_sub_menu_idx + 1, 2)
			_refresh_status_result_view()
			get_viewport().set_input_as_handled()
		KEY_LEFT, KEY_A:
			_move_party_cursor(-1)
			_refresh_status_result_view()
			get_viewport().set_input_as_handled()
		KEY_RIGHT, KEY_D:
			_move_party_cursor(1)
			_refresh_status_result_view()
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			if _status_sub_menu_idx == 1:
				_set_screen_state(ScreenState.TAVERN_STATUS_EQUIP)
			else:
				_set_screen_state(ScreenState.TAVERN_STATUS_SPELLS)
			get_viewport().set_input_as_handled()
		KEY_SPACE, KEY_ESCAPE:
			_set_screen_state(ScreenState.TAVERN_STATUS_SELECT)
			get_viewport().set_input_as_handled()


func _handle_status_spells_key(code: int) -> void:
	if _spell_detail_panel != null and _spell_detail_panel.handle_key_code(code):
		get_viewport().set_input_as_handled()
		return
	if code in [
		KEY_W, KEY_A, KEY_S, KEY_D,
		KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
		KEY_Q, KEY_E, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE,
	]:
		get_viewport().set_input_as_handled()


func _on_spell_detail_sub_state_changed(_new_state: int) -> void:
	if _screen_state == ScreenState.TAVERN_STATUS_SPELLS:
		_refresh_top_nav_hint()
		_refresh_party_cards()


func _on_spell_detail_party_switch(delta: int) -> void:
	if _screen_state != ScreenState.TAVERN_STATUS_SPELLS:
		return
	_move_party_cursor(delta)
	_spell_panel_reset_pending = true
	_refresh_status_result_view()
	_refresh_status_spells_view()


func _on_spell_detail_target_changed(_target_slot: int) -> void:
	if _screen_state == ScreenState.TAVERN_STATUS_SPELLS:
		_refresh_party_cards()


func _on_spell_detail_cast_completed(result: Dictionary, caster: CharacterData, targets: Array[CharacterData]) -> void:
	_last_spell_cast_result = result.duplicate(true)
	var db: DataDB = _get_data_db()
	var sp_id: String = String(result.get("spell_id", ""))
	var sp_name: String = sp_id
	if db != null and db.is_loaded() and not sp_id.is_empty():
		var sp_def: Dictionary = db.get_spell(sp_id)
		var nk: String = String(sp_def.get("name_key", ""))
		if not nk.is_empty():
			sp_name = LocalizationManager.t(nk)

	if bool(result.get("success", false)):
		var am: AudioManager = _resolve_audio_manager()
		if am != null:
			var cast_sfx: String = String(result.get("cast_sfx_id", "")).strip_edges()
			var hit_sfx: String = String(result.get("hit_sfx_id", "")).strip_edges()
			if not cast_sfx.is_empty():
				am.play_sfx(cast_sfx)
			elif not hit_sfx.is_empty():
				am.play_sfx(hit_sfx)
			elif int(result.get("total_healed", 0)) > 0:
				am.play_sfx("sfx_heal_hit")

		var msg: String = _format_spell_cast_message(result, caster, targets, sp_name)
		_set_feedback(msg)
		if message_log != null:
			message_log.add_message(msg, UIPalette.STATUS_SUCCESS)
		if party_manager != null:
			party_manager.party_updated.emit()
		_refresh_party_cards()
	else:
		var fail_msg: String = LocalizationManager.t("UI_SPELL_CAST_FAIL", {"spell": sp_name})
		_set_feedback(fail_msg)
		if message_log != null:
			message_log.add_message(fail_msg, UIPalette.STATUS_DANGER)


func _on_spell_detail_closed() -> void:
	if _screen_state == ScreenState.TAVERN_STATUS_SPELLS:
		_set_screen_state(ScreenState.TAVERN_STATUS_RESULT)


func _format_spell_cast_message(
	result: Dictionary,
	caster: CharacterData,
	targets: Array[CharacterData],
	sp_name: String
) -> String:
	var caster_name: String = caster.display_name if caster != null else ""
	var tgt_name: String = targets[0].display_name if (not targets.is_empty() and targets[0] != null) else ""
	var eff: String = String(result.get("effect_type", ""))
	if eff == "revive" and int(result.get("revived_count", 0)) > 0:
		return LocalizationManager.t("UI_SPELL_CAST_REVIVE", {
			"caster": caster_name,
			"spell": sp_name,
			"target": tgt_name,
		})
	if eff == "status_cure":
		return LocalizationManager.t("UI_SPELL_CAST_CURE", {
			"caster": caster_name,
			"spell": sp_name,
			"target": tgt_name,
		})
	if eff == "hp_heal":
		var healed: int = int(result.get("total_healed", 0))
		if targets.size() > 1:
			return LocalizationManager.t("UI_SPELL_CAST_HEAL_ALL", {
				"caster": caster_name,
				"spell": sp_name,
				"heal": healed,
			})
		return LocalizationManager.t("UI_SPELL_CAST_HEAL_SINGLE", {
			"caster": caster_name,
			"spell": sp_name,
			"target": tgt_name,
			"heal": healed,
		})
	return LocalizationManager.t("UI_SPELL_CAST_GENERIC", {
		"caster": caster_name,
		"spell": sp_name,
	})


func _handle_status_equip_key(code: int) -> void:
	if _equip_focus_pane == 0:
		match code:
			KEY_UP, KEY_W:
				_selected_equip_slot_idx = posmod(_selected_equip_slot_idx - 1, EquipmentSystem.SLOT_KEYS.size())
				_selected_equip_cand_idx = 0
				_equip_cand_scroll = 0
				_refresh_status_equip_view()
				get_viewport().set_input_as_handled()
			KEY_DOWN, KEY_S:
				_selected_equip_slot_idx = posmod(_selected_equip_slot_idx + 1, EquipmentSystem.SLOT_KEYS.size())
				_selected_equip_cand_idx = 0
				_equip_cand_scroll = 0
				_refresh_status_equip_view()
				get_viewport().set_input_as_handled()
			KEY_I:
				var ch: CharacterData = _get_focused_party_member()
				if ch != null:
					var cur_slot: String = EquipmentSystem.SLOT_KEYS[clampi(_selected_equip_slot_idx, 0, EquipmentSystem.SLOT_KEYS.size() - 1)]
					var is_2h_occ: bool = cur_slot == "sub_hand" and String(ch.equipped_slots.get("sub_hand", "")) == EquipmentSystem.OCCUPIED_BY_MAIN
					if not is_2h_occ:
						var eq_inst: Dictionary = ch.get_equipped_instance(cur_slot)
						if not eq_inst.is_empty():
							_open_equipment_detail(eq_inst)
				get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER, KEY_RIGHT, KEY_D:
				if not _equip_candidates.is_empty():
					_equip_focus_pane = 1
					_selected_equip_cand_idx = 0
					_equip_cand_scroll = 0
					_refresh_status_equip_view()
				get_viewport().set_input_as_handled()
			KEY_SPACE, KEY_ESCAPE:
				_set_screen_state(ScreenState.TAVERN_STATUS_RESULT)
				get_viewport().set_input_as_handled()
	else:
		match code:
			KEY_UP, KEY_W:
				if not _equip_candidates.is_empty():
					_selected_equip_cand_idx = posmod(_selected_equip_cand_idx - 1, _equip_candidates.size())
					_refresh_status_equip_view()
				get_viewport().set_input_as_handled()
			KEY_DOWN, KEY_S:
				if not _equip_candidates.is_empty():
					_selected_equip_cand_idx = posmod(_selected_equip_cand_idx + 1, _equip_candidates.size())
					_refresh_status_equip_view()
				get_viewport().set_input_as_handled()
			KEY_I:
				if not _equip_candidates.is_empty():
					var sel_c: Dictionary = _equip_candidates[clampi(_selected_equip_cand_idx, 0, _equip_candidates.size() - 1)]
					if String(sel_c.get("kind", "")) == "equip":
						var c_inst: Dictionary = sel_c.get("instance", {}) as Dictionary
						if not c_inst.is_empty():
							_open_equipment_detail(c_inst)
				get_viewport().set_input_as_handled()
			KEY_ENTER, KEY_KP_ENTER:
				_execute_selected_equip_candidate()
				get_viewport().set_input_as_handled()
			KEY_SPACE, KEY_ESCAPE, KEY_LEFT, KEY_A:
				_equip_focus_pane = 0
				_refresh_status_equip_view()
				get_viewport().set_input_as_handled()


func _handle_job_change_key(code: int) -> void:
	match code:
		KEY_UP, KEY_W:
			if not _job_classes.is_empty():
				_selected_job_idx = posmod(_selected_job_idx - 1, _job_classes.size())
				_refresh_job_change_view()
			get_viewport().set_input_as_handled()
		KEY_DOWN, KEY_S:
			if not _job_classes.is_empty():
				_selected_job_idx = posmod(_selected_job_idx + 1, _job_classes.size())
				_refresh_job_change_view()
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			_confirm_selected_job_change()
			get_viewport().set_input_as_handled()
		KEY_SPACE, KEY_ESCAPE:
			_set_screen_state(ScreenState.TAVERN_JOB_SELECT)
			get_viewport().set_input_as_handled()


func _confirm_selected_job_change() -> void:
	if _job_classes.is_empty():
		return
	var ch: CharacterData = _get_focused_party_member()
	var db: DataDB = _get_data_db()
	if ch == null or db == null:
		return

	var cls_def: Dictionary = _job_classes[_selected_job_idx]
	var target_cls_id: String = String(cls_def.get("id", ""))
	var target_cls_name: String = _get_class_display_name(target_cls_id, db)
	var check: Dictionary = _class_change_system.can_change_class(ch, target_cls_id, db)

	if not bool(check.get("ok", false)):
		var reason_text: String = _format_reasons(check.get("reasons", []) as Array)
		_modal_popup.show_notice(LocalizationManager.t("UI_GROWTH_CLASS_FAIL", {"reason": reason_text}))
		return

	var confirm_msg: String = LocalizationManager.t("UI_TAVERN_JOB_CONFIRM", {
		"name": ch.display_name,
		"class_name": target_cls_name,
		"mhp": ch.mhp,
		"cur": ch.class_change_count,
		"next": ch.class_change_count + 1,
	})
	_modal_popup.show_confirm(
		confirm_msg,
		func() -> void:
			if _class_change_system.change_class(ch, target_cls_id, db):
				_notify_party_changed()
				var done_msg: String = LocalizationManager.t("UI_GROWTH_CLASS_OK", {
					"name": ch.display_name,
					"class_name": target_cls_name,
				})
				_set_feedback(done_msg)
				_modal_popup.show_notice(done_msg)
	)


func _handle_growth_alloc_key(code: int) -> void:
	match code:
		KEY_UP, KEY_W:
			_selected_growth_stat_idx = posmod(_selected_growth_stat_idx - 1, CharacterData.STAT_KEYS.size())
			_refresh_growth_alloc_view()
			get_viewport().set_input_as_handled()
		KEY_DOWN, KEY_S:
			_selected_growth_stat_idx = posmod(_selected_growth_stat_idx + 1, CharacterData.STAT_KEYS.size())
			_refresh_growth_alloc_view()
			get_viewport().set_input_as_handled()
		KEY_RIGHT, KEY_D:
			_adjust_pending_bp(1)
			get_viewport().set_input_as_handled()
		KEY_LEFT, KEY_A:
			_adjust_pending_bp(-1)
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			_commit_pending_bp()
			get_viewport().set_input_as_handled()
		KEY_SPACE, KEY_ESCAPE:
			_pending_bp_alloc.clear()
			_set_screen_state(ScreenState.TAVERN_GROWTH_SELECT)
			get_viewport().set_input_as_handled()


func _adjust_pending_bp(delta_step: int) -> void:
	var ch: CharacterData = _get_focused_party_member()
	var db: DataDB = _get_data_db()
	if ch == null:
		return

	var stat_id: String = CharacterData.STAT_KEYS[_selected_growth_stat_idx]
	var cur_delta: int = maxi(0, int(_pending_bp_alloc.get(stat_id, 0)))
	if delta_step > 0:
		var rem_bp: int = _get_remaining_pending_bp(ch)
		var cap_val: int = ch.get_stat_cap(stat_id, db)
		if rem_bp > 0 and (ch.get_stat(stat_id) + cur_delta) < cap_val:
			_pending_bp_alloc[stat_id] = cur_delta + 1
	elif delta_step < 0:
		if cur_delta > 0:
			_pending_bp_alloc[stat_id] = cur_delta - 1
	_refresh_growth_alloc_view()


func _commit_pending_bp() -> void:
	var ch: CharacterData = _get_focused_party_member()
	var db: DataDB = _get_data_db()
	if ch == null:
		return

	var total_spent: int = 0
	for stat_id: String in CharacterData.STAT_KEYS:
		var amount: int = maxi(0, int(_pending_bp_alloc.get(stat_id, 0)))
		if amount > 0:
			if _growth_system.allocate_bp(ch, stat_id, amount, db):
				total_spent += amount

	_pending_bp_alloc.clear()
	if total_spent > 0:
		_notify_party_changed()
		var msg: String = LocalizationManager.t("UI_TAVERN_GROWTH_COMMIT_OK", {
			"name": ch.display_name,
			"spent": total_spent,
		})
		_set_feedback(msg)
		_modal_popup.show_notice(msg)
	else:
		_modal_popup.show_notice(LocalizationManager.t("UI_TAVERN_GROWTH_NO_CHANGE"))


func _on_party_slot_hovered(slot_idx: int) -> void:
	if _modal_popup != null and _modal_popup.is_open():
		return
	if party_manager == null:
		return
	if _screen_state == ScreenState.TAVERN_ADD_SLOT:
		if party_manager.get_member_at(slot_idx) == null:
			_selected_empty_slot_idx = slot_idx
			_refresh_party_cards()
	elif _screen_state == ScreenState.TAVERN_STATUS_SPELLS and _spell_detail_panel != null and _spell_detail_panel.get_sub_state() == SpellDetailPanelUI.SubState.TARGET_SELECT:
		_spell_detail_panel.select_target_slot(slot_idx, false)
	elif _screen_state in [
		ScreenState.TAVERN_REMOVE_SELECT,
		ScreenState.TAVERN_STATUS_SELECT,
		ScreenState.TAVERN_JOB_SELECT,
		ScreenState.TAVERN_GROWTH_SELECT,
	]:
		if party_manager.get_member_at(slot_idx) != null:
			_selected_party_idx = slot_idx
			_refresh_standing_panel()
			_refresh_party_cards()
			_refresh_debug_bar()


func _on_party_slot_clicked(slot_idx: int) -> void:
	if game_state != null and game_state.is_transitioning:
		return
	if _modal_popup != null and _modal_popup.is_open():
		return
	if party_manager == null:
		return

	if _screen_state == ScreenState.TAVERN_ADD_SLOT:
		if party_manager.get_member_at(slot_idx) == null:
			_selected_empty_slot_idx = slot_idx
			_confirm_add_from_reserve()
	elif _screen_state in [
		ScreenState.TAVERN_REMOVE_SELECT,
		ScreenState.TAVERN_STATUS_SELECT,
		ScreenState.TAVERN_JOB_SELECT,
		ScreenState.TAVERN_GROWTH_SELECT,
	]:
		if party_manager.get_member_at(slot_idx) != null:
			_selected_party_idx = slot_idx
			_confirm_party_select(_screen_state)
	elif _screen_state == ScreenState.TAVERN_STATUS_SPELLS and _spell_detail_panel != null:
		if _spell_detail_panel.get_sub_state() == SpellDetailPanelUI.SubState.TARGET_SELECT:
			_spell_detail_panel.select_target_slot(slot_idx, true)
		elif _spell_detail_panel.get_sub_state() == SpellDetailPanelUI.SubState.TIER_SELECT and party_manager.get_member_at(slot_idx) != null:
			_selected_party_idx = slot_idx
			_spell_panel_reset_pending = true
			_refresh_standing_panel()
			_refresh_party_cards()
			_refresh_debug_bar()
			_refresh_status_result_view()
			_refresh_status_spells_view()
	elif party_manager.get_member_at(slot_idx) != null:
		_selected_party_idx = slot_idx
		_refresh_standing_panel()
		_refresh_party_cards()
		_refresh_debug_bar()
		if _screen_state == ScreenState.TAVERN_STATUS_RESULT:
			_refresh_status_result_view()
		elif _screen_state == ScreenState.TAVERN_STATUS_EQUIP:
			_refresh_status_result_view()
			_refresh_status_equip_view()


## =========================================================
## 마을 액션 (기존 공개 시그니처 유지 + 모달 팝업 연동)
## =========================================================

func on_depart_pressed() -> void:
	_depart_to_floor(MapData.START_FLOOR)


func on_depart_forest_pressed() -> void:
	_depart_to_floor(MapData.FOREST_FLOOR)


func on_depart_arena_gpt_pressed() -> void:
	_depart_to_floor(MapData.ARENA_GPT_FLOOR)


func on_party_manage_pressed(initial_tab: int = PartyManageUI.Tab.STATUS) -> void:
	if game_state != null and game_state.is_transitioning:
		return
	if _modal_popup != null and _modal_popup.is_open():
		_modal_popup.close_popup()
	if _party_manage_ui != null:
		_party_manage_ui.setup(game_state, party_manager)
		_party_manage_ui.open_panel(initial_tab)


func _on_party_manage_closed() -> void:
	_refresh_all()


func on_language_pressed() -> void:
	if game_state != null and game_state.is_transitioning:
		return
	LocalizationManager.cycle_locale()


func _depart_to_floor(floor_id: int) -> void:
	if game_state != null and game_state.is_transitioning:
		return
	if party_manager != null and party_manager.is_wiped_out():
		var msg: String = LocalizationManager.t("UI_TOWN_NO_ALIVE")
		_set_feedback(msg)
		_modal_popup.show_notice(msg)
		return

	var do_depart: Callable = func() -> void:
		if save_manager != null:
			save_manager.save_field_entry_snapshot()
		if player_controller != null:
			player_controller.enter_dungeon(floor_id)
		elif game_state != null:
			game_state.set_floor(floor_id)
			if dungeon_builder != null:
				dungeon_builder.build_floor(floor_id)
			game_state.set_mode(GameState.Mode.EXPLORE)

	if screen_transition != null:
		await screen_transition.play(&"town_to_dungeon", do_depart)
	else:
		do_depart.call()


func on_inn_pressed() -> void:
	if game_state != null and game_state.is_transitioning:
		return
	if party_manager == null:
		return

	var is_emergency_free: bool = party_manager.is_wiped_out() and party_manager.gold < inn_cost
	if not is_emergency_free:
		if not party_manager.spend_gold(inn_cost):
			var fail_msg: String = LocalizationManager.t("UI_TOWN_NOT_ENOUGH_GOLD", {"cost": inn_cost})
			_set_feedback(fail_msg)
			_modal_popup.show_notice(fail_msg)
			return

	var healed_count: int = party_manager.heal_alive_members()
	var revived_count: int = party_manager.revive_dead_members()
	var data_db: DataDB = _get_data_db()
	var level_ups: Array[Dictionary] = party_manager.try_level_up_all(data_db)

	var lines: PackedStringArray = PackedStringArray()
	if is_emergency_free:
		lines.append(LocalizationManager.t("UI_TOWN_INN_FREE_DONE"))
	else:
		lines.append(LocalizationManager.t("UI_TOWN_INN_DONE", {
			"cost": inn_cost,
			"healed": healed_count,
			"revived": revived_count,
		}))

	if not level_ups.is_empty():
		var lu_parts: PackedStringArray = PackedStringArray()
		for info: Dictionary in level_ups:
			var bp_gain: int = int(info.get("bp_gain", 0))
			if bp_gain > 0:
				lu_parts.append("%s Lv.%d (MHP +%d, BP +%d)" % [
					String(info["display_name"]),
					int(info["new_level"]),
					int(info["mhp_gain"]),
					bp_gain,
				])
			else:
				lu_parts.append("%s Lv.%d (MHP +%d, ATK +%d, DEX +%d)" % [
					String(info["display_name"]),
					int(info["new_level"]),
					int(info["mhp_gain"]),
					int(info["atk_gain"]),
					int(info["dex_gain"]),
				])
		lines.append(LocalizationManager.t("UI_TOWN_LEVELUP_PREFIX", {"details": " / ".join(lu_parts)}))

	var summary: String = "\n".join(lines)
	_set_feedback(summary)
	if message_log != null:
		message_log.add_message(summary, Color(0.65, 0.94, 0.72))

	_refresh_all()
	_modal_popup.show_notice(summary)


func on_save_pressed() -> void:
	if game_state != null and game_state.is_transitioning:
		return
	if save_manager == null:
		return
	var msg: String
	if save_manager.save_game():
		msg = LocalizationManager.t("UI_TOWN_SAVE_OK", {"path": save_manager.save_path})
	else:
		msg = LocalizationManager.t("UI_TOWN_SAVE_FAIL")
	_set_feedback(msg)
	_refresh_all()
	_modal_popup.show_notice(msg)


func on_load_pressed() -> void:
	if game_state != null and game_state.is_transitioning:
		return
	if save_manager == null:
		return
	var msg: String
	if save_manager.load_game():
		msg = LocalizationManager.t("UI_TOWN_LOAD_OK")
	else:
		msg = LocalizationManager.t("UI_TOWN_LOAD_FAIL")
	_set_feedback(msg)
	_refresh_all()
	_modal_popup.show_notice(msg)


func _request_reset_confirm() -> void:
	if game_state != null and game_state.is_transitioning:
		return
	_modal_popup.show_confirm(
		LocalizationManager.t("UI_RESET_CONFIRM_MSG"),
		func() -> void:
			reset_new_game(false)
			_modal_popup.show_notice(_last_feedback_text),
		func() -> void:
			_set_feedback(LocalizationManager.t("UI_RESET_CANCELED"))
	)


func reset_new_game(delete_save_file: bool = false) -> void:
	if party_manager != null:
		party_manager.init_default_party(_get_data_db())
	if game_state != null:
		game_state.reset_progress()
	if delete_save_file and save_manager != null:
		save_manager.delete_save()

	_set_feedback(LocalizationManager.t("UI_RESET_DONE_DELETED" if delete_save_file else "UI_RESET_DONE"))
	_set_screen_state(ScreenState.TOWN_MAIN)


## =========================================================
## 이벤트 콜백 및 로컬라이제이션 / 에셋 헬퍼
## =========================================================

func _on_mode_changed(new_mode: GameState.Mode) -> void:
	visible = (new_mode == GameState.Mode.TOWN)
	if not visible:
		if _equip_detail_panel != null and _equip_detail_panel.is_open():
			_equip_detail_panel.close_panel()
		if _party_manage_ui != null:
			_party_manage_ui.visible = false
		if _modal_popup != null and _modal_popup.is_open():
			_modal_popup.close_popup()
	else:
		# SPEC-13 I04: 던전 귀환(마을 복귀) 시 미감정 아이템 일괄 자동 감정
		_last_town_identify_count = 0
		if party_manager != null:
			_last_town_identify_count = _identify_service.identify_all_on_town_return(
				party_manager.party_inventory,
				party_manager.get_slots()
			)
			if _last_town_identify_count > 0 and message_log != null:
				message_log.add_message(
					LocalizationManager.t("UI_ITEM_AUTO_IDENTIFIED", {"count": _last_town_identify_count}),
					Color(0.68, 0.92, 1.0)
				)
		if party_manager != null and party_manager.is_wiped_out():
			_set_feedback(LocalizationManager.t("UI_TOWN_WIPED_RETURN"))
		else:
			_set_feedback(LocalizationManager.t("UI_TOWN_RETURNED", {"town": _get_current_town_name()}))
		_refresh_localized_texts()
		_set_screen_state(ScreenState.TOWN_MAIN)
		var am: AudioManager = _resolve_audio_manager()
		if am != null:
			am.play_town_bgm(current_town_bgm_id)


func _on_locale_changed(_new_locale: String) -> void:
	_refresh_localized_texts()
	_refresh_all()
	_set_feedback(LocalizationManager.t("UI_LANG_CHANGED", {"lang": LocalizationManager.get_locale_display_name()}))


func _on_transition_state_changed(_active: bool) -> void:
	pass


func _on_gold_changed(_new_gold: int) -> void:
	_refresh_all()


func _refresh_localized_texts() -> void:
	if _depart_btn != null:
		_depart_btn.text = _format_depart_button_text("DUNGEON_CRYPT_NAME")
	if _forest_depart_btn != null:
		_forest_depart_btn.text = _format_depart_button_text("DUNGEON_EMERALD_FOREST_NAME")
	if _party_manage_btn != null:
		_party_manage_btn.text = LocalizationManager.t("UI_TOWN_PARTY_MANAGE")
	_refresh_header()


func _apply_background_texture() -> void:
	var resolved: Texture2D = _resolve_background_texture()
	if _bg_texture_rect != null:
		_bg_texture_rect.texture = resolved
		_bg_texture_rect.visible = (resolved != null)
	if _dim_overlay != null:
		_dim_overlay.visible = (resolved != null)


func _resolve_background_texture() -> Texture2D:
	if background_texture != null:
		return background_texture
	for path: String in DEFAULT_BG_PATHS:
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is Texture2D:
				return res as Texture2D
		elif FileAccess.file_exists(path):
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			if img != null and not img.is_empty():
				return ImageTexture.create_from_image(img)
	return null


func _resolve_character_texture(ch: CharacterData, kind: String) -> Texture2D:
	if ch == null:
		return null
	if game_state != null and game_state.asset_registry != null and not ch.id.is_empty():
		var asset_id: String = "%s_%s" % [ch.id, kind]
		var reg_tex: Texture2D = game_state.asset_registry.get_texture("characters", asset_id, true)
		if reg_tex != null:
			return reg_tex
	if kind == "standing":
		return ch.resolve_standing_texture()
	return ch.resolve_face_texture()


func _is_tavern_state(state: ScreenState) -> bool:
	return state >= ScreenState.TAVERN_MAIN


func _get_current_town_name() -> String:
	return LocalizationManager.t(current_town_name_key)


func _format_depart_button_text(dungeon_name_key: String) -> String:
	return LocalizationManager.t("UI_TOWN_DEPART_TO", {
		"dungeon": LocalizationManager.t(dungeon_name_key),
	})


func _format_language_button_text() -> String:
	return "[%s]" % LocalizationManager.t("UI_LANG_LABEL", {"lang": LocalizationManager.get_locale_display_name()})


func _format_volume_row_text(label_key: String, step: int) -> String:
	var clamped: int = AudioConfig.clamp_volume_step(step)
	var filled: String = "■".repeat(clamped)
	var empty: String = "□".repeat(AudioConfig.MAX_VOLUME_STEP - clamped)
	var val_str: String = (
		LocalizationManager.t("UI_SETTINGS_VOLUME_MUTE")
		if clamped <= 0
		else "%d/%d" % [clamped, AudioConfig.MAX_VOLUME_STEP]
	)
	return "%s   ◀ %s%s %s ▶" % [LocalizationManager.t(label_key), filled, empty, val_str]


func _try_adjust_selected_config_volume(delta: int) -> bool:
	if _selected_menu_idx < 0 or _selected_menu_idx >= _menu_entries.size():
		return false
	var act_id: String = String(_menu_entries[_selected_menu_idx].get("id", ""))
	if act_id == "bgm_volume":
		adjust_config_volume("bgm", delta)
		return true
	if act_id == "sfx_volume":
		adjust_config_volume("sfx", delta)
		return true
	return false


func _get_audio_bgm_step() -> int:
	var am: AudioManager = _resolve_audio_manager()
	return am.get_bgm_volume_step() if am != null else AudioConfig.DEFAULT_VOLUME_STEP


func _get_audio_sfx_step() -> int:
	var am: AudioManager = _resolve_audio_manager()
	return am.get_sfx_volume_step() if am != null else AudioConfig.DEFAULT_VOLUME_STEP


func _resolve_audio_manager() -> AudioManager:
	if audio_manager != null:
		return audio_manager
	var p: Node = get_parent()
	if p != null:
		var grand: Node = p.get_parent()
		if grand != null:
			var found: Node = grand.get_node_or_null("AudioManager")
			if found is AudioManager:
				return found as AudioManager
	return null


func _get_data_db() -> DataDB:
	return game_state.data_db if (game_state != null and game_state.data_db != null and game_state.data_db.is_loaded()) else null


func _ensure_valid_party_slot() -> void:
	if party_manager == null:
		_selected_party_idx = 0
		return
	if party_manager.get_member_at(_selected_party_idx) != null:
		return
	_selected_party_idx = _find_next_occupied_slot(_selected_party_idx)


func _find_next_occupied_slot(from_slot: int) -> int:
	if party_manager == null:
		return 0
	for offset: int in range(1, PartyManager.MAX_PARTY_SIZE + 1):
		var cand: int = posmod(from_slot + offset, PartyManager.MAX_PARTY_SIZE)
		if party_manager.get_member_at(cand) != null:
			return cand
	return 0


func _get_focused_party_member() -> CharacterData:
	if party_manager == null:
		return null
	_ensure_valid_party_slot()
	return party_manager.get_member_at(_selected_party_idx)


func _get_selected_reserve_member() -> CharacterData:
	if party_manager == null:
		return null
	var reserves: Array[CharacterData] = party_manager.get_reserve_members()
	if _selected_reserve_idx < 0 or _selected_reserve_idx >= reserves.size():
		return null
	return reserves[_selected_reserve_idx]


func _get_reserve_size() -> int:
	return party_manager.get_reserve_size() if party_manager != null else 0


func _find_first_empty_slot() -> int:
	if party_manager == null:
		return 0
	var first_empty: int = party_manager.get_first_empty_slot()
	return first_empty if first_empty >= 0 else 0


func _get_remaining_pending_bp(ch: CharacterData) -> int:
	var spent: int = 0
	for k: Variant in _pending_bp_alloc.keys():
		spent += maxi(0, int(_pending_bp_alloc[k]))
	return maxi(0, ch.unspent_bp - spent)


func _notify_party_changed() -> void:
	if party_manager != null:
		party_manager.party_updated.emit()
	else:
		_refresh_all()


func _set_feedback(text: String) -> void:
	_last_feedback_text = text


func _get_race_display_name(race_id: String, db: DataDB) -> String:
	if db != null and db.is_loaded():
		var d: Dictionary = db.get_race(race_id)
		var k: String = String(d.get("name_key", ""))
		if not k.is_empty():
			return LocalizationManager.t(k)
	return race_id


func _get_class_display_name(cls_id: String, db: DataDB) -> String:
	if db != null and db.is_loaded():
		var d: Dictionary = db.get_class_def(cls_id)
		var k: String = String(d.get("name_key", ""))
		if not k.is_empty():
			return LocalizationManager.t(k)
	return cls_id


func _get_alignment_display_name(align_id: String, db: DataDB) -> String:
	if db != null and db.is_loaded():
		var d: Dictionary = db.get_alignment(align_id)
		var k: String = String(d.get("name_key", ""))
		if not k.is_empty():
			return LocalizationManager.t(k)
	return align_id


func _get_gender_display_name(gender_id: String, db: DataDB) -> String:
	if db != null and db.is_loaded():
		var d: Dictionary = db.get_gender(gender_id)
		var k: String = String(d.get("name_key", ""))
		if not k.is_empty():
			return LocalizationManager.t(k)
	return gender_id


func _collect_merged_tags(ch: CharacterData, db: DataDB) -> String:
	var tag_list: PackedStringArray = PackedStringArray()
	var seen: Dictionary = {}
	for t: String in ch.tags:
		if not t.is_empty() and not seen.has(t):
			seen[t] = true
			tag_list.append(t)
	if db != null and db.is_loaded():
		var race_def: Dictionary = db.get_race(ch.race_id)
		var r_tags: Variant = race_def.get("tags", [])
		if r_tags is Array:
			for rt: Variant in (r_tags as Array):
				var rt_s: String = String(rt)
				if not rt_s.is_empty() and not seen.has(rt_s):
					seen[rt_s] = true
					tag_list.append(rt_s)
	return ", ".join(tag_list) if not tag_list.is_empty() else LocalizationManager.t("UI_PM_NONE")


func _format_reasons(reasons: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for raw: Variant in reasons:
		var r: String = String(raw)
		if r == "same_class":
			parts.append(LocalizationManager.t("UI_GROWTH_REASON_SAME"))
		elif r.begins_with("alignment:"):
			parts.append(LocalizationManager.t("UI_GROWTH_REASON_ALIGN"))
		elif r.begins_with("gender:"):
			parts.append(LocalizationManager.t("UI_GROWTH_REASON_GENDER"))
		elif r.begins_with("tag:"):
			parts.append(LocalizationManager.t("UI_GROWTH_REASON_TAG", {"tag": r.substr(4)}))
		elif r.begins_with("stat:"):
			var body: String = r.substr(5)
			var chunks: PackedStringArray = body.split(":")
			if chunks.size() >= 2:
				var nums: PackedStringArray = chunks[1].split("<")
				if nums.size() >= 2:
					parts.append(LocalizationManager.t("UI_GROWTH_REASON_STAT", {
						"stat": chunks[0].to_upper(),
						"cur": nums[0],
						"req": nums[1],
					}))
					continue
			parts.append(r)
		else:
			parts.append(r)
	return ", ".join(parts)


func _get_asset_registry() -> AssetRegistry:
	return game_state.asset_registry if game_state != null else null


func _make_fixed_panel(
	node_name: String,
	pos: Vector2,
	sz: Vector2,
	_border_col: Color,
	_bg_col: Color,
	asset_key: String = ""
) -> Panel:
	var p: Panel = Panel.new()
	p.name = node_name
	p.position = pos
	p.custom_minimum_size = sz
	p.size = sz
	p.clip_contents = true
	var resolved_key: String = asset_key
	if resolved_key.is_empty():
		resolved_key = "panel_box" if (sz.x >= 128.0 and sz.y >= 128.0) else ("panel_box_sub" if sz.y >= 64.0 else "panel_box_compact")
	p.add_theme_stylebox_override("panel", UIStyleKit.get_panel_style(resolved_key, "", _get_asset_registry()))
	return p


func _make_clipped_label(pos: Vector2, sz: Vector2, font_size: int, color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.position = pos
	lbl.custom_minimum_size = sz
	lbl.size = sz
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _make_style(border_color: Color, bg_color: Color, border_w: int = 2) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.border_width_left = border_w
	style.border_width_top = border_w
	style.border_width_right = border_w
	style.border_width_bottom = border_w
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	return style
