class_name SpellDetailPanelUI
extends Panel

## SPEC-19: TownUI(거점)와 CampUI(캠프)가 100% 공유하는 스펠 상세·사용 패널 (스크롤바 0개).
## - 고정 기하: position = (242, 66), size = (810, 490), alpha = 0.91 (StandingPortraitUI 투과, PartyBarUI 유지)
## - 상단 spell-tier-stocks (172px): MAX 4 계통 고정, 심플 잔여 횟수만 표기("4 / 2 / 0 / 0 / 0 / 0 / 0"), 포커스 골드 프레임(#D0A215/#3A2D04)
## - 하단 좌측 spell-tier-list (300×238): MAX 4 고정 슬롯, 순수 주문명만 표기, 활성/비활성 음영 구분(비활성도 포커스 열람 가능)
## - 하단 우측 주문 상세 설명 (466×238): 분리된 별도 panel_box_sub, 컨텍스트 태그 + SpellDetailViewModel.format_spell_description()
## - 3단계 포커스 상태 머신: TIER_SELECT -> SPELL_SELECT -> TARGET_SELECT

enum Context {
	TOWN = 0,
	CAMP = 1,
}

enum SubState {
	TIER_SELECT = 0,
	SPELL_SELECT = 1,
	TARGET_SELECT = 2,
}

signal sub_state_changed(new_state: int)
signal party_switch_requested(delta: int)
signal target_cursor_changed(target_slot_idx: int)
signal spell_cast_completed(result: Dictionary, caster: CharacterData, targets: Array[CharacterData])
signal closed()

const PANEL_POS: Vector2 = Vector2(242.0, 66.0)
const PANEL_SIZE: Vector2 = Vector2(810.0, 490.0)
const PANEL_BG_ALPHA: float = 0.91
const FOCUS_GOLD_BG: Color = Color(0.227, 0.176, 0.016, 0.90) # #3A2D04

var asset_registry: AssetRegistry = null
var style_kit: UIStyleKit = null

var _context: int = Context.TOWN
var _sub_state: int = SubState.TIER_SELECT
var _caster: CharacterData = null
var _data_db: DataDB = null
var _spell_system: SpellSystem = SpellSystem.new()
var _party_slots: Array[CharacterData] = []
var _snapshot: Dictionary = {}

var _selected_school_idx: int = 0
var _selected_tier_idx: int = 0   # 0..6 -> Tier 1..7
var _selected_spell_idx: int = 0  # 0..3
var _selected_target_slot: int = 0
var _layout_built: bool = false

# 헤더 바 (44px)
var _header_root: Control
var _title_lbl: Label
var _ctx_badge_panel: Panel
var _ctx_badge_lbl: Label

# 상단: spell-tier-stocks (778 × 172, MAX 4 계통 고정)
var _stocks_card: Panel
var _school_rows: Array[Dictionary] = [] # [{root, badge_panel, badge_lbl, tier_cells: [{panel, lbl}], slashes}]

# 하단 좌측: spell-tier-list (300 × 238, MAX 4 슬롯 고정)
var _list_card: Panel
var _spell_slot_rows: Array[Dictionary] = [] # [{panel, lbl}]
var _list_empty_lbl: Label

# 하단 우측: 주문 상세 설명 별도 패널 (466 × 238)
var _desc_card: Panel
var _desc_name_lbl: Label
var _desc_tag_panel: Panel
var _desc_tag_lbl: Label
var _desc_div: ColorRect
var _desc_body_lbl: Label
var _desc_empty_lbl: Label


func _ready() -> void:
	position = PANEL_POS
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_layout()
	_apply_panel_styles()
	var loc: Node = _get_loc_mgr()
	if loc != null and loc.has_signal("locale_changed") and not loc.is_connected("locale_changed", _on_locale_changed):
		loc.connect("locale_changed", _on_locale_changed)
	if not _snapshot.is_empty():
		_render_all()


func setup(
	context_mode: int = Context.TOWN,
	asset_registry_ref: AssetRegistry = null,
	style_kit_ref: UIStyleKit = null
) -> void:
	_context = context_mode
	asset_registry = asset_registry_ref
	if style_kit_ref != null:
		style_kit = style_kit_ref
	_ensure_layout()
	_apply_panel_styles()
	if not _snapshot.is_empty():
		_render_all()


func set_context(context_mode: int) -> void:
	_context = context_mode
	_rebuild_snapshot()
	_render_all()


func get_context() -> int:
	return _context


func get_context_string() -> String:
	return "camp" if _context == Context.CAMP else "town"


