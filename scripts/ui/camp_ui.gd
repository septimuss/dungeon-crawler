class_name CampUI
extends Control

## 던전 탐험 중 C 키로 진입하는 고정 사이즈(1280x720) 캠프 UI (SPEC-12.1).
## - SPEC-09.6.1 공용 컴포넌트(PartyBarUI, StandingPortraitUI, MenuStyleHelper, ModalPopup) 100% 재사용
## - 통일 조작계: W/S(메뉴·항목), A/D(파티원·수치 증감), Enter(확정), Space(뒤로/닫기)
## - GameState.is_transitioning 및 DialogUI/ModalPopup 활성 중 모든 입력 차단
## - 메뉴 4종: [자동 회복], [자동 회복 설정], [상태 / 스펠], [닫기]

enum ScreenState {
	CAMP_MAIN,
	CAMP_HEAL_CONFIG,
	CAMP_STATUS_SELECT,
	CAMP_STATUS_VIEW,
	CAMP_INVENTORY,
	CAMP_INVENTORY_TARGET,
}

const STAGE_SIZE: Vector2 = Vector2(1280.0, 720.0)
const LOCATION_BOX_SIZE: Vector2 = Vector2(280.0, 44.0)
const LEFT_MENU_SIZE: Vector2 = Vector2(260.0, 318.0)
const LEFT_MENU_ROW_HEIGHT: float = 48.0
const DETAIL_PANEL_SIZE: Vector2 = Vector2(760.0, 450.0)
const SELECT_PROMPT_SIZE: Vector2 = Vector2(520.0, 68.0)
const INV_VISIBLE_ROWS: int = 8

const PRIORITY_MODES: Array[String] = [
	"low_tier_first",
	"high_tier_first",
	"preferred_ids",
]
const CONFIG_ROW_COUNT: int = 9 # 0: threshold, 1: priority_mode, 2..8: tier 1..7 reserve

const SCRIM_COLOR: Color = Color(0.03, 0.04, 0.07, 0.72)
const PANEL_BG: Color = Color(0.05, 0.07, 0.11, 0.84)
const PANEL_BG_DARK: Color = Color(0.04, 0.05, 0.09, 0.86)
const ROW_BG_NORMAL: Color = Color(0.09, 0.11, 0.17, 0.90)
const ROW_BG_SELECTED: Color = Color(0.20, 0.25, 0.38, 0.98)
const BORDER_NORMAL: Color = Color(0.46, 0.50, 0.60, 0.92)
const BORDER_ACTIVE: Color = Color(1.0, 0.85, 0.30, 1.0)

@export var game_state: GameState
@export var party_manager: PartyManager
@export var dialog_ui: DialogUI
@export var message_log: MessageLogUI

var _camp_auto_heal_system: CampAutoHealSystem = CampAutoHealSystem.new()
var _growth_system: GrowthSystem = GrowthSystem.new()
var _equipment_system: EquipmentSystem = EquipmentSystem.new()
var _identify_service: IdentifyService = IdentifyService.new()

var _is_open: bool = false
var _screen_state: ScreenState = ScreenState.CAMP_MAIN
var _selected_menu_idx: int = 0
var _selected_config_row: int = 0
var _selected_party_idx: int = 0
var _selected_inv_idx: int = 0
var _inv_scroll_offset: int = 0
var _last_auto_heal_result: Dictionary = {}
var _last_camp_item_result: Dictionary = {}

# 고정 1280x720 프레임 및 공용 위젯
var _scrim_rect: ColorRect
var _stage_frame: Control
var _standing_ui: StandingPortraitUI
var _location_panel: Panel
var _title_label: Label
var _hint_panel: Panel
var _hint_label: Label
var _gold_panel: Panel
var _gold_label: Label

var _left_menu_panel: Panel
var _left_menu_buttons: Array[Button] = []

var _select_prompt_panel: Panel
var _select_prompt_label: Label

var _heal_config_panel: Panel
var _config_title_label: Label
var _config_rows: Array[Dictionary] = []
var _config_footer_label: Label

var _status_view_panel: Panel
var _status_title_label: Label
var _status_identity_label: Label
var _status_hp_life_label: Label
var _status_stats_header_label: Label
var _status_stat_labels: Array[Label] = []
var _status_slots_header_label: Label
var _status_slots_label: Label
var _status_spells_header_label: Label
var _status_spells_label: Label

var _inventory_panel: Panel
var _inv_title_label: Label
var _inv_rows: Array[Dictionary] = []
var _inv_empty_label: Label
var _inv_footer_label: Label

var _party_bar_ui: PartyBarUI
var _modal_popup: ModalPopup


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	_is_open = false
	_build_layout()
	_connect_signals()
	_refresh_localized_texts()


func _connect_signals() -> void:
	if game_state != null:
		if not game_state.mode_changed.is_connected(_on_mode_changed):
			game_state.mode_changed.connect(_on_mode_changed)
	if party_manager != null:
		if not party_manager.party_updated.is_connected(_refresh_all):
			party_manager.party_updated.connect(_refresh_all)
		if not party_manager.gold_changed.is_connected(_on_gold_changed):
			party_manager.gold_changed.connect(_on_gold_changed)
	if LocalizationManager != null and not LocalizationManager.locale_changed.is_connected(_on_locale_changed):
		LocalizationManager.locale_changed.connect(_on_locale_changed)


func _input(event: InputEvent) -> void:
	if game_state != null and game_state.is_transitioning:
		return
	if not (event is InputEventKey):
		return

	var key_ev: InputEventKey = event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return

	var code: int = key_ev.physical_keycode

	# 닫혀 있는 상태: Mode.EXPLORE + 전환 비활성 + 대사/모달 비활성 시 C 키로 캠프 진입
	if not _is_open:
		if code == KEY_C and _can_open_camp():
			open_camp()
			get_viewport().set_input_as_handled()
		return

	# 열려 있는 상태: 모달 팝업이 최우선으로 입력을 소비
	if _modal_popup != null and _modal_popup.is_open():
		_modal_popup.handle_key_event(key_ev)
		get_viewport().set_input_as_handled()
		return

	match _screen_state:
		ScreenState.CAMP_MAIN:
			_handle_main_key(code)
		ScreenState.CAMP_HEAL_CONFIG:
			_handle_config_key(code)
		ScreenState.CAMP_STATUS_SELECT:
			_handle_status_select_key(code)
		ScreenState.CAMP_STATUS_VIEW:
			_handle_status_view_key(code)
		ScreenState.CAMP_INVENTORY:
			_handle_inventory_key(code)
		ScreenState.CAMP_INVENTORY_TARGET:
			_handle_inventory_target_key(code)

	# 캠프 열림 동안 탐험 이동(WASD)/상호작용(E/Space)/오토맵(M)/캠프(C) 키 유출 완전 차단
	if code in [
		KEY_W, KEY_A, KEY_S, KEY_D,
		KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT,
		KEY_E, KEY_M, KEY_C, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE,
	]:
		get_viewport().set_input_as_handled()


