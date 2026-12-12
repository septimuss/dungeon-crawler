class_name EquipmentCompareBarUI
extends Panel

## SPEC-18: 장비 관리 하단 Before / After 2행 고정 그리드 비교 바 (높이 68px, panel_box_sub).
## - 무기 모드: [유형] [사거리] [명중] [공격력] [타수]
## - 방어구/장신구 모드: [유형] [AC] [명중] [회복]
## - 비어 있는 상태([장비 해제] 등): After [유형] 없음 만 표시하고 우측 수치 컬럼 비움
## - Flexoki Dark 시맨틱 색상: 향상 #879A39 / 저하 #D14D41 / 동일 #CECDC3 / 0·- #575653 / 해제 #3AA99F

const DEFAULT_WIDTH: float = 720.0
const BAR_HEIGHT: float = 68.0

var asset_registry: AssetRegistry = null
var style_kit: UIStyleKit = null

var _snapshot: Dictionary = {}
var _layout_built: bool = false
var _divider: ColorRect

var _before_row: Dictionary = {}
var _after_row: Dictionary = {}


func _ready() -> void:
	if size.x <= 0.0:
		size = Vector2(DEFAULT_WIDTH, BAR_HEIGHT)
	custom_minimum_size = Vector2(size.x, BAR_HEIGHT)
	size.y = BAR_HEIGHT
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ensure_layout()
	apply_panel_style()
	var loc: Node = _get_loc_mgr()
	if loc != null and loc.has_signal("locale_changed") and not loc.is_connected("locale_changed", _on_locale_changed):
		loc.connect("locale_changed", _on_locale_changed)
	_render()


func setup(asset_registry_ref: AssetRegistry = null, style_kit_ref: UIStyleKit = null) -> void:
	asset_registry = asset_registry_ref
	if style_kit_ref != null:
		style_kit = style_kit_ref
	_ensure_layout()
	apply_panel_style()
	_render()


func apply_panel_style() -> void:
	if not _layout_built:
		return
	add_theme_stylebox_override(
		"panel",
		UIStyleKit.get_panel_style("panel_box_sub", "", asset_registry, style_kit)
	)


func set_bar_width(width_px: float) -> void:
	var w: float = maxf(620.0, width_px)
	custom_minimum_size = Vector2(w, BAR_HEIGHT)
	size = Vector2(w, BAR_HEIGHT)
	if _divider != null:
		_divider.custom_minimum_size = Vector2(w - 24.0, 1.0)
		_divider.size = Vector2(w - 24.0, 1.0)


func set_compare_snapshot(snapshot: Dictionary) -> void:
	_ensure_layout()
	_snapshot = snapshot.duplicate(true)
	_render()


func set_comparison(
	slot_id: String,
	before_item: Dictionary,
	after_item: Dictionary,
	db: DataDB
) -> void:
	var snap: Dictionary = ItemDetailViewModel.build_compare_snapshot(slot_id, before_item, after_item, db)
	set_compare_snapshot(snap)


func get_snapshot() -> Dictionary:
	return _snapshot.duplicate(true)


func get_before_row_nodes() -> Dictionary:
	_ensure_layout()
	return _before_row


func get_after_row_nodes() -> Dictionary:
	_ensure_layout()
	return _after_row


func get_visible_text() -> String:
	_ensure_layout()
	var parts: PackedStringArray = PackedStringArray()
	_collect_visible_texts(self, parts)
	return " ".join(parts)


## =========================================================
## 레이아웃 구축 (높이 68px, 2행 고정 그리드)
## =========================================================

func _ensure_layout() -> void:
	if _layout_built:
		return
	_layout_built = true
	var w: float = size.x if size.x > 0.0 else DEFAULT_WIDTH
	custom_minimum_size = Vector2(w, BAR_HEIGHT)
	size = Vector2(w, BAR_HEIGHT)
	clip_contents = true

	_before_row = _build_row("BeforeRow", 5.0)
	_divider = ColorRect.new()
	_divider.name = "RowDivider"
	_divider.position = Vector2(12.0, 34.0)
	_divider.custom_minimum_size = Vector2(maxf(100.0, w - 24.0), 1.0)
	_divider.size = Vector2(maxf(100.0, w - 24.0), 1.0)
	_divider.color = UIPalette.BORDER_DEFAULT
	_divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_divider)
	_after_row = _build_row("AfterRow", 37.0)