func get_sub_state() -> int:
	return _sub_state


func get_selected_school_index() -> int:
	return _selected_school_idx


func get_selected_tier_index() -> int:
	return _selected_tier_idx


func get_selected_spell_index() -> int:
	return _selected_spell_idx


func get_selected_target_slot() -> int:
	return _selected_target_slot


func get_snapshot() -> Dictionary:
	return _snapshot.duplicate(true)


## 캐릭터·파티·DB를 바인딩해 스펠 화면을 초기화/갱신한다.
func set_character(
	caster: CharacterData,
	data_db: DataDB,
	party_slots: Array = [],
	spell_sys: SpellSystem = null,
	reset_cursor: bool = true
) -> void:
	_ensure_layout()
	_caster = caster
	_data_db = data_db
	_party_slots.clear()
	for slot_raw: Variant in party_slots:
		_party_slots.append(slot_raw as CharacterData if slot_raw is CharacterData else null)
	if spell_sys != null:
		_spell_system = spell_sys
	if reset_cursor:
		_sub_state = SubState.TIER_SELECT
		_selected_school_idx = 0
		_selected_tier_idx = 0
		_selected_spell_idx = 0
	_rebuild_snapshot()
	if reset_cursor:
		_auto_focus_first_active_school_tier()
	_clamp_cursors()
	_render_all()
	if reset_cursor:
		sub_state_changed.emit(_sub_state)


func refresh_data() -> void:
	_rebuild_snapshot()
	_clamp_cursors()
	_render_all()


## 3단계 포커스 상태 머신 키 처리 (TIER_SELECT -> SPELL_SELECT -> TARGET_SELECT).
func handle_key_code(code: int) -> bool:
	match _sub_state:
		SubState.TIER_SELECT:
			return _handle_tier_select_key(code)
		SubState.SPELL_SELECT:
			return _handle_spell_select_key(code)
		SubState.TARGET_SELECT:
			return _handle_target_select_key(code)
	return false


## TARGET_SELECT 중 PartyBarUI 마우스 호버/클릭 대상 선택 및 시전 확정 지원.
func select_target_slot(slot_idx: int, confirm_cast: bool = false) -> bool:
	if _sub_state != SubState.TARGET_SELECT:
		return false
	var tgt: CharacterData = _get_party_slot_member(slot_idx)
	if tgt == null:
		return false
	if _selected_target_slot != slot_idx:
		_selected_target_slot = slot_idx
		target_cursor_changed.emit(_selected_target_slot)
	if confirm_cast:
		var sel_sp: Dictionary = _get_focused_spell()
		if not sel_sp.is_empty():
			_execute_cast_on_targets(sel_sp, [tgt] as Array[CharacterData])
		_set_sub_state(SubState.SPELL_SELECT)
	return true


func get_visible_text() -> String:
	_ensure_layout()
	var parts: PackedStringArray = PackedStringArray()
	_collect_visible_texts(_header_root, parts)
	var schools: Array = _snapshot.get("schools", []) as Array
	for i: int in range(mini(schools.size(), _school_rows.size())):
		var row: Dictionary = _school_rows[i]
		if not (row["root"] as Control).visible:
			continue
		var sc_name: String = (row["badge_lbl"] as Label).text.strip_edges()
		var tier_nums: PackedStringArray = PackedStringArray()
		for cell: Dictionary in (row["tier_cells"] as Array):
			tier_nums.append((cell["lbl"] as Label).text.strip_edges())
		parts.append("%s %s" % [sc_name, " / ".join(tier_nums)])
	_collect_visible_texts(_list_card, parts)
	_collect_visible_texts(_desc_card, parts)
	return "\n".join(parts)


func get_stocks_card() -> Panel:
	_ensure_layout()
	return _stocks_card


func get_list_card() -> Panel:
	_ensure_layout()
	return _list_card


func get_desc_card() -> Panel:
	_ensure_layout()
	return _desc_card


func get_school_rows() -> Array[Dictionary]:
	_ensure_layout()
	return _school_rows


func get_spell_slot_rows() -> Array[Dictionary]:
	_ensure_layout()
	return _spell_slot_rows


func get_description_text() -> String:
	_ensure_layout()
	return _desc_body_lbl.text if (_desc_body_lbl != null and _desc_body_lbl.visible) else ""


func get_description_tag_text() -> String:
	_ensure_layout()
	return _desc_tag_lbl.text if (_desc_tag_panel != null and _desc_tag_panel.visible) else ""