## =========================================================
## 공개 제어 및 상태 조회 API
## =========================================================

func open_camp() -> bool:
	if not _can_open_camp():
		return false
	_is_open = true
	visible = true
	_selected_menu_idx = 0
	_selected_config_row = 0
	_ensure_valid_party_slot()
	if game_state != null and game_state.current_mode != GameState.Mode.CAMP:
		game_state.set_mode(GameState.Mode.CAMP)
	_set_screen_state(ScreenState.CAMP_MAIN)
	return true


func close_camp() -> void:
	if not _is_open:
		return
	if _modal_popup != null and _modal_popup.is_open():
		_modal_popup.close_popup()
	_is_open = false
	visible = false
	if game_state != null and game_state.current_mode == GameState.Mode.CAMP:
		game_state.set_mode(GameState.Mode.EXPLORE)


func is_camp_open() -> bool:
	return _is_open and visible


func get_screen_state() -> ScreenState:
	return _screen_state


func get_selected_menu_index() -> int:
	return _selected_menu_idx


func get_selected_config_row() -> int:
	return _selected_config_row


func get_selected_party_index() -> int:
	return _selected_party_idx


func get_last_auto_heal_result() -> Dictionary:
	return _last_auto_heal_result.duplicate(true)


func get_modal_popup() -> ModalPopup:
	return _modal_popup


func get_party_bar_ui() -> PartyBarUI:
	return _party_bar_ui


func get_standing_portrait_ui() -> StandingPortraitUI:
	return _standing_ui


func get_heal_config_panel() -> Panel:
	return _heal_config_panel


func get_status_view_panel() -> Panel:
	return _status_view_panel


func get_inventory_panel() -> Panel:
	return _inventory_panel


func get_selected_inventory_index() -> int:
	return _selected_inv_idx


func get_last_camp_item_result() -> Dictionary:
	return _last_camp_item_result.duplicate(true)


func get_inventory_view_text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	if _inv_title_label != null:
		parts.append(_inv_title_label.text)
	if _inv_empty_label != null and _inv_empty_label.visible:
		parts.append(_inv_empty_label.text)
	for row: Dictionary in _inv_rows:
		var pnl: Panel = row["panel"] as Panel
		if pnl != null and pnl.visible:
			parts.append("%s %s" % [(row["name_lbl"] as Label).text, (row["meta_lbl"] as Label).text])
	if _inv_footer_label != null and not _inv_footer_label.text.is_empty():
		parts.append(_inv_footer_label.text)
	return "\n".join(parts)


func get_left_menu_buttons() -> Array[Button]:
	return _left_menu_buttons


func get_fixed_panel_sizes() -> Dictionary:
	return {
		"location_box": _location_panel.size if _location_panel != null else Vector2.ZERO,
		"left_menu": _left_menu_panel.size if _left_menu_panel != null else Vector2.ZERO,
		"heal_config": _heal_config_panel.size if _heal_config_panel != null else Vector2.ZERO,
		"status_view": _status_view_panel.size if _status_view_panel != null else Vector2.ZERO,
		"party_bar": _party_bar_ui.size if _party_bar_ui != null else Vector2.ZERO,
		"standing": _standing_ui.size if _standing_ui != null else Vector2.ZERO,
	}


func get_status_view_text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	for lbl: Label in [
		_status_title_label,
		_status_identity_label,
		_status_hp_life_label,
		_status_stats_header_label,
	]:
		if lbl != null and not lbl.text.is_empty():
			parts.append(lbl.text)
	for s_lbl: Label in _status_stat_labels:
		if s_lbl != null and not s_lbl.text.is_empty():
			parts.append(s_lbl.text)
	for lbl2: Label in [
		_status_slots_header_label,
		_status_slots_label,
		_status_spells_header_label,
		_status_spells_label,
	]:
		if lbl2 != null and not lbl2.text.is_empty():
			parts.append(lbl2.text)
	return "\n".join(parts)


func get_config_view_text() -> String:
	var parts: PackedStringArray = PackedStringArray()
	if _config_title_label != null:
		parts.append(_config_title_label.text)
	for row: Dictionary in _config_rows:
		var name_lbl: Label = row["name_lbl"] as Label
		var val_lbl: Label = row["val_lbl"] as Label
		parts.append("%s: %s" % [name_lbl.text, val_lbl.text])
	return "\n".join(parts)


## =========================================================
## 내부 상태 판정 & 시그널 핸들러
## =========================================================

func _can_open_camp() -> bool:
	if game_state != null:
		if game_state.is_transitioning:
			return false
		if not game_state.is_exploring():
			return false
	if dialog_ui != null and dialog_ui.is_open():
		return false
	if _modal_popup != null and _modal_popup.is_open():
		return false
	return true


func _on_mode_changed(new_mode: GameState.Mode) -> void:
	if new_mode != GameState.Mode.CAMP and _is_open:
		if _modal_popup != null and _modal_popup.is_open():
			_modal_popup.close_popup()
		_is_open = false
		visible = false


func _on_gold_changed(_new_gold: int) -> void:
	if _is_open:
		_refresh_top_bar()


func _on_locale_changed(_new_locale: String) -> void:
	_refresh_localized_texts()
	if _is_open:
		_refresh_all()


## =========================================================
## 레이아웃 구축 (1280 x 720 고정 프레임, SPEC-09.6.1 통일)
## =========================================================

