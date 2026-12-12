class_name PartyBarUI
extends Panel

## 마을(TownUI), 캠프(CampUI), 전투(CombatUI)가 공유하는 단일 하단 고정 6슬롯 파티 바 (SPEC-09.6.1 / SPEC-16.1).
## - Labyrinth of Galleria 스타일 초상화 우선 풀블리드 카드: 전체 1240 x 124 / 6슬롯 각 188 x 124 고정 (12px 간격, 좌우 26px 중앙 정렬)
## - 빈 슬롯(null)은 EMPTY 빈 프레임으로 유지해 카드 위치가 절대 흔들리지 않음
## - 에셋 주도 바인딩: party_portrait_mask.png(188x124 CLIP_CHILDREN_ONLY) 위 오버레이 프레임(party_card_frame.png / party_card_frame_focus.png),
##   party_card_empty.png(188x124), TextureProgressBar(hp_bar_track/fill_ok/fill_low.png 172x8) + Flexoki Dark 안전 폴백
## - 카드 위 캐릭터 이름 완전 제거: 우측 정렬 현재 HP 숫자 + 하단 텍스트 없는 172x8 HP 바만 표시
## - Lv / MHP(/최대HP) / EXP / BP / AC / 포커스 화살표(▼) 표기 배제, SPEC-15 get_slot_control()/get_slot_frame() 좌표 조회 보존

signal slot_clicked(slot_index: int)
signal slot_hovered(slot_index: int)

const BAR_SIZE: Vector2 = Vector2(1240.0, 124.0)
const SLOT_SIZE: Vector2 = Vector2(188.0, 124.0)
const SLOT_GAP: float = 12.0
const SLOT_MARGIN_X: float = 26.0 # (1240 - (6*188 + 5*12)) / 2 = 26.0
const SLOT_MARGIN_Y: float = 0.0

const DEFAULT_PORTRAIT_RECT: Rect2 = Rect2(0.0, 0.0, 188.0, 124.0)
const DEFAULT_HP_VALUE_RECT: Rect2 = Rect2(10.0, 82.0, 168.0, 22.0)
const DEFAULT_HP_BAR_RECT: Rect2 = Rect2(8.0, 108.0, 172.0, 8.0)
const HP_LOW_RATIO_THRESHOLD: float = 0.30

const BORDER_NORMAL: Color = UIPalette.BORDER_STRONG
const BORDER_ACTIVE: Color = UIPalette.ACCENT_GOLD
const BORDER_HEAL: Color = UIPalette.STATUS_SUCCESS
const BORDER_EMPTY: Color = UIPalette.BORDER_DEFAULT
const BORDER_DEAD: Color = UIPalette.STATUS_DANGER
const DEAD_PORTRAIT_MODULATE: Color = Color(0.34, 0.34, 0.33, 1.0)
const DEAD_MODULATE: Color = DEAD_PORTRAIT_MODULATE

## Art-swap tuning rectangles (adjust alignment in Inspector without editing layout code)
@export var portrait_rect: Rect2 = DEFAULT_PORTRAIT_RECT:
	set(value):
		portrait_rect = value
		_apply_layout_rects()
@export var hp_value_rect: Rect2 = DEFAULT_HP_VALUE_RECT:
	set(value):
		hp_value_rect = value
		_apply_layout_rects()
@export var hp_bar_rect: Rect2 = DEFAULT_HP_BAR_RECT:
	set(value):
		hp_bar_rect = value
		_apply_layout_rects()

var asset_registry: AssetRegistry
var style_kit: UIStyleKit = null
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
	_apply_outer_bar_style()
	_build_slots()
	if LocalizationManager != null and not LocalizationManager.locale_changed.is_connected(_on_locale_changed):
		LocalizationManager.locale_changed.connect(_on_locale_changed)


