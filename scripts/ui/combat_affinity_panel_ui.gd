class_name CombatAffinityPanelUI
extends Control

## SPEC-18: StatusPanelUI Page 2 및 EquipmentDetailPanelUI Page 2가 100% 공유하는
## 공방 대칭표(5대 속성, 스펠 학파 내성, StatusSystem.DISPLAY_STATUS_IDS 상태이상) + 16종족 배율 공용 컴포넌트.
## - 고정 기하: 778 × 422 (양쪽 810 × 490 패널의 Page 2 영역과 완벽 정합)
## - StatusDisplayMode.CHARACTER_DUAL_HAND: 부여(주/보) | 저항
## - StatusDisplayMode.ITEM_SINGLE: 부여 | 저항
## - set_masked(true): 미감정 장비 열람 시 모든 속성/학파/상태이상/종족 수치를 '?' (#575653)로 마스킹

enum StatusDisplayMode {
	CHARACTER_DUAL_HAND = 0,
	ITEM_SINGLE = 1,
}

signal race_expanded_changed(expanded: bool)

const PANEL_SIZE: Vector2 = Vector2(778.0, 422.0)

var asset_registry: AssetRegistry = null
var style_kit: UIStyleKit = null

var _display_mode: int = StatusDisplayMode.CHARACTER_DUAL_HAND
var _affinity_data: Dictionary = {}
var _is_masked: bool = false
var _race_expanded: bool = false
var _layout_built: bool = false

# 좌상단: 5대 속성 + 스펠 학파 내성 (383 × 274)
var _elem_card: Panel
var _elem_header_lbl: Label
var _elem_col_name_lbl: Label
var _elem_col_atk_lbl: Label
var _elem_col_def_lbl: Label
var _elem_rows: Array[Dictionary] = []
var _spell_res_header_lbl: Label
var _spell_res_grid: GridContainer
var _spell_res_cell_refs: Array[Dictionary] = []

# 우상단: 상태이상 공방 대칭 (383 × 274)
var _status_card: Panel
var _status_header_lbl: Label
var _status_col_name_lbl: Label
var _status_col_inflict_lbl: Label
var _status_col_resist_lbl: Label
var _status_rows_root: Control
var _status_rows: Array[Dictionary] = []
var _built_status_ids: Array[String] = []

# 하단 전체폭: 16종족 공격 배율 (778 × 140)
var _race_card: Panel
var _race_header_lbl: Label
var _race_toggle_btn: Button
var _race_summary_root: Control
var _race_summary_flow: HFlowContainer
var _race_summary_empty_lbl: Label
var _race_summary_pills: Array[Control] = []
var _race_grid_root: Control
var _race_grid: GridContainer
var _race_grid_cells: Array[Dictionary] = []


func _ready() -> void:
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	_ensure_layout()
	apply_panel_styles()
	var loc: Node = _get_loc_mgr()
	if loc != null and loc.has_signal("locale_changed") and not loc.is_connected("locale_changed", _on_locale_changed):
		loc.connect("locale_changed", _on_locale_changed)
	_render_all()


func setup(
	display_mode: int = StatusDisplayMode.CHARACTER_DUAL_HAND,
	asset_registry_ref: AssetRegistry = null,
	style_kit_ref: UIStyleKit = null
) -> void:
	_display_mode = display_mode
	asset_registry = asset_registry_ref
	if style_kit_ref != null:
		style_kit = style_kit_ref
	_ensure_layout()
	apply_panel_styles()
	_rebuild_status_rows_if_needed()
	_render_all()


func set_display_mode(display_mode: int) -> void:
	if _display_mode == display_mode and _layout_built:
		return
	_display_mode = display_mode
	_ensure_layout()
	_rebuild_status_rows(_resolve_status_row_ids())
	_render_statuses()


func get_display_mode() -> int:
	return _display_mode


func set_affinity_data(data: Dictionary) -> void:
	_ensure_layout()
	_affinity_data = data.duplicate(true)
	_rebuild_status_rows_if_needed()
	_render_all()


func set_masked(masked: bool) -> void:
	_ensure_layout()
	_is_masked = masked
	_render_all()


func is_masked() -> bool:
	return _is_masked


func is_race_expanded() -> bool:
	return _race_expanded


func set_race_expanded(expanded: bool) -> void:
	var changed: bool = (_race_expanded != expanded)
	_race_expanded = expanded
	_ensure_layout()
	_render_race_section()
	if changed:
		race_expanded_changed.emit(_race_expanded)


func toggle_race_expanded() -> bool:
	set_race_expanded(not _race_expanded)
	return _race_expanded


func refresh_localization() -> void:
	if not _layout_built:
		return
	_render_all()


