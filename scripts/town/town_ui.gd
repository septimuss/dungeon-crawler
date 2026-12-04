class_name TownUI
extends Control

## 마을 허브 UI ("트레보르의 마을").
## GameState.Mode.TOWN일 때 전체 화면으로 표시되며,
## 배경 리소스(background_texture / res://assets/backgrounds/town_bg.png) 지원,
## 6인 파티 상태 조회, 던전 출발, 여관 숙박(회복·부활·고정 수치 레벨업),
## JSON 저장/불러오기, 새 게임(초기화) 및 통일된 키보드 조작(방향키/WASD + Enter 확인 + Space 취소)을 제공한다.

@export var game_state: GameState
@export var party_manager: PartyManager
@export var save_manager: SaveManager
@export var dungeon_builder: DungeonBuilder
@export var player_controller: PlayerController
@export var message_log: MessageLogUI
@export var screen_transition: ScreenTransitionManager
@export var current_town_name_key: String = "TOWN_TREBOR_NAME"
@export var inn_cost: int = 30
@export var background_texture: Texture2D

const DEFAULT_BG_PATHS: Array[String] = [
	"res://assets/backgrounds/town_bg.png",
	"res://assets/backgrounds/town_bg.jpg",
	"res://assets/backgrounds/town_bg.webp",
]

const FALLBACK_BG_COLOR: Color = Color(0.08, 0.09, 0.12, 1.0)
const DIM_OVERLAY_COLOR: Color = Color(0.04, 0.05, 0.08, 0.62)
const CARD_BG: Color = Color(0.08, 0.10, 0.15, 0.88)
const BORDER_NORMAL: Color = Color(0.38, 0.42, 0.52, 0.90)
const BORDER_LEVELUP: Color = Color(1.0, 0.84, 0.28, 1.0)
const BORDER_DEAD: Color = Color(0.86, 0.30, 0.30, 0.95)
const BTN_FOCUS_BORDER: Color = Color(1.0, 0.86, 0.32, 1.0)

var _fallback_bg: ColorRect
var _bg_texture_rect: TextureRect
var _dim_overlay: ColorRect

var _title_label: Label
var _gold_label: Label
var _save_status_label: Label
var _party_cards: Array[Dictionary] = []
var _feedback_label: RichTextLabel

var _depart_btn: Button
var _forest_depart_btn: Button
var _inn_btn: Button
var _save_btn: Button
var _load_btn: Button
var _reset_btn: Button
var _lang_btn: Button
var _action_buttons: Array[Button] = []
var _selected_button_index: int = 0

