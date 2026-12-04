class_name PartyBarUI
extends Panel

## 마을(TownUI)과 전투(CombatUI)가 공유하는 단일 하단 고정 6슬롯 파티 바 (SPEC-09.6.1).
## - 전체 크기: 1240 x 124 고정 / 6슬롯 각 196 x 112 고정 (자동 SIZE_EXPAND_FILL 금지)
## - 빈 슬롯(null)은 EMPTY 빈 프레임으로 유지해 카드 위치가 절대 흔들리지 않음
## - 카드 표기(전투 기준 통일): 캐릭터 이름 + 초상화 + 현재 HP 숫자 + HP 바 + 포커스 테두리 + DEAD 어둡게
## - Lv / MHP(/최대HP) / EXP / BP / 포커스 화살표(▼) 표기 배제

signal slot_clicked(slot_index: int)
signal slot_hovered(slot_index: int)

const BAR_SIZE: Vector2 = Vector2(1240.0, 124.0)
const SLOT_SIZE: Vector2 = Vector2(196.0, 112.0)
const SLOT_GAP: float = 10.0
const SLOT_MARGIN_X: float = 7.0
const SLOT_MARGIN_Y: float = 6.0

const BAR_BG: Color = Color(0.04, 0.05, 0.09, 0.90)
const SLOT_BG_OCCUPIED: Color = Color(0.07, 0.08, 0.12, 0.94)
const SLOT_BG_EMPTY: Color = Color(0.05, 0.06, 0.10, 0.84)
const SLOT_BG_EMPTY_FOCUS: Color = Color(0.08, 0.14, 0.12, 0.94)

const BORDER_NORMAL: Color = Color(0.46, 0.50, 0.60, 0.92)
const BORDER_ACTIVE: Color = Color(1.0, 0.85, 0.30, 1.0)
const BORDER_HEAL: Color = Color(0.34, 0.96, 0.58, 1.0)
const BORDER_EMPTY: Color = Color(0.26, 0.30, 0.38, 0.78)
const BORDER_DEAD: Color = Color(0.48, 0.22, 0.24, 0.90)

const HP_FILL_HIGH: Color = Color(0.28, 0.78, 0.42, 1.0)
const HP_FILL_MID: Color = Color(0.92, 0.76, 0.24, 1.0)
const HP_FILL_LOW: Color = Color(0.88, 0.28, 0.26, 1.0)
const HP_BG_COLOR: Color = Color(0.10, 0.11, 0.15, 0.95)
const DEAD_MODULATE: Color = Color(0.45, 0.45, 0.50, 0.90)

var asset_registry: AssetRegistry
var use_pixel_filter: bool = false

var _slots_cache: Array = [null, null, null, null, null, null]
var _focused_slot: int = -1
var _focus_border_color: Color = BORDER_ACTIVE
var _slot_cards: Array[Dictionary] = []


func _ready() -> void:
	custom_minimum_size = BAR_SIZE
	size = BAR_SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	add_theme_stylebox_override("panel", _make_style(BORDER_NORMAL, BAR_BG, 2))
	_build_slots()
	if LocalizationManager != null and not LocalizationManager.locale_changed.is_connected(_on_locale_changed):
		LocalizationManager.locale_changed.connect(_on_locale_changed)


func setup(asset_registry_ref: AssetRegistry = null) -> void:
	asset_registry = asset_registry_ref


func refresh_slots(
	slots: Array,
	focused_slot: int = -1,
	focus_border_color: Color = BORDER_ACTIVE
) -> void:
	_slots_cache = [null, null, null, null, null, null]
	for i: int in range(mini(slots.size(), PartyManager.MAX_PARTY_SIZE)):
		_slots_cache[i] = slots[i]
	_focused_slot = focused_slot
	_focus_border_color = focus_border_color
	_render_all_slots()


func set_focused_slot(slot_index: int, focus_border_color: Color = BORDER_ACTIVE) -> void:
	_focused_slot = slot_index
	_focus_border_color = focus_border_color
	_render_all_slots()


func play_slot_flash(
	slot_index: int,
	color: Color,
	end_modulate: Color = Color.WHITE,
	duration: float = 0.20
) -> void:
	if slot_index < 0 or slot_index >= _slot_cards.size():
		return
	var panel: Control = _slot_cards[slot_index]["panel"] as Control
	if panel == null or not panel.visible:
		return
	var flash_tween: Tween = create_tween()
	flash_tween.tween_property(panel, "modulate", color, 0.05)
	flash_tween.tween_property(panel, "modulate", end_modulate, maxf(0.05, duration))