func apply_panel_styles() -> void:
	if not _layout_built:
		return
	for sp: Panel in [_elem_card, _status_card, _race_card]:
		if sp != null:
			sp.add_theme_stylebox_override(
				"panel",
				UIStyleKit.get_panel_style("panel_box_sub", "", asset_registry, style_kit)
			)


func get_element_rows() -> Array[Dictionary]:
	_ensure_layout()
	return _elem_rows


func get_spell_resist_cells() -> Array[Dictionary]:
	_ensure_layout()
	return _spell_res_cell_refs


func get_status_rows() -> Array[Dictionary]:
	_ensure_layout()
	return _status_rows


func get_status_ids_order() -> Array[String]:
	_ensure_layout()
	var ids: Array[String] = []
	for row: Dictionary in _status_rows:
		ids.append(String(row.get("id", "")))
	return ids


func get_race_summary_pills() -> Array[Control]:
	_ensure_layout()
	return _race_summary_pills


func get_race_grid_cells() -> Array[Dictionary]:
	_ensure_layout()
	return _race_grid_cells


func get_race_grid_container() -> GridContainer:
	_ensure_layout()
	return _race_grid


func get_race_toggle_button() -> Button:
	_ensure_layout()
	return _race_toggle_btn


func get_subcard_sizes() -> Dictionary:
	_ensure_layout()
	return {
		"elements": _elem_card.size,
		"statuses": _status_card.size,
		"races": _race_card.size,
	}


## =========================================================
## 레이아웃 구축 (778 × 422 고정)
## =========================================================