var _reset_dialog: ConfirmationDialog
var _reset_dialog_msg: Label
var _delete_save_checkbox: CheckBox


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_layout()
	_apply_background_texture()
	_connect_signals()

	var in_town: bool = game_state == null or game_state.is_in_town()
	visible = in_town
	_refresh_localized_texts()
	_refresh_all()
	_set_feedback(LocalizationManager.t("UI_TOWN_WELCOME", {"town": _get_current_town_name()}))
	if visible:
		call_deferred("_focus_first_enabled_button")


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

	if _reset_dialog != null and _reset_dialog.visible:
		_handle_reset_dialog_key(key_ev)
		return

	match key_ev.physical_keycode:
		KEY_LEFT, KEY_UP, KEY_A, KEY_W:
			_move_button_cursor(-1)
			get_viewport().set_input_as_handled()
		KEY_RIGHT, KEY_DOWN, KEY_D, KEY_S:
			_move_button_cursor(1)
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			_activate_selected_button()
			get_viewport().set_input_as_handled()
		KEY_SPACE, KEY_ESCAPE:
			# Space가 확인 버튼으로 오작동하지 않도록 소비 (최상위 마을 화면에서는 취소 대상 없음)
			get_viewport().set_input_as_handled()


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
	# 0. 배경 레이어 (단색 폴백 -> 배경 이미지 TextureRect -> 반투명 딤 레이어)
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

	var root_margin: MarginContainer = MarginContainer.new()
	root_margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_margin.add_theme_constant_override("margin_left", 36)
	root_margin.add_theme_constant_override("margin_right", 36)
	root_margin.add_theme_constant_override("margin_top", 24)
	root_margin.add_theme_constant_override("margin_bottom", 24)
	add_child(root_margin)

	var main_vbox: VBoxContainer = VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 16)
	root_margin.add_child(main_vbox)

	# 1. 상단 헤더 (마을 제목, 골드, 세이브 존재 여부)
	var header_panel: PanelContainer = PanelContainer.new()
	header_panel.add_theme_stylebox_override("panel", _make_style(BORDER_NORMAL))
	main_vbox.add_child(header_panel)

	var header_margin: MarginContainer = MarginContainer.new()
	header_margin.add_theme_constant_override("margin_left", 18)
	header_margin.add_theme_constant_override("margin_right", 18)
	header_margin.add_theme_constant_override("margin_top", 12)
	header_margin.add_theme_constant_override("margin_bottom", 12)
	header_panel.add_child(header_margin)

	var header_hbox: HBoxContainer = HBoxContainer.new()
	header_hbox.add_theme_constant_override("separation", 20)
	header_margin.add_child(header_hbox)

	_title_label = Label.new()
	_title_label.text = _get_current_town_name()
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 26)
	_title_label.add_theme_color_override("font_color", Color(0.98, 0.94, 0.80))
	header_hbox.add_child(_title_label)

	_gold_label = Label.new()
	_gold_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_gold_label.add_theme_font_size_override("font_size", 20)
	_gold_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.32))
	header_hbox.add_child(_gold_label)

	_save_status_label = Label.new()
	_save_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_save_status_label.add_theme_font_size_override("font_size", 14)
	_save_status_label.add_theme_color_override("font_color", Color(0.74, 0.80, 0.88))
	header_hbox.add_child(_save_status_label)

	# 2. 중앙 6인 파티 상태 카드 그리드 (3x2)
	var party_grid: GridContainer = GridContainer.new()
	party_grid.columns = 3
	party_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	party_grid.add_theme_constant_override("h_separation", 14)
	party_grid.add_theme_constant_override("v_separation", 14)
	main_vbox.add_child(party_grid)

	_party_cards.clear()
	for i: int in range(6):
		var card: Dictionary = _create_party_card()
		_party_cards.append(card)
		party_grid.add_child(card["panel"])

	# 3. 마을 안내 / 피드백 패널
	var feedback_panel: PanelContainer = PanelContainer.new()
	feedback_panel.custom_minimum_size = Vector2(0.0, 88.0)
	feedback_panel.add_theme_stylebox_override("panel", _make_style(BORDER_NORMAL))
	main_vbox.add_child(feedback_panel)

	var fb_margin: MarginContainer = MarginContainer.new()
	fb_margin.add_theme_constant_override("margin_left", 14)
	fb_margin.add_theme_constant_override("margin_right", 14)
	fb_margin.add_theme_constant_override("margin_top", 10)
	fb_margin.add_theme_constant_override("margin_bottom", 10)
	feedback_panel.add_child(fb_margin)

	_feedback_label = RichTextLabel.new()
	_feedback_label.bbcode_enabled = false
	_feedback_label.scroll_following = true
	_feedback_label.add_theme_font_size_override("normal_font_size", 15)
	_feedback_label.add_theme_color_override("default_color", Color(0.92, 0.94, 0.96))
	fb_margin.add_child(_feedback_label)

	# 4. 하단 액션 버튼 7종 (실내 던전 / 야외 숲 출발 / 여관 / 저장 / 불러오기 / 초기화 / 언어 전환)
	var btn_hbox: HBoxContainer = HBoxContainer.new()
	btn_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_hbox.add_theme_constant_override("separation", 8)
	main_vbox.add_child(btn_hbox)

	_depart_btn = _create_action_button(_format_depart_button_text("DUNGEON_CRYPT_NAME"), 0)
	_depart_btn.pressed.connect(on_depart_pressed)
	btn_hbox.add_child(_depart_btn)

	_forest_depart_btn = _create_action_button(_format_depart_button_text("DUNGEON_EMERALD_FOREST_NAME"), 1)
	_forest_depart_btn.pressed.connect(on_depart_forest_pressed)
	btn_hbox.add_child(_forest_depart_btn)

	_inn_btn = _create_action_button(LocalizationManager.t("UI_TOWN_INN", {"cost": inn_cost}), 2)
	_inn_btn.pressed.connect(on_inn_pressed)
	btn_hbox.add_child(_inn_btn)

	_save_btn = _create_action_button(LocalizationManager.t("UI_TOWN_SAVE"), 3)
	_save_btn.pressed.connect(on_save_pressed)
	btn_hbox.add_child(_save_btn)

	_load_btn = _create_action_button(LocalizationManager.t("UI_TOWN_LOAD"), 4)
	_load_btn.pressed.connect(on_load_pressed)
	btn_hbox.add_child(_load_btn)

	_reset_btn = _create_action_button(LocalizationManager.t("UI_TOWN_RESET"), 5)
	_reset_btn.pressed.connect(_on_reset_requested)
	btn_hbox.add_child(_reset_btn)

	_lang_btn = _create_action_button(_format_language_button_text(), 6)
	_lang_btn.pressed.connect(on_language_pressed)
	btn_hbox.add_child(_lang_btn)

	_action_buttons = [_depart_btn, _forest_depart_btn, _inn_btn, _save_btn, _load_btn, _reset_btn, _lang_btn]

	# 5. 새 게임 초기화 확인 대화상자
	_reset_dialog = ConfirmationDialog.new()
	_reset_dialog.title = LocalizationManager.t("UI_RESET_TITLE")
	_reset_dialog.ok_button_text = LocalizationManager.t("UI_RESET_OK")
	_reset_dialog.cancel_button_text = LocalizationManager.t("UI_RESET_CANCEL")
	_reset_dialog.confirmed.connect(_on_reset_confirmed)
	_reset_dialog.canceled.connect(_on_reset_canceled)
	_reset_dialog.window_input.connect(_on_reset_dialog_window_input)
	add_child(_reset_dialog)

	var dlg_vbox: VBoxContainer = VBoxContainer.new()
	dlg_vbox.add_theme_constant_override("separation", 8)
	_reset_dialog.add_child(dlg_vbox)

	_reset_dialog_msg = Label.new()
	_reset_dialog_msg.text = LocalizationManager.t("UI_RESET_PROMPT")
	dlg_vbox.add_child(_reset_dialog_msg)

	_delete_save_checkbox = CheckBox.new()
	_delete_save_checkbox.text = LocalizationManager.t("UI_RESET_DELETE_SAVE")
	_delete_save_checkbox.button_pressed = false
	dlg_vbox.add_child(_delete_save_checkbox)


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


