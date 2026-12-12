class_name StatusPanelUI
extends Panel

## SPEC-17: 마을(TownUI)과 캠프(CampUI)가 100% 공유하는 2-페이지 캐릭터 STATUS 패널 (Proposal B).
## - 고정 기하: position = (242, 66), size = (810, 490), clip_contents = true
## - 외곽 프레임: UIStyleKit("panel_box", TILE 엣지, alpha 0.91 반투명 — 후면 StandingPortraitUI 투과)
## - 내부 서브카드: UIStyleKit("panel_box_sub") + Flexoki Dark UIPalette 15종 토큰 100% 준수
## - Page 1: 기본 프로필(비약어 종족/직업/성향/성별, 처치/사망·AGE·GP 제외) + 6축 20-Pip + 계열별 1~7티어 스펠 스톡 + 보유 스킬 + 자연 회복 스트립
## - Page 2: 5대 속성 공방 대칭 + 학파 스펠 내성 + 9대 상태이상 공방 대칭 + 16종족 공격 배율(요약 기본 / Tab 8×2 수평 그리드)

enum Page {
	CORE = 0,
	MATRIX = 1,
}

signal page_changed(new_page: int)
signal race_expanded_changed(expanded: bool)

const PANEL_POS: Vector2 = Vector2(242.0, 66.0)
const PANEL_SIZE: Vector2 = Vector2(810.0, 490.0)
const PANEL_BG_ALPHA: float = 0.91
const MAX_PIPS: int = 20
const PIP_TEX_SIZE: Vector2 = Vector2(13.0, 13.0)
const PIP_FALLBACK_SIZE: Vector2 = Vector2(9.0, 9.0)
const HP_LOW_RATIO: float = 0.30

var asset_registry: AssetRegistry = null
var style_kit: UIStyleKit = null

var _current_page: int = Page.CORE
var _snapshot: Dictionary = {}
var _layout_built: bool = false

# 상단 탭 바 (SPEC-18: 우상단 중복 [Q/E] 탭 전환 힌트 제거 — 상단 중앙 네비게이션 바로 일원화)
var _tab_bar_root: Control
var _tab_core_btn: Button
var _tab_matrix_btn: Button

# Page 1: 기본 프로필 · 6축 · 스펠 스톡 · 스킬
var _page_core_root: Control
var _identity_card: Panel
var _name_lbl: Label
var _level_lbl: Label
var _cond_badge_panel: Panel
var _cond_badge_lbl: Label
var _identity_line_lbl: Label
var _hp_lbl: Label
var _ac_lbl: Label
var _exp_lbl: Label

var _stats_card: Panel
var _stats_header_lbl: Label
var _stat_rows: Dictionary = {} # stat_id -> {name_lbl, val_lbl, pips: Array[Dictionary]}

var _spell_stocks_card: Panel
var _spell_stocks_header_lbl: Label
var _spell_stocks_scroll: ScrollContainer
var _spell_stocks_vbox: VBoxContainer
var _spell_stock_row_refs: Array[Dictionary] = []

var _skills_card: Panel
var _skills_header_lbl: Label
var _skills_scroll: ScrollContainer
var _skills_vbox: VBoxContainer
var _skills_empty_lbl: Label

var _recovery_strip: Panel
var _recovery_status_lbl: Label
var _recovery_hp_lbl: Label

# Page 2: 공방 대칭표 · 종족 특효 (SPEC-18 공용 CombatAffinityPanelUI 위임)
var _page_matrix_root: Control
var _affinity_panel: CombatAffinityPanelUI


func _ready() -> void:
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	_ensure_layout()
	_apply_panel_styles()
	var loc: Node = _get_loc_mgr()
	if loc != null and loc.has_signal("locale_changed") and not loc.is_connected("locale_changed", _on_locale_changed):
		loc.connect("locale_changed", _on_locale_changed)
	if _snapshot.is_empty():
		_snapshot = StatusViewModel.build(null)
	_render_all()


func setup(asset_registry_ref: AssetRegistry = null, style_kit_ref: UIStyleKit = null) -> void:
	asset_registry = asset_registry_ref
	if style_kit_ref != null:
		style_kit = style_kit_ref
	_ensure_layout()
	_apply_panel_styles()
	if not _snapshot.is_empty():
		_render_all()


func set_style_kit(style_kit_ref: UIStyleKit) -> void:
	style_kit = style_kit_ref
	_ensure_layout()
	_apply_panel_styles()
	if not _snapshot.is_empty():
		_render_all()


## CharacterData로부터 StatusViewModel 스냅샷을 생성해 즉시 렌더링한다.
func set_character(
	character: CharacterData,
	data_db: DataDB = null,
	equipment_system: EquipmentSystem = null,
	skill_engine: SkillModifierEngine = null,
	spell_system: SpellSystem = null
) -> void:
	_ensure_layout()
	_snapshot = StatusViewModel.build(character, data_db, equipment_system, skill_engine, spell_system)
	_render_all()