func _ensure_layout() -> void:
	if _layout_built:
		return
	_layout_built = true
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	clip_contents = true

	# 1. 좌측 상단 서브카드: 5대 속성 공방 대칭 + 학파 스펠 내성 (383 × 274)
	_elem_card = _make_subcard("ElementsAndSpellResistCard", Vector2(0.0, 0.0), Vector2(383.0, 274.0))
	add_child(_elem_card)

	_elem_header_lbl = _make_label(Vector2(12.0, 8.0), Vector2(359.0, 20.0), 13, UIPalette.ACCENT_GOLD)
	_elem_header_lbl.name = "ElementsHeaderLabel"
	_elem_card.add_child(_elem_header_lbl)

	_elem_col_name_lbl = _make_label(Vector2(12.0, 30.0), Vector2(135.0, 18.0), 11, UIPalette.TEXT_MUTED)
	_elem_col_atk_lbl = _make_label(Vector2(152.0, 30.0), Vector2(104.0, 18.0), 11, UIPalette.TEXT_MUTED)
	_elem_col_atk_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_elem_col_def_lbl = _make_label(Vector2(262.0, 30.0), Vector2(109.0, 18.0), 11, UIPalette.TEXT_MUTED)
	_elem_col_def_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_elem_card.add_child(_elem_col_name_lbl)
	_elem_card.add_child(_elem_col_atk_lbl)
	_elem_card.add_child(_elem_col_def_lbl)
	_elem_card.add_child(_make_divider(Vector2(12.0, 50.0), 359.0))

	_elem_rows.clear()
	for i: int in range(StatusViewModel.ELEMENT_SPECS.size()):
		var row_y: float = 54.0 + float(i) * 21.0
		var e_name: Label = _make_label(Vector2(12.0, row_y), Vector2(135.0, 20.0), 13, UIPalette.TEXT_PRIMARY)
		var e_atk: Label = _make_label(Vector2(152.0, row_y), Vector2(104.0, 20.0), 13, UIPalette.TEXT_DISABLED)
		e_atk.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var e_def: Label = _make_label(Vector2(262.0, row_y), Vector2(109.0, 20.0), 13, UIPalette.TEXT_DISABLED)
		e_def.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_elem_card.add_child(e_name)
		_elem_card.add_child(e_atk)
		_elem_card.add_child(e_def)
		_elem_rows.append({
			"id": String(StatusViewModel.ELEMENT_SPECS[i]["id"]),
			"name_lbl": e_name,
			"atk_lbl": e_atk,
			"def_lbl": e_def,
		})

	_elem_card.add_child(_make_divider(Vector2(12.0, 166.0), 359.0))

	_spell_res_header_lbl = _make_label(Vector2(12.0, 172.0), Vector2(359.0, 20.0), 13, UIPalette.STATUS_TAG)
	_spell_res_header_lbl.name = "SpellResistHeaderLabel"
	_elem_card.add_child(_spell_res_header_lbl)

	_spell_res_grid = GridContainer.new()
	_spell_res_grid.name = "SpellResistGrid"
	_spell_res_grid.columns = 2
	_spell_res_grid.position = Vector2(12.0, 198.0)
	_spell_res_grid.custom_minimum_size = Vector2(359.0, 68.0)
	_spell_res_grid.size = Vector2(359.0, 68.0)
	_spell_res_grid.add_theme_constant_override("h_separation", 10)
	_spell_res_grid.add_theme_constant_override("v_separation", 6)
	_elem_card.add_child(_spell_res_grid)

	# 2. 우측 상단 서브카드: 상태이상 공방 대칭 (383 × 274)
	_status_card = _make_subcard("StatusMatrixSubCard", Vector2(395.0, 0.0), Vector2(383.0, 274.0))
	add_child(_status_card)

	_status_header_lbl = _make_label(Vector2(12.0, 8.0), Vector2(359.0, 20.0), 13, UIPalette.STATUS_CURSE)
	_status_header_lbl.name = "StatusMatrixHeaderLabel"
	_status_card.add_child(_status_header_lbl)

	_status_col_name_lbl = _make_label(Vector2(12.0, 30.0), Vector2(115.0, 18.0), 11, UIPalette.TEXT_MUTED)
	_status_col_inflict_lbl = _make_label(Vector2(130.0, 30.0), Vector2(148.0, 18.0), 11, UIPalette.TEXT_MUTED)
	_status_col_inflict_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_col_resist_lbl = _make_label(Vector2(282.0, 30.0), Vector2(89.0, 18.0), 11, UIPalette.TEXT_MUTED)
	_status_col_resist_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status_card.add_child(_status_col_name_lbl)
	_status_card.add_child(_status_col_inflict_lbl)
	_status_card.add_child(_status_col_resist_lbl)
	_status_card.add_child(_make_divider(Vector2(12.0, 50.0), 359.0))

	_status_rows_root = Control.new()
	_status_rows_root.name = "StatusRowsRoot"
	_status_rows_root.position = Vector2(0.0, 54.0)
	_status_rows_root.custom_minimum_size = Vector2(383.0, 218.0)
	_status_rows_root.size = Vector2(383.0, 218.0)
	_status_rows_root.clip_contents = true
	_status_rows_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_card.add_child(_status_rows_root)

	_rebuild_status_rows(StatusSystem.DISPLAY_STATUS_IDS)

	# 3. 하단 전체폭 서브카드: 16종족 공격 배율 (778 × 140)
	_race_card = _make_subcard("RaceMultipliersSubCard", Vector2(0.0, 282.0), Vector2(778.0, 140.0))
	add_child(_race_card)

	_race_header_lbl = _make_label(Vector2(12.0, 8.0), Vector2(506.0, 22.0), 13, UIPalette.ACCENT_GOLD)
	_race_header_lbl.name = "RaceHeaderLabel"
	_race_header_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_race_card.add_child(_race_header_lbl)

	_race_toggle_btn = Button.new()
	_race_toggle_btn.name = "RaceToggleButton"
	_race_toggle_btn.position = Vector2(534.0, 6.0)
	_race_toggle_btn.custom_minimum_size = Vector2(232.0, 24.0)
	_race_toggle_btn.size = Vector2(232.0, 24.0)
	_race_toggle_btn.focus_mode = Control.FOCUS_NONE
	_race_toggle_btn.clip_text = true
	_race_toggle_btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_race_toggle_btn.add_theme_font_size_override("font_size", 12)
	_race_toggle_btn.add_theme_color_override("font_color", UIPalette.ACCENT_GOLD)
	_race_toggle_btn.add_theme_color_override("font_hover_color", UIPalette.BG_DIM)
	_race_toggle_btn.add_theme_stylebox_override(
		"normal",
		UIStyleKit.make_flat_accent_style(UIPalette.SURFACE_MAIN, UIPalette.ACCENT_GOLD, 1)
	)
	_race_toggle_btn.add_theme_stylebox_override(
		"hover",
		UIStyleKit.make_flat_accent_style(UIPalette.ACCENT_GOLD, UIPalette.ACCENT_GOLD, 1)
	)
	_race_toggle_btn.add_theme_stylebox_override(
		"pressed",
		UIStyleKit.make_flat_accent_style(UIPalette.ACCENT_GOLD, UIPalette.ACCENT_GOLD, 1)
	)
	_race_toggle_btn.pressed.connect(func() -> void: toggle_race_expanded())
	_race_card.add_child(_race_toggle_btn)

	_race_card.add_child(_make_divider(Vector2(12.0, 34.0), 754.0))

	_race_summary_root = Control.new()
	_race_summary_root.name = "RaceSummaryContainer"
	_race_summary_root.position = Vector2(12.0, 42.0)
	_race_summary_root.custom_minimum_size = Vector2(754.0, 90.0)
	_race_summary_root.size = Vector2(754.0, 90.0)
	_race_summary_root.clip_contents = true
	_race_card.add_child(_race_summary_root)

	_race_summary_flow = HFlowContainer.new()
	_race_summary_flow.name = "RaceSummaryFlow"
	_race_summary_flow.position = Vector2.ZERO
	_race_summary_flow.custom_minimum_size = Vector2(754.0, 90.0)
	_race_summary_flow.size = Vector2(754.0, 90.0)
	_race_summary_flow.add_theme_constant_override("h_separation", 8)
	_race_summary_flow.add_theme_constant_override("v_separation", 6)
	_race_summary_root.add_child(_race_summary_flow)

	_race_summary_empty_lbl = _make_label(Vector2(0.0, 28.0), Vector2(754.0, 28.0), 13, UIPalette.TEXT_DISABLED)
	_race_summary_empty_lbl.name = "RaceSummaryEmptyLabel"
	_race_summary_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_race_summary_empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_race_summary_empty_lbl.visible = false
	_race_summary_root.add_child(_race_summary_empty_lbl)

	_race_grid_root = Control.new()
	_race_grid_root.name = "RaceGridContainerRoot"
	_race_grid_root.position = Vector2(12.0, 40.0)
	_race_grid_root.custom_minimum_size = Vector2(754.0, 94.0)
	_race_grid_root.size = Vector2(754.0, 94.0)
	_race_grid_root.clip_contents = true
	_race_grid_root.visible = false
	_race_card.add_child(_race_grid_root)

	_race_grid = GridContainer.new()
	_race_grid.name = "RaceGrid8x2"
	_race_grid.columns = 8
	_race_grid.position = Vector2.ZERO
	_race_grid.custom_minimum_size = Vector2(754.0, 94.0)
	_race_grid.size = Vector2(754.0, 94.0)
	_race_grid.add_theme_constant_override("h_separation", 6)
	_race_grid.add_theme_constant_override("v_separation", 6)
	_race_grid_root.add_child(_race_grid)

	_race_grid_cells.clear()
	for i: int in range(StatusViewModel.MONSTER_RACE_SPECS.size()):
		var cell_panel: Panel = Panel.new()
		cell_panel.name = "RaceCell_%d" % i
		cell_panel.custom_minimum_size = Vector2(89.0, 44.0)
		cell_panel.size = Vector2(89.0, 44.0)
		cell_panel.clip_contents = true
		cell_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_race_grid.add_child(cell_panel)

		var r_name: Label = _make_label(Vector2(3.0, 4.0), Vector2(83.0, 18.0), 12, UIPalette.TEXT_DISABLED)
		r_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell_panel.add_child(r_name)

		var r_val: Label = _make_label(Vector2(3.0, 22.0), Vector2(83.0, 18.0), 12, UIPalette.TEXT_DISABLED)
		r_val.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r_val.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell_panel.add_child(r_val)

		_race_grid_cells.append({
			"id": String(StatusViewModel.MONSTER_RACE_SPECS[i]["id"]),
			"panel": cell_panel,
			"name_lbl": r_name,
			"val_lbl": r_val,
		})