func setup(asset_registry_ref: AssetRegistry = null, style_kit_ref: UIStyleKit = null) -> void:
	asset_registry = asset_registry_ref
	if style_kit_ref != null:
		style_kit = style_kit_ref
	_apply_outer_bar_style()
	if not _slot_cards.is_empty():
		_render_all_slots()


func set_style_kit(style_kit_ref: UIStyleKit) -> void:
	style_kit = style_kit_ref
	_apply_outer_bar_style()
	if not _slot_cards.is_empty():
		_render_all_slots()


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


## Returns visible text on a slot card: EMPTY on null slots, ONLY current HP value on occupied slots (zero character name).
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
		var hp_lbl: Label = card["hp_value_label"] as Label
		if hp_lbl != null and hp_lbl.visible:
			parts.append(hp_lbl.text)
	return " | ".join(parts)


func set_slot_cursor_shape(slot_index: int, cursor_shape: Control.CursorShape) -> void:
	if slot_index < 0 or slot_index >= _slot_cards.size():
		return
	var frame: Panel = _slot_cards[slot_index]["slot_frame"] as Panel
	if frame != null:
		frame.mouse_default_cursor_shape = cursor_shape


func _apply_outer_bar_style() -> void:
	var bar_sb: StyleBoxFlat = UIStyleKit.make_flat_accent_style(
		UIPalette.with_alpha(UIPalette.BG_DIM, 0.65),
		UIPalette.BORDER_DEFAULT,
		1
	)
	add_theme_stylebox_override("panel", bar_sb)