func get_slot_cards() -> Array[Dictionary]:
	return _slot_cards


func get_slot_frame(slot_index: int) -> Panel:
	if slot_index < 0 or slot_index >= _slot_cards.size():
		return null
	return _slot_cards[slot_index]["slot_frame"] as Panel


func get_slot_control(slot_index: int) -> Control:
	if slot_index < 0 or slot_index >= _slot_cards.size():
		return null
	return _slot_cards[slot_index]["panel"] as Control


func get_slot_visible_text(slot_index: int) -> String:
	if slot_index < 0 or slot_index >= _slot_cards.size():
		return ""
	var card: Dictionary = _slot_cards[slot_index]
	var parts: PackedStringArray = PackedStringArray()
	var empty_lbl: Label = card["empty_label"] as Label
	if empty_lbl != null and empty_lbl.visible:
		parts.append(empty_lbl.text)
	var panel: Control = card["panel"] as Control
	if panel != null and panel.visible:
		var name_lbl: Label = card["name_label"] as Label
		var hp_lbl: Label = card["hp_value_label"] as Label
		if name_lbl != null and name_lbl.visible:
			parts.append(name_lbl.text)
		if hp_lbl != null and hp_lbl.visible:
			parts.append(hp_lbl.text)
	return " | ".join(parts)


func set_slot_cursor_shape(slot_index: int, cursor_shape: Control.CursorShape) -> void:
	if slot_index < 0 or slot_index >= _slot_cards.size():
		return
	var frame: Panel = _slot_cards[slot_index]["slot_frame"] as Panel
	if frame != null:
		frame.mouse_default_cursor_shape = cursor_shape


func _build_slots() -> void:
	_slot_cards.clear()
	for i: int in range(PartyManager.MAX_PARTY_SIZE):
		var slot_x: float = SLOT_MARGIN_X + float(i) * (SLOT_SIZE.x + SLOT_GAP)
		var card: Dictionary = _create_slot_card(i, Vector2(slot_x, SLOT_MARGIN_Y))
		_slot_cards.append(card)
		add_child(card["slot_frame"])