func _resolve_status_row_ids() -> Array[String]:
	var src_rows: Array = _get_status_entries()
	if not src_rows.is_empty():
		var ids: Array[String] = []
		for raw_item: Variant in src_rows:
			if raw_item is Dictionary:
				var sid: String = String((raw_item as Dictionary).get("id", "")).strip_edges()
				if not sid.is_empty():
					ids.append(sid)
		if not ids.is_empty():
			return ids
	return StatusSystem.DISPLAY_STATUS_IDS.duplicate()


func _rebuild_status_rows_if_needed() -> void:
	if not _layout_built:
		return
	var target_ids: Array[String] = _resolve_status_row_ids()
	if target_ids == _built_status_ids and not _status_rows.is_empty():
		return
	_rebuild_status_rows(target_ids)


func _rebuild_status_rows(status_ids: Array[String]) -> void:
	_clear_children(_status_rows_root)
	_status_rows.clear()
	_built_status_ids = status_ids.duplicate()

	var count: int = maxi(1, status_ids.size())
	var row_step: float = 24.0 if count <= 9 else floorf(216.0 / float(count))
	var row_h: float = minf(22.0, maxf(16.0, row_step - 2.0))
	var is_single: bool = (_display_mode == StatusDisplayMode.ITEM_SINGLE)

	for i: int in range(status_ids.size()):
		var st_id: String = status_ids[i]
		var row_y: float = float(i) * row_step

		var st_name: Label = _make_label(Vector2(12.0, row_y), Vector2(115.0, row_h), 13, UIPalette.TEXT_PRIMARY)
		st_name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_status_rows_root.add_child(st_name)

		if is_single:
			var inf_lbl: Label = _make_label(Vector2(130.0, row_y), Vector2(148.0, row_h), 13, UIPalette.TEXT_DISABLED)
			inf_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			inf_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_status_rows_root.add_child(inf_lbl)

			var res_lbl: Label = _make_label(Vector2(282.0, row_y), Vector2(89.0, row_h), 13, UIPalette.TEXT_DISABLED)
			res_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			res_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_status_rows_root.add_child(res_lbl)

			_status_rows.append({
				"id": st_id,
				"name_lbl": st_name,
				"inflict_lbl": inf_lbl,
				"main_lbl": inf_lbl,
				"sub_lbl": null,
				"resist_lbl": res_lbl,
			})
		else:
			var main_lbl: Label = _make_label(Vector2(130.0, row_y), Vector2(68.0, row_h), 13, UIPalette.TEXT_DISABLED)
			main_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			main_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_status_rows_root.add_child(main_lbl)

			var slash_lbl: Label = _make_label(Vector2(200.0, row_y), Vector2(12.0, row_h), 12, UIPalette.TEXT_DISABLED)
			slash_lbl.text = "/"
			slash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			slash_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_status_rows_root.add_child(slash_lbl)

			var sub_lbl: Label = _make_label(Vector2(212.0, row_y), Vector2(66.0, row_h), 13, UIPalette.TEXT_DISABLED)
			sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			sub_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_status_rows_root.add_child(sub_lbl)

			var res_lbl: Label = _make_label(Vector2(282.0, row_y), Vector2(89.0, row_h), 13, UIPalette.TEXT_DISABLED)
			res_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			res_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_status_rows_root.add_child(res_lbl)

			_status_rows.append({
				"id": st_id,
				"name_lbl": st_name,
				"inflict_lbl": main_lbl,
				"main_lbl": main_lbl,
				"sub_lbl": sub_lbl,
				"resist_lbl": res_lbl,
			})