func has_background_texture() -> bool:
	return _bg_texture_rect != null and _bg_texture_rect.texture != null and _bg_texture_rect.visible


func _create_party_card() -> Dictionary:
	var panel: PanelContainer = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var style: StyleBoxFlat = _make_style(BORDER_NORMAL)
	panel.add_theme_stylebox_override("panel", style)

	var margin: MarginContainer = MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 6)
	margin.add_child(vbox)

	var top_hbox: HBoxContainer = HBoxContainer.new()
	vbox.add_child(top_hbox)

	var name_lv_label: Label = Label.new()
	name_lv_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lv_label.add_theme_font_size_override("font_size", 17)
	top_hbox.add_child(name_lv_label)

	var status_label: Label = Label.new()
	status_label.add_theme_font_size_override("font_size", 13)
	top_hbox.add_child(status_label)

	var hp_bar: ProgressBar = ProgressBar.new()
	hp_bar.custom_minimum_size = Vector2(0.0, 14.0)
	hp_bar.show_percentage = false
	vbox.add_child(hp_bar)

	var hp_label: Label = Label.new()
	hp_label.add_theme_font_size_override("font_size", 14)
	hp_label.add_theme_color_override("font_color", Color(0.84, 0.94, 0.84))
	vbox.add_child(hp_label)

	var mp_label: Label = Label.new()
	mp_label.add_theme_font_size_override("font_size", 14)
	mp_label.add_theme_color_override("font_color", Color(0.56, 0.84, 1.0))
	vbox.add_child(mp_label)

	var stat_label: Label = Label.new()
	stat_label.add_theme_font_size_override("font_size", 13)
	stat_label.add_theme_color_override("font_color", Color(0.84, 0.86, 0.92))
	vbox.add_child(stat_label)

	var exp_label: Label = Label.new()
	exp_label.add_theme_font_size_override("font_size", 13)
	exp_label.add_theme_color_override("font_color", Color(0.74, 0.86, 1.0))
	vbox.add_child(exp_label)

	return {
		"panel": panel,
		"style": style,
		"name_lv_label": name_lv_label,
		"status_label": status_label,
		"hp_bar": hp_bar,
		"hp_label": hp_label,
		"mp_label": mp_label,
		"stat_label": stat_label,
		"exp_label": exp_label,
	}