func _build_layout() -> void:
	_scrim_rect = ColorRect.new()
	_scrim_rect.name = "CampBackdropScrim"
	_scrim_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_scrim_rect.color = SCRIM_COLOR
	_scrim_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_scrim_rect)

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

	# 1. 공용 우측 하단 스탠딩 일러스트 (세부 패널보다 하위 레이어)
	_standing_ui = StandingPortraitUI.new()
	_standing_ui.name = "StandingPortraitUI"
	_standing_ui.custom_minimum_size = STAGE_SIZE
	_standing_ui.size = STAGE_SIZE
	_standing_ui.visible = false
	_stage_frame.add_child(_standing_ui)

	# 2. 상단 고정 바 (위치/제목 + 조작 힌트 + 골드)
	_location_panel = _make_fixed_panel("LocationBox", Vector2(20.0, 16.0), LOCATION_BOX_SIZE, BORDER_NORMAL, PANEL_BG)
	_stage_frame.add_child(_location_panel)

	_title_label = _make_clipped_label(Vector2(14.0, 6.0), Vector2(252.0, 32.0), 20, Color(1.0, 0.94, 0.78))
	_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_location_panel.add_child(_title_label)

	_hint_panel = _make_fixed_panel("HintBar", Vector2(316.0, 16.0), Vector2(668.0, 44.0), BORDER_NORMAL, PANEL_BG_DARK)
	_stage_frame.add_child(_hint_panel)

	_hint_label = _make_clipped_label(Vector2(14.0, 8.0), Vector2(640.0, 28.0), 13, Color(0.80, 0.85, 0.92))
	_hint_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hint_panel.add_child(_hint_label)

	_gold_panel = _make_fixed_panel("GoldBox", Vector2(1000.0, 16.0), Vector2(260.0, 44.0), BORDER_NORMAL, PANEL_BG)
	_stage_frame.add_child(_gold_panel)

	_gold_label = _make_clipped_label(Vector2(14.0, 4.0), Vector2(232.0, 36.0), 15, Color(1.0, 0.86, 0.32))
	_gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gold_panel.add_child(_gold_label)

	# 3. 좌측 고정 캠프 메뉴 패널 (4종 고정 버튼)
	_build_left_menu_panel()

	# 4. 세부 작업 패널들 (스탠딩 상위 반투명 레이어)
	_build_select_prompt_panel()
	_build_heal_config_panel()
	_build_status_view_panel()
	_build_inventory_panel()

	# 5. 공용 하단 6인 고정 파티 바 (1240 x 124)
	_party_bar_ui = PartyBarUI.new()
	_party_bar_ui.name = "PartyBarUI"
	_party_bar_ui.position = Vector2(20.0, 580.0)
	_party_bar_ui.slot_clicked.connect(_on_party_slot_clicked)
	_party_bar_ui.slot_hovered.connect(_on_party_slot_hovered)
	_stage_frame.add_child(_party_bar_ui)

	# 6. 공용 정중앙 모달 팝업 (Notice / Confirm)
	_modal_popup = ModalPopup.new()
	_modal_popup.name = "ModalPopup"
	add_child(_modal_popup)


func _build_left_menu_panel() -> void:
	_left_menu_panel = _make_fixed_panel("LeftMenuPanel", Vector2(20.0, 84.0), LEFT_MENU_SIZE, BORDER_NORMAL, PANEL_BG)
	_stage_frame.add_child(_left_menu_panel)

	_left_menu_buttons.clear()
	for i: int in range(5):
		var btn: Button = Button.new()
		btn.name = "CampMenuRow_%d" % i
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
			if _is_open and _screen_state == ScreenState.CAMP_MAIN and not _is_modal_open():
				_selected_menu_idx = idx_capture
				_refresh_left_menu_styles()
		)
		btn.pressed.connect(func() -> void:
			if _is_open and _screen_state == ScreenState.CAMP_MAIN and not _is_modal_open():
				_selected_menu_idx = idx_capture
				_activate_selected_menu()
		)
		_left_menu_panel.add_child(btn)
		_left_menu_buttons.append(btn)


func _build_select_prompt_panel() -> void:
	_select_prompt_panel = _make_fixed_panel(
		"SelectPromptPanel",
		Vector2(300.0, 84.0),
		SELECT_PROMPT_SIZE,
		BORDER_ACTIVE,
		PANEL_BG
	)
	_select_prompt_panel.visible = false
	_stage_frame.add_child(_select_prompt_panel)

	_select_prompt_label = _make_clipped_label(Vector2(18.0, 12.0), Vector2(484.0, 44.0), 16, Color(1.0, 0.94, 0.78))
	_select_prompt_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_select_prompt_panel.add_child(_select_prompt_label)


func _build_heal_config_panel() -> void:
	_heal_config_panel = _make_fixed_panel(
		"CampHealConfigPanel",
		Vector2(240.0, 84.0),
		DETAIL_PANEL_SIZE,
		BORDER_ACTIVE,
		PANEL_BG
	)
	_heal_config_panel.visible = false
	_stage_frame.add_child(_heal_config_panel)

	_config_title_label = _make_clipped_label(Vector2(20.0, 14.0), Vector2(720.0, 30.0), 20, Color(1.0, 0.94, 0.74))
	_heal_config_panel.add_child(_config_title_label)

	var div1: ColorRect = ColorRect.new()
	div1.position = Vector2(20.0, 48.0)
	div1.size = Vector2(720.0, 2.0)
	div1.color = Color(0.36, 0.42, 0.54, 0.85)
	_heal_config_panel.add_child(div1)

	_config_rows.clear()
	for i: int in range(CONFIG_ROW_COUNT):
		var row_y: float = 58.0 + float(i) * 38.0
		var row_panel: Panel = _make_fixed_panel(
			"ConfigRow_%d" % i,
			Vector2(20.0, row_y),
			Vector2(720.0, 34.0),
			BORDER_NORMAL,
			ROW_BG_NORMAL,
			1
		)
		row_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		var row_idx: int = i
		row_panel.mouse_entered.connect(func() -> void:
			if _is_open and _screen_state == ScreenState.CAMP_HEAL_CONFIG and not _is_modal_open():
				_selected_config_row = row_idx
				_refresh_heal_config_view()
		)
		_heal_config_panel.add_child(row_panel)

		var name_lbl: Label = _make_clipped_label(Vector2(14.0, 5.0), Vector2(400.0, 24.0), 15, Color(0.92, 0.94, 0.98))
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row_panel.add_child(name_lbl)

		var val_lbl: Label = _make_clipped_label(Vector2(430.0, 5.0), Vector2(276.0, 24.0), 15, Color(1.0, 0.90, 0.60))
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row_panel.add_child(val_lbl)

		_config_rows.append({
			"panel": row_panel,
			"name_lbl": name_lbl,
			"val_lbl": val_lbl,
		})

	_config_footer_label = _make_clipped_label(Vector2(20.0, 410.0), Vector2(720.0, 28.0), 13, Color(0.74, 0.84, 0.96))
	_config_footer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_heal_config_panel.add_child(_config_footer_label)