## 사전 계산된 StatusViewModel 스냅샷을 직접 바인딩한다 (단위 테스트 / 외부 연동용).
func set_snapshot(snapshot: Dictionary) -> void:
	_ensure_layout()
	_snapshot = snapshot.duplicate(true)
	_render_all()


func get_snapshot() -> Dictionary:
	return _snapshot.duplicate(true)


func get_current_page() -> int:
	return _current_page


func set_page(page_idx: int) -> void:
	var target: int = Page.MATRIX if posmod(page_idx, 2) == 1 else Page.CORE
	var changed: bool = (_current_page != target)
	_current_page = target
	_ensure_layout()
	if _skills_scroll != null:
		_skills_scroll.scroll_vertical = 0
	if _spell_stocks_scroll != null:
		_spell_stocks_scroll.scroll_vertical = 0
	_refresh_page_visibility_and_tabs()
	if changed:
		page_changed.emit(_current_page)


func toggle_page() -> int:
	set_page(Page.MATRIX if _current_page == Page.CORE else Page.CORE)
	return _current_page


func is_race_expanded() -> bool:
	_ensure_layout()
	return _affinity_panel.is_race_expanded()


func set_race_expanded(expanded: bool) -> void:
	_ensure_layout()
	_affinity_panel.set_race_expanded(expanded)


func toggle_race_expanded() -> bool:
	_ensure_layout()
	return _affinity_panel.toggle_race_expanded()


func reset_view_state() -> void:
	_current_page = Page.CORE
	_ensure_layout()
	if _skills_scroll != null:
		_skills_scroll.scroll_vertical = 0
	if _spell_stocks_scroll != null:
		_spell_stocks_scroll.scroll_vertical = 0
	_affinity_panel.set_race_expanded(false)
	_refresh_page_visibility_and_tabs()


## 패널 내부 단축키 처리 (Q/E: 페이지 전환, Page 2 전용 Tab: 16종족 요약↔8×2 토글).
func handle_key_code(code: int) -> bool:
	match code:
		KEY_Q, KEY_E:
			toggle_page()
			return true
		KEY_TAB:
			if _current_page == Page.MATRIX:
				toggle_race_expanded()
				return true
			return false
	return false


## 현재 활성 페이지의 모든 가시 텍스트를 결합해 반환한다 (헤드리스 테스트 검증용).
func get_visible_text() -> String:
	_ensure_layout()
	var parts: PackedStringArray = PackedStringArray()
	_collect_visible_texts(_tab_bar_root, parts)
	if _current_page == Page.CORE:
		_collect_visible_texts(_page_core_root, parts)
	else:
		_collect_visible_texts(_page_matrix_root, parts)
	return "\n".join(parts)


func get_all_pages_text() -> String:
	_ensure_layout()
	var parts: PackedStringArray = PackedStringArray()
	_collect_all_label_texts(self, parts)
	return "\n".join(parts)


func get_page_node(page_idx: int) -> Control:
	_ensure_layout()
	return _page_matrix_root if page_idx == Page.MATRIX else _page_core_root


func get_tab_button(page_idx: int) -> Button:
	_ensure_layout()
	return _tab_matrix_btn if page_idx == Page.MATRIX else _tab_core_btn


func get_stat_pip_nodes(stat_id: String) -> Array:
	_ensure_layout()
	if _stat_rows.has(stat_id):
		return (_stat_rows[stat_id] as Dictionary).get("pips", []) as Array
	return []


func get_spell_stock_rows() -> Array[Dictionary]:
	return _spell_stock_row_refs


func get_combat_affinity_panel() -> CombatAffinityPanelUI:
	_ensure_layout()
	return _affinity_panel


func get_element_rows() -> Array[Dictionary]:
	_ensure_layout()
	return _affinity_panel.get_element_rows()


func get_spell_resist_cells() -> Array[Dictionary]:
	_ensure_layout()
	return _affinity_panel.get_spell_resist_cells()


func get_status_rows() -> Array[Dictionary]:
	_ensure_layout()
	return _affinity_panel.get_status_rows()


func get_race_summary_pills() -> Array[Control]:
	_ensure_layout()
	return _affinity_panel.get_race_summary_pills()


func get_race_grid_cells() -> Array[Dictionary]:
	_ensure_layout()
	return _affinity_panel.get_race_grid_cells()


func get_race_grid_container() -> GridContainer:
	_ensure_layout()
	return _affinity_panel.get_race_grid_container()


func get_race_toggle_button() -> Button:
	_ensure_layout()
	return _affinity_panel.get_race_toggle_button()


func get_subcard_sizes() -> Dictionary:
	_ensure_layout()
	var aff_sizes: Dictionary = _affinity_panel.get_subcard_sizes()
	return {
		"root": size,
		"identity": _identity_card.size,
		"stats": _stats_card.size,
		"spell_stocks": _spell_stocks_card.size,
		"skills": _skills_card.size,
		"recovery": _recovery_strip.size,
		"elements": aff_sizes.get("elements", Vector2.ZERO),
		"statuses": aff_sizes.get("statuses", Vector2.ZERO),
		"races": aff_sizes.get("races", Vector2.ZERO),
	}