func get_layout_metrics() -> Dictionary:
	_ensure_layout()
	return {
		"position": position,
		"size": size,
		"header_size": _header_root.size,
		"stocks_size": _stocks_card.size,
		"list_size": _list_card.size,
		"desc_size": _desc_card.size,
	}


## =========================================================
## 레이아웃 구축 (810 × 490 고정, alpha = 0.91, 스크롤바 0개)
## =========================================================

func _ensure_layout() -> void:
	if _layout_built:
		return
	_layout_built = true
	position = PANEL_POS
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	clip_contents = true

	# 1. 헤더 바 (778 × 44)
	_header_root = Control.new()
	_header_root.name = "SpellHeaderBar"
	_header_root.position = Vector2(16.0, 8.0)
	_header_root.custom_minimum_size = Vector2(778.0, 44.0)
	_header_root.size = Vector2(778.0, 44.0)
	_header_root.clip_contents = true
	add_child(_header_root)

	_title_lbl = _make_label(Vector2(0.0, 6.0), Vector2(648.0, 32.0), 18, UIPalette.ACCENT_GOLD)
	_title_lbl.name = "SpellHeaderTitle"
	_title_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_header_root.add_child(_title_lbl)

	_ctx_badge_panel = Panel.new()
	_ctx_badge_panel.name = "ContextBadge"
	_ctx_badge_panel.position = Vector2(666.0, 9.0)
	_ctx_badge_panel.custom_minimum_size = Vector2(112.0, 26.0)
	_ctx_badge_panel.size = Vector2(112.0, 26.0)
	_ctx_badge_panel.clip_contents = true
	_ctx_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ctx_badge_panel.add_theme_stylebox_override(
		"panel",
		UIStyleKit.make_flat_accent_style(
			UIPalette.with_alpha(UIPalette.SURFACE_SUB, 0.90),
			UIPalette.BORDER_STRONG,
			1
		)
	)
	_header_root.add_child(_ctx_badge_panel)

	_ctx_badge_lbl = _make_label(Vector2(6.0, 0.0), Vector2(100.0, 26.0), 12, UIPalette.TEXT_MUTED)
	_ctx_badge_lbl.name = "ContextBadgeLabel"
	_ctx_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ctx_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ctx_badge_panel.add_child(_ctx_badge_lbl)

	add_child(_make_divider(Vector2(16.0, 53.0), 778.0))

	# 2. 상단: spell-tier-stocks (778 × 172 고정, MAX 4 계통 × 38px)
	_stocks_card = _make_subcard("SpellTierStocksCard", Vector2(16.0, 58.0), Vector2(778.0, 172.0))
	add_child(_stocks_card)

	_school_rows.clear()
	for r: int in range(SpellDetailViewModel.MAX_SPELL_SCHOOLS):
		var row_root: Control = Control.new()
		row_root.name = "SchoolRow_%d" % r
		row_root.position = Vector2(12.0, 10.0 + float(r) * 38.0)
		row_root.custom_minimum_size = Vector2(754.0, 34.0)
		row_root.size = Vector2(754.0, 34.0)
		row_root.clip_contents = true
		row_root.mouse_filter = Control.MOUSE_FILTER_PASS
		_stocks_card.add_child(row_root)

		var badge_panel: Panel = Panel.new()
		badge_panel.name = "SchoolBadge"
		badge_panel.position = Vector2(0.0, 2.0)
		badge_panel.custom_minimum_size = Vector2(140.0, 30.0)
		badge_panel.size = Vector2(140.0, 30.0)
		badge_panel.clip_contents = true
		badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_root.add_child(badge_panel)

		var badge_lbl: Label = _make_label(Vector2(8.0, 0.0), Vector2(124.0, 30.0), 14, UIPalette.TEXT_PRIMARY)
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_panel.add_child(badge_lbl)

		var tier_cells: Array[Dictionary] = []
		var slashes: Array[Label] = []
		for t: int in range(SpellDetailViewModel.MAX_SPELL_TIERS):
			var cell_x: float = 158.0 + float(t) * 85.0
			var cell_panel: Panel = Panel.new()
			cell_panel.name = "TierCell_%d_%d" % [r, t]
			cell_panel.position = Vector2(cell_x, 2.0)
			cell_panel.custom_minimum_size = Vector2(64.0, 30.0)
			cell_panel.size = Vector2(64.0, 30.0)
			cell_panel.clip_contents = true
			cell_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
			row_root.add_child(cell_panel)

			var cell_lbl: Label = _make_label(Vector2(2.0, 0.0), Vector2(60.0, 30.0), 16, UIPalette.TEXT_DISABLED)
			cell_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cell_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cell_panel.add_child(cell_lbl)

			tier_cells.append({
				"panel": cell_panel,
				"lbl": cell_lbl,
			})

			if t < SpellDetailViewModel.MAX_SPELL_TIERS - 1:
				var slash_lbl: Label = _make_label(Vector2(cell_x + 65.0, 2.0), Vector2(18.0, 30.0), 14, UIPalette.TEXT_DISABLED)
				slash_lbl.text = "/"
				slash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				slash_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				row_root.add_child(slash_lbl)
				slashes.append(slash_lbl)

		_school_rows.append({
			"root": row_root,
			"badge_panel": badge_panel,
			"badge_lbl": badge_lbl,
			"tier_cells": tier_cells,
			"slashes": slashes,
		})

	# 3. 하단 좌측: spell-tier-list (300 × 238 고정, MAX 4 슬롯, 스크롤바 0개)
	_list_card = _make_subcard("SpellTierListCard", Vector2(16.0, 238.0), Vector2(300.0, 238.0))
	add_child(_list_card)

	_spell_slot_rows.clear()
	for s: int in range(SpellDetailViewModel.MAX_SPELLS_PER_TIER):
		var sp_panel: Panel = Panel.new()
		sp_panel.name = "SpellSlot_%d" % s
		sp_panel.position = Vector2(12.0, 14.0 + float(s) * 54.0)
		sp_panel.custom_minimum_size = Vector2(276.0, 48.0)
		sp_panel.size = Vector2(276.0, 48.0)
		sp_panel.clip_contents = true
		sp_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_list_card.add_child(sp_panel)

		var sp_lbl: Label = _make_label(Vector2(12.0, 8.0), Vector2(252.0, 32.0), 15, UIPalette.TEXT_PRIMARY)
		sp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		sp_panel.add_child(sp_lbl)

		_spell_slot_rows.append({
			"panel": sp_panel,
			"lbl": sp_lbl,
		})

	_list_empty_lbl = _make_label(Vector2(14.0, 102.0), Vector2(272.0, 34.0), 14, UIPalette.TEXT_DISABLED)
	_list_empty_lbl.name = "SpellListEmptyLabel"
	_list_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_list_empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_list_empty_lbl.visible = false
	_list_card.add_child(_list_empty_lbl)

	# 4. 하단 우측: 주문 상세 설명 별도 패널 (466 × 238 고정, 스크롤바 0개)
	_desc_card = _make_subcard("SpellDescriptionCard", Vector2(328.0, 238.0), Vector2(466.0, 238.0))
	add_child(_desc_card)

	_desc_name_lbl = _make_label(Vector2(14.0, 12.0), Vector2(316.0, 26.0), 16, UIPalette.ACCENT_GOLD)
	_desc_name_lbl.name = "DescSpellNameLabel"
	_desc_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_desc_card.add_child(_desc_name_lbl)

	_desc_tag_panel = Panel.new()
	_desc_tag_panel.name = "DescContextTagBadge"
	_desc_tag_panel.position = Vector2(336.0, 14.0)
	_desc_tag_panel.custom_minimum_size = Vector2(116.0, 22.0)
	_desc_tag_panel.size = Vector2(116.0, 22.0)
	_desc_tag_panel.clip_contents = true
	_desc_tag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_card.add_child(_desc_tag_panel)

	_desc_tag_lbl = _make_label(Vector2(4.0, 0.0), Vector2(108.0, 22.0), 11, UIPalette.STATUS_SUCCESS)
	_desc_tag_lbl.name = "DescContextTagLabel"
	_desc_tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_tag_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_desc_tag_panel.add_child(_desc_tag_lbl)

	_desc_div = _make_divider(Vector2(14.0, 46.0), 438.0)
	_desc_card.add_child(_desc_div)

	_desc_body_lbl = Label.new()
	_desc_body_lbl.name = "DescBodyLabel"
	_desc_body_lbl.position = Vector2(14.0, 56.0)
	_desc_body_lbl.custom_minimum_size = Vector2(438.0, 168.0)
	_desc_body_lbl.size = Vector2(438.0, 168.0)
	_desc_body_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_desc_body_lbl.max_lines_visible = 7
	_desc_body_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_desc_body_lbl.clip_contents = true
	_desc_body_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_desc_body_lbl.add_theme_font_size_override("font_size", 14)
	_desc_body_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
	_desc_card.add_child(_desc_body_lbl)

	_desc_empty_lbl = _make_label(Vector2(14.0, 102.0), Vector2(438.0, 34.0), 14, UIPalette.TEXT_DISABLED)
	_desc_empty_lbl.name = "DescEmptyLabel"
	_desc_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_desc_empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_desc_empty_lbl.visible = false
	_desc_card.add_child(_desc_empty_lbl)


