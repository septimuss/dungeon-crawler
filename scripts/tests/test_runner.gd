extends SceneTree

## SPEC-08 헤드리스 자동 테스트 러너.
## 실행: godot --headless --path . --script res://scripts/tests/test_runner.gd
## 모든 테스트 통과 시 exit code 0, 1건 이상 실패 시 상세 로그 출력 후 exit code 1.

var _passed: int = 0
var _failed: int = 0
var _failure_logs: Array[String] = []


func _initialize() -> void:
	call_deferred("_run_all_tests")


func _assert(condition: bool, label: String) -> void:
	if condition:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		var msg: String = "[FAIL] %s" % label
		_failure_logs.append(msg)
		printerr(msg)


func _run_all_tests() -> void:
	print("=== SPEC-08 ~ SPEC-11 Headless Unit & Integration Test Runner ===")

	# SPEC-08 suite
	test_data_db_load_and_validate()
	test_data_db_integrity_error_detection()
	test_asset_registry_fallback()
	test_party_inventory_crud_and_serialization()
	test_variable_party_size_1_to_6()
	test_save_backward_compatibility()
	await test_variable_party_ui_rendering()

	# SPEC-09 suite
	test_character_creation_no_bp()
	test_inn_level_up_and_bp_allocation()
	test_high_level_mastery_and_level_drain()
	test_class_change_basic_and_advanced()
	test_life_state_and_spell_slots()
	test_save_v1_to_v2_migration_and_field_snapshot()
	await test_growth_class_ui_controls()

	# SPEC-09.5 suite
	await test_party_manage_ui_tabs_and_status()
	await test_party_manage_ui_create_swap_remove()
	await test_party_manage_ui_f1_debug_actions()

	# SPEC-09.6 suite
	test_reserve_roster_and_save_roundtrip()
	await test_town_tavern_fixed_ui_flow()
	await test_tavern_add_remove_status_job_growth()
	await test_debug_bar_p_key_toggle_no_conflict()

	# SPEC-09.6.1 suite
	test_fixed_6_slot_no_shift_on_remove()
	await test_shared_party_bar_combat_and_town()
	await test_modal_popup_centered_layout()
	await test_standing_portrait_layering_and_left_menu_arrow()

	# SPEC-10 suite
	test_combat_range_and_priority_order()
	test_combat_reverse_ac_multihit_element_race()
	test_combat_status_buffs_and_specials()
	test_combat_ambush_hide_and_summon()
	await test_combat_two_step_steal_and_flee_wipe()
	await test_combat_repeat_preserved_after_enemy_ambush_and_auto()

	# SPEC-11 suite
	test_skill_db_schema_validation()
	test_skill_formulas_and_stack_modes()
	test_skill_conditions_and_costs()
	test_skill_combat_hooks_passive_and_reaction()
	await test_skill_active_command_and_unlock()

	print("=== TEST SUMMARY: %d passed, %d failed ===" % [_passed, _failed])
	if _failed > 0:
		printerr("--- Failures ---")
		for line: String in _failure_logs:
			printerr("  %s" % line)
		quit(1)
	else:
		quit(0)


## 1. DataDB.load_all() 성공 및 validate_all() 0 에러 검증
func test_data_db_load_and_validate() -> void:
	print("-- test_data_db_load_and_validate --")
	var db: DataDB = DataDB.new()
	var err: Error = db.load_all()
	_assert(err == OK, "DataDB.load_all() returns OK")
	_assert(db.is_loaded(), "DataDB.is_loaded() == true")

	var errors: Array[String] = db.validate_all()
	_assert(errors.is_empty(), "DataDB.validate_all() returns 0 errors (got %d: %s)" % [errors.size(), str(errors)])

	_assert(db.get_all_alignments().size() >= 3, "alignments has >= 3 entries")
	_assert(db.get_all_genders().size() >= 3, "genders has >= 3 entries")
	_assert(db.get_all_races().size() >= 2, "races has >= 2 entries")
	_assert(db.get_all_classes().size() >= 2, "classes has >= 2 entries")
	_assert(db.get_all_skills().size() >= 2, "skills has >= 2 entries")
	_assert(db.get_all_monsters_combat().size() >= 2, "monsters_combat has >= 2 entries")

	var race1: Dictionary = db.get_race("origin_01")
	_assert(String(race1.get("name_key", "")) == "RACE_ORIGIN_01_NAME", "O(1) get_race('origin_01')")
	var cls1: Dictionary = db.get_class_def("class_01")
	_assert(String(cls1.get("tier_tag", "")) == "basic", "O(1) get_class_def('class_01') tier == basic")
	var cls2: Dictionary = db.get_class_def("class_02")
	_assert(String(cls2.get("tier_tag", "")) == "advanced", "O(1) get_class_def('class_02') tier == advanced")
	var sk1: Dictionary = db.get_skill("skill_phys_mastery")
	_assert(
		String(sk1.get("trigger_phase", "")) == "on_damage_calc" and String(sk1.get("kind", "")) == "PASSIVE",
		"O(1) get_skill('skill_phys_mastery')"
	)
	var align_l: Dictionary = db.get_alignment("lawful")
	_assert(String(align_l.get("short_key", "")) == "ALIGNMENT_LAWFUL_SHORT", "O(1) get_alignment('lawful')")
	var gender_m: Dictionary = db.get_gender("male")
	_assert(String(gender_m.get("name_key", "")) == "GENDER_MALE_NAME", "O(1) get_gender('male')")
	var slime: Dictionary = db.get_monster_combat("slime")
	_assert(String(slime.get("name_key", "")) == "MONSTER_SLIME_NAME", "O(1) get_monster_combat('slime')")
	var exp_tbl: Dictionary = db.get_exp_table("table_a")
	_assert(int(exp_tbl.get("base", 0)) == 100, "get_exp_table('table_a') base == 100")
	_assert(is_equal_approx(db.get_hp_weight_modifier("origin_01", "class_01"), 1.05), "get_hp_weight_modifier('origin_01', 'class_01') == 1.05")

	var missing_race: Dictionary = db.get_race("nonexistent_race_id")
	_assert(missing_race.is_empty(), "Missing ID lookup returns empty Dictionary safely")


## 2. 잘못된 참조 및 스키마 위반 인메모리 데이터 에러 탐지 검증
func test_data_db_integrity_error_detection() -> void:
	print("-- test_data_db_integrity_error_detection --")
	var db: DataDB = DataDB.new()
	db.load_from_dicts({
		"alignments": [
			{"id": "lawful", "name_key": "ALIGNMENT_LAWFUL_NAME", "short_key": "ALIGNMENT_LAWFUL_SHORT"},
		],
		"genders": [
			{"id": "male", "name_key": "GENDER_MALE_NAME"},
		],
		"skills": [
			{
				"id": "valid_skill",
				"name_key": "SKILL_X_NAME",
				"desc_key": "SKILL_X_DESC",
				"kind": "PASSIVE",
				"trigger_phase": "on_stat_calc",
				"unlock_lv": 1,
				"cost": {"type": "none", "value": 0},
				"conditions": [],
				"modifiers": [],
			},
		],
		"races": [
			{
				"id": "broken_race",
				"name_key": "RACE_BROKEN_NAME",
				"exp_table_id": "missing_exp_table",
				"base_ac": 10,
				"base_stats": {"str": 8, "int": 8, "pie": 8, "vit": 8, "agi": 8}, # 'luc' 누락
				"max_increase_stats": {"str": 10, "int": 10, "pie": 10, "vit": 10, "agi": 10, "luc": 10},
				"hp_weight": 1.0,
				"tags": [],
				"passive_skill_ids": ["nonexistent_skill"], # 존재하지 않는 스킬
			},
		],
		"classes": [
			{
				"id": "broken_basic_class",
				"name_key": "CLASS_BROKEN_NAME",
				"tier_tag": "basic",
				"req_stats": {"str": 12}, # basic 직업은 req_stats가 비어야 함
				"allowed_alignments": ["unknown_align"], # 존재하지 않는 성향
				"allowed_genders": ["unknown_gender"], # 존재하지 않는 성별
				"hp_weight": 1.0,
				"exp_table_id": "table_a",
				"base_skill_ids": ["missing_base_skill"], # 존재하지 않는 스킬
				"mastery_skill_ids": ["missing_mastery_skill"], # 존재하지 않는 스킬
			},
		],
		"growth_weights": {
			"exp_tables": {
				"table_a": {"base": 100},
			},
		},
		"monsters_combat": [],
	})

	var errors: Array[String] = db.validate_all()
	_assert(errors.size() >= 7, "validate_all() catches all injected integrity errors (found=%d)" % errors.size())

	var joined: String = "\n".join(errors)
	_assert(joined.contains("nonexistent_skill"), "Detects unknown race passive_skill_ids")
	_assert(joined.contains("missing stat axis 'luc'"), "Detects missing 6-axis stat key 'luc'")
	_assert(joined.contains("basic tier class must have empty 'req_stats'"), "Detects non-empty req_stats on basic class")
	_assert(joined.contains("unknown_align"), "Detects unknown allowed_alignments")
	_assert(joined.contains("unknown_gender"), "Detects unknown allowed_genders")
	_assert(joined.contains("missing_base_skill"), "Detects unknown base_skill_ids")
	_assert(joined.contains("missing_mastery_skill"), "Detects unknown mastery_skill_ids")


## 3. AssetRegistry 누락 에셋 폴백 및 고해상도 규칙 검증
func test_asset_registry_fallback() -> void:
	print("-- test_asset_registry_fallback --")
	var reg: AssetRegistry = AssetRegistry.new()
	_assert(reg.use_pixel_filter == false, "AssetRegistry.use_pixel_filter == false")
	_assert(
		reg.get_recommended_texture_filter() == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
		"AssetRegistry recommends LINEAR_WITH_MIPMAPS"
	)

	var slime_tex: Texture2D = reg.get_texture("monsters", "slime")
	_assert(slime_tex != null and slime_tex.get_width() > 4, "Existing texture loads cleanly (monsters/slime)")

	var fallback_tex: Texture2D = reg.get_texture("monsters", "missing_dragon_999", false)
	_assert(fallback_tex != null and fallback_tex is Texture2D, "Missing texture (allow_null=false) returns placeholder Texture2D")
	_assert(reg.has_logged_missing("tex", "monsters", "missing_dragon_999"), "Missing texture warning logged once")

	var fallback_tex_2: Texture2D = reg.get_texture("monsters", "missing_dragon_999", false)
	_assert(fallback_tex_2 == fallback_tex, "Repeated missing lookup reuses cached placeholder")

	var nullable_tex: Texture2D = reg.get_texture("characters", "missing_npc_999", true)
	_assert(nullable_tex == null, "Missing texture (allow_null=true) returns null safely")

	var missing_audio: AudioStream = reg.get_audio("sfx", "missing_slash_999")
	_assert(missing_audio == null, "Missing audio returns null (silent fallback)")

	reg.clear_cache()
	_assert(not reg.has_logged_missing("tex", "monsters", "missing_dragon_999"), "clear_cache() resets missing log cache")


## 4. PartyInventory CRUD, 용량 제한 및 직렬화 라운드트립 검증
func test_party_inventory_crud_and_serialization() -> void:
	print("-- test_party_inventory_crud_and_serialization --")
	var inv: PartyInventory = PartyInventory.new()
	inv.max_capacity = 3

	var signal_count: Array[int] = [0]
	inv.inventory_changed.connect(func() -> void: signal_count[0] += 1)

	var id1: String = inv.add_item("item_potion", 3, true, {"rarity": "common"})
	var id2: String = inv.add_item("item_sword", 1, false, {"plus": 2})
	var id3: String = inv.add_item("item_potion", 2, true, {})
	_assert(not id1.is_empty() and not id2.is_empty() and not id3.is_empty(), "Added 3 items within capacity")
	_assert(id1 != id2 and id2 != id3, "Each item gets unique instance_id")
	_assert(inv.get_used_slots() == 3 and not inv.has_space(1), "Inventory full at max_capacity=3")

	var overflow_id: String = inv.add_item("item_overflow", 1)
	_assert(overflow_id.is_empty() and inv.get_used_slots() == 3, "Capacity overflow rejected cleanly")

	var found_potions: Array[Dictionary] = inv.find_items_by_id("item_potion")
	_assert(found_potions.size() == 2, "find_items_by_id('item_potion') returns 2 entries")

	var sword_entry: Dictionary = inv.get_item(id2)
	_assert(
		bool(sword_entry.get("identified", true)) == false and int((sword_entry.get("meta", {}) as Dictionary).get("plus", 0)) == 2,
		"get_item preserves identified=false and meta"
	)

	_assert(inv.remove_item(id1, 1), "remove_item decrements quantity 3 -> 2")
	_assert(int(inv.get_item(id1).get("quantity", 0)) == 2, "Quantity updated to 2")
	_assert(not inv.remove_item(id1, 5), "remove_item rejects quantity > owned")
	_assert(inv.remove_item(id1, 2), "remove_item removes entry when quantity reaches 0")
	_assert(inv.get_item(id1).is_empty() and inv.get_used_slots() == 2 and inv.has_space(1), "Slot freed after full removal")

	# Serialization roundtrip
	var serialized: Dictionary = inv.to_dict()
	var restored: PartyInventory = PartyInventory.new()
	restored.from_dict(serialized)
	_assert(restored.max_capacity == 3 and restored.get_used_slots() == 2, "Roundtrip preserves max_capacity & slot count")
	var restored_sword: Dictionary = restored.get_item(id2)
	_assert(
		String(restored_sword.get("item_id", "")) == "item_sword"
		and bool(restored_sword.get("identified", true)) == false
		and int((restored_sword.get("meta", {}) as Dictionary).get("plus", 0)) == 2,
		"Roundtrip preserves item_id, identified, and meta"
	)

	var post_load_id: String = restored.add_item("item_herb", 1)
	_assert(not post_load_id.is_empty() and post_load_id != id2 and post_load_id != id3, "Post-load add_item generates non-colliding instance_id")
	_assert(signal_count[0] >= 5, "inventory_changed signal fired on mutations")


## 5. 1~6인 가변 파티 구성, 전열/후열 판정, 인원 제한, 전멸 판정 검증
func test_variable_party_size_1_to_6() -> void:
	print("-- test_variable_party_size_1_to_6 --")
	var pm: PartyManager = PartyManager.new()

	# 1인 파티
	var ch1: CharacterData = _make_test_char("solo_1", "Solo1", 30)
	_assert(pm.add_member(ch1) and pm.get_party_size() == 1, "1-member party created")
	_assert(pm.is_front_row(0) and not pm.is_back_row(0), "1-member party: slot 0 is front row")
	_assert(not pm.is_front_row(6) and not pm.is_back_row(6), "Out-of-bounds slot 6 is neither row")
	_assert(not pm.remove_member(0), "MIN_PARTY_SIZE=1 prevents removing last member by default")
	_assert(not pm.is_party_wiped(), "1-member alive party is not wiped")
	ch1.chp = 0
	_assert(pm.is_party_wiped(), "1-member dead party is wiped")
	ch1.chp = 30

	# 3인 파티
	_assert(pm.add_member(_make_test_char("m2", "M2", 30)), "Added member 2")
	_assert(pm.add_member(_make_test_char("m3", "M3", 30)), "Added member 3")
	_assert(pm.get_party_size() == 3, "3-member party size == 3")
	_assert(pm.is_front_row(0) and pm.is_front_row(1) and pm.is_front_row(2), "3-member party: slots 0..2 all front row")
	_assert(not pm.is_back_row(2) and pm.is_back_row(3) and not pm.is_front_row(3), "Fixed 6-slot rule: slot 3 is back row regardless of emptiness")
	_assert(pm.swap_members(0, 2) and pm.party_members[0].id == "m3" and pm.party_members[2].id == "solo_1", "swap_members(0, 2) works")

	# 6인 파티 & 7인 거부
	_assert(pm.add_member(_make_test_char("m4", "M4", 30)), "Added member 4")
	_assert(pm.add_member(_make_test_char("m5", "M5", 30)), "Added member 5")
	_assert(pm.add_member(_make_test_char("m6", "M6", 30)), "Added member 6")
	_assert(pm.get_party_size() == 6, "6-member party size == 6")
	_assert(not pm.add_member(_make_test_char("m7", "M7", 30)) and pm.get_party_size() == 6, "7th member rejected (MAX_PARTY_SIZE=6)")
	_assert(pm.is_front_row(0) and pm.is_front_row(2) and not pm.is_front_row(3), "6-member party: 0..2 front row")
	_assert(pm.is_back_row(3) and pm.is_back_row(4) and pm.is_back_row(5), "6-member party: 3..5 back row")

	# 멤버 제거
	_assert(pm.remove_member(5) and pm.get_party_size() == 5, "remove_member(5) reduces 6 -> 5")

	# 전원 사망 및 빈 파티 전멸 판정
	for m: CharacterData in pm.party_members:
		m.chp = 0
	_assert(pm.is_party_wiped(), "All dead members -> is_party_wiped() == true")
	pm.clear_party()
	_assert(pm.is_party_wiped(), "Empty party_members -> is_party_wiped() == true")

	pm.free()


## 6. 구버전 save.json (party_inventory 누락) 하위 호환 마이그레이션 검증
func test_save_backward_compatibility() -> void:
	print("-- test_save_backward_compatibility --")
	var gs: GameState = GameState.new()
	var pm: PartyManager = PartyManager.new()
	var sm: SaveManager = SaveManager.new()
	sm.game_state = gs
	sm.party_manager = pm

	# 사전 상태에 인벤토리 아이템을 채워두고 구버전 세이브 로드 시 안전 초기화되는지 확인
	pm.init_default_party()
	pm.party_inventory.add_item("pre_existing_item", 1)
	_assert(pm.party_inventory.get_used_slots() == 1, "Pre-populated inventory has 1 item")

	var legacy_save_dict: Dictionary = {
		"version": 1,
		"gold": 250,
		"party": [
			{"id": "fighter_1", "display_name": "전사1", "level": 2, "exp": 120, "mhp": 48, "chp": 40, "atk": 12, "dex": 10},
			{"id": "mage", "display_name": "마법사", "level": 2, "exp": 110, "mhp": 30, "chp": 25, "atk": 13, "dex": 11},
		],
		"explored_tiles": {"1": [[1, 1], [2, 1]]},
		"triggered_events": ["met_floor1_guide"],
	}

	_assert(sm.from_dict(legacy_save_dict), "SaveManager.from_dict() loads legacy save without party_inventory")
	_assert(pm.get_party_size() == 2, "Legacy 2-member party restored cleanly")
	_assert(pm.gold == 250, "Legacy gold restored (250)")
	_assert(pm.party_inventory.get_used_slots() == 0, "Missing party_inventory migrated to clean empty PartyInventory")
	_assert(gs.has_triggered_event("met_floor1_guide"), "Legacy triggered_events restored")

	# 신규 세이브 포맷 라운드트립 (party_inventory 포함)
	var saved_item_id: String = pm.party_inventory.add_item("item_torch", 4, true, {"burn": 10})
	var new_payload: Dictionary = sm.to_dict()
	_assert(new_payload.has("party_inventory"), "SaveManager.to_dict() includes party_inventory")

	pm.party_inventory.clear()
	_assert(sm.from_dict(new_payload), "SaveManager.from_dict() reloads new save format")
	_assert(pm.party_inventory.get_used_slots() == 1, "party_inventory restored with 1 slot")
	_assert(int(pm.party_inventory.get_item(saved_item_id).get("quantity", 0)) == 4, "Restored item quantity == 4")

	sm.free()
	pm.free()
	gs.free()