## =========================================================
## 레이아웃 구축 (810 × 490 고정)
## =========================================================

func _ensure_layout() -> void:
	if _layout_built:
		return
	_layout_built = true
	custom_minimum_size = PANEL_SIZE
	size = PANEL_SIZE
	clip_contents = true
	_build_tab_bar()
	_build_page_core()
	_build_page_matrix()
	_refresh_page_visibility_and_tabs()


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

	var sub_panels: Array[Panel] = [
		_identity_card,
		_stats_card,
		_spell_stocks_card,
		_skills_card,
		_recovery_strip,
	]
	for sp: Panel in sub_panels:
		if sp != null:
			sp.add_theme_stylebox_override(
				"panel",
				UIStyleKit.get_panel_style("panel_box_sub", "", asset_registry, style_kit)
			)
	if _affinity_panel != null:
		_affinity_panel.asset_registry = asset_registry
		_affinity_panel.style_kit = style_kit
		_affinity_panel.apply_panel_styles()


func _build_tab_bar() -> void:
	_tab_bar_root = Control.new()
	_tab_bar_root.name = "TopTabBar"
	_tab_bar_root.position = Vector2(16.0, 12.0)
	_tab_bar_root.custom_minimum_size = Vector2(778.0, 36.0)
	_tab_bar_root.size = Vector2(778.0, 36.0)
	_tab_bar_root.clip_contents = true
	add_child(_tab_bar_root)

	_tab_core_btn = _make_tab_button("TabCoreButton", Vector2(0.0, 1.0), Vector2(385.0, 34.0))
	_tab_core_btn.pressed.connect(func() -> void: set_page(Page.CORE))
	_tab_bar_root.add_child(_tab_core_btn)

	_tab_matrix_btn = _make_tab_button("TabMatrixButton", Vector2(393.0, 1.0), Vector2(385.0, 34.0))
	_tab_matrix_btn.pressed.connect(func() -> void: set_page(Page.MATRIX))
	_tab_bar_root.add_child(_tab_matrix_btn)

	var top_div: ColorRect = _make_divider(Vector2(16.0, 50.0), 778.0)
	add_child(top_div)