func _create_action_button(label_text: String, btn_index: int) -> Button:
	var btn: Button = Button.new()
	btn.text = label_text
	btn.custom_minimum_size = Vector2(120.0, 44.0)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_font_size_override("font_size", 14)
	btn.add_theme_stylebox_override("focus", _make_focus_style())
	btn.focus_entered.connect(func() -> void: _selected_button_index = btn_index)
	btn.mouse_entered.connect(func() -> void:
		if not btn.disabled:
			_selected_button_index = btn_index
			btn.grab_focus()
	)
	return btn


func _make_style(border_color: Color) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = CARD_BG
	style.border_color = border_color
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 5
	style.corner_radius_top_right = 5
	style.corner_radius_bottom_left = 5
	style.corner_radius_bottom_right = 5
	return style


func _make_focus_style() -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.22, 0.25, 0.34, 0.92)
	style.border_color = BTN_FOCUS_BORDER
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	return style


func _focus_first_enabled_button() -> void:
	for i: int in range(_action_buttons.size()):
		if not _action_buttons[i].disabled:
			_selected_button_index = i
			_action_buttons[i].grab_focus()
			return


func _ensure_valid_button_focus() -> void:
	if not visible or _action_buttons.is_empty():
		return
	if _selected_button_index < 0 or _selected_button_index >= _action_buttons.size() or _action_buttons[_selected_button_index].disabled:
		_focus_first_enabled_button()


func _move_button_cursor(step: int) -> void:
	var count: int = _action_buttons.size()
	if count == 0:
		return

	for offset: int in range(1, count + 1):
		var candidate: int = posmod(_selected_button_index + step * offset, count)
		if not _action_buttons[candidate].disabled:
			_selected_button_index = candidate
			_action_buttons[candidate].grab_focus()
			return


func _activate_selected_button() -> void:
	if _selected_button_index < 0 or _selected_button_index >= _action_buttons.size():
		return
	var btn: Button = _action_buttons[_selected_button_index]
	if not btn.disabled:
		btn.pressed.emit()


func _on_reset_dialog_window_input(event: InputEvent) -> void:
	if game_state != null and game_state.is_transitioning:
		return
	if not (event is InputEventKey):
		return
	var key_ev: InputEventKey = event as InputEventKey
	if not key_ev.pressed or key_ev.echo:
		return
	_handle_reset_dialog_key(key_ev)


func _handle_reset_dialog_key(key_ev: InputEventKey) -> void:
	match key_ev.physical_keycode:
		KEY_SPACE, KEY_ESCAPE:
			_reset_dialog.hide()
			_on_reset_canceled()
			_reset_dialog.set_input_as_handled()
			get_viewport().set_input_as_handled()
		KEY_ENTER, KEY_KP_ENTER:
			_reset_dialog.hide()
			_on_reset_confirmed()
			_reset_dialog.set_input_as_handled()
			get_viewport().set_input_as_handled()


func _on_mode_changed(new_mode: GameState.Mode) -> void:
	visible = (new_mode == GameState.Mode.TOWN)
	if visible:
		_refresh_localized_texts()
		_refresh_all()
		if party_manager != null and party_manager.is_wiped_out():
			_set_feedback(LocalizationManager.t("UI_TOWN_WIPED_RETURN"))
		else:
			_set_feedback(LocalizationManager.t("UI_TOWN_RETURNED", {"town": _get_current_town_name()}))
		call_deferred("_focus_first_enabled_button")


func _get_current_town_name() -> String:
	return LocalizationManager.t(current_town_name_key)


func _format_depart_button_text(dungeon_name_key: String) -> String:
	return LocalizationManager.t("UI_TOWN_DEPART_TO", {
		"dungeon": LocalizationManager.t(dungeon_name_key),
	})


func _on_locale_changed(_new_locale: String) -> void:
	_refresh_localized_texts()
	_refresh_all()
	_set_feedback(
		LocalizationManager.t("UI_LANG_CHANGED", {"lang": LocalizationManager.get_locale_display_name()})
	)


func _format_language_button_text() -> String:
	return "[%s]" % LocalizationManager.t("UI_LANG_LABEL", {"lang": LocalizationManager.get_locale_display_name()})