## =========================================================
## 렌더링
## =========================================================

func _render_all() -> void:
	if not _layout_built:
		return
	_render_elements()
	_render_spell_resists()
	_render_statuses()
	_render_race_section()


func _render_elements() -> void:
	_elem_header_lbl.text = _tr("UI_STATUS_SEC_ELEMENTS")
	_elem_col_name_lbl.text = _tr("UI_STATUS_COL_ELEMENT")
	_elem_col_atk_lbl.text = _tr("UI_STATUS_COL_ATK")
	_elem_col_def_lbl.text = _tr("UI_STATUS_COL_DEF")

	var elems: Array = _affinity_data.get("elements", []) as Array
	for i: int in range(_elem_rows.size()):
		var row: Dictionary = _elem_rows[i]
		var entry: Dictionary = elems[i] as Dictionary if i < elems.size() and elems[i] is Dictionary else {}
		var name_key: String = String(entry.get("name_key", StatusViewModel.ELEMENT_SPECS[i]["name_key"]))
		var name_lbl: Label = row["name_lbl"] as Label
		var atk_lbl: Label = row["atk_lbl"] as Label
		var def_lbl: Label = row["def_lbl"] as Label
		name_lbl.text = _tr(name_key)

		if _is_masked:
			name_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
			atk_lbl.text = "?"
			atk_lbl.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
			def_lbl.text = "?"
			def_lbl.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
			continue

		var atk_pct: float = float(entry.get("atk_pct", entry.get("atk", 0.0)))
		var def_pct: float = float(entry.get("def_pct", entry.get("def", 0.0)))
		var atk_zero: bool = is_zero_approx(atk_pct)
		var def_zero: bool = is_zero_approx(def_pct)

		name_lbl.add_theme_color_override(
			"font_color",
			UIPalette.TEXT_MUTED if (atk_zero and def_zero) else UIPalette.TEXT_PRIMARY
		)
		atk_lbl.text = StatusViewModel.format_percent(atk_pct)
		atk_lbl.add_theme_color_override("font_color", _color_signed_value(atk_pct, UIPalette.ACCENT_ORANGE))

		def_lbl.text = StatusViewModel.format_percent(def_pct)
		def_lbl.add_theme_color_override("font_color", _color_signed_value(def_pct, UIPalette.STATUS_INFO))


