class_name ModalPopup
extends Control

## 공용 고정 사이즈 모달 팝업 (SPEC-09.6.1 중앙 정렬 + SPEC-16 UIStyleKit 9-slice 바인딩).
## - 루트 PRESET_FULL_RECT + Dim ColorRect(#100F0F @ 0.65) + CenterContainer(PRESET_FULL_RECT)
## - 어떤 해상도/창 크기에서도 정확히 화면 정중앙에 고정 크기 모달 박스 배치
## - 알림형(Notice, 480x200): 고정 3줄 메시지 + [확인] 버튼 1개 (Enter/Space 닫기)
## - 확인형(Confirm, 480x220): 고정 4줄 메시지 + [예]/[아니오] 버튼 2개 (A/D 이동, Enter 확정, Space 아니오)

signal closed(confirmed: bool)

enum Mode {
	NONE,
	NOTICE,
	CONFIRM,
}

const DIM_COLOR: Color = Color(UIPalette.BG_DIM.r, UIPalette.BG_DIM.g, UIPalette.BG_DIM.b, UIPalette.MODAL_DIM_ALPHA)
const NOTICE_SIZE: Vector2 = Vector2(480.0, 200.0)
const CONFIRM_SIZE: Vector2 = Vector2(480.0, 220.0)
const BTN_SIZE: Vector2 = Vector2(148.0, 40.0)

var asset_registry: AssetRegistry = null
var style_kit: UIStyleKit = null

var _mode: Mode = Mode.NONE
var _selected_choice: int = 0 # 0: OK/YES, 1: NO
var _on_yes_cb: Callable = Callable()
var _on_no_cb: Callable = Callable()

var _dim_rect: ColorRect
var _center_container: CenterContainer
var _box: Panel
var _message_label: Label
var _ok_btn: Button
var _yes_btn: Button
var _no_btn: Button


func _ready() -> void:
	visible = false
	z_index = 100
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_layout()
	if LocalizationManager != null and not LocalizationManager.locale_changed.is_connected(_on_locale_changed):
		LocalizationManager.locale_changed.connect(_on_locale_changed)


func setup(asset_registry_ref: AssetRegistry = null, style_kit_ref: UIStyleKit = null) -> void:
	asset_registry = asset_registry_ref
	if style_kit_ref != null:
		style_kit = style_kit_ref
	_apply_box_style()
	_refresh_button_texts_and_styles()


func show_notice(message: String, on_close: Callable = Callable()) -> void:
	_mode = Mode.NOTICE
	_selected_choice = 0
	_on_yes_cb = on_close
	_on_no_cb = Callable()
	_apply_box_style()
	_apply_box_geometry(NOTICE_SIZE, 3)
	_message_label.text = message
	_ok_btn.visible = true
	_yes_btn.visible = false
	_no_btn.visible = false
	_refresh_button_texts_and_styles()
	visible = true


func show_confirm(
	message: String,
	on_yes: Callable = Callable(),
	on_no: Callable = Callable(),
	default_yes: bool = true
) -> void:
	_mode = Mode.CONFIRM
	_selected_choice = 0 if default_yes else 1
	_on_yes_cb = on_yes
	_on_no_cb = on_no
	_apply_box_style()
	_apply_box_geometry(CONFIRM_SIZE, 4)
	_message_label.text = message
	_ok_btn.visible = false
	_yes_btn.visible = true
	_no_btn.visible = true
	_refresh_button_texts_and_styles()
	visible = true


func close_popup() -> void:
	visible = false
	_mode = Mode.NONE
	_on_yes_cb = Callable()
	_on_no_cb = Callable()


func is_open() -> bool:
	return visible and _mode != Mode.NONE


func get_mode() -> Mode:
	return _mode


func get_selected_choice() -> int:
	return _selected_choice


func get_message_text() -> String:
	return _message_label.text if _message_label != null else ""


func get_box_size() -> Vector2:
	return _box.size if _box != null else Vector2.ZERO


func get_center_container() -> CenterContainer:
	return _center_container


func get_modal_box() -> Panel:
	return _box


func handle_key_event(key_ev: InputEventKey) -> bool:
	if not is_open() or key_ev == null or not key_ev.pressed or key_ev.echo:
		return false

	var code: int = key_ev.physical_keycode
	if _mode == Mode.NOTICE:
		if code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_ESCAPE]:
			_finish(true)
		return true

	if _mode == Mode.CONFIRM:
		match code:
			KEY_LEFT, KEY_A, KEY_UP, KEY_W:
				_selected_choice = posmod(_selected_choice - 1, 2)
				_refresh_button_texts_and_styles()
			KEY_RIGHT, KEY_D, KEY_DOWN, KEY_S:
				_selected_choice = posmod(_selected_choice + 1, 2)
				_refresh_button_texts_and_styles()
			KEY_ENTER, KEY_KP_ENTER:
				_finish(_selected_choice == 0)
			KEY_SPACE, KEY_ESCAPE:
				_finish(false)
		return true

	return false