func _build_page_core() -> void:
	_page_core_root = Control.new()
	_page_core_root.name = "PageCore"
	_page_core_root.position = Vector2(16.0, 56.0)
	_page_core_root.custom_minimum_size = Vector2(778.0, 422.0)
	_page_core_root.size = Vector2(778.0, 422.0)
	_page_core_root.clip_contents = true
	add_child(_page_core_root)

	# 1. 상단 Identity Header (778 × 66)
	_identity_card = _make_subcard("IdentityHeaderCard", Vector2(0.0, 0.0), Vector2(778.0, 66.0))
	_page_core_root.add_child(_identity_card)

	_name_lbl = _make_label(Vector2(12.0, 6.0), Vector2(220.0, 26.0), 18, UIPalette.TEXT_PRIMARY)
	_name_lbl.name = "NameLabel"
	_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_identity_card.add_child(_name_lbl)

	_level_lbl = _make_label(Vector2(236.0, 6.0), Vector2(78.0, 26.0), 16, UIPalette.ACCENT_GOLD)
	_level_lbl.name = "LevelLabel"
	_level_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_identity_card.add_child(_level_lbl)

	_cond_badge_panel = Panel.new()
	_cond_badge_panel.name = "ConditionBadge"
	_cond_badge_panel.position = Vector2(320.0, 8.0)
	_cond_badge_panel.custom_minimum_size = Vector2(136.0, 22.0)
	_cond_badge_panel.size = Vector2(136.0, 22.0)
	_cond_badge_panel.clip_contents = true
	_cond_badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_identity_card.add_child(_cond_badge_panel)

	_cond_badge_lbl = _make_label(Vector2(4.0, 0.0), Vector2(128.0, 22.0), 12, UIPalette.STATUS_SUCCESS)
	_cond_badge_lbl.name = "ConditionBadgeLabel"
	_cond_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_cond_badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_cond_badge_panel.add_child(_cond_badge_lbl)

	_identity_line_lbl = _make_label(Vector2(12.0, 36.0), Vector2(468.0, 22.0), 13, UIPalette.TEXT_MUTED)
	_identity_line_lbl.name = "IdentityLineLabel"
	_identity_line_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_identity_card.add_child(_identity_line_lbl)

	_hp_lbl = _make_label(Vector2(486.0, 8.0), Vector2(280.0, 24.0), 16, UIPalette.STATUS_SUCCESS)
	_hp_lbl.name = "HpKpiLabel"
	_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_identity_card.add_child(_hp_lbl)

	_ac_lbl = _make_label(Vector2(486.0, 36.0), Vector2(100.0, 22.0), 14, UIPalette.ACCENT_GOLD)
	_ac_lbl.name = "AcKpiLabel"
	_ac_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_ac_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_identity_card.add_child(_ac_lbl)

	_exp_lbl = _make_label(Vector2(594.0, 36.0), Vector2(172.0, 22.0), 14, UIPalette.TEXT_PRIMARY)
	_exp_lbl.name = "ExpKpiLabel"
	_exp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_exp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_identity_card.add_child(_exp_lbl)

	# 2. 좌측 상단: 6축 기본 능력치 + 20 다이아몬드 Pip (429 × 214)
	_stats_card = _make_subcard("StatsSubCard", Vector2(0.0, 74.0), Vector2(429.0, 214.0))
	_page_core_root.add_child(_stats_card)

	_stats_header_lbl = _make_label(Vector2(12.0, 8.0), Vector2(405.0, 22.0), 13, UIPalette.ACCENT_GOLD)
	_stats_header_lbl.name = "StatsHeaderLabel"
	_stats_card.add_child(_stats_header_lbl)
	_stats_card.add_child(_make_divider(Vector2(12.0, 32.0), 405.0))

	_stat_rows.clear()
	for i: int in range(StatusViewModel.STAT_SPECS.size()):
		var spec: Dictionary = StatusViewModel.STAT_SPECS[i]
		var sid: String = String(spec["id"])
		var row_y: float = 38.0 + float(i) * 28.0

		var s_name_lbl: Label = _make_label(Vector2(12.0, row_y), Vector2(40.0, 24.0), 13, UIPalette.TEXT_PRIMARY)
		s_name_lbl.name = "StatName_%s" % sid.to_upper()
		s_name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_stats_card.add_child(s_name_lbl)

		var s_val_lbl: Label = _make_label(Vector2(52.0, row_y), Vector2(58.0, 24.0), 13, UIPalette.TEXT_PRIMARY)
		s_val_lbl.name = "StatVal_%s" % sid.to_upper()
		s_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		s_val_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_stats_card.add_child(s_val_lbl)

		var pip_slots: Array[Dictionary] = []
		for p: int in range(MAX_PIPS):
			var slot_root: Control = Control.new()
			slot_root.name = "StatPip_%s_%d" % [sid.to_upper(), p]
			slot_root.position = Vector2(118.0 + float(p) * 15.0, row_y + 5.0)
			slot_root.custom_minimum_size = Vector2(14.0, 14.0)
			slot_root.size = Vector2(14.0, 14.0)
			slot_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_stats_card.add_child(slot_root)

			var tex_rect: TextureRect = TextureRect.new()
			tex_rect.name = "PipSprite"
			tex_rect.position = Vector2(0.5, 0.5)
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
			fb_rect.position = Vector2(2.5, 2.5)
			fb_rect.custom_minimum_size = PIP_FALLBACK_SIZE
			fb_rect.size = PIP_FALLBACK_SIZE
			fb_rect.color = UIPalette.BORDER_DEFAULT
			fb_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			slot_root.add_child(fb_rect)

			pip_slots.append({
				"root": slot_root,
				"tex_rect": tex_rect,
				"fallback_rect": fb_rect,
				"state": "empty",
			})

		_stat_rows[sid] = {
			"name_lbl": s_name_lbl,
			"val_lbl": s_val_lbl,
			"pips": pip_slots,
		}

	# 3. 좌측 하단: 계열별 1~7티어 스펠 스톡 (429 × 126)
	_spell_stocks_card = _make_subcard("SpellStocksSubCard", Vector2(0.0, 296.0), Vector2(429.0, 126.0))
	_page_core_root.add_child(_spell_stocks_card)

	_spell_stocks_header_lbl = _make_label(Vector2(12.0, 7.0), Vector2(405.0, 20.0), 13, UIPalette.STATUS_INFO)
	_spell_stocks_header_lbl.name = "SpellStocksHeaderLabel"
	_spell_stocks_card.add_child(_spell_stocks_header_lbl)
	_spell_stocks_card.add_child(_make_divider(Vector2(12.0, 29.0), 405.0))

	_spell_stocks_scroll = ScrollContainer.new()
	_spell_stocks_scroll.name = "SpellStocksScroll"
	_spell_stocks_scroll.position = Vector2(12.0, 34.0)
	_spell_stocks_scroll.custom_minimum_size = Vector2(405.0, 86.0)
	_spell_stocks_scroll.size = Vector2(405.0, 86.0)
	_spell_stocks_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_spell_stocks_card.add_child(_spell_stocks_scroll)

	_spell_stocks_vbox = VBoxContainer.new()
	_spell_stocks_vbox.name = "SpellStocksVBox"
	_spell_stocks_vbox.custom_minimum_size = Vector2(400.0, 0.0)
	_spell_stocks_vbox.add_theme_constant_override("separation", 2)
	_spell_stocks_scroll.add_child(_spell_stocks_vbox)

	# 4. 우측 상단: 보유 스킬 목록 (337 × 302)
	_skills_card = _make_subcard("SkillsSubCard", Vector2(441.0, 74.0), Vector2(337.0, 302.0))
	_page_core_root.add_child(_skills_card)

	_skills_header_lbl = _make_label(Vector2(12.0, 8.0), Vector2(313.0, 22.0), 13, UIPalette.ACCENT_GOLD)
	_skills_header_lbl.name = "SkillsHeaderLabel"
	_skills_card.add_child(_skills_header_lbl)
	_skills_card.add_child(_make_divider(Vector2(12.0, 32.0), 313.0))

	_skills_scroll = ScrollContainer.new()
	_skills_scroll.name = "SkillsScroll"
	_skills_scroll.position = Vector2(10.0, 38.0)
	_skills_scroll.custom_minimum_size = Vector2(317.0, 256.0)
	_skills_scroll.size = Vector2(317.0, 256.0)
	_skills_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_skills_card.add_child(_skills_scroll)

	_skills_vbox = VBoxContainer.new()
	_skills_vbox.name = "SkillsVBox"
	_skills_vbox.custom_minimum_size = Vector2(310.0, 0.0)
	_skills_vbox.add_theme_constant_override("separation", 4)
	_skills_scroll.add_child(_skills_vbox)

	_skills_empty_lbl = _make_label(Vector2(12.0, 140.0), Vector2(313.0, 28.0), 13, UIPalette.TEXT_DISABLED)
	_skills_empty_lbl.name = "SkillsEmptyLabel"
	_skills_empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skills_empty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_skills_empty_lbl.visible = false
	_skills_card.add_child(_skills_empty_lbl)

	# 5. 우측 하단: 자연 회복 콤팩트 스트립 (337 × 38)
	_recovery_strip = _make_subcard("RecoveryStrip", Vector2(441.0, 384.0), Vector2(337.0, 38.0))
	_page_core_root.add_child(_recovery_strip)

	_recovery_status_lbl = _make_label(Vector2(10.0, 7.0), Vector2(154.0, 24.0), 12, UIPalette.STATUS_SUCCESS)
	_recovery_status_lbl.name = "RecoveryStatusLabel"
	_recovery_status_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_recovery_strip.add_child(_recovery_status_lbl)

	_recovery_hp_lbl = _make_label(Vector2(168.0, 7.0), Vector2(159.0, 24.0), 12, UIPalette.STATUS_SUCCESS)
	_recovery_hp_lbl.name = "RecoveryHpLabel"
	_recovery_hp_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_recovery_hp_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_recovery_strip.add_child(_recovery_hp_lbl)