func _create_slot_card(slot_idx: int, slot_pos: Vector2) -> Dictionary:
	var slot_frame: Panel = Panel.new()
	slot_frame.name = "PartySlotFrame_%d" % slot_idx
	slot_frame.position = slot_pos
	slot_frame.custom_minimum_size = SLOT_SIZE
	slot_frame.size = SLOT_SIZE
	slot_frame.clip_contents = true
	slot_frame.mouse_filter = Control.MOUSE_FILTER_STOP
	slot_frame.add_theme_stylebox_override("panel", _make_style(BORDER_EMPTY, SLOT_BG_EMPTY, 1))
	slot_frame.gui_input.connect(_on_slot_gui_input.bind(slot_idx))
	slot_frame.mouse_entered.connect(_on_slot_mouse_entered.bind(slot_idx))

	var empty_label: Label = Label.new()
	empty_label.name = "EmptyLabel"
	empty_label.position = Vector2(8.0, 38.0)
	empty_label.custom_minimum_size = Vector2(180.0, 36.0)
	empty_label.size = Vector2(180.0, 36.0)
	empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty_label.clip_text = true
	empty_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	empty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty_label.add_theme_font_size_override("font_size", 14)
	empty_label.add_theme_color_override("font_color", Color(0.50, 0.56, 0.66, 0.85))
	slot_frame.add_child(empty_label)

	var panel: Control = Control.new()
	panel.name = "OccupiedCard_%d" % slot_idx
	panel.position = Vector2(2.0, 2.0)
	panel.custom_minimum_size = Vector2(SLOT_SIZE.x - 4.0, SLOT_SIZE.y - 4.0)
	panel.size = Vector2(SLOT_SIZE.x - 4.0, SLOT_SIZE.y - 4.0)
	panel.clip_contents = true
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_frame.add_child(panel)

	var inner_w: float = SLOT_SIZE.x - 4.0
	var inner_h: float = SLOT_SIZE.y - 4.0

	var face_fallback: ColorRect = ColorRect.new()
	face_fallback.position = Vector2.ZERO
	face_fallback.size = Vector2(inner_w, inner_h)
	face_fallback.color = Color(0.11, 0.13, 0.19, 0.94)
	face_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(face_fallback)

	var face_initial: Label = Label.new()
	face_initial.position = Vector2(0.0, 18.0)
	face_initial.size = Vector2(inner_w, 54.0)
	face_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	face_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	face_initial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_initial.add_theme_font_size_override("font_size", 32)
	face_initial.add_theme_color_override("font_color", Color(0.70, 0.76, 0.86, 0.55))
	face_fallback.add_child(face_initial)

	var face_tex: TextureRect = TextureRect.new()
	face_tex.position = Vector2.ZERO
	face_tex.size = Vector2(inner_w, inner_h)
	face_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face_tex.texture_filter = _get_2d_filter()
	face_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_tex.visible = false
	panel.add_child(face_tex)

	var top_strip: ColorRect = ColorRect.new()
	top_strip.position = Vector2.ZERO
	top_strip.size = Vector2(inner_w, 24.0)
	top_strip.color = Color(0.03, 0.04, 0.07, 0.80)
	top_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(top_strip)

	var name_label: Label = Label.new()
	name_label.name = "NameLabel"
	name_label.position = Vector2(8.0, 2.0)
	name_label.custom_minimum_size = Vector2(inner_w - 16.0, 20.0)
	name_label.size = Vector2(inner_w - 16.0, 20.0)
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_label.clip_text = true
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.add_theme_font_size_override("font_size", 14)
	name_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.98))
	name_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.88))
	name_label.add_theme_constant_override("shadow_offset_x", 1)
	name_label.add_theme_constant_override("shadow_offset_y", 1)
	panel.add_child(name_label)

	var bottom_scrim: ColorRect = ColorRect.new()
	bottom_scrim.position = Vector2(0.0, inner_h - 44.0)
	bottom_scrim.size = Vector2(inner_w, 44.0)
	bottom_scrim.color = Color(0.03, 0.04, 0.07, 0.74)
	bottom_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(bottom_scrim)

	var hp_value_label: Label = Label.new()
	hp_value_label.name = "HpValueLabel"
	hp_value_label.position = Vector2(8.0, inner_h - 44.0)
	hp_value_label.custom_minimum_size = Vector2(inner_w - 16.0, 30.0)
	hp_value_label.size = Vector2(inner_w - 16.0, 30.0)
	hp_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_value_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hp_value_label.clip_text = true
	hp_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_value_label.add_theme_font_size_override("font_size", 24)
	hp_value_label.add_theme_color_override("font_color", Color(0.95, 0.98, 0.95))
	hp_value_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.95))
	hp_value_label.add_theme_constant_override("shadow_offset_x", 2)
	hp_value_label.add_theme_constant_override("shadow_offset_y", 2)
	panel.add_child(hp_value_label)

	var hp_bar: ProgressBar = ProgressBar.new()
	hp_bar.name = "HpBar"
	hp_bar.position = Vector2(4.0, inner_h - 10.0)
	hp_bar.custom_minimum_size = Vector2(inner_w - 8.0, 7.0)
	hp_bar.size = Vector2(inner_w - 8.0, 7.0)
	hp_bar.show_percentage = false
	hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_sb: StyleBoxFlat = StyleBoxFlat.new()
	bg_sb.bg_color = HP_BG_COLOR
	bg_sb.corner_radius_top_left = 2
	bg_sb.corner_radius_top_right = 2
	bg_sb.corner_radius_bottom_left = 2
	bg_sb.corner_radius_bottom_right = 2
	var fill_sb: StyleBoxFlat = StyleBoxFlat.new()
	fill_sb.bg_color = HP_FILL_HIGH
	fill_sb.corner_radius_top_left = 2
	fill_sb.corner_radius_top_right = 2
	fill_sb.corner_radius_bottom_left = 2
	fill_sb.corner_radius_bottom_right = 2
	hp_bar.add_theme_stylebox_override("background", bg_sb)
	hp_bar.add_theme_stylebox_override("fill", fill_sb)
	panel.add_child(hp_bar)

	return {
		"slot_frame": slot_frame,
		"empty_label": empty_label,
		"panel": panel,
		"face_fallback": face_fallback,
		"face_initial": face_initial,
		"face_tex": face_tex,
		"name_label": name_label,
		"hp_value_label": hp_value_label,
		"hp_bar": hp_bar,
		"hp_fill_style": fill_sb,
	}