func _apply_layout_rects() -> void:
	if _slot_cards.is_empty():
		return
	for card: Dictionary in _slot_cards:
		var portrait_mask: TextureRect = card.get("portrait_mask", null) as TextureRect
		if portrait_mask != null:
			portrait_mask.position = portrait_rect.position
			portrait_mask.custom_minimum_size = portrait_rect.size
			portrait_mask.size = portrait_rect.size
		var face_fallback: ColorRect = card.get("face_fallback", null) as ColorRect
		if face_fallback != null:
			face_fallback.size = portrait_rect.size
		var face_initial: Label = card.get("face_initial", null) as Label
		if face_initial != null:
			face_initial.size = portrait_rect.size
		var face_tex: TextureRect = card.get("face_tex", null) as TextureRect
		if face_tex != null:
			face_tex.size = portrait_rect.size
		var hp_val: Label = card.get("hp_value_label", null) as Label
		if hp_val != null:
			hp_val.position = hp_value_rect.position
			hp_val.custom_minimum_size = hp_value_rect.size
			hp_val.size = hp_value_rect.size
		var hp_tex_bar: TextureProgressBar = card.get("hp_tex_bar", null) as TextureProgressBar
		if hp_tex_bar != null:
			hp_tex_bar.position = hp_bar_rect.position
			hp_tex_bar.custom_minimum_size = hp_bar_rect.size
			hp_tex_bar.size = hp_bar_rect.size
		var hp_fb_bar: ProgressBar = card.get("hp_fallback_bar", null) as ProgressBar
		if hp_fb_bar != null:
			hp_fb_bar.position = hp_bar_rect.position
			hp_fb_bar.custom_minimum_size = hp_bar_rect.size
			hp_fb_bar.size = hp_bar_rect.size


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
	slot_frame.gui_input.connect(_on_slot_gui_input.bind(slot_idx))
	slot_frame.mouse_entered.connect(_on_slot_mouse_entered.bind(slot_idx))

	# Empty slot recessed card PNG (188 x 124)
	var empty_bg_tex: TextureRect = TextureRect.new()
	empty_bg_tex.name = "EmptyCardTexture"
	empty_bg_tex.position = Vector2.ZERO
	empty_bg_tex.custom_minimum_size = SLOT_SIZE
	empty_bg_tex.size = SLOT_SIZE
	empty_bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	empty_bg_tex.stretch_mode = TextureRect.STRETCH_SCALE
	empty_bg_tex.texture_filter = _get_2d_filter()
	empty_bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty_bg_tex.visible = false
	slot_frame.add_child(empty_bg_tex)

	var empty_label: Label = Label.new()
	empty_label.name = "EmptyLabel"
	empty_label.position = Vector2(0.0, 0.0)
	empty_label.custom_minimum_size = SLOT_SIZE
	empty_label.size = SLOT_SIZE
	empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty_label.clip_text = true
	empty_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	empty_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty_label.add_theme_font_size_override("font_size", 14)
	empty_label.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
	slot_frame.add_child(empty_label)

	# Occupied member card container (exact 188 x 124, preserved for SPEC-15 ally VFX center lookup)
	var panel: Control = Control.new()
	panel.name = "OccupiedCard_%d" % slot_idx
	panel.position = Vector2.ZERO
	panel.custom_minimum_size = SLOT_SIZE
	panel.size = SLOT_SIZE
	panel.clip_contents = true
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot_frame.add_child(panel)

	# Layer 1 (Bottom): Full-bleed chamfered portrait clip mask (188 x 124, CLIP_CHILDREN_ONLY)
	var portrait_mask: TextureRect = TextureRect.new()
	portrait_mask.name = "PortraitMask"
	portrait_mask.position = portrait_rect.position
	portrait_mask.custom_minimum_size = portrait_rect.size
	portrait_mask.size = portrait_rect.size
	portrait_mask.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait_mask.stretch_mode = TextureRect.STRETCH_SCALE
	portrait_mask.texture_filter = _get_2d_filter()
	portrait_mask.clip_contents = true
	portrait_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(portrait_mask)

	var face_fallback: ColorRect = ColorRect.new()
	face_fallback.name = "FaceFallback"
	face_fallback.position = Vector2.ZERO
	face_fallback.size = portrait_rect.size
	face_fallback.color = UIPalette.SURFACE_SUB
	face_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	portrait_mask.add_child(face_fallback)

	var face_initial: Label = Label.new()
	face_initial.name = "FaceInitial"
	face_initial.position = Vector2.ZERO
	face_initial.size = portrait_rect.size
	face_initial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	face_initial.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	face_initial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_initial.add_theme_font_size_override("font_size", 32)
	face_initial.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	face_fallback.add_child(face_initial)

	var face_tex: TextureRect = TextureRect.new()
	face_tex.name = "FacePortrait"
	face_tex.position = Vector2.ZERO
	face_tex.size = portrait_rect.size
	face_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	face_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	face_tex.texture_filter = _get_2d_filter()
	face_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face_tex.visible = false
	portrait_mask.add_child(face_tex)

	# Fallback bottom dark scrim (only shown when overlay frame PNG is absent)
	var fallback_scrim: ColorRect = ColorRect.new()
	fallback_scrim.name = "FallbackScrim"
	fallback_scrim.position = Vector2(0.0, SLOT_SIZE.y - 44.0)
	fallback_scrim.size = Vector2(SLOT_SIZE.x, 44.0)
	fallback_scrim.color = UIPalette.with_alpha(UIPalette.BG_DIM, 0.58)
	fallback_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fallback_scrim.visible = false
	panel.add_child(fallback_scrim)

	# Layer 2 (Middle Overlay): Razor-thin chamfered overlay border (transparent center + built-in bottom scrim)
	var frame_overlay: TextureRect = TextureRect.new()
	frame_overlay.name = "CardFrameOverlay"
	frame_overlay.position = Vector2.ZERO
	frame_overlay.custom_minimum_size = SLOT_SIZE
	frame_overlay.size = SLOT_SIZE
	frame_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	frame_overlay.stretch_mode = TextureRect.STRETCH_SCALE
	frame_overlay.texture_filter = _get_2d_filter()
	frame_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_overlay.visible = false
	panel.add_child(frame_overlay)

	# Fallback hairline border overlay (shown when party_card_frame PNG is absent)
	var fallback_border: Panel = Panel.new()
	fallback_border.name = "FallbackFrameBorder"
	fallback_border.position = Vector2.ZERO
	fallback_border.custom_minimum_size = SLOT_SIZE
	fallback_border.size = SLOT_SIZE
	fallback_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fallback_border.visible = false
	panel.add_child(fallback_border)

	# Layer 3: Current HP number ONLY (right-aligned above thin HP bar — zero character name, zero MHP/Lv/EXP/BP/AC)
	var hp_value_label: Label = Label.new()
	hp_value_label.name = "HpValueLabel"
	hp_value_label.position = hp_value_rect.position
	hp_value_label.custom_minimum_size = hp_value_rect.size
	hp_value_label.size = hp_value_rect.size
	hp_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hp_value_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	hp_value_label.clip_text = true
	hp_value_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_value_label.add_theme_font_size_override("font_size", 19)
	hp_value_label.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	hp_value_label.add_theme_color_override("font_shadow_color", UIPalette.with_alpha(UIPalette.BG_DIM, 0.95))
	hp_value_label.add_theme_constant_override("shadow_offset_x", 1)
	hp_value_label.add_theme_constant_override("shadow_offset_y", 1)
	panel.add_child(hp_value_label)

	# Layer 4 (Top): Sleek bottom horizontal HP bar (172 x 8 TextureProgressBar, strictly text-free)
	var hp_tex_bar: TextureProgressBar = TextureProgressBar.new()
	hp_tex_bar.name = "HpBar"
	hp_tex_bar.position = hp_bar_rect.position
	hp_tex_bar.custom_minimum_size = hp_bar_rect.size
	hp_tex_bar.size = hp_bar_rect.size
	hp_tex_bar.fill_mode = TextureProgressBar.FILL_LEFT_TO_RIGHT
	hp_tex_bar.nine_patch_stretch = true
	hp_tex_bar.texture_filter = _get_2d_filter()
	hp_tex_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hp_tex_bar.visible = false
	panel.add_child(hp_tex_bar)

	# Fallback ProgressBar when hp_bar PNG assets are absent (strictly text-free)
	var hp_fallback_bar: ProgressBar = ProgressBar.new()
	hp_fallback_bar.name = "HpFallbackBar"
	hp_fallback_bar.position = hp_bar_rect.position
	hp_fallback_bar.custom_minimum_size = hp_bar_rect.size
	hp_fallback_bar.size = hp_bar_rect.size
	hp_fallback_bar.show_percentage = false
	hp_fallback_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fb_styles: Dictionary = UIStyleKit.make_hp_bar_fallback_styles(false)
	hp_fallback_bar.add_theme_stylebox_override("background", fb_styles["background"] as StyleBoxFlat)
	hp_fallback_bar.add_theme_stylebox_override("fill", fb_styles["fill"] as StyleBoxFlat)
	panel.add_child(hp_fallback_bar)

	return {
		"slot_frame": slot_frame,
		"empty_bg_tex": empty_bg_tex,
		"empty_label": empty_label,
		"panel": panel,
		"portrait_mask": portrait_mask,
		"face_fallback": face_fallback,
		"face_initial": face_initial,
		"face_tex": face_tex,
		"fallback_scrim": fallback_scrim,
		"frame_overlay": frame_overlay,
		"fallback_border": fallback_border,
		"hp_value_label": hp_value_label,
		"hp_bar": hp_tex_bar,
		"hp_tex_bar": hp_tex_bar,
		"hp_fallback_bar": hp_fallback_bar,
		"character_id": "",
	}