func _finish(confirmed: bool) -> void:
	var cb: Callable = _on_yes_cb if confirmed else _on_no_cb
	close_popup()
	closed.emit(confirmed)
	if cb.is_valid():
		cb.call()


func _apply_box_style() -> void:
	if _box != null:
		_box.add_theme_stylebox_override(
			"panel",
			UIStyleKit.get_panel_style("panel_box", "", asset_registry, style_kit)
		)


func _build_layout() -> void:
	_dim_rect = ColorRect.new()
	_dim_rect.name = "DimBackdrop"
	_dim_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim_rect.color = DIM_COLOR
	_dim_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_dim_rect)

	_center_container = CenterContainer.new()
	_center_container.name = "ModalCenterContainer"
	_center_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_center_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_center_container)

	_box = Panel.new()
	_box.name = "ModalBox"
	_box.clip_contents = true
	_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_apply_box_style()
	_center_container.add_child(_box)

	_message_label = Label.new()
	_message_label.name = "MessageLabel"
	_message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message_label.clip_text = true
	_message_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_message_label.add_theme_font_size_override("font_size", 16)
	_message_label.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	_box.add_child(_message_label)

	_ok_btn = _create_fixed_button()
	_ok_btn.name = "OkButton"
	_ok_btn.pressed.connect(func() -> void: _finish(true))
	_box.add_child(_ok_btn)

	_yes_btn = _create_fixed_button()
	_yes_btn.name = "YesButton"
	_yes_btn.mouse_entered.connect(func() -> void:
		_selected_choice = 0
		_refresh_button_texts_and_styles()
	)
	_yes_btn.pressed.connect(func() -> void: _finish(true))
	_box.add_child(_yes_btn)

	_no_btn = _create_fixed_button()
	_no_btn.name = "NoButton"
	_no_btn.mouse_entered.connect(func() -> void:
		_selected_choice = 1
		_refresh_button_texts_and_styles()
	)
	_no_btn.pressed.connect(func() -> void: _finish(false))
	_box.add_child(_no_btn)

	_apply_box_geometry(NOTICE_SIZE, 3)
	_refresh_button_texts_and_styles()


func _apply_box_geometry(box_size: Vector2, max_lines: int) -> void:
	_box.custom_minimum_size = box_size
	_box.size = box_size

	var msg_h: float = box_size.y - 84.0
	_message_label.position = Vector2(24.0, 20.0)
	_message_label.custom_minimum_size = Vector2(box_size.x - 48.0, msg_h)
	_message_label.size = Vector2(box_size.x - 48.0, msg_h)
	_message_label.max_lines_visible = max_lines

	var btn_y: float = box_size.y - BTN_SIZE.y - 20.0
	_ok_btn.position = Vector2((box_size.x - BTN_SIZE.x) * 0.5, btn_y)
	_ok_btn.custom_minimum_size = BTN_SIZE
	_ok_btn.size = BTN_SIZE

	var gap: float = 24.0
	var pair_x: float = (box_size.x - (BTN_SIZE.x * 2.0 + gap)) * 0.5
	_yes_btn.position = Vector2(pair_x, btn_y)
	_yes_btn.custom_minimum_size = BTN_SIZE
	_yes_btn.size = BTN_SIZE

	_no_btn.position = Vector2(pair_x + BTN_SIZE.x + gap, btn_y)
	_no_btn.custom_minimum_size = BTN_SIZE
	_no_btn.size = BTN_SIZE

	if _center_container != null:
		_center_container.queue_sort()


func _create_fixed_button() -> Button:
	var btn: Button = Button.new()
	btn.custom_minimum_size = BTN_SIZE
	btn.size = BTN_SIZE
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 15)
	return btn


func _refresh_button_texts_and_styles() -> void:
	if _ok_btn == null:
		return
	var ok_txt: String = LocalizationManager.t("UI_POPUP_OK")
	var yes_txt: String = LocalizationManager.t("UI_POPUP_YES")
	var no_txt: String = LocalizationManager.t("UI_POPUP_NO")

	MenuStyleHelper.apply_menu_button_style(_ok_btn, ok_txt, true, false, style_kit, asset_registry)

	var yes_sel: bool = (_selected_choice == 0)
	MenuStyleHelper.apply_menu_button_style(_yes_btn, yes_txt, yes_sel, false, style_kit, asset_registry)

	var no_sel: bool = (_selected_choice == 1)
	MenuStyleHelper.apply_menu_button_style(_no_btn, no_txt, no_sel, false, style_kit, asset_registry)


func _on_locale_changed(_new_locale: String) -> void:
	_refresh_button_texts_and_styles()
