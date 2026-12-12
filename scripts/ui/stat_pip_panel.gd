class_name StatPipPanel
extends Panel

## 공용 고정 사이즈 20칸 스탯 Pip 패널 (460 x 450, SPEC-09.6 / SPEC-16).
## - 에셋 주도 다이아몬드 Pip 스프라이트(pip_base/gain/short/empty.png, icon_spell_diamond.png) + ColorRect 폴백
## - 전직(TAVERN_JOB_CHANGE): pip_base(■) 현재 보유, pip_short(▲) 부족 칸, pip_empty(□) 빈 칸
## - 성장(TAVERN_GROWTH_ALLOC): pip_base(■) 기존 스탯, pip_gain(◆) 이번 배분 증가 칸, pip_empty(□) 빈 칸

enum DisplayMode {
	JOB_CHANGE,
	GROWTH_ALLOC,
}

const FIXED_SIZE: Vector2 = Vector2(460.0, 450.0)
const MAX_PIPS: int = 20
const PIP_TEX_SIZE: Vector2 = Vector2(16.0, 16.0)
const PIP_FALLBACK_SIZE: Vector2 = Vector2(12.0, 12.0)

const PIP_FILLED: String = "■"
const PIP_MISSING: String = "▲"
const PIP_ADDED: String = "◆"
const PIP_EMPTY: String = "□"

const COLOR_FILLED: Color = UIPalette.ACCENT_GOLD
const COLOR_MISSING: Color = UIPalette.STATUS_DANGER
const COLOR_ADDED: Color = UIPalette.STATUS_TAG
const COLOR_EMPTY: Color = UIPalette.BORDER_DEFAULT

var asset_registry: AssetRegistry = null
var style_kit: UIStyleKit = null

var _mode: DisplayMode = DisplayMode.JOB_CHANGE
var _header_label: Label
var _legend_label: Label
var _rows: Dictionary = {} # stat_id -> {panel, name_lbl, value_lbl, pips: Array[Dictionary]}
var _pip_summary: Dictionary = {} # stat_id -> {filled, missing, added, empty, total, text}


func _ready() -> void:
	custom_minimum_size = FIXED_SIZE
	size = FIXED_SIZE
	clip_contents = true
	_apply_outer_panel_style()
	_build_layout()


func setup(asset_registry_ref: AssetRegistry = null, style_kit_ref: UIStyleKit = null) -> void:
	asset_registry = asset_registry_ref
	if style_kit_ref != null:
		style_kit = style_kit_ref
	_apply_outer_panel_style()


func set_style_kit(style_kit_ref: UIStyleKit) -> void:
	style_kit = style_kit_ref
	_apply_outer_panel_style()


func set_job_change_preview(ch: CharacterData, req_stats: Dictionary, data_db: DataDB) -> void:
	_mode = DisplayMode.JOB_CHANGE
	if _header_label == null:
		return
	_legend_label.text = LocalizationManager.t("UI_PIP_LEGEND_JOB")
	if ch == null:
		_header_label.text = ""
		return

	var cls_name: String = _resolve_class_name(ch.class_id, data_db)
	_header_label.text = "%s  Lv.%d  [%s]" % [ch.display_name, ch.level, cls_name]

	for stat_id: String in CharacterData.STAT_KEYS:
		var cur_val: int = ch.get_stat(stat_id)
		var cap_val: int = ch.get_stat_cap(stat_id, data_db)
		var req_val: int = int(req_stats.get(stat_id, 0))

		var filled: int = clampi(cur_val, 0, MAX_PIPS)
		var req_clamped: int = clampi(req_val, 0, MAX_PIPS)
		var missing: int = maxi(0, req_clamped - filled)
		var empty_cnt: int = maxi(0, MAX_PIPS - filled - missing)

		var val_text: String
		if req_val > 0 and cur_val < req_val:
			val_text = "%d / %d  (REQ %d, -%d)" % [cur_val, cap_val, req_val, req_val - cur_val]
		elif req_val > 0:
			val_text = "%d / %d  (REQ %d OK)" % [cur_val, cap_val, req_val]
		else:
			val_text = "%d / %d" % [cur_val, cap_val]

		_apply_row(stat_id, val_text, filled, missing, 0, empty_cnt, false, cur_val < req_val)