func _build_page_matrix() -> void:
	_page_matrix_root = Control.new()
	_page_matrix_root.name = "PageMatrix"
	_page_matrix_root.position = Vector2(16.0, 56.0)
	_page_matrix_root.custom_minimum_size = Vector2(778.0, 422.0)
	_page_matrix_root.size = Vector2(778.0, 422.0)
	_page_matrix_root.clip_contents = true
	_page_matrix_root.visible = false
	add_child(_page_matrix_root)

	_affinity_panel = CombatAffinityPanelUI.new()
	_affinity_panel.name = "CombatAffinityPanel"
	_affinity_panel.position = Vector2.ZERO
	_page_matrix_root.add_child(_affinity_panel)
	_affinity_panel.setup(CombatAffinityPanelUI.StatusDisplayMode.CHARACTER_DUAL_HAND, asset_registry, style_kit)
	_affinity_panel.race_expanded_changed.connect(func(expanded: bool) -> void:
		race_expanded_changed.emit(expanded)
	)


## =========================================================
## 렌더링
## =========================================================

func _render_all() -> void:
	if not _layout_built:
		return
	_refresh_page_visibility_and_tabs()
	_render_identity()
	_render_stats()
	_render_spell_stocks()
	_render_skills()
	_render_recovery()
	if _affinity_panel != null:
		_affinity_panel.set_affinity_data(_snapshot)


func _refresh_page_visibility_and_tabs() -> void:
	if not _layout_built:
		return
	var is_core: bool = (_current_page == Page.CORE)
	_page_core_root.visible = is_core
	_page_matrix_root.visible = not is_core

	_tab_core_btn.text = _tr("UI_STATUS_TAB_CORE")
	_tab_matrix_btn.text = _tr("UI_STATUS_TAB_MATRIX")

	_style_tab_button(_tab_core_btn, is_core)
	_style_tab_button(_tab_matrix_btn, not is_core)


func _style_tab_button(btn: Button, active: bool) -> void:
	var bg_col: Color = UIPalette.ACCENT_GOLD if active else UIPalette.SURFACE_SUB
	var border_col: Color = UIPalette.ACCENT_GOLD if active else UIPalette.BORDER_DEFAULT
	var font_col: Color = UIPalette.BG_DIM if active else UIPalette.TEXT_MUTED
	var sb: StyleBoxFlat = UIStyleKit.make_flat_accent_style(bg_col, border_col, 1)
	btn.add_theme_stylebox_override("normal", sb)
	btn.add_theme_stylebox_override("hover", sb)
	btn.add_theme_stylebox_override("pressed", sb)
	btn.add_theme_stylebox_override("focus", sb)
	btn.add_theme_color_override("font_color", font_col)
	btn.add_theme_color_override("font_hover_color", font_col)
	btn.add_theme_color_override("font_pressed_color", font_col)
	btn.add_theme_color_override("font_focus_color", font_col)