func _render_spell_resists() -> void:
	_spell_res_header_lbl.text = _tr("UI_STATUS_SEC_SPELL_RESIST")
	_clear_children(_spell_res_grid)
	_spell_res_cell_refs.clear()

	var sp_res: Array = _affinity_data.get("spell_resists", []) as Array
	for item_raw: Variant in sp_res:
		if not (item_raw is Dictionary):
			continue
		var entry: Dictionary = item_raw as Dictionary
		var sc_id: String = String(entry.get("school_id", entry.get("id", "")))
		var res_pct: float = float(entry.get("resist_pct", entry.get("value", 0.0)))
		var is_zero: bool = is_zero_approx(res_pct)

		var cell: Panel = Panel.new()
		cell.name = "SpellResistCell_%s" % sc_id
		cell.custom_minimum_size = Vector2(174.0, 28.0)
		cell.size = Vector2(174.0, 28.0)
		cell.clip_contents = true
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_theme_stylebox_override(
			"panel",
			UIStyleKit.make_flat_accent_style(
				UIPalette.with_alpha(UIPalette.SURFACE_MAIN, 0.72),
				UIPalette.BORDER_DEFAULT,
				1
			)
		)
		_spell_res_grid.add_child(cell)

		var n_lbl: Label = _make_label(
			Vector2(8.0, 3.0),
			Vector2(108.0, 22.0),
			12,
			UIPalette.TEXT_MUTED if (_is_masked or is_zero) else UIPalette.TEXT_PRIMARY
		)
		n_lbl.text = _tr(String(entry.get("name_key", sc_id)))
		n_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.add_child(n_lbl)

		var v_col: Color = UIPalette.TEXT_DISABLED if _is_masked else _color_signed_value(res_pct, UIPalette.STATUS_TAG)
		var v_lbl: Label = _make_label(Vector2(118.0, 3.0), Vector2(48.0, 22.0), 12, v_col)
		v_lbl.text = "?" if _is_masked else StatusViewModel.format_percent(res_pct)
		v_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		v_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		cell.add_child(v_lbl)

		_spell_res_cell_refs.append({
			"school_id": sc_id,
			"name_lbl": n_lbl,
			"val_lbl": v_lbl,
			"is_muted": _is_masked or is_zero,
		})


func _render_statuses() -> void:
	_status_header_lbl.text = _tr("UI_STATUS_SEC_STATUS_MATRIX")
	_status_col_name_lbl.text = _tr("UI_STATUS_COL_AILMENT")
	_status_col_inflict_lbl.text = _tr(
		"UI_STATUS_COL_INFLICT_SINGLE"
		if _display_mode == StatusDisplayMode.ITEM_SINGLE
		else "UI_STATUS_COL_INFLICT"
	)
	_status_col_resist_lbl.text = _tr("UI_STATUS_COL_RESIST")

	var statuses: Array = _get_status_entries()
	var is_single: bool = (_display_mode == StatusDisplayMode.ITEM_SINGLE)

	for i: int in range(_status_rows.size()):
		var row: Dictionary = _status_rows[i]
		var entry: Dictionary = statuses[i] as Dictionary if i < statuses.size() and statuses[i] is Dictionary else {}
		var st_id: String = String(row.get("id", ""))
		var name_key: String = String(entry.get("name_key", StatusSystem.get_display_status_name_key(st_id)))
		var name_lbl: Label = row["name_lbl"] as Label
		var resist_lbl: Label = row["resist_lbl"] as Label
		name_lbl.text = _tr(name_key)

		if is_single:
			var inf_lbl: Label = row["inflict_lbl"] as Label
			if _is_masked:
				name_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
				inf_lbl.text = "?"
				inf_lbl.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
				resist_lbl.text = "?"
				resist_lbl.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
				continue

			var vals: Array = entry.get("values", []) as Array if entry.get("values", null) is Array else []
			var inf_pct: float = (
				float(vals[0]) if vals.size() >= 1
				else float(entry.get("inflict_pct", entry.get("main_pct", 0.0)))
			)
			var res_pct: float = (
				float(vals[1]) if vals.size() >= 2
				else float(entry.get("resist_pct", 0.0))
			)
			var inf_zero: bool = is_zero_approx(inf_pct)
			var res_zero: bool = is_zero_approx(res_pct)

			name_lbl.add_theme_color_override(
				"font_color",
				UIPalette.TEXT_MUTED if (inf_zero and res_zero) else UIPalette.TEXT_PRIMARY
			)
			inf_lbl.text = StatusViewModel.format_percent(inf_pct)
			inf_lbl.add_theme_color_override("font_color", _color_signed_value(inf_pct, UIPalette.STATUS_CURSE))
			resist_lbl.text = StatusViewModel.format_percent(res_pct)
			resist_lbl.add_theme_color_override("font_color", _color_signed_value(res_pct, UIPalette.STATUS_INFO))
		else:
			var main_lbl: Label = row["main_lbl"] as Label
			var sub_lbl: Label = row["sub_lbl"] as Label
			if _is_masked:
				name_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
				main_lbl.text = "?"
				main_lbl.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
				if sub_lbl != null:
					sub_lbl.text = "?"
					sub_lbl.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
				resist_lbl.text = "?"
				resist_lbl.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
				continue

			var vals: Array = entry.get("values", []) as Array if entry.get("values", null) is Array else []
			var main_pct: float = (
				float(entry.get("main_pct", float(vals[0]) if vals.size() >= 1 else 0.0))
			)
			var sub_pct: float = (
				float(entry.get("sub_pct", float(vals[1]) if vals.size() >= 3 else 0.0))
			)
			var res_pct: float = (
				float(entry.get("resist_pct", float(vals[2]) if vals.size() >= 3 else (float(vals[1]) if vals.size() == 2 else 0.0)))
			)
			var main_zero: bool = is_zero_approx(main_pct)
			var sub_zero: bool = is_zero_approx(sub_pct)
			var res_zero: bool = is_zero_approx(res_pct)

			name_lbl.add_theme_color_override(
				"font_color",
				UIPalette.TEXT_MUTED if (main_zero and sub_zero and res_zero) else UIPalette.TEXT_PRIMARY
			)
			main_lbl.text = StatusViewModel.format_percent(main_pct)
			main_lbl.add_theme_color_override("font_color", _color_signed_value(main_pct, UIPalette.STATUS_CURSE))
			if sub_lbl != null:
				sub_lbl.text = StatusViewModel.format_percent(sub_pct)
				sub_lbl.add_theme_color_override("font_color", _color_signed_value(sub_pct, UIPalette.STATUS_CURSE))
			resist_lbl.text = StatusViewModel.format_percent(res_pct)
			resist_lbl.add_theme_color_override("font_color", _color_signed_value(res_pct, UIPalette.STATUS_INFO))