func _build_status_view_panel() -> void:
	_status_view_panel = _make_fixed_panel(
		"CampStatusViewPanel",
		Vector2(240.0, 84.0),
		DETAIL_PANEL_SIZE,
		BORDER_ACTIVE,
		PANEL_BG
	)
	_status_view_panel.visible = false
	_stage_frame.add_child(_status_view_panel)

	_status_title_label = _make_clipped_label(Vector2(20.0, 12.0), Vector2(720.0, 30.0), 20, Color(1.0, 0.94, 0.74))
	_status_identity_label = _make_clipped_label(Vector2(20.0, 44.0), Vector2(720.0, 24.0), 14, Color(0.90, 0.94, 0.98))
	_status_hp_life_label = _make_clipped_label(Vector2(20.0, 70.0), Vector2(720.0, 24.0), 15, Color(0.76, 0.96, 0.82))
	_status_view_panel.add_child(_status_title_label)
	_status_view_panel.add_child(_status_identity_label)
	_status_view_panel.add_child(_status_hp_life_label)

	var div1: ColorRect = ColorRect.new()
	div1.position = Vector2(20.0, 100.0)
	div1.size = Vector2(720.0, 2.0)
	div1.color = Color(0.36, 0.42, 0.54, 0.85)
	_status_view_panel.add_child(div1)

	_status_stats_header_label = _make_clipped_label(Vector2(20.0, 108.0), Vector2(720.0, 22.0), 14, Color(0.68, 0.92, 1.0))
	_status_view_panel.add_child(_status_stats_header_label)

	_status_stat_labels.clear()
	for i: int in range(CharacterData.STAT_KEYS.size()):
		var col: int = i % 3
		var row: int = int(i / 3)
		var s_lbl: Label = _make_clipped_label(
			Vector2(20.0 + float(col) * 240.0, 134.0 + float(row) * 26.0),
			Vector2(230.0, 24.0),
			14,
			Color(0.92, 0.95, 0.98)
		)
		_status_view_panel.add_child(s_lbl)
		_status_stat_labels.append(s_lbl)

	var div2: ColorRect = ColorRect.new()
	div2.position = Vector2(20.0, 192.0)
	div2.size = Vector2(720.0, 2.0)
	div2.color = Color(0.36, 0.42, 0.54, 0.85)
	_status_view_panel.add_child(div2)

	_status_slots_header_label = _make_clipped_label(Vector2(20.0, 200.0), Vector2(720.0, 22.0), 14, Color(0.80, 0.76, 1.0))
	_status_view_panel.add_child(_status_slots_header_label)

	_status_slots_label = _make_clipped_label(Vector2(20.0, 226.0), Vector2(720.0, 68.0), 13, Color(0.76, 0.90, 1.0))
	_status_slots_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_slots_label.max_lines_visible = 3
	_status_view_panel.add_child(_status_slots_label)

	var div3: ColorRect = ColorRect.new()
	div3.position = Vector2(20.0, 300.0)
	div3.size = Vector2(720.0, 2.0)
	div3.color = Color(0.36, 0.42, 0.54, 0.85)
	_status_view_panel.add_child(div3)

	_status_spells_header_label = _make_clipped_label(Vector2(20.0, 308.0), Vector2(720.0, 22.0), 14, Color(0.96, 0.88, 0.64))
	_status_view_panel.add_child(_status_spells_header_label)

	_status_spells_label = _make_clipped_label(Vector2(20.0, 334.0), Vector2(720.0, 104.0), 13, Color(0.90, 0.92, 0.98))
	_status_spells_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status_spells_label.max_lines_visible = 5
	_status_view_panel.add_child(_status_spells_label)


func _build_inventory_panel() -> void:
	_inventory_panel = _make_fixed_panel(
		"CampInventoryPanel",
		Vector2(240.0, 84.0),
		DETAIL_PANEL_SIZE,
		BORDER_ACTIVE,
		PANEL_BG
	)
	_inventory_panel.visible = false
	_stage_frame.add_child(_inventory_panel)

	_inv_title_label = _make_clipped_label(Vector2(20.0, 14.0), Vector2(720.0, 30.0), 20, Color(1.0, 0.94, 0.74))
	_inventory_panel.add_child(_inv_title_label)

	var inv_div: ColorRect = ColorRect.new()
	inv_div.position = Vector2(20.0, 48.0)
	inv_div.size = Vector2(720.0, 2.0)
	inv_div.color = Color(0.36, 0.42, 0.54, 0.85)
	_inventory_panel.add_child(inv_div)

	_inv_rows.clear()
	for i: int in range(INV_VISIBLE_ROWS):
		var row_y: float = 58.0 + float(i) * 40.0
		var row_panel: Panel = _make_fixed_panel(
			"InvRow_%d" % i,
			Vector2(20.0, row_y),
			Vector2(720.0, 36.0),
			BORDER_NORMAL,
			ROW_BG_NORMAL,
			1
		)
		row_panel.mouse_filter = Control.MOUSE_FILTER_STOP
		var vis_idx: int = i
		row_panel.mouse_entered.connect(func() -> void:
			if _is_open and _screen_state == ScreenState.CAMP_INVENTORY and not _is_modal_open() and party_manager != null:
				var abs_i: int = _inv_scroll_offset + vis_idx
				if abs_i >= 0 and abs_i < party_manager.party_inventory.items.size():
					_selected_inv_idx = abs_i
					_refresh_inventory_view()
		)
		_inventory_panel.add_child(row_panel)

		var name_lbl: Label = _make_clipped_label(Vector2(14.0, 6.0), Vector2(460.0, 24.0), 15, Color(0.92, 0.94, 0.98))
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row_panel.add_child(name_lbl)

		var meta_lbl: Label = _make_clipped_label(Vector2(484.0, 6.0), Vector2(222.0, 24.0), 14, Color(0.76, 0.88, 0.98))
		meta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		meta_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row_panel.add_child(meta_lbl)

		_inv_rows.append({
			"panel": row_panel,
			"name_lbl": name_lbl,
			"meta_lbl": meta_lbl,
		})

	_inv_empty_label = _make_clipped_label(Vector2(20.0, 180.0), Vector2(720.0, 40.0), 16, Color(0.70, 0.75, 0.84))
	_inv_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_inv_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_inv_empty_label.visible = false
	_inventory_panel.add_child(_inv_empty_label)

	_inv_footer_label = _make_clipped_label(Vector2(20.0, 392.0), Vector2(720.0, 46.0), 13, Color(0.78, 0.86, 0.96))
	_inv_footer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_inv_footer_label.max_lines_visible = 2
	_inventory_panel.add_child(_inv_footer_label)


## =========================================================
## 입력 라우팅 (통일 조작계: WASD/방향키 + Enter + Space)
## =========================================================

func _handle_main_key(code: int) -> void:
	match code:
		KEY_W, KEY_UP:
			_selected_menu_idx = posmod(_selected_menu_idx - 1, _left_menu_buttons.size())
			_refresh_left_menu_styles()
		KEY_S, KEY_DOWN:
			_selected_menu_idx = posmod(_selected_menu_idx + 1, _left_menu_buttons.size())
			_refresh_left_menu_styles()
		KEY_ENTER, KEY_KP_ENTER:
			_activate_selected_menu()
		KEY_SPACE, KEY_ESCAPE:
			close_camp()


func _activate_selected_menu() -> void:
	match _selected_menu_idx:
		0:
			_execute_auto_heal()
		1:
			_selected_config_row = 0
			_set_screen_state(ScreenState.CAMP_HEAL_CONFIG)
		2:
			_ensure_valid_party_slot()
			_set_screen_state(ScreenState.CAMP_STATUS_SELECT)
		3:
			_selected_inv_idx = 0
			_inv_scroll_offset = 0
			_set_screen_state(ScreenState.CAMP_INVENTORY)
		4:
			close_camp()