func set_growth_preview(
	ch: CharacterData,
	pending_alloc: Dictionary,
	selected_stat_idx: int,
	data_db: DataDB
) -> void:
	_mode = DisplayMode.GROWTH_ALLOC
	if _header_label == null:
		return
	_legend_label.text = LocalizationManager.t("UI_PIP_LEGEND_GROWTH")
	if ch == null:
		_header_label.text = ""
		return

	var cls_name: String = _resolve_class_name(ch.class_id, data_db)
	_header_label.text = "%s  Lv.%d  [%s]" % [ch.display_name, ch.level, cls_name]

	for i: int in range(CharacterData.STAT_KEYS.size()):
		var stat_id: String = CharacterData.STAT_KEYS[i]
		var base_val: int = ch.get_stat(stat_id)
		var cap_val: int = ch.get_stat_cap(stat_id, data_db)
		var delta: int = maxi(0, int(pending_alloc.get(stat_id, 0)))

		var filled: int = clampi(base_val, 0, MAX_PIPS)
		var added: int = clampi(delta, 0, MAX_PIPS - filled)
		var empty_cnt: int = maxi(0, MAX_PIPS - filled - added)

		var val_text: String
		if delta > 0:
			val_text = "%d → %d / %d  (+%d)" % [base_val, base_val + delta, cap_val, delta]
		else:
			val_text = "%d / %d" % [base_val, cap_val]

		_apply_row(stat_id, val_text, filled, 0, added, empty_cnt, i == selected_stat_idx, false)


func get_pip_counts(stat_id: String) -> Dictionary:
	if _pip_summary.has(stat_id):
		return (_pip_summary[stat_id] as Dictionary).duplicate()
	return {"filled": 0, "missing": 0, "added": 0, "empty": MAX_PIPS, "total": MAX_PIPS}


func get_pip_string(stat_id: String) -> String:
	if _pip_summary.has(stat_id):
		return String((_pip_summary[stat_id] as Dictionary).get("text", ""))
	return ""


func get_row_pip_nodes(stat_id: String) -> Array:
	if _rows.has(stat_id):
		return (_rows[stat_id] as Dictionary).get("pips", []) as Array
	return []


func get_panel_fixed_size() -> Vector2:
	return size


## Shared helper for spell tier diamond indicators (icon_spell_diamond.png + Blue 400 fallback).
static func create_spell_tier_icon(
	registry: AssetRegistry = null,
	override_kit: UIStyleKit = null
) -> Control:
	var tex: Texture2D = UIStyleKit.get_texture("icon_spell", "", registry, override_kit)
	if tex != null:
		var tr: TextureRect = TextureRect.new()
		tr.custom_minimum_size = Vector2(20.0, 20.0)
		tr.size = Vector2(20.0, 20.0)
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return tr
	var fb: ColorRect = ColorRect.new()
	fb.custom_minimum_size = Vector2(12.0, 12.0)
	fb.size = Vector2(12.0, 12.0)
	fb.color = UIPalette.STATUS_INFO
	fb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return fb


func _apply_outer_panel_style() -> void:
	add_theme_stylebox_override(
		"panel",
		UIStyleKit.get_panel_style("panel_box", "", asset_registry, style_kit)
	)