func _render_race_section() -> void:
	if not _layout_built:
		return
	_race_header_lbl.text = _tr("UI_STATUS_SEC_RACE_ALL" if _race_expanded else "UI_STATUS_SEC_RACE_SUMMARY")
	_race_toggle_btn.text = _tr("UI_STATUS_RACE_TOGGLE_SUMMARY" if _race_expanded else "UI_STATUS_RACE_TOGGLE_ALL")
	_race_summary_root.visible = not _race_expanded
	_race_grid_root.visible = _race_expanded

	_clear_children(_race_summary_flow)
	_race_summary_pills.clear()

	if _is_masked:
		_race_summary_empty_lbl.text = "?"
		_race_summary_empty_lbl.visible = true
		_race_summary_flow.visible = false
	else:
		var active_races: Array[Dictionary] = StatusViewModel.get_active_race_multipliers(_affinity_data)
		_race_summary_empty_lbl.text = _tr("UI_STATUS_RACE_ALL_NORMAL")
		_race_summary_empty_lbl.visible = active_races.is_empty()
		_race_summary_flow.visible = not active_races.is_empty()

		var nullify_word: String = _tr("UI_STATUS_RACE_NULLIFY")
		for entry: Dictionary in active_races:
			var state: String = _resolve_race_state(entry)
			var race_name: String = _tr(String(entry.get("name_key", "")))
			var mult: float = float(entry.get("mult", 1.0))

			var pill_col: Color = UIPalette.STATUS_DANGER if state == "NULLIFY" else UIPalette.ACCENT_ORANGE
			var pill_text: String = (
				"✕ %s %s" % [race_name, nullify_word]
				if state == "NULLIFY"
				else "▲ %s ×%s" % [race_name, StatusViewModel.format_multiplier(mult)]
			)

			var pill_panel: Panel = Panel.new()
			pill_panel.name = "RacePill_%s" % String(entry.get("id", ""))
			pill_panel.custom_minimum_size = Vector2(144.0, 28.0)
			pill_panel.size = Vector2(144.0, 28.0)
			pill_panel.clip_contents = true
			pill_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
			pill_panel.add_theme_stylebox_override(
				"panel",
				UIStyleKit.make_flat_accent_style(UIPalette.with_alpha(pill_col, 0.16), pill_col, 1)
			)

			var p_lbl: Label = _make_label(Vector2(6.0, 4.0), Vector2(132.0, 20.0), 12, pill_col)
			p_lbl.text = pill_text
			p_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			p_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			pill_panel.add_child(p_lbl)

			_race_summary_flow.add_child(pill_panel)
			_race_summary_pills.append(pill_panel)

	# Expanded 8×2 수평 그리드
	var all_races: Array = _affinity_data.get("race_multipliers", []) as Array
	var nullify_word_grid: String = _tr("UI_STATUS_RACE_NULLIFY")
	for i: int in range(_race_grid_cells.size()):
		var cell: Dictionary = _race_grid_cells[i]
		var entry: Dictionary = all_races[i] as Dictionary if i < all_races.size() and all_races[i] is Dictionary else {}
		var c_panel: Panel = cell["panel"] as Panel
		var c_name: Label = cell["name_lbl"] as Label
		var c_val: Label = cell["val_lbl"] as Label

		var race_name: String = _tr(String(entry.get("name_key", StatusViewModel.MONSTER_RACE_SPECS[i]["name_key"])))
		c_name.text = race_name

		if _is_masked:
			c_panel.add_theme_stylebox_override(
				"panel",
				UIStyleKit.make_flat_accent_style(
					UIPalette.with_alpha(UIPalette.SURFACE_MAIN, 0.65),
					UIPalette.BORDER_DEFAULT,
					1
				)
			)
			c_name.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
			c_val.text = "?"
			c_val.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
			continue

		var state: String = _resolve_race_state(entry)
		var mult: float = float(entry.get("mult", 1.0))
		match state:
			"SLAYER":
				c_panel.add_theme_stylebox_override(
					"panel",
					UIStyleKit.make_flat_accent_style(
						UIPalette.with_alpha(UIPalette.ACCENT_ORANGE, 0.14),
						UIPalette.ACCENT_ORANGE,
						1
					)
				)
				c_name.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
				c_val.text = "▲ ×%s" % StatusViewModel.format_multiplier(mult)
				c_val.add_theme_color_override("font_color", UIPalette.ACCENT_ORANGE)
			"NULLIFY":
				c_panel.add_theme_stylebox_override(
					"panel",
					UIStyleKit.make_flat_accent_style(
						UIPalette.with_alpha(UIPalette.STATUS_DANGER, 0.14),
						UIPalette.STATUS_DANGER,
						1
					)
				)
				c_name.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
				c_val.text = "✕ %s" % nullify_word_grid
				c_val.add_theme_color_override("font_color", UIPalette.STATUS_DANGER)
			_:
				c_panel.add_theme_stylebox_override(
					"panel",
					UIStyleKit.make_flat_accent_style(
						UIPalette.with_alpha(UIPalette.SURFACE_MAIN, 0.65),
						UIPalette.BORDER_DEFAULT,
						1
					)
				)
				c_name.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
				c_val.text = "×1.0"
				c_val.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)