func _render_all_slots() -> void:
	if _slot_cards.is_empty():
		return

	var empty_text: String = LocalizationManager.t("UI_TAVERN_EMPTY_SLOT") if LocalizationManager != null else "EMPTY"
	for i: int in range(PartyManager.MAX_PARTY_SIZE):
		var card: Dictionary = _slot_cards[i]
		var slot_frame: Panel = card["slot_frame"] as Panel
		var empty_label: Label = card["empty_label"] as Label
		var panel: Control = card["panel"] as Control
		var is_focused: bool = (i == _focused_slot)

		slot_frame.visible = true
		slot_frame.custom_minimum_size = SLOT_SIZE
		slot_frame.size = SLOT_SIZE

		var entry: Variant = _slots_cache[i] if i < _slots_cache.size() else null
		if not (entry is CharacterData):
			panel.visible = false
			empty_label.visible = true
			empty_label.text = empty_text
			var empty_border: Color = _focus_border_color if is_focused else BORDER_EMPTY
			var empty_bg: Color = SLOT_BG_EMPTY_FOCUS if is_focused else SLOT_BG_EMPTY
			slot_frame.add_theme_stylebox_override("panel", _make_style(empty_border, empty_bg, 3 if is_focused else 1))
			continue

		var ch: CharacterData = entry as CharacterData
		panel.visible = true
		empty_label.visible = false

		var face_fallback: ColorRect = card["face_fallback"] as ColorRect
		var face_initial: Label = card["face_initial"] as Label
		var face_tex: TextureRect = card["face_tex"] as TextureRect
		var name_label: Label = card["name_label"] as Label
		var hp_value_label: Label = card["hp_value_label"] as Label
		var hp_bar: ProgressBar = card["hp_bar"] as ProgressBar
		var hp_fill_style: StyleBoxFlat = card["hp_fill_style"] as StyleBoxFlat

		var tex: Texture2D = _resolve_face_texture(ch)
		if tex != null:
			face_tex.texture = tex
			face_tex.texture_filter = _get_2d_filter()
			face_tex.visible = true
			face_fallback.visible = false
		else:
			face_tex.texture = null
			face_tex.visible = false
			face_fallback.visible = true
			face_initial.text = ch.display_name.left(1) if not ch.display_name.is_empty() else "?"

		# 전투 기준 통일 표기: 이름 + 현재 HP 숫자 + HP 바 (Lv/MHP/EXP/BP/▼ 제거)
		name_label.text = ch.display_name
		hp_value_label.text = str(ch.chp)
		hp_bar.max_value = float(maxi(1, ch.mhp))
		hp_bar.value = float(ch.chp)

		var alive: bool = ch.is_alive()
		var hp_ratio: float = clampf(float(ch.chp) / float(maxi(1, ch.mhp)), 0.0, 1.0)

		if not alive:
			hp_fill_style.bg_color = HP_FILL_LOW
			hp_value_label.add_theme_color_override("font_color", Color(1.0, 0.36, 0.36))
			name_label.add_theme_color_override("font_color", Color(0.85, 0.45, 0.45))
			panel.modulate = DEAD_MODULATE
			var dead_border: Color = _focus_border_color if is_focused else BORDER_DEAD
			slot_frame.add_theme_stylebox_override("panel", _make_style(dead_border, SLOT_BG_OCCUPIED, 3 if is_focused else 2))
		else:
			if hp_ratio > 0.5:
				hp_fill_style.bg_color = HP_FILL_HIGH
				hp_value_label.add_theme_color_override("font_color", Color(0.96, 0.98, 0.96))
			elif hp_ratio > 0.25:
				hp_fill_style.bg_color = HP_FILL_MID
				hp_value_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.40))
			else:
				hp_fill_style.bg_color = HP_FILL_LOW
				hp_value_label.add_theme_color_override("font_color", Color(1.0, 0.44, 0.38))

			name_label.add_theme_color_override("font_color", Color(0.96, 0.96, 0.98))
			panel.modulate = Color.WHITE
			var border_col: Color = _focus_border_color if is_focused else BORDER_NORMAL
			slot_frame.add_theme_stylebox_override("panel", _make_style(border_col, SLOT_BG_OCCUPIED, 3 if is_focused else 2))


func _resolve_face_texture(ch: CharacterData) -> Texture2D:
	if ch == null:
		return null
	if asset_registry != null and not ch.id.is_empty():
		var reg_tex: Texture2D = asset_registry.get_texture("characters", "%s_face" % ch.id, true)
		if reg_tex != null:
			return reg_tex
	return ch.resolve_face_texture()


func _get_2d_filter() -> CanvasItem.TextureFilter:
	return (
		CanvasItem.TEXTURE_FILTER_NEAREST if use_pixel_filter
		else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	)


func _on_slot_gui_input(event: InputEvent, slot_idx: int) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			slot_clicked.emit(slot_idx)


func _on_slot_mouse_entered(slot_idx: int) -> void:
	slot_hovered.emit(slot_idx)


func _on_locale_changed(_new_locale: String) -> void:
	_render_all_slots()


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