func _render_identity() -> void:
	var id_data: Dictionary = _snapshot.get("identity", {}) as Dictionary
	var ch_name: String = String(id_data.get("name", ""))
	var lv: int = int(id_data.get("level", 1))
	var exp_val: int = int(id_data.get("exp", 0))
	var hp: int = int(id_data.get("hp", 0))
	var max_hp: int = maxi(1, int(id_data.get("max_hp", 1)))
	var ac: int = int(id_data.get("ac", 10))
	var is_healthy: bool = bool(id_data.get("is_healthy", true))
	var cond_key: String = String(id_data.get("condition_key", "UI_STATUS_COND_HEALTHY"))

	_name_lbl.text = ch_name
	_level_lbl.text = "Lv.%d" % lv

	var badge_col: Color = UIPalette.STATUS_SUCCESS if is_healthy else UIPalette.STATUS_CURSE
	_cond_badge_panel.add_theme_stylebox_override(
		"panel",
		UIStyleKit.make_flat_accent_style(UIPalette.with_alpha(badge_col, 0.18), badge_col, 1)
	)
	_cond_badge_lbl.text = _tr(cond_key)
	_cond_badge_lbl.add_theme_color_override("font_color", badge_col)

	_identity_line_lbl.text = _tr("UI_STATUS_IDENTITY_LINE", {
		"race": _tr(String(id_data.get("race_key", ""))),
		"class_name": _tr(String(id_data.get("class_key", ""))),
		"alignment": _tr(String(id_data.get("alignment_key", ""))),
		"gender": _tr(String(id_data.get("gender_key", ""))),
	})

	var hp_ratio: float = clampf(float(hp) / float(max_hp), 0.0, 1.0)
	var is_low_hp: bool = (hp <= 0) or (hp_ratio <= HP_LOW_RATIO)
	_hp_lbl.text = "HP %d / %d" % [hp, max_hp]
	_hp_lbl.add_theme_color_override(
		"font_color",
		UIPalette.STATUS_DANGER if is_low_hp else UIPalette.STATUS_SUCCESS
	)
	_ac_lbl.text = "AC %d" % ac
	_exp_lbl.text = "EXP %d" % exp_val


func _render_stats() -> void:
	_stats_header_lbl.text = _tr("UI_STATUS_SEC_STATS")
	var stats_arr: Array = _snapshot.get("stats", []) as Array
	var tex_base: Texture2D = UIStyleKit.get_texture("pip_base", "", asset_registry, style_kit)
	var tex_gain: Texture2D = UIStyleKit.get_texture("pip_gain", "", asset_registry, style_kit)
	var tex_empty: Texture2D = UIStyleKit.get_texture("pip_empty", "", asset_registry, style_kit)

	for item_raw: Variant in stats_arr:
		if not (item_raw is Dictionary):
			continue
		var entry: Dictionary = item_raw as Dictionary
		var sid: String = String(entry.get("id", ""))
		if not _stat_rows.has(sid):
			continue
		var row: Dictionary = _stat_rows[sid] as Dictionary
		var name_lbl: Label = row["name_lbl"] as Label
		var val_lbl: Label = row["val_lbl"] as Label
		var pips: Array = row["pips"] as Array

		var base_val: int = int(entry.get("base", 0))
		var bonus_val: int = int(entry.get("bonus", 0))
		var total_val: int = int(entry.get("total", base_val + bonus_val))

		name_lbl.text = _tr(String(entry.get("label_key", sid.to_upper())))
		if bonus_val > 0:
			val_lbl.text = "%d (+%d)" % [total_val, bonus_val]
			val_lbl.add_theme_color_override("font_color", UIPalette.STATUS_TAG)
		elif bonus_val < 0:
			val_lbl.text = "%d (%d)" % [total_val, bonus_val]
			val_lbl.add_theme_color_override("font_color", UIPalette.STATUS_DANGER)
		else:
			val_lbl.text = str(total_val)
			val_lbl.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)

		var base_clamped: int = clampi(base_val, 0, MAX_PIPS)
		var bonus_clamped: int = clampi(maxi(0, bonus_val), 0, MAX_PIPS - base_clamped)
		for p: int in range(MAX_PIPS):
			var slot: Dictionary = pips[p] as Dictionary
			var tex_rect: TextureRect = slot["tex_rect"] as TextureRect
			var fb_rect: ColorRect = slot["fallback_rect"] as ColorRect
			var pip_tex: Texture2D = null
			var fb_col: Color = UIPalette.BORDER_DEFAULT
			var st_tag: String = "empty"

			if p < base_clamped:
				pip_tex = tex_base
				fb_col = UIPalette.ACCENT_GOLD
				st_tag = "base"
			elif p < base_clamped + bonus_clamped:
				pip_tex = tex_gain
				fb_col = UIPalette.STATUS_TAG
				st_tag = "gain"
			else:
				pip_tex = tex_empty
				fb_col = UIPalette.BORDER_DEFAULT
				st_tag = "empty"

			slot["state"] = st_tag
			if pip_tex != null:
				tex_rect.texture = pip_tex
				tex_rect.visible = true
				fb_rect.visible = false
			else:
				tex_rect.texture = null
				tex_rect.visible = false
				fb_rect.color = fb_col
				fb_rect.visible = true