func _apply_panel_styles() -> void:
	if not _layout_built:
		return
	var outer_sb: StyleBox = UIStyleKit.get_panel_style(
		"panel_box",
		"",
		asset_registry,
		style_kit,
		Vector4(-1.0, -1.0, -1.0, -1.0),
		Color(1.0, 1.0, 1.0, PANEL_BG_ALPHA)
	)
	if outer_sb is StyleBoxFlat:
		(outer_sb as StyleBoxFlat).bg_color = UIPalette.with_alpha(UIPalette.SURFACE_MAIN, PANEL_BG_ALPHA)
	add_theme_stylebox_override("panel", outer_sb)

	for sp: Panel in [_stocks_card, _list_card, _desc_card]:
		if sp != null:
			sp.add_theme_stylebox_override(
				"panel",
				UIStyleKit.get_panel_style("panel_box_sub", "", asset_registry, style_kit)
			)


## =========================================================
## 입력 처리 (3단계 포커스 상태 머신)
## =========================================================

func _handle_tier_select_key(code: int) -> bool:
	var schools: Array = _snapshot.get("schools", []) as Array
	var sc_count: int = schools.size()
	match code:
		KEY_W, KEY_UP:
			if sc_count > 0:
				_selected_school_idx = posmod(_selected_school_idx - 1, sc_count)
				_selected_spell_idx = 0
				_render_all()
			return true
		KEY_S, KEY_DOWN:
			if sc_count > 0:
				_selected_school_idx = posmod(_selected_school_idx + 1, sc_count)
				_selected_spell_idx = 0
				_render_all()
			return true
		KEY_A, KEY_LEFT:
			_selected_tier_idx = posmod(_selected_tier_idx - 1, SpellDetailViewModel.MAX_SPELL_TIERS)
			_selected_spell_idx = 0
			_render_all()
			return true
		KEY_D, KEY_RIGHT:
			_selected_tier_idx = posmod(_selected_tier_idx + 1, SpellDetailViewModel.MAX_SPELL_TIERS)
			_selected_spell_idx = 0
			_render_all()
			return true
		KEY_Q:
			party_switch_requested.emit(-1)
			return true
		KEY_E:
			party_switch_requested.emit(1)
			return true
		KEY_ENTER, KEY_KP_ENTER:
			var tier_list: Array = _get_current_tier_spells()
			if not tier_list.is_empty():
				_selected_spell_idx = 0
				_set_sub_state(SubState.SPELL_SELECT)
			return true
		KEY_SPACE, KEY_ESCAPE:
			closed.emit()
			return true
	return false