func _refresh_localized_texts() -> void:
	if _title_label != null:
		_title_label.text = _get_current_town_name()
	if _depart_btn != null:
		_depart_btn.text = _format_depart_button_text("DUNGEON_CRYPT_NAME")
	if _forest_depart_btn != null:
		_forest_depart_btn.text = _format_depart_button_text("DUNGEON_EMERALD_FOREST_NAME")
	if _save_btn != null:
		_save_btn.text = LocalizationManager.t("UI_TOWN_SAVE")
	if _load_btn != null:
		_load_btn.text = LocalizationManager.t("UI_TOWN_LOAD")
	if _reset_btn != null:
		_reset_btn.text = LocalizationManager.t("UI_TOWN_RESET")
	if _lang_btn != null:
		_lang_btn.text = _format_language_button_text()
	if _reset_dialog != null:
		_reset_dialog.title = LocalizationManager.t("UI_RESET_TITLE")
		_reset_dialog.ok_button_text = LocalizationManager.t("UI_RESET_OK")
		_reset_dialog.cancel_button_text = LocalizationManager.t("UI_RESET_CANCEL")
	if _reset_dialog_msg != null:
		_reset_dialog_msg.text = LocalizationManager.t("UI_RESET_PROMPT")
	if _delete_save_checkbox != null:
		_delete_save_checkbox.text = LocalizationManager.t("UI_RESET_DELETE_SAVE")


func _on_transition_state_changed(active: bool) -> void:
	if not active and visible and (game_state == null or game_state.is_in_town()):
		call_deferred("_ensure_valid_button_focus")


func _on_gold_changed(_new_gold: int) -> void:
	_refresh_all()


func _refresh_all() -> void:
	if _gold_label == null:
		return

	var current_gold: int = party_manager.gold if party_manager != null else 0
	_gold_label.text = LocalizationManager.t("UI_TOWN_GOLD", {"gold": current_gold})

	var has_save: bool = save_manager != null and save_manager.has_save_file()
	_save_status_label.text = LocalizationManager.t("UI_TOWN_SAVE_EXISTS" if has_save else "UI_TOWN_SAVE_NONE")
	_load_btn.disabled = not has_save

	var wiped: bool = party_manager != null and party_manager.is_wiped_out()
	var is_emergency_free: bool = wiped and current_gold < inn_cost
	if is_emergency_free:
		_inn_btn.text = LocalizationManager.t("UI_TOWN_INN_FREE")
	else:
		_inn_btn.text = LocalizationManager.t("UI_TOWN_INN", {"cost": inn_cost})
	if _lang_btn != null:
		_lang_btn.text = _format_language_button_text()

	_refresh_party_cards()
	_ensure_valid_button_focus()


func _refresh_party_cards() -> void:
	if party_manager == null:
		return

	var members: Array[CharacterData] = party_manager.get_members()
	for i: int in range(mini(_party_cards.size(), members.size())):
		var card: Dictionary = _party_cards[i]
		var ch: CharacterData = members[i]
		var style: StyleBoxFlat = card["style"]
		var name_lv_label: Label = card["name_lv_label"]
		var status_label: Label = card["status_label"]
		var hp_bar: ProgressBar = card["hp_bar"]
		var hp_label: Label = card["hp_label"]
		var mp_label: Label = card["mp_label"]
		var stat_label: Label = card["stat_label"]
		var exp_label: Label = card["exp_label"]

		name_lv_label.text = "%s  Lv.%d" % [ch.display_name, ch.level]
		hp_bar.max_value = float(ch.mhp)
		hp_bar.value = float(ch.chp)
		hp_label.text = "HP: %d / %d" % [ch.chp, ch.mhp]
		mp_label.text = "MP: %d / %d" % [ch.cmp, ch.mmp]
		stat_label.text = "ATK: %d   |   DEX: %d" % [ch.atk, ch.dex]
		exp_label.text = "EXP: %d / %d" % [ch.exp, ch.get_required_exp_for_next_level()]

		if not ch.is_alive():
			status_label.text = LocalizationManager.t("UI_STATUS_DEAD")
			status_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.38))
			style.border_color = BORDER_DEAD
		elif ch.can_level_up():
			status_label.text = LocalizationManager.t("UI_STATUS_LEVELUP")
			status_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.30))
			style.border_color = BORDER_LEVELUP
		else:
			status_label.text = LocalizationManager.t("UI_STATUS_ALIVE")
			status_label.add_theme_color_override("font_color", Color(0.55, 0.94, 0.62))
			style.border_color = BORDER_NORMAL