func _render_all_slots() -> void:
	if _slot_cards.is_empty():
		return

	var empty_text: String = LocalizationManager.t("UI_TAVERN_EMPTY_SLOT") if LocalizationManager != null else "EMPTY"
	var tex_frame: Texture2D = UIStyleKit.get_texture("party_frame", "", asset_registry, style_kit)
	var tex_frame_focus: Texture2D = UIStyleKit.get_texture("party_frame_focus", "", asset_registry, style_kit)
	var tex_empty: Texture2D = UIStyleKit.get_texture("party_empty", "", asset_registry, style_kit)
	var tex_mask: Texture2D = UIStyleKit.get_texture("party_mask", "", asset_registry, style_kit)
	var tex_hp_track: Texture2D = UIStyleKit.get_texture("hp_track", "", asset_registry, style_kit)
	var tex_hp_ok: Texture2D = UIStyleKit.get_texture("hp_fill_ok", "", asset_registry, style_kit)
	var tex_hp_low: Texture2D = UIStyleKit.get_texture("hp_fill_low", "", asset_registry, style_kit)
	var use_tex_hp_bar: bool = (tex_hp_track != null and tex_hp_ok != null and tex_hp_low != null)

	for i: int in range(PartyManager.MAX_PARTY_SIZE):
		var card: Dictionary = _slot_cards[i]
		var slot_frame: Panel = card["slot_frame"] as Panel
		var empty_bg_tex: TextureRect = card["empty_bg_tex"] as TextureRect
		var empty_label: Label = card["empty_label"] as Label
		var panel: Control = card["panel"] as Control
		var is_focused: bool = (i == _focused_slot)

		slot_frame.visible = true
		slot_frame.custom_minimum_size = SLOT_SIZE
		slot_frame.size = SLOT_SIZE

		var entry: Variant = _slots_cache[i] if i < _slots_cache.size() else null
		if not (entry is CharacterData):
			card["character_id"] = ""
			panel.visible = false
			empty_label.visible = true
			empty_label.text = empty_text
			empty_label.add_theme_color_override(
				"font_color",
				_focus_border_color if is_focused else UIPalette.TEXT_DISABLED
			)
			if tex_empty != null:
				empty_bg_tex.texture = tex_empty
				empty_bg_tex.visible = true
				empty_bg_tex.modulate = _focus_border_color if is_focused else Color.WHITE
				slot_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			else:
				empty_bg_tex.visible = false
				var empty_border: Color = _focus_border_color if is_focused else BORDER_EMPTY
				var empty_bg: Color = (
					UIPalette.with_alpha(UIPalette.SURFACE_SUB, 0.88) if is_focused
					else UIPalette.with_alpha(UIPalette.BG_DIM, 0.78)
				)
				slot_frame.add_theme_stylebox_override(
					"panel",
					UIStyleKit.make_flat_accent_style(empty_bg, empty_border, 2 if is_focused else 1)
				)
			continue

		var ch: CharacterData = entry as CharacterData
		card["character_id"] = ch.id
		panel.visible = true
		empty_label.visible = false
		empty_bg_tex.visible = false
		slot_frame.add_theme_stylebox_override("panel", StyleBoxEmpty.new())

		var portrait_mask: TextureRect = card["portrait_mask"] as TextureRect
		var face_fallback: ColorRect = card["face_fallback"] as ColorRect
		var face_initial: Label = card["face_initial"] as Label
		var face_tex: TextureRect = card["face_tex"] as TextureRect
		var fallback_scrim: ColorRect = card["fallback_scrim"] as ColorRect
		var frame_overlay: TextureRect = card["frame_overlay"] as TextureRect
		var fallback_border: Panel = card["fallback_border"] as Panel
		var hp_value_label: Label = card["hp_value_label"] as Label
		var hp_tex_bar: TextureProgressBar = card["hp_tex_bar"] as TextureProgressBar
		var hp_fallback_bar: ProgressBar = card["hp_fallback_bar"] as ProgressBar

		# Layer 1: Full-bleed 45-deg chamfered portrait mask (CLIP_CHILDREN_ONLY when PNG exists)
		if tex_mask != null:
			portrait_mask.texture = tex_mask
			portrait_mask.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
		else:
			portrait_mask.texture = null
			portrait_mask.clip_children = CanvasItem.CLIP_CHILDREN_DISABLED
			portrait_mask.clip_contents = true

		var face_res: Texture2D = _resolve_face_texture(ch)
		if face_res != null:
			face_tex.texture = face_res
			face_tex.texture_filter = _get_2d_filter()
			face_tex.visible = true
			face_fallback.visible = false
		else:
			face_tex.texture = null
			face_tex.visible = false
			face_fallback.visible = true
			face_initial.text = ch.display_name.left(1) if not ch.display_name.is_empty() else "?"

		var alive: bool = ch.is_alive()
		var hp_ratio: float = clampf(float(ch.chp) / float(maxi(1, ch.mhp)), 0.0, 1.0)
		var is_low_hp: bool = (not alive) or (hp_ratio <= HP_LOW_RATIO_THRESHOLD)
		var display_hp: int = ch.chp if alive else 0

		# Layer 3: Current HP number ONLY (no character name, no MHP, no "/", no Lv/EXP/BP/AC/▼)
		hp_value_label.text = str(display_hp)
		hp_value_label.add_theme_color_override(
			"font_color",
			UIPalette.STATUS_DANGER if is_low_hp else UIPalette.TEXT_PRIMARY
		)

		# Layer 4: 172 x 8 sleek horizontal HP bar (strictly text-free)
		if use_tex_hp_bar:
			hp_tex_bar.visible = true
			hp_fallback_bar.visible = false
			hp_tex_bar.texture_under = tex_hp_track
			hp_tex_bar.texture_progress = tex_hp_low if is_low_hp else tex_hp_ok
			hp_tex_bar.max_value = float(maxi(1, ch.mhp))
			hp_tex_bar.value = float(display_hp)
			card["hp_bar"] = hp_tex_bar
		else:
			hp_tex_bar.visible = false
			hp_fallback_bar.visible = true
			hp_fallback_bar.max_value = float(maxi(1, ch.mhp))
			hp_fallback_bar.value = float(display_hp)
			var fb_styles: Dictionary = UIStyleKit.make_hp_bar_fallback_styles(is_low_hp)
			hp_fallback_bar.add_theme_stylebox_override("background", fb_styles["background"] as StyleBoxFlat)
			hp_fallback_bar.add_theme_stylebox_override("fill", fb_styles["fill"] as StyleBoxFlat)
			card["hp_bar"] = hp_fallback_bar

		# Portrait alive / dead modulation
		face_tex.modulate = Color.WHITE if alive else DEAD_PORTRAIT_MODULATE
		face_fallback.modulate = Color.WHITE if alive else DEAD_PORTRAIT_MODULATE
		panel.modulate = Color.WHITE

		# Layer 2: Razor-thin overlay frame (party_card_frame.png / party_card_frame_focus.png) + Flexoki Dark fallback
		var chosen_frame_tex: Texture2D = tex_frame_focus if (is_focused and tex_frame_focus != null) else tex_frame
		if chosen_frame_tex != null:
			frame_overlay.texture = chosen_frame_tex
			frame_overlay.visible = true
			fallback_scrim.visible = false
			fallback_border.visible = false
			if is_focused:
				frame_overlay.modulate = (
					UIPalette.STATUS_SUCCESS if _focus_border_color.is_equal_approx(BORDER_HEAL)
					else Color.WHITE
				)
			elif not alive:
				frame_overlay.modulate = UIPalette.with_alpha(UIPalette.STATUS_DANGER, 0.85)
			else:
				frame_overlay.modulate = Color.WHITE
		else:
			frame_overlay.visible = false
			fallback_scrim.visible = true
			fallback_border.visible = true
			var border_col: Color = _focus_border_color if is_focused else (BORDER_NORMAL if alive else BORDER_DEAD)
			fallback_border.add_theme_stylebox_override(
				"panel",
				UIStyleKit.make_flat_accent_style(Color(0.0, 0.0, 0.0, 0.0), border_col, 2 if is_focused else 1)
			)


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