func _handle_spell_select_key(code: int) -> bool:
	var tier_list: Array = _get_current_tier_spells()
	match code:
		KEY_W, KEY_UP:
			if not tier_list.is_empty():
				_selected_spell_idx = posmod(_selected_spell_idx - 1, tier_list.size())
				_render_list_and_description()
			return true
		KEY_S, KEY_DOWN:
			if not tier_list.is_empty():
				_selected_spell_idx = posmod(_selected_spell_idx + 1, tier_list.size())
				_render_list_and_description()
			return true
		KEY_ENTER, KEY_KP_ENTER:
			var sel_sp: Dictionary = _get_focused_spell()
			if not sel_sp.is_empty() and bool(sel_sp.get("can_cast", false)):
				if bool(sel_sp.get("requires_target_select", false)):
					_selected_target_slot = _pick_default_target_slot(String(sel_sp.get("effect_type", "")))
					_set_sub_state(SubState.TARGET_SELECT)
					target_cursor_changed.emit(_selected_target_slot)
				else:
					_execute_cast_on_targets(sel_sp, _collect_non_null_party_members())
			return true
		KEY_SPACE, KEY_ESCAPE:
			_set_sub_state(SubState.TIER_SELECT)
			return true
		KEY_Q, KEY_E:
			# SPELL_SELECT에서는 Q/E 파티원 전환 잠금 (SPEC-19 Section 6.1)
			return true
	return false