func on_depart_pressed() -> void:
	_depart_to_floor(MapData.START_FLOOR)


func on_depart_forest_pressed() -> void:
	_depart_to_floor(MapData.FOREST_FLOOR)


func on_language_pressed() -> void:
	if game_state != null and game_state.is_transitioning:
		return
	LocalizationManager.cycle_locale()


func _depart_to_floor(floor_id: int) -> void:
	if game_state != null and game_state.is_transitioning:
		return
	if party_manager != null and party_manager.is_wiped_out():
		_set_feedback(LocalizationManager.t("UI_TOWN_NO_ALIVE"))
		return

	var do_depart: Callable = func() -> void:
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
			_set_feedback(LocalizationManager.t("UI_TOWN_NOT_ENOUGH_GOLD", {"cost": inn_cost}))
			return

	var healed_count: int = party_manager.heal_alive_members()
	var revived_count: int = party_manager.revive_dead_members()
	var level_ups: Array[Dictionary] = party_manager.try_level_up_all()

	var lines: PackedStringArray = PackedStringArray()
	if is_emergency_free:
		lines.append(LocalizationManager.t("UI_TOWN_INN_FREE_DONE"))
	else:
		lines.append(
			LocalizationManager.t("UI_TOWN_INN_DONE", {
				"cost": inn_cost,
				"healed": healed_count,
				"revived": revived_count,
			})
		)

	if not level_ups.is_empty():
		var lu_parts: PackedStringArray = PackedStringArray()
		for info: Dictionary in level_ups:
			var mmp_gain: int = int(info.get("mmp_gain", 0))
			var mmp_part: String = ", MMP +%d" % mmp_gain if mmp_gain > 0 else ""
			lu_parts.append("%s Lv.%d (MHP +%d%s, ATK +%d, DEX +%d)" % [
				String(info["display_name"]),
				int(info["new_level"]),
				int(info["mhp_gain"]),
				mmp_part,
				int(info["atk_gain"]),
				int(info["dex_gain"]),
			])
		lines.append(LocalizationManager.t("UI_TOWN_LEVELUP_PREFIX", {"details": " / ".join(lu_parts)}))

	var summary: String = "\n".join(lines)
	_set_feedback(summary)
	if message_log != null:
		message_log.add_message(summary, Color(0.65, 0.94, 0.72))

	_refresh_all()


func on_save_pressed() -> void:
	if game_state != null and game_state.is_transitioning:
		return
	if save_manager == null:
		return
	if save_manager.save_game():
		_set_feedback(LocalizationManager.t("UI_TOWN_SAVE_OK", {"path": save_manager.save_path}))
	else:
		_set_feedback(LocalizationManager.t("UI_TOWN_SAVE_FAIL"))
	_refresh_all()


func on_load_pressed() -> void:
	if game_state != null and game_state.is_transitioning:
		return
	if save_manager == null:
		return
	if save_manager.load_game():
		_set_feedback(LocalizationManager.t("UI_TOWN_LOAD_OK"))
	else:
		_set_feedback(LocalizationManager.t("UI_TOWN_LOAD_FAIL"))
	_refresh_all()


func _on_reset_requested() -> void:
	if game_state != null and game_state.is_transitioning:
		return
	if _delete_save_checkbox != null:
		_delete_save_checkbox.button_pressed = false
	if _reset_dialog != null:
		_reset_dialog.popup_centered()


func _on_reset_confirmed() -> void:
	var also_delete: bool = _delete_save_checkbox != null and _delete_save_checkbox.button_pressed
	reset_new_game(also_delete)
	call_deferred("_focus_first_enabled_button")


func _on_reset_canceled() -> void:
	_set_feedback(LocalizationManager.t("UI_RESET_CANCELED"))
	call_deferred("_ensure_valid_button_focus")


func reset_new_game(delete_save_file: bool = false) -> void:
	if party_manager != null:
		party_manager.init_default_party()
	if game_state != null:
		game_state.reset_progress()
	if delete_save_file and save_manager != null:
		save_manager.delete_save()

	_set_feedback(
		LocalizationManager.t("UI_RESET_DONE_DELETED" if delete_save_file else "UI_RESET_DONE")
	)
	_refresh_all()


func _set_feedback(text: String) -> void:
	if _feedback_label != null:
		_feedback_label.text = text


func get_feedback_text() -> String:
	return _feedback_label.text if _feedback_label != null else ""