func _handle_config_key(code: int) -> void:
	match code:
		KEY_W, KEY_UP:
			_selected_config_row = posmod(_selected_config_row - 1, CONFIG_ROW_COUNT)
			_refresh_heal_config_view()
		KEY_S, KEY_DOWN:
			_selected_config_row = posmod(_selected_config_row + 1, CONFIG_ROW_COUNT)
			_refresh_heal_config_view()
		KEY_A, KEY_LEFT:
			_adjust_config_row(_selected_config_row, -1)
		KEY_D, KEY_RIGHT:
			_adjust_config_row(_selected_config_row, 1)
		KEY_SPACE, KEY_ESCAPE:
			_set_screen_state(ScreenState.CAMP_MAIN)


func _handle_status_select_key(code: int) -> void:
	match code:
		KEY_A, KEY_LEFT, KEY_W, KEY_UP:
			_move_party_cursor(-1)
		KEY_D, KEY_RIGHT, KEY_S, KEY_DOWN:
			_move_party_cursor(1)
		KEY_ENTER, KEY_KP_ENTER:
			if _get_focused_party_member() != null:
				_set_screen_state(ScreenState.CAMP_STATUS_VIEW)
		KEY_SPACE, KEY_ESCAPE:
			_set_screen_state(ScreenState.CAMP_MAIN)


func _handle_status_view_key(code: int) -> void:
	match code:
		KEY_A, KEY_LEFT:
			_move_party_cursor(-1)
			_refresh_status_view()
		KEY_D, KEY_RIGHT:
			_move_party_cursor(1)
			_refresh_status_view()
		KEY_SPACE, KEY_ESCAPE:
			_set_screen_state(ScreenState.CAMP_STATUS_SELECT)


func _handle_inventory_key(code: int) -> void:
	var count: int = party_manager.party_inventory.items.size() if party_manager != null else 0
	match code:
		KEY_W, KEY_UP:
			if count > 0:
				_selected_inv_idx = posmod(_selected_inv_idx - 1, count)
				_refresh_inventory_view()
		KEY_S, KEY_DOWN:
			if count > 0:
				_selected_inv_idx = posmod(_selected_inv_idx + 1, count)
				_refresh_inventory_view()
		KEY_ENTER, KEY_KP_ENTER:
			if count > 0 and _is_selected_inv_camp_usable():
				_ensure_valid_party_slot()
				_set_screen_state(ScreenState.CAMP_INVENTORY_TARGET)
		KEY_SPACE, KEY_ESCAPE:
			_set_screen_state(ScreenState.CAMP_MAIN)


func _handle_inventory_target_key(code: int) -> void:
	match code:
		KEY_A, KEY_LEFT, KEY_W, KEY_UP:
			_move_party_cursor(-1)
		KEY_D, KEY_RIGHT, KEY_S, KEY_DOWN:
			_move_party_cursor(1)
		KEY_ENTER, KEY_KP_ENTER:
			_execute_camp_inventory_item()
		KEY_SPACE, KEY_ESCAPE:
			_set_screen_state(ScreenState.CAMP_INVENTORY)


func _on_party_slot_hovered(slot_index: int) -> void:
	if not _is_open or _is_modal_open() or party_manager == null:
		return
	if _screen_state != ScreenState.CAMP_STATUS_SELECT and _screen_state != ScreenState.CAMP_INVENTORY_TARGET:
		return
	if party_manager.get_member_at(slot_index) != null:
		_selected_party_idx = slot_index
		_refresh_standing_panel()
		_refresh_party_bar()


func _on_party_slot_clicked(slot_index: int) -> void:
	if not _is_open or _is_modal_open() or party_manager == null:
		return
	if party_manager.get_member_at(slot_index) == null:
		return
	if _screen_state == ScreenState.CAMP_STATUS_SELECT:
		_selected_party_idx = slot_index
		_set_screen_state(ScreenState.CAMP_STATUS_VIEW)
	elif _screen_state == ScreenState.CAMP_INVENTORY_TARGET:
		_selected_party_idx = slot_index
		_execute_camp_inventory_item()


## =========================================================
## 비즈니스 로직 (자동 회복 실행 및 설정 즉시 반영)
## =========================================================

func _execute_auto_heal() -> void:
	if party_manager == null:
		return
	var db: DataDB = _get_data_db()
	var res: Dictionary = _camp_auto_heal_system.execute_auto_heal(
		party_manager.get_slots(),
		party_manager.camp_auto_heal_rule,
		db
	)
	_last_auto_heal_result = res.duplicate(true)
	var casts: int = int(res.get("casts", 0))
	var healed: int = int(res.get("total_healed", 0))
	var msg: String
	if casts > 0:
		msg = LocalizationManager.t("UI_CAMP_AUTO_HEAL_DONE", {"casts": casts, "healed": healed})
	else:
		msg = LocalizationManager.t("UI_CAMP_AUTO_HEAL_NONE")

	party_manager.party_updated.emit()
	_refresh_all()
	if message_log != null:
		message_log.add_message(msg, Color(0.65, 0.94, 0.72))
	if _modal_popup != null:
		_modal_popup.show_notice(msg)


func _adjust_config_row(row_idx: int, delta: int) -> void:
	if party_manager == null:
		return
	var rule: Dictionary = CampAutoHealSystem.normalize_rule(party_manager.camp_auto_heal_rule)
	match row_idx:
		0:
			var cur_pct: int = int(rule.get("hp_threshold_pct", 80))
			rule["hp_threshold_pct"] = clampi(cur_pct + delta * 10, 10, 100)
		1:
			var cur_mode: String = String(rule.get("priority_mode", "low_tier_first"))
			var m_idx: int = PRIORITY_MODES.find(cur_mode)
			if m_idx < 0:
				m_idx = 0
			rule["priority_mode"] = PRIORITY_MODES[posmod(m_idx + delta, PRIORITY_MODES.size())]
		_:
			var tier: int = row_idx - 1 # row 2..8 -> tier 1..7
			if tier >= 1 and tier <= CharacterData.MAX_SPELL_TIER:
				var res_map: Dictionary = rule["reserve_slots_by_tier"] as Dictionary
				var cur_res: int = int(res_map.get(tier, 0))
				res_map[tier] = clampi(cur_res + delta, 0, CharacterData.MAX_SPELL_SLOTS_PER_TIER)
				rule["reserve_slots_by_tier"] = res_map

	party_manager.camp_auto_heal_rule = rule
	_refresh_heal_config_view()


## =========================================================
## 화면 상태 전환 및 UI 갱신
## =========================================================

func _set_screen_state(new_state: ScreenState) -> void:
	_screen_state = new_state
	_left_menu_panel.visible = (_screen_state == ScreenState.CAMP_MAIN)
	_select_prompt_panel.visible = (_screen_state in [ScreenState.CAMP_STATUS_SELECT, ScreenState.CAMP_INVENTORY_TARGET])
	_heal_config_panel.visible = (_screen_state == ScreenState.CAMP_HEAL_CONFIG)
	_status_view_panel.visible = (_screen_state == ScreenState.CAMP_STATUS_VIEW)
	_inventory_panel.visible = (_screen_state == ScreenState.CAMP_INVENTORY)
	_standing_ui.visible = (_screen_state in [ScreenState.CAMP_STATUS_SELECT, ScreenState.CAMP_STATUS_VIEW, ScreenState.CAMP_INVENTORY_TARGET])
	_refresh_all()