func _handle_target_select_key(code: int) -> bool:
	match code:
		KEY_A, KEY_LEFT:
			_move_target_cursor(-1)
			return true
		KEY_D, KEY_RIGHT:
			_move_target_cursor(1)
			return true
		KEY_ENTER, KEY_KP_ENTER:
			var sel_sp: Dictionary = _get_focused_spell()
			var tgt: CharacterData = _get_party_slot_member(_selected_target_slot)
			if not sel_sp.is_empty() and tgt != null:
				_execute_cast_on_targets(sel_sp, [tgt] as Array[CharacterData])
			_set_sub_state(SubState.SPELL_SELECT)
			return true
		KEY_SPACE, KEY_ESCAPE:
			_set_sub_state(SubState.SPELL_SELECT)
			return true
		KEY_Q, KEY_E:
			return true
	return false


func _set_sub_state(new_state: int) -> void:
	var changed: bool = (_sub_state != new_state)
	_sub_state = new_state
	_render_all()
	if changed:
		sub_state_changed.emit(_sub_state)


func _execute_cast_on_targets(spell_entry: Dictionary, targets: Array[CharacterData]) -> void:
	var sp_id: String = String(spell_entry.get("id", ""))
	if _caster == null or _data_db == null or sp_id.is_empty():
		return
	var res: Dictionary = _spell_system.cast_out_of_combat(
		_caster,
		targets,
		sp_id,
		_data_db,
		get_context_string()
	)
	_rebuild_snapshot()
	_clamp_cursors()
	_render_all()
	spell_cast_completed.emit(res, _caster, targets)


func _move_target_cursor(delta: int) -> void:
	var occupied: Array[int] = _get_occupied_slot_indices()
	if occupied.is_empty():
		return
	var pos: int = occupied.find(_selected_target_slot)
	if pos < 0:
		_selected_target_slot = occupied[0]
	else:
		_selected_target_slot = occupied[posmod(pos + delta, occupied.size())]
	target_cursor_changed.emit(_selected_target_slot)


func _pick_default_target_slot(effect_type: String) -> int:
	var occupied: Array[int] = _get_occupied_slot_indices()
	if occupied.is_empty():
		return 0
	if effect_type == "revive":
		for idx: int in occupied:
			var ch: CharacterData = _party_slots[idx]
			if ch != null and not ch.is_alive():
				return idx
	elif effect_type == "hp_heal":
		var best_idx: int = -1
		var lowest_ratio: float = 2.0
		for idx: int in occupied:
			var ch: CharacterData = _party_slots[idx]
			if ch != null and ch.is_alive() and ch.chp < ch.mhp:
				var ratio: float = float(ch.chp) / float(maxi(1, ch.mhp))
				if ratio < lowest_ratio:
					lowest_ratio = ratio
					best_idx = idx
		if best_idx >= 0:
			return best_idx
	return occupied[0]


func _get_occupied_slot_indices() -> Array[int]:
	var res: Array[int] = []
	for i: int in range(_party_slots.size()):
		if _party_slots[i] != null:
			res.append(i)
	return res


func _get_party_slot_member(slot_idx: int) -> CharacterData:
	if slot_idx < 0 or slot_idx >= _party_slots.size():
		return null
	return _party_slots[slot_idx]


func _collect_non_null_party_members() -> Array[CharacterData]:
	var res: Array[CharacterData] = []
	for ch: CharacterData in _party_slots:
		if ch != null:
			res.append(ch)
	return res


## =========================================================
## 렌더링
## =========================================================

func _rebuild_snapshot() -> void:
	_snapshot = SpellDetailViewModel.build(_caster, _data_db, get_context_string(), _spell_system)


func _auto_focus_first_active_school_tier() -> void:
	var schools: Array = _snapshot.get("schools", []) as Array
	for sc_i: int in range(schools.size()):
		var sc: Dictionary = schools[sc_i] as Dictionary
		var t_spells: Array = sc.get("tier_spells", []) as Array
		for t_i: int in range(mini(t_spells.size(), SpellDetailViewModel.MAX_SPELL_TIERS)):
			var sp_list: Array = t_spells[t_i] as Array
			if not sp_list.is_empty():
				_selected_school_idx = sc_i
				_selected_tier_idx = t_i
				_selected_spell_idx = 0
				return


func _clamp_cursors() -> void:
	var schools: Array = _snapshot.get("schools", []) as Array
	if schools.is_empty():
		_selected_school_idx = 0
	else:
		_selected_school_idx = clampi(_selected_school_idx, 0, schools.size() - 1)
	_selected_tier_idx = clampi(_selected_tier_idx, 0, SpellDetailViewModel.MAX_SPELL_TIERS - 1)
	var tier_list: Array = _get_current_tier_spells()
	if tier_list.is_empty():
		_selected_spell_idx = 0
	else:
		_selected_spell_idx = clampi(_selected_spell_idx, 0, tier_list.size() - 1)