## =========================================================
## 내부 유틸리티
## =========================================================

func _get_status_entries() -> Array:
	if _affinity_data.has("status_rows") and _affinity_data["status_rows"] is Array:
		return _affinity_data["status_rows"] as Array
	if _affinity_data.has("statuses") and _affinity_data["statuses"] is Array:
		return _affinity_data["statuses"] as Array
	return []


func _resolve_race_state(entry: Dictionary) -> String:
	if entry.has("state"):
		return String(entry["state"])
	var mult: float = float(entry.get("mult", 1.0))
	if mult <= 0.0 or mult < 1.0 - 0.001:
		return "NULLIFY"
	if mult > 1.0 + 0.001:
		return "SLAYER"
	return "NORMAL"


func _color_signed_value(val: float, positive_color: Color) -> Color:
	if is_zero_approx(val):
		return UIPalette.TEXT_DISABLED
	if val < 0.0:
		return UIPalette.STATUS_DANGER
	return positive_color


func _on_locale_changed(_new_locale: String) -> void:
	_render_all()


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


func _make_subcard(node_name: String, pos: Vector2, sz: Vector2) -> Panel:
	var p: Panel = Panel.new()
	p.name = node_name
	p.position = pos
	p.custom_minimum_size = sz
	p.size = sz
	p.clip_contents = true
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	p.add_theme_stylebox_override(
		"panel",
		UIStyleKit.get_panel_style("panel_box_sub", "", asset_registry, style_kit)
	)
	return p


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


func _make_divider(pos: Vector2, width: float) -> ColorRect:
	var div: ColorRect = ColorRect.new()
	div.position = pos
	div.custom_minimum_size = Vector2(width, 1.0)
	div.size = Vector2(width, 1.0)
	div.color = UIPalette.BORDER_STRONG
	div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return div


func _clear_children(container: Node) -> void:
	if container == null:
		return
	var children: Array[Node] = container.get_children()
	for c: Node in children:
		container.remove_child(c)
		c.queue_free()
