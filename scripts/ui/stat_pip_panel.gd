class_name StatPipPanel
extends Panel

## 공용 고정 사이즈 20칸 스탯 Pip 패널 (460 x 450, SPEC-09.6).
## - 전직(TAVERN_JOB_CHANGE): ■ 현재 보유, ▲ 선택 직업 req_stats 대비 부족 칸, □ 빈 칸
## - 성장(TAVERN_GROWTH_ALLOC): ■ 기존 스탯, ◆ 이번 배분으로 증가한 칸, □ 빈 칸

enum DisplayMode {
	JOB_CHANGE,
	GROWTH_ALLOC,
}

const FIXED_SIZE: Vector2 = Vector2(460.0, 450.0)
const MAX_PIPS: int = 20

const PIP_FILLED: String = "■"
const PIP_MISSING: String = "▲"
const PIP_ADDED: String = "◆"
const PIP_EMPTY: String = "□"

const PANEL_BG: Color = Color(0.05, 0.07, 0.11, 0.84)
const ROW_BG_NORMAL: Color = Color(0.09, 0.11, 0.17, 0.90)
const ROW_BG_ACTIVE: Color = Color(0.18, 0.22, 0.34, 0.96)
const ROW_BG_WARN: Color = Color(0.18, 0.10, 0.12, 0.92)
const BORDER_NORMAL: Color = Color(0.46, 0.50, 0.60, 0.92)
const BORDER_ACTIVE: Color = Color(1.0, 0.85, 0.30, 1.0)
const BORDER_WARN: Color = Color(0.95, 0.42, 0.36, 0.95)

const COLOR_FILLED: Color = Color(0.45, 0.86, 1.0, 1.0)
const COLOR_MISSING: Color = Color(1.0, 0.42, 0.34, 1.0)
const COLOR_ADDED: Color = Color(1.0, 0.88, 0.32, 1.0)
const COLOR_EMPTY: Color = Color(0.36, 0.40, 0.50, 0.90)

var _mode: DisplayMode = DisplayMode.JOB_CHANGE
var _header_label: Label
var _legend_label: Label
var _rows: Dictionary = {} # stat_id -> {panel, name_lbl, value_lbl, pips: Array[Label]}
var _pip_summary: Dictionary = {} # stat_id -> {filled, missing, added, empty, total, text}


func _ready() -> void:
	custom_minimum_size = FIXED_SIZE
	size = FIXED_SIZE
	clip_contents = true
	add_theme_stylebox_override("panel", _make_style(BORDER_NORMAL, PANEL_BG))
	_build_layout()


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


func get_panel_fixed_size() -> Vector2:
	return size


func _build_layout() -> void:
	_header_label = Label.new()
	_header_label.name = "HeaderLabel"
	_header_label.position = Vector2(16.0, 12.0)
	_header_label.custom_minimum_size = Vector2(428.0, 28.0)
	_header_label.size = Vector2(428.0, 28.0)
	_header_label.clip_text = true
	_header_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_header_label.add_theme_font_size_override("font_size", 18)
	_header_label.add_theme_color_override("font_color", Color(1.0, 0.94, 0.74))
	add_child(_header_label)

	_legend_label = Label.new()
	_legend_label.name = "LegendLabel"
	_legend_label.position = Vector2(16.0, 42.0)
	_legend_label.custom_minimum_size = Vector2(428.0, 22.0)
	_legend_label.size = Vector2(428.0, 22.0)
	_legend_label.clip_text = true
	_legend_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_legend_label.add_theme_font_size_override("font_size", 13)
	_legend_label.add_theme_color_override("font_color", Color(0.76, 0.82, 0.90))
	add_child(_legend_label)

	var divider: ColorRect = ColorRect.new()
	divider.position = Vector2(16.0, 70.0)
	divider.size = Vector2(428.0, 2.0)
	divider.color = Color(0.36, 0.42, 0.54, 0.85)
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
		row_panel.add_theme_stylebox_override("panel", _make_style(BORDER_NORMAL, ROW_BG_NORMAL, 1))
		add_child(row_panel)

		var name_lbl: Label = Label.new()
		name_lbl.text = stat_id.to_upper()
		name_lbl.position = Vector2(10.0, 3.0)
		name_lbl.custom_minimum_size = Vector2(56.0, 20.0)
		name_lbl.size = Vector2(56.0, 20.0)
		name_lbl.clip_text = true
		name_lbl.add_theme_font_size_override("font_size", 14)
		name_lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98))
		row_panel.add_child(name_lbl)

		var val_lbl: Label = Label.new()
		val_lbl.position = Vector2(72.0, 3.0)
		val_lbl.custom_minimum_size = Vector2(346.0, 20.0)
		val_lbl.size = Vector2(346.0, 20.0)
		val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val_lbl.clip_text = true
		val_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		val_lbl.add_theme_font_size_override("font_size", 13)
		val_lbl.add_theme_color_override("font_color", Color(0.84, 0.90, 0.96))
		row_panel.add_child(val_lbl)

		var pip_labels: Array[Label] = []
		for p: int in range(MAX_PIPS):
			var pip: Label = Label.new()
			pip.position = Vector2(10.0 + float(p) * 20.4, 24.0)
			pip.custom_minimum_size = Vector2(19.0, 22.0)
			pip.size = Vector2(19.0, 22.0)
			pip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			pip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			pip.text = PIP_EMPTY
			pip.add_theme_font_size_override("font_size", 14)
			pip.add_theme_color_override("font_color", COLOR_EMPTY)
			row_panel.add_child(pip)
			pip_labels.append(pip)

		_rows[stat_id] = {
			"panel": row_panel,
			"name_lbl": name_lbl,
			"value_lbl": val_lbl,
			"pips": pip_labels,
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
	var val_lbl: Label = row["value_lbl"] as Label
	var pips: Array = row["pips"] as Array

	var border_col: Color = BORDER_ACTIVE if selected else (BORDER_WARN if is_shortage else BORDER_NORMAL)
	var bg_col: Color = ROW_BG_ACTIVE if selected else (ROW_BG_WARN if is_shortage else ROW_BG_NORMAL)
	row_panel.add_theme_stylebox_override("panel", _make_style(border_col, bg_col, 2 if selected else 1))
	val_lbl.text = val_text
	val_lbl.add_theme_color_override(
		"font_color",
		Color(1.0, 0.56, 0.48) if is_shortage else (Color(1.0, 0.94, 0.72) if (selected or added > 0) else Color(0.84, 0.90, 0.96))
	)

	var text_acc: String = ""
	for p: int in range(MAX_PIPS):
		var lbl: Label = pips[p] as Label
		if p < filled:
			lbl.text = PIP_FILLED
			lbl.add_theme_color_override("font_color", COLOR_FILLED)
			text_acc += PIP_FILLED
		elif p < filled + missing:
			lbl.text = PIP_MISSING
			lbl.add_theme_color_override("font_color", COLOR_MISSING)
			text_acc += PIP_MISSING
		elif p < filled + missing + added:
			lbl.text = PIP_ADDED
			lbl.add_theme_color_override("font_color", COLOR_ADDED)
			text_acc += PIP_ADDED
		else:
			lbl.text = PIP_EMPTY
			lbl.add_theme_color_override("font_color", COLOR_EMPTY)
			text_acc += PIP_EMPTY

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