func _get_current_tier_spells() -> Array:
	var schools: Array = _snapshot.get("schools", []) as Array
	if _selected_school_idx < 0 or _selected_school_idx >= schools.size():
		return []
	var sc: Dictionary = schools[_selected_school_idx] as Dictionary
	var tier_spells: Array = sc.get("tier_spells", []) as Array
	if _selected_tier_idx < 0 or _selected_tier_idx >= tier_spells.size():
		return []
	var raw_list: Variant = tier_spells[_selected_tier_idx]
	return raw_list as Array if raw_list is Array else []


func _get_focused_spell() -> Dictionary:
	var tier_list: Array = _get_current_tier_spells()
	if tier_list.is_empty():
		return {}
	var idx: int = clampi(_selected_spell_idx, 0, tier_list.size() - 1)
	var raw: Variant = tier_list[idx]
	return raw as Dictionary if raw is Dictionary else {}


func _render_all() -> void:
	if not _layout_built:
		return
	_render_header()
	_render_stocks_matrix()
	_render_list_and_description()


func _render_header() -> void:
	var cname: String = String(_snapshot.get("caster_name", ""))
	_title_lbl.text = _tr("UI_SPELL_HEADER_TITLE", {"name": cname})
	_ctx_badge_lbl.text = _tr("UI_SPELL_CTX_CAMP" if _context == Context.CAMP else "UI_SPELL_CTX_TOWN")


func _render_stocks_matrix() -> void:
	var schools: Array = _snapshot.get("schools", []) as Array
	for r: int in range(_school_rows.size()):
		var row: Dictionary = _school_rows[r]
		var row_root: Control = row["root"] as Control
		if r >= schools.size():
			row_root.visible = false
			continue
		row_root.visible = true
		var sc: Dictionary = schools[r] as Dictionary
		var has_any: bool = bool(sc.get("has_any", false))
		var is_row_focus: bool = (r == _selected_school_idx)

		var badge_panel: Panel = row["badge_panel"] as Panel
		var badge_lbl: Label = row["badge_lbl"] as Label
		badge_lbl.text = _tr(String(sc.get("name_key", sc.get("school_id", ""))))
		badge_lbl.add_theme_color_override(
			"font_color",
			UIPalette.ACCENT_GOLD if is_row_focus else (UIPalette.TEXT_PRIMARY if has_any else UIPalette.TEXT_DISABLED)
		)
		badge_panel.add_theme_stylebox_override(
			"panel",
			UIStyleKit.make_flat_accent_style(
				FOCUS_GOLD_BG if is_row_focus else UIPalette.with_alpha(UIPalette.SURFACE_MAIN, 0.85),
				UIPalette.ACCENT_GOLD if is_row_focus else UIPalette.BORDER_DEFAULT,
				1
			)
		)

		var tiers: Array = sc.get("tiers", []) as Array
		var tier_cells: Array = row["tier_cells"] as Array
		for t: int in range(tier_cells.size()):
			var cell: Dictionary = tier_cells[t] as Dictionary
			var c_panel: Panel = cell["panel"] as Panel
			var c_lbl: Label = cell["lbl"] as Label
			var rem: int = maxi(0, int(tiers[t])) if t < tiers.size() else 0
			var is_cell_focus: bool = is_row_focus and (t == _selected_tier_idx)
			c_lbl.text = str(rem)

			if is_cell_focus:
				var border_w: int = 2 if _sub_state == SubState.TIER_SELECT else 1
				c_panel.add_theme_stylebox_override(
					"panel",
					UIStyleKit.make_flat_accent_style(FOCUS_GOLD_BG, UIPalette.ACCENT_GOLD, border_w)
				)
				c_lbl.add_theme_color_override(
					"font_color",
					UIPalette.ACCENT_GOLD if rem > 0 else UIPalette.TEXT_MUTED
				)
			else:
				c_panel.add_theme_stylebox_override(
					"panel",
					UIStyleKit.make_flat_accent_style(Color(0.0, 0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0, 0.0), 0)
				)
				c_lbl.add_theme_color_override(
					"font_color",
					UIPalette.TEXT_PRIMARY if rem > 0 else UIPalette.TEXT_DISABLED
				)