func _refresh_all() -> void:
	if not _is_open:
		return
	_refresh_top_bar()
	_refresh_left_menu_styles()
	_refresh_standing_panel()
	_refresh_party_bar()
	if _screen_state == ScreenState.CAMP_STATUS_SELECT:
		_select_prompt_label.text = LocalizationManager.t("UI_CAMP_SELECT_PROMPT")
	elif _screen_state == ScreenState.CAMP_INVENTORY_TARGET:
		_select_prompt_label.text = LocalizationManager.t("UI_CAMP_INV_TARGET_PROMPT")
	elif _screen_state == ScreenState.CAMP_HEAL_CONFIG:
		_refresh_heal_config_view()
	elif _screen_state == ScreenState.CAMP_STATUS_VIEW:
		_refresh_status_view()
	elif _screen_state == ScreenState.CAMP_INVENTORY:
		_refresh_inventory_view()


func _refresh_localized_texts() -> void:
	_refresh_top_bar()
	_refresh_left_menu_styles()
	if _select_prompt_label != null:
		_select_prompt_label.text = LocalizationManager.t("UI_CAMP_SELECT_PROMPT")
	if _config_title_label != null:
		_config_title_label.text = LocalizationManager.t("UI_CAMP_CONFIG_TITLE")
	if _config_footer_label != null:
		_config_footer_label.text = LocalizationManager.t("UI_CAMP_CONFIG_FOOTER")


func _refresh_top_bar() -> void:
	if _title_label != null:
		var floor_id: int = game_state.current_floor if game_state != null else MapData.START_FLOOR
		var floor_short: String = MapData.get_floor_short_name(floor_id)
		_title_label.text = "%s (%s)" % [LocalizationManager.t("UI_CAMP_TITLE"), floor_short]
	if _hint_label != null:
		match _screen_state:
			ScreenState.CAMP_HEAL_CONFIG:
				_hint_label.text = LocalizationManager.t("UI_CAMP_HINT_CONFIG")
			ScreenState.CAMP_STATUS_SELECT:
				_hint_label.text = LocalizationManager.t("UI_CAMP_HINT_STATUS_SELECT")
			ScreenState.CAMP_STATUS_VIEW:
				_hint_label.text = LocalizationManager.t("UI_CAMP_HINT_STATUS_VIEW")
			ScreenState.CAMP_INVENTORY:
				_hint_label.text = LocalizationManager.t("UI_CAMP_HINT_INVENTORY")
			ScreenState.CAMP_INVENTORY_TARGET:
				_hint_label.text = LocalizationManager.t("UI_CAMP_HINT_INV_TARGET")
			_:
				_hint_label.text = LocalizationManager.t("UI_CAMP_HINT_MAIN")
	if _gold_label != null:
		var g: int = party_manager.gold if party_manager != null else 0
		_gold_label.text = "GOLD: %d G" % g


func _refresh_left_menu_styles() -> void:
	var keys: Array[String] = [
		"UI_CAMP_MENU_AUTO_HEAL",
		"UI_CAMP_MENU_HEAL_CONFIG",
		"UI_CAMP_MENU_STATUS_SPELLS",
		"UI_CAMP_MENU_INVENTORY",
		"UI_CAMP_MENU_CLOSE",
	]
	for i: int in range(mini(_left_menu_buttons.size(), keys.size())):
		MenuStyleHelper.apply_menu_button_style(
			_left_menu_buttons[i],
			LocalizationManager.t(keys[i]),
			i == _selected_menu_idx,
			false
		)


func _refresh_standing_panel() -> void:
	if _standing_ui == null or not _standing_ui.visible:
		return
	var ch: CharacterData = _get_focused_party_member()
	_standing_ui.setup(game_state.asset_registry if game_state != null else null)
	_standing_ui.set_character(ch)


func _refresh_party_bar() -> void:
	if _party_bar_ui == null or party_manager == null:
		return
	_ensure_valid_party_slot()
	var highlight_slot: int = -1
	if _screen_state in [ScreenState.CAMP_STATUS_SELECT, ScreenState.CAMP_STATUS_VIEW, ScreenState.CAMP_INVENTORY_TARGET]:
		highlight_slot = _selected_party_idx
	_party_bar_ui.setup(game_state.asset_registry if game_state != null else null)
	_party_bar_ui.refresh_slots(party_manager.get_slots(), highlight_slot, PartyBarUI.BORDER_ACTIVE)


func _refresh_heal_config_view() -> void:
	if _heal_config_panel == null or party_manager == null:
		return
	_config_title_label.text = LocalizationManager.t("UI_CAMP_CONFIG_TITLE")
	_config_footer_label.text = LocalizationManager.t("UI_CAMP_CONFIG_FOOTER")

	var rule: Dictionary = CampAutoHealSystem.normalize_rule(party_manager.camp_auto_heal_rule)
	var pct: int = int(rule.get("hp_threshold_pct", 80))
	var mode_str: String = String(rule.get("priority_mode", "low_tier_first"))
	var res_map: Dictionary = rule.get("reserve_slots_by_tier", {}) as Dictionary

	for i: int in range(_config_rows.size()):
		var row: Dictionary = _config_rows[i]
		var panel: Panel = row["panel"] as Panel
		var name_lbl: Label = row["name_lbl"] as Label
		var val_lbl: Label = row["val_lbl"] as Label
		var is_sel: bool = (i == _selected_config_row)
		var prefix: String = MenuStyleHelper.ARROW_PREFIX if is_sel else MenuStyleHelper.IDLE_PREFIX

		if i == 0:
			name_lbl.text = prefix + LocalizationManager.t("UI_CAMP_CONFIG_THRESHOLD")
			val_lbl.text = "< %d%% >" % pct
		elif i == 1:
			name_lbl.text = prefix + LocalizationManager.t("UI_CAMP_CONFIG_PRIORITY")
			val_lbl.text = "< %s >" % _get_priority_mode_label(mode_str)
		else:
			var tier: int = i - 1
			var res_val: int = int(res_map.get(tier, 0))
			name_lbl.text = prefix + LocalizationManager.t("UI_CAMP_CONFIG_RESERVE_TIER", {"tier": tier})
			val_lbl.text = "< %d >" % res_val

		panel.add_theme_stylebox_override(
			"panel",
			_make_style(
				BORDER_ACTIVE if is_sel else BORDER_NORMAL,
				ROW_BG_SELECTED if is_sel else ROW_BG_NORMAL,
				2 if is_sel else 1
			)
		)
		name_lbl.add_theme_color_override(
			"font_color",
			Color(1.0, 0.94, 0.72) if is_sel else Color(0.90, 0.92, 0.96)
		)
		val_lbl.add_theme_color_override(
			"font_color",
			Color(1.0, 0.92, 0.48) if is_sel else Color(0.76, 0.86, 0.96)
		)