func _render_spell_stocks() -> void:
	_spell_stocks_header_lbl.text = _tr("UI_STATUS_SEC_SPELL_STOCKS")
	_clear_children(_spell_stocks_vbox)
	_spell_stock_row_refs.clear()

	var stocks: Array = _snapshot.get("spell_stocks", []) as Array
	for item_raw: Variant in stocks:
		if not (item_raw is Dictionary):
			continue
		var entry: Dictionary = item_raw as Dictionary
		var sc_id: String = String(entry.get("school_id", ""))
		var name_key: String = String(entry.get("name_key", sc_id))
		var tiers: Array = entry.get("tiers", []) as Array
		var has_any: bool = bool(entry.get("has_any", false))

		var row_ctrl: Control = Control.new()
		row_ctrl.name = "SpellStockRow_%s" % sc_id
		row_ctrl.custom_minimum_size = Vector2(398.0, 20.0)
		row_ctrl.size = Vector2(398.0, 20.0)
		row_ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_spell_stocks_vbox.add_child(row_ctrl)

		var sc_lbl: Label = _make_label(
			Vector2(0.0, 0.0),
			Vector2(138.0, 20.0),
			12,
			UIPalette.TEXT_PRIMARY if has_any else UIPalette.TEXT_DISABLED
		)
		sc_lbl.text = _tr(name_key)
		sc_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row_ctrl.add_child(sc_lbl)

		var tiers_hbox: HBoxContainer = HBoxContainer.new()
		tiers_hbox.name = "TiersBox"
		tiers_hbox.position = Vector2(142.0, 0.0)
		tiers_hbox.custom_minimum_size = Vector2(256.0, 20.0)
		tiers_hbox.size = Vector2(256.0, 20.0)
		tiers_hbox.alignment = BoxContainer.ALIGNMENT_END
		tiers_hbox.add_theme_constant_override("separation", 4)
		row_ctrl.add_child(tiers_hbox)

		var tier_labels: Array[Label] = []
		for t: int in range(CharacterData.MAX_SPELL_TIER):
			if t > 0:
				var slash: Label = Label.new()
				slash.text = "/"
				slash.custom_minimum_size = Vector2(8.0, 20.0)
				slash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				slash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				slash.clip_text = true
				slash.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
				slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
				slash.add_theme_font_size_override("font_size", 12)
				slash.add_theme_color_override("font_color", UIPalette.TEXT_DISABLED)
				tiers_hbox.add_child(slash)

			var val: int = maxi(0, int(tiers[t])) if t < tiers.size() else 0
			var t_lbl: Label = Label.new()
			t_lbl.name = "Tier_%d" % (t + 1)
			t_lbl.text = str(val)
			t_lbl.custom_minimum_size = Vector2(18.0, 20.0)
			t_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			t_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			t_lbl.clip_text = true
			t_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			t_lbl.add_theme_font_size_override("font_size", 13)
			t_lbl.add_theme_color_override(
				"font_color",
				UIPalette.STATUS_INFO if val > 0 else UIPalette.TEXT_DISABLED
			)
			tiers_hbox.add_child(t_lbl)
			tier_labels.append(t_lbl)

		_spell_stock_row_refs.append({
			"school_id": sc_id,
			"name_lbl": sc_lbl,
			"tier_labels": tier_labels,
			"formatted": StatusViewModel.format_spell_stock_tiers(tiers),
			"has_any": has_any,
		})