func _build_layout() -> void:
	_header_label = Label.new()
	_header_label.name = "HeaderLabel"
	_header_label.position = Vector2(18.0, 14.0)
	_header_label.custom_minimum_size = Vector2(424.0, 28.0)
	_header_label.size = Vector2(424.0, 28.0)
	_header_label.clip_text = true
	_header_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_header_label.add_theme_font_size_override("font_size", 18)
	_header_label.add_theme_color_override("font_color", UIPalette.ACCENT_GOLD)
	add_child(_header_label)

	_legend_label = Label.new()
	_legend_label.name = "LegendLabel"
	_legend_label.position = Vector2(18.0, 44.0)
	_legend_label.custom_minimum_size = Vector2(424.0, 22.0)
	_legend_label.size = Vector2(424.0, 22.0)
	_legend_label.clip_text = true
	_legend_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_legend_label.add_theme_font_size_override("font_size", 13)
	_legend_label.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	add_child(_legend_label)

	var divider: ColorRect = ColorRect.new()
	divider.position = Vector2(18.0, 70.0)
	divider.size = Vector2(424.0, 2.0)
	divider.color = UIPalette.BORDER_STRONG
	add_child(divider)

	_rows.clear()
	for i: int in range(CharacterData.STAT_KEYS.size()):
		var stat_id: String = CharacterData.STAT_KEYS[i]
		var row_y: float = 82.0 + float(i) * 58.0

		var row_panel: Panel = Panel.new()
		row_panel.name = "Row_%s" % stat_id.to_upper()
		row_panel.position = Vector2(16.0, row_y)
		row_panel.custom_minimum_size = Vector2(428.0, 50.0)
		row_panel.size = Vector2(428.0, 50.0)
		row_panel.clip_contents = true
		row_panel.add_theme_stylebox_override(
			"panel",
			UIStyleKit.get_panel_style("panel_box_compact", "", asset_registry, style_kit)
		)
		add_child(row_panel)

		var name_lbl: Label = Label.new()
		name_lbl.text = stat_id.to_upper()
		name_lbl.position = Vector2(10.0, 3.0)
		name_lbl.custom_minimum_size = Vector2(56.0, 20.0)
		name_lbl.size = Vector2(56.0, 20.0)
		name_lbl.clip_text = true
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
		row_panel.add_child(name_lbl)

		var val_lbl: Label = Label.new()
		val_lbl.position = Vector2(72.0, 3.0)
		val_lbl.custom_minimum_size = Vector2(346.0, 20.0)
		val_lbl.size = Vector2(346.0, 20.0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.clip_text = true
		val_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		val_lbl.add_theme_font_size_override("font_size", 13)
		val_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
		row_panel.add_child(val_lbl)

		var pip_slots: Array[Dictionary] = []
		for p: int in range(MAX_PIPS):
			var slot_root: Control = Control.new()
			slot_root.name = "Pip_%d" % p
			slot_root.position = Vector2(12.0 + float(p) * 20.2, 26.0)
			slot_root.custom_minimum_size = Vector2(18.0, 18.0)
			slot_root.size = Vector2(18.0, 18.0)
			slot_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row_panel.add_child(slot_root)

			var tex_rect: TextureRect = TextureRect.new()
			tex_rect.name = "PipSprite"
			tex_rect.position = Vector2(1.0, 1.0)
			tex_rect.custom_minimum_size = PIP_TEX_SIZE
			tex_rect.size = PIP_TEX_SIZE
			tex_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tex_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tex_rect.visible = false
			slot_root.add_child(tex_rect)

			var fb_rect: ColorRect = ColorRect.new()
			fb_rect.name = "PipFallback"
			fb_rect.position = Vector2(3.0, 3.0)
			fb_rect.custom_minimum_size = PIP_FALLBACK_SIZE
			fb_rect.size = PIP_FALLBACK_SIZE
			fb_rect.color = COLOR_EMPTY
			fb_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_root.add_child(fb_rect)

			pip_slots.append({
				"root": slot_root,
				"tex_rect": tex_rect,
				"fallback_rect": fb_rect,
			})

		_rows[stat_id] = {
			"panel": row_panel,
			"name_lbl": name_lbl,
			"value_lbl": val_lbl,
			"pips": pip_slots,
		}


func _apply_row(
	stat_id: String,
	val_text: String,
	filled: int,
	missing: int,
	added: int,
	empty_cnt: int,
	selected: bool,
	is_shortage: bool
) -> void:
	if not _rows.has(stat_id):
		return
	var row: Dictionary = _rows[stat_id] as Dictionary
	var row_panel: Panel = row["panel"] as Panel
	var name_lbl: Label = row["name_lbl"] as Label
	var val_lbl: Label = row["value_lbl"] as Label
	var pips: Array = row["pips"] as Array

	if selected:
		row_panel.add_theme_stylebox_override(
			"panel",
			UIStyleKit.make_flat_accent_style(
				UIPalette.SURFACE_SUB,
				UIPalette.ACCENT_GOLD,
				2
			)
		)
	elif is_shortage:
		row_panel.add_theme_stylebox_override(
			"panel",
			UIStyleKit.make_flat_accent_style(
				UIPalette.with_alpha(UIPalette.SURFACE_MAIN, 0.92),
				UIPalette.STATUS_DANGER,
				1
			)
		)
	else:
		row_panel.add_theme_stylebox_override(
			"panel",
			UIStyleKit.get_panel_style("panel_box_compact", "", asset_registry, style_kit)
		)

	name_lbl.add_theme_color_override(
		"font_color",
		UIPalette.ACCENT_GOLD if selected else UIPalette.TEXT_PRIMARY
	)
	val_lbl.text = val_text
	val_lbl.add_theme_color_override(
		"font_color",
		UIPalette.STATUS_DANGER if is_shortage else (UIPalette.STATUS_TAG if added > 0 else (UIPalette.ACCENT_GOLD if selected else UIPalette.TEXT_MUTED))
	)

	var tex_base: Texture2D = UIStyleKit.get_texture("pip_base", "", asset_registry, style_kit)
	var tex_short: Texture2D = UIStyleKit.get_texture("pip_short", "", asset_registry, style_kit)
	var tex_gain: Texture2D = UIStyleKit.get_texture("pip_gain", "", asset_registry, style_kit)
	var tex_empty: Texture2D = UIStyleKit.get_texture("pip_empty", "", asset_registry, style_kit)

	var text_acc: String = ""
	for p: int in range(MAX_PIPS):
		var slot: Dictionary = pips[p] as Dictionary
		var tex_rect: TextureRect = slot["tex_rect"] as TextureRect
		var fb_rect: ColorRect = slot["fallback_rect"] as ColorRect

		var pip_tex: Texture2D = null
		var fb_col: Color = COLOR_EMPTY
		if p < filled:
			pip_tex = tex_base
			fb_col = COLOR_FILLED
			text_acc += PIP_FILLED
		elif p < filled + missing:
			pip_tex = tex_short
			fb_col = COLOR_MISSING
			text_acc += PIP_MISSING
		elif p < filled + missing + added:
			pip_tex = tex_gain
			fb_col = COLOR_ADDED
			text_acc += PIP_ADDED
		else:
			pip_tex = tex_empty
			fb_col = COLOR_EMPTY
			text_acc += PIP_EMPTY

		if pip_tex != null:
			tex_rect.texture = pip_tex
			tex_rect.visible = true
			fb_rect.visible = false
		else:
			tex_rect.texture = null
			tex_rect.visible = false
			fb_rect.color = fb_col
			fb_rect.visible = true

	_pip_summary[stat_id] = {
		"filled": filled,
		"missing": missing,
		"added": added,
		"empty": empty_cnt,
		"total": MAX_PIPS,
		"text": text_acc,
	}


func _resolve_class_name(cls_id: String, data_db: DataDB) -> String:
	if data_db != null and data_db.is_loaded():
		var d: Dictionary = data_db.get_class_def(cls_id)
		var key: String = String(d.get("name_key", ""))
		if not key.is_empty():
			return LocalizationManager.t(key)
	return cls_id