func _refresh_status_view() -> void:
	if _status_view_panel == null:
		return
	var ch: CharacterData = _get_focused_party_member()
	if ch == null:
		return

	var db: DataDB = _get_data_db()
	var race_name: String = _resolve_race_name(ch.race_id, db)
	var cls_name: String = _resolve_class_name(ch.class_id, db)
	var life_text: String = LocalizationManager.t("UI_STATUS_ALIVE" if ch.is_alive() else "UI_STATUS_DEAD")
	var next_exp: int = _growth_system.get_required_exp_for_level(ch.level + 1, ch.race_id, ch.class_id, db)

	_status_title_label.text = LocalizationManager.t("UI_CAMP_STATUS_TITLE", {"name": ch.display_name})
	_status_identity_label.text = "%s / %s  |  Lv.%d  (EXP %d / %d, BP %d)" % [
		race_name,
		cls_name,
		ch.level,
		ch.exp,
		next_exp,
		ch.unspent_bp,
	]
	_status_hp_life_label.text = LocalizationManager.t("UI_PM_STATUS_HP_LIFE", {
		"hp": ch.chp,
		"mhp": ch.mhp,
		"life": life_text,
	})
	_status_stats_header_label.text = LocalizationManager.t("UI_PM_STATUS_STATS_HEADER")
	_status_slots_header_label.text = LocalizationManager.t("UI_PM_STATUS_SPELLS_HEADER")
	_status_spells_header_label.text = LocalizationManager.t("UI_SPELL_LEARNED_HEADER")

	for i: int in range(mini(CharacterData.STAT_KEYS.size(), _status_stat_labels.size())):
		var stat_id: String = CharacterData.STAT_KEYS[i]
		_status_stat_labels[i].text = "%s: %d / %d" % [stat_id.to_upper(), ch.get_stat(stat_id), ch.get_stat_cap(stat_id, db)]

	# 계통별 1~7단계 spell_slots (current / max)
	if ch.spell_slots.is_empty():
		_status_slots_label.text = LocalizationManager.t("UI_PM_NONE")
	else:
		var slot_lines: PackedStringArray = PackedStringArray()
		var keys: Array = ch.spell_slots.keys()
		keys.sort()
		for sk_raw: Variant in keys:
			var sc_id: String = String(sk_raw)
			var sc_name: String = _resolve_school_name(sc_id, db)
			var tier_parts: PackedStringArray = PackedStringArray()
			for tier: int in range(1, CharacterData.MAX_SPELL_TIER + 1):
				var sl: Dictionary = ch.get_spell_slot(sc_id, tier)
				tier_parts.append("T%d:%d/%d" % [tier, int(sl.get("current", 0)), int(sl.get("max", 0))])
			slot_lines.append("[%s] %s" % [sc_name, "  ".join(tier_parts)])
		_status_slots_label.text = "\n".join(slot_lines)

	# 습득 주문(learned_spells) 목록
	if ch.learned_spells.is_empty():
		_status_spells_label.text = LocalizationManager.t("UI_SPELL_NONE_LEARNED")
	else:
		var sp_lines: PackedStringArray = PackedStringArray()
		for sp_id: String in ch.learned_spells:
			if db != null and db.is_loaded():
				var sp_def: Dictionary = db.get_spell(sp_id)
				if not sp_def.is_empty():
					var sp_name: String = LocalizationManager.t(String(sp_def.get("name_key", sp_id)))
					var sp_desc: String = LocalizationManager.t(String(sp_def.get("desc_key", "")))
					var t_num: int = int(sp_def.get("tier", 1))
					var forget_tag: String = " " + LocalizationManager.t("UI_SPELL_FORGETS_TAG") if bool(sp_def.get("forgets_on_use", false)) else ""
					sp_lines.append("[T%d] %s%s — %s" % [t_num, sp_name, forget_tag, sp_desc])
					continue
			sp_lines.append("- %s" % sp_id)
		_status_spells_label.text = "\n".join(sp_lines)


func _refresh_inventory_view() -> void:
	if _inventory_panel == null or party_manager == null:
		return
	var db: DataDB = _get_data_db()
	var inv_items: Array[Dictionary] = party_manager.party_inventory.items
	var count: int = inv_items.size()
	_inv_title_label.text = LocalizationManager.t("UI_CAMP_INV_TITLE", {
		"used": count,
		"cap": party_manager.party_inventory.max_capacity,
	})
	_inv_empty_label.visible = (count == 0)
	_inv_empty_label.text = LocalizationManager.t("UI_CAMP_INV_EMPTY")

	if count == 0:
		_selected_inv_idx = 0
		_inv_scroll_offset = 0
		for row: Dictionary in _inv_rows:
			(row["panel"] as Panel).visible = false
		_inv_footer_label.text = LocalizationManager.t("UI_CAMP_HINT_INVENTORY")
		return

	_selected_inv_idx = clampi(_selected_inv_idx, 0, count - 1)
	if _selected_inv_idx < _inv_scroll_offset:
		_inv_scroll_offset = _selected_inv_idx
	elif _selected_inv_idx >= _inv_scroll_offset + INV_VISIBLE_ROWS:
		_inv_scroll_offset = _selected_inv_idx - INV_VISIBLE_ROWS + 1

	for i: int in range(INV_VISIBLE_ROWS):
		var row: Dictionary = _inv_rows[i]
		var pnl: Panel = row["panel"] as Panel
		var abs_idx: int = _inv_scroll_offset + i
		if abs_idx >= count:
			pnl.visible = false
			continue
		pnl.visible = true
		var inst: Dictionary = inv_items[abs_idx]
		var is_sel: bool = (abs_idx == _selected_inv_idx)
		var is_ident: bool = _identify_service.is_instance_identified(inst)
		var name_key: String = _identify_service.get_display_name_key(inst, db)
		var item_name: String = LocalizationManager.t(name_key)
		var unid_tag: String = (" " + LocalizationManager.t("UI_ITEM_UNIDENTIFIED_TAG")) if not is_ident else ""
		var qty: int = maxi(1, int(inst.get("quantity", 1)))
		var qty_str: String = (" x%d" % qty) if qty > 1 else ""
		var prefix: String = MenuStyleHelper.ARROW_PREFIX if is_sel else MenuStyleHelper.IDLE_PREFIX
		(row["name_lbl"] as Label).text = "%s%s%s%s" % [prefix, item_name, unid_tag, qty_str]

		var camp_usable: bool = _is_instance_camp_usable(inst, db)
		var meta_lbl: Label = row["meta_lbl"] as Label
		if camp_usable:
			meta_lbl.text = LocalizationManager.t("UI_CAMP_INV_USABLE_TAG")
			meta_lbl.add_theme_color_override("font_color", Color(0.56, 0.96, 0.68))
		else:
			var item_id: String = String(inst.get("item_id", ""))
			var cat: String = String(db.get_item(item_id).get("category", "")) if (db != null and db.is_loaded() and db.has_item(item_id)) else ""
			meta_lbl.text = LocalizationManager.t("UI_ITEM_CAT_%s" % cat.to_upper()) if not cat.is_empty() else ""
			meta_lbl.add_theme_color_override("font_color", Color(0.68, 0.74, 0.84))

		pnl.add_theme_stylebox_override(
			"panel",
			_make_style(
				BORDER_ACTIVE if is_sel else BORDER_NORMAL,
				ROW_BG_SELECTED if is_sel else ROW_BG_NORMAL,
				2 if is_sel else 1
			)
		)

	var sel_inst: Dictionary = inv_items[_selected_inv_idx]
	if not _identify_service.is_instance_identified(sel_inst):
		_inv_footer_label.text = LocalizationManager.t("UI_ITEM_UNIDENTIFIED_DESC")
	else:
		var sel_id: String = String(sel_inst.get("item_id", ""))
		if db != null and db.is_loaded() and db.has_item(sel_id):
			_inv_footer_label.text = LocalizationManager.t(String(db.get_item(sel_id).get("desc_key", "")))
		else:
			_inv_footer_label.text = ""