func _render_list_and_description() -> void:
	var tier_list: Array = _get_current_tier_spells()
	var is_empty: bool = tier_list.is_empty()
	var in_list_focus: bool = (_sub_state == SubState.SPELL_SELECT or _sub_state == SubState.TARGET_SELECT)

	_list_empty_lbl.text = _tr("UI_SPELL_TIER_EMPTY")
	_list_empty_lbl.visible = is_empty

	for i: int in range(_spell_slot_rows.size()):
		var row: Dictionary = _spell_slot_rows[i]
		var sp_panel: Panel = row["panel"] as Panel
		var sp_lbl: Label = row["lbl"] as Label
		if i >= tier_list.size():
			sp_panel.visible = false
			continue
		sp_panel.visible = true
		var sp: Dictionary = tier_list[i] as Dictionary
		var can_cast: bool = bool(sp.get("can_cast", false))
		var is_sel: bool = in_list_focus and (i == _selected_spell_idx)
		var pure_name: String = _tr(String(sp.get("name_key", sp.get("id", ""))))
		sp_lbl.text = (MenuStyleHelper.ARROW_PREFIX if is_sel else MenuStyleHelper.IDLE_PREFIX) + pure_name

		if is_sel:
			if can_cast:
				sp_panel.add_theme_stylebox_override(
					"panel",
					UIStyleKit.make_flat_accent_style(FOCUS_GOLD_BG, UIPalette.ACCENT_GOLD, 2)
				)
				sp_lbl.add_theme_color_override("font_color", UIPalette.ACCENT_GOLD)
			else:
				sp_panel.add_theme_stylebox_override(
					"panel",
					UIStyleKit.make_flat_accent_style(UIPalette.SURFACE_SUB, UIPalette.BORDER_STRONG, 2)
				)
				sp_lbl.add_theme_color_override("font_color", UIPalette.TEXT_MUTED)
		else:
			if can_cast:
				sp_panel.add_theme_stylebox_override(
					"panel",
					UIStyleKit.make_flat_accent_style(UIPalette.SURFACE_SUB, UIPalette.BORDER_DEFAULT, 1)
				)
				sp_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)
			else:
				sp_panel.add_theme_stylebox_override(
					"panel",
					UIStyleKit.make_flat_accent_style(
						UIPalette.with_alpha(UIPalette.SURFACE_MAIN, 0.72),
						UIPalette.BORDER_DEFAULT,
						1
					)
				)
				sp_lbl.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)

	# 우측 주문 상세 설명 패널 갱신
	var focused_sp: Dictionary = _get_focused_spell()
	var has_desc: bool = not focused_sp.is_empty()
	_desc_name_lbl.visible = has_desc
	_desc_tag_panel.visible = has_desc
	_desc_div.visible = has_desc
	_desc_body_lbl.visible = has_desc
	_desc_empty_lbl.text = _tr("UI_SPELL_TIER_EMPTY")
	_desc_empty_lbl.visible = not has_desc

	if not has_desc:
		return

	var can_cast_sp: bool = bool(focused_sp.get("can_cast", false))
	_desc_name_lbl.text = _tr(String(focused_sp.get("name_key", focused_sp.get("id", ""))))
	_desc_name_lbl.add_theme_color_override(
		"font_color",
		UIPalette.ACCENT_GOLD if can_cast_sp else UIPalette.TEXT_MUTED
	)

	var tag_type: String = String(focused_sp.get("context_tag_type", "combat_only"))
	var tag_col: Color = UIPalette.TEXT_DISABLED
	match tag_type:
		"town_camp", "town_only":
			tag_col = UIPalette.STATUS_SUCCESS
		"camp_only":
			tag_col = UIPalette.STATUS_TAG
		_:
			tag_col = UIPalette.TEXT_DISABLED

	_desc_tag_panel.add_theme_stylebox_override(
		"panel",
		UIStyleKit.make_flat_accent_style(UIPalette.with_alpha(tag_col, 0.16), tag_col, 1)
	)
	_desc_tag_lbl.text = _tr(String(focused_sp.get("context_tag_key", "UI_SPELL_TAG_COMBAT_ONLY")))
	_desc_tag_lbl.add_theme_color_override("font_color", tag_col)

	var sp_def: Dictionary = focused_sp.get("spell_def", {}) as Dictionary
	_desc_body_lbl.text = SpellDetailViewModel.format_spell_description(sp_def, _caster, Callable(self, "_tr"))


## =========================================================
## 내부 유틸리티
## =========================================================

func _on_locale_changed(_new_locale: String) -> void:
	if not _snapshot.is_empty():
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