func _build_row(row_name: String, y_pos: float) -> Dictionary:
	var root: Control = Control.new()
	root.name = row_name
	root.position = Vector2(12.0, y_pos)
	root.custom_minimum_size = Vector2(696.0, 26.0)
	root.size = Vector2(696.0, 26.0)
	root.clip_contents = true
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 행 라벨 (고정폭 64px, #878580)
	var row_lbl: Label = _make_label(Vector2(0.0, 2.0), Vector2(64.0, 22.0), 12, UIPalette.TEXT_MUTED)
	row_lbl.name = "RowTitleLabel"
	row_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root.add_child(row_lbl)

	# 컬럼 1: [유형 / TYPE] (항상 표시)
	var type_col: Dictionary = _make_chip_column(root, "ColType", 68.0, 44.0, 108.0, HORIZONTAL_ALIGNMENT_LEFT)

	# 무기 모드 컬럼 (x = 228..690)
	var weapon_root: Control = Control.new()
	weapon_root.name = "WeaponCols"
	weapon_root.position = Vector2(228.0, 0.0)
	weapon_root.custom_minimum_size = Vector2(468.0, 26.0)
	weapon_root.size = Vector2(468.0, 26.0)
	weapon_root.clip_contents = true
	weapon_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(weapon_root)

	var col_range: Dictionary = _make_chip_column(weapon_root, "ColRange", 0.0, 50.0, 40.0, HORIZONTAL_ALIGNMENT_CENTER)
	var col_w_acc: Dictionary = _make_chip_column(weapon_root, "ColWeaponAcc", 98.0, 42.0, 48.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var col_dmg: Dictionary = _make_chip_column(weapon_root, "ColDmg", 196.0, 50.0, 86.0, HORIZONTAL_ALIGNMENT_CENTER)
	var col_hit: Dictionary = _make_chip_column(weapon_root, "ColHit", 340.0, 42.0, 44.0, HORIZONTAL_ALIGNMENT_RIGHT)

	# 방어구/장신구 모드 컬럼 (x = 228..690)
	var armor_root: Control = Control.new()
	armor_root.name = "ArmorCols"
	armor_root.position = Vector2(228.0, 0.0)
	armor_root.custom_minimum_size = Vector2(468.0, 26.0)
	armor_root.size = Vector2(468.0, 26.0)
	armor_root.clip_contents = true
	armor_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	armor_root.visible = false
	root.add_child(armor_root)

	var col_ac: Dictionary = _make_chip_column(armor_root, "ColAc", 0.0, 40.0, 66.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var col_a_acc: Dictionary = _make_chip_column(armor_root, "ColArmorAcc", 122.0, 46.0, 66.0, HORIZONTAL_ALIGNMENT_RIGHT)
	var col_rec: Dictionary = _make_chip_column(armor_root, "ColRec", 250.0, 46.0, 66.0, HORIZONTAL_ALIGNMENT_RIGHT)

	return {
		"root": root,
		"row_lbl": row_lbl,
		"type_col": type_col,
		"weapon_root": weapon_root,
		"col_range": col_range,
		"col_w_acc": col_w_acc,
		"col_dmg": col_dmg,
		"col_hit": col_hit,
		"armor_root": armor_root,
		"col_ac": col_ac,
		"col_a_acc": col_a_acc,
		"col_rec": col_rec,
	}


func _make_chip_column(
	parent: Control,
	col_name: String,
	x_pos: float,
	chip_w: float,
	val_w: float,
	val_align: HorizontalAlignment
) -> Dictionary:
	var col_root: Control = Control.new()
	col_root.name = col_name
	col_root.position = Vector2(x_pos, 0.0)
	col_root.custom_minimum_size = Vector2(chip_w + 4.0 + val_w, 26.0)
	col_root.size = Vector2(chip_w + 4.0 + val_w, 26.0)
	col_root.clip_contents = true
	col_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(col_root)

	var chip_panel: Panel = Panel.new()
	chip_panel.name = "Chip"
	chip_panel.position = Vector2(0.0, 3.0)
	chip_panel.custom_minimum_size = Vector2(chip_w, 20.0)
	chip_panel.size = Vector2(chip_w, 20.0)
	chip_panel.clip_contents = true
	chip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chip_panel.add_theme_stylebox_override(
		"panel",
		UIStyleKit.make_flat_accent_style(
			UIPalette.with_alpha(UIPalette.SURFACE_MAIN, 0.85),
			UIPalette.BORDER_DEFAULT,
			1
		)
	)
	col_root.add_child(chip_panel)

	var chip_lbl: Label = _make_label(Vector2(2.0, 0.0), Vector2(chip_w - 4.0, 20.0), 11, UIPalette.TEXT_MUTED)
	chip_lbl.name = "ChipLabel"
	chip_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	chip_panel.add_child(chip_lbl)

	var val_lbl: Label = _make_label(Vector2(chip_w + 4.0, 2.0), Vector2(val_w, 22.0), 13, UIPalette.TEXT_PRIMARY)
	val_lbl.name = "ValueLabel"
	val_lbl.horizontal_alignment = val_align
	val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	col_root.add_child(val_lbl)

	return {
		"root": col_root,
		"chip_panel": chip_panel,
		"chip_lbl": chip_lbl,
		"val_lbl": val_lbl,
	}


## =========================================================
## 렌더링
## =========================================================

func _render() -> void:
	if not _layout_built:
		return
	var is_weapon_mode: bool = bool(_snapshot.get("is_weapon_mode", true))
	var before_side: Dictionary = _snapshot.get("before", {}) as Dictionary
	var after_side: Dictionary = _snapshot.get("after", {}) as Dictionary
	var verdicts: Dictionary = _snapshot.get("verdicts", {}) as Dictionary

	_render_row(_before_row, "UI_EQUIP_COMPARE_BEFORE", before_side, is_weapon_mode, {}, false)
	_render_row(_after_row, "UI_EQUIP_COMPARE_AFTER", after_side, is_weapon_mode, verdicts, true)


func _render_row(
	row: Dictionary,
	title_key: String,
	side: Dictionary,
	is_weapon_mode: bool,
	verdicts: Dictionary,
	is_after: bool
) -> void:
	var row_lbl: Label = row["row_lbl"] as Label
	row_lbl.text = _tr(title_key)

	var type_col: Dictionary = row["type_col"] as Dictionary
	(type_col["chip_lbl"] as Label).text = _tr("UI_EQUIP_COL_TYPE")

	var is_empty: bool = bool(side.get("is_empty", true))
	var is_2h_occ: bool = bool(side.get("is_two_handed_occupied", false))
	var is_identified: bool = bool(side.get("is_identified", true))
	var type_unlocked: bool = bool(side.get("type_unlocked", false))
	var type_val_lbl: Label = type_col["val_lbl"] as Label

	if is_2h_occ:
		type_val_lbl.text = _tr("UI_EQUIP_COMPARE_2H_OCCUPIED")
		type_val_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
	elif is_empty:
		type_val_lbl.text = _tr("UI_EQUIP_COMPARE_NONE")
		type_val_lbl.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
	else:
		type_val_lbl.text = _tr(String(side.get("type_key", "UI_EQUIP_COMPARE_NONE")))
		type_val_lbl.add_theme_color_override(
			"font_color",
			UIPalette.STATUS_TAG if type_unlocked else UIPalette.TEXT_PRIMARY
		)

	var weapon_root: Control = row["weapon_root"] as Control
	var armor_root: Control = row["armor_root"] as Control

	# 비어 있거나 양손 점유 상태일 때 우측 수치 컬럼을 비워 시각적 노이즈를 제거한다
	if is_empty or is_2h_occ:
		weapon_root.visible = false
		armor_root.visible = false
		return

	weapon_root.visible = is_weapon_mode
	armor_root.visible = not is_weapon_mode

	if is_weapon_mode:
		var col_range: Dictionary = row["col_range"] as Dictionary
		var col_acc: Dictionary = row["col_w_acc"] as Dictionary
		var col_dmg: Dictionary = row["col_dmg"] as Dictionary
		var col_hit: Dictionary = row["col_hit"] as Dictionary

		(col_range["chip_lbl"] as Label).text = _tr("UI_EQUIP_COL_RANGE")
		(col_acc["chip_lbl"] as Label).text = _tr("UI_EQUIP_COL_ACC")
		(col_dmg["chip_lbl"] as Label).text = _tr("UI_EQUIP_COL_DMG")
		(col_hit["chip_lbl"] as Label).text = _tr("UI_EQUIP_COL_HIT")

		var range_lbl: Label = col_range["val_lbl"] as Label
		var acc_lbl: Label = col_acc["val_lbl"] as Label
		var dmg_lbl: Label = col_dmg["val_lbl"] as Label
		var hit_lbl: Label = col_hit["val_lbl"] as Label

		if not is_identified:
			for ml: Label in [range_lbl, acc_lbl, dmg_lbl, hit_lbl]:
				ml.text = "?"
				ml.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
			return

		var rng_s: String = String(side.get("range", "-"))
		var range_unlocked: bool = bool(side.get("range_unlocked", false))
		range_lbl.text = rng_s
		range_lbl.add_theme_color_override(
			"font_color",
			UIPalette.STATUS_TAG if range_unlocked
			else _resolve_value_color(rng_s == "-" or rng_s.is_empty(), String(verdicts.get("range", "same")), is_after)
		)

		var acc_v: int = int(side.get("accuracy", 0))
		acc_lbl.text = ItemDetailViewModel.format_signed_int(acc_v)
		acc_lbl.add_theme_color_override(
			"font_color",
			_resolve_value_color(acc_v == 0, String(verdicts.get("accuracy", "same")), is_after)
		)

		var dmin: int = int(side.get("damage_min", 0))
		var dmax: int = int(side.get("damage_max", 0))
		dmg_lbl.text = ItemDetailViewModel.format_damage_range(dmin, dmax)
		dmg_lbl.add_theme_color_override(
			"font_color",
			_resolve_value_color(dmin == 0 and dmax == 0, String(verdicts.get("damage", "same")), is_after)
		)

		var hit_v: int = int(side.get("attack_rate", 0))
		hit_lbl.text = str(hit_v)
		hit_lbl.add_theme_color_override(
			"font_color",
			_resolve_value_color(hit_v == 0, String(verdicts.get("attack_rate", "same")), is_after)
		)
	else:
		var col_ac: Dictionary = row["col_ac"] as Dictionary
		var col_acc: Dictionary = row["col_a_acc"] as Dictionary
		var col_rec: Dictionary = row["col_rec"] as Dictionary

		(col_ac["chip_lbl"] as Label).text = _tr("UI_EQUIP_COL_AC")
		(col_acc["chip_lbl"] as Label).text = _tr("UI_EQUIP_COL_ACC")
		(col_rec["chip_lbl"] as Label).text = _tr("UI_EQUIP_COL_REC")

		var ac_lbl: Label = col_ac["val_lbl"] as Label
		var acc_lbl: Label = col_acc["val_lbl"] as Label
		var rec_lbl: Label = col_rec["val_lbl"] as Label

		if not is_identified:
			for ml: Label in [ac_lbl, acc_lbl, rec_lbl]:
				ml.text = "?"
				ml.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
			return

		var ac_v: int = int(side.get("ac", 0))
		ac_lbl.text = ItemDetailViewModel.format_signed_int(ac_v) if ac_v != 0 else "0"
		ac_lbl.add_theme_color_override(
			"font_color",
			_resolve_value_color(ac_v == 0, String(verdicts.get("ac", "same")), is_after)
		)

		var acc_v: int = int(side.get("accuracy", 0))
		acc_lbl.text = ItemDetailViewModel.format_signed_int(acc_v) if acc_v != 0 else "0"
		acc_lbl.add_theme_color_override(
			"font_color",
			_resolve_value_color(acc_v == 0, String(verdicts.get("accuracy", "same")), is_after)
		)

		var rec_v: int = int(side.get("turn_recovery", 0))
		rec_lbl.text = ItemDetailViewModel.format_signed_int(rec_v) if rec_v > 0 else str(rec_v)
		rec_lbl.add_theme_color_override(
			"font_color",
			_resolve_value_color(rec_v == 0, String(verdicts.get("turn_recovery", "same")), is_after)
		)


func _resolve_value_color(is_zero_or_dash: bool, verdict: String, is_after: bool) -> Color:
	if is_after:
		match verdict:
			"better":
				return UIPalette.STATUS_SUCCESS
			"worse":
				return UIPalette.STATUS_DANGER
	if is_zero_or_dash:
		return UIPalette.TEXT_DISABLED
	return UIPalette.TEXT_PRIMARY


## =========================================================
## 내부 유틸리티
## =========================================================

func _on_locale_changed(_new_locale: String) -> void:
	_render()


func _get_loc_mgr() -> Node:
	return get_node_or_null("/root/LocalizationManager") if is_inside_tree() else null


func _tr(key: String, params: Dictionary = {}) -> String:
	if key.is_empty():
		return ""
	var loc: Node = _get_loc_mgr()
	if loc != null and loc.has_method("t"):
		return String(loc.call("t", key, params))
	var txt: String = TranslationServer.translate(key)
	txt = txt.replace("\\n", "\n")
	if not params.is_empty():
		txt = txt.format(params)
	return txt


func _make_label(pos: Vector2, sz: Vector2, font_size: int, color: Color) -> Label:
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


func _collect_visible_texts(node: Node, out_parts: PackedStringArray) -> void:
	if node == null:
		return
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is Label:
		var t: String = (node as Label).text.strip_edges()
		if not t.is_empty():
			out_parts.append(t)
	for child: Node in node.get_children():
		_collect_visible_texts(child, out_parts)