func _is_instance_camp_usable(inst: Dictionary, db: DataDB) -> bool:
	if inst.is_empty() or db == null or not db.is_loaded():
		return false
	var item_id: String = String(inst.get("item_id", ""))
	if not db.has_item(item_id):
		return false
	var item_def: Dictionary = db.get_item(item_id)
	var sp_id: String = String(item_def.get("use_spell_id", ""))
	var usable_raw: Variant = item_def.get("usable_in", [])
	return not sp_id.is_empty() and usable_raw is Array and (usable_raw as Array).has("camp")


func _is_selected_inv_camp_usable() -> bool:
	if party_manager == null or _selected_inv_idx < 0 or _selected_inv_idx >= party_manager.party_inventory.items.size():
		return false
	return _is_instance_camp_usable(party_manager.party_inventory.items[_selected_inv_idx], _get_data_db())


func _execute_camp_inventory_item() -> void:
	if party_manager == null or _selected_inv_idx < 0 or _selected_inv_idx >= party_manager.party_inventory.items.size():
		_set_screen_state(ScreenState.CAMP_INVENTORY)
		return
	var target_ch: CharacterData = _get_focused_party_member()
	if target_ch == null:
		_set_screen_state(ScreenState.CAMP_INVENTORY)
		return
	var db: DataDB = _get_data_db()
	var inst: Dictionary = party_manager.party_inventory.items[_selected_inv_idx]
	var item_name: String = LocalizationManager.t(_identify_service.get_display_name_key(inst, db))
	var res: Dictionary = _equipment_system.use_camp_item(target_ch, inst, party_manager.party_inventory, db)
	_last_camp_item_result = res.duplicate(true)

	var msg: String
	if bool(res.get("success", false)):
		var healed: int = int(res.get("heal", 0))
		if healed > 0:
			msg = LocalizationManager.t("UI_CAMP_ITEM_HEALED", {
				"item": item_name,
				"target": target_ch.display_name,
				"heal": healed,
			})
		else:
			msg = LocalizationManager.t("UI_CAMP_ITEM_USED", {
				"item": item_name,
				"target": target_ch.display_name,
			})
		party_manager.party_updated.emit()
	else:
		msg = LocalizationManager.t("UI_CAMP_ITEM_USE_FAIL", {"item": item_name})

	_set_screen_state(ScreenState.CAMP_INVENTORY)
	if message_log != null:
		message_log.add_message(msg, Color(0.65, 0.94, 0.72))
	if _modal_popup != null:
		_modal_popup.show_notice(msg)


## =========================================================
## 헬퍼
## =========================================================

func _is_modal_open() -> bool:
	return _modal_popup != null and _modal_popup.is_open()


func _ensure_valid_party_slot() -> void:
	if party_manager == null:
		return
	var occupied: Array[int] = party_manager.get_occupied_slot_indices()
	if occupied.is_empty():
		_selected_party_idx = 0
		return
	if not occupied.has(_selected_party_idx):
		_selected_party_idx = occupied[0]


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
	_refresh_party_bar()


func _get_focused_party_member() -> CharacterData:
	if party_manager == null:
		return null
	_ensure_valid_party_slot()
	return party_manager.get_member_at(_selected_party_idx)


func _get_data_db() -> DataDB:
	if game_state != null and game_state.data_db != null and game_state.data_db.is_loaded():
		return game_state.data_db
	return null


func _get_priority_mode_label(mode_str: String) -> String:
	match mode_str:
		"high_tier_first":
			return LocalizationManager.t("UI_CAMP_PRIORITY_HIGH_FIRST")
		"preferred_ids":
			return LocalizationManager.t("UI_CAMP_PRIORITY_PREFERRED")
		_:
			return LocalizationManager.t("UI_CAMP_PRIORITY_LOW_FIRST")


func _resolve_race_name(race_id: String, db: DataDB) -> String:
	if db != null and db.is_loaded():
		var d: Dictionary = db.get_race(race_id)
		var nk: String = String(d.get("name_key", ""))
		if not nk.is_empty():
			return LocalizationManager.t(nk)
	return race_id


func _resolve_class_name(class_id: String, db: DataDB) -> String:
	if db != null and db.is_loaded():
		var d: Dictionary = db.get_class_def(class_id)
		var nk: String = String(d.get("name_key", ""))
		if not nk.is_empty():
			return LocalizationManager.t(nk)
	return class_id


func _resolve_school_name(school_id: String, db: DataDB) -> String:
	if db != null and db.is_loaded():
		var d: Dictionary = db.get_spell_school(school_id)
		var nk: String = String(d.get("name_key", ""))
		if not nk.is_empty():
			return LocalizationManager.t(nk)
	return school_id.to_upper()


func _make_fixed_panel(
	panel_name: String,
	pos: Vector2,
	sz: Vector2,
	border_color: Color,
	bg_color: Color,
	border_w: int = 2
) -> Panel:
	var p: Panel = Panel.new()
	p.name = panel_name
	p.position = pos
	p.custom_minimum_size = sz
	p.size = sz
	p.clip_contents = true
	p.add_theme_stylebox_override("panel", _make_style(border_color, bg_color, border_w))
	return p


func _make_clipped_label(pos: Vector2, sz: Vector2, font_size: int, font_color: Color) -> Label:
	var lbl: Label = Label.new()
	lbl.position = pos
	lbl.custom_minimum_size = sz
	lbl.size = sz
	lbl.clip_text = true
	lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", font_color)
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