func _render_skills() -> void:
	_skills_header_lbl.text = _tr("UI_STATUS_SEC_SKILLS")
	_skills_empty_lbl.text = _tr("UI_STATUS_SKILLS_EMPTY")
	_clear_children(_skills_vbox)

	var skills_arr: Array = _snapshot.get("skills", []) as Array
	var is_empty: bool = skills_arr.is_empty()
	_skills_empty_lbl.visible = is_empty
	_skills_scroll.visible = not is_empty
	if is_empty:
		return

	for item_raw: Variant in skills_arr:
		if not (item_raw is Dictionary):
			continue
		var entry: Dictionary = item_raw as Dictionary
		var sk_id: String = String(entry.get("id", ""))
		var sk_type: String = String(entry.get("type", "PASSIVE")).to_upper()
		var sk_name: String = _tr(String(entry.get("name_key", sk_id)))

		var row_panel: Panel = Panel.new()
		row_panel.name = "SkillRow_%s" % sk_id
		row_panel.custom_minimum_size = Vector2(310.0, 26.0)
		row_panel.size = Vector2(310.0, 26.0)
		row_panel.clip_contents = true
		row_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row_panel.add_theme_stylebox_override(
			"panel",
			UIStyleKit.make_flat_accent_style(
				UIPalette.with_alpha(UIPalette.SURFACE_MAIN, 0.72),
				UIPalette.BORDER_DEFAULT,
				1
			)
		)
		_skills_vbox.add_child(row_panel)

		var name_lbl: Label = _make_label(Vector2(8.0, 2.0), Vector2(220.0, 22.0), 13, UIPalette.TEXT_PRIMARY)
		name_lbl.text = sk_name
		name_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row_panel.add_child(name_lbl)

		var badge_key: String = "UI_STATUS_SKILL_PASSIVE"
		var badge_col: Color = UIPalette.STATUS_TAG
		match sk_type:
			"ACTIVE":
				badge_key = "UI_STATUS_SKILL_ACTIVE"
				badge_col = UIPalette.ACCENT_ORANGE
			"REACTION":
				badge_key = "UI_STATUS_SKILL_REACTION"
				badge_col = UIPalette.STATUS_INFO

		var badge_panel: Panel = Panel.new()
		badge_panel.position = Vector2(234.0, 3.0)
		badge_panel.custom_minimum_size = Vector2(68.0, 20.0)
		badge_panel.size = Vector2(68.0, 20.0)
		badge_panel.clip_contents = true
		badge_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge_panel.add_theme_stylebox_override(
			"panel",
			UIStyleKit.make_flat_accent_style(UIPalette.with_alpha(badge_col, 0.16), badge_col, 1)
		)
		row_panel.add_child(badge_panel)

		var badge_lbl: Label = _make_label(Vector2(2.0, 0.0), Vector2(64.0, 20.0), 11, badge_col)
		badge_lbl.text = _tr(badge_key)
		badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge_panel.add_child(badge_lbl)


func _render_recovery() -> void:
	var rec: Dictionary = _snapshot.get("recovery", {}) as Dictionary
	var rec_pct: float = float(rec.get("status_recovery_pct", 0.0))
	var regen_hp: int = int(rec.get("turn_hp_regen", 0))

	_recovery_status_lbl.text = _tr("UI_STATUS_RECOVERY_STATUS", {
		"pct": StatusViewModel.format_number(rec_pct),
	})
	_recovery_status_lbl.add_theme_color_override(
		"font_color",
		UIPalette.STATUS_SUCCESS if rec_pct > 0.0 else UIPalette.TEXT_DISABLED
	)

	_recovery_hp_lbl.text = _tr("UI_STATUS_RECOVERY_TURN_HP", {
		"amount": regen_hp,
	})
	_recovery_hp_lbl.add_theme_color_override(
		"font_color",
		UIPalette.STATUS_SUCCESS if regen_hp > 0 else UIPalette.TEXT_DISABLED
	)


## =========================================================
## 내부 유틸리티
## =========================================================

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


func _make_tab_button(node_name: String, pos: Vector2, sz: Vector2) -> Button:
	var btn: Button = Button.new()
	btn.name = node_name
	btn.position = pos
	btn.custom_minimum_size = sz
	btn.size = sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	btn.add_theme_font_size_override("font_size", 13)
	return btn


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


func _collect_visible_texts(node: Node, out_parts: PackedStringArray) -> void:
	if node == null:
		return
	if node is CanvasItem and not (node as CanvasItem).visible:
		return
	if node is HBoxContainer and node.name == "TiersBox":
		var inline_parts: PackedStringArray = PackedStringArray()
		for ch: Node in node.get_children():
			if ch is Label:
				var lt: String = (ch as Label).text.strip_edges()
				if not lt.is_empty():
					inline_parts.append(lt)
		if not inline_parts.is_empty():
			out_parts.append(" ".join(inline_parts))
		return
	if node is Label:
		var txt: String = (node as Label).text.strip_edges()
		if not txt.is_empty():
			out_parts.append(txt)
	elif node is Button:
		var btxt: String = (node as Button).text.strip_edges()
		if not btxt.is_empty():
			out_parts.append(btxt)
	for child: Node in node.get_children():
		_collect_visible_texts(child, out_parts)


func _collect_all_label_texts(node: Node, out_parts: PackedStringArray) -> void:
	if node == null:
		return
	if node is HBoxContainer and node.name == "TiersBox":
		var inline_parts: PackedStringArray = PackedStringArray()
		for ch: Node in node.get_children():
			if ch is Label:
				var lt: String = (ch as Label).text.strip_edges()
				if not lt.is_empty():
					inline_parts.append(lt)
		if not inline_parts.is_empty():
			out_parts.append(" ".join(inline_parts))
		return
	if node is Label:
		var txt: String = (node as Label).text.strip_edges()
		if not txt.is_empty():
			out_parts.append(txt)
	elif node is Button:
		var btxt: String = (node as Button).text.strip_edges()
		if not btxt.is_empty():
			out_parts.append(btxt)
	for child: Node in node.get_children():
		_collect_all_label_texts(child, out_parts)