## 7. 1~6인 가변 파티 UI(TownUI, CombatUI) 통합 렌더링 및 범위 초과 방지 검증
func test_variable_party_ui_rendering() -> void:
	print("-- test_variable_party_ui_rendering --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_assert(main_packed != null, "main.tscn loaded for variable party UI test")
	if main_packed == null:
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var gs: Node = main.get_node("GameState")
	var pm: Node = main.get_node("PartyManager")
	var combat_mgr: Node = main.get_node("CombatManager")
	var transition: Node = main.get_node("ScreenTransition")
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var combat_ui: Control = main.get_node("DebugHUD/CombatUI") as Control

	_assert(gs.data_db != null and gs.data_db.is_loaded(), "GameState owns loaded DataDB without new Autoload")
	_assert(gs.data_db.validate_all().is_empty(), "Runtime GameState.data_db validates with 0 errors")
	_assert(gs.asset_registry != null and gs.asset_registry.use_pixel_filter == false, "Runtime GameState.asset_registry ready")

	# 6인 -> 3인 -> 1인 UI 카드 표시 개수 확인
	_assert(_count_visible_cards(town_ui._party_cards) == 6, "[TownUI] 6-member party shows 6 cards")
	_assert(_count_visible_cards(combat_ui._party_cards) == 6, "[CombatUI] 6-member party shows 6 cards")

	while pm.get_party_size() > 3:
		pm.remove_member(pm.get_party_size() - 1)
	_assert(_count_visible_cards(town_ui._party_cards) == 3, "[TownUI] 3-member party shows 3 cards")
	_assert(_count_visible_cards(combat_ui._party_cards) == 3, "[CombatUI] 3-member party shows 3 cards")

	while pm.get_party_size() > 1:
		pm.remove_member(pm.get_party_size() - 1)
	_assert(_count_visible_cards(town_ui._party_cards) == 1, "[TownUI] 1-member party shows 1 card")
	_assert(_count_visible_cards(combat_ui._party_cards) == 1, "[CombatUI] 1-member party shows 1 card")

	# 1인 파티 전투 진입 및 턴 실행 (인덱스 초과 없이 정상 동작)
	var dtc_preset: Resource = transition.get_preset(&"dungeon_to_combat")
	var ctd_preset: Resource = transition.get_preset(&"combat_to_dungeon")
	dtc_preset.enabled = false
	ctd_preset.enabled = false
	combat_mgr.encounter_banner_duration = 0.0
	combat_mgr.action_delay = 0.0
	combat_mgr.log_line_delay = 0.0
	combat_mgr.flee_chance = 1.0

	_assert(combat_mgr.start_combat(["slime"]), "[Combat] 1-member party combat started")
	await process_frame
	_assert(_count_visible_cards(combat_ui._party_cards) == 1, "[CombatUI] 1-member party bar active during combat")
	combat_mgr.submit_command(3) # FLEE
	await process_frame
	_assert(gs.current_mode == 0, "[Combat] 1-member party fled safely back to EXPLORE")

	dtc_preset.enabled = true
	ctd_preset.enabled = true
	main.queue_free()
	await process_frame


## =========================================================
## SPEC-09 단위 및 통합 테스트
## =========================================================

## 8. 캐릭터 생성 시 BP 0, 종족 base_stats 일치, ALIVE, 이노센트 확인
func test_character_creation_no_bp() -> void:
	print("-- test_character_creation_no_bp --")
	var db: DataDB = DataDB.new()
	_assert(db.load_all() == OK, "[SPEC-09] DataDB loaded for character creation")
	var gs: GrowthSystem = GrowthSystem.new()

	var ch: CharacterData = gs.create_character("HeroA", "origin_01", "class_01", "lawful", "male", db)
	_assert(ch != null, "create_character succeeds for basic class")
	_assert(ch.unspent_bp == 0, "Created character has unspent_bp == 0 (no creation BP)")
	_assert(ch.life_state == CharacterData.LifeState.ALIVE and ch.is_alive(), "Created character is ALIVE")
	_assert(ch.is_innocent() and ch.class_change_count == 0, "Created character is innocent (class_change_count == 0)")
	_assert(ch.level == 1 and ch.exp == 0 and ch.mhp >= 10 and ch.hp == ch.mhp, "Initial level/exp/mhp/hp valid")

	var race_def: Dictionary = db.get_race("origin_01")
	var base_stats: Dictionary = race_def.get("base_stats", {}) as Dictionary
	var stats_match: bool = true
	for k: String in CharacterData.STAT_KEYS:
		if ch.get_stat(k) != int(base_stats[k]):
			stats_match = false
	_assert(stats_match, "Created character stats exactly match race base_stats across all 6 axes")

	# 종족 초기 스탯이 미달하는 advanced 직업(class_02)으로 직접 생성 시 거부 확인
	var invalid_adv: CharacterData = gs.create_character("TooEarly", "origin_01", "class_02", "lawful", "male", db)
	_assert(invalid_adv == null, "Advanced class creation rejected when base_stats < req_stats")


## 9. 여관 레벨업(고정 BP 적립, MHP 누적 가산) 및 BP 상한 내 배분 검증
func test_inn_level_up_and_bp_allocation() -> void:
	print("-- test_inn_level_up_and_bp_allocation --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var gs: GrowthSystem = GrowthSystem.new()

	var ch: CharacterData = gs.create_character("Grower", "origin_01", "class_01", "neutral", "female", db)
	var mhp_before: int = ch.mhp
	var req_lv4: int = gs.get_required_exp_for_level(4, ch.race_id, ch.class_id, db)
	ch.exp = req_lv4

	var res: Dictionary = gs.process_inn_level_up(ch, db)
	_assert(bool(res.get("leveled_up", false)), "process_inn_level_up triggers level-up")
	_assert(int(res.get("levels_gained", 0)) == 3 and ch.level == 4, "Multi-level up 1 -> 4 (3 levels gained)")
	_assert(int(res.get("bp_gained", 0)) == 3 and ch.unspent_bp == 3, "Fixed BP gained == 3")
	_assert(int(res.get("mhp_gained", 0)) > 0 and ch.mhp == mhp_before + int(res.get("mhp_gained", 0)), "MHP cumulatively added without decrease")
	_assert(ch.chp == ch.mhp, "HP refilled to new MHP on inn level-up")

	var str_before: int = ch.get_stat("str")
	_assert(gs.allocate_bp(ch, "str", 2, db), "allocate_bp +2 STR succeeds")
	_assert(ch.get_stat("str") == str_before + 2 and ch.unspent_bp == 1, "STR increased by 2 and unspent_bp == 1")
	_assert(not gs.allocate_bp(ch, "str", 5, db), "allocate_bp rejects amount > unspent_bp")

	# 종족 상한(base_stat + max_increase_stat = 9 + 10 = 19) 테스트
	var cap_str: int = ch.get_stat_cap("str", db)
	_assert(cap_str == 19, "origin_01 STR cap == 19 (9 + 10)")
	ch.unspent_bp = 50
	var to_cap: int = cap_str - ch.get_stat("str")
	_assert(gs.allocate_bp(ch, "str", to_cap, db) and ch.get_stat("str") == cap_str, "allocate_bp succeeds right up to stat cap")
	_assert(not gs.allocate_bp(ch, "str", 1, db) and ch.get_stat("str") == cap_str, "allocate_bp rejects allocation exceeding stat cap")


## 10. 초고레벨(Lv 1000+) EXP/마스터리 sqrt 스케일링 및 레벨 하락(Level Drain) 검증
func test_high_level_mastery_and_level_drain() -> void:
	print("-- test_high_level_mastery_and_level_drain --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var gs: GrowthSystem = GrowthSystem.new()

	var exp_1000: int = gs.get_required_exp_for_level(1000, "origin_01", "class_01", db)
	var exp_1001: int = gs.get_required_exp_for_level(1001, "origin_01", "class_01", db)
	var exp_1500: int = gs.get_required_exp_for_level(1500, "origin_01", "class_01", db)
	_assert(exp_1000 > 0 and exp_1001 > exp_1000 and exp_1500 > exp_1001, "Lv 1000+ EXP strictly monotonic without overflow")

	_assert(is_equal_approx(gs.calc_mastery_bonus(9, 10, 2.5), 0.0), "Mastery bonus is 0.0 below unlock_lv")
	var expected_1010: float = sqrt(1000.0) * 2.5
	_assert(is_equal_approx(gs.calc_mastery_bonus(1010, 10, 2.5), expected_1010), "Mastery sqrt(Lv - unlock_lv) * coeff accurate at Lv 1010")
	_assert(is_equal_approx(gs.calc_mastery_bonus(1010, 10, 2.5, 50.0), 50.0), "Mastery bonus respects optional cap")

	var ch: CharacterData = gs.create_character("Drained", "origin_01", "class_01", "lawful", "male", db)
	ch.exp = gs.get_required_exp_for_level(15, ch.race_id, ch.class_id, db)
	gs.process_inn_level_up(ch, db)
	_assert(ch.level == 15, "Leveled up to Lv 15 before drain")

	var drain_res: Dictionary = gs.apply_level_drain(ch, 7, db)
	_assert(ch.level == 8 and int(drain_res.get("new_level", 0)) == 8, "Level drain 15 -> 8")
	_assert(
		ch.exp == gs.get_required_exp_for_level(8, ch.race_id, ch.class_id, db),
		"EXP adjusted to Lv 8 minimum required EXP"
	)
	_assert(bool(drain_res.get("mastery_unlocked", true)) == false, "Mastery re-evaluated as locked below unlock_lv=10")

	gs.apply_level_drain(ch, 999, db)
	_assert(ch.level == 1 and ch.exp == 0, "Level drain never drops below Lv 1 (EXP == 0)")


## 11. 전직(basic / advanced) 조건 검증 및 전직 실행 결과 검증
func test_class_change_basic_and_advanced() -> void:
	print("-- test_class_change_basic_and_advanced --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var gs: GrowthSystem = GrowthSystem.new()
	var cc: ClassChangeSystem = ClassChangeSystem.new()

	var ch: CharacterData = gs.create_character("Knight", "origin_01", "class_01", "lawful", "male", db)
	var pre_check: Dictionary = cc.can_change_class(ch, "class_02", db)
	_assert(not bool(pre_check.get("ok", true)), "Advanced class_02 rejected before meeting req_stats")
	_assert((pre_check.get("reasons", []) as Array).size() >= 3, "Returns stat deficit reasons (STR/PIE/VIT)")

	# 성향 제한 검사
	var evil_ch: CharacterData = gs.create_character("Dark", "origin_01", "class_01", "evil", "male", db)
	evil_ch.stats["str"] = 15
	evil_ch.stats["pie"] = 15
	evil_ch.stats["vit"] = 15
	var evil_check: Dictionary = cc.can_change_class(evil_ch, "class_02", db)
	_assert(not bool(evil_check.get("ok", true)), "Advanced class_02 rejects disallowed alignment 'evil'")

	# 레벨업 + BP 배분으로 요구 스탯(STR 12, PIE 11, VIT 11) 충족 후 전직
	ch.exp = gs.get_required_exp_for_level(10, ch.race_id, ch.class_id, db)
	gs.process_inn_level_up(ch, db)
	ch.unspent_bp += 10
	_assert(gs.allocate_bp(ch, "str", 3, db), "BP +3 STR (9 -> 12)")
	_assert(gs.allocate_bp(ch, "pie", 3, db), "BP +3 PIE (8 -> 11)")
	_assert(gs.allocate_bp(ch, "vit", 2, db), "BP +2 VIT (9 -> 11)")

	var kept_mhp: int = ch.mhp
	var kept_bp: int = ch.unspent_bp
	var ok_check: Dictionary = cc.can_change_class(ch, "class_02", db)
	_assert(bool(ok_check.get("ok", false)), "Advanced class_02 eligible after BP allocation")
	_assert(cc.change_class(ch, "class_02", db), "change_class to class_02 succeeds")

	_assert(ch.class_id == "class_02", "class_id updated to class_02")
	_assert(ch.level == 1 and ch.exp == 0, "Level reset to 1 and EXP reset to 0")
	_assert(ch.mhp == kept_mhp, "MHP preserved after class change")
	_assert(ch.unspent_bp == kept_bp, "Remaining unspent_bp preserved after class change")
	_assert(ch.class_change_count == 1 and not ch.is_innocent(), "class_change_count == 1 and is_innocent() == false")

	var race_base: Dictionary = db.get_race("origin_01").get("base_stats", {}) as Dictionary
	var restored_ok: bool = true
	for k: String in CharacterData.STAT_KEYS:
		if ch.get_stat(k) != int(race_base[k]):
			restored_ok = false
	_assert(restored_ok, "6-axis stats restored to race base_stats upon class change")

	# basic 직업(class_01)으로는 요구 스탯 없이 즉시 전직 가능
	var basic_check: Dictionary = cc.can_change_class(ch, "class_01", db)
	_assert(bool(basic_check.get("ok", false)), "Basic class_01 requires no req_stats")
	_assert(cc.change_class(ch, "class_01", db) and ch.class_change_count == 2, "Changed back to basic class_01 (count == 2)")


## 12. 생사 2단계(ALIVE/DEAD) 및 계통별 1~7단계(최대 9회) 주문 슬롯 검증
func test_life_state_and_spell_slots() -> void:
	print("-- test_life_state_and_spell_slots --")
	var ch: CharacterData = CharacterData.new()
	ch.mhp = 40
	ch.chp = 40
	var stats_before: Dictionary = ch.stats.duplicate(true)

	ch.set_dead()
	_assert(ch.life_state == CharacterData.LifeState.DEAD and ch.hp == 0 and not ch.is_alive(), "set_dead() switches to DEAD with 0 HP")
	ch.revive(1)
	_assert(ch.life_state == CharacterData.LifeState.ALIVE and ch.hp == 1 and ch.is_alive(), "revive(1) restores ALIVE with 1 HP")
	_assert(ch.stats == stats_before and ch.level == 1, "ALIVE <-> DEAD causes zero stat or level penalty")

	# 계통별 1~7단계 슬롯 (최대 9 클램프)
	ch.set_spell_slot("arcane", 1, 15) # 9로 클램프되어야 함
	_assert(int(ch.get_spell_slot("arcane", 1).get("max", 0)) == 9, "Spell slot max clamped to 9")
	_assert(ch.consume_spell_slot("arcane", 1, false), "consume_spell_slot decrements current (9 -> 8)")
	_assert(int(ch.get_spell_slot("arcane", 1).get("current", 0)) == 8, "Tier 1 current == 8")
	ch.restore_all_spell_slots()
	_assert(int(ch.get_spell_slot("arcane", 1).get("current", 0)) == 9, "restore_all_spell_slots restores current to max")

	# forgets_on_use == true 검증 (7단계 1회용 주문)
	ch.set_spell_slot("divine", 7, 1, 1)
	_assert(ch.consume_spell_slot("divine", 7, true), "consume_spell_slot with forgets_on_use=true succeeds")
	_assert(
		int(ch.get_spell_slot("divine", 7).get("current", -1)) == 0
		and int(ch.get_spell_slot("divine", 7).get("max", -1)) == 0,
		"forgets_on_use reduces both current and max"
	)
	ch.restore_all_spell_slots()
	_assert(int(ch.get_spell_slot("divine", 7).get("current", -1)) == 0, "Forgotten spell slot is NOT restored after rest")
	_assert(not ch.consume_spell_slot("divine", 7, false), "Consuming empty slot returns false")


## 13. SaveManager v1 -> v2 마이그레이션, v2 JSON 라운드트립 및 필드 진입 스냅샷 훅 검증
func test_save_v1_to_v2_migration_and_field_snapshot() -> void:
	print("-- test_save_v1_to_v2_migration_and_field_snapshot --")
	var gs: GameState = GameState.new()
	var pm: PartyManager = PartyManager.new()
	var sm: SaveManager = SaveManager.new()
	sm.game_state = gs
	sm.party_manager = pm
	sm.snapshot_path = "" # 메모리 전용 스냅샷 검증

	_assert(SaveManager.SAVE_VERSION == 2, "SaveManager.SAVE_VERSION == 2")

	# 구버전 v1 세이브 로드 (신규 v2 캐릭터 필드 및 party_inventory 모두 누락)
	var v1_save: Dictionary = {
		"version": 1,
		"gold": 180,
		"party": [
			{"id": "fighter_1", "display_name": "전사1", "level": 3, "exp": 400, "mhp": 54, "chp": 35, "atk": 14, "dex": 11},
		],
		"explored_tiles": {"1": [[1, 1]]},
		"triggered_events": ["ev_old"],
	}
	_assert(sm.from_dict(v1_save), "SaveManager loads v1 save cleanly")
	var migrated: CharacterData = pm.party_members[0]
	_assert(migrated.race_id == "origin_01" and migrated.class_id == "class_01", "v1 migration sets default race_id & class_id")
	_assert(migrated.life_state == CharacterData.LifeState.ALIVE and migrated.unspent_bp == 0, "v1 migration sets ALIVE & unspent_bp=0")
	_assert(pm.party_inventory.get_used_slots() == 0, "v1 migration initializes empty party_inventory")

	# v2 필드 채우고 JSON 문자열 직렬화 -> 역직렬화 라운드트립
	migrated.race_id = "origin_02"
	migrated.class_id = "class_02"
	migrated.alignment_id = "lawful"
	migrated.gender_id = "female"
	migrated.tags = ["humanoid", "arcane_affinity"]
	migrated.stats["str"] = 14
	migrated.unspent_bp = 4
	migrated.class_change_count = 2
	migrated.set_spell_slot("divine", 1, 5, 3)
	migrated.equipped_slots["weapon"] = "inv_000001"
	var inv_id: String = pm.party_inventory.add_item("item_longsword", 1, true, {"plus": 1})

	var v2_payload: Dictionary = sm.to_dict()
	_assert(int(v2_payload.get("version", 0)) == 2, "SaveManager.to_dict() emits version == 2")
	var json_str: String = JSON.stringify(v2_payload)
	var reparsed: Dictionary = JSON.parse_string(json_str) as Dictionary

	pm.init_default_party()
	_assert(sm.from_dict(reparsed), "SaveManager reloads v2 JSON roundtrip")
	var reloaded: CharacterData = pm.party_members[0]
	_assert(
		reloaded.race_id == "origin_02"
		and reloaded.class_id == "class_02"
		and reloaded.alignment_id == "lawful"
		and reloaded.gender_id == "female"
		and reloaded.get_stat("str") == 14
		and reloaded.unspent_bp == 4
		and reloaded.class_change_count == 2
		and int(reloaded.get_spell_slot("divine", 1).get("current", 0)) == 3
		and String(reloaded.equipped_slots.get("weapon", "")) == "inv_000001"
		and pm.party_inventory.get_item(inv_id).get("item_id", "") == "item_longsword",
		"v2 JSON roundtrip preserves all SPEC-09 character & inventory fields"
	)

	# 필드 진입 스냅샷 저장 -> 상태 변조 -> 복원 검증
	sm.save_field_entry_snapshot(false)
	_assert(sm.has_field_entry_snapshot(), "save_field_entry_snapshot() stores snapshot")

	pm.gold = 0
	pm.party_members[0].set_dead()
	pm.party_inventory.clear()
	_assert(pm.is_party_wiped() and pm.gold == 0 and pm.party_inventory.get_used_slots() == 0, "Party mutated to wiped state")

	_assert(sm.restore_field_entry_snapshot(), "restore_field_entry_snapshot() succeeds")
	_assert(
		pm.gold == 180
		and pm.party_members[0].is_alive()
		and pm.party_members[0].chp == 35
		and pm.party_inventory.get_used_slots() == 1,
		"Field entry snapshot restores exact gold, alive HP, and inventory"
	)

	sm.free()
	pm.free()
	gs.free()


## 14. Growth/Class 탭 키보드(WASD/Enter/Space) 및 is_transitioning 차단 통합 검증 (SPEC-09 호환)
func test_growth_class_ui_controls() -> void:
	print("-- test_growth_class_ui_controls --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "main.tscn loaded for GrowthClassUI test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var gs: Node = main.get_node("GameState")
	var pm: Node = main.get_node("PartyManager")
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control

	var ch0: CharacterData = pm.party_members[0]
	ch0.unspent_bp = 2
	var str_before: int = ch0.get_stat("str")

	town_ui.on_party_manage_pressed(1)
	var growth_ui: Control = town_ui._party_manage_ui
	_assert(growth_ui != null and growth_ui.is_panel_open(), "[GrowthClassUI] opened from TownUI")

	# is_transitioning 동안 입력 차단 확인
	gs.set_transitioning(true)
	growth_ui._input(_make_key_event(KEY_ENTER))
	_assert(growth_ui.get_focus_column() == 0, "[GrowthClassUI] is_transitioning blocks Enter input")
	gs.set_transitioning(false)

	# Enter -> ACTION_LIST 진입, 첫 항목(STR +1 BP) Enter로 배분
	growth_ui._input(_make_key_event(KEY_ENTER))
	_assert(growth_ui.get_focus_column() == 1, "[GrowthClassUI] Enter enters ACTION_LIST")
	growth_ui._input(_make_key_event(KEY_ENTER))
	_assert(ch0.get_stat("str") == str_before + 1 and ch0.unspent_bp == 1, "[GrowthClassUI] Enter allocates +1 BP to STR")

	# Space -> MEMBER_LIST 복귀, Space -> 패널 닫기
	growth_ui._input(_make_key_event(KEY_SPACE))
	_assert(growth_ui.get_focus_column() == 0 and growth_ui.is_panel_open(), "[GrowthClassUI] Space backs out to MEMBER_LIST")
	growth_ui._input(_make_key_event(KEY_SPACE))
	_assert(not growth_ui.is_panel_open(), "[GrowthClassUI] Space closes panel back to TownUI")

	main.queue_free()
	await process_frame


## 15. PartyManageUI 3탭 전환, STATUS 표시 및 is_transitioning 차단 검증 (SPEC-09.5)
func test_party_manage_ui_tabs_and_status() -> void:
	print("-- test_party_manage_ui_tabs_and_status --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "main.tscn loaded for PartyManageUI tabs test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var gs: Node = main.get_node("GameState")
	var pm: Node = main.get_node("PartyManager")
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control

	var pm_btn: Button = town_ui._party_manage_btn as Button
	_assert(
		pm_btn != null and not pm_btn.text.is_empty() and pm_btn.text != "UI_TOWN_PARTY_MANAGE",
		"[PartyManageUI] TownUI button localized text loaded"
	)

	# 주문 슬롯 표시 확인을 위해 0번 멤버에 테스트 슬롯 부여 (max=3, current=2)
	var ch0: CharacterData = pm.party_members[0]
	ch0.set_spell_slot("mage", 1, 3, 2)

	town_ui.on_party_manage_pressed()
	var pm_ui: Control = town_ui._party_manage_ui
	_assert(pm_ui != null and pm_ui.is_panel_open(), "[PartyManageUI] panel opens from TownUI")
	_assert(int(pm_ui.get_current_tab()) == 0, "[PartyManageUI] default tab is STATUS (0)")
	_assert(not pm_ui.is_debug_bar_visible(), "[PartyManageUI] debug bar hidden by default")

	# STATUS 탭 내용 검증 (이름, 6축 스탯/상한, HP, 주문 슬롯)
	var summary: String = pm_ui.get_status_summary_text()
	_assert(summary.contains(ch0.display_name), "[PartyManageUI] STATUS shows character display_name")
	_assert(summary.contains("STR:") and summary.contains("LUC:") and summary.contains("/"), "[PartyManageUI] STATUS shows 6-axis stats with race caps")
	_assert(summary.contains("HP:") and summary.contains("EXP:"), "[PartyManageUI] STATUS shows HP and EXP")
	_assert(summary.contains("T1:2/3"), "[PartyManageUI] STATUS shows tier 1-7 spell slots")

	# A/D 및 숫자키 1~3으로 3탭 전환 검증
	pm_ui._input(_make_key_event(KEY_D))
	_assert(int(pm_ui.get_current_tab()) == 1, "[PartyManageUI] D switches STATUS -> GROWTH_CLASS (1)")
	pm_ui._input(_make_key_event(KEY_D))
	_assert(int(pm_ui.get_current_tab()) == 2, "[PartyManageUI] D switches GROWTH_CLASS -> PARTY (2)")
	pm_ui._input(_make_key_event(KEY_A))
	_assert(int(pm_ui.get_current_tab()) == 1, "[PartyManageUI] A switches PARTY -> GROWTH_CLASS (1)")
	pm_ui._input(_make_key_event(KEY_3))
	_assert(int(pm_ui.get_current_tab()) == 2, "[PartyManageUI] Key 3 switches to PARTY (2)")
	pm_ui._input(_make_key_event(KEY_1))
	_assert(int(pm_ui.get_current_tab()) == 0, "[PartyManageUI] Key 1 switches to STATUS (0)")

	# is_transitioning == true 동안 탭 전환/디버그/닫기 모두 차단
	gs.set_transitioning(true)
	pm_ui._input(_make_key_event(KEY_D))
	pm_ui._input(_make_key_event(KEY_2))
	pm_ui._input(_make_key_event(KEY_F1))
	pm_ui._input(_make_key_event(KEY_SPACE))
	_assert(int(pm_ui.get_current_tab()) == 0, "[PartyManageUI] is_transitioning blocks tab switching")
	_assert(not pm_ui.is_debug_bar_visible(), "[PartyManageUI] is_transitioning blocks F1 debug toggle")
	_assert(pm_ui.is_panel_open(), "[PartyManageUI] is_transitioning blocks Space close")
	gs.set_transitioning(false)

	# Space로 정상 닫기
	pm_ui._input(_make_key_event(KEY_SPACE))
	_assert(not pm_ui.is_panel_open(), "[PartyManageUI] Space closes panel after transition ends")

	main.queue_free()
	await process_frame


## 16. PartyManageUI 신규 캐릭터 생성(BP 0), 순서 교체, 6인 상한 / 1인 하한 보호 검증 (SPEC-09.5)
func test_party_manage_ui_create_swap_remove() -> void:
	print("-- test_party_manage_ui_create_swap_remove --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "main.tscn loaded for PartyManageUI party management test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var gs: Node = main.get_node("GameState")
	var pm: Node = main.get_node("PartyManager")
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var db: DataDB = gs.data_db

	town_ui.on_party_manage_pressed(2) # Tab.PARTY
	var pm_ui: Control = town_ui._party_manage_ui
	_assert(int(pm_ui.get_current_tab()) == 2, "[PartyManageUI] opened directly on PARTY tab")

	# 6인 상한일 때 캐릭터 생성 폼 진입 차단
	_assert(pm.get_party_size() == 6, "[PartyManageUI] initial party size is 6")
	_assert(not pm_ui.open_create_form(), "[PartyManageUI] blocks create form at MAX_PARTY_SIZE (6)")

	# 1인까지 멤버 제거 가능, 1인일 때 MIN_PARTY_SIZE 보호
	var removed_all_extra: bool = true
	for _i: int in range(5):
		if not pm_ui.remove_selected_member():
			removed_all_extra = false
	_assert(removed_all_extra and pm.get_party_size() == 1, "[PartyManageUI] removed 5 members down to 1")
	_assert(not pm_ui.remove_selected_member() and pm.get_party_size() == 1, "[PartyManageUI] MIN_PARTY_SIZE=1 protects last member")

	# 신규 캐릭터 생성 서브패널 열기 및 생성 (BP = 0, 종족 base_stats)
	_assert(pm_ui.open_create_form(), "[PartyManageUI] opens create form when party size < 6")
	_assert(int(pm_ui.get_focus_area()) == 3, "[PartyManageUI] focus enters CREATE_FORM (3)")
	var created: CharacterData = pm_ui.confirm_create_character("TestNewbie")
	_assert(created != null, "[PartyManageUI] confirm_create_character succeeds")
	if created != null:
		_assert(created.display_name == "TestNewbie", "[PartyManageUI] created character has requested name")
		_assert(created.unspent_bp == 0 and created.level == 1, "[PartyManageUI] created character has BP=0 and Lv.1")
		_assert(created.is_innocent(), "[PartyManageUI] created character starts innocent")
		var race_def: Dictionary = db.get_race(created.race_id)
		var base_stats: Dictionary = race_def.get("base_stats", {})
		var all_base_match: bool = true
		for stat_id: String in CharacterData.STAT_KEYS:
			if created.get_stat(stat_id) != int(base_stats.get(stat_id, 0)):
				all_base_match = false
		_assert(all_base_match, "[PartyManageUI] created character 6-axis stats match race base_stats")
	_assert(pm.get_party_size() == 2, "[PartyManageUI] party size increased to 2 after creation")

	# 전열/후열 순서 교체 (swap_members) 및 TownUI 즉시 동기화 확인
	var name_slot0: String = pm.party_members[0].display_name
	var name_slot1: String = pm.party_members[1].display_name
	_assert(pm_ui.start_swap_mode(), "[PartyManageUI] start_swap_mode succeeds with 2 members")
	_assert(pm_ui.confirm_swap_with(0), "[PartyManageUI] confirm_swap_with swaps slot 1 and slot 0")
	_assert(
		pm.party_members[0].display_name == name_slot1 and pm.party_members[1].display_name == name_slot0,
		"[PartyManageUI] party_members order swapped correctly"
	)
	_assert(_count_visible_cards(town_ui._party_cards) == 2, "[PartyManageUI] TownUI shows 2 visible cards")
	var first_occ_slot: int = pm.get_occupied_slot_indices()[0]
	var card0_name: String = (town_ui._party_cards[first_occ_slot]["name_label"] as Label).text
	_assert(card0_name == name_slot1, "[PartyManageUI] TownUI card synced immediately after swap")

	# 런타임 언어 전환 (locale_changed) 반영 확인 후 복원
	var loc: Node = root.get_node_or_null("LocalizationManager")
	if loc != null:
		var prev_locale: String = loc.current_locale
		loc.set_locale("en")
		await process_frame
		_assert(
			(pm_ui._title_label as Label).text == "Party & Character Management",
			"[PartyManageUI] live locale switch updates panel title to English"
		)
		loc.set_locale(prev_locale)
		await process_frame

	pm_ui.close_panel()
	main.queue_free()
	await process_frame


## 17. PartyManageUI F1 디버그 바 토글 및 EXP/레벨 드레인/사망·부활 검증 (SPEC-09.5)
func test_party_manage_ui_f1_debug_actions() -> void:
	print("-- test_party_manage_ui_f1_debug_actions --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "main.tscn loaded for PartyManageUI F1 debug test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var pm: Node = main.get_node("PartyManager")
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	pm.gold = 200

	town_ui.on_party_manage_pressed()
	var pm_ui: Control = town_ui._party_manage_ui
	_assert(not pm_ui.is_debug_bar_visible(), "[DebugBar] hidden on panel open")

	# F1 토글 동작 및 WASD 비충돌 확인
	pm_ui._input(_make_key_event(KEY_F1))
	_assert(pm_ui.is_debug_bar_visible(), "[DebugBar] F1 shows debug action bar")
	pm_ui._input(_make_key_event(KEY_F1))
	_assert(not pm_ui.is_debug_bar_visible(), "[DebugBar] second F1 hides debug action bar")
	pm_ui._input(_make_key_event(KEY_F1))
	_assert(pm_ui.is_debug_bar_visible(), "[DebugBar] third F1 re-opens debug action bar")

	pm_ui._input(_make_key_event(KEY_S))
	_assert(pm_ui.get_selected_member_index() == 1 and pm_ui.is_debug_bar_visible(), "[DebugBar] S moves cursor without affecting debug bar")
	pm_ui._input(_make_key_event(KEY_W))
	_assert(pm_ui.get_selected_member_index() == 0, "[DebugBar] W moves cursor back to slot 0")

	var ch0: CharacterData = pm.party_members[0]
	var exp_before: int = ch0.exp
	var lv_before: int = ch0.level

	# 1) EXP +1000 -> 상태창 반영 + 여관 휴식 레벨업 연동
	_assert(pm_ui.debug_add_exp(1000), "[DebugBar] debug_add_exp(1000) returns true")
	_assert(ch0.exp == exp_before + 1000, "[DebugBar] ch0 EXP increased by +1000")
	_assert(pm_ui.get_status_summary_text().contains(str(ch0.exp)), "[DebugBar] PartyManageUI status EXP synced immediately")

	pm_ui.close_panel()
	town_ui.on_inn_pressed()
	_assert(ch0.level > lv_before and ch0.unspent_bp > 0, "[DebugBar] Inn rest triggers level-up and BP gain after EXP +1000")

	# 2) 레벨 -1 드레인 및 Lv >= 1 하한 보호
	town_ui.on_party_manage_pressed()
	pm_ui._input(_make_key_event(KEY_F1))
	var lv_after_inn: int = ch0.level
	var drain_res: Dictionary = pm_ui.debug_drain_level(1)
	_assert(
		bool(drain_res.get("changed", false)) and ch0.level == maxi(1, lv_after_inn - 1),
		"[DebugBar] debug_drain_level(1) reduces level by 1"
	)
	for _i: int in range(6):
		pm_ui.debug_drain_level(1)
	_assert(ch0.level == 1 and ch0.exp == 0, "[DebugBar] repeated level drain clamps safely at Lv.1 / EXP 0")

	# 3) 사망 / 부활 토글 및 TownUI 공용 PartyBarUI 즉시 동기화
	_assert(ch0.is_alive(), "[DebugBar] ch0 starts ALIVE before toggle")
	_assert(pm_ui.debug_toggle_life_state(), "[DebugBar] toggle ALIVE -> DEAD succeeds")
	_assert(
		not ch0.is_alive() and ch0.life_state == CharacterData.LifeState.DEAD and ch0.chp == 0,
		"[DebugBar] ch0 transitioned to DEAD with 0 HP"
	)
	var card0_hp_dead: String = (town_ui._party_cards[0]["hp_value_label"] as Label).text
	_assert(card0_hp_dead == "0", "[DebugBar] TownUI PartyBarUI slot 0 reflects DEAD (HP 0) immediately")

	_assert(pm_ui.debug_toggle_life_state(), "[DebugBar] toggle DEAD -> ALIVE succeeds")
	_assert(
		ch0.is_alive() and ch0.life_state == CharacterData.LifeState.ALIVE and ch0.chp == ch0.mhp,
		"[DebugBar] ch0 revived to ALIVE with full MHP"
	)
	var card0_hp_alive: String = (town_ui._party_cards[0]["hp_value_label"] as Label).text
	_assert(
		card0_hp_alive == str(ch0.mhp),
		"[DebugBar] TownUI PartyBarUI slot 0 reflects ALIVE full HP immediately"
	)

	pm_ui.close_panel()
	main.queue_free()
	await process_frame


## =========================================================
## SPEC-09.6 단위 및 통합 테스트
## =========================================================

## 18. PartyManager.reserve_members 편입/이탈 및 SaveManager v2 직렬화/하위 호환 검증
func test_reserve_roster_and_save_roundtrip() -> void:
	print("-- test_reserve_roster_and_save_roundtrip --")
	var gs: GameState = GameState.new()
	var pm: PartyManager = PartyManager.new()
	var sm: SaveManager = SaveManager.new()
	sm.game_state = gs
	sm.party_manager = pm
	sm.save_path = "user://spec_09_6_reserve_test.json"

	pm.init_default_party(gs.data_db)
	_assert(pm.get_party_size() == 6, "[SPEC-09.6] Default party starts with 6 members")
	_assert(pm.get_reserve_size() >= 2 and pm.get_reserve_size() <= 3, "[SPEC-09.6] Initial reserve_members has 2~3 characters (got %d)" % pm.get_reserve_size())

	var all_reserve_bp0: bool = true
	for r_ch: CharacterData in pm.get_reserve_members():
		if r_ch.unspent_bp != 0 or r_ch.level != 1 or not r_ch.is_alive() or not r_ch.is_innocent():
			all_reserve_bp0 = false
	_assert(all_reserve_bp0, "[SPEC-09.6] Initial reserve characters created via GrowthSystem with BP=0, Lv.1, ALIVE, innocent")

	# 6인 만원 시 add_from_reserve 거부
	_assert(not pm.add_from_reserve(0), "[SPEC-09.6] add_from_reserve blocked at MAX_PARTY_SIZE (6)")

	# move_to_reserve -> 파티 감소 & 대기 증가, 1인 하한 보호
	var first_name: String = pm.party_members[0].display_name
	var initial_reserve: int = pm.get_reserve_size()
	_assert(pm.move_to_reserve(0), "[SPEC-09.6] move_to_reserve(0) succeeds")
	_assert(pm.get_party_size() == 5 and pm.get_reserve_size() == initial_reserve + 1, "[SPEC-09.6] Party=5, Reserve=+1 after move_to_reserve")
	_assert(pm.reserve_members[pm.get_reserve_size() - 1].display_name == first_name, "[SPEC-09.6] Moved member appended to reserve_members")

	for slot_i: int in range(1, 5):
		pm.move_to_reserve(slot_i)
	_assert(pm.get_party_size() == 1, "[SPEC-09.6] Party reduced down to MIN_PARTY_SIZE (1)")
	_assert(not pm.move_to_reserve(5) and pm.get_party_size() == 1, "[SPEC-09.6] move_to_reserve blocked at MIN_PARTY_SIZE (1)")

	# add_from_reserve 정상 편입 (첫 번째 빈 슬롯 0에 배치)
	var recruit_name: String = pm.reserve_members[0].display_name
	var res_before_add: int = pm.get_reserve_size()
	_assert(pm.add_from_reserve(0), "[SPEC-09.6] add_from_reserve(0) succeeds when party < 6")
	_assert(pm.get_party_size() == 2 and pm.get_reserve_size() == res_before_add - 1, "[SPEC-09.6] Party=2 and Reserve=-1 after add_from_reserve")
	_assert(pm.get_member_at(0).display_name == recruit_name, "[SPEC-09.6] Recruited character placed in first empty slot 0")

	# SaveManager v2 직렬화/역직렬화 라운드트립
	var payload: Dictionary = sm.to_dict()
	_assert(payload.has("reserve_members") and (payload["reserve_members"] as Array).size() == pm.get_reserve_size(), "[SPEC-09.6] SaveManager.to_dict includes reserve_members")
	_assert(sm.save_game(), "[SPEC-09.6] SaveManager.save_game() with reserve_members succeeds")

	var expected_party_sz: int = pm.get_party_size()
	var expected_reserve_sz: int = pm.get_reserve_size()
	var expected_r0_name: String = pm.reserve_members[0].display_name
	pm.init_default_party(gs.data_db)
	_assert(sm.load_game(), "[SPEC-09.6] SaveManager.load_game() restores reserve_members")
	_assert(
		pm.get_party_size() == expected_party_sz and pm.get_reserve_size() == expected_reserve_sz and pm.reserve_members[0].display_name == expected_r0_name,
		"[SPEC-09.6] Loaded party & reserve_members match saved snapshot"
	)
	sm.delete_save()

	# 구버전 세이브(reserve_members 키 누락) 하위 호환 로드
	var legacy_v2_no_reserve: Dictionary = {
		"version": 2,
		"gold": 250,
		"party": [
			{"id": "solo", "display_name": "구버전용사", "level": 2, "exp": 120, "mhp": 45, "chp": 45, "atk": 10, "dex": 9}
		],
		"explored_tiles": {},
		"triggered_events": [],
	}
	_assert(sm.from_dict(legacy_v2_no_reserve), "[SPEC-09.6] Legacy save without reserve_members loads cleanly")
	_assert(pm.get_party_size() == 1 and pm.get_reserve_size() == 0, "[SPEC-09.6] Missing reserve_members initializes safely as empty array")

	sm.free()
	pm.free()
	gs.free()


## 19. 마을·주점 고정 사이즈 UI 플로우, 메뉴 교체, 여관 알림 팝업, 주점명 전환 검증
func test_town_tavern_fixed_ui_flow() -> void:
	print("-- test_town_tavern_fixed_ui_flow --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "main.tscn loaded for SPEC-09.6 fixed UI test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var pm: Node = main.get_node("PartyManager")
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var modal: Control = town_ui.get_modal_popup()

	# 초기 TOWN_MAIN 상태, 4행 메뉴 및 고정 사이즈 검증
	_assert(int(town_ui.get_screen_state()) == 0, "[FixedUI] Initial state is TOWN_MAIN (0)")
	var main_menus: Array = town_ui.get_left_menu_labels()
	_assert(main_menus.size() == 4, "[FixedUI] TOWN_MAIN has 4 fixed menu rows (Tavern/Inn/Config/World Map)")
	_assert(town_ui.get_location_title_text() == "트레보르의 마을", "[FixedUI] Top-left location box shows town name")

	var sizes_ko: Dictionary = town_ui.get_fixed_panel_sizes()
	_assert(sizes_ko["location_box"] == Vector2(280.0, 44.0), "[FixedUI] Location box fixed at 280x44")
	_assert(sizes_ko["left_menu"] == Vector2(260.0, 360.0), "[FixedUI] Left menu fixed at 260x360")
	_assert(sizes_ko["standing"] == Vector2(1280.0, 720.0), "[FixedUI] Shared StandingPortraitUI matches 1280x720 stage")
	_assert(sizes_ko["party_bar"] == Vector2(1240.0, 124.0), "[FixedUI] Bottom party bar fixed at 1240x124")
	_assert(sizes_ko["party_slot_0"] == Vector2(196.0, 112.0), "[FixedUI] Party slot fixed at 196x112")
	_assert(sizes_ko["add_list"] == Vector2(520.0, 420.0), "[FixedUI] Tavern add list fixed at 520x420")
	_assert(sizes_ko["status_dummy"] == Vector2(200.0, 240.0), "[FixedUI] Status dummy menu fixed at 200x240")
	_assert(sizes_ko["status_detail"] == Vector2(760.0, 450.0), "[FixedUI] Status detail panel fixed at 760x450")
	_assert(sizes_ko["stat_pip"] == Vector2(460.0, 450.0), "[FixedUI] Shared StatPipPanel fixed at 460x450")
	_assert(sizes_ko["job_top_placeholder"] == Vector2(480.0, 150.0), "[FixedUI] Job top placeholder fixed at 480x150")
	_assert(sizes_ko["job_list"] == Vector2(480.0, 288.0), "[FixedUI] Job list panel fixed at 480x288")
	_assert(sizes_ko["growth_bp"] == Vector2(480.0, 450.0), "[FixedUI] Growth BP panel fixed at 480x450")

	# 언어 전환(ko -> en -> ko)에도 모든 패널 크기가 1px도 변하지 않음 확인
	var loc: Node = root.get_node_or_null("LocalizationManager")
	if loc != null:
		var prev_loc: String = loc.current_locale
		loc.set_locale("en")
		await process_frame
		var sizes_en: Dictionary = town_ui.get_fixed_panel_sizes()
		_assert(sizes_en == sizes_ko, "[FixedUI] All fixed panel sizes remain identical after ko -> en switch")
		loc.set_locale(prev_loc)
		await process_frame

	# 파티원이 1명일 때도 하단 6개 고정 프레임이 모두 표시 유지됨 확인
	while pm.get_party_size() > 1:
		pm.move_to_reserve(pm.get_party_size() - 1)
	var all_six_frames_visible: bool = true
	for card_raw: Variant in town_ui._party_cards:
		var frame: Control = (card_raw as Dictionary)["slot_frame"] as Control
		if not frame.visible or frame.size != Vector2(196.0, 112.0):
			all_six_frames_visible = false
	_assert(all_six_frames_visible, "[FixedUI] All 6 slot frames stay visible (196x112) even with 1 member")
	pm.init_default_party(main.get_node("GameState").data_db)

	# Config 좌측 메뉴 교체 및 Reset 확인 팝업(480x220) 검증
	town_ui._input(_make_key_event(KEY_S)) # 1: Inn
	town_ui._input(_make_key_event(KEY_S)) # 2: Config
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(int(town_ui.get_screen_state()) == 1, "[FixedUI] Config switches state to TOWN_CONFIG (1)")
	_assert(town_ui.get_left_menu_labels().size() == 4, "[FixedUI] TOWN_CONFIG swaps left menu to Save/Load/Reset/Language")

	# Reset 선택 -> Confirm 팝업(480x220) -> Space로 취소
	town_ui._input(_make_key_event(KEY_S)) # Load (disabled if no save -> skips to Reset!)
	if town_ui.get_selected_menu_index() != 2:
		town_ui._input(_make_key_event(KEY_S))
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(modal.is_open() and int(modal.get_mode()) == 2 and modal.get_box_size() == Vector2(480.0, 220.0), "[FixedUI] Reset opens Confirm popup (480x220)")
	town_ui._input(_make_key_event(KEY_SPACE))
	_assert(not modal.is_open(), "[FixedUI] Space cancels Confirm popup")
	town_ui._input(_make_key_event(KEY_SPACE))
	_assert(int(town_ui.get_screen_state()) == 0, "[FixedUI] Space returns from TOWN_CONFIG to TOWN_MAIN")

	# World Map 좌측 메뉴 교체 검증 (던전 2종)
	town_ui._input(_make_key_event(KEY_W)) # wrap 0 -> 3: World Map
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(int(town_ui.get_screen_state()) == 2 and town_ui.get_left_menu_labels().size() == 2, "[FixedUI] World Map swaps left menu to 2 dungeons")
	town_ui._input(_make_key_event(KEY_SPACE))
	_assert(int(town_ui.get_screen_state()) == 0, "[FixedUI] Space returns from TOWN_WORLD_MAP to TOWN_MAIN")

	# Inn 즉시 숙박 + 알림 팝업(Notice, 480x200) + 팝업 중 하위 입력 차단 검증
	var ch0: CharacterData = pm.party_members[0]
	ch0.exp += 1000
	pm.gold = 200
	town_ui._input(_make_key_event(KEY_S)) # 1: Inn
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(modal.is_open() and int(modal.get_mode()) == 1 and modal.get_box_size() == Vector2(480.0, 200.0), "[FixedUI] Inn immediately rests and opens Notice popup (480x200)")
	_assert(ch0.level > 1 and ch0.unspent_bp > 0, "[FixedUI] Inn leveled up ch0 and awarded BP")

	# 팝업 활성 중 P / S 입력이 하위 UI에 전달되지 않음 확인
	var menu_before_modal: int = town_ui.get_selected_menu_index()
	town_ui._input(_make_key_event(KEY_P))
	town_ui._input(_make_key_event(KEY_S))
	_assert(not town_ui.is_debug_bar_visible() and town_ui.get_selected_menu_index() == menu_before_modal, "[FixedUI] ModalPopup blocks underlying P and S keys")
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(not modal.is_open(), "[FixedUI] Enter closes Notice popup")

	# Tavern 진입 시 위치명 박스 유지 및 UI_TAVERN_NAME 전환 + 5행 메뉴 확인
	town_ui._input(_make_key_event(KEY_W)) # 0: Tavern
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(int(town_ui.get_screen_state()) == 3, "[FixedUI] Tavern enters TAVERN_MAIN (3)")
	_assert(town_ui._location_panel.visible and town_ui.get_location_title_text() == "모험가 주점", "[FixedUI] Location box stays visible with UI_TAVERN_NAME")
	_assert(town_ui.get_left_menu_labels().size() == 5, "[FixedUI] TAVERN_MAIN shows 5 menu rows (Add/Remove/Status/Job/Growth)")

	main.queue_free()
	await process_frame


## 20. 주점 5대 기능 통합 검증 (편입·빈 슬롯 포커스, 연속 이탈, 상태 더미, 전직 Pip+팝업, 성장 Pip+확정)
func test_tavern_add_remove_status_job_growth() -> void:
	print("-- test_tavern_add_remove_status_job_growth --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "main.tscn loaded for SPEC-09.6 tavern flow test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var pm: Node = main.get_node("PartyManager")
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var modal: Control = town_ui.get_modal_popup()
	var pip_panel: Panel = town_ui.get_stat_pip_panel()

	# TOWN_MAIN -> TAVERN_MAIN (row 0)
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(int(town_ui.get_screen_state()) == 3, "[Tavern] Entered TAVERN_MAIN")

	# 1) 6인 만원 시 [파티 추가] 진입 차단 + 알림 팝업
	town_ui._input(_make_key_event(KEY_ENTER)) # row 0: 파티 추가
	_assert(modal.is_open() and int(modal.get_mode()) == 1, "[Tavern] Add Member at 6/6 shows Notice popup")
	town_ui._input(_make_key_event(KEY_ENTER)) # close notice

	# 2) [대기] (row 1): 확인 팝업 없이 즉시 연속 이탈(앞당김 없음) + 다음 점유 슬롯 자동 포커스 + 1인 하한 팝업
	town_ui._input(_make_key_event(KEY_S)) # row 1: 대기
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(int(town_ui.get_screen_state()) == 6 and not town_ui._left_menu_panel.visible and town_ui.get_standing_portrait_ui().visible, "[Tavern] Entered TAVERN_REMOVE_SELECT with standing & hidden left menu")

	var second_name: String = pm.get_member_at(1).display_name
	town_ui._input(_make_key_event(KEY_ENTER)) # 즉시 0번 이탈 -> 0번만 null, 1번 유지 및 자동 포커스
	_assert(not modal.is_open() and pm.get_party_size() == 5 and pm.get_member_at(0) == null, "[Tavern] Remove executes immediately without shifting (slot 0 -> null, size 5)")
	_assert(town_ui.get_selected_party_index() == 1 and pm.get_member_at(1).display_name == second_name, "[Tavern] Auto-focuses next occupied slot (1) after immediate removal")

	# 연속 이탈로 1인까지 축소 (슬롯 1, 2, 3, 4 차례로 이탈 -> 슬롯 5 잔류)
	for _i: int in range(4):
		town_ui._input(_make_key_event(KEY_ENTER))
	_assert(pm.get_party_size() == 1 and pm.get_member_at(5) != null, "[Tavern] Consecutive removals leave last member in original slot 5")
	town_ui._input(_make_key_event(KEY_ENTER)) # 1인 하한 시도
	_assert(modal.is_open() and int(modal.get_mode()) == 1 and pm.get_party_size() == 1, "[Tavern] MIN_PARTY_SIZE=1 guard opens Notice popup")
	town_ui._input(_make_key_event(KEY_ENTER)) # close notice
	town_ui._input(_make_key_event(KEY_SPACE)) # -> TAVERN_MAIN

	# 3) [파티 추가] (row 0): 목록 진입 -> Enter -> 첫 번째 빈 슬롯(0) 자동 포커스 -> A/D 이동 -> Enter 편입
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_ADD_LIST (4)
	_assert(int(town_ui.get_screen_state()) == 4, "[Tavern] Entered TAVERN_ADD_LIST")
	var expected_recruit: String = pm.reserve_members[0].display_name
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_ADD_SLOT (5)
	_assert(int(town_ui.get_screen_state()) == 5 and town_ui.get_selected_empty_slot_index() == 0, "[Tavern] Auto-focused first empty slot (0)")
	town_ui._input(_make_key_event(KEY_D))
	_assert(town_ui.get_selected_empty_slot_index() == 1, "[Tavern] D moves empty slot cursor to slot 1")
	town_ui._input(_make_key_event(KEY_A))
	_assert(town_ui.get_selected_empty_slot_index() == 0, "[Tavern] A moves empty slot cursor back to slot 0")
	town_ui._input(_make_key_event(KEY_ENTER)) # 슬롯 0에 편입 후 TAVERN_ADD_LIST 복귀
	_assert(int(town_ui.get_screen_state()) == 4 and pm.get_party_size() == 2, "[Tavern] Added member from reserve and returned to TAVERN_ADD_LIST")
	_assert(pm.get_member_at(0).display_name == expected_recruit, "[Tavern] Correct reserve character joined empty slot 0")
	town_ui._input(_make_key_event(KEY_SPACE)) # -> TAVERN_MAIN

	# 4) [상태] (row 2): 파티 바 선택 -> 상태창 열람 + 좌측 더미 메뉴(스펠/장비) 무반응
	var ch0: CharacterData = pm.get_member_at(town_ui.get_selected_party_index())
	ch0.set_spell_slot("divine", 1, 4, 3)
	town_ui._input(_make_key_event(KEY_S)) # 1
	town_ui._input(_make_key_event(KEY_S)) # 2: 상태
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_SELECT (7)
	_assert(int(town_ui.get_screen_state()) == 7, "[Tavern] Entered TAVERN_STATUS_SELECT")
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_RESULT (8)
	_assert(int(town_ui.get_screen_state()) == 8, "[Tavern] Entered TAVERN_STATUS_RESULT")
	var st_txt: String = town_ui.get_status_detail_text()
	_assert(st_txt.contains(ch0.display_name) and st_txt.contains("STR:") and st_txt.contains("T1:3/4"), "[Tavern] Status detail displays SPEC-09 stats and spell slots")
	_assert(town_ui._status_dummy_spells_btn.disabled and town_ui._status_dummy_equip_btn.disabled, "[Tavern] Status dummy Spells/Equip buttons remain disabled")
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(int(town_ui.get_screen_state()) == 8 and not modal.is_open(), "[Tavern] Enter in status result has zero reaction on dummy menu")
	town_ui._input(_make_key_event(KEY_SPACE)) # -> TAVERN_STATUS_SELECT
	town_ui._input(_make_key_event(KEY_SPACE)) # -> TAVERN_MAIN

	# 5) [전직] (row 3): 20칸 StatPipPanel 부족 칸(▲) 계산 + 미달 알림 팝업 + 충족 시 확인 팝업 확정
	ch0.race_id = "origin_01"
	ch0.class_id = "class_01"
	ch0.alignment_id = "lawful"
	ch0.gender_id = "male"
	ch0.stats["str"] = 9
	ch0.stats["pie"] = 8
	ch0.stats["vit"] = 9
	town_ui._input(_make_key_event(KEY_S)) # 1
	town_ui._input(_make_key_event(KEY_S)) # 2
	town_ui._input(_make_key_event(KEY_S)) # 3: 전직
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_JOB_SELECT (9)
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_JOB_CHANGE (10)
	_assert(int(town_ui.get_screen_state()) == 10, "[Tavern] Entered TAVERN_JOB_CHANGE")

	# class_02(advanced: str 12, pie 11, vit 11) 선택 시 부족 칸 ▲ 계산 확인
	town_ui._input(_make_key_event(KEY_S)) # index 1: class_02
	var str_pips_before: Dictionary = pip_panel.get_pip_counts("str")
	_assert(
		int(str_pips_before["filled"]) == 9 and int(str_pips_before["missing"]) == 3 and int(str_pips_before["empty"]) == 8 and int(str_pips_before["total"]) == 20,
		"[Tavern] Job Change StatPipPanel calculates 9 filled + 3 missing (▲) + 8 empty = 20 pips for STR"
	)
	_assert(pip_panel.get_pip_string("str").contains("▲▲▲"), "[Tavern] StatPipPanel renders ▲ deficit markers")

	# 스탯 미달 전직 시도 -> 알림 팝업(Notice)
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(modal.is_open() and int(modal.get_mode()) == 1, "[Tavern] Ineligible job change shows Notice popup with reasons")
	town_ui._input(_make_key_event(KEY_ENTER)) # close notice

	# 스탯 충족 후 재시도 -> 확인 팝업(Confirm) -> 예 확정 -> 전직 완료
	ch0.stats["str"] = 12
	ch0.stats["pie"] = 11
	ch0.stats["vit"] = 11
	town_ui._refresh_job_change_view()
	_assert(int(pip_panel.get_pip_counts("str")["missing"]) == 0, "[Tavern] Deficit pips drop to 0 when req_stats satisfied")
	town_ui._input(_make_key_event(KEY_ENTER)) # opens Confirm popup
	_assert(modal.is_open() and int(modal.get_mode()) == 2, "[Tavern] Eligible job change opens Confirm popup")
	town_ui._input(_make_key_event(KEY_ENTER)) # confirm YES -> executes change_class & shows Notice
	_assert(ch0.class_id == "class_02" and ch0.class_change_count == 1, "[Tavern] Job change executed cleanly on Confirm YES")
	if modal.is_open():
		town_ui._input(_make_key_event(KEY_ENTER)) # close completion Notice
	town_ui._input(_make_key_event(KEY_SPACE)) # -> TAVERN_JOB_SELECT
	town_ui._input(_make_key_event(KEY_SPACE)) # -> TAVERN_MAIN

	# 6) [성장] (row 4): 공용 20칸 StatPipPanel 증가 칸(◆) + A/D 증감 + Enter 확정
	ch0.unspent_bp = 3
	var base_str: int = ch0.get_stat("str")
	town_ui._input(_make_key_event(KEY_W)) # wrap 0 -> 4: 성장
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_GROWTH_SELECT (11)
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_GROWTH_ALLOC (12)
	_assert(int(town_ui.get_screen_state()) == 12, "[Tavern] Entered TAVERN_GROWTH_ALLOC")

	town_ui._input(_make_key_event(KEY_D)) # +1 pending STR
	town_ui._input(_make_key_event(KEY_D)) # +2 pending STR
	var growth_pips: Dictionary = pip_panel.get_pip_counts("str")
	_assert(
		int(growth_pips["filled"]) == base_str and int(growth_pips["added"]) == 2 and int(growth_pips["total"]) == 20,
		"[Tavern] Growth StatPipPanel shows base filled + 2 added (◆) = 20 pips"
	)
	_assert(pip_panel.get_pip_string("str").contains("◆◆"), "[Tavern] StatPipPanel renders ◆ growth markers")
	_assert(ch0.unspent_bp == 3, "[Tavern] Pending BP not committed before Enter")

	town_ui._input(_make_key_event(KEY_A)) # -1 pending STR (now +1)
	_assert(int(pip_panel.get_pip_counts("str")["added"]) == 1, "[Tavern] A key decrements unconfirmed pending BP")

	town_ui._input(_make_key_event(KEY_ENTER)) # commit
	_assert(ch0.get_stat("str") == base_str + 1 and ch0.unspent_bp == 2, "[Tavern] Enter commits pending BP via GrowthSystem.allocate_bp()")
	if modal.is_open():
		town_ui._input(_make_key_event(KEY_ENTER))

	main.queue_free()
	await process_frame


## 21. P 키 디버그 액션 바 토글, WASD 비충돌, is_transitioning 차단 및 파티 바 동기화 검증
func test_debug_bar_p_key_toggle_no_conflict() -> void:
	print("-- test_debug_bar_p_key_toggle_no_conflict --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "main.tscn loaded for SPEC-09.6 P-key debug bar test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var gs: Node = main.get_node("GameState")
	var pm: Node = main.get_node("PartyManager")
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control

	_assert(not town_ui.is_debug_bar_visible(), "[P-DebugBar] Hidden by default")
	_assert(town_ui.get_selected_menu_index() == 0 and town_ui.get_selected_party_index() == 0, "[P-DebugBar] Initial menu=0, party=0")

	# is_transitioning == true 동안 P 키 차단
	gs.set_transitioning(true)
	town_ui._input(_make_key_event(KEY_P))
	_assert(not town_ui.is_debug_bar_visible(), "[P-DebugBar] is_transitioning blocks P key toggle")
	gs.set_transitioning(false)

	# P 키 토글 시 커서 이동 오동작 없음 확인
	town_ui._input(_make_key_event(KEY_P))
	_assert(town_ui.is_debug_bar_visible(), "[P-DebugBar] P key opens debug bar")
	_assert(town_ui.get_selected_menu_index() == 0 and town_ui.get_selected_party_index() == 0, "[P-DebugBar] P key does not move menu or party cursor")

	# W/A 키 이동 시 디버그 바 상태가 변경되지 않고 정상 이동함 확인
	town_ui._input(_make_key_event(KEY_W))
	_assert(town_ui.get_selected_menu_index() == 3 and town_ui.is_debug_bar_visible(), "[P-DebugBar] W moves menu cursor without affecting debug bar")
	town_ui._input(_make_key_event(KEY_A))
	_assert(town_ui.get_selected_party_index() == 5 and town_ui.get_selected_menu_index() == 3 and town_ui.is_debug_bar_visible(), "[P-DebugBar] A moves party cursor without affecting menu or debug bar")

	# P 키 재입력 시 숨김 + 커서 유지
	town_ui._input(_make_key_event(KEY_P))
	_assert(not town_ui.is_debug_bar_visible() and town_ui.get_selected_menu_index() == 3 and town_ui.get_selected_party_index() == 5, "[P-DebugBar] Second P hides debug bar without cursor drift")

	# 디버그 액션 3종 실행 및 공용 PartyBarUI 즉시 동기화 확인 (대상: 포커스된 5번 멤버)
	town_ui._input(_make_key_event(KEY_P))
	var ch5: CharacterData = pm.get_member_at(5)
	var exp5_before: int = ch5.exp
	_assert(town_ui.debug_add_exp(1000) and ch5.exp == exp5_before + 1000, "[P-DebugBar] debug_add_exp(1000) targets focused party slot 5")

	ch5.level = 3
	var drain_info: Dictionary = town_ui.debug_drain_level(1)
	_assert(bool(drain_info.get("changed", false)) and ch5.level == 2, "[P-DebugBar] debug_drain_level(1) reduces Lv 3 -> 2")

	_assert(town_ui.debug_toggle_life_state() and not ch5.is_alive(), "[P-DebugBar] debug_toggle_life_state switches ALIVE -> DEAD")
	_assert((town_ui._party_cards[5]["hp_value_label"] as Label).text == "0", "[P-DebugBar] PartyBarUI slot 5 shows HP 0 immediately")
	_assert(town_ui.debug_toggle_life_state() and ch5.is_alive() and ch5.chp == ch5.mhp, "[P-DebugBar] debug_toggle_life_state revives DEAD -> ALIVE with full MHP")
	_assert((town_ui._party_cards[5]["hp_value_label"] as Label).text == str(ch5.mhp), "[P-DebugBar] PartyBarUI slot 5 shows full HP immediately")

	main.queue_free()
	await process_frame


## =========================================================
## SPEC-09.6.1 공용 UI 통일 및 고정 6슬롯 유지 패치 검증
## =========================================================

## 22. 고정 6슬롯 이탈 시 앞당김 제거(null 유지), 빈 슬롯 스왑, SaveManager 라운드트립/하위 호환 검증
func test_fixed_6_slot_no_shift_on_remove() -> void:
	print("-- test_fixed_6_slot_no_shift_on_remove --")
	var gs: GameState = GameState.new()
	var pm: PartyManager = PartyManager.new()
	var sm: SaveManager = SaveManager.new()
	sm.game_state = gs
	sm.party_manager = pm
	sm.save_path = "user://spec_09_6_1_slots_test.json"

	pm.init_default_party(gs.data_db)
	var orig_ids: Array[String] = []
	for i: int in range(6):
		orig_ids.append(pm.get_member_at(i).id)

	# 0번 슬롯 이탈 시 0번만 null, 1..5번 캐릭터 인덱스 이동 없음 확인
	_assert(pm.move_to_reserve(0), "[6Slot] move_to_reserve(0) succeeds")
	_assert(pm.party_slots.size() == 6 and pm.party_slots[0] == null, "[6Slot] party_slots[0] == null with length 6")
	var remaining_intact: bool = true
	for i: int in range(1, 6):
		if pm.get_member_at(i) == null or pm.get_member_at(i).id != orig_ids[i]:
			remaining_intact = false
	_assert(remaining_intact, "[6Slot] party_slots[1..5] keep exact original indices without shifting")

	# 빈 슬롯(0)과 점유 슬롯(3, 후열) 위치 교환 허용 확인
	_assert(pm.swap_members(3, 0), "[6Slot] swap_members(3, 0) swaps back-row member into empty front-row slot 0")
	_assert(pm.get_member_at(0).id == orig_ids[3] and pm.get_member_at(3) == null, "[6Slot] Slot 0 occupied by former slot 3, slot 3 is now null")

	# 지정 빈 슬롯(3)으로 대기 캐릭터 직접 편입 확인
	var recruit_id: String = pm.reserve_members[0].id
	_assert(pm.add_from_reserve(0, 3), "[6Slot] add_from_reserve(0, 3) places member directly into empty slot 3")
	_assert(pm.get_member_at(3).id == recruit_id, "[6Slot] Slot 3 holds recruited character")

	# 슬롯 2 이탈 후 SaveManager 저장/복원 시 null 슬롯 위치까지 정확히 유지 확인
	_assert(pm.move_to_reserve(2), "[6Slot] move_to_reserve(2) leaves slot 2 null")
	var saved_dict: Dictionary = sm.to_dict()
	_assert((saved_dict["party"] as Array).size() == 6 and (saved_dict["party"] as Array)[2] == null, "[6Slot] SaveManager.to_dict preserves 6-slot array with null hole")
	_assert(sm.save_game(), "[6Slot] save_game succeeds with sparse 6-slot party")
	pm.init_default_party(gs.data_db)
	_assert(sm.load_game(), "[6Slot] load_game restores sparse 6-slot party")
	_assert(
		pm.get_member_at(2) == null and pm.get_member_at(0).id == orig_ids[3] and pm.get_member_at(5).id == orig_ids[5],
		"[6Slot] Sparse slot positions exactly preserved across JSON save/load"
	)
	sm.delete_save()

	# 구버전 압축 배열(길이 2, null 없음) 로드 시 0..1 채우고 2..5 null 패딩 확인
	var legacy_compact: Dictionary = {
		"version": 1,
		"gold": 150,
		"party": [
			{"id": "old_0", "name": "고전1", "level": 1, "exp": 0, "mhp": 30, "hp": 30, "atk": 8, "dex": 8},
			{"id": "old_1", "name": "고전2", "level": 1, "exp": 0, "mhp": 25, "hp": 25, "atk": 7, "dex": 9},
		],
		"explored_tiles": {},
		"triggered_events": [],
	}
	_assert(sm.from_dict(legacy_compact), "[6Slot] Legacy compact 2-member save loads cleanly")
	_assert(
		pm.party_slots.size() == 6
		and pm.get_member_at(0) != null and pm.get_member_at(1) != null
		and pm.get_member_at(2) == null and pm.get_member_at(5) == null,
		"[6Slot] Legacy save fills slots 0..1 and pads slots 2..5 with null"
	)

	sm.free()
	pm.free()
	gs.free()


## 23. CombatUI/TownUI 공용 PartyBarUI 통일, 6슬롯 고정/EMPTY 유지 및 Lv/EXP/BP/MHP/▼ 비표시 검증
func test_shared_party_bar_combat_and_town() -> void:
	print("-- test_shared_party_bar_combat_and_town --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "main.tscn loaded for shared PartyBarUI test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var pm: Node = main.get_node("PartyManager")
	var combat_mgr: Node = main.get_node("CombatManager")
	var transition: Node = main.get_node("ScreenTransition")
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var combat_ui: Control = main.get_node("DebugHUD/CombatUI") as Control

	var town_bar: Panel = town_ui.get_party_bar_ui()
	var combat_bar: Panel = combat_ui.get_party_bar_ui()
	_assert(town_bar != null and combat_bar != null, "[PartyBarUI] Both TownUI and CombatUI instantiate PartyBarUI")
	_assert(town_bar.get_script() == combat_bar.get_script(), "[PartyBarUI] TownUI and CombatUI share identical PartyBarUI script")
	_assert(town_bar.size == Vector2(1240.0, 124.0) and combat_bar.size == Vector2(1240.0, 124.0), "[PartyBarUI] Both bars fixed at 1240x124")

	# 슬롯 1, 3, 5 이탈 -> 3인 비연속 파티(슬롯 0, 2, 4 점유 / 1, 3, 5 EMPTY)
	pm.move_to_reserve(1)
	pm.move_to_reserve(3)
	pm.move_to_reserve(5)
	await process_frame

	# 전투 진입 후 CombatUI 파티 바도 자동 늘어남 없이 고정 6슬롯 + EMPTY 유지 확인
	var dtc: Resource = transition.get_preset(&"dungeon_to_combat")
	var ctd: Resource = transition.get_preset(&"combat_to_dungeon")
	dtc.enabled = false
	ctd.enabled = false
	combat_mgr.encounter_banner_duration = 0.0
	combat_mgr.action_delay = 0.0
	combat_mgr.log_line_delay = 0.0
	combat_mgr.flee_chance = 1.0
	_assert(combat_mgr.start_combat(["slime"]), "[PartyBarUI] Sparse 3-member party enters combat cleanly")
	await process_frame

	for pair: Array in [["TownUI", town_bar], ["CombatUI", combat_bar]]:
		var label_prefix: String = String(pair[0])
		var bar: Panel = pair[1] as Panel
		var all_fixed_size: bool = true
		var empty_slots_ok: bool = true
		var no_forbidden_fields: bool = true
		for i: int in range(6):
			var frame: Panel = bar.get_slot_frame(i)
			if frame == null or not frame.visible or frame.size != Vector2(196.0, 112.0):
				all_fixed_size = false
			var vis_txt: String = bar.get_slot_visible_text(i)
			if i in [1, 3, 5]:
				if bar.get_slot_control(i).visible or vis_txt.is_empty():
					empty_slots_ok = false
			else:
				if (
					vis_txt.contains("Lv")
					or vis_txt.contains("EXP")
					or vis_txt.contains("BP")
					or vis_txt.contains("/")
					or vis_txt.contains("▼")
				):
					no_forbidden_fields = false
		_assert(all_fixed_size, "[PartyBarUI] %s keeps all 6 slots fixed at 196x112 (no auto-expand)" % label_prefix)
		_assert(empty_slots_ok, "[PartyBarUI] %s shows EMPTY frames on null slots 1, 3, 5" % label_prefix)
		_assert(no_forbidden_fields, "[PartyBarUI] %s omits Lv/EXP/BP/MHP(/)/▼ on occupied cards" % label_prefix)

	for _i: int in range(4):
		if combat_mgr.phase == 2:
			combat_mgr.submit_command(3) # FLEE
	await process_frame
	dtc.enabled = true
	ctd.enabled = true
	main.queue_free()
	await process_frame

## 24. ModalPopup CenterContainer 화면 정중앙 정렬 검증 (1280x720)
func test_modal_popup_centered_layout() -> void:
	print("-- test_modal_popup_centered_layout --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "main.tscn loaded for ModalPopup centering test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var modal: Control = town_ui.get_modal_popup()
	var center_box: CenterContainer = modal.get_center_container()
	var box: Panel = modal.get_modal_box()
	_assert(center_box != null and center_box is CenterContainer, "[ModalPopup] Uses CenterContainer for screen centering")

	# Notice (480x200) 중앙 정렬 검증
	modal.show_notice("중앙 정렬 테스트 알림")
	await process_frame
	await process_frame
	var notice_center: Vector2 = box.position + box.size * 0.5
	var container_center: Vector2 = center_box.size * 0.5
	_assert(box.size == Vector2(480.0, 200.0), "[ModalPopup] Notice box size is 480x200")
	_assert(
		notice_center.distance_to(container_center) <= 1.0,
		"[ModalPopup] Notice box centered in viewport (box=%s, target=%s)" % [str(notice_center), str(container_center)]
	)

	# Confirm (480x220) 중앙 정렬 검증
	modal.show_confirm("중앙 정렬 확인 팝업")
	await process_frame
	await process_frame
	var confirm_center: Vector2 = box.position + box.size * 0.5
	container_center = center_box.size * 0.5
	_assert(box.size == Vector2(480.0, 220.0), "[ModalPopup] Confirm box size is 480x220")
	_assert(
		confirm_center.distance_to(container_center) <= 1.0,
		"[ModalPopup] Confirm box centered in viewport (box=%s, target=%s)" % [str(confirm_center), str(container_center)]
	)

	modal.close_popup()
	main.queue_free()
	await process_frame


## 25. 공용 StandingPortraitUI 레이어링(상태/전직/성장 상시 표시) 및 CombatUI 좌측 메뉴 ▶ 화살표 통일 검증
func test_standing_portrait_layering_and_left_menu_arrow() -> void:
	print("-- test_standing_portrait_layering_and_left_menu_arrow --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "main.tscn loaded for StandingPortraitUI & left menu test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var combat_mgr: Node = main.get_node("CombatManager")
	var transition: Node = main.get_node("ScreenTransition")
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var combat_ui: Control = main.get_node("DebugHUD/CombatUI") as Control

	var town_standing: Control = town_ui.get_standing_portrait_ui()
	var combat_standing: Control = combat_ui.get_standing_portrait_ui()
	_assert(town_standing != null and combat_standing != null, "[StandingUI] Both TownUI and CombatUI use StandingPortraitUI")
	_assert(town_standing.get_script() == combat_standing.get_script(), "[StandingUI] TownUI and CombatUI share identical StandingPortraitUI script")

	# 레이어 순서 확인: StandingPortraitUI가 상태/전직/성장 세부 패널 및 PartyBarUI보다 하위 인덱스
	_assert(
		town_standing.get_index() < town_ui._status_view_root.get_index()
		and town_standing.get_index() < town_ui._stat_pip_panel.get_index()
		and town_standing.get_index() < town_ui._job_change_root.get_index()
		and town_standing.get_index() < town_ui._growth_alloc_root.get_index()
		and town_standing.get_index() < town_ui.get_party_bar_ui().get_index(),
		"[StandingUI] StandingPortraitUI sits on lower layer behind detail panels and PartyBarUI"
	)

	# TOWN_MAIN -> TAVERN_MAIN -> STATUS_RESULT / JOB_CHANGE / GROWTH_ALLOC에서 스탠딩 상시 표시 확인
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_MAIN

	# STATUS_RESULT (row 2)
	town_ui._input(_make_key_event(KEY_S))
	town_ui._input(_make_key_event(KEY_S))
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_SELECT
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_RESULT
	_assert(int(town_ui.get_screen_state()) == 8 and town_standing.visible, "[StandingUI] Visible in TAVERN_STATUS_RESULT")
	town_ui._input(_make_key_event(KEY_SPACE))
	town_ui._input(_make_key_event(KEY_SPACE)) # -> TAVERN_MAIN

	# JOB_CHANGE (row 3)
	town_ui._input(_make_key_event(KEY_S))
	town_ui._input(_make_key_event(KEY_S))
	town_ui._input(_make_key_event(KEY_S))
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_JOB_SELECT
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_JOB_CHANGE
	_assert(int(town_ui.get_screen_state()) == 10 and town_standing.visible, "[StandingUI] Visible in TAVERN_JOB_CHANGE")
	town_ui._input(_make_key_event(KEY_SPACE))
	town_ui._input(_make_key_event(KEY_SPACE)) # -> TAVERN_MAIN

	# GROWTH_ALLOC (row 4)
	town_ui._input(_make_key_event(KEY_W)) # wrap -> row 4
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_GROWTH_SELECT
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_GROWTH_ALLOC
	_assert(int(town_ui.get_screen_state()) == 12 and town_standing.visible, "[StandingUI] Visible in TAVERN_GROWTH_ALLOC")

	# CombatUI 좌측 커맨드 메뉴 선택 항목 ▶ 화살표 스타일 통일 검증
	var dtc: Resource = transition.get_preset(&"dungeon_to_combat")
	var ctd: Resource = transition.get_preset(&"combat_to_dungeon")
	dtc.enabled = false
	ctd.enabled = false
	combat_mgr.encounter_banner_duration = 0.0
	combat_mgr.action_delay = 0.0
	combat_mgr.log_line_delay = 0.0
	combat_mgr.flee_chance = 1.0

	_assert(combat_mgr.start_combat(["slime"]), "[CombatMenu] Combat started for left menu style check")
	await process_frame
	await process_frame
	var cmd_btns: Array = combat_ui.get_command_buttons()
	_assert((cmd_btns[0] as Button).text.begins_with("▶ "), "[CombatMenu] Initial selected command (Attack) shows ▶ arrow")
	_assert(not (cmd_btns[1] as Button).text.begins_with("▶ "), "[CombatMenu] Unselected command omits ▶ arrow")

	combat_ui._input(_make_key_event(KEY_S)) # move cursor down to next enabled command (Skill)
	var new_sel: int = combat_ui.get_selected_command_index()
	_assert(new_sel != 0 and (cmd_btns[new_sel] as Button).text.begins_with("▶ "), "[CombatMenu] Moving cursor moves ▶ arrow to newly selected command")
	_assert(not (cmd_btns[0] as Button).text.begins_with("▶ "), "[CombatMenu] Previous command clears ▶ arrow")

	for _i: int in range(6):
		if combat_mgr.phase == 2:
			combat_mgr.submit_command(3) # FLEE
	await process_frame
	dtc.enabled = true
	ctd.enabled = true
	main.queue_free()
	await process_frame


## =========================================================
## SPEC-10 추상 전투 코어 엔진 (C01~C12) 단위 및 통합 테스트
## =========================================================

## 26. C01(사거리 S/M/L 전열·후열 필터) 및 C02(PriorityTier -> AGI 정렬) 검증
func test_combat_range_and_priority_order() -> void:
	print("-- test_combat_range_and_priority_order --")
	var calc: DamageCalculator = DamageCalculator.new()

	var f_atk: CombatUnit = CombatUnit.new()
	f_atk.is_front_row = true
	var b_atk: CombatUnit = CombatUnit.new()
	b_atk.is_front_row = false
	var f_tgt: CombatUnit = CombatUnit.new()
	f_tgt.is_front_row = true
	var b_tgt: CombatUnit = CombatUnit.new()
	b_tgt.is_front_row = false

	# S 사거리: 전열 -> 전열만 가능
	f_atk.weapon_range = "S"
	b_atk.weapon_range = "S"
	_assert(calc.can_reach_target(f_atk, f_tgt), "[C01] Range S: Front -> Front allowed")
	_assert(not calc.can_reach_target(f_atk, b_tgt), "[C01] Range S: Front -> Back blocked")
	_assert(not calc.can_reach_target(b_atk, f_tgt), "[C01] Range S: Back -> Front blocked")
	_assert(not calc.can_reach_target(b_atk, b_tgt), "[C01] Range S: Back -> Back blocked")

	# M 사거리: 전열 -> 전/후열, 후열 -> 전열만 가능
	f_atk.weapon_range = "M"
	b_atk.weapon_range = "M"
	_assert(calc.can_reach_target(f_atk, f_tgt) and calc.can_reach_target(f_atk, b_tgt), "[C01] Range M: Front -> Front & Back allowed")
	_assert(calc.can_reach_target(b_atk, f_tgt) and not calc.can_reach_target(b_atk, b_tgt), "[C01] Range M: Back -> Front allowed, Back -> Back blocked")

	# L 사거리: 모든 열 가능
	f_atk.weapon_range = "L"
	b_atk.weapon_range = "L"
	_assert(
		calc.can_reach_target(f_atk, f_tgt) and calc.can_reach_target(f_atk, b_tgt)
		and calc.can_reach_target(b_atk, f_tgt) and calc.can_reach_target(b_atk, b_tgt),
		"[C01] Range L: All front/back combinations allowed"
	)

	# C02: PriorityTier 오름차순 -> AGI 내림차순 정렬 검증
	var engine: CombatEngine = CombatEngine.new()
	var u_slow_quick: CombatUnit = CombatUnit.new()
	u_slow_quick.unit_id = "u_quick"
	u_slow_quick.hp = 30
	u_slow_quick.mhp = 30
	u_slow_quick.agi = 3

	var u_barrier: CombatUnit = CombatUnit.new()
	u_barrier.unit_id = "u_barrier"
	u_barrier.hp = 30
	u_barrier.mhp = 30
	u_barrier.agi = 5

	var u_fast_norm: CombatUnit = CombatUnit.new()
	u_fast_norm.unit_id = "u_fast_norm"
	u_fast_norm.hp = 30
	u_fast_norm.mhp = 30
	u_fast_norm.agi = 25

	var u_mid_norm: CombatUnit = CombatUnit.new()
	u_mid_norm.unit_id = "u_mid_norm"
	u_mid_norm.hp = 30
	u_mid_norm.mhp = 30
	u_mid_norm.agi = 14

	var u_fast_slow: CombatUnit = CombatUnit.new()
	u_fast_slow.unit_id = "u_slow_tier"
	u_fast_slow.hp = 30
	u_fast_slow.mhp = 30
	u_fast_slow.agi = 40

	var cmds: Dictionary = {
		"u_quick": {"action": "quick", "priority_tier": CombatEngine.PriorityTier.QUICK},
		"u_barrier": {"action": "barrier", "priority_tier": CombatEngine.PriorityTier.BARRIER},
		"u_fast_norm": {"action": "attack", "priority_tier": CombatEngine.PriorityTier.NORMAL},
		"u_mid_norm": {"action": "attack", "priority_tier": CombatEngine.PriorityTier.NORMAL},
		"u_slow_tier": {"action": "slow", "priority_tier": CombatEngine.PriorityTier.SLOW},
	}
	var order: Array[Dictionary] = engine.build_turn_order(
		cmds,
		[u_fast_slow, u_mid_norm, u_fast_norm, u_barrier, u_slow_quick],
		0
	)
	_assert(order.size() == 5, "[C02] Turn order contains all 5 active units")
	_assert(
		String(order[0]["unit_id"]) == "u_quick"
		and String(order[1]["unit_id"]) == "u_barrier"
		and String(order[2]["unit_id"]) == "u_fast_norm"
		and String(order[3]["unit_id"]) == "u_mid_norm"
		and String(order[4]["unit_id"]) == "u_slow_tier",
		"[C02] Strict PriorityTier (QUICK < BARRIER < NORMAL < SLOW) then AGI descending order"
	)


## 27. C03(역방향 AC 음수 포함·다단 명중) 및 C04(속성 100% 무효 / 150% 흡수 / 종족 배가) 검증
func test_combat_reverse_ac_multihit_element_race() -> void:
	print("-- test_combat_reverse_ac_multihit_element_race --")
	var calc: DamageCalculator = DamageCalculator.new()

	var atk_u: CombatUnit = CombatUnit.new()
	atk_u.level = 4
	var tgt_high_ac: CombatUnit = CombatUnit.new()
	tgt_high_ac.ac = 10
	var tgt_zero_ac: CombatUnit = CombatUnit.new()
	tgt_zero_ac.ac = 0
	var tgt_neg_ac: CombatUnit = CombatUnit.new()
	tgt_neg_ac.ac = -10

	var hit_high: float = calc.calc_hit_chance_pct(atk_u, tgt_high_ac, 0)
	var hit_zero: float = calc.calc_hit_chance_pct(atk_u, tgt_zero_ac, 0)
	var hit_neg: float = calc.calc_hit_chance_pct(atk_u, tgt_neg_ac, 0)
	_assert(hit_high > hit_zero and hit_zero > hit_neg, "[C03] Reverse AC: lower/negative AC lowers hit chance (10:%.0f > 0:%.0f > -10:%.0f)" % [hit_high, hit_zero, hit_neg])

	# 다단 명중(50타) 누적 비교: AC 10이 음수 AC -10보다 훨씬 많이 명중
	var rng_a: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_a.seed = 12345
	var res_high: Dictionary = calc.resolve_physical_hits(atk_u, tgt_high_ac, 50, 0, 4, 6, rng_a)
	var rng_b: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_b.seed = 12345
	var res_neg: Dictionary = calc.resolve_physical_hits(atk_u, tgt_neg_ac, 50, 0, 4, 6, rng_b)
	_assert(
		int(res_high["hits_landed"]) > int(res_neg["hits_landed"]) and int(res_high["total_damage"]) > int(res_neg["total_damage"]),
		"[C03] Multi-hit resolution lands significantly fewer hits against negative AC (%d vs %d)" % [int(res_high["hits_landed"]), int(res_neg["hits_landed"])]
	)
	_assert(int(res_high["hits_attempted"]) == 50, "[C03] Multi-hit tracks exact hits_attempted")

	# C04: 속성 100% 무효 / 150% 흡수 / -25% 약점 + 종족 배가 7단계 배율 검증
	var immune_res: Dictionary = calc.apply_element_and_race_multipliers(100.0, "fire", 0.0, 100.0, "-")
	_assert(int(immune_res["damage"]) == 0 and bool(immune_res["immune"]) and not bool(immune_res["absorbed"]), "[C04] 100% element resist -> immune (damage=0)")

	var absorb_res: Dictionary = calc.apply_element_and_race_multipliers(100.0, "fire", 0.0, 150.0, "-")
	_assert(int(absorb_res["damage"]) == -50 and bool(absorb_res["absorbed"]), "[C04] 150% element resist -> absorbs 50% as heal (damage=-50)")

	var weak_race_res: Dictionary = calc.apply_element_and_race_multipliers(100.0, "fire", 20.0, -25.0, "○")
	# 100 * 1.2 * 1.5 * 1.25 = 225
	_assert(int(weak_race_res["damage"]) == 225 and not bool(weak_race_res["absorbed"]), "[C04] Element attack +20%, resist -25%, race ○(1.5x) -> 225 damage")

	_assert(
		is_equal_approx(calc.get_race_multiplier("×"), 0.5)
		and is_equal_approx(calc.get_race_multiplier("△"), 0.75)
		and is_equal_approx(calc.get_race_multiplier("-"), 1.0)
		and is_equal_approx(calc.get_race_multiplier("○"), 1.5)
		and is_equal_approx(calc.get_race_multiplier("☆"), 2.0)
		and is_equal_approx(calc.get_race_multiplier("S"), 2.5)
		and is_equal_approx(calc.get_race_multiplier("!"), 3.0),
		"[C04] All 7 race multiplier tiers (×/△/-/○/☆/S/!) match data table"
	)


## 28. C05(8종 상태이상 + 자연 회복), C06(버프 중첩/상한/초기화), C07(즉사·목베기·드레인 + 장벽 스택) 검증
func test_combat_status_buffs_and_specials() -> void:
	print("-- test_combat_status_buffs_and_specials --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var st_sys: StatusSystem = StatusSystem.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42

	var ch: CharacterData = _make_test_char("st_hero", "상태영웅", 50)
	ch.race_id = "origin_01"
	ch.class_id = "class_01"
	ch.level = 5
	var u: CombatUnit = CombatUnit.from_character(ch, 0, db)
	u.status_resists.clear()

	# C05: 상태이상 8종 적용 확인
	var all_8: Array[StatusSystem.StatusId] = [
		StatusSystem.StatusId.SLEEP,
		StatusSystem.StatusId.POISON,
		StatusSystem.StatusId.PARALYZE,
		StatusSystem.StatusId.SILENCE,
		StatusSystem.StatusId.CONFUSE,
		StatusSystem.StatusId.CHARM,
		StatusSystem.StatusId.PETRIFY,
		StatusSystem.StatusId.FEAR,
	]
	var all_applied: bool = true
	for sid: StatusSystem.StatusId in all_8:
		if not st_sys.apply_status(u, sid, 100.0, rng) or not st_sys.has_status(u, sid):
			all_applied = false
	_assert(all_applied, "[C05] All 8 status effects applied cleanly")
	_assert(not u.can_act(), "[C05] Unit afflicted with SLEEP/PARALYZE/PETRIFY cannot act")

	# 맹독 턴 종료 데미지 + 자연 회복 판정 (충분한 턴 경과 시 비사망 상태이상 자연 회복)
	var hp_before_poison: int = u.hp
	var p_dmg: int = st_sys.process_turn_end_poison(u)
	_assert(p_dmg > 0 and u.hp == hp_before_poison - p_dmg, "[C05] Turn-end poison deals damage")
	var recovered_total: int = 0
	for _t: int in range(30):
		recovered_total += st_sys.process_turn_end_recovery(u, db, rng).size()
	_assert(recovered_total == 8 and u.status_effects.is_empty(), "[C05] Turn-end recovery eventually clears all 8 non-DEAD statuses")

	# C06: 버프 중첩, 상한 클램프, 일괄 초기화
	var base_ac: int = u.ac
	st_sys.apply_buff(u, "ac", -3.0, -9.0)
	st_sys.apply_buff(u, "ac", -3.0, -9.0)
	st_sys.apply_buff(u, "ac", -3.0, -9.0)
	st_sys.apply_buff(u, "ac", -3.0, -9.0) # cap -9.0
	_assert(is_equal_approx(u.get_buff_value("ac"), -9.0) and u.get_effective_ac() == base_ac - 9, "[C06] Negative AC buff stacks and clamps cleanly at -9")
	st_sys.clear_all_buffs(u)
	_assert(u.buffs.is_empty() and u.get_effective_ac() == base_ac, "[C06] clear_all_buffs resets all buffs to base")

	# C07: 드레인/브레스 방어 장벽 무효화 스택 + 레벨 드레인 GrowthSystem 연동 + 즉사/목베기
	var enemy_u: CombatUnit = CombatUnit.new()
	enemy_u.unit_id = "vampire"
	enemy_u.hp = 40
	enemy_u.mhp = 40

	st_sys.add_barrier(u, "drain", 1)
	var blocked_drain: Dictionary = st_sys.resolve_special_attack(enemy_u, u, "level_drain", 100.0, db, rng, 1)
	_assert(bool(blocked_drain["blocked_by_barrier"]) and int(u.barriers["drain"]) == 0 and ch.level == 5, "[C07] Drain barrier consumes 1 stack and blocks level_drain")

	var hit_drain: Dictionary = st_sys.resolve_special_attack(enemy_u, u, "level_drain", 100.0, db, rng, 1)
	_assert(bool(hit_drain["triggered"]) and not bool(hit_drain["blocked_by_barrier"]) and ch.level == 4 and u.level == 4, "[C07] Unblocked level_drain delegates to GrowthSystem (Lv 5 -> 4)")

	st_sys.add_barrier(u, "breath", 1)
	var blocked_breath: Dictionary = st_sys.resolve_special_attack(enemy_u, u, "breath", 100.0, db, rng)
	_assert(bool(blocked_breath["blocked_by_barrier"]) and int(u.barriers["breath"]) == 0, "[C07] Breath barrier consumes 1 stack and blocks breath")

	u.special_resists["behead"] = 100.0
	var resisted_behead: Dictionary = st_sys.resolve_special_attack(enemy_u, u, "behead", 100.0, db, rng)
	_assert(not bool(resisted_behead["triggered"]) and u.is_alive(), "[C07] 100% behead resistance blocks behead")

	u.special_resists["instant_death"] = 0.0
	var hit_death: Dictionary = st_sys.resolve_special_attack(enemy_u, u, "instant_death", 100.0, db, rng)
	_assert(bool(hit_death["triggered"]) and not u.is_alive() and st_sys.has_status(u, StatusSystem.StatusId.DEAD), "[C07] Unresisted instant_death kills target (DEAD)")
	var rec_dead: Array[int] = st_sys.process_turn_end_recovery(u, db, rng)
	_assert(rec_dead.is_empty() and st_sys.has_status(u, StatusSystem.StatusId.DEAD), "[C05] DEAD never auto-recovers at turn end")


## 29. C08(경계 기습 방지, 숨기->기습 루프) 및 C09(전투 한정 소환수 +1, 아이템/도주 제외, unsummon) 검증
func test_combat_ambush_hide_and_summon() -> void:
	print("-- test_combat_ambush_hide_and_summon --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var inv: PartyInventory = PartyInventory.new()
	var rogue: CharacterData = _make_test_char("rogue_t", "도적T", 40)
	rogue.race_id = "origin_01"
	rogue.class_id = "class_01"

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77

	# C08: 경계 비활성 시 적 기습 발생 / 경계 활성 시 적 기습 원천 차단
	var eng_unalert: CombatEngine = CombatEngine.new()
	eng_unalert.start_combat([rogue], [["slime"]], db, inv, false, rng, 0.95)
	_assert(eng_unalert.ambush_state == CombatEngine.AmbushState.ENEMY_AMBUSH, "[C08] High ambush roll without alert triggers ENEMY_AMBUSH")

	var eng_alert: CombatEngine = CombatEngine.new()
	eng_alert.start_combat([rogue], [["slime"]], db, inv, true, rng, 0.95)
	_assert(eng_alert.ambush_state == CombatEngine.AmbushState.NORMAL, "[C08] party_alert_active prevents ENEMY_AMBUSH")

	# C08: 숨기(Hide) -> 다음 턴 기습(Ambush) 루프
	var eng: CombatEngine = CombatEngine.new()
	eng.start_combat([rogue], [["goblin"]], db, inv, true, rng, 0.50)
	var rogue_u: CombatUnit = eng.get_unit_by_id("rogue_t")
	var gob_u: CombatUnit = eng.enemy_units[0]
	gob_u.hp = 80
	gob_u.mhp = 80
	gob_u.ac = 20 # 확정 명중 유도

	eng.queue_command("rogue_t", {"action": "hide", "guaranteed": true})
	eng.execute_round({"goblin_0": {"action": "defend"}})
	_assert(rogue_u.is_hidden, "[C08] Hide command sets unit.is_hidden == true")

	eng.queue_command("rogue_t", {"action": "ambush", "target_id": gob_u.unit_id, "hit_bonus": 20})
	var r2_res: Array[Dictionary] = eng.execute_round({"goblin_0": {"action": "defend"}})
	var ambush_applied: bool = false
	for ar: Dictionary in r2_res:
		if String(ar.get("actor_id", "")) == "rogue_t" and bool(ar.get("ambush_bonus_applied", false)):
			ambush_applied = true
	_assert(ambush_applied and not rogue_u.is_hidden, "[C08] Ambush applies bonus damage/hit and clears is_hidden")

	# C09: 전투 한정 소환수 +1 슬롯 (아이템/도주 제외, HP 0 시 unsummon, 전투 종료 시 해제)
	var summon: CombatUnit = eng.summon_ally("slime", db)
	_assert(summon != null and summon.kind == CombatUnit.UnitKind.SUMMON and summon.slot_index == CombatEngine.SUMMON_SLOT_INDEX, "[C09] Summon joins +1 slot (index 6)")
	var allowed: Array[String] = summon.get_allowed_commands()
	_assert(not allowed.has("item") and not allowed.has("flee"), "[C09] Summon allowed commands exclude 'item' and 'flee'")
	_assert(not eng.queue_command(summon.unit_id, {"action": "item"}) and not eng.queue_command(summon.unit_id, {"action": "flee"}), "[C09] CombatEngine rejects item/flee commands from summon")

	summon.take_damage(999)
	_assert(summon.is_unsummoned and not summon.status_effects.has(CombatUnit.DEAD_STATUS_KEY), "[C09] Summon reaching HP 0 sets is_unsummoned=true without DEAD status")

	# 재소환 후 전투 종료(도주) 시 자동 해제 확인
	var summon2: CombatUnit = eng.summon_ally("goblin", db)
	_assert(summon2 != null and eng.summon_unit == summon2, "[C09] Second summon spawned after first unsummoned")
	eng.attempt_flee(true)
	_assert(eng.summon_unit == null and summon2.is_unsummoned, "[C09] Summon automatically unsummoned on combat end")


## 30. C10(2단계 장비해제->훔치기, 상태이상 저항 무시, PartyInventory 직행) 및 C11(도주, 전멸->스냅샷 복원) 검증
func test_combat_two_step_steal_and_flee_wipe() -> void:
	print("-- test_combat_two_step_steal_and_flee_wipe --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var inv: PartyInventory = PartyInventory.new()
	var st_sys: StatusSystem = StatusSystem.new()
	var steal_sys: StealSystem = StealSystem.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 99

	var thief_ch: CharacterData = _make_test_char("thief_1", "괴도", 35)
	var thief_u: CombatUnit = CombatUnit.from_character(thief_ch, 0, db)
	var target_def: Dictionary = db.get_monster_combat("goblin")
	target_def["stealable_items"] = [{"item_id": "item_goblin_dagger", "quantity": 1, "identified": false}]
	var target_u: CombatUnit = CombatUnit.from_monster_def(target_def, "goblin_s", CombatUnit.Side.ENEMY, CombatUnit.UnitKind.ENEMY_MONSTER, 0, 0, rng)

	# 1단계 미수행 시 훔치기 거부
	var early_steal: Dictionary = steal_sys.attempt_steal(thief_u, target_u, inv, rng)
	_assert(not bool(early_steal["success"]) and String(early_steal.get("reason", "")) == "equipment_locked", "[C10] Steal blocked before Disarm (equipment_locked)")

	# 상태이상(수면) 시 저항 무시 확정 장비해제 -> 훔치기 -> PartyInventory 직행
	target_u.status_resists.clear()
	_assert(st_sys.apply_status(target_u, StatusSystem.StatusId.SLEEP, 100.0, rng), "[C10] Target afflicted with SLEEP")
	var disarm_res: Dictionary = steal_sys.attempt_disarm(thief_u, target_u, rng)
	_assert(bool(disarm_res["success"]) and bool(disarm_res["bypassed_resist"]) and target_u.equipment_unlocked, "[C10] Disarm bypasses resistance on SLEEP target and unlocks equipment")

	var steal_res: Dictionary = steal_sys.attempt_steal(thief_u, target_u, inv, rng)
	_assert(
		bool(steal_res["success"]) and bool(steal_res["bypassed_resist"])
		and String(steal_res.get("item_id", "")) == "item_goblin_dagger"
		and target_u.stealable_items.is_empty()
		and inv.find_items_by_id("item_goblin_dagger").size() == 1,
		"[C10] Steal bypasses resistance on SLEEP target and delivers item straight to PartyInventory"
	)

	# C11: 확정 도주 + 소환수 생존 중 파티원 전원 사망 시 전멸 판정
	var eng_flee: CombatEngine = CombatEngine.new()
	var ended_outcomes: Array[String] = []
	eng_flee.combat_ended.connect(func(out: String) -> void: ended_outcomes.append(out))
	eng_flee.start_combat([thief_ch], [["slime"]], db, inv, true, rng, 0.5)
	_assert(eng_flee.attempt_flee(true) and not eng_flee.is_active and ended_outcomes.size() == 1 and ended_outcomes[0] == "fled", "[C11] Guaranteed flee ends combat immediately with 'fled'")

	var eng_wipe: CombatEngine = CombatEngine.new()
	var wipe_outcomes: Array[String] = []
	eng_wipe.combat_ended.connect(func(out: String) -> void: wipe_outcomes.append(out))
	eng_wipe.start_combat([thief_ch], [["goblin"]], db, inv, true, rng, 0.5)
	var live_summon: CombatUnit = eng_wipe.summon_ally("slime", db)
	eng_wipe.get_unit_by_id("thief_1").take_damage(999)
	_assert(live_summon.is_alive() and eng_wipe.is_party_wiped(), "[C11] Party is wiped when all PARTY_MEMBERs are DEAD even if SUMMON is alive")
	eng_wipe.execute_round()
	_assert(not eng_wipe.is_active and wipe_outcomes.size() == 1 and wipe_outcomes[0] == "wiped", "[C11] CombatEngine emits 'wiped' outcome and unsummons summon")

	# C11 통합: CombatManager.on_party_wiped() -> SaveManager.restore_field_entry_snapshot()
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed != null:
		var main: Node = main_packed.instantiate()
		root.add_child(main)
		await process_frame
		await process_frame

		var pm: Node = main.get_node("PartyManager")
		var sm: Node = main.get_node("SaveManager")
		var combat_mgr: Node = main.get_node("CombatManager")
		pm.gold = 450
		pm.party_inventory.add_item("item_snapshot_herb", 2, true)
		var slot0_orig_hp: int = pm.get_member_at(0).chp
		sm.save_field_entry_snapshot()

		# 전투 손실 + 전멸 상태 변조 후 on_party_wiped() 복원 검증
		pm.gold = 0
		pm.party_inventory.clear()
		for i: int in range(6):
			var m: CharacterData = pm.get_member_at(i)
			if m != null:
				m.set_dead()
		_assert(pm.is_wiped_out(), "[C11] Party mutated to wiped state before on_party_wiped()")
		_assert(combat_mgr.on_party_wiped(), "[C11] CombatManager.on_party_wiped() invokes SaveManager.restore_field_entry_snapshot()")
		_assert(
			pm.gold == 450
			and not pm.is_wiped_out()
			and pm.get_member_at(0).chp == slot0_orig_hp
			and pm.party_inventory.find_items_by_id("item_snapshot_herb").size() == 1,
			"[C11] Field entry snapshot restored exact gold, alive HP, and inventory on wipeout"
		)

		main.queue_free()
		await process_frame


## 31. C12(적 기습 턴 경과 후에도 직전 커맨드 리피트 히스토리 보존 + 자동 공격 일괄 배정 + CombatUI 연동) 검증
func test_combat_repeat_preserved_after_enemy_ambush_and_auto() -> void:
	print("-- test_combat_repeat_preserved_after_enemy_ambush_and_auto --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var inv: PartyInventory = PartyInventory.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2026

	var front_ch: CharacterData = _make_test_char("front_war", "전열전사", 60)
	var back_ch: CharacterData = _make_test_char("back_mage", "후열마법사", 40)
	var slots: Array = [front_ch, null, null, back_ch, null, null]

	# 1) 1차 전투에서 플레이어가 방어/공격 커맨드를 입력해 히스토리 생성
	var eng: CombatEngine = CombatEngine.new()
	eng.start_combat_from_slots(slots, [["slime"]], db, inv, true, rng, 0.5)
	eng.get_unit_by_id("back_mage").weapon_range = "L"
	eng.queue_command("front_war", {"action": "defend"})
	eng.queue_command("back_mage", {"action": "attack", "target_id": eng.enemy_units[0].unit_id})
	eng.execute_round()
	_assert(eng.has_last_player_commands(), "[C12] Player command history recorded after normal round")

	# 2) 2차 전투가 적 기습(ENEMY_AMBUSH)으로 시작해 라운드 1에 아군이 행동하지 못해도 히스토리 보존 확인
	eng.start_combat_from_slots(slots, [["slime", "goblin"]], db, inv, false, rng, 0.95)
	_assert(eng.ambush_state == CombatEngine.AmbushState.ENEMY_AMBUSH, "[C12] Second battle starts with ENEMY_AMBUSH")
	var ambush_r1: Array[Dictionary] = eng.execute_round()
	var ally_acted_in_ambush: bool = false
	for ar: Dictionary in ambush_r1:
		if String(ar.get("actor_id", "")) in ["front_war", "back_mage"]:
			ally_acted_in_ambush = true
	_assert(not ally_acted_in_ambush, "[C12] Allies do not act during ENEMY_AMBUSH round 1")
	_assert(eng.has_last_player_commands(), "[C12] _last_player_commands preserved after ENEMY_AMBUSH round")

	var repeated: Array[Dictionary] = eng.apply_repeat_commands()
	_assert(repeated.size() == 2, "[C12] apply_repeat_commands() restores both ally commands after ambush")
	var found_defend: bool = false
	var found_attack_retargeted: bool = false
	for rc: Dictionary in repeated:
		if String(rc.get("unit_id", "")) == "front_war" and String(rc.get("action", "")) == "defend":
			found_defend = true
		if String(rc.get("unit_id", "")) == "back_mage" and String(rc.get("action", "")) == "attack":
			var tid: String = String(rc.get("target_id", ""))
			if eng.get_unit_by_id(tid) != null and eng.get_unit_by_id(tid).is_alive():
				found_attack_retargeted = true
	_assert(found_defend and found_attack_retargeted, "[C12] Repeat replays exact saved actions and retargets living enemy")

	# 3) 자동 공격(Auto Attack): 사거리 내 공격 배정 + 사거리 불가 후열 단거리 유닛은 방어 폴백
	eng.get_unit_by_id("front_war").weapon_range = "S"
	eng.get_unit_by_id("back_mage").weapon_range = "S" # 후열 S 사거리는 적 공격 불가 -> defend 폴백
	var auto_cmds: Array[Dictionary] = eng.apply_auto_attack_commands()
	var front_auto_ok: bool = false
	var back_auto_fallback_ok: bool = false
	for ac: Dictionary in auto_cmds:
		if String(ac.get("unit_id", "")) == "front_war" and String(ac.get("action", "")) == "attack":
			front_auto_ok = true
		if String(ac.get("unit_id", "")) == "back_mage" and String(ac.get("action", "")) == "defend":
			back_auto_fallback_ok = true
	_assert(front_auto_ok and back_auto_fallback_ok, "[C12] Auto-attack assigns reachable attack and defends if out of range")

	# 4) CombatUI 어댑터 통합 확인 (리피트/자동 공격/숨기/훔치기 버튼 연결 및 실행)
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed != null:
		var main: Node = main_packed.instantiate()
		root.add_child(main)
		await process_frame
		await process_frame

		var combat_mgr: Node = main.get_node("CombatManager")
		var combat_ui: Control = main.get_node("DebugHUD/CombatUI") as Control
		var transition: Node = main.get_node("ScreenTransition")
		var dtc: Resource = transition.get_preset(&"dungeon_to_combat")
		var ctd: Resource = transition.get_preset(&"combat_to_dungeon")
		dtc.enabled = false
		ctd.enabled = false
		combat_mgr.encounter_banner_duration = 0.0
		combat_mgr.action_delay = 0.0
		combat_mgr.log_line_delay = 0.0
		combat_mgr.flee_chance = 1.0

		combat_mgr.start_combat(["slime", "goblin"])
		await process_frame
		await process_frame
		_assert(combat_ui.get_command_buttons().size() == 9, "[C12] CombatUI exposes unified command menu including Hide/Steal/Repeat/Auto-Attack")
		_assert(combat_mgr.submit_auto_attack_commands(), "[C12] CombatManager.submit_auto_attack_commands() executes full round cleanly")
		await process_frame
		_assert(combat_mgr.has_repeat_commands(), "[C12] CombatManager preserves repeat command history after round")

		for _i: int in range(6):
			if combat_mgr.phase == 2:
				combat_mgr.submit_command(3) # FLEE
		await process_frame
		dtc.enabled = true
		ctd.enabled = true
		main.queue_free()
		await process_frame


## =========================================================
## SPEC-11 추상 스킬 모디파이어 엔진 (S01~S07) 단위 및 통합 테스트
## =========================================================

## 32. S01~S07 skills.json 확장 스키마 로드 및 DataDB.validate_all() Enum 오류 탐지 검증
func test_skill_db_schema_validation() -> void:
	print("-- test_skill_db_schema_validation --")
	var db: DataDB = DataDB.new()
	_assert(db.load_all() == OK, "[S01] DataDB.load_all() loads expanded SPEC-11 skills.json")
	var errs: Array[String] = db.validate_all()
	_assert(errs.is_empty(), "[S01] Expanded skills.json passes DataDB.validate_all() with 0 errors (got %s)" % str(errs))
	_assert(db.get_all_skills().size() >= 10, "[S01] skills.json includes >= 10 representative sample skills")

	# 잘못된 kind / trigger_phase / cost.type / condition.type / op / formula / stack_mode / stat_id 오류 탐지
	var bad_db: DataDB = DataDB.new()
	bad_db.load_from_dicts({
		"alignments": [{"id": "neutral", "name_key": "A", "short_key": "S"}],
		"genders": [{"id": "neutral", "name_key": "G"}],
		"skills": [
			{
				"id": "bad_skill_1",
				"name_key": "SKILL_BAD_NAME",
				"desc_key": "SKILL_BAD_DESC",
				"kind": "INVALID_KIND",
				"trigger_phase": "invalid_phase",
				"unlock_lv": 1,
				"cost": {"type": "invalid_cost", "value": 1},
				"conditions": [{"type": "invalid_cond"}],
				"modifiers": [
					{
						"op": "invalid_op",
						"formula": "invalid_formula",
						"coeff": 1.0,
						"stack_mode": "invalid_stack",
					},
					{
						"op": "ac_add",
						"formula": "stat_ratio",
						"stat_id": "unknown_stat",
						"coeff": 1.0,
						"stack_mode": "add",
					},
				],
			},
		],
		"races": [],
		"classes": [],
		"monsters_combat": [],
		"growth_weights": {},
	})
	var bad_errs: Array[String] = bad_db.validate_all()
	var joined: String = "\n".join(bad_errs)
	_assert(bad_errs.size() >= 8, "[S01] validate_all() catches all invalid skill enum fields (count=%d)" % bad_errs.size())
	_assert(joined.contains("invalid kind 'INVALID_KIND'"), "[S01] Detects invalid skill kind")
	_assert(joined.contains("invalid trigger_phase 'invalid_phase'"), "[S02] Detects invalid trigger_phase")
	_assert(joined.contains("invalid cost.type 'invalid_cost'"), "[S07] Detects invalid cost.type")
	_assert(joined.contains("invalid condition type 'invalid_cond'"), "[S06] Detects invalid condition type")
	_assert(joined.contains("invalid modifier op 'invalid_op'"), "[S03] Detects invalid modifier op")
	_assert(joined.contains("invalid modifier formula 'invalid_formula'"), "[S04] Detects invalid modifier formula")
	_assert(joined.contains("invalid modifier stack_mode 'invalid_stack'"), "[S05] Detects invalid modifier stack_mode")
	_assert(joined.contains("requires valid stat_id"), "[S04] Detects invalid stat_id on stat_ratio")


## 33. S04(formula 4종 + cap) 및 S05(stack_mode 4종 add/mult/max/override) 검증
func test_skill_formulas_and_stack_modes() -> void:
	print("-- test_skill_formulas_and_stack_modes --")
	var eng: SkillModifierEngine = SkillModifierEngine.new()
	var gs: GrowthSystem = GrowthSystem.new()

	var ch: CharacterData = _make_test_char("formula_hero", "공식영웅", 100)
	ch.level = 34 # sqrt(34 - 25) = sqrt(9) = 3.0
	ch.stats["vit"] = 18
	var u: CombatUnit = CombatUnit.from_character(ch, 0, null)

	# S04: flat / linear_lv / sqrt_lv / stat_ratio + cap
	var v_flat: float = eng.eval_formula({"formula": "flat", "coeff": 12.5, "cap": null}, u)
	_assert(is_equal_approx(v_flat, 12.5), "[S04] flat formula returns coeff (12.5)")

	var v_lin: float = eng.eval_formula({"formula": "linear_lv", "coeff": 2.0, "lv_offset": 10, "cap": null}, u)
	_assert(is_equal_approx(v_lin, 48.0), "[S04] linear_lv formula (34-10)*2.0 == 48.0")

	var v_lin_cap: float = eng.eval_formula({"formula": "linear_lv", "coeff": 2.0, "lv_offset": 10, "cap": 30.0}, u)
	_assert(is_equal_approx(v_lin_cap, 30.0), "[S04] linear_lv respects cap == 30.0")

	var v_sqrt: float = eng.eval_formula({"formula": "sqrt_lv", "coeff": 5.0, "lv_offset": 25, "cap": null}, u)
	var expected_sqrt: float = gs.calc_mastery_bonus(34, 25, 5.0, null)
	_assert(is_equal_approx(v_sqrt, 15.0) and is_equal_approx(v_sqrt, expected_sqrt), "[S04] sqrt_lv matches GrowthSystem.calc_mastery_bonus (15.0)")

	var v_stat: float = eng.eval_formula({"formula": "stat_ratio", "stat_id": "vit", "coeff": 0.5, "cap": 20.0}, u)
	_assert(is_equal_approx(v_stat, 9.0), "[S04] stat_ratio VIT(18) * 0.5 == 9.0")

	# S05: stack_mode add / mult / max / override
	var s_add: float = eng.combine_numeric_modifiers([
		{"value": 15.0, "stack_mode": "add"},
		{"value": 25.0, "stack_mode": "add"},
	], true)
	_assert(is_equal_approx(s_add, 40.0), "[S05] stack_mode 'add' sums values (15 + 25 = 40)")

	var s_mult: float = eng.combine_numeric_modifiers([
		{"value": 20.0, "stack_mode": "mult"},
		{"value": 50.0, "stack_mode": "mult"},
	], true)
	# (1.0 * 1.2 * 1.5 - 1.0) * 100 = 80.0%
	_assert(is_equal_approx(s_mult, 80.0), "[S05] stack_mode 'mult' compounds percentages (+20% * +50% = +80%)")

	var s_add_then_mult: float = eng.combine_numeric_modifiers([
		{"value": 50.0, "stack_mode": "add"},
		{"value": 20.0, "stack_mode": "mult"},
	], true)
	# (1.5 * 1.2 - 1.0) * 100 = 80.0%
	_assert(is_equal_approx(s_add_then_mult, 80.0), "[S05] stack_mode 'add' (+50%) then 'mult' (+20%) == +80%")

	var s_max: float = eng.combine_numeric_modifiers([
		{"value": 25.0, "stack_mode": "max"},
		{"value": 60.0, "stack_mode": "max"},
		{"value": 40.0, "stack_mode": "max"},
	], false)
	_assert(is_equal_approx(s_max, 60.0), "[S05] stack_mode 'max' selects maximum (60.0)")

	var s_override: float = eng.combine_numeric_modifiers([
		{"value": 10.0, "stack_mode": "add"},
		{"value": -5.0, "stack_mode": "override"},
	], false)
	_assert(is_equal_approx(s_override, -5.0), "[S05] stack_mode 'override' overwrites accumulated value (-5.0)")


## 34. S06(conditions 8종 AND 평가) 및 S07(cost 6종 검증·차감) 검증
func test_skill_conditions_and_costs() -> void:
	print("-- test_skill_conditions_and_costs --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var eng: SkillModifierEngine = SkillModifierEngine.new()
	var st_sys: StatusSystem = StatusSystem.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 11

	var ch: CharacterData = _make_test_char("cond_hero", "조건영웅", 50)
	ch.race_id = "origin_01"
	ch.class_id = "class_01"
	ch.level = 5
	ch.class_change_count = 0
	ch.tags = ["humanoid"]
	ch.set_spell_slot("arcane", 1, 2, 1)

	var u: CombatUnit = CombatUnit.from_character(ch, 0, db)
	var tgt: CombatUnit = CombatUnit.new()
	tgt.unit_id = "cond_tgt"
	tgt.hp = 40
	tgt.mhp = 40
	var ctx: Dictionary = {"target": tgt, "data_db": db}

	# S06: 개별 조건 + AND 결합 검증
	_assert(eng.evaluate_conditions([], u, ctx), "[S06] Empty conditions array evaluates to true")
	_assert(eng.evaluate_conditions([{"type": "is_innocent"}, {"type": "is_front_row"}, {"type": "has_tag", "params": {"tag": "humanoid"}}], u, ctx), "[S06] AND passes when innocent + front_row + has_tag")
	ch.class_change_count = 1
	_assert(not eng.evaluate_conditions([{"type": "is_innocent"}], u, ctx), "[S06] is_innocent returns false after class change")
	_assert(not eng.evaluate_conditions([{"type": "is_back_row"}], u, ctx), "[S06] is_back_row false for front-row unit")
	u.is_front_row = false
	_assert(eng.evaluate_conditions([{"type": "is_back_row"}], u, ctx), "[S06] is_back_row true for back-row unit")

	u.hp = 45 # 90%
	_assert(not eng.evaluate_conditions([{"type": "hp_below_pct", "params": {"pct": 50.0}}], u, ctx), "[S06] hp_below_pct(50%) false at 90% HP")
	u.hp = 25 # 50%
	_assert(eng.evaluate_conditions([{"type": "hp_below_pct", "params": {"pct": 50.0}}], u, ctx), "[S06] hp_below_pct(50%) true at 50% HP")

	_assert(not eng.evaluate_conditions([{"type": "is_hidden"}], u, ctx), "[S06] is_hidden false initially")
	u.is_hidden = true
	_assert(eng.evaluate_conditions([{"type": "is_hidden"}], u, ctx), "[S06] is_hidden true when hidden")

	_assert(not eng.evaluate_conditions([{"type": "target_has_status", "params": {"status_id": "poison"}}], u, ctx), "[S06] target_has_status(poison) false on healthy target")
	st_sys.apply_status(tgt, StatusSystem.StatusId.POISON, 100.0, rng)
	_assert(eng.evaluate_conditions([{"type": "target_has_status", "params": {"status_id": "poison"}}], u, ctx), "[S06] target_has_status(poison) true on poisoned target")
	_assert(eng.evaluate_conditions([{"type": "target_has_status", "params": {"status_id": "any"}}], u, ctx), "[S06] target_has_status(any) true on poisoned target")

	_assert(not eng.evaluate_conditions([{"type": "equip_tag", "params": {"tag": "katana"}}], u, ctx), "[S06] equip_tag returns safe false when equipment table unimplemented/unequipped")

	# S07: 6종 비용 검증 및 차감
	u.hp = 20
	u.mhp = 50
	var sk_none: Dictionary = {"id": "c_none", "cost": {"type": "none", "value": 0}}
	_assert(eng.can_pay_cost(u, sk_none) and eng.pay_cost(u, sk_none, db), "[S07] cost 'none' always succeeds")

	var sk_hp_flat: Dictionary = {"id": "c_hp_flat", "cost": {"type": "hp_flat", "value": 5}}
	_assert(eng.can_pay_cost(u, sk_hp_flat) and eng.pay_cost(u, sk_hp_flat, db) and u.hp == 15, "[S07] cost 'hp_flat' deducts 5 HP (20 -> 15)")
	u.hp = 5
	_assert(not eng.can_pay_cost(u, sk_hp_flat), "[S07] cost 'hp_flat' prevents self-KO when hp <= cost")

	u.hp = 20 # mhp=50 -> 20% = 10 HP
	var sk_hp_pct: Dictionary = {"id": "c_hp_pct", "cost": {"type": "hp_pct", "value": 20}}
	_assert(eng.can_pay_cost(u, sk_hp_pct) and eng.pay_cost(u, sk_hp_pct, db) and u.hp == 10, "[S07] cost 'hp_pct' (20% of 50 = 10) deducts 10 HP (20 -> 10)")
	_assert(not eng.can_pay_cost(u, sk_hp_pct), "[S07] cost 'hp_pct' prevents self-KO when hp == amount")

	var sk_lv_drain: Dictionary = {"id": "c_lv", "cost": {"type": "level_drain", "value": 2}}
	_assert(eng.can_pay_cost(u, sk_lv_drain) and eng.pay_cost(u, sk_lv_drain, db) and ch.level == 3 and u.level == 3, "[S07] cost 'level_drain' delegates to GrowthSystem (Lv 5 -> 3)")
	ch.level = 2
	u.level = 2
	_assert(not eng.can_pay_cost(u, sk_lv_drain), "[S07] cost 'level_drain' rejected when level <= drain cost")

	var sk_uses: Dictionary = {"id": "c_uses", "cost": {"type": "uses_per_battle", "value": 2}}
	_assert(eng.get_remaining_uses(u, sk_uses) == 2 and eng.pay_cost(u, sk_uses, db) and eng.get_remaining_uses(u, sk_uses) == 1, "[S07] cost 'uses_per_battle' decrements remaining uses (2 -> 1)")
	_assert(eng.pay_cost(u, sk_uses, db) and not eng.can_pay_cost(u, sk_uses), "[S07] cost 'uses_per_battle' blocks when uses exhausted")

	var sk_slot: Dictionary = {"id": "c_slot", "cost": {"type": "spell_slot", "value": 1, "params": {"school": "arcane", "tier": 1}}}
	_assert(eng.can_pay_cost(u, sk_slot) and eng.pay_cost(u, sk_slot, db), "[S07] cost 'spell_slot' consumes CharacterData spell slot")
	_assert(not eng.can_pay_cost(u, sk_slot), "[S07] cost 'spell_slot' blocks when slot depleted")


## 35. S02/S03 전투 훅 통합 검증 (on_stat_calc / on_battle_start / on_before_attack / on_damage_calc / on_after_hit 연격상한 / on_receive_hit 반격·재반격금지 / on_turn_end 재생)
func test_skill_combat_hooks_passive_and_reaction() -> void:
	print("-- test_skill_combat_hooks_passive_and_reaction --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var inv: PartyInventory = PartyInventory.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2027

	# 커스텀 인메모리 DB로 결정적 100% 연격/반격/속성/피격경감까지 정밀 검증
	var test_skills: Array[Dictionary] = db.get_all_skills()
	test_skills.append({
		"id": "test_extra_100",
		"name_key": "SKILL_DOUBLE_STRIKE_NAME",
		"desc_key": "SKILL_DOUBLE_STRIKE_DESC",
		"kind": "PASSIVE",
		"trigger_phase": "on_after_hit",
		"unlock_lv": 1,
		"cost": {"type": "none", "value": 0},
		"conditions": [],
		"modifiers": [{"op": "extra_attack_chance", "formula": "flat", "coeff": 100.0, "cap": 100.0, "stack_mode": "add", "params": {}}],
	})
	test_skills.append({
		"id": "test_counter_100",
		"name_key": "SKILL_COUNTER_STANCE_NAME",
		"desc_key": "SKILL_COUNTER_STANCE_DESC",
		"kind": "REACTION",
		"trigger_phase": "on_receive_hit",
		"unlock_lv": 1,
		"cost": {"type": "none", "value": 0},
		"conditions": [],
		"modifiers": [{"op": "counter_attack_chance", "formula": "flat", "coeff": 100.0, "cap": 100.0, "stack_mode": "max", "params": {}}],
	})
	test_skills.append({
		"id": "test_fire_amp",
		"name_key": "SKILL_PHYS_MASTERY_NAME",
		"desc_key": "SKILL_PHYS_MASTERY_DESC",
		"kind": "PASSIVE",
		"trigger_phase": "on_damage_calc",
		"unlock_lv": 1,
		"cost": {"type": "none", "value": 0},
		"conditions": [],
		"modifiers": [
			{"op": "element_atk_add", "formula": "flat", "coeff": 50.0, "cap": null, "stack_mode": "add", "params": {"element_id": "fire"}},
			{"op": "phys_dmg_mult_pct", "formula": "flat", "coeff": 100.0, "cap": null, "stack_mode": "add", "params": {}},
		],
	})
	test_skills.append({
		"id": "test_fire_shield",
		"name_key": "SKILL_IRON_BARRIER_NAME",
		"desc_key": "SKILL_IRON_BARRIER_DESC",
		"kind": "PASSIVE",
		"trigger_phase": "on_damage_calc",
		"unlock_lv": 1,
		"cost": {"type": "none", "value": 0},
		"conditions": [],
		"modifiers": [
			{"op": "element_def_add", "formula": "flat", "coeff": 100.0, "cap": null, "stack_mode": "add", "params": {"element_id": "fire"}},
		],
	})
	var custom_db: DataDB = DataDB.new()
	custom_db.load_from_dicts({
		"alignments": db.get_all_alignments(),
		"genders": db.get_all_genders(),
		"skills": test_skills,
		"races": db.get_all_races(),
		"classes": db.get_all_classes(),
		"monsters_combat": db.get_all_monsters_combat(),
		"growth_weights": db.get_growth_weights(),
	})

	# 1) on_stat_calc (ac_add / resist_add) + on_battle_start (barrier_stack_grant) + on_turn_end (turn_hp_regen)
	var hero: CharacterData = _make_test_char("hook_hero", "훅전사", 100)
	hero.race_id = "origin_01"
	hero.class_id = "class_01"
	hero.class_change_count = 0
	hero.stats["vit"] = 20
	hero.chp = 60 # 60% HP <= 80% 조건 충족

	var eng: CombatEngine = CombatEngine.new()
	eng.start_combat([hero], [[{"id": "beast_dummy", "display_name": "야수더미", "ac": 20, "hp_range": [500, 500], "agi": 5, "race_tags": ["beast"], "attacks": [{"count": 1, "min_dmg": 4, "max_dmg": 4, "element": "physical"}]}]], custom_db, inv, true, rng, 0.5)
	var h_u: CombatUnit = eng.get_unit_by_id("hook_hero")
	var e_u: CombatUnit = eng.enemy_units[0]
	h_u.base_dmg_min = 10
	h_u.base_dmg_max = 10
	h_u.base_hits = 1

	# on_stat_calc: skill_innocent_grace (-2 AC, +15% all resist)
	var base_ac: int = h_u.ac
	h_u.skill_ids = ["skill_innocent_grace", "skill_iron_barrier", "skill_vital_regen"]
	eng.refresh_unit_stat_modifiers(h_u)
	eng.apply_battle_start_modifiers(h_u)
	_assert(h_u.get_effective_ac() == base_ac - 2, "[S03] on_stat_calc ac_add lowers effective AC by 2")
	_assert(h_u.get_effective_status_resist("sleep") >= 15.0, "[S03] on_stat_calc resist_add('all') boosts status resistance")
	_assert(int(h_u.barriers.get("drain", 0)) == 1, "[S02/S03] on_battle_start barrier_stack_grant adds 1 drain barrier stack")

	# on_turn_end: skill_vital_regen (VIT 20 * 0.5 = 10 HP 재생)
	var hp_before_turn_end: int = h_u.hp
	eng.queue_command("hook_hero", {"action": "defend"})
	eng.execute_round({e_u.unit_id: {"action": "defend"}})
	_assert(h_u.hp == hp_before_turn_end + 10, "[S02/S03] on_turn_end turn_hp_regen restores VIT-scaled HP (+10)")

	# 2) on_before_attack: range_override (후열 S 무기 -> L로 확장해 후열 적 타격)
	h_u.is_front_row = false
	h_u.weapon_range = "S"
	e_u.is_front_row = false
	h_u.skill_ids = []
	eng.queue_command("hook_hero", {"action": "attack", "target_id": e_u.unit_id})
	var r_oor: Array[Dictionary] = eng.execute_round({e_u.unit_id: {"action": "defend"}})
	var h_oor: Dictionary = _find_actor_result(r_oor, "hook_hero")
	_assert(String(h_oor.get("reason", "")) == "out_of_range", "[S03] Back-row S weapon fails out_of_range without range_override")

	h_u.skill_ids = ["skill_long_reach"]
	eng.queue_command("hook_hero", {"action": "attack", "target_id": e_u.unit_id, "hit_bonus": 30})
	var r_reach: Array[Dictionary] = eng.execute_round({e_u.unit_id: {"action": "defend"}})
	var h_reach: Dictionary = _find_actor_result(r_reach, "hook_hero")
	_assert(bool(h_reach.get("success", false)) and int(h_reach.get("damage", 0)) > 0, "[S02/S03] on_before_attack range_override('L') allows back-row attack to reach back-row enemy")

	# 3) on_damage_calc: phys_dmg_mult_pct + race_mult_step (beast -> ○ 1.5x) + element_def_add(fire 100% immune)
	h_u.is_front_row = true
	e_u.is_front_row = true
	h_u.skill_ids = ["test_fire_amp", "skill_beast_slayer"]
	eng.queue_command("hook_hero", {"action": "attack", "target_id": e_u.unit_id, "hit_bonus": 40, "element": "physical"})
	var r_dmg: Array[Dictionary] = eng.execute_round({e_u.unit_id: {"action": "defend"}})
	var h_dmg: Dictionary = _find_actor_result(r_dmg, "hook_hero")
	# base 10 * defending(0.5x -> 5) * (1 + 100%) = 10 * beast_slayer ○(1.5x) = 15
	_assert(
		String(h_dmg.get("race_tier", "")) == "○" and int(h_dmg.get("damage", 0)) == 15,
		"[S02/S03] on_damage_calc applies phys_dmg_mult_pct(+100%%) and race_mult_step(beast -> ○ 1.5x) (dmg=%d)" % int(h_dmg.get("damage", 0))
	)

	e_u.skill_ids = ["test_fire_shield"]
	eng.queue_command("hook_hero", {"action": "attack", "target_id": e_u.unit_id, "hit_bonus": 40, "element": "fire"})
	var r_fire: Array[Dictionary] = eng.execute_round({e_u.unit_id: {"action": "defend"}})
	var h_fire: Dictionary = _find_actor_result(r_fire, "hook_hero")
	_assert(bool(h_fire.get("immune", false)) and int(h_fire.get("damage", -1)) == 0, "[S03] on_damage_calc element_def_add(fire +100%) grants fire immunity")

	# 4) on_after_hit 연격(extra_attack_chance=100% -> MAX_EXTRA_ATTACKS=3 상한 엄수)
	e_u.skill_ids = []
	h_u.skill_ids = ["test_extra_100"]
	h_u.base_hits = 4 # 다단 타수로 5% 단일 빗나감 변수 제거, 연격 상한(3) 결정적 검증
	eng.queue_command("hook_hero", {"action": "attack", "target_id": e_u.unit_id, "hit_bonus": 40})
	var r_extra: Array[Dictionary] = eng.execute_round({e_u.unit_id: {"action": "defend"}})
	var h_extra: Dictionary = _find_actor_result(r_extra, "hook_hero")
	var extra_list: Array = h_extra.get("extra_attacks", []) as Array
	_assert(extra_list.size() == SkillModifierEngine.MAX_EXTRA_ATTACKS, "[S03] on_after_hit extra_attack_chance triggers and caps cleanly at MAX_EXTRA_ATTACKS=3 (got %d)" % extra_list.size())

	# 5) on_receive_hit 반격(counter_attack_chance=100%) 및 반격에 대한 재반격 금지 + 사거리 미충족 시 반격 불발
	h_u.skill_ids = ["test_counter_100"]
	e_u.skill_ids = ["test_counter_100"]
	e_u.base_hits = 4
	e_u.hit_bonus = 40
	h_u.ac = 20
	e_u.ac = 20
	var hero_hp_before_counter: int = h_u.hp
	eng.queue_command("hook_hero", {"action": "attack", "target_id": e_u.unit_id, "hit_bonus": 40})
	var r_cnt: Array[Dictionary] = eng.execute_round({e_u.unit_id: {"action": "defend"}})
	var h_cnt: Dictionary = _find_actor_result(r_cnt, "hook_hero")
	var cnt_res: Dictionary = h_cnt.get("counter_attack", {}) as Dictionary
	_assert(
		not cnt_res.is_empty() and bool(cnt_res.get("is_counter", false)) and h_u.hp < hero_hp_before_counter,
		"[S02/S03] on_receive_hit counter_attack_chance executes counter-attack against attacker"
	)
	_assert(
		(cnt_res.get("counter_attack", {}) as Dictionary).is_empty(),
		"[S03] Counter-attack strictly forbids re-counter even when both units have 100% counter chance"
	)

	# 사거리 미충족 시 반격 불발 확인 (아군 후열 L 공격 -> 적 전열 S 무기는 후열 반격 불가)
	h_u.is_front_row = false
	h_u.weapon_range = "L"
	e_u.is_front_row = true
	e_u.weapon_range = "S"
	eng.queue_command("hook_hero", {"action": "attack", "target_id": e_u.unit_id, "hit_bonus": 40})
	var r_no_cnt: Array[Dictionary] = eng.execute_round({e_u.unit_id: {"action": "defend"}})
	var h_no_cnt: Dictionary = _find_actor_result(r_no_cnt, "hook_hero")
	_assert(
		bool(h_no_cnt.get("success", false)) and (h_no_cnt.get("counter_attack", {}) as Dictionary).is_empty(),
		"[S03] Counter-attack does not trigger when defender cannot reach back-row attacker"
	)


## 36. S01/S03/S07 ACTIVE 스킬 실행, unlock_command 커맨드 해금 및 CombatUI 통합 검증
func test_skill_active_command_and_unlock() -> void:
	print("-- test_skill_active_command_and_unlock --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var inv: PartyInventory = PartyInventory.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3030

	var ch: CharacterData = _make_test_char("act_hero", "액티브영웅", 60)
	ch.race_id = "origin_01"
	ch.class_id = "class_01"
	var eng: CombatEngine = CombatEngine.new()
	eng.start_combat([ch], [["goblin"]], db, inv, true, rng, 0.5)
	var u: CombatUnit = eng.get_unit_by_id("act_hero")
	var gob: CombatUnit = eng.enemy_units[0]
	gob.hp = 200
	gob.mhp = 200
	gob.ac = 20
	gob.status_resists.clear()
	u.hit_bonus = 40

	# unlock_command 검증: 기본(class_01)은 hide/steal 미해금 -> skill_shadow_craft 추가 시 해금
	var base_cmds: Array[String] = eng.get_available_commands("act_hero")
	_assert(not base_cmds.has("hide") and not base_cmds.has("steal"), "[S03] hide/steal commands locked before unlock_command skill")
	u.skill_ids.append("skill_shadow_craft")
	var unlocked_cmds: Array[String] = eng.get_available_commands("act_hero")
	_assert(unlocked_cmds.has("hide") and unlocked_cmds.has("steal"), "[S02/S03] on_command_select unlock_command unlocks hide & steal")

	# ACTIVE 스킬 실행: skill_blood_slash (HP 5 소모, QUICK 우선순위, +60% 피해)
	u.skill_ids.append("skill_blood_slash")
	u.skill_ids.append("skill_aegis_ward")
	var hp_before: int = u.hp
	var gob_hp_before: int = gob.hp
	eng.queue_command("act_hero", {"action": "skill", "skill_id": "skill_blood_slash", "target_id": gob.unit_id})
	var r1: Array[Dictionary] = eng.execute_round({gob.unit_id: {"action": "defend"}})
	_assert(u.hp == hp_before - 5 and gob.hp < gob_hp_before, "[S01/S07] ACTIVE skill_blood_slash deducts 5 HP cost and deals physical damage")
	_assert(String(r1[0].get("actor_id", "")) == "act_hero" and bool(r1[0].get("cost_paid", false)), "[S01] ACTIVE skill respects QUICK priority tier and emits result")

	# ACTIVE 스킬 실행: skill_aegis_ward (uses_per_battle 2 -> 브레스 장벽 부여 & 횟수 소진 시 차단)
	eng.queue_command("act_hero", {"action": "skill", "skill_id": "skill_aegis_ward"})
	eng.execute_round({gob.unit_id: {"action": "defend"}})
	eng.queue_command("act_hero", {"action": "skill", "skill_id": "skill_aegis_ward"})
	eng.execute_round({gob.unit_id: {"action": "defend"}})
	_assert(int(u.barriers.get("breath", 0)) == 2, "[S01/S03] ACTIVE skill_aegis_ward grants 2 breath barrier stacks across 2 uses")
	var third_try: Dictionary = eng.execute_active_skill_for_unit(u, "skill_aegis_ward")
	_assert(not bool(third_try.get("success", true)) and String(third_try.get("reason", "")) == "cost_unmet", "[S07] ACTIVE skill blocks 3rd use after uses_per_battle=2 exhausted")

	# 전투 종료 시 uses_per_battle 초기화 확인
	eng.attempt_flee(true)
	_assert(u.skill_battle_uses.is_empty(), "[S07] skill_battle_uses resets cleanly on combat end")

	# CombatUI 연동 검증: 좌측 [스킬] 메뉴에 ACTIVE 스킬(비용/잔여 횟수) 표시, Enter/Space 조작 및 unlock_command 버튼 게이팅
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed != null:
		var main: Node = main_packed.instantiate()
		root.add_child(main)
		await process_frame
		await process_frame

		var combat_mgr: Node = main.get_node("CombatManager")
		var combat_ui: Control = main.get_node("DebugHUD/CombatUI") as Control
		var transition: Node = main.get_node("ScreenTransition")
		var dtc: Resource = transition.get_preset(&"dungeon_to_combat")
		var ctd: Resource = transition.get_preset(&"combat_to_dungeon")
		dtc.enabled = false
		ctd.enabled = false
		combat_mgr.encounter_banner_duration = 0.0
		combat_mgr.action_delay = 0.0
		combat_mgr.log_line_delay = 0.0
		combat_mgr.flee_chance = 1.0

		combat_mgr.start_combat(["slime"])
		await process_frame
		await process_frame

		# 기본 fighter_1: hide/steal 버튼은 unlock_command 미보유로 disabled
		var btns: Array = combat_ui.get_command_buttons()
		_assert((btns[5] as Button).disabled and (btns[6] as Button).disabled, "[CombatUI/S03] Hide & Steal command buttons disabled without unlock_command")

		# fighter_1 유닛에 skill_shadow_craft 부여 시 즉시 버튼 해금
		var slot0_unit: CombatUnit = combat_mgr.get_combat_unit_for_slot(0)
		slot0_unit.skill_ids.append("skill_shadow_craft")
		combat_ui._refresh_command_buttons()
		_assert(not (btns[5] as Button).disabled and not (btns[6] as Button).disabled, "[CombatUI/S03] Hide & Steal command buttons unlock dynamically via skill_shadow_craft")

		# 좌측 [스킬] 진입 (KEY_S -> Skill, KEY_ENTER -> SKILL_SELECT)
		combat_ui._input(_make_key_event(KEY_S))
		combat_ui._input(_make_key_event(KEY_ENTER))
		var sk_entries: Array = combat_ui.get_skill_entries()
		var sk_btns: Array = combat_ui.get_skill_buttons()
		var has_data_entry: bool = false
		for idx_e: int in range(sk_entries.size()):
			var ent: Dictionary = sk_entries[idx_e] as Dictionary
			if String(ent.get("kind", "")) == "data":
				var sk_def: Dictionary = ent.get("skill_def", {}) as Dictionary
				if String(sk_def.get("id", "")) == "skill_basic_strike":
					has_data_entry = true
					_assert((sk_btns[idx_e] as Button).text.contains("3/3"), "[CombatUI/S07] ACTIVE data skill displays remaining uses (3/3)")
		_assert(has_data_entry, "[CombatUI/S01] CombatUI skill menu lists character's ACTIVE data skills from skills.json")

		# Space 취소 -> COMMAND 복귀
		combat_ui._input(_make_key_event(KEY_SPACE))
		_assert(combat_ui._input_sub_mode == 0, "[CombatUI] Space cleanly returns from SKILL_SELECT to COMMAND")

		for _i: int in range(6):
			if combat_mgr.phase == 2:
				combat_mgr.submit_command(3) # FLEE
		await process_frame
		dtc.enabled = true
		ctd.enabled = true
		main.queue_free()
		await process_frame


func _find_actor_result(results: Array[Dictionary], actor_id: String) -> Dictionary:
	for entry: Dictionary in results:
		if String(entry.get("actor_id", "")) == actor_id:
			return entry
	return {}


func _make_key_event(physical_key: Key) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.physical_keycode = physical_key
	ev.pressed = true
	ev.echo = false
	return ev


func _count_visible_cards(cards: Array) -> int:
	var count: int = 0
	for card: Variant in cards:
		if card is Dictionary:
			var panel: Variant = (card as Dictionary).get("panel", null)
			if panel is Control and (panel as Control).visible:
				count += 1
	return count


func _make_test_char(id_val: String, name_val: String, hp_val: int) -> CharacterData:
	var ch: CharacterData = CharacterData.new()
	ch.id = id_val
	ch.display_name = name_val
	ch.mhp = hp_val
	ch.chp = hp_val
	ch.atk = 8
	ch.dex = 10
	return ch
