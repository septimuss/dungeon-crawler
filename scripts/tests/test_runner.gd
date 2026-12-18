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
	print("=== SPEC-08 ~ SPEC-29 / BIOME-01.1 / BIOME-02 Headless Unit & Integration Test Runner ===")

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

	# SPEC-12 suite
	test_spell_db_and_level_up_learning()
	test_spell_class_change_inheritance()
	await test_spell_combat_effects_and_forgets()
	test_camp_auto_heal_rule()
	await test_tavern_status_spell_menu_and_save_compat()

	# SPEC-12.1 suite
	await test_mp_and_legacy_skill_removed()
	await test_camp_ui_open_close_and_transition_lock()
	await test_camp_ui_auto_heal_and_config()
	await test_camp_ui_status_and_spells_view()

	# SPEC-13 suite
	test_item_db_and_inventory_instances()
	test_equipment_slots_conditions_and_dual_wield()
	test_equipment_curse_and_immunity_hook()
	test_equipment_combat_stats_and_equip_tag()
	test_identify_on_town_return_and_item_use()
	await test_ui_tavern_equip_camp_inv_and_combat_item()

	# SPEC-13.1 suite
	test_basic_strike_removed()
	await test_combat_attack_log_hit_format()
	test_starter_party_equipment_loaded()

	# SPEC-14 suite
	test_audio_config_volume_and_sfx_resolution()
	test_audio_miss_suppression_and_db_validation()
	test_audio_save_manager_and_legacy_compat()
	await test_town_combat_audio_ui_integration()

	# SPEC-15 suite
	test_vfx_db_and_asset_registry()
	await test_spell_and_basic_attack_vfx_combat_integration()

	# SPEC-16 suite
	await test_spec16_ui_kit_palette_fallbacks_and_overrides()
	await test_spec16_combat_commands_and_input_guards()
	await test_spec16_combat_log_formatter_and_live_logs()

	# SPEC-17 suite
	test_spec17_status_view_model_aggregation()
	await test_spec17_status_panel_ui_pages_visuals_and_locale()
	await test_spec17_town_and_camp_shared_status_integration()

	# SPEC-18 suite
	await test_spec18_item_detail_vm_chips_overflow_unid_cursed()
	await test_spec18_before_after_compare_bar_verdicts()
	await test_spec18_inline_removed_restrictions_and_save_compat()
	await test_spec18_combat_affinity_panel_shared_sync()
	await test_spec18_top_nav_unification_and_town_camp_equip_detail_flow()

	# SPEC-19 suite
	test_spec19_spell_detail_vm_max4_and_desc_hook()
	test_spec19_town_vs_camp_context_activation()
	test_spec19_out_of_combat_heal_cast_and_slot_depletion()
	await test_spec19_spell_detail_panel_ui_3stage_flow_and_locale()
	await test_spec19_camp_status_spell_split_and_town_shared_integration()
	await test_spec19_global_no_scrollbar_and_equip_matrix_cleanup()

	# SPEC-20 suite
	test_spec20_edge_planner_floor3_invariants()
	test_spec20_edge_planner_tree_exclusions_and_spacing()
	await test_spec20_dungeon_builder_modular_toggle_and_fallbacks()
	test_spec20_asset_registry_static_module_mesh_safety()

	# SPEC-21 suite
	test_spec21_corner_classification_and_invariants()
	await test_spec21_canopy_snapped_to_modular_trees()
	await test_spec21_event_prop_spawn_clearance_and_visibility()
	await test_spec21_swamp_surface_partition_zero_overlap()
	await test_spec21_roundtrip_cleanup_and_optional_fallbacks()

	# SPEC-22 suite
	test_spec22_forest_8_modules_load_uv_and_materials()
	await test_spec22_forest_floor3_multi_variant_batches()
	await test_spec22_event_flower_glb_replaces_fallback_and_cleanup()

	# SPEC-23 suite
	await test_spec23_canopy_density_and_overhang_clearance()
	await test_spec23_bank_foliage_and_event_pad_suppression()
	await test_spec23_environment_ssao_and_glow_layer_preserved()
	await test_spec23_region_sizes_and_5x_roundtrip_zero_leaks()

	# SPEC-24 suite
	test_spec24_pbr_2k_material_loader_and_fallback()
	await test_spec24_dungeon_builder_pbr_overrides_and_swamp_isolation()
	await test_spec24_environment_biome_sun_rotation_and_glow_preserved()
	await test_spec24_roundtrip_pbr_cleanup_and_zero_leaks()

	# SPEC-25 suite
	await test_spec25_biome_intentional_omission_no_forest_leak()
	await test_spec25_unified_indoor_outdoor_event_props()
	await test_spec25_event_prop_triggered_visibility_and_cleanup()
	await test_spec25_extra_reserved_cells_and_forest_regression()

	# SPEC-26 suite
	test_spec26_dungeon_5_modules_load_uv_and_materials()
	await test_spec26_dungeon_floor1_modular_build_and_zero_forest_leak()
	await test_spec26_dungeon_water_floor_partition_and_2k_pbr()
	await test_spec26_dungeon_forest_roundtrip_and_environment_contrast()

	# SPEC-27 suite
	test_spec27_dungeon_vault_rib_module_and_6_module_validation()
	await test_spec27_dungeon_vault_ribs_plan_and_ceiling_255_build()
	await test_spec27_dungeon_lantern_lights_budget_and_roundtrip_zero_leak()
	await test_spec27_dungeon_cool_teal_fog_and_forest_regression_guard()

	# SPEC-28 suite
	await test_spec28_biome_material_strategy_config_and_fallback()
	test_spec28_pbr_triplanar_toggle_and_12_dungeon_maps_load()
	await test_spec28_dungeon_3_material_split_wall_ceiling_trim()
	await test_spec28_dungeon_forest_roundtrip_and_zero_regression()

	# SPEC-29 suite
	test_spec29_event_condition_evaluator()
	test_spec29_game_state_and_save_manager_event_states_compat()
	await test_spec29_state_scenes_and_decor_props_anchors()
	await test_spec29_basic_gimmicks_chest_locked_door_healing_spring()
	test_spec29_map_data_surface_tags_multi_compat()

	# BIOME-01 suite
	test_biome01_8_dungeon_prop_glbs_load_and_contract()
	await test_biome01_floor1_floor2_live_placement_and_state_transitions()
	await test_biome01_floor1_floor2_floor3_roundtrip_zero_leaks_and_forest_invariants()

	# BIOME-01.1 suite
	test_biome01_1_props_pbr_2k_9_maps_load_and_fallback()
	await test_biome01_1_nondestructive_prop_pbr_overrides_and_zero_leaks()

	# BIOME-02 / Arena_GPT suite
	test_biome02_arena_config_6_glbs_and_18_pbr_maps()
	await test_biome02_arena_gpt_map_surfaces_grates_and_vault_build()
	await test_biome02_arena_env_lantern_lights_and_3x_roundtrip_zero_leaks()
	await test_biome02_existing_biomes_zero_regression()

	# Standalone Windows Release Build Pipeline suite
	await test_windows_release_build_pipeline()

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
	var card0_dict: Dictionary = town_ui._party_cards[first_occ_slot] as Dictionary
	var card0_char_id: String = String(card0_dict.get("character_id", ""))
	_assert(
		card0_char_id == pm.party_members[0].id and not card0_dict.has("name_label"),
		"[PartyManageUI] TownUI Galleria card synced immediately after swap without name label"
	)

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
	_assert(sizes_ko["party_slot_0"] == Vector2(188.0, 124.0), "[FixedUI] Party slot fixed at Galleria 188x124")
	_assert(sizes_ko["add_list"] == Vector2(520.0, 420.0), "[FixedUI] Tavern add list fixed at 520x420")
	_assert(sizes_ko["status_dummy"] == Vector2(200.0, 240.0), "[FixedUI] Status dummy menu fixed at 200x240")
	_assert(sizes_ko["status_detail"] == Vector2(810.0, 490.0), "[FixedUI] Shared SPEC-17 StatusPanelUI fixed at 810x490")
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
		if not frame.visible or frame.size != Vector2(188.0, 124.0):
			all_six_frames_visible = false
	_assert(all_six_frames_visible, "[FixedUI] All 6 slot frames stay visible (188x124) even with 1 member")
	pm.init_default_party(main.get_node("GameState").data_db)

	# Config 좌측 메뉴 교체 및 Reset 확인 팝업(480x220) 검증
	town_ui._input(_make_key_event(KEY_S)) # 1: Inn
	town_ui._input(_make_key_event(KEY_S)) # 2: Config
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(int(town_ui.get_screen_state()) == 1, "[FixedUI] Config switches state to TOWN_CONFIG (1)")
	_assert(town_ui.get_left_menu_labels().size() == 6, "[FixedUI] TOWN_CONFIG shows 6 config rows (Save/Load/Reset/Language/BGM/SFX)")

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

	# World Map 좌측 메뉴 교체 검증 (던전 3종: Crypt / Emerald Forest / Arena_GPT)
	town_ui._input(_make_key_event(KEY_W)) # wrap 0 -> 3: World Map
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(int(town_ui.get_screen_state()) == 2 and town_ui.get_left_menu_labels().size() == 3, "[FixedUI] World Map swaps left menu to 3 dungeons")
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
	_assert(st_txt.contains(ch0.display_name) and st_txt.contains("STR") and st_txt.contains("3 / 0 / 0 / 0 / 0 / 0 / 0"), "[Tavern] Shared StatusPanelUI displays SPEC-17 stats and 1~7 tier spell stocks")
	_assert(not town_ui._status_dummy_spells_btn.disabled and not town_ui._status_dummy_equip_btn.disabled, "[Tavern] Status Spells (SPEC-12) and Equip (SPEC-13) buttons are both active")
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(int(town_ui.get_screen_state()) == 13 and not modal.is_open(), "[Tavern] Enter in status result opens TAVERN_STATUS_SPELLS (13)")
	town_ui._input(_make_key_event(KEY_SPACE)) # -> TAVERN_STATUS_RESULT (8)
	_assert(int(town_ui.get_screen_state()) == 8, "[Tavern] Space returns from TAVERN_STATUS_SPELLS to TAVERN_STATUS_RESULT")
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
		var no_char_names: bool = true
		for i: int in range(6):
			var frame: Panel = bar.get_slot_frame(i)
			if frame == null or not frame.visible or frame.size != Vector2(188.0, 124.0):
				all_fixed_size = false
			var vis_txt: String = bar.get_slot_visible_text(i)
			if i in [1, 3, 5]:
				if bar.get_slot_control(i).visible or vis_txt.is_empty():
					empty_slots_ok = false
			else:
				var slot_ch: CharacterData = pm.get_member_at(i)
				if slot_ch != null and vis_txt.contains(slot_ch.display_name):
					no_char_names = false
				if (
					vis_txt.contains("Lv")
					or vis_txt.contains("EXP")
					or vis_txt.contains("BP")
					or vis_txt.contains("/")
					or vis_txt.contains("▼")
				):
					no_forbidden_fields = false
		_assert(all_fixed_size, "[PartyBarUI] %s keeps all 6 slots fixed at 188x124 (no auto-expand)" % label_prefix)
		_assert(empty_slots_ok, "[PartyBarUI] %s shows EMPTY frames on null slots 1, 3, 5" % label_prefix)
		_assert(no_forbidden_fields, "[PartyBarUI] %s omits Lv/EXP/BP/MHP(/)/▼ on occupied cards" % label_prefix)
		_assert(no_char_names, "[PartyBarUI] %s removes character names completely (HP number only)" % label_prefix)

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
		_assert(combat_ui.get_command_buttons().size() == 6, "[C12/SPEC-12/16] CombatUI exposes streamlined 6 top-level character commands (Attack/Skill/Spell/Item/Defend/Flee)")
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

		# 기본 fighter_1: 0 스킬/주문/해금 미보유로 최상위 [스킬]/[주문] 버튼 모두 disabled, 숨기/훔치기는 최상위에 미노출 (SPEC-12 / SPEC-16)
		var btns: Array = combat_ui.get_command_buttons()
		_assert(btns.size() == 6 and (btns[1] as Button).disabled and (btns[2] as Button).disabled, "[CombatUI/S03/SPEC-12] Top-level menu has 6 commands and Skill/Spell buttons are disabled without skills/spells")

		# fighter_1 유닛에 skill_shadow_craft 및 ACTIVE 검증 스킬(skill_blood_slash, skill_aegis_ward) 부여
		var slot0_unit: CombatUnit = combat_mgr.get_combat_unit_for_slot(0)
		slot0_unit.skill_ids.append("skill_shadow_craft")
		slot0_unit.skill_ids.append("skill_blood_slash")
		slot0_unit.skill_ids.append("skill_aegis_ward")
		combat_ui._refresh_command_buttons()
		_assert(not (btns[1] as Button).disabled and (btns[2] as Button).disabled, "[CombatUI/S03/SPEC-12] Skill unlocks dynamically while Spell remains disabled for non-caster")

		# 좌측 [스킬] 진입 (KEY_S -> Skill, KEY_ENTER -> SKILL_SELECT)
		combat_ui._input(_make_key_event(KEY_S))
		combat_ui._input(_make_key_event(KEY_ENTER))
		var sk_entries: Array = combat_ui.get_skill_entries()
		var sk_btns: Array = combat_ui.get_skill_buttons()
		var has_blood_entry: bool = false
		var has_aegis_uses: bool = false
		var has_hide_submenu: bool = false
		var has_steal_submenu: bool = false
		for idx_e: int in range(sk_entries.size()):
			var ent: Dictionary = sk_entries[idx_e] as Dictionary
			var e_kind: String = String(ent.get("kind", ""))
			if e_kind == "data":
				var sk_def: Dictionary = ent.get("skill_def", {}) as Dictionary
				var sk_id_s: String = String(sk_def.get("id", ""))
				if sk_id_s == "skill_blood_slash":
					has_blood_entry = true
				elif sk_id_s == "skill_aegis_ward":
					has_aegis_uses = (sk_btns[idx_e] as Button).text.contains("2/2")
			elif e_kind == "special_cmd":
				var c_id: String = String(ent.get("cmd_id", ""))
				if c_id == "hide" or c_id == "ambush":
					has_hide_submenu = true
				elif c_id == "steal":
					has_steal_submenu = true
		_assert(has_aegis_uses, "[CombatUI/S07] ACTIVE data skill (skill_aegis_ward) displays remaining uses (2/2)")
		_assert(has_blood_entry, "[CombatUI/S01] CombatUI skill menu lists character's ACTIVE data skills from skills.json")
		_assert(has_hide_submenu and has_steal_submenu, "[CombatUI/S03/SPEC-16] Hide & Steal unlock dynamically inside SKILL_SELECT submenu via skill_shadow_craft")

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


## =========================================================
## SPEC-12 데이터 주도 마법 시스템, 전직 승계, 캠프 자동 회복, 주점 스펠 UI 검증
## =========================================================

## 37. M01/M02 spell_schools.json·spells.json 검증, 오류 탐지, 여관 레벨업 자동 습득 및 슬롯 성장(상한 9)
func test_spell_db_and_level_up_learning() -> void:
	print("-- test_spell_db_and_level_up_learning --")
	var db: DataDB = DataDB.new()
	_assert(db.load_all() == OK, "[M01] DataDB.load_all() loads spell_schools.json and spells.json")
	var errs: Array[String] = db.validate_all()
	_assert(errs.is_empty(), "[M01] DataDB.validate_all() returns 0 errors with spell tables (got %s)" % str(errs))
	_assert(db.get_all_spell_schools().size() >= 2, "[M01] spell_schools has >= 2 schools (school_a, school_b)")
	_assert(db.get_all_spells().size() >= 10, "[M04] spells.json has >= 10 representative sample spells")

	# 잘못된 school_id / effect_type / tier / primary_stat / usable_in 오류 탐지
	var bad_db: DataDB = DataDB.new()
	bad_db.load_from_dicts({
		"alignments": [{"id": "neutral", "name_key": "A", "short_key": "S"}],
		"genders": [{"id": "neutral", "name_key": "G"}],
		"skills": [],
		"spell_schools": [
			{"id": "bad_school", "name_key": "SCHOOL_A_NAME", "primary_stat": "invalid_stat", "resist_key": "bad_school"},
		],
		"spells": [
			{
				"id": "bad_spell",
				"name_key": "SPELL_FIRE_BOLT_NAME",
				"desc_key": "SPELL_FIRE_BOLT_DESC",
				"school_id": "missing_school",
				"tier": 9,
				"usable_in": ["invalid_ctx"],
				"target_scope": "bad_scope",
				"priority_tier": "BAD_TIER",
				"effect_type": "invalid_effect",
			},
		],
		"races": [],
		"classes": [],
		"monsters_combat": [],
		"growth_weights": {},
	})
	var bad_errs: Array[String] = bad_db.validate_all()
	var joined: String = "\n".join(bad_errs)
	_assert(bad_errs.size() >= 6, "[M01] validate_all() catches all invalid spell/school schema errors (got %d)" % bad_errs.size())
	_assert(joined.contains("invalid primary_stat 'invalid_stat'"), "[M01] Detects invalid school primary_stat")
	_assert(joined.contains("unknown spell_school 'missing_school'"), "[M01] Detects unknown spell school_id")
	_assert(joined.contains("invalid tier 9"), "[M01] Detects out-of-range spell tier")
	_assert(joined.contains("invalid usable_in value 'invalid_ctx'"), "[M01] Detects invalid usable_in")
	_assert(joined.contains("invalid effect_type 'invalid_effect'"), "[M04] Detects invalid effect_type")

	# M02: 여관 레벨업 시 직업별 습득 곡선에 따른 자동 습득 및 슬롯 성장(상한 9)
	var gs: GrowthSystem = GrowthSystem.new()
	var caster: CharacterData = gs.create_character("Arcanist", "origin_02", "class_03", "neutral", "female", db)
	_assert(caster != null, "[M02] Created caster character (origin_02, class_03)")
	_assert(caster.has_learned_spell("spell_fire_bolt") and caster.has_learned_spell("spell_sleep_mist"), "[M02] Lv.1 class_03 automatically learns Tier 1 school_a spells")
	_assert(not caster.has_learned_spell("spell_cataclysm_wish"), "[M02] Lv.1 caster does not yet know Tier 7 spell")

	# Lv 1 -> Lv 14 여관 레벨업: 모든 1~7단계 주문 습득 & Tier 1 슬롯 상한 9 클램프
	caster.exp = gs.get_required_exp_for_level(14, caster.race_id, caster.class_id, db)
	var lu_res: Dictionary = gs.process_inn_level_up(caster, db)
	_assert(bool(lu_res.get("leveled_up", false)) and caster.level == 14, "[M02] Caster leveled up 1 -> 14 at inn")
	_assert(
		caster.has_learned_spell("spell_aegis_screen")
		and caster.has_learned_spell("spell_summon_imp")
		and caster.has_learned_spell("spell_cataclysm_wish"),
		"[M02] Level-up auto-learns unlocked Tier 2, Tier 3, and Tier 7 spells"
	)
	var t1_slot: Dictionary = caster.get_spell_slot("school_a", 1)
	var t7_slot: Dictionary = caster.get_spell_slot("school_a", 7)
	_assert(int(t1_slot["max"]) == 9 and int(t1_slot["current"]) == 9, "[M02] Tier 1 slot max clamps cleanly at 9 and syncs current == max")
	_assert(int(t7_slot["max"]) >= 2 and int(t7_slot["current"]) == int(t7_slot["max"]), "[M02] Tier 7 slot unlocked and filled at Lv 14")


## 38. M03 전직 시 습득 주문 유지 및 타 계통 슬롯 압축 min(old_max, 3, learned_count) 검증
func test_spell_class_change_inheritance() -> void:
	print("-- test_spell_class_change_inheritance --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var gs: GrowthSystem = GrowthSystem.new()
	var cc: ClassChangeSystem = ClassChangeSystem.new()
	var sp_sys: SpellSystem = SpellSystem.new()

	var ch: CharacterData = gs.create_character("Sage", "origin_01", "class_03", "lawful", "male", db)
	ch.exp = gs.get_required_exp_for_level(14, ch.race_id, ch.class_id, db)
	gs.process_inn_level_up(ch, db)
	# school_a: Tier 1 (learned=2, max=9), Tier 2 (learned=2, max=9), Tier 3 (learned=2, max=9), Tier 7 (learned=1, max>=2)
	var learned_before: Array[String] = ch.get_learned_spells()
	_assert(learned_before.size() == 7, "[M03] Lv 14 class_03 learned all 7 school_a spells")

	# 비술사 기본직(class_01)으로 전직: 습득 주문 전부 유지 + school_a 슬롯 압축 검증
	_assert(cc.change_class(ch, "class_01", db), "[M03] Class change class_03 -> class_01 succeeds")
	_assert(ch.get_learned_spells() == learned_before, "[M03] All learned_spells preserved identically after class change")
	_assert(int(ch.get_spell_slot("school_a", 1)["max"]) == 2, "[M03] Tier 1 compressed to min(9, 3, 2) == 2")
	_assert(int(ch.get_spell_slot("school_a", 2)["max"]) == 2, "[M03] Tier 2 compressed to min(9, 3, 2) == 2")
	_assert(int(ch.get_spell_slot("school_a", 7)["max"]) == 1, "[M03] Tier 7 compressed to min(old_max, 3, 1) == 1")

	# 추가 경계 케이스 검증: learned_count=4, old_max=9 -> 3 상한 클램프 / old_max=1, learned_count=2 -> 1 유지
	var mock_db: DataDB = DataDB.new()
	mock_db.load_from_dicts({
		"alignments": db.get_all_alignments(),
		"genders": db.get_all_genders(),
		"skills": db.get_all_skills(),
		"spell_schools": db.get_all_spell_schools(),
		"spells": [
			{"id": "sp1", "name_key": "SPELL_FIRE_BOLT_NAME", "desc_key": "SPELL_FIRE_BOLT_DESC", "school_id": "school_a", "tier": 1, "usable_in": ["combat"], "target_scope": "single_enemy", "effect_type": "element_damage"},
			{"id": "sp2", "name_key": "SPELL_FIRE_BOLT_NAME", "desc_key": "SPELL_FIRE_BOLT_DESC", "school_id": "school_a", "tier": 1, "usable_in": ["combat"], "target_scope": "single_enemy", "effect_type": "element_damage"},
			{"id": "sp3", "name_key": "SPELL_FIRE_BOLT_NAME", "desc_key": "SPELL_FIRE_BOLT_DESC", "school_id": "school_a", "tier": 1, "usable_in": ["combat"], "target_scope": "single_enemy", "effect_type": "element_damage"},
			{"id": "sp4", "name_key": "SPELL_FIRE_BOLT_NAME", "desc_key": "SPELL_FIRE_BOLT_DESC", "school_id": "school_a", "tier": 1, "usable_in": ["combat"], "target_scope": "single_enemy", "effect_type": "element_damage"},
			{"id": "sp5", "name_key": "SPELL_FIRE_BOLT_NAME", "desc_key": "SPELL_FIRE_BOLT_DESC", "school_id": "school_a", "tier": 2, "usable_in": ["combat"], "target_scope": "single_enemy", "effect_type": "element_damage"},
			{"id": "sp6", "name_key": "SPELL_FIRE_BOLT_NAME", "desc_key": "SPELL_FIRE_BOLT_DESC", "school_id": "school_a", "tier": 2, "usable_in": ["combat"], "target_scope": "single_enemy", "effect_type": "element_damage"},
		],
		"races": db.get_all_races(),
		"classes": db.get_all_classes(),
		"monsters_combat": db.get_all_monsters_combat(),
		"growth_weights": db.get_growth_weights(),
	})
	var edge_ch: CharacterData = _make_test_char("edge_sage", "경계술사", 50)
	edge_ch.class_id = "class_03"
	for sid: String in ["sp1", "sp2", "sp3", "sp4", "sp5", "sp6"]:
		edge_ch.learn_spell(sid)
	edge_ch.set_spell_slot("school_a", 1, 9, 9)
	edge_ch.set_spell_slot("school_a", 2, 1, 1)
	sp_sys.apply_class_change_inheritance(edge_ch, "class_01", mock_db)
	_assert(int(edge_ch.get_spell_slot("school_a", 1)["max"]) == 3 and int(edge_ch.get_spell_slot("school_a", 1)["current"]) == 3, "[M03] min(9, 3, 4) compresses Tier 1 to cap 3")
	_assert(int(edge_ch.get_spell_slot("school_a", 2)["max"]) == 1 and int(edge_ch.get_spell_slot("school_a", 2)["current"]) == 1, "[M03] min(1, 3, 2) preserves old_max 1")


## 39. M04/M05/M06 9종 전투 주문 효과, spell_dmg_mult_pct·흡수·저항, forgets_on_use 영구 -1, SILENCE 차단 및 CombatUI 연동
func test_spell_combat_effects_and_forgets() -> void:
	print("-- test_spell_combat_effects_and_forgets --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var inv: PartyInventory = PartyInventory.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4040

	# spell_dmg_mult_pct(+50%) 패시브 스킬 주입용 커스텀 DB
	var ext_skills: Array[Dictionary] = db.get_all_skills()
	ext_skills.append({
		"id": "test_spell_amp_50",
		"name_key": "SKILL_PHYS_MASTERY_NAME",
		"desc_key": "SKILL_PHYS_MASTERY_DESC",
		"kind": "PASSIVE",
		"trigger_phase": "on_damage_calc",
		"unlock_lv": 1,
		"cost": {"type": "none", "value": 0},
		"conditions": [],
		"modifiers": [{"op": "spell_dmg_mult_pct", "formula": "flat", "coeff": 50.0, "cap": null, "stack_mode": "add", "params": {}}],
	})
	var custom_db: DataDB = DataDB.new()
	custom_db.load_from_dicts({
		"alignments": db.get_all_alignments(),
		"genders": db.get_all_genders(),
		"skills": ext_skills,
		"spell_schools": db.get_all_spell_schools(),
		"spells": db.get_all_spells(),
		"races": db.get_all_races(),
		"classes": db.get_all_classes(),
		"monsters_combat": db.get_all_monsters_combat(),
		"growth_weights": db.get_growth_weights(),
	})

	var caster_ch: CharacterData = _make_test_char("m_caster", "시전자", 80)
	caster_ch.level = 10
	caster_ch.stats["int"] = 10
	caster_ch.stats["pie"] = 10
	for sp: Dictionary in db.get_all_spells():
		caster_ch.learn_spell(String(sp["id"]))
	for t: int in range(1, 8):
		caster_ch.set_spell_slot("school_a", t, 3, 3)
		caster_ch.set_spell_slot("school_b", t, 3, 3)

	var ally_ch: CharacterData = _make_test_char("m_ally", "동료", 100)
	ally_ch.chp = 40

	var eng: CombatEngine = CombatEngine.new()
	eng.start_combat([caster_ch, ally_ch], [[{"id": "sp_dummy", "display_name": "더미", "ac": 10, "hp_range": [300, 300], "agi": 5, "attacks": [{"count": 1, "min_dmg": 2, "max_dmg": 2, "element": "physical"}]}]], custom_db, inv, true, rng, 0.5)
	var c_u: CombatUnit = eng.get_unit_by_id("m_caster")
	var a_u: CombatUnit = eng.get_unit_by_id("m_ally")
	var e_u: CombatUnit = eng.enemy_units[0]
	e_u.status_resists.clear()

	# 1) element_damage + spell_dmg_mult_pct(+50%) + 150% 흡수 + 100% 계통 주문저항 무효
	# spell_fire_bolt: base 12 + INT(10)*1.2 + Lv(10)*0.5 = 29.0; with +50% = 43.5 -> 44
	c_u.skill_ids = ["test_spell_amp_50"]
	var dmg_res: Dictionary = eng.cast_combat_spell_for_unit(c_u, "spell_fire_bolt", e_u.unit_id)
	_assert(bool(dmg_res["success"]) and int(dmg_res["damage"]) == 44, "[M04/M06] element_damage applies base+stat+lv and spell_dmg_mult_pct(+50%%) (dmg=%d)" % int(dmg_res["damage"]))

	e_u.element_resists["fire"] = 150.0
	var hp_before_abs: int = e_u.hp
	var abs_res: Dictionary = eng.cast_combat_spell_for_unit(c_u, "spell_fire_bolt", e_u.unit_id)
	_assert(bool(abs_res["absorbed"]) and e_u.hp > hp_before_abs, "[M06] 150% fire resist absorbs fire spell as heal")

	e_u.element_resists["fire"] = 0.0
	e_u.spell_resists["school_a"] = 100.0
	var imm_res: Dictionary = eng.cast_combat_spell_for_unit(c_u, "spell_fire_bolt", e_u.unit_id)
	_assert(bool(imm_res["immune"]) and int(imm_res["damage"]) == 0, "[M06] 100% school_a spell_resist nullifies spell damage")
	e_u.spell_resists.clear()

	# 2) hp_heal
	var a_hp_before: int = a_u.hp
	var heal_res: Dictionary = eng.cast_combat_spell_for_unit(c_u, "spell_minor_heal", a_u.unit_id)
	_assert(bool(heal_res["success"]) and a_u.hp > a_hp_before, "[M04] hp_heal spell restores living ally HP")

	# 3) status_inflict & 4) status_cure
	caster_ch.set_spell_slot("school_a", 1, 3, 3)
	var inf_res: Dictionary = eng.cast_combat_spell_for_unit(c_u, "spell_sleep_mist", e_u.unit_id)
	_assert(bool(inf_res["success"]) and e_u.has_status("sleep"), "[M04] status_inflict applies SLEEP to target")
	eng.status_sys.apply_status(a_u, StatusSystem.StatusId.POISON, 100.0, rng)
	var cure_res: Dictionary = eng.cast_combat_spell_for_unit(c_u, "spell_purify", a_u.unit_id)
	_assert(bool(cure_res["success"]) and not a_u.has_status("poison"), "[M04] status_cure removes status ailments")

	# 5) revive (확정 부활, 무패널티, DEAD -> ALIVE)
	var ally_stats_snap: Dictionary = ally_ch.stats.duplicate(true)
	a_u.take_damage(999)
	_assert(not a_u.is_alive() and not ally_ch.is_alive(), "[M04] Ally set to DEAD before revive test")
	var rev_res: Dictionary = eng.cast_combat_spell_for_unit(c_u, "spell_revive_grace", a_u.unit_id)
	_assert(bool(rev_res["success"]) and a_u.is_alive() and a_u.hp == 50 and ally_ch.stats == ally_stats_snap, "[M04] revive deterministically revives DEAD -> ALIVE at 50% MHP with 0 penalty")

	# 6) buff_debuff (apply + clear_all)
	var buff_res: Dictionary = eng.cast_combat_spell_for_unit(c_u, "spell_iron_ward", a_u.unit_id)
	_assert(bool(buff_res["success"]) and is_equal_approx(a_u.get_buff_value("ac"), -3.0), "[M04] buff_debuff(apply) grants -3 AC buff")
	eng.status_sys.apply_buff(e_u, "atk", 5.0, 20.0)
	var dispel_res: Dictionary = eng.cast_combat_spell_for_unit(c_u, "spell_dispel_field", e_u.unit_id)
	_assert(bool(dispel_res["success"]) and e_u.buffs.is_empty(), "[M04] buff_debuff(clear_all) wipes all buffs")

	# 7) barrier_grant
	var bar_res: Dictionary = eng.cast_combat_spell_for_unit(c_u, "spell_aegis_screen", a_u.unit_id)
	_assert(bool(bar_res["success"]) and int(a_u.barriers.get("breath", 0)) == 1, "[M04] barrier_grant adds breath barrier stack")

	# 8) summon
	var sum_res: Dictionary = eng.cast_combat_spell_for_unit(c_u, "spell_summon_imp", c_u.unit_id)
	_assert(bool(sum_res["success"]) and eng.summon_unit != null and eng.summon_unit.is_alive(), "[M04] summon spell spawns +1 combat-only summon")

	# M05: forgets_on_use == true (Tier 7 max 영구 -1, 휴식 후 미복구)
	var t7_before: int = int(caster_ch.get_spell_slot("school_a", 7)["max"])
	var wish_res: Dictionary = eng.cast_combat_spell_for_unit(c_u, "spell_cataclysm_wish", e_u.unit_id)
	_assert(bool(wish_res["success"]) and bool(wish_res["forgets_on_use"]), "[M05] forgets_on_use spell executes cleanly")
	_assert(int(caster_ch.get_spell_slot("school_a", 7)["max"]) == t7_before - 1, "[M05] forgets_on_use permanently reduces Tier 7 max slot by 1")
	caster_ch.restore_all_spell_slots()
	_assert(int(caster_ch.get_spell_slot("school_a", 7)["max"]) == t7_before - 1, "[M05] Permanent max slot reduction persists after restore_all_spell_slots()")

	# SILENCE 차단 확인 (슬롯 미소모)
	var cur_before_sil: int = int(caster_ch.get_spell_slot("school_a", 3)["current"])
	eng.status_sys.apply_status(c_u, StatusSystem.StatusId.SILENCE, 100.0, rng)
	var sil_res: Dictionary = eng.cast_combat_spell_for_unit(c_u, "spell_escape_warp", c_u.unit_id)
	_assert(not bool(sil_res["success"]) and String(sil_res.get("reason", "")) == "silenced" and int(caster_ch.get_spell_slot("school_a", 3)["current"]) == cur_before_sil, "[M04] SILENCE blocks spell cast without consuming slot")
	eng.status_sys.remove_status(c_u, StatusSystem.StatusId.SILENCE)

	# 9) guaranteed_flee
	var flee_res: Dictionary = eng.cast_combat_spell_for_unit(c_u, "spell_escape_warp", c_u.unit_id)
	_assert(bool(flee_res["success"]) and not eng.is_active and eng.outcome == "fled", "[M04] guaranteed_flee ends combat immediately with 'fled'")

	# CombatUI 주문 목록 표시·[1회] 태그·슬롯 0 비활성 연동 확인
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed != null:
		var main: Node = main_packed.instantiate()
		root.add_child(main)
		await process_frame
		await process_frame

		var pm: Node = main.get_node("PartyManager")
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

		# 슬롯 0에 화염탄(3/3) + 망각 주문(1/1) + 슬롯 0 주문 부여 후 전투 개시
		var m0: CharacterData = pm.get_member_at(0)
		m0.learn_spell("spell_fire_bolt")
		m0.learn_spell("spell_cataclysm_wish")
		m0.learn_spell("spell_aegis_screen")
		m0.set_spell_slot("school_a", 1, 3, 3)
		m0.set_spell_slot("school_a", 2, 2, 0) # 잔여 0 -> 비활성 확인
		m0.set_spell_slot("school_a", 7, 1, 1)

		combat_mgr.start_combat(["slime"])
		await process_frame
		await process_frame
		# SPEC-12: [스킬]과 [주문] 분리 확인 — m0은 주문만 보유하므로 [스킬](btns[1]) 비활성, [주문](btns[2]) 활성
		var top_btns: Array = combat_ui.get_command_buttons()
		_assert((top_btns[1] as Button).disabled and not (top_btns[2] as Button).disabled, "[CombatUI/SPEC-12] Caster with 0 skills has Skill disabled and Spell enabled")
		combat_ui._input(_make_key_event(KEY_S)) # skips disabled Skill -> Spell
		combat_ui._input(_make_key_event(KEY_ENTER)) # SPELL_SELECT (5)
		_assert(int(combat_ui.get_input_sub_mode()) == 5, "[CombatUI/SPEC-12] Entering Spell command opens SPELL_SELECT submenu (mode 5)")

		var entries: Array = combat_ui.get_skill_entries()
		var btns: Array = combat_ui.get_skill_buttons()
		var found_fire: bool = false
		var found_zero_disabled: bool = false
		var found_forgets_tag: bool = false
		var all_spell_kind: bool = not entries.is_empty()
		for i_e: int in range(entries.size()):
			var ent: Dictionary = entries[i_e] as Dictionary
			if String(ent.get("kind", "")) != "spell":
				all_spell_kind = false
			if String(ent.get("kind", "")) == "spell":
				var spd: Dictionary = ent.get("spell_def", {}) as Dictionary
				var sp_id_e: String = String(spd.get("id", ""))
				var btn_e: Button = btns[i_e] as Button
				if sp_id_e == "spell_fire_bolt" and not btn_e.disabled and btn_e.text.contains("T1 3/3"):
					found_fire = true
				elif sp_id_e == "spell_aegis_screen" and btn_e.disabled:
					found_zero_disabled = true
				elif sp_id_e == "spell_cataclysm_wish" and btn_e.text.contains("[1회]"):
					found_forgets_tag = true
		_assert(all_spell_kind, "[CombatUI/SPEC-12] SPELL_SELECT submenu lists strictly spells (no skills mixed)")
		_assert(found_fire and found_zero_disabled and found_forgets_tag, "[CombatUI/M04/M05] CombatUI displays learned spells with T/slots, disables 0-slot spells, and marks [1회] forgets_on_use")

		# 주문 선택 -> ENEMY_TARGETING -> Space 취소 시 SPELL_SELECT로 정확히 복귀 확인
		await process_frame
		combat_ui._input(_make_key_event(KEY_ENTER)) # select first enabled spell -> ENEMY_TARGETING
		_assert(int(combat_ui.get_input_sub_mode()) == 2, "[CombatUI/SPEC-12] Single-enemy spell enters ENEMY_TARGETING")
		combat_ui._input(_make_key_event(KEY_SPACE)) # cancel targeting -> SPELL_SELECT
		_assert(int(combat_ui.get_input_sub_mode()) == 5, "[CombatUI/SPEC-12] Space from spell targeting returns cleanly to SPELL_SELECT")
		combat_ui._input(_make_key_event(KEY_SPACE)) # cancel SPELL_SELECT -> COMMAND
		_assert(int(combat_ui.get_input_sub_mode()) == 0, "[CombatUI/SPEC-12] Space from SPELL_SELECT returns cleanly to COMMAND")
		for _i: int in range(6):
			if combat_mgr.phase == 2:
				combat_mgr.submit_command(3) # FLEE
		await process_frame
		dtc.enabled = true
		ctd.enabled = true
		main.queue_free()
		await process_frame


## 40. M07/M08 CampAutoHealSystem 규칙(threshold, low/high/preferred, reserve, forgets_on_use 제외, 식사 훅) 검증
func test_camp_auto_heal_rule() -> void:
	print("-- test_camp_auto_heal_rule --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var auto_heal: CampAutoHealSystem = CampAutoHealSystem.new()

	var healer: CharacterData = _make_test_char("camp_healer", "캠프힐러", 100)
	healer.stats["pie"] = 10
	healer.level = 1
	healer.learn_spell("spell_minor_heal")  # T1: 15 + 10 + 0.5 = 26 HP
	healer.learn_spell("spell_major_heal")  # T3: 45 + 15 + 1 = 61 HP
	healer.learn_spell("spell_miracle_heal") # T7 forgets_on_use == true (자동 제외 필수)

	var injured_low: CharacterData = _make_test_char("inj_low", "부상자A", 100)
	var injured_high: CharacterData = _make_test_char("inj_high", "경상자B", 100)

	# 1) low_tier_first + hp_threshold_pct(80%) + reserve_slots_by_tier[1] = 1
	healer.set_spell_slot("school_b", 1, 3, 2) # 1회만 사용 가능 (보존 하한 1)
	healer.set_spell_slot("school_b", 3, 3, 2)
	injured_low.chp = 40  # 40% < 80%
	injured_high.chp = 85 # 85% >= 80% (회복 대상 제외)
	var rule_low: Dictionary = {
		"hp_threshold_pct": 80,
		"priority_mode": "low_tier_first",
		"preferred_spell_ids": [],
		"reserve_slots_by_tier": {1: 1, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0},
	}
	var r1: Dictionary = auto_heal.execute_auto_heal([healer, injured_low, injured_high], rule_low, db)
	var logs1: Array = r1["logs"] as Array
	_assert(int(r1["casts"]) == 2 and injured_low.chp >= 80 and injured_high.chp == 85, "[M07] Heals below 80% threshold while skipping 85% ally")
	_assert(String((logs1[0] as Dictionary)["spell_id"]) == "spell_minor_heal" and String((logs1[1] as Dictionary)["spell_id"]) == "spell_major_heal", "[M07] low_tier_first casts T1 first, stops at reserve=1, then falls back to T3")
	_assert(int(healer.get_spell_slot("school_b", 1)["current"]) == 1, "[M07] reserve_slots_by_tier[1]=1 strictly preserved")

	# 2) high_tier_first
	healer.set_spell_slot("school_b", 1, 3, 3)
	healer.set_spell_slot("school_b", 3, 3, 3)
	injured_low.chp = 30
	var rule_high: Dictionary = {
		"hp_threshold_pct": 80,
		"priority_mode": "high_tier_first",
		"preferred_spell_ids": [],
		"reserve_slots_by_tier": {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0},
	}
	var r2: Dictionary = auto_heal.execute_auto_heal([healer, injured_low], rule_high, db)
	var logs2: Array = r2["logs"] as Array
	_assert(int(r2["casts"]) == 1 and String((logs2[0] as Dictionary)["spell_id"]) == "spell_major_heal", "[M07] high_tier_first selects Tier 3 spell_major_heal first")

	# 3) preferred_ids
	healer.set_spell_slot("school_b", 1, 3, 3)
	healer.set_spell_slot("school_b", 3, 3, 3)
	injured_low.chp = 30
	var rule_pref: Dictionary = {
		"hp_threshold_pct": 80,
		"priority_mode": "preferred_ids",
		"preferred_spell_ids": ["spell_major_heal"],
		"reserve_slots_by_tier": {1: 0, 2: 0, 3: 0, 4: 0, 5: 0, 6: 0, 7: 0},
	}
	var r3: Dictionary = auto_heal.execute_auto_heal([healer, injured_low], rule_pref, db)
	var logs3: Array = r3["logs"] as Array
	_assert(int(r3["casts"]) == 1 and String((logs3[0] as Dictionary)["spell_id"]) == "spell_major_heal", "[M07] preferred_ids prioritizes listed spell ID")

	# 4) forgets_on_use == true 주문 자동 제외 확인 (T7 슬롯만 남아 있어도 0회 시전)
	healer.set_spell_slot("school_b", 1, 3, 0)
	healer.set_spell_slot("school_b", 3, 3, 0)
	healer.set_spell_slot("school_b", 7, 1, 1)
	injured_low.chp = 10
	var r_forget: Dictionary = auto_heal.execute_auto_heal([healer, injured_low], CampAutoHealSystem.create_default_rule(), db)
	_assert(
		int(r_forget["casts"]) == 0 and int(healer.get_spell_slot("school_b", 7)["current"]) == 1 and int(healer.get_spell_slot("school_b", 7)["max"]) == 1,
		"[M07] forgets_on_use spell strictly excluded from auto-heal"
	)

	# 5) M08: 캠프 식사/요리 확장 훅 안전 반환 확인
	var meal_res: Dictionary = auto_heal.execute_camp_meal_hook([healer], "sample_stew")
	_assert(bool(meal_res.get("implemented", true)) == false, "[M08] execute_camp_meal_hook reserved safely")


## 41. M08 주점 TAVERN_STATUS_RESULT [스펠] 메뉴 열람/복귀, 원버튼 자동 회복 팝업 및 세이브 하위 호환 검증
func test_tavern_status_spell_menu_and_save_compat() -> void:
	print("-- test_tavern_status_spell_menu_and_save_compat --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "main.tscn loaded for SPEC-12 Tavern Spell UI test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var gs: Node = main.get_node("GameState")
	var pm: Node = main.get_node("PartyManager")
	var sm: Node = main.get_node("SaveManager")
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var modal: Control = town_ui.get_modal_popup()

	# 기본 파티 마법사(슬롯 4)의 상태창 -> [스펠] 열람 -> Space 복귀 검증
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_MAIN (3)
	town_ui._input(_make_key_event(KEY_S))     # 1
	town_ui._input(_make_key_event(KEY_S))     # 2: 상태
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_SELECT (7)
	# 슬롯 4(마법사)로 이동
	for _k: int in range(4):
		town_ui._input(_make_key_event(KEY_D))
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_RESULT (8)
	_assert(int(town_ui.get_screen_state()) == 8, "[M08/TownUI] Entered TAVERN_STATUS_RESULT for mage")

	# is_transitioning 차단 확인
	gs.set_transitioning(true)
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(int(town_ui.get_screen_state()) == 8, "[M08/TownUI] is_transitioning blocks opening [Spells] panel")
	gs.set_transitioning(false)

	# Enter -> TAVERN_STATUS_SPELLS (13) 진입, 스탠딩 하위 레이어 유지, SPEC-19 심플 잔여 슬롯·습득 주문 표시
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(int(town_ui.get_screen_state()) == 13 and town_ui.get_standing_portrait_ui().visible, "[M08/TownUI] Enter opens TAVERN_STATUS_SPELLS (13) with StandingPortraitUI visible")
	var sp_txt: String = town_ui.get_status_spells_text()
	_assert(sp_txt.contains("3 / 0 / 0 / 0 / 0 / 0 / 0") and not sp_txt.contains("T1:") and sp_txt.contains("화염탄"), "[M08/TownUI] Status Spells panel shows simple remaining counts and localized learned spell names")
	_assert(town_ui.get_spell_detail_panel_ui().size == Vector2(810.0, 490.0), "[M08/TownUI] Status Spells panel keeps fixed 810x490 size")

	# Space -> TAVERN_STATUS_RESULT (8) 복귀
	town_ui._input(_make_key_event(KEY_SPACE))
	_assert(int(town_ui.get_screen_state()) == 8, "[M08/TownUI] Space returns cleanly from TAVERN_STATUS_SPELLS to TAVERN_STATUS_RESULT")

	# 원버튼 캠프 자동 회복 실행 + ModalPopup(Notice) 결과 표시 검증
	var f0: CharacterData = pm.get_member_at(0)
	f0.chp = 10 # < 80%
	var ah_res: Dictionary = town_ui.on_camp_auto_heal_pressed()
	_assert(int(ah_res["casts"]) >= 1 and f0.chp > 10 and modal.is_open() and int(modal.get_mode()) == 1, "[M07/M08] TownUI one-button Camp Auto-Heal heals injured ally and displays Notice popup")
	town_ui._input(_make_key_event(KEY_ENTER)) # close Notice

	# 세이브 라운드트립 & 구버전(learned_spells / camp_auto_heal_rule 누락) 하위 호환 검증
	pm.camp_auto_heal_rule["hp_threshold_pct"] = 75
	pm.camp_auto_heal_rule["priority_mode"] = "high_tier_first"
	(pm.camp_auto_heal_rule["reserve_slots_by_tier"] as Dictionary)[1] = 2
	var saved_v2: Dictionary = sm.to_dict()
	var reparsed: Dictionary = JSON.parse_string(JSON.stringify(saved_v2)) as Dictionary
	pm.init_default_party(gs.data_db)
	_assert(sm.from_dict(reparsed), "[M07/Save] Reloaded SPEC-12 v2 save cleanly")
	_assert(
		int(pm.camp_auto_heal_rule["hp_threshold_pct"]) == 75
		and String(pm.camp_auto_heal_rule["priority_mode"]) == "high_tier_first"
		and int((pm.camp_auto_heal_rule["reserve_slots_by_tier"] as Dictionary)[1]) == 2
		and pm.get_member_at(4).has_learned_spell("spell_fire_bolt"),
		"[M07/Save] Roundtrip preserves learned_spells and camp_auto_heal_rule with int tier keys"
	)

	var legacy_missing_spec12: Dictionary = {
		"version": 2,
		"gold": 120,
		"party": [
			{"id": "legacy_hero", "display_name": "구버전영웅", "level": 2, "exp": 100, "mhp": 40, "chp": 40, "atk": 10, "dex": 10}
		],
		"explored_tiles": {},
		"triggered_events": [],
	}
	_assert(sm.from_dict(legacy_missing_spec12), "[M07/Save] Legacy save missing learned_spells & camp_auto_heal_rule loads cleanly")
	_assert(
		pm.get_member_at(0).learned_spells.is_empty()
		and int(pm.camp_auto_heal_rule["hp_threshold_pct"]) == 80
		and String(pm.camp_auto_heal_rule["priority_mode"]) == "low_tier_first",
		"[M07/Save] Missing SPEC-12 save fields initialize safely to defaults"
	)

	main.queue_free()
	await process_frame


## 42. SPEC-12.1 레거시 MP·SkillData 완전 제거 및 구버전 세이브 안전 무시 검증
func test_mp_and_legacy_skill_removed() -> void:
	print("-- test_mp_and_legacy_skill_removed --")
	_assert(not FileAccess.file_exists("res://scripts/data/skill_data.gd"), "[12.1] res://scripts/data/skill_data.gd removed")
	_assert(not FileAccess.file_exists("res://resources/skills/fireball.tres"), "[12.1] resources/skills/fireball.tres removed")
	_assert(not FileAccess.file_exists("res://resources/skills/heal.tres"), "[12.1] resources/skills/heal.tres removed")
	_assert(not FileAccess.file_exists("res://resources/skills/party_heal.tres"), "[12.1] resources/skills/party_heal.tres removed")
	_assert(not FileAccess.file_exists("res://resources/skills/power_strike.tres"), "[12.1] resources/skills/power_strike.tres removed")
	_assert(not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path("res://resources/skills")), "[12.1] resources/skills directory removed")

	var ch: CharacterData = _make_test_char("clean_hero", "정제영웅", 40)
	_assert(
		not ("mp" in ch) and not ("max_mp" in ch) and not ("mmp" in ch) and not ("cmp" in ch) and not ("skills" in ch),
		"[12.1] CharacterData has zero legacy MP or SkillData properties"
	)

	var out_dict: Dictionary = ch.to_dict()
	_assert(
		not out_dict.has("mp") and not out_dict.has("max_mp") and not out_dict.has("mmp") and not out_dict.has("cmp") and not out_dict.has("skill_ids") and not out_dict.has("skills"),
		"[12.1] CharacterData.to_dict() emits zero legacy MP/skill keys"
	)

	# 구버전 세이브의 mp/max_mp/mmp/cmp/skill_ids/skills 키가 존재해도 오류 없이 무시되며 정상 복원
	var legacy_char_dict: Dictionary = {
		"id": "legacy_mage",
		"display_name": "구마법사",
		"level": 3,
		"exp": 250,
		"mhp": 32,
		"chp": 24,
		"mp": 12,
		"max_mp": 20,
		"mmp": 20,
		"cmp": 12,
		"skill_ids": ["fireball", "heal"],
		"skills": ["power_strike"],
		"atk": 7,
		"dex": 9,
		"spell_slots": {"school_a": {"1": {"current": 2, "max": 3}}},
		"learned_spells": ["spell_fire_bolt"],
	}
	var restored: CharacterData = CharacterData.from_dict(legacy_char_dict)
	_assert(
		restored != null
		and restored.id == "legacy_mage"
		and restored.chp == 24
		and restored.mhp == 32
		and int(restored.get_spell_slot("school_a", 1)["current"]) == 2
		and restored.has_learned_spell("spell_fire_bolt"),
		"[12.1] CharacterData.from_dict() safely ignores legacy mp/max_mp/mmp/cmp/skill_ids/skills keys"
	)

	# PartyManager.heal_alive_members()가 HP 만땅이라도 소비된 주문 슬롯을 감지해 회복하는지 검증
	var pm: PartyManager = PartyManager.new()
	pm.init_default_party()
	var mage: CharacterData = pm.get_member_at(4)
	mage.consume_spell_slot("school_a", 1)
	_assert(int(mage.get_spell_slot("school_a", 1)["current"]) == 2 and mage.has_spent_spell_slots(), "[12.1] has_spent_spell_slots detects consumed spell slot")
	var healed_members: int = pm.heal_alive_members()
	_assert(healed_members >= 1 and int(mage.get_spell_slot("school_a", 1)["current"]) == 3, "[12.1] heal_alive_members restores spell slots without MP")
	pm.free()

	# CombatUI 스킬 메뉴에 MP 표기 없음 검증
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed != null:
		var main: Node = main_packed.instantiate()
		root.add_child(main)
		await process_frame
		await process_frame

		var dtc: Resource = load("res://resources/transitions/dungeon_to_combat.tres")
		var ctd: Resource = load("res://resources/transitions/combat_to_dungeon.tres")
		dtc.enabled = false
		ctd.enabled = false

		var combat_mgr: Node = main.get_node("CombatManager")
		var combat_ui: Control = main.get_node("DebugHUD/CombatUI") as Control
		combat_mgr.encounter_banner_duration = 0.0
		combat_mgr.action_delay = 0.0
		combat_mgr.log_line_delay = 0.0
		combat_mgr.flee_chance = 1.0

		combat_mgr.start_combat(["slime"])
		await process_frame
		await process_frame
		combat_ui._input(_make_key_event(KEY_S)) # Skill
		combat_ui._input(_make_key_event(KEY_ENTER)) # SKILL_SELECT
		var header_lbl: Label = combat_ui._skill_header_label as Label
		var header_txt: String = header_lbl.text if header_lbl != null else ""
		var any_mp_btn: bool = false
		for b_raw: Variant in combat_ui.get_skill_buttons():
			var b: Button = b_raw as Button
			if b != null and b.text.contains("MP"):
				any_mp_btn = true
		_assert(not header_txt.contains("MP") and not any_mp_btn, "[12.1/CombatUI] Skill submenu displays zero MP text")

		combat_ui._input(_make_key_event(KEY_SPACE))
		for _i: int in range(6):
			if combat_mgr.phase == 2:
				combat_mgr.submit_command(3) # FLEE
		await process_frame
		dtc.enabled = true
		ctd.enabled = true
		main.queue_free()
		await process_frame


## 43. SPEC-12.1 던전 탐험 C 키 캠프 진입/닫기, HUD 힌트, 전환/대사 잠금 및 탐험 입력 차단 검증
func test_camp_ui_open_close_and_transition_lock() -> void:
	print("-- test_camp_ui_open_close_and_transition_lock --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "[12.1] main.tscn loaded for CampUI open/close test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var gs: Node = main.get_node("GameState")
	var player: Node = main.get_node("PlayerController")
	var status_lbl: Label = main.get_node("DebugHUD/StatusLabel") as Label
	var automap: Control = main.get_node("DebugHUD/AutoMapUI") as Control
	var dialog_ui: Node = main.get_node("DialogUI")
	var camp_ui: Control = main.get_node("DebugHUD/CampUI") as Control

	_assert(camp_ui != null and not camp_ui.is_camp_open(), "[12.1] CampUI wired in main.tscn and initially closed")

	# Mode.TOWN에서는 C 키 진입 차단
	camp_ui._input(_make_key_event(KEY_C))
	_assert(not camp_ui.is_camp_open() and gs.is_in_town(), "[12.1] KEY_C blocked in Mode.TOWN")

	# 던전 탐험 진입 (Mode.EXPLORE) 및 HUD 힌트 확인
	player.enter_dungeon(MapData.START_FLOOR)
	await process_frame
	_assert(gs.is_exploring() and status_lbl.text.contains("C: 캠프"), "[12.1] Explore HUD displays C: 캠프 hint")

	# is_transitioning == true 동안 C 키 진입 차단
	gs.set_transitioning(true)
	camp_ui._input(_make_key_event(KEY_C))
	_assert(not camp_ui.is_camp_open() and gs.is_exploring(), "[12.1] is_transitioning blocks opening CampUI via KEY_C")
	gs.set_transitioning(false)

	# DialogUI 활성 중 C 키 진입 차단
	dialog_ui._set_open(true)
	camp_ui._input(_make_key_event(KEY_C))
	_assert(not camp_ui.is_camp_open() and gs.is_exploring(), "[12.1] Open DialogUI blocks opening CampUI via KEY_C")
	dialog_ui._set_open(false)

	# 정상 탐험 상태에서 C 키로 캠프 오픈
	camp_ui._input(_make_key_event(KEY_C))
	_assert(
		camp_ui.is_camp_open() and gs.is_in_camp() and int(camp_ui.get_screen_state()) == 0,
		"[12.1] KEY_C opens CampUI in Mode.EXPLORE and enters Mode.CAMP / CAMP_MAIN"
	)
	_assert(not status_lbl.visible and not automap.visible, "[12.1] Explore HUD and AutoMap hidden while CampUI open")

	# 캠프 열림 중 오토맵 M 토글 차단 및 좌측 메뉴 화살표(▶) 커서 이동 확인
	automap._unhandled_input(_make_key_event(KEY_M))
	_assert(not automap.visible, "[12.1] AutoMap M toggle blocked while CampUI open")

	var menu_btns: Array = camp_ui.get_left_menu_buttons()
	_assert(menu_btns.size() == 6 and (menu_btns[0] as Button).text.begins_with("▶ "), "[12.1] CampUI has 6 fixed left menu buttons (SPEC-19 Status/Spells split) with MenuStyleHelper arrow")
	camp_ui._input(_make_key_event(KEY_S))
	_assert(camp_ui.get_selected_menu_index() == 1 and (menu_btns[1] as Button).text.begins_with("▶ "), "[12.1] S moves CampUI main cursor to index 1")

	# Space로 즉시 닫기 -> Mode.EXPLORE 복귀
	camp_ui._input(_make_key_event(KEY_SPACE))
	_assert(not camp_ui.is_camp_open() and gs.is_exploring() and status_lbl.visible, "[12.1] Space closes CampUI and restores Mode.EXPLORE + HUD")

	# 다시 C 키로 연 뒤 [닫기](index 5) + Enter로 닫기 확인
	camp_ui._input(_make_key_event(KEY_C))
	camp_ui._input(_make_key_event(KEY_W)) # wrap 0 -> 5 ([닫기])
	_assert(camp_ui.get_selected_menu_index() == 5, "[12.1] W wraps cursor from 0 to 5 ([Close])")
	camp_ui._input(_make_key_event(KEY_ENTER))
	_assert(not camp_ui.is_camp_open() and gs.is_exploring(), "[12.1] [Close] + Enter closes CampUI and restores Mode.EXPLORE")

	main.queue_free()
	await process_frame


## 44. SPEC-12.1 캠프 원버튼 [자동 회복] 실행 + ModalPopup 결과 + [자동 회복 설정] 즉시 반영/저장 검증
func test_camp_ui_auto_heal_and_config() -> void:
	print("-- test_camp_ui_auto_heal_and_config --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "[12.1] main.tscn loaded for CampUI auto-heal/config test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var gs: Node = main.get_node("GameState")
	var pm: Node = main.get_node("PartyManager")
	var sm: Node = main.get_node("SaveManager")
	var player: Node = main.get_node("PlayerController")
	var camp_ui: Control = main.get_node("DebugHUD/CampUI") as Control
	var modal: Control = camp_ui.get_modal_popup()

	player.enter_dungeon(MapData.START_FLOOR)
	await process_frame

	# 슬롯 0 전사에게 큰 피해 입힌 후 캠프 진입 -> [자동 회복] 실행
	var f0: CharacterData = pm.get_member_at(0)
	var priest: CharacterData = pm.get_member_at(5)
	f0.chp = 10
	var slots_before: int = int(priest.get_spell_slot("school_b", 1)["current"])

	camp_ui._input(_make_key_event(KEY_C))
	camp_ui._input(_make_key_event(KEY_ENTER)) # index 0: [자동 회복]

	var ah_res: Dictionary = camp_ui.get_last_auto_heal_result()
	var slots_after: int = int(priest.get_spell_slot("school_b", 1)["current"])
	_assert(
		int(ah_res.get("casts", 0)) >= 1
		and f0.chp > 10
		and slots_after < slots_before,
		"[12.1/CampUI] [Auto-Heal] casts camp heal spell, heals injured ally, and spends spell slot"
	)
	_assert(
		modal.is_open() and int(modal.get_mode()) == 1 and not modal.get_message_text().is_empty(),
		"[12.1/CampUI] [Auto-Heal] displays ModalPopup(Notice) with localized heal summary"
	)
	var bar_txt: String = camp_ui.get_party_bar_ui().get_slot_visible_text(0)
	_assert(bar_txt.contains(str(f0.chp)), "[12.1/CampUI] Bottom PartyBarUI reflects updated HP immediately")

	# 모달 닫기
	camp_ui._input(_make_key_event(KEY_ENTER))
	_assert(not modal.is_open(), "[12.1/CampUI] Enter closes auto-heal Notice modal")

	# [자동 회복 설정](index 1) 진입 및 규칙 즉시 반영 검증
	camp_ui._input(_make_key_event(KEY_S))
	camp_ui._input(_make_key_event(KEY_ENTER))
	_assert(
		int(camp_ui.get_screen_state()) == 1
		and camp_ui.get_heal_config_panel().size == Vector2(760.0, 450.0),
		"[12.1/CampUI] Entered CAMP_HEAL_CONFIG with fixed 760x450 panel"
	)

	# Row 0: hp_threshold_pct (80 -> A -> 70 -> D -> D -> 90)
	camp_ui._input(_make_key_event(KEY_A))
	_assert(int(pm.camp_auto_heal_rule["hp_threshold_pct"]) == 70, "[12.1/CampUI] A decreases hp_threshold_pct by 10% (80->70)")
	camp_ui._input(_make_key_event(KEY_D))
	camp_ui._input(_make_key_event(KEY_D))
	_assert(int(pm.camp_auto_heal_rule["hp_threshold_pct"]) == 90, "[12.1/CampUI] D increases hp_threshold_pct by 10% (70->90)")

	# Row 1: priority_mode (low_tier_first -> high_tier_first -> preferred_ids)
	camp_ui._input(_make_key_event(KEY_S))
	camp_ui._input(_make_key_event(KEY_D))
	_assert(String(pm.camp_auto_heal_rule["priority_mode"]) == "high_tier_first", "[12.1/CampUI] Priority mode toggles low_tier_first -> high_tier_first")
	camp_ui._input(_make_key_event(KEY_D))
	_assert(String(pm.camp_auto_heal_rule["priority_mode"]) == "preferred_ids", "[12.1/CampUI] Priority mode toggles high_tier_first -> preferred_ids")

	# Row 2: reserve_slots_by_tier[1] (0 -> 2)
	camp_ui._input(_make_key_event(KEY_S))
	camp_ui._input(_make_key_event(KEY_D))
	camp_ui._input(_make_key_event(KEY_D))
	_assert(int((pm.camp_auto_heal_rule["reserve_slots_by_tier"] as Dictionary)[1]) == 2, "[12.1/CampUI] Tier 1 reserve slots updated to 2 immediately")

	# SaveManager 직렬화 연동 검증
	var snap: Dictionary = JSON.parse_string(JSON.stringify(sm.to_dict())) as Dictionary
	pm.init_default_party(gs.data_db)
	_assert(sm.from_dict(snap), "[12.1/CampUI] SaveManager reloads CampUI-edited rule")
	_assert(
		int(pm.camp_auto_heal_rule["hp_threshold_pct"]) == 90
		and String(pm.camp_auto_heal_rule["priority_mode"]) == "preferred_ids"
		and int((pm.camp_auto_heal_rule["reserve_slots_by_tier"] as Dictionary)[1]) == 2,
		"[12.1/CampUI] SaveManager roundtrip persists CampUI auto-heal rule edits"
	)

	# Space로 CAMP_MAIN 복귀
	camp_ui._input(_make_key_event(KEY_SPACE))
	_assert(int(camp_ui.get_screen_state()) == 0, "[12.1/CampUI] Space returns from CAMP_HEAL_CONFIG to CAMP_MAIN")

	main.queue_free()
	await process_frame


## 45. SPEC-12.1 캠프 [상태 / 스펠] 파티원 선택, StandingPortraitUI 하위 레이어, 1~7단계 슬롯/습득 주문 열람 및 로케일 검증
func test_camp_ui_status_and_spells_view() -> void:
	print("-- test_camp_ui_status_and_spells_view --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "[12.1] main.tscn loaded for CampUI status/spells test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var pm: Node = main.get_node("PartyManager")
	var player: Node = main.get_node("PlayerController")
	var status_lbl: Label = main.get_node("DebugHUD/StatusLabel") as Label
	var camp_ui: Control = main.get_node("DebugHUD/CampUI") as Control

	player.enter_dungeon(MapData.START_FLOOR)
	await process_frame

	camp_ui._input(_make_key_event(KEY_C))
	camp_ui._input(_make_key_event(KEY_S)) # 1
	camp_ui._input(_make_key_event(KEY_S)) # 2: [상태 / 스펠]
	camp_ui._input(_make_key_event(KEY_ENTER)) # CAMP_STATUS_SELECT (2)
	_assert(
		int(camp_ui.get_screen_state()) == 2
		and camp_ui.get_standing_portrait_ui().visible,
		"[12.1/CampUI] Entered CAMP_STATUS_SELECT with StandingPortraitUI visible"
	)

	# A/D로 마법사(슬롯 4) 선택 + 스탠딩 연동 확인
	for _k: int in range(4):
		camp_ui._input(_make_key_event(KEY_D))
	_assert(
		camp_ui.get_selected_party_index() == 4
		and camp_ui.get_standing_portrait_ui().get_displayed_character() == pm.get_member_at(4),
		"[12.1/CampUI] A/D selects party slot 4 (mage) and updates StandingPortraitUI"
	)

	# Enter -> CAMP_STATUS_VIEW (3), 고정 810x490 공용 StatusPanelUI 및 스탠딩 하위 레이어 보장
	camp_ui._input(_make_key_event(KEY_ENTER))
	var standing_ui: Control = camp_ui.get_standing_portrait_ui()
	var status_panel: Panel = camp_ui.get_status_view_panel()
	_assert(
		int(camp_ui.get_screen_state()) == 3
		and status_panel.visible
		and status_panel is StatusPanelUI
		and status_panel.size == Vector2(810.0, 490.0)
		and standing_ui.visible
		and standing_ui.get_index() < status_panel.get_index(),
		"[12.1/CampUI] CAMP_STATUS_VIEW shows shared SPEC-17 fixed 810x490 StatusPanelUI above StandingPortraitUI"
	)

	var view_txt: String = camp_ui.get_status_view_text()
	_assert(
		view_txt.contains("STR")
		and view_txt.contains("INT")
		and view_txt.contains("3 / 0 / 0 / 0 / 0 / 0 / 0")
		and not view_txt.contains("화염탄")
		and not view_txt.contains("MP:"),
		"[12.1/CampUI] Shared StatusPanelUI displays 6-axis stats, 1~7 spell tier stocks, zero spell list, and zero MP"
	)

	# Space 복귀 연쇄 확인 (VIEW -> SELECT -> MAIN)
	camp_ui._input(_make_key_event(KEY_SPACE))
	_assert(int(camp_ui.get_screen_state()) == 2, "[12.1/CampUI] Space returns from CAMP_STATUS_VIEW to CAMP_STATUS_SELECT")
	camp_ui._input(_make_key_event(KEY_SPACE))
	_assert(int(camp_ui.get_screen_state()) == 0, "[12.1/CampUI] Space returns from CAMP_STATUS_SELECT to CAMP_MAIN")

	# 로케일 전환 (ko -> en -> ko) 반영 확인
	var loc: Node = root.get_node_or_null("LocalizationManager")
	if loc != null:
		loc.set_locale("en")
		await process_frame
		var en_btn0: String = (camp_ui.get_left_menu_buttons()[0] as Button).text
		_assert(en_btn0.contains("Auto-Heal") and status_lbl.text.contains("C: Camp"), "[12.1/i18n] EN locale updates CampUI menu and HUD hint")
		loc.set_locale("ko")
		await process_frame
		var ko_btn0: String = (camp_ui.get_left_menu_buttons()[0] as Button).text
		_assert(ko_btn0.contains("자동 회복") and status_lbl.text.contains("C: 캠프"), "[12.1/i18n] KO locale restores CampUI menu and HUD hint")

	main.queue_free()
	await process_frame


## 46. SPEC-13 items.json 무결성, PartyInventory 독립 인스턴스/스택 합산 및 세이브 호환 검증
func test_item_db_and_inventory_instances() -> void:
	print("-- test_item_db_and_inventory_instances --")
	var db: DataDB = DataDB.new()
	_assert(db.load_all() == OK, "[13/I08] DataDB.load_all() loads items.json cleanly")
	var errs: Array[String] = db.validate_all()
	_assert(errs.is_empty(), "[13/I08] DataDB.validate_all() returns 0 errors with items.json (got: %s)" % str(errs))
	_assert(db.get_all_items().size() >= 17 and db.has_item("item_iron_sword"), "[13/I08] items.json contains >= 17 representative items")

	# 잘못된 slot_type / use_spell_id / granted_skill_ids / weapon_range 무결성 탐지 검증
	var bad_db: DataDB = DataDB.new()
	bad_db.load_from_dicts({
		"alignments": [{"id": "neutral", "name_key": "A", "short_key": "N"}],
		"genders": [{"id": "neutral", "name_key": "G"}],
		"skills": [],
		"spell_schools": [],
		"spells": [],
		"races": [],
		"classes": [],
		"monsters_combat": [],
		"items": [
			{
				"id": "bad_equip",
				"name_key": "ITEM_BAD_NAME",
				"unidentified_name_key": "ITEM_BAD_UNID",
				"desc_key": "ITEM_BAD_DESC",
				"category": "equipment",
				"stackable": false,
				"slot_type": "invalid_slot",
				"use_spell_id": "nonexistent_spell",
				"granted_skill_ids": ["nonexistent_skill"],
				"combat_stats": {"weapon_range": "XL"},
			}
		],
	})
	var bad_errs: Array[String] = bad_db.validate_all()
	var bad_joined: String = "\n".join(bad_errs)
	_assert(
		bad_joined.contains("invalid_slot")
		and bad_joined.contains("nonexistent_spell")
		and bad_joined.contains("nonexistent_skill")
		and bad_joined.contains("XL"),
		"[13/I08] DataDB.validate_all() catches invalid slot_type, use_spell_id, granted_skill_ids, and weapon_range"
	)

	# PartyInventory 독립 인스턴스(장비) + 스택 합산(소모품/재료) 검증
	var inv: PartyInventory = PartyInventory.new()
	var sw1: Dictionary = inv.add_item_instance("item_iron_sword", db, 1, false)
	var sw2: Dictionary = inv.add_item_instance("item_iron_sword", db, 1, true)
	_assert(
		not sw1.is_empty()
		and not sw2.is_empty()
		and String(sw1["instance_id"]) != String(sw2["instance_id"])
		and int(sw1["ap_remaining"]) == 10
		and bool(sw1["is_identified"]) == false
		and bool(sw2["is_identified"]) == true,
		"[13/I08] Equipment creates independent instances with unique instance_id, ap_remaining=max_ap, and independent is_identified"
	)

	var h1: Dictionary = inv.add_item_instance("item_healing_herb", db, 3, true)
	var h2: Dictionary = inv.add_item_instance("item_healing_herb", db, 2, true)
	_assert(
		String(h1["instance_id"]) == String(h2["instance_id"])
		and int(inv.get_instance(String(h1["instance_id"]))["quantity"]) == 5
		and inv.get_used_slots() == 3,
		"[13/I08] Stackable consumables merge quantity into single slot (3+2=5)"
	)
	_assert(inv.consume_stackable("item_healing_herb", 2) and int(inv.get_instance(String(h1["instance_id"]))["quantity"]) == 3, "[13/I08] consume_stackable decrements stack 5 -> 3")
	_assert(not inv.consume_stackable("item_healing_herb", 10), "[13/I08] consume_stackable rejects amount > owned")
	_assert(inv.get_unidentified_instances().size() == 1, "[13/I08] get_unidentified_instances returns 1 unidentified sword")

	var removed_sw: Dictionary = inv.remove_instance(String(sw2["instance_id"]))
	_assert(String(removed_sw.get("item_id", "")) == "item_iron_sword" and inv.get_instance(String(sw2["instance_id"])).is_empty(), "[13/I08] remove_instance removes and returns equipment instance")

	# forged_mods / ap_remaining / equipped_items SaveManager 직렬화 및 구버전 세이브 하위 호환 검증
	sw1["forged_mods"] = [{"op": "hit_bonus", "value": 2}]
	sw1["ap_remaining"] = 7
	var pm: PartyManager = PartyManager.new()
	var gs: GameState = GameState.new()
	var sm: SaveManager = SaveManager.new()
	sm.party_manager = pm
	sm.game_state = gs
	pm.init_default_party(db)
	pm.party_inventory.from_dict(inv.to_dict())
	var eq_sys: EquipmentSystem = EquipmentSystem.new()
	var sk_eng: SkillModifierEngine = SkillModifierEngine.new()
	var eq_res: Dictionary = eq_sys.equip_from_inventory(pm.get_member_at(0), pm.party_inventory, String(sw1["instance_id"]), "main_hand", sk_eng, db)
	_assert(bool(eq_res["ok"]), "[13/Save] Equipped forged sword for save roundtrip")

	var saved: Dictionary = JSON.parse_string(JSON.stringify(sm.to_dict())) as Dictionary
	pm.init_default_party(db)
	_assert(sm.from_dict(saved), "[13/Save] Reloaded SPEC-13 save payload")
	var reloaded_eq: Dictionary = pm.get_member_at(0).get_equipped_instance("main_hand")
	_assert(
		String(reloaded_eq.get("item_id", "")) == "item_iron_sword"
		and int(reloaded_eq.get("ap_remaining", 0)) == 7
		and (reloaded_eq.get("forged_mods", []) as Array).size() == 1
		and bool(reloaded_eq.get("is_identified", true)) == false,
		"[13/Save] Save roundtrip preserves equipped_items, forged_mods, ap_remaining, and is_identified"
	)

	var legacy_save: Dictionary = {
		"version": 2,
		"gold": 50,
		"party": [{"id": "old_hero", "display_name": "구영웅", "level": 1, "exp": 0, "mhp": 30, "chp": 30, "atk": 8, "dex": 8}],
		"party_inventory": {"max_capacity": 20, "next_seq": 2, "items": [{"instance_id": "inv_000001", "item_id": "item_healing_herb", "quantity": 2, "identified": false, "meta": {}}]},
		"explored_tiles": {},
		"triggered_events": [],
	}
	_assert(sm.from_dict(legacy_save), "[13/Save] Legacy save missing equipped_items/forged_mods/ap_remaining loads cleanly")
	_assert(
		pm.get_member_at(0).equipped_slots.size() == 8
		and pm.get_member_at(0).equipped_items.is_empty()
		and bool(pm.party_inventory.get_instance("inv_000001").get("is_identified", true)) == false,
		"[13/Save] Legacy save initializes 8 equipped_slots and mirrors identified -> is_identified"
	)
	sm.free()
	gs.free()
	pm.free()


## 47. SPEC-13 8부위 장착·해제, 양손무기 sub_hand 점유, 이도류(allow_dual_wield) 및 복합 조건 필터 검증
func test_equipment_slots_conditions_and_dual_wield() -> void:
	print("-- test_equipment_slots_conditions_and_dual_wield --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var eq_sys: EquipmentSystem = EquipmentSystem.new()
	var sk_eng: SkillModifierEngine = SkillModifierEngine.new()
	var inv: PartyInventory = PartyInventory.new()

	var ch: CharacterData = _make_test_char("eq_knight", "기사", 50)
	ch.race_id = "origin_01"
	ch.class_id = "class_01"
	ch.alignment_id = "lawful"
	ch.gender_id = "male"
	ch.tags = ["humanoid"]
	ch.class_change_count = 0

	# 8부위 전체 장착 검증
	var slot_item_pairs: Array[Array] = [
		["main_hand", "item_iron_sword"],
		["sub_hand", "item_wood_shield"],
		["head", "item_iron_helm"],
		["body", "item_chain_mail"],
		["arms", "item_leather_gloves"],
		["feet", "item_swift_boots"],
		["accessory_1", "item_guard_ring"],
		["accessory_2", "item_innocent_charm"],
	]
	var all_8_ok: bool = true
	for pair: Array in slot_item_pairs:
		var inst: Dictionary = inv.add_item_instance(String(pair[1]), db, 1, true)
		var r: Dictionary = eq_sys.equip_from_inventory(ch, inv, String(inst["instance_id"]), String(pair[0]), sk_eng, db)
		if not bool(r["ok"]):
			all_8_ok = false
	_assert(all_8_ok and ch.equipped_items.size() == 8 and inv.get_used_slots() == 0, "[13/I01] Equipped all 8 fixed equipment slots cleanly")

	# 양손무기(item_great_axe) 장착 시 기존 main_hand + sub_hand 자동 해제 및 __OCCUPIED_BY_MAIN__ 점유 검증
	var axe: Dictionary = inv.add_item_instance("item_great_axe", db, 1, true)
	var axe_res: Dictionary = eq_sys.equip_from_inventory(ch, inv, String(axe["instance_id"]), "main_hand", sk_eng, db)
	_assert(
		bool(axe_res["ok"])
		and String(ch.equipped_slots["sub_hand"]) == EquipmentSystem.OCCUPIED_BY_MAIN
		and ch.get_equipped_instance("sub_hand").is_empty()
		and inv.find_items_by_id("item_iron_sword").size() == 1
		and inv.find_items_by_id("item_wood_shield").size() == 1,
		"[13/I01] Two-handed weapon auto-unequips sub_hand shield and occupies sub_hand with __OCCUPIED_BY_MAIN__"
	)

	# 양손무기 해제 시 sub_hand 점유 토큰 해제
	var un_axe: Dictionary = eq_sys.unequip_to_inventory(ch, inv, "main_hand", sk_eng, db)
	_assert(bool(un_axe["ok"]) and String(ch.equipped_slots["sub_hand"]).is_empty(), "[13/I01] Unequipping 2H weapon clears sub_hand occupation token")

	# 이도류(allow_dual_wield): 미보유 시 sub_hand 한손무기 차단 -> 보유 시 허용
	var dagger: Dictionary = inv.add_item_instance("item_short_blade", db, 1, true)
	var dw_blocked: Dictionary = eq_sys.equip_from_inventory(ch, inv, String(dagger["instance_id"]), "sub_hand", sk_eng, db)
	_assert(not bool(dw_blocked["ok"]) and String(dw_blocked["reason_key"]) == "ERR_EQUIP_NEED_DUAL_WIELD", "[13/I01] Off-hand 1H weapon blocked without allow_dual_wield")

	# 스킬 모디파이어(skill_dual_wield) 부여 테스트용 임시 DB로 이도류 허용 검증
	var dw_db: DataDB = DataDB.new()
	var race_list: Array[Dictionary] = db.get_all_races()
	for r_d: Dictionary in race_list:
		if String(r_d["id"]) == "origin_01":
			var p_arr: Array = (r_d["passive_skill_ids"] as Array).duplicate()
			p_arr.append("skill_dual_wield")
			r_d["passive_skill_ids"] = p_arr
	dw_db.load_from_dicts({
		"alignments": db.get_all_alignments(),
		"genders": db.get_all_genders(),
		"skills": db.get_all_skills(),
		"spell_schools": db.get_all_spell_schools(),
		"spells": db.get_all_spells(),
		"races": race_list,
		"classes": db.get_all_classes(),
		"monsters_combat": db.get_all_monsters_combat(),
		"items": db.get_all_items(),
	})
	var dw_ok: Dictionary = eq_sys.equip_from_inventory(ch, inv, String(dagger["instance_id"]), "sub_hand", sk_eng, dw_db)
	_assert(bool(dw_ok["ok"]) and String(ch.get_equipped_instance("sub_hand").get("item_id", "")) == "item_short_blade", "[13/I01] Off-hand 1H weapon succeeds with allow_dual_wield skill modifier")

	# I02: 복합 조건 필터 검증 (class, alignment, forbidden_tags, requires_innocent)
	var mage: CharacterData = _make_test_char("cond_mage", "마법사", 25)
	mage.class_id = "class_03"
	mage.race_id = "origin_02"
	mage.alignment_id = "evil"
	mage.gender_id = "female"
	mage.class_change_count = 1
	mage.tags = ["undead"]

	var r_cls: Dictionary = eq_sys.can_equip(mage, db.get_item("item_chain_mail"), sk_eng, db, "body")
	_assert(not bool(r_cls["ok"]) and String(r_cls["reason_key"]) == "ERR_EQUIP_CLASS", "[13/I02] allowed_classes blocks class_03 from chain mail")

	var r_align: Dictionary = eq_sys.can_equip(mage, db.get_item("item_innocent_charm"), sk_eng, db, "accessory_1")
	_assert(not bool(r_align["ok"]) and String(r_align["reason_key"]) == "ERR_EQUIP_ALIGNMENT", "[13/I02] allowed_alignments blocks evil alignment")

	mage.alignment_id = "lawful"
	var r_forb: Dictionary = eq_sys.can_equip(mage, db.get_item("item_innocent_charm"), sk_eng, db, "accessory_1")
	_assert(not bool(r_forb["ok"]) and String(r_forb["reason_key"]) == "ERR_EQUIP_FORBIDDEN_TAG", "[13/I02] forbidden_tags blocks undead tag")

	mage.tags = ["humanoid"]
	var r_inno: Dictionary = eq_sys.can_equip(mage, db.get_item("item_innocent_charm"), sk_eng, db, "accessory_1")
	_assert(not bool(r_inno["ok"]) and String(r_inno["reason_key"]) == "ERR_EQUIP_INNOCENT", "[13/I02] requires_innocent blocks class_change_count > 0")

	mage.class_change_count = 0
	var r_pass: Dictionary = eq_sys.can_equip(mage, db.get_item("item_innocent_charm"), sk_eng, db, "accessory_1")
	_assert(bool(r_pass["ok"]), "[13/I02] Satisfying all composite requirements allows equip")


## 48. SPEC-13 원작식 저주(일반 해제 차단 + 해제 시 파기) 및 curse_immune/ignore_curse_penalty 면제 훅 검증
func test_equipment_curse_and_immunity_hook() -> void:
	print("-- test_equipment_curse_and_immunity_hook --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var eq_sys: EquipmentSystem = EquipmentSystem.new()
	var sk_eng: SkillModifierEngine = SkillModifierEngine.new()
	var inv: PartyInventory = PartyInventory.new()

	# 1) 일반 캐릭터: 저주 잠금 -> 일반 해제 차단 -> uncurse_and_destroy() 파기
	var normal: CharacterData = _make_test_char("norm_f", "일반전사", 40)
	var c_inst: Dictionary = inv.add_item_instance("item_cursed_blade", db, 1, true)
	var eq_c: Dictionary = eq_sys.equip_from_inventory(normal, inv, String(c_inst["instance_id"]), "main_hand", sk_eng, db)
	_assert(bool(eq_c["ok"]) and bool(eq_c["cursed_locked"]), "[13/I05] Equipping cursed blade locks slot on normal character")

	var un_fail: Dictionary = eq_sys.unequip_to_inventory(normal, inv, "main_hand", sk_eng, db)
	_assert(not bool(un_fail["ok"]) and String(un_fail["reason_key"]) == "ERR_EQUIP_CURSED", "[13/I05] Normal unequip blocked with ERR_EQUIP_CURSED")

	var agg_cursed: Dictionary = eq_sys.aggregate_equipment_stats(normal, db, sk_eng)
	_assert(int(agg_cursed["ac_delta"]) == 2, "[13/I05] Normal character suffers +2 reverse AC curse penalty")

	var uncurse: Dictionary = eq_sys.uncurse_and_destroy(normal, "main_hand", sk_eng, db, inv)
	_assert(
		bool(uncurse["ok"])
		and bool(uncurse["destroyed"])
		and normal.get_equipped_instance("main_hand").is_empty()
		and inv.find_items_by_id("item_cursed_blade").is_empty(),
		"[13/I05] uncurse_and_destroy() permanently destroys cursed equipment and clears slot"
	)

	# 2) curse_immune 태그 보유 캐릭터: 잠금/AC 패널티/파기 면제
	var immune_ch: CharacterData = _make_test_char("imm_f", "면제전사", 40)
	immune_ch.tags = ["humanoid", "curse_immune"]
	var c_inst2: Dictionary = inv.add_item_instance("item_cursed_blade", db, 1, true)
	var eq_c2: Dictionary = eq_sys.equip_from_inventory(immune_ch, inv, String(c_inst2["instance_id"]), "main_hand", sk_eng, db)
	var agg_imm: Dictionary = eq_sys.aggregate_equipment_stats(immune_ch, db, sk_eng)
	_assert(bool(eq_c2["ok"]) and not bool(eq_c2["cursed_locked"]) and int(agg_imm["ac_delta"]) == 0, "[13/I05] curse_immune tag bypasses curse lock and +AC penalty")
	var un_imm: Dictionary = eq_sys.unequip_to_inventory(immune_ch, inv, "main_hand", sk_eng, db)
	_assert(bool(un_imm["ok"]) and inv.find_items_by_id("item_cursed_blade").size() == 1, "[13/I05] curse_immune unequips cursed item without destruction")

	# 3) ignore_curse_penalty 스킬 모디파이어(skill_curse_breaker) 보유 캐릭터: 면제 훅 검증
	var cb_db: DataDB = DataDB.new()
	var race_list: Array[Dictionary] = db.get_all_races()
	for r_d: Dictionary in race_list:
		if String(r_d["id"]) == "origin_01":
			var p_arr: Array = (r_d["passive_skill_ids"] as Array).duplicate()
			p_arr.append("skill_curse_breaker")
			r_d["passive_skill_ids"] = p_arr
	cb_db.load_from_dicts({
		"alignments": db.get_all_alignments(),
		"genders": db.get_all_genders(),
		"skills": db.get_all_skills(),
		"spell_schools": db.get_all_spell_schools(),
		"spells": db.get_all_spells(),
		"races": race_list,
		"classes": db.get_all_classes(),
		"monsters_combat": db.get_all_monsters_combat(),
		"items": db.get_all_items(),
	})
	var breaker_ch: CharacterData = _make_test_char("cb_f", "파계전사", 40)
	breaker_ch.race_id = "origin_01"
	_assert(eq_sys.is_curse_immune(breaker_ch, sk_eng, cb_db), "[13/I05] ignore_curse_penalty modifier grants curse immunity")
	var c_inst3: Dictionary = inv.find_items_by_id("item_cursed_blade")[0]
	var eq_c3: Dictionary = eq_sys.equip_from_inventory(breaker_ch, inv, String(c_inst3["instance_id"]), "main_hand", sk_eng, cb_db)
	var un_c3: Dictionary = eq_sys.uncurse_and_destroy(breaker_ch, "main_hand", sk_eng, cb_db, inv)
	_assert(bool(eq_c3["ok"]) and not bool(eq_c3["cursed_locked"]) and bool(un_c3["ok"]) and not bool(un_c3["destroyed"]) and inv.find_items_by_id("item_cursed_blade").size() == 1, "[13/I05] ignore_curse_penalty preserves cursed item without destruction")


## 49. SPEC-13 장착 장비 전투 스탯 전면 합산, 부여 스킬(granted_skill_ids) 및 equip_tag 조건 실연동 검증
func test_equipment_combat_stats_and_equip_tag() -> void:
	print("-- test_equipment_combat_stats_and_equip_tag --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var eq_sys: EquipmentSystem = EquipmentSystem.new()
	var sk_eng: SkillModifierEngine = SkillModifierEngine.new()
	var inv: PartyInventory = PartyInventory.new()

	var ch: CharacterData = _make_test_char("stat_hero", "장비영웅", 50)
	ch.race_id = "origin_01"
	ch.class_id = "class_01"
	var unarmed: CombatUnit = CombatUnit.from_character(ch, 0, db)

	var sw: Dictionary = inv.add_item_instance("item_iron_sword", db, 1, true)
	var sh: Dictionary = inv.add_item_instance("item_wood_shield", db, 1, true)
	var cm: Dictionary = inv.add_item_instance("item_chain_mail", db, 1, true)
	var gr: Dictionary = inv.add_item_instance("item_guard_ring", db, 1, true)
	eq_sys.equip_from_inventory(ch, inv, String(sw["instance_id"]), "main_hand", sk_eng, db)
	eq_sys.equip_from_inventory(ch, inv, String(sh["instance_id"]), "sub_hand", sk_eng, db)
	eq_sys.equip_from_inventory(ch, inv, String(cm["instance_id"]), "body", sk_eng, db)
	eq_sys.equip_from_inventory(ch, inv, String(gr["instance_id"]), "accessory_1", sk_eng, db)

	var armed: CombatUnit = CombatUnit.from_character(ch, 0, db)
	_assert(
		armed.ac == unarmed.ac - 6
		and armed.base_dmg_min == unarmed.base_dmg_min + 4
		and armed.base_dmg_max == unarmed.base_dmg_max + 10
		and armed.hit_bonus == 2
		and armed.base_hits == unarmed.base_hits + 1,
		"[13/I03] Equipped gear aggregates reverse AC (-6), DMG (+4~+10), HIT (+2), and HITS (+1)"
	)
	_assert(
		is_equal_approx(float(armed.element_resists.get("fire", 0.0)), 10.0)
		and is_equal_approx(float(armed.element_resists.get("ice", 0.0)), 15.0)
		and float(armed.status_resists.get("poison", 0.0)) >= 25.0
		and String(armed.race_multiplier_tiers.get("beast", "")) == "○"
		and armed.equipped_tags.has("sword"),
		"[13/I03] Equipped gear aggregates element_def, status_resist, race_mult, and equipped_tags"
	)

	# 부여 스킬(granted_skill_ids -> skill_iron_barrier) 전투 개시 시 자동 수집 및 드레인 장벽 부여 확인
	var engine: CombatEngine = CombatEngine.new()
	engine.start_combat([ch], [["slime"]], db, inv, false, null, 0.5)
	var hero_u: CombatUnit = engine.get_unit_by_id("stat_hero")
	_assert(
		hero_u != null
		and hero_u.skill_ids.has("skill_iron_barrier")
		and int(hero_u.barriers.get("drain", 0)) >= 1,
		"[13/I03] Granted skill from item_guard_ring (skill_iron_barrier) synced and grants drain barrier"
	)

	# SkillModifierEngine의 equip_tag 조건(skill_sword_mastery: sword 태그 시 물리 +25%) 실연동 검증
	hero_u.skill_ids.append("skill_sword_mastery")
	var dmg_with_sword: Dictionary = sk_eng.evaluate_phase(hero_u, "on_damage_calc", db, {"data_db": db})
	_assert(
		(dmg_with_sword["applied_skill_ids"] as Array).has("skill_sword_mastery")
		and float((dmg_with_sword["scalars"] as Dictionary).get("phys_dmg_mult_pct", 0.0)) >= 25.0,
		"[13/I03] equip_tag('sword') condition activates skill_sword_mastery when iron sword equipped"
	)

	# 검 해제 후 장궁(weapon_range = "L") 장착 -> equip_tag('sword') 비활성 + 사거리 L 반영 확인
	eq_sys.unequip_to_inventory(ch, inv, "main_hand", sk_eng, db)
	var bow: Dictionary = inv.add_item_instance("item_long_bow", db, 1, true)
	eq_sys.equip_from_inventory(ch, inv, String(bow["instance_id"]), "main_hand", sk_eng, db)
	hero_u.sync_from_character(db, sk_eng)
	var dmg_with_bow: Dictionary = sk_eng.evaluate_phase(hero_u, "on_damage_calc", db, {"data_db": db})
	_assert(
		hero_u.weapon_range == "L" and not (dmg_with_bow["applied_skill_ids"] as Array).has("skill_sword_mastery"),
		"[13/I03] Switching to Long Bow updates weapon_range to L and deactivates equip_tag('sword')"
	)


## 50. SPEC-13 귀환 자동 감정(IdentifyService), 소모품 캠프/전투 사용, 장비 특수 사용 및 소환수 제외 검증
func test_identify_on_town_return_and_item_use() -> void:
	print("-- test_identify_on_town_return_and_item_use --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var id_svc: IdentifyService = IdentifyService.new()
	var eq_sys: EquipmentSystem = EquipmentSystem.new()
	var sk_eng: SkillModifierEngine = SkillModifierEngine.new()
	var inv: PartyInventory = PartyInventory.new()

	var hero: CharacterData = _make_test_char("id_hero", "감정영웅", 60)
	hero.stats["int"] = 12
	hero.stats["pie"] = 12
	var unid_sw: Dictionary = inv.add_item_instance("item_iron_sword", db, 1, false)
	var unid_ring: Dictionary = inv.add_item_instance("item_guard_ring", db, 1, false)
	eq_sys.equip_from_inventory(hero, inv, String(unid_ring["instance_id"]), "accessory_1", sk_eng, db)

	_assert(
		id_svc.get_display_name_key(unid_sw, db) == "ITEM_UNID_SWORD_NAME"
		and id_svc.get_display_name_key(hero.get_equipped_instance("accessory_1"), db) == "ITEM_UNID_RING_NAME"
		and not id_svc.can_identify_in_field(hero, sk_eng),
		"[13/I04] Unidentified items return unidentified_name_key and can_identify_in_field defaults false"
	)

	var id_cnt: int = id_svc.identify_all_on_town_return(inv, [hero])
	_assert(
		id_cnt == 2
		and id_svc.get_display_name_key(unid_sw, db) == "ITEM_IRON_SWORD_NAME"
		and id_svc.get_display_name_key(hero.get_equipped_instance("accessory_1"), db) == "ITEM_GUARD_RING_NAME",
		"[13/I04] identify_all_on_town_return() identifies both inventory and equipped items (count=2)"
	)

	# 캠프 소모품 사용 (item_healing_herb -> spell_minor_heal, 슬롯 무소모, 스택 차감)
	var herb: Dictionary = inv.add_item_instance("item_healing_herb", db, 2, true)
	hero.chp = 20
	var camp_res: Dictionary = eq_sys.use_camp_item(hero, herb, inv, db)
	_assert(
		bool(camp_res["success"])
		and hero.chp > 20
		and int(inv.get_instance(String(herb["instance_id"]))["quantity"]) == 1,
		"[13/I06] Camp consumable heals injured character via SpellSystem and decrements stack (2->1)"
	)

	# 전투 소모품(item_fire_scroll) & 장비 특수 사용(item_flame_staff) + 소환수 아이템 차단(C09)
	var scroll: Dictionary = inv.add_item_instance("item_fire_scroll", db, 2, true)
	var staff: Dictionary = inv.add_item_instance("item_flame_staff", db, 1, true)
	eq_sys.equip_from_inventory(hero, inv, String(staff["instance_id"]), "main_hand", sk_eng, db)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42
	var engine: CombatEngine = CombatEngine.new()
	var dummy_mon: Dictionary = {
		"id": "dummy_fire_target",
		"display_name": "테스트더미",
		"ac": 10,
		"hp_range": [200, 200],
		"agi": 5,
		"attacks": [{"count": 1, "min_dmg": 2, "max_dmg": 4, "element": "physical"}],
	}
	engine.start_combat([hero], [[dummy_mon]], db, inv, false, rng, 0.5)
	var h_u: CombatUnit = engine.get_unit_by_id("id_hero")
	var e_u: CombatUnit = engine.enemy_units[0]
	var hp_before: int = e_u.hp

	var scroll_res: Dictionary = engine.use_combat_item_for_unit(h_u, scroll, e_u.unit_id)
	_assert(
		bool(scroll_res["success"])
		and int(scroll_res.get("damage", 0)) > 0
		and e_u.hp < hp_before
		and int(inv.get_instance(String(scroll["instance_id"]))["quantity"]) == 1,
		"[13/I06] Combat consumable scroll deals fire damage via SpellSystem and decrements stack"
	)

	var staff_inst: Dictionary = hero.get_equipped_instance("main_hand")
	var staff_res: Dictionary = engine.use_combat_item_for_unit(h_u, staff_inst, e_u.unit_id, "main_hand")
	_assert(
		bool(staff_res["success"])
		and int(staff_res.get("damage", 0)) > 0
		and not bool(staff_res.get("item_consumed", true)),
		"[13/I06] Equipped Flame Staff casts spell_fire_bolt via SpellSystem without stack consumption"
	)

	# C09: 소환수는 아이템 사용 불가
	var sum_u: CombatUnit = engine.summon_ally("slime", db)
	var sum_res: Dictionary = engine.use_combat_item_for_unit(sum_u, scroll, e_u.unit_id)
	_assert(
		sum_u != null
		and not bool(sum_res["success"])
		and String(sum_res.get("reason", "")) == "summon_item_forbidden",
		"[13/I06/C09] Summoned unit strictly forbidden from using items"
	)


## 51. SPEC-13 주점 [장비], 캠프 [인벤토리], 귀환 자동 감정 및 전투 [아이템] UI 통합 검증
func test_ui_tavern_equip_camp_inv_and_combat_item() -> void:
	print("-- test_ui_tavern_equip_camp_inv_and_combat_item --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "[13/UI] main.tscn loaded for SPEC-13 UI integration test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var gs: Node = main.get_node("GameState")
	var pm: Node = main.get_node("PartyManager")
	var player: Node = main.get_node("PlayerController")
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var camp_ui: Control = main.get_node("DebugHUD/CampUI") as Control
	var combat_mgr: Node = main.get_node("CombatManager")
	var combat_ui: Control = main.get_node("DebugHUD/CombatUI") as Control
	var db: DataDB = gs.data_db

	# 1. 주점 [장비] 메뉴 활성화 -> 장착 & 저주 해제 Confirm 팝업 검증
	pm.party_inventory.clear()
	pm.party_inventory.add_item_instance("item_cursed_blade", db, 1, true)
	pm.party_inventory.add_item_instance("item_iron_sword", db, 1, true)

	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_MAIN (3)
	town_ui._input(_make_key_event(KEY_S))     # 1
	town_ui._input(_make_key_event(KEY_S))     # 2: 상태
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_SELECT (7)
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_RESULT (8) for slot 0
	town_ui._input(_make_key_event(KEY_S))     # 좌측 메뉴 [장비] 선택
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_EQUIP (14)

	var eq_panel: Panel = town_ui.get_status_equip_panel()
	var town_standing: Control = town_ui.get_standing_portrait_ui()
	_assert(
		int(town_ui.get_screen_state()) == 14
		and eq_panel.visible
		and eq_panel.size == Vector2(760.0, 450.0)
		and town_standing.visible
		and town_standing.get_index() < eq_panel.get_parent().get_index(),
		"[13/TownUI] Entered TAVERN_STATUS_EQUIP (14) with fixed 760x450 panel above StandingPortraitUI"
	)

	# 슬롯 0(주무기: 초기 롱소드 장착 중 -> row 0 = [장비 해제], row 1 = 저주받은 마검)
	town_ui._input(_make_key_event(KEY_ENTER)) # focus candidates pane
	town_ui._input(_make_key_event(KEY_S))     # row 1: item_cursed_blade
	town_ui._input(_make_key_event(KEY_ENTER)) # equip cursed blade (replaces starter eq_wpn_001)
	_assert(
		String(pm.get_member_at(0).get_equipped_instance("main_hand").get("item_id", "")) == "item_cursed_blade"
		and bool(pm.get_member_at(0).get_equipped_instance("main_hand").get("is_cursed_active", false)),
		"[13/TownUI] Equipped cursed blade onto slot 0 main_hand with curse lock"
	)

	# 저주 장비 해제 시도 -> ModalPopup(Confirm) -> YES 확정 시 파기
	town_ui._input(_make_key_event(KEY_ENTER)) # focus candidates pane (row 0 = [저주 해제 (파기)])
	town_ui._input(_make_key_event(KEY_ENTER)) # triggers Confirm modal
	var t_modal: Control = town_ui.get_modal_popup()
	_assert(t_modal.is_open() and int(t_modal.get_mode()) == 2, "[13/TownUI] Uncursing cursed gear opens ModalPopup(Confirm)")
	town_ui._input(_make_key_event(KEY_ENTER)) # Confirm YES
	_assert(
		not t_modal.is_open()
		and pm.get_member_at(0).get_equipped_instance("main_hand").is_empty()
		and pm.party_inventory.find_items_by_id("item_cursed_blade").is_empty(),
		"[13/TownUI] Confirming uncurse destroys cursed blade and clears main_hand"
	)

	# 일반 철검 장착 확인 후 복귀 (인벤토리 첫 장비 = item_iron_sword)
	town_ui._input(_make_key_event(KEY_ENTER)) # focus candidates pane (row 0 = 철검)
	town_ui._input(_make_key_event(KEY_ENTER)) # equip iron sword
	_assert(String(pm.get_member_at(0).get_equipped_instance("main_hand").get("item_id", "")) == "item_iron_sword", "[13/TownUI] Equipped iron sword cleanly")
	town_ui._input(_make_key_event(KEY_SPACE)) # back to TAVERN_STATUS_RESULT (8)
	_assert(int(town_ui.get_screen_state()) == 8, "[13/TownUI] Space returns from TAVERN_STATUS_EQUIP to TAVERN_STATUS_RESULT")

	# 2. 던전 탐험 -> 캠프 [인벤토리] 미감정 열람 및 소모품 사용 + 귀환 자동 감정 검증
	player.enter_dungeon(MapData.START_FLOOR)
	await process_frame
	pm.party_inventory.clear()
	var unid_bow: Dictionary = pm.party_inventory.add_item_instance("item_long_bow", db, 1, false)
	pm.party_inventory.add_item_instance("item_healing_herb", db, 2, true)
	pm.get_member_at(0).chp = 15

	camp_ui._input(_make_key_event(KEY_C)) # CAMP_MAIN
	camp_ui._input(_make_key_event(KEY_S)) # 1: [자동 회복 설정]
	camp_ui._input(_make_key_event(KEY_S)) # 2: [상태]
	camp_ui._input(_make_key_event(KEY_S)) # 3: [스펠]
	camp_ui._input(_make_key_event(KEY_S)) # 4: [인벤토리]
	camp_ui._input(_make_key_event(KEY_ENTER)) # CAMP_INVENTORY (4)
	var inv_txt: String = camp_ui.get_inventory_view_text()
	_assert(
		int(camp_ui.get_screen_state()) == 4
		and camp_ui.get_inventory_panel().size == Vector2(760.0, 450.0)
		and inv_txt.contains("?활")
		and inv_txt.contains("[미감정]"),
		"[13/CampUI] CAMP_INVENTORY (760x450) renders unidentified item with unidentified_name_key"
	)

	# 치유 약초(row 1) 선택 -> Enter -> CAMP_INVENTORY_TARGET (5) -> Enter 사용 -> Notice 팝업
	camp_ui._input(_make_key_event(KEY_S))     # row 1: item_healing_herb
	camp_ui._input(_make_key_event(KEY_ENTER)) # CAMP_INVENTORY_TARGET (5)
	_assert(int(camp_ui.get_screen_state()) == 5, "[13/CampUI] Selecting camp consumable enters CAMP_INVENTORY_TARGET")
	camp_ui._input(_make_key_event(KEY_ENTER)) # use on slot 0
	var c_modal: Control = camp_ui.get_modal_popup()
	_assert(
		pm.get_member_at(0).chp > 15
		and c_modal.is_open()
		and int(c_modal.get_mode()) == 1,
		"[13/CampUI] Camp consumable heals target ally and opens Notice popup"
	)
	camp_ui._input(_make_key_event(KEY_ENTER)) # close modal
	camp_ui._input(_make_key_event(KEY_SPACE)) # back to CAMP_MAIN
	camp_ui._input(_make_key_event(KEY_SPACE)) # close camp -> Mode.EXPLORE

	# 마을 귀환 시 자동 감정 검증
	gs.set_mode(3) # Mode.TOWN
	await process_frame
	_assert(
		town_ui.get_last_town_identify_count() >= 1
		and bool(pm.party_inventory.get_instance(String(unid_bow["instance_id"])).get("is_identified", false)),
		"[13/I04/TownUI] Returning to Mode.TOWN auto-identifies unidentified items in inventory"
	)

	# 3. 전투 [아이템] 커맨드 활성화 (인벤토리 소모품 + 장착 특수사용 장비 표시) 검증
	var dtc: Resource = load("res://resources/transitions/dungeon_to_combat.tres")
	var ctd: Resource = load("res://resources/transitions/combat_to_dungeon.tres")
	dtc.enabled = false
	ctd.enabled = false
	combat_mgr.encounter_banner_duration = 0.0
	combat_mgr.action_delay = 0.0
	combat_mgr.log_line_delay = 0.0
	combat_mgr.flee_chance = 1.0

	pm.party_inventory.add_item_instance("item_fire_scroll", db, 1, true)
	var eq_sys_c: EquipmentSystem = EquipmentSystem.new()
	var sk_eng_c: SkillModifierEngine = SkillModifierEngine.new()
	var staff_c: Dictionary = pm.party_inventory.add_item_instance("item_flame_staff", db, 1, true)
	eq_sys_c.unequip_to_inventory(pm.get_member_at(0), pm.party_inventory, "main_hand", sk_eng_c, db)
	eq_sys_c.equip_from_inventory(pm.get_member_at(0), pm.party_inventory, String(staff_c["instance_id"]), "main_hand", sk_eng_c, db)

	combat_mgr.start_combat(["slime"])
	await process_frame
	await process_frame
	var item_btn: Button = combat_ui.get_item_button()
	_assert(item_btn != null and not item_btn.disabled, "[13/CombatUI] [Item] command enabled when combat consumables/usable gear exist")
	item_btn.pressed.emit()
	await process_frame
	var it_entries: Array = combat_ui.get_skill_entries()
	var has_inv_scroll: bool = false
	var has_eq_staff: bool = false
	for ie: Variant in it_entries:
		if ie is Dictionary:
			var d: Dictionary = ie as Dictionary
			var iid: String = String((d.get("instance", {}) as Dictionary).get("item_id", ""))
			if iid == "item_fire_scroll" and String(d.get("source", "")) == "inventory":
				has_inv_scroll = true
			elif iid == "item_flame_staff" and String(d.get("source", "")) == "equipped":
				has_eq_staff = true
	_assert(
		int(combat_ui.get_input_sub_mode()) == 4
		and has_inv_scroll
		and has_eq_staff,
		"[13/CombatUI] ITEM_SELECT lists both inventory combat consumables and equipped use_spell_id gear"
	)

	combat_ui._input(_make_key_event(KEY_SPACE))
	for _i: int in range(6):
		if combat_mgr.phase == 2:
			combat_mgr.submit_command(3) # FLEE
	await process_frame
	dtc.enabled = true
	ctd.enabled = true
	main.queue_free()
	await process_frame


## =========================================================
## SPEC-13.1 강타 삭제, 공격 로그 HIT 포맷 및 초기 파티 기본 장비 검증
## =========================================================

## 52. SPEC-13.1 skill_basic_strike (강타 3/3) 완전 삭제 검증
func test_basic_strike_removed() -> void:
	print("-- test_basic_strike_removed --")
	var db: DataDB = DataDB.new()
	_assert(db.load_all() == OK, "[13.1] DataDB.load_all() succeeds after removing skill_basic_strike")
	var errs: Array[String] = db.validate_all()
	_assert(errs.is_empty(), "[13.1] DataDB.validate_all() returns 0 errors (got: %s)" % str(errs))
	_assert(
		db.get_skill("skill_basic_strike").is_empty(),
		"[13.1] DataDB.get_skill('skill_basic_strike') is empty"
	)

	var any_class_ref: bool = false
	for cls_def: Dictionary in db.get_all_classes():
		var b_ids: Array = cls_def.get("base_skill_ids", []) as Array
		var m_ids: Array = cls_def.get("mastery_skill_ids", []) as Array
		if b_ids.has("skill_basic_strike") or m_ids.has("skill_basic_strike"):
			any_class_ref = true
	_assert(not any_class_ref, "[13.1] No class in classes.json references skill_basic_strike")

	var pm: PartyManager = PartyManager.new()
	pm.init_default_party(db)
	var sk_eng: SkillModifierEngine = SkillModifierEngine.new()
	var any_member_has_basic_strike: bool = false
	for i: int in range(PartyManager.MAX_PARTY_SIZE):
		var ch: CharacterData = pm.get_member_at(i)
		if ch == null:
			continue
		var u: CombatUnit = CombatUnit.from_character(ch, i, db)
		var sk_ids: Array[String] = sk_eng.collect_unit_skills(u, db)
		if sk_ids.has("skill_basic_strike"):
			any_member_has_basic_strike = true
	_assert(not any_member_has_basic_strike, "[13.1] No starter party member owns skill_basic_strike")
	pm.free()


## 53. SPEC-13.1 / SPEC-16.1 전투 물리/다단 공격 순차 멀티라인 로그 (actor -> action -> {hits} HIT -> {dmg}|MISS) 검증
func test_combat_attack_log_hit_format() -> void:
	print("-- test_combat_attack_log_hit_format --")
	var prev_locale: String = TranslationServer.get_locale()
	TranslationServer.set_locale("ko")
	var fmt_hit_ko: String = CombatEngine.format_attack_log("전사1", "공격", 2, 18)
	var fmt_miss_ko: String = CombatEngine.format_attack_log("전사1", "공격", 0, 0)
	var fmt_hit_lines_ko: Array[String] = CombatEngine.format_attack_log_lines("전사1", "공격", 2, 18)
	_assert(fmt_hit_ko == "전사1\n공격\n2 HIT\n18", "[16.1/Log] format_attack_log(ko) hit matches SPEC-06 multi-line format (got: %s)" % fmt_hit_ko)
	_assert(fmt_miss_ko == "전사1\n공격\n0 HIT\nMISS", "[16.1/Log] format_attack_log(ko) miss matches SPEC-06 multi-line format (got: %s)" % fmt_miss_ko)
	_assert(fmt_hit_lines_ko == ["전사1", "공격", "2 HIT", "18"], "[16.1/Log] format_attack_log_lines(ko) returns ordered 4-line array")

	TranslationServer.set_locale("en")
	var fmt_hit_en: String = CombatEngine.format_attack_log("Fighter1", "Attack", 3, 27)
	var fmt_miss_en: String = CombatEngine.format_attack_log("Fighter1", "Attack", 0, 0)
	_assert(fmt_hit_en == "Fighter1\nAttack\n3 HIT\n27", "[16.1/Log] format_attack_log(en) hit matches multi-line format (got: %s)" % fmt_hit_en)
	_assert(fmt_miss_en == "Fighter1\nAttack\n0 HIT\nMISS", "[16.1/Log] format_attack_log(en) miss matches multi-line format (got: %s)" % fmt_miss_en)
	TranslationServer.set_locale("ko")

	# CombatEngine 다단 공격 명중 및 0 HIT MISS 순차 라인 검증
	var db: DataDB = DataDB.new()
	db.load_all()
	var inv: PartyInventory = PartyInventory.new()
	var hero: CharacterData = _make_test_char("log_hero", "로그전사", 60)
	var dummy_mon: Dictionary = {
		"id": "log_dummy",
		"display_name": "더미",
		"ac": 20,
		"hp_range": [300, 300],
		"agi": 5,
		"attacks": [{"count": 1, "min_dmg": 2, "max_dmg": 4, "element": "physical"}],
	}
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 77
	var eng: CombatEngine = CombatEngine.new()
	eng.start_combat([hero], [[dummy_mon]], db, inv, false, rng, 0.5)
	var h_u: CombatUnit = eng.get_unit_by_id("log_hero")
	var e_u: CombatUnit = eng.enemy_units[0]
	h_u.base_hits = 3
	h_u.hit_bonus = 40
	h_u.base_dmg_min = 5
	h_u.base_dmg_max = 5

	eng.queue_command("log_hero", {"action": "attack", "target_id": e_u.unit_id, "hit_bonus": 40})
	var r_hit: Array[Dictionary] = eng.execute_round({e_u.unit_id: {"action": "defend"}})
	var h_hit: Dictionary = _find_actor_result(r_hit, "log_hero")
	var expected_hit_lines: Array[String] = ["로그전사", "공격", "%d HIT" % int(h_hit["hits_landed"]), str(int(h_hit["damage"]))]
	var expected_hit_log: String = "\n".join(PackedStringArray(expected_hit_lines))
	_assert(
		int(h_hit.get("hits_landed", 0)) >= 1
		and String(h_hit.get("log_text", "")) == expected_hit_log
		and (h_hit.get("log_lines", []) as Array) == expected_hit_lines,
		"[16.1/Engine] Multi-hit physical attack log_lines & log_text match sequential format (got: %s)" % str(h_hit.get("log_lines", []))
	)

	# 빗나감 (0 HIT -> MISS) 케이스: 1타 + 명중 하한 5%에서 0타가 나올 때까지 결정적 검증
	h_u.base_hits = 1
	h_u.hit_bonus = -100
	e_u.ac = -50
	var got_miss_lines: Array = []
	for _try: int in range(20):
		eng.queue_command("log_hero", {"action": "attack", "target_id": e_u.unit_id, "hit_bonus": -100})
		var r_m: Array[Dictionary] = eng.execute_round({e_u.unit_id: {"action": "defend"}})
		var hm: Dictionary = _find_actor_result(r_m, "log_hero")
		if int(hm.get("hits_landed", -1)) == 0:
			got_miss_lines = hm.get("log_lines", []) as Array
			break
	_assert(got_miss_lines == ["로그전사", "공격", "0 HIT", "MISS"], "[16.1/Engine] 0-hit physical attack produces ['로그전사', '공격', '0 HIT', 'MISS'] (got: %s)" % str(got_miss_lines))

	# CombatManager 실전 라운드 battle_log_cleared + 순차 battle_log_line 검증
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed != null:
		var main: Node = main_packed.instantiate()
		root.add_child(main)
		await process_frame
		await process_frame

		var combat_mgr: Node = main.get_node("CombatManager")
		var transition: Node = main.get_node("ScreenTransition")
		var dtc: Resource = transition.get_preset(&"dungeon_to_combat")
		var ctd: Resource = transition.get_preset(&"combat_to_dungeon")
		dtc.enabled = false
		ctd.enabled = false
		combat_mgr.encounter_banner_duration = 0.0
		combat_mgr.action_delay = 0.0
		combat_mgr.log_line_delay = 0.0
		combat_mgr.flee_chance = 1.0

		var captured_blocks: Array = []
		combat_mgr.battle_log_cleared.connect(func() -> void:
			captured_blocks.append([])
		)
		combat_mgr.battle_log_line.connect(func(txt: String, _col: Color) -> void:
			if captured_blocks.is_empty():
				captured_blocks.append([])
			(captured_blocks[captured_blocks.size() - 1] as Array).append(txt)
		)

		combat_mgr.start_combat(["slime"])
		await process_frame
		await process_frame
		var u0: CombatUnit = combat_mgr.get_combat_unit_for_slot(0)
		if u0 != null:
			u0.base_hits = 2
			u0.hit_bonus = 30
		combat_mgr.submit_auto_attack_commands()
		await process_frame
		await process_frame

		var hit_line_re: RegEx = RegEx.new()
		hit_line_re.compile("^\\d+ HIT$")
		var dmg_line_re: RegEx = RegEx.new()
		dmg_line_re.compile("^(\\d+|MISS)$")
		var matched_attack_seq: bool = false
		for blk_raw: Variant in captured_blocks:
			var blk: Array = blk_raw as Array
			if blk.size() >= 4 and hit_line_re.search(String(blk[2])) != null and dmg_line_re.search(String(blk[3])) != null:
				matched_attack_seq = true
				break
		_assert(
			matched_attack_seq,
			"[16.1/CombatManager] Live battle_log_cleared + battle_log_line emits sequential [actor, action, '{hits} HIT', '{dmg}|MISS'] (blocks=%s)" % str(captured_blocks)
		)

		for _i: int in range(6):
			if combat_mgr.phase == 2:
				combat_mgr.submit_command(3) # FLEE
		await process_frame
		dtc.enabled = true
		ctd.enabled = true
		main.queue_free()
		await process_frame

	TranslationServer.set_locale(prev_locale)


## 54. SPEC-13.1 초기 파티 기본 장비 6종 자동 장착 및 CombatUnit 합산 스탯 반영 검증
func test_starter_party_equipment_loaded() -> void:
	print("-- test_starter_party_equipment_loaded --")
	var db: DataDB = DataDB.new()
	db.load_all()

	# 기본 장비 6종 마스터 등록 확인
	for starter_id: String in ["eq_wpn_001", "eq_wpn_033", "eq_wpn_081", "eq_wpn_116", "eq_arm_250", "eq_arm_233"]:
		_assert(db.has_item(starter_id), "[13.1/Starter] DataDB contains starter item '%s'" % starter_id)

	var pm: PartyManager = PartyManager.new()
	pm.init_default_party(db)
	_assert(pm.party_inventory.get_used_slots() == 0, "[13.1/Starter] PartyInventory starts clean after equipping starter gear")

	var expected: Array[Dictionary] = [
		{"slot": 0, "id": "fighter_1", "main": "eq_wpn_001", "body": "eq_arm_250", "sub_token": "", "range": "S", "hit": 4, "ac_delta": -2, "dmin": 2, "dmax": 7},
		{"slot": 1, "id": "fighter_2", "main": "eq_wpn_001", "body": "eq_arm_250", "sub_token": "", "range": "S", "hit": 4, "ac_delta": -2, "dmin": 2, "dmax": 7},
		{"slot": 2, "id": "paladin", "main": "eq_wpn_001", "body": "eq_arm_250", "sub_token": "", "range": "S", "hit": 4, "ac_delta": -2, "dmin": 2, "dmax": 7},
		{"slot": 3, "id": "rogue", "main": "eq_wpn_033", "body": "eq_arm_250", "sub_token": "", "range": "S", "hit": 2, "ac_delta": -2, "dmin": 1, "dmax": 5},
		{"slot": 4, "id": "mage", "main": "eq_wpn_116", "body": "eq_arm_233", "sub_token": CharacterData.OCCUPIED_BY_MAIN_TOKEN, "range": "M", "hit": 2, "ac_delta": -1, "dmin": 1, "dmax": 5},
		{"slot": 5, "id": "priest", "main": "eq_wpn_081", "body": "eq_arm_233", "sub_token": "", "range": "M", "hit": 3, "ac_delta": -1, "dmin": 2, "dmax": 6},
	]

	for spec: Dictionary in expected:
		var s_idx: int = int(spec["slot"])
		var ch: CharacterData = pm.get_member_at(s_idx)
		var main_inst: Dictionary = ch.get_equipped_instance("main_hand")
		var body_inst: Dictionary = ch.get_equipped_instance("body")
		var sub_tok: String = String(ch.equipped_slots.get("sub_hand", ""))

		_assert(
			String(main_inst.get("item_id", "")) == String(spec["main"])
			and bool(main_inst.get("is_identified", false))
			and String(body_inst.get("item_id", "")) == String(spec["body"])
			and bool(body_inst.get("is_identified", false))
			and sub_tok == String(spec["sub_token"]),
			"[13.1/Starter] %s equipped main=%s, body=%s, sub_hand='%s' (identified)" % [String(spec["id"]), String(spec["main"]), String(spec["body"]), sub_tok]
		)

		var u_naked: CombatUnit = CombatUnit.from_character(ch, s_idx, db, false)
		var u_geared: CombatUnit = CombatUnit.from_character(ch, s_idx, db, true)
		_assert(
			u_geared.weapon_range == String(spec["range"])
			and u_geared.hit_bonus == int(spec["hit"])
			and u_geared.base_hits == 1
			and u_geared.ac == u_naked.ac + int(spec["ac_delta"])
			and u_geared.base_dmg_min == u_naked.base_dmg_min + int(spec["dmin"])
			and u_geared.base_dmg_max == u_naked.base_dmg_max + int(spec["dmax"]),
			"[13.1/Starter] %s CombatUnit synced range=%s, hit=+%d, hits=1, AC=%d, DMG=%d~%d" % [
				String(spec["id"]),
				u_geared.weapon_range,
				u_geared.hit_bonus,
				u_geared.ac,
				u_geared.base_dmg_min,
				u_geared.base_dmg_max,
			]
		)

	# 도적 대거(eq_wpn_033)의 sub_weapon / dagger 태그 호환성 확인
	var rogue_u: CombatUnit = CombatUnit.from_character(pm.get_member_at(3), 3, db, true)
	_assert(
		rogue_u.equipped_tags.has("dagger") and rogue_u.equipped_tags.has("sub_weapon"),
		"[13.1/Starter] Rogue dagger includes 'dagger' and 'sub_weapon' tags for future dual-wield compatibility"
	)

	pm.free()


## =========================================================
## SPEC-14 오디오(BGM·SFX·볼륨 설정) 시스템 검증
## =========================================================

## 55. SPEC-14 AudioConfig 볼륨 10단계 <-> dB 변환 및 스킬/스펠/무기/몬스터 SFX 해석 검증
func test_audio_config_volume_and_sfx_resolution() -> void:
	print("-- test_audio_config_volume_and_sfx_resolution --")
	_assert(
		is_equal_approx(AudioConfig.step_to_db(0), -80.0) and AudioConfig.is_muted_step(0),
		"[14/AudioConfig] step 0 returns -80.0 dB and mute=true"
	)
	_assert(
		is_equal_approx(AudioConfig.step_to_db(5), linear_to_db(0.5)) and not AudioConfig.is_muted_step(5),
		"[14/AudioConfig] step 5 returns linear_to_db(0.5) and mute=false"
	)
	_assert(
		is_equal_approx(AudioConfig.step_to_db(10), 0.0),
		"[14/AudioConfig] step 10 returns 0.0 dB"
	)
	_assert(
		AudioConfig.clamp_volume_step(-4) == 0
		and is_equal_approx(AudioConfig.step_to_db(-4), -80.0)
		and AudioConfig.clamp_volume_step(25) == 10
		and is_equal_approx(AudioConfig.step_to_db(99), 0.0),
		"[14/AudioConfig] Out-of-range volume steps clamp cleanly to 0..10"
	)

	var db: DataDB = DataDB.new()
	db.load_all()

	# 스킬 / 스펠 SFX 해석
	var sk_blood: Dictionary = AudioConfig.resolve_skill_sfx(db.get_skill("skill_blood_slash"))
	var sk_passive: Dictionary = AudioConfig.resolve_skill_sfx(db.get_skill("skill_phys_mastery"))
	_assert(
		String(sk_blood["cast_sfx_id"]) == "sfx_attack_swing"
		and String(sk_blood["hit_sfx_id"]) == "sfx_attack_hit"
		and String(sk_passive["cast_sfx_id"]).is_empty(),
		"[14/AudioConfig] Skill SFX resolves explicit cast/hit IDs and leaves omitted skills empty"
	)

	var sp_fire: Dictionary = AudioConfig.resolve_spell_sfx(db.get_spell("spell_fire_bolt"))
	var sp_heal: Dictionary = AudioConfig.resolve_spell_sfx(db.get_spell("spell_minor_heal"))
	_assert(
		String(sp_fire["cast_sfx_id"]) == "sfx_spell_cast"
		and String(sp_fire["hit_sfx_id"]) == "sfx_fireball_hit"
		and String(sp_heal["hit_sfx_id"]) == "sfx_heal_hit",
		"[14/AudioConfig] Spell SFX resolves spell-specific cast_sfx_id and hit_sfx_id"
	)

	# 무기 일반 공격 VFX/SFX 해석 (지정값 vs defaults 폴백)
	var staff_audio: Dictionary = AudioConfig.resolve_weapon_attack_audio(db.get_item("item_flame_staff"), db)
	var dagger_audio: Dictionary = AudioConfig.resolve_weapon_attack_audio(db.get_item("eq_wpn_033"), db)
	_assert(
		String(staff_audio["attack_vfx_id"]) == "vfx_fireball"
		and String(staff_audio["cast_sfx_id"]) == "sfx_spell_cast"
		and String(staff_audio["hit_sfx_id"]) == "sfx_fireball_hit",
		"[14/AudioConfig] Weapon with explicit attack_vfx_id/SFX overrides resolves custom IDs"
	)
	_assert(
		String(dagger_audio["attack_vfx_id"]) == "vfx_slash"
		and String(dagger_audio["cast_sfx_id"]) == "sfx_attack_swing"
		and String(dagger_audio["hit_sfx_id"]) == "sfx_attack_hit",
		"[14/AudioConfig] Weapon without explicit audio fields falls back to audio.json defaults"
	)

	# 몬스터 일반 공격 VFX/SFX 해석 (지정값 vs defaults 폴백)
	var goblin_audio: Dictionary = AudioConfig.resolve_monster_attack_audio(db.get_monster_combat("goblin"), db)
	var slime_audio: Dictionary = AudioConfig.resolve_monster_attack_audio(db.get_monster_combat("slime"), db)
	_assert(
		String(goblin_audio["cast_sfx_id"]) == "sfx_attack_swing"
		and String(goblin_audio["hit_sfx_id"]) == "sfx_attack_hit"
		and String(slime_audio["cast_sfx_id"]) == "sfx_attack_swing"
		and String(slime_audio["hit_sfx_id"]) == "sfx_attack_hit",
		"[14/AudioConfig] Monster attack SFX resolves explicit fields and falls back to defaults"
	)


## 56. SPEC-14 MISS/회피 피격 SFX 차단, DataDB audio.json 검증, AssetRegistry 폴백 및 MapData 층 BGM 검증
func test_audio_miss_suppression_and_db_validation() -> void:
	print("-- test_audio_miss_suppression_and_db_validation --")
	# 단일 대상 MISS / 회피 억제
	_assert(not AudioConfig.should_play_hit_sfx(0, false, false), "[14/MISS] hits==0 suppresses hit SFX")
	_assert(not AudioConfig.should_play_hit_sfx(2, true, false), "[14/MISS] evaded==true suppresses hit SFX even if hits>0")
	_assert(AudioConfig.should_play_hit_sfx(1, false, false), "[14/MISS] hits==1 allows hit SFX")
	_assert(AudioConfig.should_play_hit_sfx(3, false, false), "[14/MISS] multi-hit hits>1 allows hit SFX (played once)")
	_assert(AudioConfig.should_play_hit_sfx(0, false, true), "[14/MISS] non-damage effect_applied==true allows hit SFX")

	# 광역/다중 대상 판정
	_assert(
		AudioConfig.should_play_multi_target_hit_sfx([
			{"hits": 0, "evaded": false},
			{"hits": 1, "evaded": false},
		]),
		"[14/MISS] Multi-target with >=1 hit plays hit SFX once"
	)
	_assert(
		not AudioConfig.should_play_multi_target_hit_sfx([
			{"hits": 0, "evaded": false},
			{"hits": 1, "evaded": true},
		]),
		"[14/MISS] Multi-target where all miss/evade suppresses hit SFX"
	)

	# DataDB audio.json 로드 + 무결성 검증 및 오류 탐지
	var db: DataDB = DataDB.new()
	_assert(db.load_all() == OK, "[14/DataDB] DataDB.load_all() loads audio.json cleanly")
	var errs: Array[String] = db.validate_all()
	_assert(errs.is_empty(), "[14/DataDB] DataDB.validate_all() returns 0 errors with audio.json (got: %s)" % str(errs))
	_assert(
		db.has_bgm("bgm_town_default")
		and db.has_bgm("bgm_battle_default")
		and db.has_sfx("sfx_attack_swing")
		and db.has_sfx("sfx_attack_hit"),
		"[14/DataDB] audio.json bgm/sfx IDs indexed cleanly"
	)

	var bad_db: DataDB = DataDB.new()
	bad_db.load_from_dicts({
		"audio": {
			"defaults": {
				"town_bgm_id": "missing_town_bgm",
				"battle_bgm_id": "bgm_ok",
				"attack_cast_sfx_id": "sfx_ok",
				"attack_hit_sfx_id": "missing_hit_sfx",
			},
			"bgm": {"bgm_ok": "res://assets/audio/bgm/ok.ogg"},
			"sfx": {"sfx_ok": "res://assets/audio/sfx/ok.wav"},
		},
		"skills": [
			{
				"id": "sk_bad_sfx",
				"name_key": "SKILL_IRON_BARRIER_NAME",
				"desc_key": "SKILL_IRON_BARRIER_DESC",
				"kind": "ACTIVE",
				"trigger_phase": "on_damage_calc",
				"cast_sfx_id": "nonexistent_sfx",
				"cost": {"type": "none", "value": 0},
				"conditions": [],
				"modifiers": [],
			},
		],
	})
	var bad_errs: Array[String] = bad_db.validate_all()
	var bad_joined: String = " | ".join(bad_errs)
	_assert(
		bad_joined.contains("missing_town_bgm")
		and bad_joined.contains("missing_hit_sfx")
		and bad_joined.contains("nonexistent_sfx"),
		"[14/DataDB] validate_all() catches unknown BGM/SFX IDs in defaults and skills"
	)

	# AssetRegistry.load_audio_stream() 부재 파일 무음 안전 폴백 (1회 경고)
	var reg: AssetRegistry = AssetRegistry.new()
	var missing_path: String = "res://assets/audio/sfx/__missing_spec14_test__.wav"
	_assert(reg.load_audio_stream(missing_path) == null, "[14/AssetRegistry] Missing audio path returns null safely")
	_assert(reg.load_audio_stream(missing_path) == null, "[14/AssetRegistry] Repeated missing audio lookup reuses cached null")

	# MapData 층별 BGM ID 매핑 확인
	_assert(
		MapData.get_floor_bgm_id(1) == "bgm_dungeon_crypt_f1"
		and MapData.get_floor_bgm_id(2) == "bgm_dungeon_crypt_f2"
		and MapData.get_floor_bgm_id(3) == "bgm_dungeon_forest_f3",
		"[14/MapData] Floor BGM IDs defined for B1F, B2F, and Forest F1"
	)


## 57. SPEC-14 SaveManager audio_settings 직렬화/역직렬화 및 구버전 세이브 하위 호환 검증
func test_audio_save_manager_and_legacy_compat() -> void:
	print("-- test_audio_save_manager_and_legacy_compat --")
	var gs: GameState = GameState.new()
	gs.data_db.load_all()
	var pm: PartyManager = PartyManager.new()
	pm.init_default_party(gs.data_db)
	var am: AudioManager = AudioManager.new()
	am.game_state = gs
	am._ensure_audio_buses()
	am._build_players()

	var sm: SaveManager = SaveManager.new()
	sm.save_path = "user://test_spec14_audio_save.json"
	sm.party_manager = pm
	sm.game_state = gs
	sm.audio_manager = am

	am.apply_volumes(3, 9)
	var serialized: Dictionary = sm.to_dict()
	var a_cfg: Dictionary = serialized.get("audio_settings", {}) as Dictionary
	_assert(
		int(a_cfg.get("bgm_volume", -1)) == 3 and int(a_cfg.get("sfx_volume", -1)) == 9,
		"[14/Save] SaveManager.to_dict() serializes audio_settings (3, 9)"
	)

	_assert(sm.save_game(), "[14/Save] save_game() persists audio_settings to JSON")
	am.apply_volumes(0, 0)
	var bgm_idx: int = AudioServer.get_bus_index(AudioConfig.BUS_BGM)
	_assert(bgm_idx >= 0 and AudioServer.is_bus_mute(bgm_idx), "[14/AudioManager] Volume step 0 mutes BGM bus")

	_assert(sm.load_game(), "[14/Save] load_game() restores audio_settings from JSON")
	_assert(
		am.get_bgm_volume_step() == 3
		and am.get_sfx_volume_step() == 9
		and not AudioServer.is_bus_mute(bgm_idx),
		"[14/Save] load_game() immediately applies restored volumes (3, 9) to AudioManager & AudioServer"
	)
	sm.delete_save()

	# audio_settings가 누락된 구버전 세이브 로드 시 기본값 (8, 8) 복원 검증
	var legacy_save: Dictionary = {
		"version": 2,
		"gold": 120,
		"party": [
			{"id": "legacy_hero", "name": "구버전영웅", "level": 1, "exp": 0, "mhp": 30, "hp": 30, "atk": 8, "dex": 8},
		],
		"explored_tiles": {},
		"triggered_events": [],
	}
	_assert(sm.from_dict(legacy_save), "[14/Save] Legacy save missing audio_settings loads cleanly")
	_assert(
		am.get_bgm_volume_step() == 8 and am.get_sfx_volume_step() == 8,
		"[14/Save] Missing audio_settings falls back to default (8, 8)"
	)

	sm.free()
	am.free()
	pm.free()
	gs.free()


## 58. SPEC-14 주점 설정 볼륨 UI, BGM 전환 및 전투 발동/피격 SFX 통합 검증
func test_town_combat_audio_ui_integration() -> void:
	print("-- test_town_combat_audio_ui_integration --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "[14/UI] main.tscn loaded for SPEC-14 integration test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var gs: Node = main.get_node("GameState")
	var am: AudioManager = main.get_node("AudioManager") as AudioManager
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var combat_mgr: Node = main.get_node("CombatManager")
	var player: Node = main.get_node("PlayerController")
	var transition: Node = main.get_node("ScreenTransition")

	_assert(
		am != null and am.get_parent() == main and am.get_sfx_pool_size() >= 8,
		"[14/AudioManager] AudioManager is direct child of Main (not Autoload) with >=8 SFX pool players"
	)
	_assert(am.current_bgm_id == "bgm_town_default", "[14/BGM] Initial Town mode sets bgm_town_default")

	# 마을 > 설정 진입 -> BGM / SFX 10단계 볼륨 조작, 음소거 표기, 테스트 SFX 재생, 전환 가드 검증
	town_ui._input(_make_key_event(KEY_S))     # 1: Inn
	town_ui._input(_make_key_event(KEY_S))     # 2: Config
	town_ui._input(_make_key_event(KEY_ENTER)) # TOWN_CONFIG (1)
	var cfg_panel: Panel = town_ui.get_config_panel()
	var cfg_btns: Array[Button] = town_ui.get_config_buttons()
	_assert(
		int(town_ui.get_screen_state()) == 1
		and cfg_panel.visible
		and cfg_panel.size == Vector2(560.0, 380.0)
		and town_ui.get_left_menu_labels().size() == 6,
		"[14/TownUI] TOWN_CONFIG opens fixed 560x380 panel with 6 rows (incl. BGM/SFX Volume)"
	)

	# BGM 볼륨 행(id == bgm_volume)으로 이동
	while String(town_ui._menu_entries[town_ui.get_selected_menu_index()].get("id", "")) != "bgm_volume":
		town_ui._input(_make_key_event(KEY_S))
	town_ui._input(_make_key_event(KEY_A)) # 8 -> 7
	_assert(
		am.get_bgm_volume_step() == 7 and (cfg_btns[4] as Button).text.contains("7/10"),
		"[14/TownUI] A decrements BGM volume 8 -> 7 and updates row text immediately"
	)
	for _k: int in range(10):
		town_ui._input(_make_key_event(KEY_A)) # clamp at 0 (Mute)
	_assert(
		am.get_bgm_volume_step() == 0 and (cfg_btns[4] as Button).text.contains("음소거"),
		"[14/TownUI] BGM volume clamps at 0 and renders localized Mute text"
	)

	# SFX 볼륨 행 이동 -> D로 증가 시 프리뷰 SFX(sfx_attack_hit) 1회 트리거 검증
	town_ui._input(_make_key_event(KEY_S)) # sfx_volume
	am.clear_sfx_history()
	town_ui._input(_make_key_event(KEY_D)) # 8 -> 9
	_assert(
		am.get_sfx_volume_step() == 9
		and am.get_sfx_history().has("sfx_attack_hit"),
		"[14/TownUI] D increments SFX volume 8 -> 9 and plays preview test SFX"
	)

	# is_transitioning == true 시 볼륨 조절 입력 차단
	gs.set_transitioning(true)
	town_ui._input(_make_key_event(KEY_A))
	_assert(am.get_sfx_volume_step() == 9, "[14/TownUI] is_transitioning blocks volume adjustment input")
	gs.set_transitioning(false)

	# Space로 설정 닫기 -> 볼륨 유지
	town_ui._input(_make_key_event(KEY_SPACE))
	_assert(
		int(town_ui.get_screen_state()) == 0 and am.get_sfx_volume_step() == 9,
		"[14/TownUI] Space closes TOWN_CONFIG while preserving adjusted volumes"
	)

	# 던전 층별 BGM 자동 전환 검증
	player.enter_dungeon(MapData.START_FLOOR)
	await process_frame
	_assert(am.current_bgm_id == "bgm_dungeon_crypt_f1", "[14/BGM] Entering B1F switches BGM to bgm_dungeon_crypt_f1")
	gs.set_floor(MapData.FOREST_FLOOR)
	await process_frame
	_assert(am.current_bgm_id == "bgm_dungeon_forest_f3", "[14/BGM] Moving to Forest F1 switches BGM to bgm_dungeon_forest_f3")

	# 전투 BGM 전환, 몬스터 black-key 셰이더, 및 MISS 시 피격 SFX 차단 + 명중 시 피격 SFX 재생 검증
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
	_assert(am.current_bgm_id == "bgm_battle_default", "[14/BGM] Entering combat switches BGM to bgm_battle_default")

	# 1) 명중 시 발동 SFX + 피격 SFX 모두 트리거
	var u0: CombatUnit = combat_mgr.get_combat_unit_for_slot(0)
	if u0 != null:
		u0.hit_bonus = 50
		u0.base_hits = 2
	am.clear_sfx_history()
	combat_mgr.submit_auto_attack_commands()
	await process_frame
	await process_frame
	var sfx_log_hit: Array[String] = am.get_sfx_history()
	_assert(
		sfx_log_hit.has("sfx_attack_swing") and sfx_log_hit.has("sfx_attack_hit"),
		"[14/SFX] Hitting physical attack triggers both cast_sfx_id and hit_sfx_id (log=%s)" % str(sfx_log_hit)
	)

	# 전투 종료 시 현재 던전 층 BGM 자동 복원 확인
	for _i: int in range(6):
		if combat_mgr.phase == 2:
			combat_mgr.submit_command(3) # FLEE
	await process_frame
	await process_frame
	_assert(am.current_bgm_id == "bgm_dungeon_forest_f3", "[14/BGM] Ending combat restores current dungeon floor BGM (bgm_dungeon_forest_f3)")

	# 기본 볼륨 복원 후 정리
	am.apply_volumes(AudioConfig.DEFAULT_VOLUME_STEP, AudioConfig.DEFAULT_VOLUME_STEP)
	dtc.enabled = true
	ctd.enabled = true
	main.queue_free()
	await process_frame


## =========================================================
## SPEC-15 스펠 데이터 주도 VFX 연결 및 기본 공격 임시 VFX 검증
## =========================================================

## 59. SPEC-15 vfx.json 로드, spells.json vfx_id 무결성, 아이템 경유 해석 및 AssetRegistry 폴백 검증
func test_vfx_db_and_asset_registry() -> void:
	print("-- test_vfx_db_and_asset_registry --")
	var db: DataDB = DataDB.new()
	_assert(db.load_all() == OK, "[15/DataDB] DataDB.load_all() loads vfx.json cleanly")
	var errs: Array[String] = db.validate_all()
	_assert(errs.is_empty(), "[15/DataDB] DataDB.validate_all() returns 0 errors with vfx.json (got: %s)" % str(errs))

	# vfx.json 5종 조회 확인
	var expected_vfx: Dictionary = {
		"vfx_fireball": ["res://scenes/vfx/base_vfx.tscn", "res://resources/vfx/fireball.tres"],
		"vfx_heal": ["res://scenes/vfx/vfx_heal.tscn", ""],
		"vfx_lightning_orb": ["res://scenes/vfx/base_vfx.tscn", "res://resources/vfx/lightning_orb.tres"],
		"vfx_impact_gold": ["res://scenes/vfx/base_vfx.tscn", "res://resources/vfx/impact_gold.tres"],
		"vfx_slash": ["res://scenes/vfx/vfx_slash.tscn", ""],
	}
	for vid: String in expected_vfx.keys():
		var pair: Array = expected_vfx[vid] as Array
		var rec: Dictionary = db.get_vfx(vid)
		_assert(
			db.has_vfx(vid)
			and String(rec.get("scene_path", "")) == String(pair[0])
			and String(rec.get("preset_path", "")) == String(pair[1]),
			"[15/DataDB] vfx.json '%s' maps cleanly to scene='%s', preset='%s'" % [vid, String(pair[0]), String(pair[1])]
		)

	# spells.json 13종 vfx_id 매핑 확인
	var mapped_spells: Dictionary = {
		"spell_fire_bolt": "vfx_fireball",
		"spell_cataclysm_wish": "vfx_fireball",
		"spell_minor_heal": "vfx_heal",
		"spell_major_heal": "vfx_heal",
		"spell_miracle_heal": "vfx_heal",
	}
	var other_spells: Array[String] = [
		"spell_sleep_mist", "spell_aegis_screen", "spell_dispel_field",
		"spell_summon_imp", "spell_escape_warp", "spell_iron_ward",
		"spell_purify", "spell_revive_grace",
	]
	var mapped_ok: bool = true
	for sp_id: String in mapped_spells.keys():
		if String(db.get_spell(sp_id).get("vfx_id", "")) != String(mapped_spells[sp_id]):
			mapped_ok = false
	var others_valid: bool = true
	var empty_vfx_count: int = 0
	for sp_id: String in other_spells:
		var vid: String = String(db.get_spell(sp_id).get("vfx_id", ""))
		if vid.is_empty():
			empty_vfx_count += 1
		elif not db.has_vfx(vid):
			others_valid = false
	_assert(mapped_ok, "[15/Spells] 5 damage/heal spells map to vfx_fireball / vfx_heal")
	_assert(others_valid and empty_vfx_count >= 1, "[15/Spells] Remaining utility spells use either '' or a valid vfx.json ID (empty=%d)" % empty_vfx_count)

	# 아이템 use_spell_id -> 스펠 vfx_id 해석 확인
	var scroll_sp: Dictionary = db.get_spell(String(db.get_item("item_fire_scroll").get("use_spell_id", "")))
	var staff_sp: Dictionary = db.get_spell(String(db.get_item("item_flame_staff").get("use_spell_id", "")))
	var herb_sp: Dictionary = db.get_spell(String(db.get_item("item_healing_herb").get("use_spell_id", "")))
	var vial_sp: Dictionary = db.get_spell(String(db.get_item("item_antidote_vial").get("use_spell_id", "")))
	_assert(
		String(scroll_sp.get("vfx_id", "")) == "vfx_fireball"
		and String(staff_sp.get("vfx_id", "")) == "vfx_fireball"
		and String(herb_sp.get("vfx_id", "")) == "vfx_heal"
		and String(vial_sp.get("vfx_id", "")).is_empty(),
		"[15/Items] use_spell_id items resolve cleanly to their spell's vfx_id"
	)

	# 존재하지 않는 vfx_id / 빈 scene_path / 중복 vfx id 검증 실패 탐지
	var bad_db: DataDB = DataDB.new()
	bad_db.load_from_dicts({
		"spell_schools": [{"id": "sc_a", "name_key": "SCHOOL_A_NAME", "primary_stat": "int", "resist_key": "sc_a"}],
		"vfx": [
			{"id": "vfx_ok", "scene_path": "res://scenes/vfx/vfx_heal.tscn", "preset_path": ""},
			{"id": "vfx_ok", "scene_path": "res://scenes/vfx/vfx_heal.tscn", "preset_path": ""},
			{"id": "vfx_no_scene", "scene_path": "", "preset_path": ""},
		],
		"spells": [
			{
				"id": "sp_bad_vfx",
				"name_key": "SPELL_FIRE_BOLT_NAME",
				"desc_key": "SPELL_FIRE_BOLT_DESC",
				"school_id": "sc_a",
				"tier": 1,
				"usable_in": ["combat"],
				"target_scope": "single_enemy",
				"effect_type": "element_damage",
				"vfx_id": "vfx_nonexistent_999",
			},
		],
	})
	var bad_errs: Array[String] = bad_db.validate_all()
	var bad_joined: String = " | ".join(bad_errs)
	_assert(
		bad_joined.contains("vfx_nonexistent_999")
		and bad_joined.contains("duplicate vfx id")
		and bad_joined.contains("vfx_no_scene"),
		"[15/DataDB] validate_all() catches unknown spell vfx_id, duplicate vfx id, and missing scene_path"
	)

	# AssetRegistry VFX 안전 로더 검증
	var reg: AssetRegistry = AssetRegistry.new()
	_assert(reg.load_vfx_scene("res://scenes/vfx/base_vfx.tscn") != null, "[15/AssetRegistry] Loads existing base_vfx.tscn")
	_assert(reg.load_vfx_preset("res://resources/vfx/impact_gold.tres") != null, "[15/AssetRegistry] Loads existing impact_gold.tres")
	_assert(reg.load_vfx_scene("res://scenes/vfx/__missing_vfx_999__.tscn") == null, "[15/AssetRegistry] Missing VFX scene returns null safely")
	_assert(reg.load_vfx_preset("res://resources/vfx/__missing_preset_999__.tres") == null, "[15/AssetRegistry] Missing VFXPreset returns null safely")
	_assert(reg.load_vfx_preset("res://scenes/vfx/base_vfx.tscn") == null, "[15/AssetRegistry] Type-mismatched VFXPreset returns null safely")


## 60. SPEC-15 전투 스펠 VFX(단일/전체/아이템), 기본 공격 임시 VFX(적중/MISS) 및 캠프 모드 가드 통합 검증
func test_spell_and_basic_attack_vfx_combat_integration() -> void:
	print("-- test_spell_and_basic_attack_vfx_combat_integration --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "[15/UI] main.tscn loaded for SPEC-15 integration test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var gs: Node = main.get_node("GameState")
	var pm: Node = main.get_node("PartyManager")
	var combat_mgr: Node = main.get_node("CombatManager")
	var combat_ui: Control = main.get_node("DebugHUD/CombatUI") as Control
	var player: Node = main.get_node("PlayerController")
	var transition: Node = main.get_node("ScreenTransition")
	var db: DataDB = gs.data_db

	# 기본 공격 임시 VFX 상수 검증
	var cm_consts: Dictionary = (combat_mgr.get_script() as Script).get_script_constant_map()
	_assert(
		String(cm_consts.get("TEMP_BASIC_ATTACK_VFX_SCENE", "")) == "res://scenes/vfx/base_vfx.tscn"
		and String(cm_consts.get("TEMP_BASIC_ATTACK_VFX_PRESET", "")) == "res://resources/vfx/impact_gold.tres",
		"[15/Const] TEMP_BASIC_ATTACK_VFX constants point to base_vfx.tscn and impact_gold.tres"
	)

	# VfxCanvasLayer(layer=2) 계층 유지 확인
	_assert(
		combat_ui.get_vfx_canvas_layer().layer == 2 and combat_ui.get_combat_hud_layer().layer == 10,
		"[15/Layer] VfxCanvasLayer stays on layer=2 below CombatHudLayer(layer=10)"
	)

	# 전투 진입 준비
	var dtc: Resource = transition.get_preset(&"dungeon_to_combat")
	var ctd: Resource = transition.get_preset(&"combat_to_dungeon")
	dtc.enabled = false
	ctd.enabled = false
	combat_mgr.encounter_banner_duration = 0.0
	combat_mgr.action_delay = 0.0
	combat_mgr.log_line_delay = 0.0
	combat_mgr.flee_chance = 1.0

	# 마법사(슬롯 4)에 전체 화염 주문(spell_cataclysm_wish) 및 슬롯 부여, 승려(슬롯 5)에 전체 치유(spell_miracle_heal) 부여
	var mage_ch: CharacterData = pm.get_member_at(4)
	mage_ch.set_spell_slot("school_a", 7, 2, 2)
	mage_ch.learn_spell("spell_cataclysm_wish")
	var priest_ch: CharacterData = pm.get_member_at(5)
	priest_ch.set_spell_slot("school_b", 7, 2, 2)
	priest_ch.learn_spell("spell_miracle_heal")
	pm.get_member_at(0).chp = 15
	pm.get_member_at(1).chp = 15

	# 인벤토리에 item_fire_scroll 추가
	var scroll_inst: Dictionary = pm.party_inventory.add_item_instance("item_fire_scroll", db, 2, true)

	combat_mgr.start_combat(["slime", "goblin"])
	await process_frame
	await process_frame

	# 적 HP를 충분히 높여 라운드 중 전멸로 조기 종료되지 않게 함
	for e_inst: Variant in combat_mgr.enemies:
		e_inst.mhp = 500
		e_inst.chp = 500
	for e_u: CombatUnit in combat_mgr.combat_engine.enemy_units:
		e_u.mhp = 500
		e_u.hp = 500

	# 1) 아군 기본 공격 적중 -> impact_gold.tres + 스펠(화염탄/소치유/수면의 안개) + 아이템(화염 주문서) 실행
	var u0: CombatUnit = combat_mgr.get_combat_unit_for_slot(0)
	if u0 != null:
		u0.hit_bonus = 50
	combat_ui.clear_vfx_spawn_history()
	combat_mgr.submit_command(0, 0) # slot 0: ATTACK -> temp impact_gold
	combat_mgr.submit_command(2)    # slot 1: DEFEND
	combat_mgr.submit_command(2)    # slot 2: DEFEND
	combat_mgr.submit_command(9, 0, "", "", "", String(scroll_inst["instance_id"]), "") # slot 3: ITEM fire_scroll -> vfx_fireball
	combat_mgr.submit_command(8, 0, "", "", "spell_cataclysm_wish") # slot 4: SPELL all_enemies -> vfx_fireball x2
	combat_mgr.submit_command(8, 0, "", "", "spell_miracle_heal")   # slot 5: SPELL all_allies -> vfx_heal x6
	await process_frame
	await process_frame

	var hist1: Array[Dictionary] = combat_ui.get_vfx_spawn_history()
	var saw_impact_gold: bool = false
	var saw_fireball_single: bool = false
	var saw_fireball_all: bool = false
	var saw_heal_all: bool = false
	for h: Dictionary in hist1:
		var sp_p: String = String(h.get("preset_path", ""))
		var vid: String = String(h.get("vfx_id", ""))
		var cnt: int = int(h.get("count", 0))
		if sp_p == "res://resources/vfx/impact_gold.tres" and cnt >= 1:
			saw_impact_gold = true
		if vid == "vfx_fireball" and cnt == 1:
			saw_fireball_single = true
		if vid == "vfx_fireball" and cnt >= 2:
			saw_fireball_all = true
		if vid == "vfx_heal" and cnt >= 2:
			saw_heal_all = true

	_assert(saw_impact_gold, "[15/BasicAttack] Basic attack hit spawns TEMP impact_gold.tres VFX on VfxCanvasLayer (hist=%s)" % str(hist1))
	_assert(saw_fireball_single, "[15/ItemSpell] Item use_spell_id (item_fire_scroll) spawns single-enemy vfx_fireball")
	_assert(saw_fireball_all, "[15/Spell] all_enemies spell (spell_cataclysm_wish) spawns vfx_fireball on all living enemies")
	_assert(saw_heal_all, "[15/Spell] all_allies spell (spell_miracle_heal) spawns vfx_heal on all living allies")

	# 2) 빈 vfx_id 스펠(spell_sleep_mist)은 VFX 미스폰 & 무에러, 전환 가드 중에는 play_vfx_by_id 차단
	combat_ui.clear_vfx_spawn_history()
	var sample_pos: Array[Vector2] = [Vector2(300.0, 300.0)]
	var spawned_empty: int = combat_ui.play_vfx_by_id("", sample_pos)
	gs.set_transitioning(true)
	var spawned_locked: int = combat_ui.play_vfx_by_id("vfx_fireball", sample_pos)
	gs.set_transitioning(false)
	_assert(
		spawned_empty == 0 and spawned_locked == 0,
		"[15/Guard] Empty vfx_id and is_transitioning==true suppress VFX spawning cleanly"
	)

	# 3) 전투 종료 시 VfxLayer 잔여 노드 완전 정리 확인
	for _i: int in range(6):
		if combat_mgr.phase == 2:
			combat_mgr.submit_command(3) # FLEE
	await process_frame
	await process_frame
	_assert(
		combat_ui.get_vfx_layer().get_child_count() == 0,
		"[15/Cleanup] Ending combat clears all VFX children from VfxCanvasLayer"
	)

	# 4) 캠프(Mode.CAMP)에서는 전투 VFX 스폰이 에러 없이 차단됨을 검증
	player.enter_dungeon(MapData.START_FLOOR)
	await process_frame
	gs.set_mode(4) # Mode.CAMP
	await process_frame
	var camp_pos: Array[Vector2] = [Vector2(200.0, 640.0)]
	var camp_spawn: int = combat_ui.play_vfx_by_id("vfx_heal", camp_pos)
	_assert(camp_spawn == 0, "[15/CampGuard] CombatUI VFX spawning is cleanly suppressed outside Mode.COMBAT (Mode.CAMP)")

	dtc.enabled = true
	ctd.enabled = true
	main.queue_free()
	await process_frame


## =========================================================
## Standalone Windows Release Build Pipeline & Debug Bar Lock 검증
## =========================================================

func test_windows_release_build_pipeline() -> void:
	print("-- test_windows_release_build_pipeline --")

	# 1. export_presets.cfg 존재 및 ConfigFile 파싱
	var preset_path: String = "res://export_presets.cfg"
	_assert(FileAccess.file_exists(preset_path), "[WinBuild] res://export_presets.cfg exists")

	var cfg: ConfigFile = ConfigFile.new()
	var load_err: int = cfg.load(preset_path)
	_assert(load_err == OK, "[WinBuild] export_presets.cfg parses cleanly via ConfigFile")

	var preset_name: String = String(cfg.get_value("preset.0", "name", ""))
	var preset_platform: String = String(cfg.get_value("preset.0", "platform", ""))
	var include_filter: String = String(cfg.get_value("preset.0", "include_filter", ""))
	var exclude_filter: String = String(cfg.get_value("preset.0", "exclude_filter", ""))
	var encrypt_pck: bool = bool(cfg.get_value("preset.0", "encrypt_pck", true))

	_assert(preset_name == "Windows Desktop", "[WinBuild] [preset.0] name == 'Windows Desktop'")
	_assert(preset_platform == "Windows Desktop", "[WinBuild] [preset.0] platform == 'Windows Desktop'")
	_assert(include_filter.contains("*.json") and include_filter.contains("*.csv"), "[WinBuild] include_filter contains both *.json and *.csv")
	_assert(
		exclude_filter.contains("docs/*")
		and exclude_filter.contains("tools/*")
		and exclude_filter.contains("scripts/tests/*")
		and exclude_filter.contains("vfx/VFXPreview.tscn")
		and exclude_filter.contains("vfx/vfx_preview.gd"),
		"[WinBuild] exclude_filter excludes dev docs/tools/tests/VFXPreview files"
	)
	_assert(not encrypt_pck, "[WinBuild] encrypt_pck is false")

	var embed_pck: bool = bool(cfg.get_value("preset.0.options", "binary_format/embed_pck", false))
	var arch: String = String(cfg.get_value("preset.0.options", "binary_format/architecture", ""))
	var console_wrapper: int = int(cfg.get_value("preset.0.options", "debug/export_console_wrapper", -1))
	var export_d3d12: int = int(cfg.get_value("preset.0.options", "application/export_d3d12", -1))
	var d3d12_multiarch: bool = bool(cfg.get_value("preset.0.options", "application/d3d12_agility_sdk_multiarch", false))
	var codesign_enable: bool = bool(cfg.get_value("preset.0.options", "codesign/enable", true))

	_assert(embed_pck, "[WinBuild] binary_format/embed_pck == true")
	_assert(arch == "x86_64", "[WinBuild] binary_format/architecture == 'x86_64'")
	_assert(console_wrapper == 1, "[WinBuild] debug/export_console_wrapper == 1 (debug only)")
	_assert(export_d3d12 == 0 and d3d12_multiarch, "[WinBuild] D3D12 auto-export + multiarch Agility SDK enabled")
	_assert(not codesign_enable, "[WinBuild] codesign/enable == false (no secrets committed)")

	# 2. tools/build_windows.ps1 존재 및 핵심 파이프라인 명령 포함 확인
	var build_script_path: String = "res://tools/build_windows.ps1"
	_assert(FileAccess.file_exists(build_script_path), "[WinBuild] res://tools/build_windows.ps1 exists")
	var ps_text: String = FileAccess.get_file_as_string(build_script_path)
	_assert(not ps_text.strip_edges().is_empty(), "[WinBuild] build_windows.ps1 is non-empty")
	_assert(
		ps_text.contains("--export-release")
		and ps_text.contains("--export-debug")
		and ps_text.contains("test_runner.gd")
		and ps_text.contains("validate_localization.py")
		and ps_text.contains("Manage Export Templates")
		and ps_text.contains("Compress-Archive"),
		"[WinBuild] build_windows.ps1 wires pre-flight tests, release/debug export, template hint, and ZIP packaging"
	)

	# 3. .gitignore에 build/ 포함 및 export_presets.cfg 미제외 확인
	var gitignore_path: String = "res://.gitignore"
	_assert(FileAccess.file_exists(gitignore_path), "[WinBuild] res://.gitignore exists")
	var gi_lines: PackedStringArray = FileAccess.get_file_as_string(gitignore_path).split("\n")
	var has_build_ignore: bool = false
	var ignores_export_presets: bool = false
	for raw_line: String in gi_lines:
		var line: String = raw_line.strip_edges()
		if line == "build/":
			has_build_ignore = true
		if line == "export_presets.cfg":
			ignores_export_presets = true
	_assert(has_build_ignore, "[WinBuild] .gitignore ignores build/")
	_assert(not ignores_export_presets, "[WinBuild] .gitignore keeps export_presets.cfg tracked")

	# 4. TownUI 릴리즈 빌드 디버그 바 잠금 검증
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "[WinBuild] main.tscn loaded for TownUI release debug-bar lock test")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var pm: Node = main.get_node("PartyManager")
	var ch0: CharacterData = pm.get_member_at(0)

	_assert(town_ui.is_debug_bar_enabled() == OS.is_debug_build(), "[WinBuild] TownUI.is_debug_bar_enabled() defaults to OS.is_debug_build()")

	# 릴리즈 모드 시뮬레이션 (_debug_bar_allowed_override = false)
	town_ui._debug_bar_allowed_override = false
	_assert(not town_ui.is_debug_bar_enabled(), "[WinBuild] is_debug_bar_enabled() returns false when override == false")

	town_ui.toggle_debug_bar()
	_assert(not town_ui.is_debug_bar_visible(), "[WinBuild] toggle_debug_bar() is blocked in release mode")
	_assert((town_ui._debug_bar as Control).process_mode == Node.PROCESS_MODE_DISABLED, "[WinBuild] _debug_bar process_mode becomes PROCESS_MODE_DISABLED in release mode")

	town_ui._input(_make_key_event(KEY_P))
	_assert(not town_ui.is_debug_bar_visible(), "[WinBuild] KEY_P does not open debug bar in release mode")

	var exp_before: int = ch0.exp
	var lv_before: int = ch0.level
	var alive_before: bool = ch0.is_alive()
	_assert(not town_ui.debug_add_exp(1000) and ch0.exp == exp_before, "[WinBuild] debug_add_exp blocked in release mode")
	var drain_res: Dictionary = town_ui.debug_drain_level(1)
	_assert(not bool(drain_res.get("changed", false)) and ch0.level == lv_before, "[WinBuild] debug_drain_level blocked in release mode")
	_assert(not town_ui.debug_toggle_life_state() and ch0.is_alive() == alive_before, "[WinBuild] debug_toggle_life_state blocked in release mode")

	# 디버그 모드 시뮬레이션 (_debug_bar_allowed_override = true)
	town_ui._debug_bar_allowed_override = true
	_assert(town_ui.is_debug_bar_enabled(), "[WinBuild] is_debug_bar_enabled() returns true when override == true")

	town_ui._input(_make_key_event(KEY_P))
	_assert(town_ui.is_debug_bar_visible(), "[WinBuild] KEY_P opens debug bar when debug mode enabled")
	_assert((town_ui._debug_bar as Control).process_mode == Node.PROCESS_MODE_INHERIT, "[WinBuild] _debug_bar process_mode restores to PROCESS_MODE_INHERIT in debug mode")

	town_ui._input(_make_key_event(KEY_P))
	_assert(not town_ui.is_debug_bar_visible(), "[WinBuild] Second KEY_P hides debug bar cleanly")

	town_ui._debug_bar_allowed_override = null
	main.queue_free()
	await process_frame


## =========================================================
## SPEC-16 공용 에셋 기반 UI 키트 · 전투 커맨드/입력 가드 · 통일 전투 로그 테스트
## =========================================================

## 62. SPEC-16 UIPalette(Flexoki Dark) · AssetRegistry.load_ui_texture · UIStyleKit(9-slice TILE / 폴백 / 오버라이드) · 공용 UI 바인딩 검증
func test_spec16_ui_kit_palette_fallbacks_and_overrides() -> void:
	print("-- test_spec16_ui_kit_palette_fallbacks_and_overrides --")

	# 1. Flexoki Dark UIPalette 15종 헥스 토큰 검증
	_assert(UIPalette.BG_DIM.to_html(false).to_upper() == "100F0F", "[16/Palette] BG_DIM == #100F0F")
	_assert(UIPalette.SURFACE_MAIN.to_html(false).to_upper() == "1C1B1A", "[16/Palette] SURFACE_MAIN == #1C1B1A")
	_assert(UIPalette.SURFACE_SUB.to_html(false).to_upper() == "282726", "[16/Palette] SURFACE_SUB == #282726")
	_assert(UIPalette.BORDER_DEFAULT.to_html(false).to_upper() == "343331", "[16/Palette] BORDER_DEFAULT == #343331")
	_assert(UIPalette.BORDER_STRONG.to_html(false).to_upper() == "403E3C", "[16/Palette] BORDER_STRONG == #403E3C")
	_assert(UIPalette.TEXT_DISABLED.to_html(false).to_upper() == "575653", "[16/Palette] TEXT_DISABLED == #575653")
	_assert(UIPalette.TEXT_MUTED.to_html(false).to_upper() == "878580", "[16/Palette] TEXT_MUTED == #878580")
	_assert(UIPalette.TEXT_PRIMARY.to_html(false).to_upper() == "CECDC3", "[16/Palette] TEXT_PRIMARY == #CECDC3")
	_assert(UIPalette.ACCENT_GOLD.to_html(false).to_upper() == "D0A215", "[16/Palette] ACCENT_GOLD == #D0A215")
	_assert(UIPalette.ACCENT_ORANGE.to_html(false).to_upper() == "DA702C", "[16/Palette] ACCENT_ORANGE == #DA702C")
	_assert(UIPalette.STATUS_SUCCESS.to_html(false).to_upper() == "879A39", "[16/Palette] STATUS_SUCCESS == #879A39")
	_assert(UIPalette.STATUS_DANGER.to_html(false).to_upper() == "D14D41", "[16/Palette] STATUS_DANGER == #D14D41")
	_assert(UIPalette.STATUS_INFO.to_html(false).to_upper() == "4385BE", "[16/Palette] STATUS_INFO == #4385BE")
	_assert(UIPalette.STATUS_TAG.to_html(false).to_upper() == "3AA99F", "[16/Palette] STATUS_TAG == #3AA99F")
	_assert(UIPalette.STATUS_CURSE.to_html(false).to_upper() == "8B7EC8", "[16/Palette] STATUS_CURSE == #8B7EC8")

	# 2. AssetRegistry.load_ui_texture() — 17종 고유 에셋 로드 및 누락 경로 안전 null + warn-once 검증
	var reg: AssetRegistry = AssetRegistry.new()
	var unique_paths: Dictionary = {}
	for ui_key: Variant in UIStyleKit.ASSET_FILENAMES.keys():
		var ui_path: String = UIStyleKit.get_default_asset_path(String(ui_key))
		if not ui_path.is_empty():
			unique_paths[ui_path] = true
	var loaded_count: int = 0
	for p_raw: Variant in unique_paths.keys():
		var tex: Texture2D = reg.load_ui_texture(String(p_raw))
		if tex != null:
			loaded_count += 1
	_assert(unique_paths.size() == 18 and loaded_count == 18, "[16.1/AssetRegistry] All 18 common UI PNG assets (incl. party_card_frame + focus) load cleanly (loaded=%d/%d)" % [loaded_count, unique_paths.size()])

	var missing_ui_path: String = "res://assets/ui/common/nonexistent_panel_999.png"
	var missing_tex: Texture2D = reg.load_ui_texture(missing_ui_path)
	_assert(missing_tex == null, "[16/AssetRegistry] Missing UI texture returns null safely")
	_assert(reg.has_logged_missing_ui_texture(missing_ui_path), "[16/AssetRegistry] Missing UI texture logged once")
	var missing_tex2: Texture2D = reg.load_ui_texture(missing_ui_path)
	_assert(missing_tex2 == null, "[16/AssetRegistry] Repeated missing UI texture lookup stays null without crash")
	reg.clear_cache()
	_assert(not reg.has_logged_missing_ui_texture(missing_ui_path), "[16/AssetRegistry] clear_cache() resets missing UI texture log")

	# 3. UIStyleKit 9-slice TILE / STRETCH / Focus indent 검증
	var main_box: StyleBox = UIStyleKit.get_panel_style("panel_box", "", reg)
	_assert(main_box is StyleBoxTexture, "[16/UIStyleKit] panel_box resolves to StyleBoxTexture when PNG present")
	if main_box is StyleBoxTexture:
		var sbt: StyleBoxTexture = main_box as StyleBoxTexture
		_assert(
			sbt.axis_stretch_horizontal == StyleBoxTexture.AXIS_STRETCH_MODE_TILE
			and sbt.axis_stretch_vertical == StyleBoxTexture.AXIS_STRETCH_MODE_TILE,
			"[16/UIStyleKit] panel_box uses AXIS_STRETCH_MODE_TILE on H & V edges (prevents micro-ruler stretch)"
		)
		_assert(
			is_equal_approx(sbt.texture_margin_left, 32.0)
			and is_equal_approx(sbt.texture_margin_top, 32.0)
			and is_equal_approx(sbt.texture_margin_right, 32.0)
			and is_equal_approx(sbt.texture_margin_bottom, 32.0),
			"[16/UIStyleKit] panel_box uses 32px 9-slice texture margins"
		)
		_assert(
			is_equal_approx(sbt.content_margin_left, 20.0) and is_equal_approx(sbt.content_margin_top, 16.0),
			"[16/UIStyleKit] panel_box preserves 20/16 content margins"
		)

	var normal_rib: StyleBox = UIStyleKit.get_panel_style("menu_normal", "", reg)
	var focus_rib: StyleBox = UIStyleKit.get_panel_style("menu_focus", "", reg)
	_assert(normal_rib is StyleBoxTexture and focus_rib is StyleBoxTexture, "[16/UIStyleKit] menu_normal and menu_focus resolve to StyleBoxTexture")
	_assert(
		is_equal_approx(focus_rib.content_margin_left - normal_rib.content_margin_left, 8.0),
		"[16/UIStyleKit] menu_focus applies +8px left indent over menu_normal"
	)

	# 4. PNG 부재 시 Flexoki Dark StyleBoxFlat 자동 폴백 검증 (force_fallback & 누락 디렉토리)
	var fb_kit: UIStyleKit = UIStyleKit.new()
	fb_kit.force_fallback = true
	var fb_box: StyleBox = UIStyleKit.get_panel_style("panel_box", "", reg, fb_kit)
	_assert(fb_box is StyleBoxFlat, "[16/Fallback] force_fallback panel_box degrades to StyleBoxFlat")
	if fb_box is StyleBoxFlat:
		var sbf: StyleBoxFlat = fb_box as StyleBoxFlat
		_assert(sbf.bg_color.to_html(false).to_upper() == "1C1B1A", "[16/Fallback] panel_box fallback uses SURFACE_MAIN #1C1B1A")
		_assert(sbf.border_color.to_html(false).to_upper() == "403E3C", "[16/Fallback] panel_box fallback uses BORDER_STRONG #403E3C")

	var missing_dir_kit: UIStyleKit = UIStyleKit.new()
	missing_dir_kit.asset_dir_override = "res://assets/ui/nonexistent_theme_dir"
	var missing_dir_focus: StyleBox = UIStyleKit.get_panel_style("menu_focus", "", reg, missing_dir_kit)
	_assert(missing_dir_focus is StyleBoxFlat, "[16/Fallback] Missing asset dir degrades cleanly to StyleBoxFlat")
	if missing_dir_focus is StyleBoxFlat:
		_assert((missing_dir_focus as StyleBoxFlat).bg_color.to_html(false).to_upper() == "D0A215", "[16/Fallback] menu_focus fallback uses ACCENT_GOLD #D0A215")

	# 5. Phase-2 화면별 스타일 오버라이드 훅 검증 (override_path & override_kit)
	var override_box: StyleBox = UIStyleKit.get_panel_style("panel_box", "res://assets/ui/common/panel_box_sub_9slice.png", reg)
	_assert(
		override_box is StyleBoxTexture and (override_box as StyleBoxTexture).texture != (main_box as StyleBoxTexture).texture,
		"[16/Override] Phase-2 override_path swaps panel texture cleanly without touching base kit"
	)

	var test_btn: Button = Button.new()
	MenuStyleHelper.apply_item_style(test_btn, MenuStyleHelper.ItemState.FOCUSED, null, reg)
	_assert(test_btn.get_theme_color("font_color").to_html(false).to_upper() == "100F0F", "[16/MenuStyle] FOCUSED state uses inverted dark #100F0F text on gold ribbon")
	MenuStyleHelper.apply_item_style(test_btn, MenuStyleHelper.ItemState.DISABLED, fb_kit, reg)
	_assert(test_btn.get_theme_color("font_disabled_color").to_html(false).to_upper() == "575653", "[16/MenuStyle] DISABLED state uses #575653 muted text")
	test_btn.free()

	# 6. StatPipPanel: 16x16 스프라이트 모드 및 ColorRect 폴백 모드 모두 검증
	var db_pip: DataDB = DataDB.new()
	db_pip.load_all()
	var pip_ch: CharacterData = _make_test_char("pip_tester", "핍테스터", 40)
	pip_ch.stats["str"] = 12
	var pip_script: Script = load("res://scripts/ui/stat_pip_panel.gd") as Script
	var pip_panel: Control = pip_script.new() as Control
	root.add_child(pip_panel)
	pip_panel.setup(reg, null)
	pip_panel.set_job_change_preview(pip_ch, {"str": 15}, db_pip)
	var str_pips: Array = pip_panel.get_row_pip_nodes("str")
	var first_pip_slot: Dictionary = str_pips[0] as Dictionary if not str_pips.is_empty() else {}
	var first_tex: TextureRect = first_pip_slot.get("tex_rect", null) as TextureRect
	var first_fb: ColorRect = first_pip_slot.get("fallback_rect", null) as ColorRect
	_assert(
		str_pips.size() == 20 and first_tex != null and first_tex.visible and first_tex.texture != null and first_fb != null and not first_fb.visible,
		"[16/StatPip] StatPipPanel binds 20 TextureRect sprite pips when PNGs present"
	)
	_assert(String(pip_panel.get_pip_string("str")).contains("▲▲▲"), "[16/StatPip] StatPipPanel preserves job_change get_pip_string() summary contract")
	pip_panel.set_growth_preview(pip_ch, {"str": 2}, 0, db_pip)
	_assert(String(pip_panel.get_pip_string("str")).contains("◆◆"), "[16/StatPip] StatPipPanel preserves growth_preview get_pip_string() summary contract")
	pip_panel.setup(reg, fb_kit)
	pip_panel.set_job_change_preview(pip_ch, {"str": 15}, db_pip)
	var fb_pips: Array = pip_panel.get_row_pip_nodes("str")
	var fb_slot0: Dictionary = fb_pips[0] as Dictionary if not fb_pips.is_empty() else {}
	var fb_tex0: TextureRect = fb_slot0.get("tex_rect", null) as TextureRect
	var fb_rect0: ColorRect = fb_slot0.get("fallback_rect", null) as ColorRect
	_assert(
		fb_pips.size() == 20 and fb_tex0 != null and not fb_tex0.visible and fb_rect0 != null and fb_rect0.visible,
		"[16/StatPip] StatPipPanel degrades to 20 Flexoki Dark ColorRect pips when PNGs absent"
	)
	pip_panel.queue_free()
	await process_frame

	# 7. main.tscn 실전 공용 컴포넌트 바인딩 & SPEC-15/09.6.1 불변 조건 검증
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed != null:
		var main: Node = main_packed.instantiate()
		root.add_child(main)
		await process_frame
		await process_frame

		var combat_ui: Control = main.get_node("DebugHUD/CombatUI") as Control
		var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
		var automap_ui: Control = main.get_node("DebugHUD/AutoMapUI") as Control
		var dialog_ui: CanvasLayer = main.get_node("DialogUI") as CanvasLayer

		# SPEC-16.1 Galleria-style PartyBarUI geometry + overlay frames + zero character name + @export rects + dead dim + fallback
		var p_bar: Control = combat_ui.get_party_bar_ui() as Control
		var pm_spec16: PartyManager = main.get_node("PartyManager") as PartyManager
		_assert(
			is_equal_approx(p_bar.custom_minimum_size.x, 1240.0) and is_equal_approx(p_bar.custom_minimum_size.y, 124.0),
			"[16.1/PartyBar] Preserves 1240x124 fixed container size"
		)
		var slot0_ctrl: Control = p_bar.get_slot_control(0)
		var slot0_frame: Panel = p_bar.get_slot_frame(0)
		_assert(
			slot0_ctrl != null and is_equal_approx(slot0_ctrl.custom_minimum_size.x, 188.0) and is_equal_approx(slot0_ctrl.custom_minimum_size.y, 124.0)
			and slot0_frame != null and is_equal_approx(slot0_frame.size.x, 188.0) and is_equal_approx(slot0_frame.size.y, 124.0),
			"[16.1/PartyBar] Galleria 188x124 fixed slot geometry & SPEC-15 get_slot_control()/get_slot_frame()"
		)
		p_bar.refresh_slots(pm_spec16.get_slots(), -1)
		var cards: Array = p_bar.get_slot_cards()
		var c0: Dictionary = cards[0] as Dictionary
		var mask_c0: TextureRect = c0.get("portrait_mask", null) as TextureRect
		var frame_ov0: TextureRect = c0.get("frame_overlay", null) as TextureRect
		var hp_val0: Label = c0.get("hp_value_label", null) as Label
		var hp_prog0: TextureProgressBar = c0.get("hp_tex_bar", null) as TextureProgressBar
		var face_tex0: TextureRect = c0.get("face_tex", null) as TextureRect
		var ch0: CharacterData = pm_spec16.get_member_at(0)
		_assert(
			mask_c0 != null and mask_c0.clip_children == CanvasItem.CLIP_CHILDREN_ONLY
			and mask_c0.size == Vector2(188.0, 124.0),
			"[16.1/PartyBar] Full-bleed 188x124 chamfered PortraitMask uses CLIP_CHILDREN_ONLY"
		)
		var normal_frame_tex: Texture2D = frame_ov0.texture if frame_ov0 != null else null
		_assert(
			frame_ov0 != null and frame_ov0.visible and normal_frame_tex != null
			and normal_frame_tex.resource_path.ends_with("party_card_frame.png"),
			"[16.1/PartyBar] Unfocused card binds party_card_frame.png overlay on top of portrait"
		)
		p_bar.set_focused_slot(0)
		var focus_frame_tex: Texture2D = frame_ov0.texture if frame_ov0 != null else null
		_assert(
			focus_frame_tex != null and focus_frame_tex.resource_path.ends_with("party_card_frame_focus.png"),
			"[16.1/PartyBar] Focused card switches overlay to party_card_frame_focus.png"
		)
		p_bar.set_focused_slot(-1)
		_assert(
			hp_prog0 != null and hp_prog0.visible and hp_prog0.size == Vector2(172.0, 8.0)
			and hp_prog0.texture_under != null and hp_prog0.texture_progress != null and hp_prog0.get_child_count() == 0,
			"[16.1/PartyBar] 172x8 text-free TextureProgressBar binds track & fill PNGs"
		)
		_assert(
			not c0.has("name_label") and hp_val0 != null and ch0 != null
			and hp_val0.text == str(ch0.chp) and p_bar.get_slot_visible_text(0) == str(ch0.chp)
			and not p_bar.get_slot_visible_text(0).contains(ch0.display_name),
			"[16.1/PartyBar] Character name completely removed; displays current HP number only"
		)

		# @export tuning rect verification (portrait_rect & hp_bar_rect)
		var orig_portrait_rect: Rect2 = p_bar.portrait_rect
		var orig_hp_rect: Rect2 = p_bar.hp_bar_rect
		p_bar.portrait_rect = Rect2(2.0, 2.0, 184.0, 120.0)
		p_bar.hp_bar_rect = Rect2(10.0, 110.0, 168.0, 8.0)
		_assert(
			mask_c0.position == Vector2(2.0, 2.0) and mask_c0.size == Vector2(184.0, 120.0)
			and hp_prog0.position == Vector2(10.0, 110.0) and hp_prog0.size == Vector2(168.0, 8.0),
			"[16.1/PartyBar] @export portrait_rect & hp_bar_rect dynamically update slot placement"
		)
		p_bar.portrait_rect = orig_portrait_rect
		p_bar.hp_bar_rect = orig_hp_rect

		# Dead state modulation Color(0.34, 0.34, 0.33, 1.0) + HP 0 in #D14D41
		if ch0 != null:
			var saved_chp: int = ch0.chp
			ch0.chp = 0
			p_bar.refresh_slots(pm_spec16.get_slots(), -1)
			_assert(
				face_tex0 != null and face_tex0.modulate.is_equal_approx(Color(0.34, 0.34, 0.33, 1.0))
				and hp_val0.text == "0" and is_zero_approx(hp_prog0.value)
				and hp_val0.get_theme_color("font_color").to_html(false).to_upper() == "D14D41",
				"[16.1/PartyBar] Dead slot dims portrait to (0.34,0.34,0.33,1), sets HP bar to 0 & label to #D14D41"
			)
			ch0.chp = saved_chp
			p_bar.refresh_slots(pm_spec16.get_slots(), -1)

		# Fallback rendering when PNGs are absent
		p_bar.set_style_kit(fb_kit)
		var fb_scrim0: ColorRect = c0.get("fallback_scrim", null) as ColorRect
		var fb_border0: Panel = c0.get("fallback_border", null) as Panel
		var fb_hp0: ProgressBar = c0.get("hp_fallback_bar", null) as ProgressBar
		_assert(
			not frame_ov0.visible and fb_scrim0 != null and fb_scrim0.visible
			and fb_border0 != null and fb_border0.visible and fb_hp0 != null and fb_hp0.visible,
			"[16.1/PartyBar] Degrades cleanly to Flexoki Dark fallback scrim, border & ProgressBar when PNGs absent"
		)
		p_bar.set_style_kit(null)

		# CombatUI BattleLog 460px panel + TILE 9-slice
		var log_panel: PanelContainer = combat_ui.get_battle_log_panel()
		_assert(log_panel != null and is_equal_approx(log_panel.size.x, 460.0), "[16/CombatUI] BattleLog panel preserves 460px width")
		var log_style: StyleBox = log_panel.get_theme_stylebox("panel")
		_assert(
			log_style is StyleBoxTexture and (log_style as StyleBoxTexture).axis_stretch_horizontal == StyleBoxTexture.AXIS_STRETCH_MODE_TILE,
			"[16/CombatUI] BattleLog panel uses tiled panel_box StyleBoxTexture"
		)

		# AutoMapUI bezel & DialogUI layer=50 invariant
		var map_bezel: Panel = automap_ui.get_bezel_panel() as Panel
		_assert(map_bezel != null and map_bezel.get_theme_stylebox("panel") is StyleBoxTexture, "[16/AutoMap] AutoMapUI outer bezel binds UIStyleKit panel_box")
		_assert(dialog_ui.layer == 50, "[16/DialogUI] DialogUI preserves CanvasLayer layer == 50")
		_assert(town_ui.get_party_bar_ui() != null, "[16/TownUI] TownUI binds shared PartyBarUI cleanly")

		main.queue_free()
		await process_frame


## 63. SPEC-16 전투 커맨드 5종 정리 · 스킬 서브메뉴 조건 노출 · InputMap 리바인드 · 페이즈 입력 가드 · 단축키 힌트 검증
func test_spec16_combat_commands_and_input_guards() -> void:
	print("-- test_spec16_combat_commands_and_input_guards --")

	var prev_locale: String = TranslationServer.get_locale()
	TranslationServer.set_locale("ko")

	# 1. CombatInputActions 기본 등록, ui_accept 비결합, 리바인드 & 복원 검증
	CombatInputActions.reset_default_actions()
	_assert(InputMap.has_action(CombatInputActions.ACTION_CANCEL), "[16/Input] InputMap registers combat_cancel")
	_assert(InputMap.has_action(CombatInputActions.ACTION_REPEAT), "[16/Input] InputMap registers combat_repeat")
	_assert(InputMap.has_action(CombatInputActions.ACTION_AUTO_ATTACK), "[16/Input] InputMap registers combat_auto_attack")
	_assert(CombatInputActions.get_action_key_label(CombatInputActions.ACTION_CANCEL) == "Space", "[16/Input] combat_cancel defaults to Space")
	_assert(CombatInputActions.get_action_key_label(CombatInputActions.ACTION_REPEAT) == "R", "[16/Input] combat_repeat defaults to R")
	_assert(CombatInputActions.get_action_key_label(CombatInputActions.ACTION_AUTO_ATTACK) == "T", "[16/Input] combat_auto_attack defaults to T")

	var ui_accept_has_space: bool = false
	for ev: InputEvent in InputMap.action_get_events("ui_accept"):
		if ev is InputEventKey:
			var kev: InputEventKey = ev as InputEventKey
			if kev.physical_keycode == KEY_SPACE or kev.keycode == KEY_SPACE:
				ui_accept_has_space = true
	_assert(not ui_accept_has_space, "[16/Input] ui_accept does not bind KEY_SPACE (decoupled from combat_cancel)")

	CombatInputActions.rebind_action_key(CombatInputActions.ACTION_REPEAT, KEY_F)
	_assert(CombatInputActions.get_action_key_label(CombatInputActions.ACTION_REPEAT) == "F", "[16/Input] rebind_action_key dynamically updates key label to F")
	_assert(CombatInputActions.format_shortcut_hint_plain().contains("[F]"), "[16/Input] Shortcut hint reflects rebound key [F] dynamically")
	CombatInputActions.reset_default_actions()

	# 2. CombatUI 실전 커맨드 목록 · 스킬 서브메뉴 · 힌트 스트립 · 입력 가드 매트릭스 검증
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed != null:
		var main: Node = main_packed.instantiate()
		root.add_child(main)
		await process_frame
		await process_frame

		var game_state: Node = main.get_node("GameState")
		var combat_mgr: Node = main.get_node("CombatManager")
		var combat_ui: Control = main.get_node("DebugHUD/CombatUI") as Control
		var dialog_ui: CanvasLayer = main.get_node("DialogUI") as CanvasLayer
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

		# 적 HP를 충분히 올려 다라운드 입력 가드 검증 중 전투가 조기 종료되지 않게 보장
		for e_inst: Variant in combat_mgr.enemies:
			e_inst.mhp = 999
			e_inst.chp = 999
		for eu: CombatUnit in combat_mgr.combat_engine.enemy_units:
			eu.mhp = 999
			eu.hp = 999

		# 최상위 커맨드 6종(공격 / 스킬 / 스펠 / 아이템 / 방어 / 도주) 정확성 및 금지 항목 배제 검증
		var btns: Array = combat_ui.get_command_buttons()
		_assert(btns.size() == 6, "[16/Cmd] Top-level combat menu has strictly 6 commands (got=%d)" % btns.size())
		var expected_labels: Array[String] = ["공격", "스킬", "스펠", "아이템", "방어", "도주"]
		var all_order_ok: bool = btns.size() == 6
		var has_forbidden: bool = false
		var forbidden_words: Array[String] = ["취소", "숨기", "기습", "훔치기", "리피트", "자동 공격"]
		for i: int in range(btns.size()):
			var raw_txt: String = (btns[i] as Button).text.replace("▶ ", "").strip_edges()
			if i < expected_labels.size() and raw_txt != expected_labels[i]:
				all_order_ok = false
			for fw: String in forbidden_words:
				if raw_txt.contains(fw):
					has_forbidden = true
		_assert(all_order_ok, "[16/Cmd] Exact top-level order is 공격 / 스킬 / 스펠 / 아이템 / 방어 / 도주")
		_assert(not has_forbidden, "[16/Cmd] Cancel/Hide/Steal/Repeat/Auto-Attack never appear in top-level command list")

		# 독립 비활성 검증 (1) 0 스킬 & 0 스펠 -> [스킬]/[스펠] 모두 비활성
		_assert((btns[1] as Button).disabled and (btns[2] as Button).disabled, "[16/SkillSpellGate] 0 skills & 0 spells -> both Skill and Spell disabled")
		_assert(combat_mgr.get_skill_submenu_entries_for_slot(0).is_empty(), "[16/SkillGate] Non-thief actor sees neither Hide nor Steal in skill submenu")
		_assert(combat_mgr.get_spell_submenu_entries_for_slot(0).is_empty(), "[16/SpellGate] Non-caster actor sees empty spell submenu")
		# 독립 비활성 검증 (2) 0 스킬 & 1+ 스펠(기본 파티 마법사/승려 슬롯) -> 스킬 비활성, 스펠 활성
		var caster_slot_found: bool = false
		for s_chk: int in range(PartyManager.MAX_PARTY_SIZE):
			if not combat_mgr.has_usable_skill_for_slot(s_chk) and combat_mgr.has_usable_spell_for_slot(s_chk):
				caster_slot_found = true
				break
		_assert(caster_slot_found, "[16/SkillSpellGate] Default caster slot independently has Skill disabled (0) and Spell enabled (>=1)")

		# 동적 힌트 바 표시 검증 (COMMAND에서만 표시, 리바인드 자동 반영)
		_assert(combat_ui.is_shortcut_hint_visible(), "[16/Hint] Shortcut hint strip is visible during INPUT_PHASE COMMAND")
		var hint_ko: String = combat_ui.get_shortcut_hint_text()
		_assert(hint_ko.contains("[R]") and hint_ko.contains("[T]") and hint_ko.contains("[Space]"), "[16/Hint] Hint strip shows [R], [T], [Space] (got: %s)" % hint_ko)
		CombatInputActions.rebind_action_key(CombatInputActions.ACTION_AUTO_ATTACK, KEY_G)
		combat_ui._refresh_shortcut_hint()
		_assert(combat_ui.get_shortcut_hint_text().contains("[G]"), "[16/Hint] Hint strip updates dynamically when combat_auto_attack rebound to G")
		CombatInputActions.reset_default_actions()
		combat_ui._refresh_shortcut_hint()

		# 1라운드 자동 공격 실행하여 repeat 히스토리 생성
		combat_mgr.submit_auto_attack_commands()
		await process_frame
		await process_frame
		_assert(combat_mgr.has_repeat_commands(), "[16/Guard] Repeat history populated for input guard tests")
		_assert(combat_mgr.phase == 2, "[16/Guard] Returned to INPUT_PHASE for round 2")

		# 독립 비활성 검증 (3) 1+ 스킬 & 0 스펠 -> [스킬] 활성, [스펠] 비활성
		var u0: CombatUnit = combat_mgr.get_combat_unit_for_slot(0)
		u0.skill_ids.append("skill_shadow_craft")
		combat_ui._refresh_command_buttons()
		_assert(not (btns[1] as Button).disabled and (btns[2] as Button).disabled, "[16/SkillSpellGate] >=1 skill & 0 spells -> Skill enabled, Spell remains disabled")

		combat_ui._input(_make_key_event(KEY_S)) # cursor -> Skill
		combat_ui._input(_make_key_event(KEY_ENTER)) # enter SKILL_SELECT
		_assert(combat_ui._input_sub_mode == 1, "[16/Guard] Entered SKILL_SELECT submenu")
		_assert(not combat_ui.is_shortcut_hint_visible(), "[16/Hint] Shortcut hint strip hidden in SKILL_SELECT")
		var round_before_sub: int = combat_mgr.round_number
		combat_ui._input(_make_key_event(KEY_R))
		combat_ui._input(_make_key_event(KEY_T))
		await process_frame
		_assert(
			combat_mgr.phase == 2
			and combat_mgr.round_number == round_before_sub
			and combat_ui._input_sub_mode == 1,
			"[16/Guard] R (repeat) and T (auto_attack) strictly ignored inside SKILL_SELECT"
		)
		combat_ui._input(_make_key_event(KEY_SPACE)) # back to COMMAND
		_assert(combat_ui._input_sub_mode == 0, "[16/Cancel] Space steps back from SKILL_SELECT to COMMAND")

		# 슬롯 0에 전투 주문 부여 -> SKILL_SELECT에는 주문 미혼입, SPELL_SELECT(5)에는 주문만 표시 및 R/T 차단 검증
		var pm_g: Node = main.get_node("PartyManager")
		var ch0_g: CharacterData = pm_g.get_member_at(0)
		ch0_g.learn_spell("spell_fire_bolt")
		ch0_g.set_spell_slot("school_a", 1, 2, 2)
		combat_ui._refresh_command_buttons()
		_assert(not (btns[1] as Button).disabled and not (btns[2] as Button).disabled, "[16/SPEC-12] Actor with both skills and spells has both Skill and Spell enabled independently")
		var sk_only_has_spell: bool = false
		for sk_e: Dictionary in combat_mgr.get_skill_submenu_entries_for_slot(0):
			if String(sk_e.get("kind", "")) == "spell":
				sk_only_has_spell = true
		_assert(not sk_only_has_spell, "[16/SPEC-12] Skill submenu strictly excludes spells")

		combat_ui._input(_make_key_event(KEY_S)) # cursor -> Skill (1)
		combat_ui._input(_make_key_event(KEY_S)) # cursor -> Spell (2)
		combat_ui._input(_make_key_event(KEY_ENTER)) # enter SPELL_SELECT (5)
		_assert(combat_ui._input_sub_mode == 5, "[16/SPEC-12] Entered SPELL_SELECT submenu (mode 5)")
		_assert(not combat_ui.is_shortcut_hint_visible(), "[16/Hint] Shortcut hint strip hidden in SPELL_SELECT")
		var sp_only_non_spell: bool = false
		for sp_e: Dictionary in combat_ui.get_skill_entries():
			if String(sp_e.get("kind", "")) != "spell":
				sp_only_non_spell = true
		_assert(not sp_only_non_spell and not combat_ui.get_skill_entries().is_empty(), "[16/SPEC-12] SPELL_SELECT strictly shows only spells")
		combat_ui._input(_make_key_event(KEY_R))
		combat_ui._input(_make_key_event(KEY_T))
		await process_frame
		_assert(
			combat_mgr.phase == 2
			and combat_mgr.round_number == round_before_sub
			and combat_ui._input_sub_mode == 5,
			"[16/Guard] R (repeat) and T (auto_attack) strictly ignored inside SPELL_SELECT"
		)
		combat_ui._input(_make_key_event(KEY_SPACE)) # back to COMMAND
		_assert(combat_ui._input_sub_mode == 0, "[16/Cancel] Space steps back from SPELL_SELECT to COMMAND")

		# ENEMY_TARGETING 진입 후 R/T 차단 & 힌트 숨김 검증
		combat_ui._input(_make_key_event(KEY_ENTER)) # Attack -> ENEMY_TARGETING
		_assert(combat_ui._input_sub_mode == 2, "[16/Guard] Entered ENEMY_TARGETING")
		_assert(not combat_ui.is_shortcut_hint_visible(), "[16/Hint] Shortcut hint strip hidden in ENEMY_TARGETING")
		combat_ui._input(_make_key_event(KEY_R))
		combat_ui._input(_make_key_event(KEY_T))
		await process_frame
		_assert(
			combat_mgr.phase == 2
			and combat_mgr.round_number == round_before_sub
			and combat_ui._input_sub_mode == 2,
			"[16/Guard] R and T strictly ignored inside ENEMY_TARGETING"
		)
		combat_ui._input(_make_key_event(KEY_SPACE)) # back to COMMAND
		_assert(combat_ui._input_sub_mode == 0, "[16/Cancel] Space steps back from ENEMY_TARGETING to COMMAND")

		# is_transitioning == true 가드 검증
		game_state.set_transitioning(true)
		combat_ui._input(_make_key_event(KEY_R))
		combat_ui._input(_make_key_event(KEY_T))
		await process_frame
		_assert(
			combat_mgr.phase == 2 and combat_mgr.round_number == round_before_sub,
			"[16/Guard] R and T strictly ignored while GameState.is_transitioning == true"
		)
		game_state.set_transitioning(false)

		# DialogUI 오픈 중 가드 검증
		dialog_ui._set_open(true)
		combat_ui._input(_make_key_event(KEY_R))
		combat_ui._input(_make_key_event(KEY_T))
		await process_frame
		_assert(
			combat_mgr.phase == 2 and combat_mgr.round_number == round_before_sub,
			"[16/Guard] R and T strictly ignored while DialogUI overlay is open"
		)
		dialog_ui._set_open(false)

		# ModalPopup 오픈 중 가드 검증
		var town_ui_g: Node = main.get_node("DebugHUD/TownUI")
		var modal_g: Node = town_ui_g.get_modal_popup() if town_ui_g.has_method("get_modal_popup") else null
		if modal_g != null:
			modal_g.show_notice("Guard Test")
			combat_ui._input(_make_key_event(KEY_R))
			combat_ui._input(_make_key_event(KEY_T))
			await process_frame
			_assert(
				combat_mgr.phase == 2 and combat_mgr.round_number == round_before_sub,
				"[16/Guard] R and T strictly ignored while ModalPopup overlay is open"
			)
			modal_g.close_popup()

		# COMMAND에서 actor 0 -> actor 1 진행 후 Space(combat_cancel)로 actor 0 복귀 검증
		var first_actor: int = combat_mgr.get_current_input_member_index()
		combat_mgr.submit_command(2) # ActionType.DEFEND
		var second_actor: int = combat_mgr.get_current_input_member_index()
		_assert(second_actor != first_actor and second_actor >= 0, "[16/Cancel] Advanced to next alive actor")
		combat_ui._input(_make_key_event(KEY_SPACE))
		_assert(combat_mgr.get_current_input_member_index() == first_actor, "[16/Cancel] Space in COMMAND re-inputs previous alive ally")

		# 정상 COMMAND 상태에서 R (combat_repeat) 및 T (combat_auto_attack) 실행 검증
		var r_before_repeat: int = combat_mgr.round_number
		combat_ui._input(_make_key_event(KEY_R))
		await process_frame
		await process_frame
		_assert(combat_mgr.round_number == r_before_repeat + 1, "[16/Input] R (combat_repeat) fires cleanly in INPUT_PHASE COMMAND")

		var r_before_auto: int = combat_mgr.round_number
		combat_ui._input(_make_key_event(KEY_T))
		await process_frame
		await process_frame
		_assert(combat_mgr.round_number == r_before_auto + 1, "[16/Input] T (combat_auto_attack) fires cleanly in INPUT_PHASE COMMAND")

		# 전투 정리 (도주)
		for _i: int in range(6):
			if combat_mgr.phase == 2:
				combat_mgr.submit_command(3) # ActionType.FLEE
		await process_frame
		dtc.enabled = true
		ctd.enabled = true
		main.queue_free()
		await process_frame

	TranslationServer.set_locale(prev_locale)


## 64. SPEC-16.1 / SPEC-06 4.4 CombatLogFormatter 순차 멀티라인(format_lines/format_colored_lines) 및 실전 클리어·순차 출력 검증
func test_spec16_combat_log_formatter_and_live_logs() -> void:
	print("-- test_spec16_combat_log_formatter_and_live_logs --")

	var prev_locale: String = TranslationServer.get_locale()

	var loc_mgr: Node = root.get_node_or_null("LocalizationManager")
	var loc_tr: Callable = Callable(loc_mgr, "t") if loc_mgr != null else Callable()

	# 1. SPEC-16.1 Section 4.2 Concrete Multi-Line Examples + 15 Outcome Types (ko)
	TranslationServer.set_locale("ko")
	var ko_tr: Callable = loc_tr

	var e1_ko: Dictionary = {
		"actor_name": "고블린 B", "action_name": "공격", "has_hit_roll": true, "hit_count": 1,
		"outcomes": [{"type": "damage", "amount": 8}], "died_targets": [],
	}
	_assert(CombatLogFormatter.format_lines(e1_ko, ko_tr) == ["고블린 B", "공격", "1 HIT", "8"], "[16.1/Log/ko] Physical Hit alive lines")
	_assert(CombatLogFormatter.format_entry(e1_ko, ko_tr) == "고블린 B\n공격\n1 HIT\n8", "[16.1/Log/ko] format_entry joins lines with \\n")

	var e2_ko: Dictionary = {
		"actor_name": "전사1", "action_name": "연속 베기", "has_hit_roll": true, "hit_count": 3,
		"outcomes": [{"type": "damage", "amount": 142}], "died_targets": ["고블린 B"],
	}
	_assert(CombatLogFormatter.format_lines(e2_ko, ko_tr) == ["전사1", "연속 베기", "3 HIT", "142", "고블린 B 사망"], "[16.1/Log/ko] Multi-Hit + Kill 5 lines")
	var e2_colors: Array[Dictionary] = CombatLogFormatter.format_colored_lines(e2_ko, ko_tr)
	_assert(
		e2_colors.size() == 5
		and (e2_colors[0]["color"] as Color).to_html(false).to_upper() == "CECDC3"
		and (e2_colors[2]["color"] as Color).to_html(false).to_upper() == "DA702C"
		and (e2_colors[4]["color"] as Color).to_html(false).to_upper() == "D14D41",
		"[16.1/Log/Color] Flexoki Dark colors: default #CECDC3, HIT #DA702C, death #D14D41"
	)

	_assert(
		CombatLogFormatter.format_lines({"actor_name": "도적", "action_name": "공격", "has_hit_roll": true, "hit_count": 0, "outcomes": [{"type": "miss"}], "died_targets": []}, ko_tr)
		== ["도적", "공격", "0 HIT", "MISS"],
		"[16.1/Log/ko] Physical Miss 4 lines"
	)

	var e4_ko: Dictionary = {
		"actor_name": "승려", "action_name": "치유의 빛", "has_hit_roll": false,
		"outcomes": [{"type": "heal", "amount": 85}], "died_targets": [],
	}
	var s4_ko: Array[String] = CombatLogFormatter.format_lines(e4_ko, ko_tr)
	var e4_colors: Array[Dictionary] = CombatLogFormatter.format_colored_lines(e4_ko, ko_tr)
	_assert(
		s4_ko == ["승려", "치유의 빛", "HP +85"] and not "\n".join(PackedStringArray(s4_ko)).contains("HIT")
		and (e4_colors[2]["color"] as Color).to_html(false).to_upper() == "879A39",
		"[16.1/Log/ko] Heal omits HIT (3 lines) and colors heal #879A39"
	)

	_assert(
		CombatLogFormatter.format_lines({"actor_name": "성기사", "action_name": "철벽", "has_hit_roll": false, "outcomes": [{"type": "buff", "stat": "DEF", "applied": true}], "died_targets": []}, ko_tr)
		== ["성기사", "철벽", "DEF 상승"],
		"[16.1/Log/ko] Buff omits HIT (3 lines)"
	)
	_assert(
		CombatLogFormatter.format_lines({"actor_name": "마법사", "action_name": "독안개", "has_hit_roll": true, "hit_count": 1, "outcomes": [{"type": "damage", "amount": 48}, {"type": "status_applied", "status_name": "독"}], "died_targets": ["슬라임 A"]}, ko_tr)
		== ["마법사", "독안개", "1 HIT", "48, 독 부여", "슬라임 A 사망"],
		"[16.1/Log/ko] Damage + Status + Kill 5 lines"
	)
	_assert(
		CombatLogFormatter.format_lines({"actor_name": "고블린 A", "action_name": "마비의 시선", "has_hit_roll": false, "outcomes": [{"type": "status_resisted", "status_name": "마비"}], "died_targets": []}, ko_tr)
		== ["고블린 A", "마비의 시선", "마비 저항"],
		"[16.1/Log/ko] Status Resisted omits HIT (3 lines)"
	)
	_assert(
		CombatLogFormatter.format_lines({"actor_name": "불의 정령", "action_name": "화염구", "has_hit_roll": true, "hit_count": 1, "outcomes": [{"type": "damage", "amount": 64}], "died_targets": []}, ko_tr)
		== ["불의 정령", "화염구", "1 HIT", "64"],
		"[16.1/Log/ko] Summon Attack 4 lines"
	)
	_assert(
		CombatLogFormatter.format_lines({"actor_name": "전사2", "action_name": "회복 포션", "has_hit_roll": false, "outcomes": [{"type": "heal", "amount": 50}], "died_targets": []}, ko_tr)
		== ["전사2", "회복 포션", "HP +50"],
		"[16.1/Log/ko] Item Heal omits HIT (3 lines)"
	)
	_assert(
		CombatLogFormatter.format_lines({"actor_name": "전사1", "action_name": "방어", "has_hit_roll": false, "outcomes": [{"type": "defend"}], "died_targets": []}, ko_tr)
		== ["전사1", "방어", "방어 태세"],
		"[16.1/Log/ko] Defend omits HIT (3 lines)"
	)

	# 추가 outcome 타입 (ko): revive, debuff, no_effect, status_cured, instant_death, hide, steal, flee, multi-death
	_assert(
		CombatLogFormatter.format_lines({"actor_name": "승려", "action_name": "소생", "has_hit_roll": false, "outcomes": [{"type": "revive", "amount": 40}], "died_targets": []}, ko_tr)
		== ["승려", "소생", "부활 (HP +40)"],
		"[16.1/Log/ko] Revive 3 lines"
	)
	_assert(
		CombatLogFormatter.format_lines({"actor_name": "마법사", "action_name": "약화", "has_hit_roll": false, "outcomes": [{"type": "debuff", "stat": "ATK", "applied": true}], "died_targets": []}, ko_tr)
		== ["마법사", "약화", "ATK 감소"],
		"[16.1/Log/ko] Debuff 3 lines"
	)
	_assert(
		CombatLogFormatter.format_lines({"actor_name": "마법사", "action_name": "약화", "has_hit_roll": false, "outcomes": [{"type": "buff", "stat": "AC", "applied": false}], "died_targets": []}, ko_tr)
		== ["마법사", "약화", "효과 없음"],
		"[16.1/Log/ko] Unapplied buff -> No Effect"
	)
	_assert(
		CombatLogFormatter.format_lines({"actor_name": "승려", "action_name": "정화", "has_hit_roll": false, "outcomes": [{"type": "status_cured", "status_name": "독"}], "died_targets": []}, ko_tr)
		== ["승려", "정화", "독 해제"],
		"[16.1/Log/ko] Status Cured 3 lines"
	)
	_assert(
		CombatLogFormatter.format_lines({"actor_name": "닌자", "action_name": "암살", "has_hit_roll": true, "hit_count": 1, "outcomes": [{"type": "instant_death"}], "died_targets": ["고블린 A", "고블린 B"]}, ko_tr)
		== ["닌자", "암살", "1 HIT", "즉사", "고블린 A, 고블린 B 사망"],
		"[16.1/Log/ko] Instant Death + Multi-Kill 5 lines"
	)
	_assert(
		CombatLogFormatter.format_lines({"actor_name": "도적", "action_name": "숨기", "has_hit_roll": false, "outcomes": [{"type": "hide", "success": true}], "died_targets": []}, ko_tr) == ["도적", "숨기", "은신 성공"]
		and CombatLogFormatter.format_lines({"actor_name": "도적", "action_name": "숨기", "has_hit_roll": false, "outcomes": [{"type": "hide", "success": false}], "died_targets": []}, ko_tr) == ["도적", "숨기", "은신 실패"],
		"[16.1/Log/ko] Hide ok/fail 3 lines"
	)
	_assert(
		CombatLogFormatter.format_lines({"actor_name": "도적", "action_name": "훔치기", "has_hit_roll": false, "outcomes": [{"type": "steal", "success": true, "item_name": "포션"}], "died_targets": []}, ko_tr) == ["도적", "훔치기", "훔치기 성공 (포션)"]
		and CombatLogFormatter.format_lines({"actor_name": "도적", "action_name": "훔치기", "has_hit_roll": false, "outcomes": [{"type": "steal", "success": false}], "died_targets": []}, ko_tr) == ["도적", "훔치기", "훔치기 실패"],
		"[16.1/Log/ko] Steal ok/fail 3 lines"
	)
	_assert(
		CombatLogFormatter.format_lines({"actor_name": "전사1", "action_name": "도주", "has_hit_roll": false, "outcomes": [{"type": "flee", "success": true}], "died_targets": []}, ko_tr) == ["전사1", "도주", "도주 성공"]
		and CombatLogFormatter.format_lines({"actor_name": "전사1", "action_name": "도주", "has_hit_roll": false, "outcomes": [{"type": "flee", "success": false}], "died_targets": []}, ko_tr) == ["전사1", "도주", "도주 실패"],
		"[16.1/Log/ko] Flee ok/fail 3 lines"
	)

	# 2. SPEC-16.1 Section 4.2 Concrete Multi-Line Examples (en)
	TranslationServer.set_locale("en")
	var en_tr: Callable = loc_tr

	_assert(CombatLogFormatter.format_lines({"actor_name": "Goblin B", "action_name": "Attack", "has_hit_roll": true, "hit_count": 1, "outcomes": [{"type": "damage", "amount": 8}], "died_targets": []}, en_tr) == ["Goblin B", "Attack", "1 HIT", "8"], "[16.1/Log/en] Physical Hit alive")
	_assert(CombatLogFormatter.format_lines({"actor_name": "Warrior1", "action_name": "Multi Slash", "has_hit_roll": true, "hit_count": 3, "outcomes": [{"type": "damage", "amount": 142}], "died_targets": ["Goblin B"]}, en_tr) == ["Warrior1", "Multi Slash", "3 HIT", "142", "Goblin B Defeated"], "[16.1/Log/en] Multi-Hit + Kill")
	_assert(CombatLogFormatter.format_lines({"actor_name": "Thief", "action_name": "Attack", "has_hit_roll": true, "hit_count": 0, "outcomes": [{"type": "miss"}], "died_targets": []}, en_tr) == ["Thief", "Attack", "0 HIT", "MISS"], "[16.1/Log/en] Physical Miss")
	_assert(CombatLogFormatter.format_lines({"actor_name": "Priest", "action_name": "Healing Light", "has_hit_roll": false, "outcomes": [{"type": "heal", "amount": 85}], "died_targets": []}, en_tr) == ["Priest", "Healing Light", "HP +85"], "[16.1/Log/en] Heal omits HIT")
	_assert(CombatLogFormatter.format_lines({"actor_name": "Paladin", "action_name": "Iron Wall", "has_hit_roll": false, "outcomes": [{"type": "buff", "stat": "DEF", "applied": true}], "died_targets": []}, en_tr) == ["Paladin", "Iron Wall", "DEF Up"], "[16.1/Log/en] Buff omits HIT")
	_assert(CombatLogFormatter.format_lines({"actor_name": "Mage", "action_name": "Poison Mist", "has_hit_roll": true, "hit_count": 1, "outcomes": [{"type": "damage", "amount": 48}, {"type": "status_applied", "status_name": "Poison"}], "died_targets": ["Slime A"]}, en_tr) == ["Mage", "Poison Mist", "1 HIT", "48, Poison Applied", "Slime A Defeated"], "[16.1/Log/en] Damage + Status + Kill")
	_assert(CombatLogFormatter.format_lines({"actor_name": "Goblin A", "action_name": "Paralyze Gaze", "has_hit_roll": false, "outcomes": [{"type": "status_resisted", "status_name": "Paralysis"}], "died_targets": []}, en_tr) == ["Goblin A", "Paralyze Gaze", "Paralysis Resisted"], "[16.1/Log/en] Status Resisted omits HIT")
	_assert(CombatLogFormatter.format_lines({"actor_name": "Fire Spirit", "action_name": "Fireball", "has_hit_roll": true, "hit_count": 1, "outcomes": [{"type": "damage", "amount": 64}], "died_targets": []}, en_tr) == ["Fire Spirit", "Fireball", "1 HIT", "64"], "[16.1/Log/en] Summon Attack")
	_assert(CombatLogFormatter.format_lines({"actor_name": "Warrior2", "action_name": "Healing Potion", "has_hit_roll": false, "outcomes": [{"type": "heal", "amount": 50}], "died_targets": []}, en_tr) == ["Warrior2", "Healing Potion", "HP +50"], "[16.1/Log/en] Item Heal omits HIT")
	_assert(CombatLogFormatter.format_lines({"actor_name": "Warrior1", "action_name": "Defend", "has_hit_roll": false, "outcomes": [{"type": "defend"}], "died_targets": []}, en_tr) == ["Warrior1", "Defend", "Guarding"], "[16.1/Log/en] Defend omits HIT")
	_assert(CombatLogFormatter.format_lines({"actor_name": "Thief", "action_name": "Steal", "has_hit_roll": false, "outcomes": [{"type": "steal", "success": true, "item_name": "Potion"}], "died_targets": []}, en_tr) == ["Thief", "Steal", "Stole Potion"], "[16.1/Log/en] Steal ok")
	_assert(CombatLogFormatter.format_lines({"actor_name": "Priest", "action_name": "Revive", "has_hit_roll": false, "outcomes": [{"type": "revive", "amount": 40}], "died_targets": []}, en_tr) == ["Priest", "Revive", "Revived (HP +40)"], "[16.1/Log/en] Revive")

	# 3. CombatEngine 순수 엔진 log_lines & log_text 검증 (회복, 버프, 방어, 소환수)
	TranslationServer.set_locale("ko")
	var db: DataDB = DataDB.new()
	db.load_all()
	var inv: PartyInventory = PartyInventory.new()
	var priest_ch: CharacterData = _make_test_char("log_priest", "성직자", 50)
	priest_ch.chp = 20
	priest_ch.learn_spell("spell_minor_heal")
	priest_ch.learn_spell("spell_iron_ward")
	priest_ch.set_spell_slot("school_b", 1, 5, 5)
	var eng: CombatEngine = CombatEngine.new()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42
	eng.start_combat([priest_ch], [["slime"]], db, inv, false, rng, 0.5)
	var pu: CombatUnit = eng.get_unit_by_id("log_priest")
	var heal_res: Dictionary = eng.cast_combat_spell_for_unit(pu, "spell_minor_heal", pu.unit_id)
	var heal_lines: Array = heal_res.get("log_lines", []) as Array
	_assert(
		heal_lines.size() == 3 and String(heal_lines[0]) == "성직자" and String(heal_lines[2]).begins_with("HP +")
		and not String(heal_res.get("log_text", "")).contains("HIT"),
		"[16.1/Engine] Heal spell log_lines outputs 3 lines without HIT (got: %s)" % str(heal_lines)
	)

	var buff_res: Dictionary = eng.cast_combat_spell_for_unit(pu, "spell_iron_ward", pu.unit_id)
	var buff_lines: Array = buff_res.get("log_lines", []) as Array
	_assert(
		buff_lines.size() == 3 and String(buff_lines[0]) == "성직자" and String(buff_lines[2]) == "AC 상승"
		and not String(buff_res.get("log_text", "")).contains("HIT"),
		"[16.1/Engine] Buff spell log_lines outputs 3 lines ending with AC 상승 without HIT (got: %s)" % str(buff_lines)
	)

	eng.queue_command("log_priest", {"action": "defend"})
	var def_round: Array[Dictionary] = eng.execute_round({eng.enemy_units[0].unit_id: {"action": "defend"}})
	var def_res: Dictionary = _find_actor_result(def_round, "log_priest")
	_assert(
		(def_res.get("log_lines", []) as Array) == ["성직자", "방어", "방어 태세"]
		and String(def_res.get("log_text", "")) == "성직자\n방어\n방어 태세",
		"[16.1/Engine] Defend produces 3-line log_lines & \\n-joined log_text (got: %s)" % str(def_res.get("log_lines", []))
	)

	var sum_u: CombatUnit = eng.summon_ally("slime", db)
	_assert(sum_u != null, "[16.1/Engine] Summoned ally for sequential log verification")
	if sum_u != null:
		eng.queue_command("log_priest", {"action": "defend"})
		eng.queue_command(sum_u.unit_id, {"action": "attack", "target_id": eng.enemy_units[0].unit_id, "hit_bonus": 80})
		var sum_round: Array[Dictionary] = eng.execute_round({eng.enemy_units[0].unit_id: {"action": "defend"}})
		var sum_res: Dictionary = _find_actor_result(sum_round, sum_u.unit_id)
		var sum_lines: Array = sum_res.get("log_lines", []) as Array
		_assert(
			sum_lines.size() >= 4 and String(sum_lines[0]) == sum_u.display_name and String(sum_lines[2]).ends_with(" HIT"),
			"[16.1/Engine] Summon action uses CombatLogFormatter.format_lines (got: %s)" % str(sum_lines)
		)

	# 4. CombatManager + CombatUI 실전 라운드: 행동자별 battle_log_cleared + 순차 battle_log_line 검증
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

		var live_blocks: Array = []
		var live_color_blocks: Array = []
		combat_mgr.battle_log_cleared.connect(func() -> void:
			live_blocks.append([])
			live_color_blocks.append([])
		)
		combat_mgr.battle_log_line.connect(func(txt: String, col: Color) -> void:
			if live_blocks.is_empty():
				live_blocks.append([])
				live_color_blocks.append([])
			(live_blocks[live_blocks.size() - 1] as Array).append(txt)
			(live_color_blocks[live_color_blocks.size() - 1] as Array).append(col)
		)

		combat_mgr.start_combat(["slime"])
		await process_frame
		await process_frame

		# 전원 방어 제출 -> 행동자마다 클리어 후 방어(3줄, HIT 없음) + 적 공격(4줄, HIT #DA702C)
		for _s: int in range(6):
			if combat_mgr.phase == 2:
				combat_mgr.submit_command(2) # ActionType.DEFEND
		await process_frame
		await process_frame

		var found_defend_block: bool = false
		var found_enemy_atk_block: bool = false
		var non_empty_blocks: int = 0
		for b_i: int in range(live_blocks.size()):
			var blk: Array = live_blocks[b_i] as Array
			var cblk: Array = live_color_blocks[b_i] as Array
			if blk.is_empty():
				continue
			non_empty_blocks += 1
			if blk.size() == 3 and String(blk[1]) == "방어" and String(blk[2]) == "방어 태세":
				found_defend_block = true
			if blk.size() >= 4 and String(blk[0]) == "슬라임" and String(blk[1]) == "공격" and String(blk[2]).ends_with(" HIT"):
				if (cblk[2] as Color).to_html(false).to_upper() == "DA702C":
					found_enemy_atk_block = true

		_assert(non_empty_blocks >= 2, "[16.1/LiveLog] Per-actor battle_log_cleared separates each actor into its own block (blocks=%d)" % non_empty_blocks)
		_assert(found_defend_block, "[16.1/LiveLog] Live Defend emits sequential [actor, '방어', '방어 태세'] without HIT (blocks=%s)" % str(live_blocks))
		_assert(found_enemy_atk_block, "[16.1/LiveLog] Live Enemy attack emits sequential 4 lines with #DA702C HIT color (blocks=%s)" % str(live_blocks))
		var ui_labels: Array = combat_ui.get_battle_log_line_labels()
		var last_non_empty: Array = []
		for b_raw: Variant in live_blocks:
			var b_arr: Array = b_raw as Array
			if not b_arr.is_empty():
				last_non_empty = b_arr
		_assert(
			ui_labels.size() == last_non_empty.size() and ui_labels.size() >= 3 and ui_labels.size() <= 5,
			"[16.1/CombatUI] BATTLE LOG clears previous actors and retains only current actor's sequential labels (%d vs %d)" % [ui_labels.size(), last_non_empty.size()]
		)

		# 적 HP를 1로 설정 후 확정 명중 공격 -> 5번째 사망 라인("슬라임 사망", #D14D41) 검증
		live_blocks.clear()
		live_color_blocks.clear()
		if not combat_mgr.enemies.is_empty():
			combat_mgr.enemies[0].chp = 1
		var u_kill: CombatUnit = combat_mgr.get_combat_unit_for_slot(0)
		if u_kill != null:
			u_kill.hit_bonus = 100
			u_kill.base_dmg_min = 20
			u_kill.base_dmg_max = 20
		combat_mgr.submit_auto_attack_commands()
		await process_frame
		await process_frame

		var found_kill_block: bool = false
		for b_i: int in range(live_blocks.size()):
			var blk: Array = live_blocks[b_i] as Array
			var cblk: Array = live_color_blocks[b_i] as Array
			if blk.size() == 5 and String(blk[2]).ends_with(" HIT") and String(blk[4]) == "슬라임 사망":
				if (cblk[2] as Color).to_html(false).to_upper() == "DA702C" and (cblk[4] as Color).to_html(false).to_upper() == "D14D41":
					found_kill_block = true
					break
		_assert(found_kill_block, "[16.1/LiveLog] Lethal attack emits 5th sequential line '슬라임 사망' in #D14D41 after #DA702C HIT (blocks=%s)" % str(live_blocks))

		dtc.enabled = true
		ctd.enabled = true
		main.queue_free()
		await process_frame

	TranslationServer.set_locale(prev_locale)


## 65. SPEC-17 StatusViewModel 순수 RefCounted 집계 검증 (4학파 1~7티어 스톡, 0% 뮤팅 메타, 16종족 필터링, 처치/사망/AGE/GP 배제)
func test_spec17_status_view_model_aggregation() -> void:
	print("-- test_spec17_status_view_model_aggregation --")
	var base_db: DataDB = DataDB.new()
	_assert(base_db.load_all() == OK, "[17/VM] Base DataDB loaded")

	# 1. null 캐릭터 안전 기본값 검증
	var empty_snap: Dictionary = StatusViewModel.build(null, base_db)
	var empty_id: Dictionary = empty_snap["identity"] as Dictionary
	_assert(
		String(empty_id["condition_key"]) == "UI_STATUS_COND_HEALTHY"
		and bool(empty_id["is_healthy"])
		and (empty_snap["stats"] as Array).size() == 6
		and (empty_snap["elements"] as Array).size() == 5
		and (empty_snap["statuses"] as Array).size() == 9
		and (empty_snap["race_multipliers"] as Array).size() == 16
		and StatusViewModel.get_active_race_multipliers(empty_snap).is_empty(),
		"[17/VM] Null character produces deterministic safe defaults (6 stats, 5 elements, 9 statuses, 16 normal races)"
	)
	_assert(
		not empty_id.has("kills") and not empty_id.has("deaths") and not empty_id.has("age") and not empty_id.has("gp")
		and not empty_snap.has("kills") and not empty_snap.has("deaths"),
		"[17/VM] Snapshot strictly omits kills, deaths, age, and personal gp fields"
	)

	# 2. 4학파 + 장비 스탯/속성/주·보조손 상태부여/16종족 특효·무효 + 스킬(ACTIVE/PASSIVE/REACTION, CLASS/EQUIP) 풀 집계 검증
	var custom_db: DataDB = DataDB.new()
	var custom_items: Array = base_db.get_all_items().duplicate(true)
	custom_items.append({
		"id": "spec17_holy_blade",
		"name_key": "ITEM_IRON_SWORD_NAME",
		"unidentified_name_key": "ITEM_UNID_SWORD_NAME",
		"desc_key": "ITEM_IRON_SWORD_DESC",
		"category": "equipment",
		"stackable": false,
		"slot_type": "main_hand",
		"is_two_handed": false,
		"is_cursed": false,
		"tags": ["weapon", "sword"],
		"equip_requirements": {},
		"combat_stats": {
			"ac_delta": -1,
			"dmg_min": 5,
			"dmg_max": 10,
			"hit_bonus": 2,
			"hits_add": 0,
			"weapon_range": "S",
			"stat_bonuses": {"str": 3, "luk": 2},
			"element_atk": {"fire": 25.0, "holy": 40.0},
			"element_def": {"dark": 20.0},
			"race_mult": {"undead": "○", "ghost": "nullify"},
			"status_resist": {"sleep": 15.0},
			"status_inflict": {"poison": 30.0},
			"special_inflict": {"behead": 5.0},
		},
		"granted_skill_ids": ["skill_iron_barrier"],
		"use_spell_id": "",
		"usable_in": [],
		"consume_on_use": false,
		"break_chance_pct": 0.0,
		"max_ap": 10,
	})
	custom_items.append({
		"id": "spec17_offhand_dagger",
		"name_key": "ITEM_SHORT_BLADE_NAME",
		"unidentified_name_key": "ITEM_UNID_DAGGER_NAME",
		"desc_key": "ITEM_SHORT_BLADE_DESC",
		"category": "equipment",
		"stackable": false,
		"slot_type": "sub_hand",
		"is_two_handed": false,
		"is_cursed": false,
		"tags": ["weapon", "dagger"],
		"equip_requirements": {},
		"combat_stats": {
			"ac_delta": -2,
			"dmg_min": 2,
			"dmg_max": 4,
			"hit_bonus": 1,
			"hits_add": 0,
			"weapon_range": "S",
			"element_atk": {},
			"element_def": {"water": 35.0},
			"race_mult": {},
			"status_resist": {},
			"status_inflict": {"sleep": 20.0},
			"special_inflict": {"drain": 10.0},
			"spell_resist": {"mage": 25.0},
		},
		"granted_skill_ids": ["skill_counter_stance"],
		"use_spell_id": "",
		"usable_in": [],
		"consume_on_use": false,
		"break_chance_pct": 0.0,
		"max_ap": 8,
	})
	var custom_classes: Array = base_db.get_all_classes().duplicate(true)
	custom_classes.append({
		"id": "spec17_test_cls",
		"name_key": "CLASS_CLASS_02_NAME",
		"tier_tag": "advanced",
		"req_stats": {},
		"allowed_alignments": ["all"],
		"allowed_genders": ["all"],
		"required_tags": [],
		"hp_weight": 1.0,
		"bp_per_level": 1,
		"attack_step_lv": 5,
		"exp_table_id": "table_a",
		"spell_schools": ["mage", "priest"],
		"spell_growth": {},
		"mastery_unlock_lv": 5,
		"base_skill_ids": ["skill_blood_slash", "skill_vital_regen", "skill_innocent_grace", "skill_beast_slayer"],
		"mastery_skill_ids": [],
	})
	custom_db.load_from_dicts({
		"alignments": base_db.get_all_alignments(),
		"genders": base_db.get_all_genders(),
		"skills": base_db.get_all_skills(),
		"spell_schools": [
			{"id": "alchemy", "name_key": "SCHOOL_A_NAME", "primary_stat": "int", "resist_key": "alchemy"},
			{"id": "mage", "name_key": "SCHOOL_A_NAME", "primary_stat": "int", "resist_key": "mage"},
			{"id": "priest", "name_key": "SCHOOL_B_NAME", "primary_stat": "pie", "resist_key": "priest"},
			{"id": "summon", "name_key": "SCHOOL_B_NAME", "primary_stat": "pie", "resist_key": "summon"},
		],
		"spells": [],
		"races": base_db.get_all_races(),
		"classes": custom_classes,
		"monsters_combat": base_db.get_all_monsters_combat(),
		"items": custom_items,
		"growth_weights": base_db.get_growth_weights(),
		"audio": base_db.get_audio_config(),
		"vfx": base_db.get_all_vfx(),
	})

	var ch: CharacterData = CharacterData.new()
	ch.id = "spec17_hero"
	ch.display_name = "세라핌"
	ch.race_id = "origin_02" # base_ac=9, spell_resist=10, status_resist_base_pct=10, status_recovery_pct=15
	ch.class_id = "spec17_test_cls"
	ch.alignment_id = "lawful"
	ch.gender_id = "female"
	ch.level = 12
	ch.exp = 4560
	ch.mhp = 100
	ch.chp = 60 # <= 80% so skill_vital_regen triggers (vit=14 -> +7 HP)
	ch.stats = {"str": 12, "int": 11, "pie": 10, "vit": 14, "agi": 10, "luc": 12}
	ch.set_spell_slot("mage", 1, 4, 4)
	ch.set_spell_slot("mage", 2, 3, 3)
	ch.set_spell_slot("mage", 3, 2, 2)
	ch.set_spell_slot("mage", 4, 1, 1)
	ch.set_spell_slot("priest", 1, 3, 2)

	var eq_sys: EquipmentSystem = EquipmentSystem.new()
	var sk_eng: SkillModifierEngine = SkillModifierEngine.new()
	var sp_sys: SpellSystem = SpellSystem.new()
	var inv: PartyInventory = PartyInventory.new()
	var inst_main: Dictionary = inv.add_item_instance("spec17_holy_blade", custom_db, 1, true)
	var inst_sub: Dictionary = inv.add_item_instance("spec17_offhand_dagger", custom_db, 1, true)
	eq_sys.equip_from_inventory(ch, inv, String(inst_main["instance_id"]), "main_hand", sk_eng, custom_db)
	eq_sys.equip_from_inventory(ch, inv, String(inst_sub["instance_id"]), "sub_hand", sk_eng, custom_db)

	var snap: Dictionary = StatusViewModel.build(ch, custom_db, eq_sys, sk_eng, sp_sys)
	var ident: Dictionary = snap["identity"] as Dictionary
	# base_ac(9) + main(-1) + sub(-2) + innocent_grace(-2) = 4
	_assert(
		String(ident["name"]) == "세라핌"
		and int(ident["level"]) == 12
		and int(ident["exp"]) == 4560
		and int(ident["hp"]) == 60
		and int(ident["max_hp"]) == 100
		and int(ident["ac"]) == 4
		and String(ident["race_key"]) == "RACE_ORIGIN_02_NAME"
		and String(ident["class_key"]) == "CLASS_CLASS_02_NAME"
		and String(ident["alignment_key"]) == "ALIGNMENT_LAWFUL_NAME"
		and String(ident["gender_key"]) == "GENDER_FEMALE_NAME"
		and String(ident["condition_key"]) == "UI_STATUS_COND_HEALTHY"
		and bool(ident["is_healthy"]),
		"[17/VM] Identity resolves full non-abbreviated keys, live AC(4), and Healthy condition"
	)
	_assert(
		not ident.has("kills") and not ident.has("deaths") and not ident.has("age") and not ident.has("gp"),
		"[17/VM] Populated identity has zero kills/deaths/age/gp fields"
	)

	# 6축 스탯 (기본 + 장비 보너스)
	var stats_by_id: Dictionary = {}
	for st: Variant in (snap["stats"] as Array):
		stats_by_id[String((st as Dictionary)["id"])] = st
	_assert(
		int((stats_by_id["str"] as Dictionary)["base"]) == 12
		and int((stats_by_id["str"] as Dictionary)["bonus"]) == 3
		and int((stats_by_id["str"] as Dictionary)["total"]) == 15
		and int((stats_by_id["luc"] as Dictionary)["bonus"]) == 2
		and String((stats_by_id["luc"] as Dictionary)["label_key"]) == "UI_STAT_LUK",
		"[17/VM] 6-axis stats aggregate base + equipment bonus (STR 12+3=15, LUK +2)"
	)

	# 4학파 1~7티어 스펠 스톡
	var stocks_by_id: Dictionary = {}
	for ss: Variant in (snap["spell_stocks"] as Array):
		stocks_by_id[String((ss as Dictionary)["school_id"])] = ss
	_assert((snap["spell_stocks"] as Array).size() == 4, "[17/VM] Spell stocks cover all 4 schools in spell_schools.json")
	_assert(
		StatusViewModel.format_spell_stock_tiers((stocks_by_id["mage"] as Dictionary)["tiers"] as Array) == "4 / 3 / 2 / 1 / 0 / 0 / 0"
		and bool((stocks_by_id["mage"] as Dictionary)["has_any"])
		and StatusViewModel.format_spell_stock_tiers((stocks_by_id["alchemy"] as Dictionary)["tiers"] as Array) == "0 / 0 / 0 / 0 / 0 / 0 / 0"
		and not bool((stocks_by_id["alchemy"] as Dictionary)["has_any"]),
		"[17/VM] 1-7 tier spell stocks format '4 / 3 / 2 / 1 / 0 / 0 / 0' and flag empty schools has_any=false"
	)

	# 보유 스킬 (CLASS vs EQUIP + ACTIVE/PASSIVE/REACTION)
	var skill_by_id: Dictionary = {}
	for sk: Variant in (snap["skills"] as Array):
		skill_by_id[String((sk as Dictionary)["id"])] = sk
	_assert(
		String((skill_by_id["skill_blood_slash"] as Dictionary)["type"]) == "ACTIVE"
		and String((skill_by_id["skill_blood_slash"] as Dictionary)["source"]) == "CLASS"
		and String((skill_by_id["skill_iron_barrier"] as Dictionary)["type"]) == "PASSIVE"
		and String((skill_by_id["skill_iron_barrier"] as Dictionary)["source"]) == "EQUIP"
		and String((skill_by_id["skill_counter_stance"] as Dictionary)["type"]) == "REACTION"
		and String((skill_by_id["skill_counter_stance"] as Dictionary)["source"]) == "EQUIP",
		"[17/VM] Skills classify ACTIVE/PASSIVE/REACTION and CLASS/EQUIP sources accurately"
	)

	# 자연 회복 지표 (15 + (14+12)*0.5 = 28.0%, turn_hp_regen = 14*0.5 = 7)
	var rec: Dictionary = snap["recovery"] as Dictionary
	_assert(
		is_equal_approx(float(rec["status_recovery_pct"]), 28.0) and int(rec["turn_hp_regen"]) == 7,
		"[17/VM] Natural recovery computes status_recovery_pct=28% and live turn_hp_regen=7"
	)

	# 5대 속성 + 0% 뮤팅 메타
	var elem_by_id: Dictionary = {}
	for el: Variant in (snap["elements"] as Array):
		elem_by_id[String((el as Dictionary)["id"])] = el
	_assert(
		is_equal_approx(float((elem_by_id["fire"] as Dictionary)["atk_pct"]), 25.0)
		and not bool((elem_by_id["fire"] as Dictionary)["atk_muted"])
		and bool((elem_by_id["fire"] as Dictionary)["def_muted"])
		and is_equal_approx(float((elem_by_id["water"] as Dictionary)["def_pct"]), 35.0)
		and is_equal_approx(float((elem_by_id["holy"] as Dictionary)["atk_pct"]), 40.0)
		and is_equal_approx(float((elem_by_id["dark"] as Dictionary)["def_pct"]), 20.0)
		and bool((elem_by_id["thunder"] as Dictionary)["atk_muted"])
		and bool((elem_by_id["thunder"] as Dictionary)["def_muted"]),
		"[17/VM] 5 elements aggregate ATK/DEF and expose exact 0% muting metadata"
	)

	# 학파 내성 (origin_02 base 10% + mage equip 25% = 35%)
	var sp_res_by_id: Dictionary = {}
	for sr: Variant in (snap["spell_resists"] as Array):
		sp_res_by_id[String((sr as Dictionary)["school_id"])] = sr
	_assert(
		is_equal_approx(float((sp_res_by_id["mage"] as Dictionary)["resist_pct"]), 35.0)
		and is_equal_approx(float((sp_res_by_id["priest"] as Dictionary)["resist_pct"]), 10.0)
		and not bool((sp_res_by_id["mage"] as Dictionary)["is_muted"]),
		"[17/VM] Spell school resistances aggregate race base + school-specific equipment bonuses"
	)

	# 9대 상태이상 (주/보 분리 + 저항 + 0% 뮤팅)
	var st_by_id: Dictionary = {}
	for srow: Variant in (snap["statuses"] as Array):
		st_by_id[String((srow as Dictionary)["id"])] = srow
	_assert(
		is_equal_approx(float((st_by_id["sleep"] as Dictionary)["main_pct"]), 0.0)
		and bool((st_by_id["sleep"] as Dictionary)["main_muted"])
		and is_equal_approx(float((st_by_id["sleep"] as Dictionary)["sub_pct"]), 20.0)
		and is_equal_approx(float((st_by_id["sleep"] as Dictionary)["resist_pct"]), 40.0)
		and is_equal_approx(float((st_by_id["poison"] as Dictionary)["main_pct"]), 30.0)
		and bool((st_by_id["poison"] as Dictionary)["sub_muted"])
		and is_equal_approx(float((st_by_id["behead"] as Dictionary)["main_pct"]), 5.0)
		and is_equal_approx(float((st_by_id["drain"] as Dictionary)["sub_pct"]), 10.0),
		"[17/VM] 9 status rows separate main/sub infliction, aggregate resistances, and expose 0% muting"
	)

	# 16종족 공격 배율 및 유효 필터링 (undead SLAYER 1.5, beast SLAYER 1.5 from skill_beast_slayer, ghost NULLIFY 0.0)
	var active_races: Array[Dictionary] = StatusViewModel.get_active_race_multipliers(snap)
	var race_by_id: Dictionary = {}
	for rm: Variant in (snap["race_multipliers"] as Array):
		race_by_id[String((rm as Dictionary)["id"])] = rm
	_assert(
		(snap["race_multipliers"] as Array).size() == 16
		and active_races.size() == 3
		and String((race_by_id["undead"] as Dictionary)["state"]) == "SLAYER"
		and is_equal_approx(float((race_by_id["undead"] as Dictionary)["mult"]), 1.5)
		and String((race_by_id["beast"] as Dictionary)["state"]) == "SLAYER"
		and is_equal_approx(float((race_by_id["beast"] as Dictionary)["mult"]), 1.5)
		and String((race_by_id["ghost"] as Dictionary)["state"]) == "NULLIFY"
		and is_equal_approx(float((race_by_id["ghost"] as Dictionary)["mult"]), 0.0)
		and String((race_by_id["dragon"] as Dictionary)["state"]) == "NORMAL"
		and bool((race_by_id["dragon"] as Dictionary)["is_muted"]),
		"[17/VM] 16-race multipliers resolve SLAYER(undead/beast 1.5), NULLIFY(ghost 0.0), and filter 3 active entries"
	)


## 66. SPEC-17 StatusPanelUI 2-페이지 렌더링·0% 뮤팅·8×2 종족 그리드·ko/en 0px 레이아웃 전환 검증
func test_spec17_status_panel_ui_pages_visuals_and_locale() -> void:
	print("-- test_spec17_status_panel_ui_pages_visuals_and_locale --")
	var loc: Node = root.get_node_or_null("LocalizationManager")
	var prev_loc: String = loc.current_locale if loc != null else "ko"
	if loc != null:
		loc.set_locale("ko")

	var panel: StatusPanelUI = StatusPanelUI.new()
	panel.position = StatusPanelUI.PANEL_POS
	root.add_child(panel)
	await process_frame

	var reg: AssetRegistry = AssetRegistry.new()
	panel.setup(reg)

	var snap: Dictionary = {
		"identity": {
			"name": "엘리시아",
			"level": 9,
			"exp": 1240,
			"hp": 25,
			"max_hp": 100,
			"ac": 3,
			"race_key": "RACE_ORIGIN_01_NAME",
			"class_key": "CLASS_CLASS_02_NAME",
			"alignment_key": "ALIGNMENT_LAWFUL_NAME",
			"gender_key": "GENDER_FEMALE_NAME",
			"condition_key": "UI_STATUS_COND_HEALTHY",
			"is_healthy": true,
		},
		"stats": [
			{"id": "str", "label_key": "UI_STAT_STR", "total": 14, "base": 11, "bonus": 3},
			{"id": "int", "label_key": "UI_STAT_INT", "total": 10, "base": 10, "bonus": 0},
			{"id": "pie", "label_key": "UI_STAT_PIE", "total": 12, "base": 12, "bonus": 0},
			{"id": "vit", "label_key": "UI_STAT_VIT", "total": 11, "base": 11, "bonus": 0},
			{"id": "agi", "label_key": "UI_STAT_AGI", "total": 9, "base": 9, "bonus": 0},
			{"id": "luc", "label_key": "UI_STAT_LUK", "total": 8, "base": 8, "bonus": 0},
		],
		"spell_stocks": [
			{"school_id": "mage", "name_key": "SCHOOL_A_NAME", "tiers": [4, 3, 2, 1, 0, 0, 0], "has_any": true},
			{"school_id": "priest", "name_key": "SCHOOL_B_NAME", "tiers": [0, 0, 0, 0, 0, 0, 0], "has_any": false},
		],
		"skills": [
			{"id": "skill_blood_slash", "name_key": "SKILL_BLOOD_SLASH_NAME", "type": "ACTIVE", "source": "CLASS"},
			{"id": "skill_counter_stance", "name_key": "SKILL_COUNTER_STANCE_NAME", "type": "REACTION", "source": "CLASS"},
			{"id": "skill_iron_barrier", "name_key": "SKILL_IRON_BARRIER_NAME", "type": "PASSIVE", "source": "EQUIP"},
		],
		"recovery": {"status_recovery_pct": 35.0, "turn_hp_regen": 0},
		"elements": [
			{"id": "fire", "name_key": "UI_ELEM_FIRE", "atk_pct": 25.0, "def_pct": 0.0},
			{"id": "water", "name_key": "UI_ELEM_WATER", "atk_pct": 0.0, "def_pct": 30.0},
			{"id": "thunder", "name_key": "UI_ELEM_THUNDER", "atk_pct": 0.0, "def_pct": 0.0},
			{"id": "holy", "name_key": "UI_ELEM_HOLY", "atk_pct": 0.0, "def_pct": 0.0},
			{"id": "dark", "name_key": "UI_ELEM_DARK", "atk_pct": 0.0, "def_pct": 15.0},
		],
		"spell_resists": [
			{"school_id": "mage", "name_key": "SCHOOL_A_NAME", "resist_pct": 20.0},
			{"school_id": "priest", "name_key": "SCHOOL_B_NAME", "resist_pct": 0.0},
		],
		"statuses": [
			{"id": "sleep", "name_key": "UI_STATUS_AIL_SLEEP", "main_pct": 0.0, "sub_pct": 15.0, "resist_pct": 40.0},
			{"id": "poison", "name_key": "UI_STATUS_AIL_POISON", "main_pct": 30.0, "sub_pct": 0.0, "resist_pct": 0.0},
			{"id": "paralyze", "name_key": "UI_STATUS_AIL_PARALYZE", "main_pct": 0.0, "sub_pct": 0.0, "resist_pct": 0.0},
			{"id": "silence", "name_key": "UI_STATUS_AIL_SILENCE", "main_pct": 0.0, "sub_pct": 0.0, "resist_pct": 0.0},
			{"id": "confuse", "name_key": "UI_STATUS_AIL_CONFUSE", "main_pct": 0.0, "sub_pct": 0.0, "resist_pct": 0.0},
			{"id": "charm", "name_key": "UI_STATUS_AIL_CHARM", "main_pct": 0.0, "sub_pct": 0.0, "resist_pct": 0.0},
			{"id": "petrify", "name_key": "UI_STATUS_AIL_PETRIFY", "main_pct": 0.0, "sub_pct": 0.0, "resist_pct": 0.0},
			{"id": "behead", "name_key": "UI_STATUS_AIL_BEHEAD", "main_pct": 5.0, "sub_pct": 0.0, "resist_pct": 0.0},
			{"id": "drain", "name_key": "UI_STATUS_AIL_DRAIN", "main_pct": 0.0, "sub_pct": 0.0, "resist_pct": 0.0},
		],
		"race_multipliers": [
			{"id": "fighter", "name_key": "UI_MONSTER_RACE_FIGHTER", "mult": 1.0, "state": "NORMAL"},
			{"id": "mage", "name_key": "UI_MONSTER_RACE_MAGE", "mult": 1.0, "state": "NORMAL"},
			{"id": "cleric", "name_key": "UI_MONSTER_RACE_CLERIC", "mult": 1.0, "state": "NORMAL"},
			{"id": "thief", "name_key": "UI_MONSTER_RACE_THIEF", "mult": 1.0, "state": "NORMAL"},
			{"id": "undead", "name_key": "UI_MONSTER_RACE_UNDEAD", "mult": 1.5, "state": "SLAYER"},
			{"id": "ghost", "name_key": "UI_MONSTER_RACE_GHOST", "mult": 0.0, "state": "NULLIFY"},
			{"id": "devil", "name_key": "UI_MONSTER_RACE_DEVIL", "mult": 1.0, "state": "NORMAL"},
			{"id": "dragon", "name_key": "UI_MONSTER_RACE_DRAGON", "mult": 1.0, "state": "NORMAL"},
			{"id": "beast", "name_key": "UI_MONSTER_RACE_BEAST", "mult": 1.0, "state": "NORMAL"},
			{"id": "animal", "name_key": "UI_MONSTER_RACE_ANIMAL", "mult": 1.0, "state": "NORMAL"},
			{"id": "insect", "name_key": "UI_MONSTER_RACE_INSECT", "mult": 1.0, "state": "NORMAL"},
			{"id": "giant", "name_key": "UI_MONSTER_RACE_GIANT", "mult": 1.0, "state": "NORMAL"},
			{"id": "elemental", "name_key": "UI_MONSTER_RACE_ELEMENTAL", "mult": 1.0, "state": "NORMAL"},
			{"id": "chimeric", "name_key": "UI_MONSTER_RACE_CHIMERIC", "mult": 1.0, "state": "NORMAL"},
			{"id": "mythical", "name_key": "UI_MONSTER_RACE_MYTHICAL", "mult": 1.0, "state": "NORMAL"},
			{"id": "god", "name_key": "UI_MONSTER_RACE_GOD", "mult": 1.0, "state": "NORMAL"},
		],
	}
	panel.set_snapshot(snap)
	await process_frame

	# 1. 고정 기하 및 외곽 panel_box 9-slice TILE / 0.91 알파 검증
	var outer_sb: StyleBox = panel.get_theme_stylebox("panel")
	_assert(
		panel.size == Vector2(810.0, 490.0) and panel.clip_contents,
		"[17/UI] StatusPanelUI fixed at 810x490 with clip_contents=true"
	)
	_assert(
		outer_sb is StyleBoxTexture
		and (outer_sb as StyleBoxTexture).axis_stretch_horizontal == StyleBoxTexture.AXIS_STRETCH_MODE_TILE
		and is_equal_approx((outer_sb as StyleBoxTexture).modulate_color.a, 0.91),
		"[17/UI] Outer panel uses UIStyleKit panel_box TILE 9-slice with 0.91 translucency"
	)

	# 2. Page 1 콘텐츠·Pip·스펠 스톡 색상·처치/사망/AGE/GP 배제 검증
	var p1_txt: String = panel.get_visible_text()
	_assert(
		panel.get_current_page() == StatusPanelUI.Page.CORE
		and p1_txt.contains("엘리시아")
		and p1_txt.contains("Lv.9")
		and p1_txt.contains("정상")
		and p1_txt.contains("기원종 A")
		and p1_txt.contains("상위직 B")
		and p1_txt.contains("질서")
		and p1_txt.contains("여성")
		and p1_txt.contains("HP 25 / 100")
		and p1_txt.contains("AC 3")
		and p1_txt.contains("EXP 1240")
		and p1_txt.contains("4 / 3 / 2 / 1 / 0 / 0 / 0")
		and p1_txt.contains("혈참")
		and p1_txt.contains("액티브")
		and p1_txt.contains("반격 태세")
		and p1_txt.contains("리액션")
		and p1_txt.contains("철벽 결계")
		and p1_txt.contains("패시브")
		and p1_txt.contains("상태 회복률 35%"),
		"[17/UI] Page 1 renders full non-abbreviated identity, KPIs, spell stocks, skills, and recovery"
	)
	var all_txt_ko: String = panel.get_all_pages_text()
	_assert(
		not all_txt_ko.contains("처치")
		and not all_txt_ko.contains("사망")
		and not all_txt_ko.contains("KILLS")
		and not all_txt_ko.contains("DEATHS")
		and not all_txt_ko.contains("AGE")
		and not all_txt_ko.contains(" GP"),
		"[17/UI] Zero kills/deaths/AGE/personal GP displayed anywhere in StatusPanelUI"
	)

	var str_pips: Array = panel.get_stat_pip_nodes("str")
	var base_cnt: int = 0
	var gain_cnt: int = 0
	var empty_cnt: int = 0
	for slot_raw: Variant in str_pips:
		var st_s: String = String((slot_raw as Dictionary)["state"])
		if st_s == "base":
			base_cnt += 1
		elif st_s == "gain":
			gain_cnt += 1
		else:
			empty_cnt += 1
	_assert(
		str_pips.size() == 20 and base_cnt == 11 and gain_cnt == 3 and empty_cnt == 6,
		"[17/UI] STR 20 diamond pips split accurately (11 base + 3 bonus gain + 6 empty)"
	)

	var stock_rows: Array[Dictionary] = panel.get_spell_stock_rows()
	var mage_tiers: Array = stock_rows[0]["tier_labels"] as Array
	var t1_col: Color = (mage_tiers[0] as Label).get_theme_color("font_color")
	var t5_col: Color = (mage_tiers[4] as Label).get_theme_color("font_color")
	var empty_school_col: Color = (stock_rows[1]["name_lbl"] as Label).get_theme_color("font_color")
	_assert(
		t1_col.is_equal_approx(UIPalette.STATUS_INFO)
		and t5_col.is_equal_approx(UIPalette.TEXT_DISABLED)
		and empty_school_col.is_equal_approx(UIPalette.TEXT_DISABLED),
		"[17/UI] Spell stock tiers highlight non-zero in #4385BE and mute zeros/empty schools to #575653"
	)

	# Page 1에서 Tab 무시 확인
	_assert(not panel.handle_key_code(KEY_TAB) and not panel.is_race_expanded(), "[17/UI] Tab is ignored on Page 1")

	# 3. Q/E로 Page 2 전환 + 공방 대칭표 + 0% 뮤팅 + 16종족 요약↔8×2 수평 그리드 검증
	_assert(panel.handle_key_code(KEY_E) and panel.get_current_page() == StatusPanelUI.Page.MATRIX, "[17/UI] E switches to Page 2 (Combat Matrix)")
	var elem_rows: Array[Dictionary] = panel.get_element_rows()
	var fire_atk_col: Color = (elem_rows[0]["atk_lbl"] as Label).get_theme_color("font_color")
	var fire_def_col: Color = (elem_rows[0]["def_lbl"] as Label).get_theme_color("font_color")
	var water_def_col: Color = (elem_rows[1]["def_lbl"] as Label).get_theme_color("font_color")
	_assert(
		fire_atk_col.is_equal_approx(UIPalette.ACCENT_ORANGE)
		and fire_def_col.is_equal_approx(UIPalette.TEXT_DISABLED)
		and water_def_col.is_equal_approx(UIPalette.STATUS_INFO),
		"[17/UI] 5-Element mirror uses #DA702C ATK, #4385BE DEF, and #575653 for 0%"
	)

	var st_rows: Array[Dictionary] = panel.get_status_rows()
	var sleep_main_col: Color = (st_rows[0]["main_lbl"] as Label).get_theme_color("font_color")
	var sleep_sub_col: Color = (st_rows[0]["sub_lbl"] as Label).get_theme_color("font_color")
	var sleep_res_col: Color = (st_rows[0]["resist_lbl"] as Label).get_theme_color("font_color")
	_assert(
		st_rows.size() == 9
		and sleep_main_col.is_equal_approx(UIPalette.TEXT_DISABLED)
		and sleep_sub_col.is_equal_approx(UIPalette.STATUS_CURSE)
		and sleep_res_col.is_equal_approx(UIPalette.STATUS_INFO),
		"[17/UI] 9-Status mirror uses #8B7EC8 inflict, #4385BE resist, and #575653 for 0%"
	)

	var p2_summary_txt: String = panel.get_visible_text()
	_assert(
		not panel.is_race_expanded()
		and panel.get_race_summary_pills().size() == 2
		and p2_summary_txt.contains("▲ 언데드 ×1.5")
		and p2_summary_txt.contains("✕ 영체 무효")
		and not p2_summary_txt.contains("="),
		"[17/UI] Page 2 defaults to Summary pill row with active modifiers only (zero '=' or 'X')"
	)

	# Tab으로 16종족 8×2 수평 그리드 펼치기 검증
	_assert(panel.handle_key_code(KEY_TAB) and panel.is_race_expanded(), "[17/UI] Tab on Page 2 expands 16-race 8x2 grid")
	var grid: GridContainer = panel.get_race_grid_container()
	var cells: Array[Dictionary] = panel.get_race_grid_cells()
	var all_horizontal_and_clean: bool = (grid.columns == 8 and cells.size() == 16)
	for cell: Dictionary in cells:
		var n_lbl: Label = cell["name_lbl"] as Label
		var v_lbl: Label = cell["val_lbl"] as Label
		if not is_zero_approx(n_lbl.rotation) or not is_zero_approx(v_lbl.rotation):
			all_horizontal_and_clean = false
		if v_lbl.text == "=" or v_lbl.text == "X":
			all_horizontal_and_clean = false
	_assert(all_horizontal_and_clean, "[17/UI] Expanded 16-race grid is 8x2 horizontal with zero rotated text and zero '=' or 'X'")
	_assert(
		((cells[4]["val_lbl"] as Label).get_theme_color("font_color")).is_equal_approx(UIPalette.ACCENT_ORANGE)
		and ((cells[5]["val_lbl"] as Label).get_theme_color("font_color")).is_equal_approx(UIPalette.STATUS_DANGER)
		and ((cells[0]["val_lbl"] as Label).get_theme_color("font_color")).is_equal_approx(UIPalette.TEXT_DISABLED),
		"[17/UI] 8x2 grid highlights SLAYER(#DA702C), NULLIFY(#D14D41), and mutes NORMAL(#575653)"
	)

	# 4. ko <-> en 언어 전환 시 0px 레이아웃 시프트 검증
	var sizes_ko: Dictionary = panel.get_subcard_sizes()
	if loc != null:
		loc.set_locale("en")
		await process_frame
		var sizes_en: Dictionary = panel.get_subcard_sizes()
		var p2_en_txt: String = panel.get_visible_text()
		panel.handle_key_code(KEY_Q)
		var p1_en_txt: String = panel.get_visible_text()
		_assert(sizes_en == sizes_ko, "[17/i18n] StatusPanelUI produces 0px layout shift on ko -> en switch")
		_assert(
			p2_en_txt.contains("Undead") and p2_en_txt.contains("Ghost") and p2_en_txt.contains("NULL")
			and p1_en_txt.contains("Healthy") and p1_en_txt.contains("Core Attributes") and p1_en_txt.contains("Owned Skills"),
			"[17/i18n] EN locale updates Page 1 & Page 2 headers, race names, and condition badge cleanly"
		)
		loc.set_locale(prev_loc)
		await process_frame

	panel.queue_free()
	await process_frame


## 67. SPEC-17 TownUI & CampUI 공용 StatusPanelUI 통합 (Q/E, A/D 동기화, Tab, Space, is_transitioning 가드) 검증
func test_spec17_town_and_camp_shared_status_integration() -> void:
	print("-- test_spec17_town_and_camp_shared_status_integration --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "[17/Integration] main.tscn loaded")
		return

	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var gs: Node = main.get_node("GameState")
	var pm: Node = main.get_node("PartyManager")
	var player: Node = main.get_node("PlayerController")
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var camp_ui: Control = main.get_node("DebugHUD/CampUI") as Control

	# === A. TownUI (Mode.TOWN) ===
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_MAIN (3)
	town_ui._input(_make_key_event(KEY_S))     # 1
	town_ui._input(_make_key_event(KEY_S))     # 2: 상태
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_SELECT (7)
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_RESULT (8)

	var t_status: StatusPanelUI = town_ui.get_status_panel_ui()
	var t_standing: Control = town_ui.get_standing_portrait_ui()
	var t_party_bar: Control = town_ui.get_party_bar_ui()
	_assert(
		t_status != null
		and t_status.visible
		and t_status.position == Vector2(242.0, 66.0)
		and t_status.size == Vector2(810.0, 490.0)
		and t_standing.visible
		and t_party_bar.visible
		and t_party_bar.get_slot_frame(0).size == Vector2(188.0, 124.0),
		"[17/TownUI] Shared StatusPanelUI (242,66 / 810x490) active with StandingPortraitUI & Galleria PartyBarUI intact"
	)

	# Q/E 페이지 전환 + Page 2 Tab 16종족 토글
	town_ui._input(_make_key_event(KEY_E))
	_assert(t_status.get_current_page() == StatusPanelUI.Page.MATRIX, "[17/TownUI] E switches Town StatusPanelUI to Page 2")
	town_ui._input(_make_key_event(KEY_TAB))
	_assert(t_status.is_race_expanded(), "[17/TownUI] Tab toggles 16-race 8x2 grid in Town StatusPanelUI")
	town_ui._input(_make_key_event(KEY_Q))
	_assert(t_status.get_current_page() == StatusPanelUI.Page.CORE, "[17/TownUI] Q returns Town StatusPanelUI to Page 1")

	# A/D 파티원 전환 -> PartyBarUI / StandingPortraitUI / StatusPanelUI 즉시 동기화
	var slot_before: int = town_ui.get_selected_party_index()
	town_ui._input(_make_key_event(KEY_D))
	var slot_after: int = town_ui.get_selected_party_index()
	var expected_ch: CharacterData = pm.get_member_at(slot_after)
	_assert(
		slot_after != slot_before
		and t_standing.get_displayed_character() == expected_ch
		and town_ui.get_status_detail_text().contains(expected_ch.display_name),
		"[17/TownUI] D switches active party member and syncs StandingPortraitUI + StatusPanelUI"
	)

	# is_transitioning == true 입력 전면 차단 확인
	gs.set_transitioning(true)
	town_ui._input(_make_key_event(KEY_E))
	town_ui._input(_make_key_event(KEY_D))
	town_ui._input(_make_key_event(KEY_SPACE))
	_assert(
		int(town_ui.get_screen_state()) == 8
		and t_status.get_current_page() == StatusPanelUI.Page.CORE
		and town_ui.get_selected_party_index() == slot_after,
		"[17/TownUI] is_transitioning cleanly blocks Q/E/A/D/Space inputs"
	)
	gs.set_transitioning(false)

	# Space -> TAVERN_STATUS_SELECT 복귀 (ui_accept 미오작동)
	town_ui._input(_make_key_event(KEY_SPACE))
	_assert(int(town_ui.get_screen_state()) == 7, "[17/TownUI] Space closes StatusPanelUI to TAVERN_STATUS_SELECT")

	# === B. CampUI (Mode.CAMP) ===
	player.enter_dungeon(MapData.START_FLOOR)
	await process_frame

	camp_ui._input(_make_key_event(KEY_C))     # CAMP_MAIN (0)
	camp_ui._input(_make_key_event(KEY_S))     # 1
	camp_ui._input(_make_key_event(KEY_S))     # 2: 상태/스펠
	camp_ui._input(_make_key_event(KEY_ENTER)) # CAMP_STATUS_SELECT (2)
	camp_ui._input(_make_key_event(KEY_ENTER)) # CAMP_STATUS_VIEW (3)

	var c_status: StatusPanelUI = camp_ui.get_status_panel_ui()
	var c_standing: Control = camp_ui.get_standing_portrait_ui()
	var c_party_bar: Control = camp_ui.get_party_bar_ui()
	_assert(
		c_status != null
		and c_status.visible
		and c_status.get_script() == t_status.get_script()
		and c_status.position == Vector2(242.0, 66.0)
		and c_status.size == Vector2(810.0, 490.0)
		and c_standing.visible
		and c_party_bar.visible,
		"[17/CampUI] CampUI reuses identical StatusPanelUI script & (242,66 / 810x490) bounds"
	)

	# CampUI Q/E, Tab, A/D, is_transitioning, Space
	camp_ui._input(_make_key_event(KEY_E))
	camp_ui._input(_make_key_event(KEY_TAB))
	_assert(
		c_status.get_current_page() == StatusPanelUI.Page.MATRIX and c_status.is_race_expanded(),
		"[17/CampUI] E and Tab work identically inside CampUI StatusPanelUI"
	)
	var c_slot_before: int = camp_ui.get_selected_party_index()
	camp_ui._input(_make_key_event(KEY_RIGHT))
	var c_slot_after: int = camp_ui.get_selected_party_index()
	var c_expected: CharacterData = pm.get_member_at(c_slot_after)
	_assert(
		c_slot_after != c_slot_before
		and c_standing.get_displayed_character() == c_expected
		and String(c_status.get_snapshot()["identity"]["name"]) == c_expected.display_name,
		"[17/CampUI] Right arrow switches character and syncs Camp StandingPortraitUI + StatusPanelUI"
	)

	gs.set_transitioning(true)
	camp_ui._input(_make_key_event(KEY_Q))
	camp_ui._input(_make_key_event(KEY_SPACE))
	_assert(
		int(camp_ui.get_screen_state()) == 3 and c_status.get_current_page() == StatusPanelUI.Page.MATRIX,
		"[17/CampUI] is_transitioning blocks CampUI StatusPanelUI inputs cleanly"
	)
	gs.set_transitioning(false)

	camp_ui._input(_make_key_event(KEY_SPACE))
	_assert(int(camp_ui.get_screen_state()) == 2, "[17/CampUI] Space returns cleanly from CAMP_STATUS_VIEW to CAMP_STATUS_SELECT")

	main.queue_free()
	await process_frame


## =========================================================
## SPEC-18: 상단 키 네비게이션 통일, 장비 비교 바 개편 및 2페이지 공용 장비 상세 검증
## =========================================================

## 68. SPEC-18 ItemDetailViewModel 시안 B 하이브리드 요약 칩 / MAX_INLINE_CHIPS 초과 압축 / 미감정 / 저주 / Tab 매트릭스 검증
func test_spec18_item_detail_vm_chips_overflow_unid_cursed() -> void:
	print("-- test_spec18_item_detail_vm_chips_overflow_unid_cursed --")
	var prev_locale: String = TranslationServer.get_locale()
	TranslationServer.set_locale("ko")

	# 동적 직업 10종 / 종족 8종 DB 구성 (하드코딩 금지 검증)
	var classes_tbl: Array[Dictionary] = []
	for ci: int in range(1, 11):
		classes_tbl.append({
			"id": "dyn_cls_%02d" % ci,
			"name_key": "UI_STAT_STR" if ci == 1 else ("CLS_%02d" % ci),
			"tier_tag": "basic",
			"exp_table_id": "table_a",
			"req_stats": {},
			"allowed_alignments": ["all"],
			"allowed_genders": ["all"],
			"base_skill_ids": [],
			"mastery_skill_ids": [],
		})
	var races_tbl: Array[Dictionary] = []
	for ri: int in range(1, 9):
		races_tbl.append({
			"id": "dyn_race_%02d" % ri,
			"name_key": "RACE_%02d" % ri,
			"exp_table_id": "table_a",
			"base_ac": 10,
			"hp_weight": 1.0,
			"base_stats": {"str": 8, "int": 8, "pie": 8, "vit": 8, "agi": 8, "luc": 8},
			"max_increase_stats": {"str": 10, "int": 10, "pie": 10, "vit": 10, "agi": 10, "luc": 10},
			"tags": [],
			"passive_skill_ids": [],
		})
	var dyn_db: DataDB = DataDB.new()
	dyn_db.load_from_dicts({
		"alignments": [
			{"id": "lawful", "name_key": "ALIGN_LAWFUL_NAME", "short_key": "L"},
			{"id": "neutral", "name_key": "ALIGN_NEUTRAL_NAME", "short_key": "N"},
			{"id": "evil", "name_key": "ALIGN_EVIL_NAME", "short_key": "E"},
		],
		"genders": [
			{"id": "male", "name_key": "GENDER_MALE_NAME"},
			{"id": "female", "name_key": "GENDER_FEMALE_NAME"},
		],
		"spell_schools": [
			{"id": "mage", "name_key": "SCHOOL_MAGE_NAME", "primary_stat": "int", "resist_key": "mage"},
			{"id": "cleric", "name_key": "SCHOOL_CLERIC_NAME", "primary_stat": "pie", "resist_key": "cleric"},
		],
		"spells": [
			{"id": "sp_fire", "name_key": "UI_ELEM_FIRE", "desc_key": "UI_ELEM_FIRE", "school_id": "mage", "tier": 1, "usable_in": ["combat"], "target_scope": "single_enemy", "effect_type": "element_damage"},
		],
		"skills": [
			{"id": "sk_slay", "name_key": "UI_STATUS_SKILL_PASSIVE", "desc_key": "UI_STATUS_SKILL_PASSIVE", "kind": "PASSIVE", "trigger_phase": "on_stat_calc", "unlock_lv": 1, "cost": {"type": "none"}, "conditions": [], "modifiers": []},
		],
		"races": races_tbl,
		"classes": classes_tbl,
		"items": [
			{
				"id": "item_all_sword",
				"name_key": "ITEM_IRON_SWORD_NAME",
				"unidentified_name_key": "ITEM_UNID_SWORD_NAME",
				"desc_key": "ITEM_IRON_SWORD_DESC",
				"category": "equipment",
				"slot_type": "main_hand",
				"is_two_handed": false,
				"is_cursed": false,
				"tags": ["weapon", "sword"],
				"equip_requirements": {"allowed_classes": [], "allowed_races": [], "allowed_genders": [], "allowed_alignments": []},
				"combat_stats": {"ac_delta": 0, "dmg_min": 4, "dmg_max": 10, "hit_bonus": 2, "hits_add": 1, "weapon_range": "S"},
				"granted_skill_ids": [],
				"use_spell_id": "",
			},
			{
				"id": "item_cursed_overflow_blade",
				"name_key": "ITEM_GREAT_AXE_NAME",
				"unidentified_name_key": "ITEM_UNID_AXE_NAME",
				"desc_key": "ITEM_GREAT_AXE_DESC",
				"category": "equipment",
				"slot_type": "main_hand",
				"is_two_handed": true,
				"is_cursed": true,
				"lowered_ac_ability": true,
				"status_recovery_rate": 12.5,
				"turn_recovery": 3,
				"tags": ["weapon", "axe", "two_handed"],
				"equip_requirements": {
					"allowed_classes": ["dyn_cls_01", "dyn_cls_02", "dyn_cls_03", "dyn_cls_04", "dyn_cls_05", "dyn_cls_06", "dyn_cls_07"],
					"allowed_races": ["dyn_race_01", "dyn_race_02"],
					"allowed_genders": ["male"],
					"allowed_alignments": ["evil"],
				},
				"combat_stats": {"ac_delta": -2, "dmg_min": 10, "dmg_max": 20, "hit_bonus": 3, "hits_add": 1, "weapon_range": "M", "element_atk": {"fire": 30}, "race_mult": {"dragon": "☆"}},
				"granted_skill_ids": ["sk_slay"],
				"use_spell_id": "sp_fire",
			},
		],
	})

	# 1. 전체 허용 압축 (10직업 / 8종족 동적 카운트)
	var all_model: Dictionary = ItemDetailViewModel.build_detail_model(
		{"instance_id": "i1", "item_id": "item_all_sword", "is_identified": true},
		dyn_db
	)
	var all_conds: Dictionary = all_model["page1_basic"]["conditions"] as Dictionary
	_assert(
		String(all_conds["classes"]["mode"]) == "all"
		and int(all_conds["classes"]["total_count"]) == 10
		and String(all_conds["races"]["mode"]) == "all"
		and int(all_conds["races"]["total_count"]) == 8
		and int(all_conds["classes"]["overflow_count"]) == 0,
		"[18/VM] Unrestricted item compresses dynamically to All Classes (10) & All Races (8)"
	)

	# 2. 부분 허용 + MAX_INLINE_CHIPS(5) 초과 압축 + 저주 + 특수 성능
	var over_entry: Dictionary = {"instance_id": "i2", "item_id": "item_cursed_overflow_blade", "is_identified": true}
	var over_model: Dictionary = ItemDetailViewModel.build_detail_model(over_entry, dyn_db)
	var over_cls: Dictionary = over_model["page1_basic"]["conditions"]["classes"] as Dictionary
	_assert(
		String(over_cls["mode"]) == "subset"
		and (over_cls["inline_entries"] as Array).size() == ItemDetailViewModel.MAX_INLINE_CHIPS
		and int(over_cls["overflow_count"]) == 2
		and bool(over_model["is_cursed"]) == true
		and bool(over_model["page1_basic"]["stats"]["lowered_ac_ability"]) == true
		and is_equal_approx(float(over_model["page1_basic"]["stats"]["status_recovery_rate"]), 12.5)
		and int(over_model["page1_basic"]["stats"]["turn_recovery"]) == 3,
		"[18/VM] 7 allowed classes caps inline chips at 5 with overflow_count=2, cursed & extended stats preserved"
	)

	# 3. AssetRegistry.load_entity_icon 미존재 시 null 안전 폴백
	var reg: AssetRegistry = AssetRegistry.new()
	_assert(
		reg.load_entity_icon("classes", "nonexistent_icon_999") == null
		and reg.load_entity_icon("", "x") == null,
		"[18/Asset] AssetRegistry.load_entity_icon returns null safely when icon asset is absent"
	)

	# 4. EquipmentDetailPanelUI 실제 렌더링 (고정 높이, 초과 배지, Tab 매트릭스, 미감정 마스킹)
	var panel: EquipmentDetailPanelUI = EquipmentDetailPanelUI.new()
	root.add_child(panel)
	panel.setup(reg)
	await process_frame

	panel.open_item({"instance_id": "i1", "item_id": "item_all_sword", "is_identified": true}, {}, dyn_db)
	var metrics_all: Dictionary = panel.get_layout_metrics()
	var txt_all: String = panel.get_visible_text()
	_assert(
		panel.position == Vector2(242.0, 66.0)
		and panel.size == Vector2(810.0, 490.0)
		and txt_all.contains("전 직업 (10)")
		and txt_all.contains("전 종족 (8)"),
		"[18/DetailUI] Panel fixed at (242,66) 810x490 and renders dynamic All Classes (10) / All Races (8)"
	)

	panel.open_item(over_entry, {}, dyn_db)
	var metrics_over: Dictionary = panel.get_layout_metrics()
	var over_badge: Control = panel.get_condition_overflow_badge("classes")
	var txt_over: String = panel.get_visible_text()
	_assert(
		metrics_over["cond_card_size"] == metrics_all["cond_card_size"]
		and panel.get_condition_row_chips("classes").size() == 5
		and over_badge != null
		and txt_over.contains("+2 더보기 (Tab)")
		and txt_over.contains("[저주]")
		and panel.get_extra_effect_strip().visible,
		"[18/DetailUI] Overflow renders 5 chips + '+2 더보기 (Tab)' gold badge, fixed cond_card height, cursed badge & extra strip"
	)

	# Tab으로 Page 1 전체 조건 매트릭스 드로어 토글 & E 전환 시 드로어 자동 닫힘
	panel.handle_key_code(KEY_TAB)
	_assert(panel.is_conditions_expanded(), "[18/DetailUI] Tab expands Full Conditions Matrix drawer on Page 1")
	panel.handle_key_code(KEY_E)
	_assert(
		panel.get_current_page() == EquipmentDetailPanelUI.Page.AFFINITY and not panel.is_conditions_expanded(),
		"[18/DetailUI] Switching to Page 2 auto-closes Page 1 conditions matrix drawer"
	)

	# 미감정 장비 열람: 조건/성능/Page2 '?' 마스킹 (유형 및 미감정명만 노출)
	var unid_entry: Dictionary = {"instance_id": "i3", "item_id": "item_cursed_overflow_blade", "is_identified": false}
	panel.open_item(unid_entry, {}, dyn_db)
	var txt_unid_p1: String = panel.get_visible_text()
	_assert(
		txt_unid_p1.contains("[미감정]")
		and panel.get_stat_value_label("type").text == "양손"
		and panel.get_stat_value_label("damage").text == "?"
		and panel.get_stat_value_label("accuracy").text == "?"
		and panel.get_stat_value_label("range").text == "?"
		and not panel.get_extra_effect_strip().visible
		and panel.get_combat_affinity_panel().is_masked(),
		"[18/DetailUI] Unidentified item displays [미감정] & slot type only while masking stats and Page 2 as '?'"
	)
	panel.handle_key_code(KEY_TAB)
	_assert(not panel.is_conditions_expanded(), "[18/DetailUI] Tab does not expand conditions matrix for unidentified item")

	panel.queue_free()
	await process_frame
	TranslationServer.set_locale(prev_locale)


## 69. SPEC-18 Before / After 2행 비교 바 판정 (무기/방어구·역방향 AC/장비 해제/양손 점유/0px 언어 시프트) 검증
func test_spec18_before_after_compare_bar_verdicts() -> void:
	print("-- test_spec18_before_after_compare_bar_verdicts --")
	var prev_locale: String = TranslationServer.get_locale()
	TranslationServer.set_locale("ko")

	var db: DataDB = DataDB.new()
	db.load_all()

	# 1. 무기 비교: item_iron_sword (S, +2, 4~10, hits=2) -> item_great_axe (M, +1, 9~18, hits=1)
	var w_snap: Dictionary = ItemDetailViewModel.build_compare_snapshot(
		"main_hand",
		{"instance_id": "b1", "item_id": "item_iron_sword", "is_identified": true},
		{"instance_id": "a1", "item_id": "item_great_axe", "is_identified": true},
		db
	)
	var w_verdicts: Dictionary = w_snap["verdicts"] as Dictionary
	_assert(
		bool(w_snap["is_weapon_mode"])
		and String(w_verdicts["range"]) == "better"
		and String(w_verdicts["accuracy"]) == "worse"
		and String(w_verdicts["damage"]) == "better"
		and String(w_verdicts["attack_rate"]) == "worse",
		"[18/CompareVM] Weapon mode verdicts accurately classify range/dmg better and acc/hits worse"
	)

	# 2. 방어구 비교 (위저드리 역방향 AC: -3이 -1보다 better, 0이 -3보다 worse)
	var armor_better: Dictionary = {
		"id": "custom_helm_plus",
		"category": "equipment",
		"slot_type": "head",
		"is_two_handed": false,
		"tags": ["armor", "helm"],
		"turn_recovery": 2,
		"combat_stats": {"ac_delta": -3, "hit_bonus": 1, "dmg_min": 0, "dmg_max": 0},
	}
	var a_snap: Dictionary = ItemDetailViewModel.build_compare_snapshot(
		"head",
		{"instance_id": "b2", "item_id": "item_iron_helm", "is_identified": true},
		{"instance_id": "a2", "item_id": "custom_helm_plus", "is_identified": true},
		db,
		{},
		armor_better
	)
	var a_verdicts: Dictionary = a_snap["verdicts"] as Dictionary
	_assert(
		not bool(a_snap["is_weapon_mode"])
		and String(a_verdicts["ac"]) == "better"
		and String(a_verdicts["accuracy"]) == "better"
		and String(a_verdicts["turn_recovery"]) == "better",
		"[18/CompareVM] Armor mode applies reverse-AC (-3 vs -1 => better) and positive recovery/acc verdicts"
	)

	var a_worse: Dictionary = ItemDetailViewModel.build_compare_snapshot(
		"head",
		{"instance_id": "b3", "item_id": "custom_helm_plus", "is_identified": true},
		{"instance_id": "a3", "item_id": "item_iron_helm", "is_identified": true},
		db,
		armor_better,
		{}
	)
	_assert(
		String(a_worse["verdicts"]["ac"]) == "worse" and String(a_worse["verdicts"]["turn_recovery"]) == "worse",
		"[18/CompareVM] Higher AC (-1 vs -3) and lower recovery accurately evaluate as 'worse'"
	)

	# 3. EquipmentCompareBarUI 색상 토큰, [장비 해제] 빈 After, 양손 점유 Before, ko->en 0px 시프트 검증
	var bar: EquipmentCompareBarUI = EquipmentCompareBarUI.new()
	bar.set_bar_width(720.0)
	root.add_child(bar)
	await process_frame

	bar.set_compare_snapshot(w_snap)
	var after_nodes: Dictionary = bar.get_after_row_nodes()
	var dmg_col: Color = (after_nodes["col_dmg"]["val_lbl"] as Label).get_theme_color("font_color")
	var acc_col: Color = (after_nodes["col_w_acc"]["val_lbl"] as Label).get_theme_color("font_color")
	_assert(
		bar.size == Vector2(720.0, 68.0)
		and dmg_col == UIPalette.STATUS_SUCCESS
		and acc_col == UIPalette.STATUS_DANGER,
		"[18/CompareUI] Compare bar fixed at 720x68 and renders better (#879A39) / worse (#D14D41) Flexoki tokens"
	)

	# [장비 해제] (After empty) -> After [유형] 없음 + 우측 수치 컬럼 비움
	bar.set_comparison("main_hand", {"instance_id": "b1", "item_id": "item_iron_sword", "is_identified": true}, {}, db)
	var after_empty_nodes: Dictionary = bar.get_after_row_nodes()
	_assert(
		(after_empty_nodes["type_col"]["val_lbl"] as Label).text == "없음"
		and not (after_empty_nodes["weapon_root"] as Control).visible
		and not (after_empty_nodes["armor_root"] as Control).visible,
		"[18/CompareUI] Unequip state renders 'After [유형] 없음' with right numeric columns hidden"
	)

	# sub_hand __OCCUPIED_BY_MAIN__ -> Before [유형] 양손 점유 + 우측 수치 컬럼 비움
	bar.set_comparison("sub_hand", {"is_two_handed_occupied": true}, {"instance_id": "sh1", "item_id": "item_wood_shield", "is_identified": true}, db)
	var before_2h_nodes: Dictionary = bar.get_before_row_nodes()
	_assert(
		(before_2h_nodes["type_col"]["val_lbl"] as Label).text == "양손 점유"
		and not (before_2h_nodes["weapon_root"] as Control).visible
		and not (before_2h_nodes["armor_root"] as Control).visible,
		"[18/CompareUI] Two-handed occupied sub_hand renders '양손 점유' cleanly without numeric noise"
	)

	# ko -> en 0px 시프트
	var size_ko: Vector2 = bar.size
	TranslationServer.set_locale("en")
	bar.set_comparison("main_hand", {"instance_id": "b1", "item_id": "item_iron_sword", "is_identified": true}, {}, db)
	_assert(
		bar.size == size_ko and (bar.get_after_row_nodes()["type_col"]["val_lbl"] as Label).text == "Nothing",
		"[18/CompareUI] ko -> en locale switch maintains 0px layout shift and translates 'Nothing'"
	)

	bar.queue_free()
	await process_frame
	TranslationServer.set_locale(prev_locale)


## 70. SPEC-18 연금 제약 해제(forged_mods.removed_restrictions) 인라인 직접 갱신 및 세이브 호환 검증
func test_spec18_inline_removed_restrictions_and_save_compat() -> void:
	print("-- test_spec18_inline_removed_restrictions_and_save_compat --")
	var prev_locale: String = TranslationServer.get_locale()
	TranslationServer.set_locale("ko")

	var db: DataDB = DataDB.new()
	db.load_all()

	# 1. forged_mods.removed_restrictions 훅 주입 -> ViewModel + EquipmentDetailPanelUI 인라인 #3AA99F 직접 갱신
	var forged_entry: Dictionary = {
		"instance_id": "inst_forge_01",
		"item_id": "item_great_axe",
		"is_identified": true,
		"forged_mods": {
			"removed_restrictions": {
				"class": true,
				"race": true,
				"gender": true,
				"alignment": true,
				"main": true,
				"range": true,
			},
		},
	}
	var vm: Dictionary = ItemDetailViewModel.build_detail_model(forged_entry, db)
	var conds: Dictionary = vm["page1_basic"]["conditions"] as Dictionary
	var stats: Dictionary = vm["page1_basic"]["stats"] as Dictionary
	_assert(
		bool(vm["has_removed_restrictions"])
		and String(conds["classes"]["mode"]) == "unlocked_all"
		and String(conds["races"]["mode"]) == "unlocked_all"
		and String(conds["genders"]["mode"]) == "unlocked_all"
		and String(conds["alignments"]["mode"]) == "unlocked_all"
		and bool(stats["type_unlocked"]) == true
		and String(stats["type_key"]) == "UI_EQUIP_TYPE_MAIN_SUB_UNLOCKED"
		and bool(stats["range_unlocked"]) == true
		and String(stats["range_text"]) == "L",
		"[18/AlchemyHook] removed_restrictions overrides class/race/gender/alignment/main/range inline in ViewModel"
	)

	var detail_ui: EquipmentDetailPanelUI = EquipmentDetailPanelUI.new()
	root.add_child(detail_ui)
	await process_frame
	detail_ui.open_item(forged_entry, {}, db)

	var type_lbl: Label = detail_ui.get_stat_value_label("type")
	var range_lbl: Label = detail_ui.get_stat_value_label("range")
	var cls_chips: Array[Control] = detail_ui.get_condition_row_chips("classes")
	var cls_chip_lbl: Label = cls_chips[0].get_node("ChipLabel") as Label if not cls_chips.is_empty() else null
	var d_txt: String = detail_ui.get_visible_text()
	_assert(
		d_txt.contains("[제약해제]")
		and cls_chip_lbl != null
		and cls_chip_lbl.text == "ALL (해제)"
		and cls_chip_lbl.get_theme_color("font_color") == UIPalette.STATUS_TAG
		and type_lbl.text == "주·보조 (해제)"
		and type_lbl.get_theme_color("font_color") == UIPalette.STATUS_TAG
		and range_lbl.text == "L (해제)"
		and range_lbl.get_theme_color("font_color") == UIPalette.STATUS_TAG,
		"[18/AlchemyHook] EquipmentDetailPanelUI renders cyan (#3AA99F) inline ALL (해제) / 주·보조 (해제) / L (해제)"
	)
	detail_ui.queue_free()
	await process_frame

	# 2. PartyInventory & SaveManager 직렬화 왕복 + 구버전 세이브(forged_mods 누락) 호환 검증
	var pm: PartyManager = PartyManager.new()
	var gs: GameState = GameState.new()
	var sm: SaveManager = SaveManager.new()
	sm.party_manager = pm
	sm.game_state = gs
	pm.init_default_party(db)
	pm.party_inventory.clear()
	_assert(pm.party_inventory.add_existing_instance(forged_entry), "[18/Save] Added forged_mods dict instance to PartyInventory")

	var serialized: Dictionary = JSON.parse_string(JSON.stringify(sm.to_dict())) as Dictionary
	pm.init_default_party(db)
	_assert(sm.from_dict(serialized), "[18/Save] SaveManager roundtrip succeeded with forged_mods.removed_restrictions")
	var reloaded_inst: Dictionary = pm.party_inventory.get_instance("inst_forge_01")
	var reloaded_rr: Dictionary = PartyInventory.get_removed_restrictions(reloaded_inst)
	_assert(
		bool(reloaded_rr.get("class", false))
		and bool(reloaded_rr.get("range", false))
		and bool(reloaded_rr.get("main", false))
		and PartyInventory.has_removed_restrictions(reloaded_inst),
		"[18/Save] Reloaded inventory instance preserves all removed_restrictions flags intact"
	)

	# 구버전 세이브(forged_mods 키 자체 누락) -> 오류 없이 기본값 {} 복원
	var legacy_payload: Dictionary = {
		"version": 2,
		"gold": 120,
		"party": [{"id": "leg_1", "display_name": "레거시", "level": 1, "exp": 0, "mhp": 30, "chp": 30, "atk": 8, "dex": 8}],
		"party_inventory": {
			"max_capacity": 50,
			"next_seq": 2,
			"items": [{"instance_id": "leg_sw", "item_id": "item_iron_sword", "quantity": 1, "identified": true, "meta": {}}],
		},
		"explored_tiles": {},
		"triggered_events": [],
	}
	_assert(sm.from_dict(legacy_payload), "[18/Save] Legacy save missing forged_mods loads cleanly")
	var leg_inst: Dictionary = pm.party_inventory.get_instance("leg_sw")
	var leg_vm: Dictionary = ItemDetailViewModel.build_detail_model(leg_inst, db)
	_assert(
		leg_inst.get("forged_mods", null) is Dictionary
		and (leg_inst["forged_mods"] as Dictionary).is_empty()
		and not bool(leg_vm["has_removed_restrictions"]),
		"[18/Save] Missing forged_mods defaults safely to empty Dictionary and builds clean ViewModel"
	)

	sm.free()
	gs.free()
	pm.free()
	TranslationServer.set_locale(prev_locale)


## 71. SPEC-18 공용 CombatAffinityPanelUI 단일 컴포넌트 공유, StatusSystem.DISPLAY_STATUS_IDS 동기화 및 마스킹 검증
func test_spec18_combat_affinity_panel_shared_sync() -> void:
	print("-- test_spec18_combat_affinity_panel_shared_sync --")
	var prev_locale: String = TranslationServer.get_locale()
	TranslationServer.set_locale("ko")

	var db: DataDB = DataDB.new()
	db.load_all()

	var status_ui: StatusPanelUI = StatusPanelUI.new()
	var detail_ui: EquipmentDetailPanelUI = EquipmentDetailPanelUI.new()
	root.add_child(status_ui)
	root.add_child(detail_ui)
	await process_frame

	var s_aff: CombatAffinityPanelUI = status_ui.get_combat_affinity_panel()
	var d_aff: CombatAffinityPanelUI = detail_ui.get_combat_affinity_panel()
	_assert(
		s_aff != null
		and d_aff != null
		and s_aff.get_script() == d_aff.get_script()
		and s_aff.get_display_mode() == CombatAffinityPanelUI.StatusDisplayMode.CHARACTER_DUAL_HAND
		and d_aff.get_display_mode() == CombatAffinityPanelUI.StatusDisplayMode.ITEM_SINGLE,
		"[18/SharedP2] StatusPanelUI & EquipmentDetailPanelUI share identical CombatAffinityPanelUI script with dual/single modes"
	)

	var ch: CharacterData = _make_test_char("sync_hero", "싱크용사", 40)
	status_ui.set_character(ch, db)
	detail_ui.open_item({"instance_id": "sw_p2", "item_id": "item_flame_staff", "is_identified": true}, {}, db)

	_assert(
		s_aff.get_status_ids_order() == StatusSystem.DISPLAY_STATUS_IDS
		and d_aff.get_status_ids_order() == StatusSystem.DISPLAY_STATUS_IDS
		and s_aff.get_status_ids_order().size() == 9,
		"[18/SharedP2] Both panels render identical StatusSystem.DISPLAY_STATUS_IDS canonical order (9 items)"
	)

	# 동적 항목 추가/제거 시 양쪽 컴포넌트가 동일하게 자동 동기화됨을 검증
	var custom_rows: Array[Dictionary] = [
		{"id": "sleep", "name_key": "UI_STATUS_AIL_SLEEP", "values": [20.0, 10.0], "main_pct": 20.0, "sub_pct": 5.0, "resist_pct": 10.0},
		{"id": "poison", "name_key": "UI_STATUS_AIL_POISON", "values": [0.0, -15.0], "main_pct": 0.0, "sub_pct": 0.0, "resist_pct": -15.0},
		{"id": "fear", "name_key": "COMBAT_STATUS_FEAR", "values": [35.0, 25.0], "main_pct": 35.0, "sub_pct": 0.0, "resist_pct": 25.0},
	]
	var custom_aff: Dictionary = {
		"elements": [
			{"id": "fire", "name_key": "UI_ELEM_FIRE", "atk": -20.0, "def": 15.0},
			{"id": "water", "name_key": "UI_ELEM_WATER", "atk": 0.0, "def": 0.0},
		],
		"spell_resists": [
			{"id": "mage", "school_id": "mage", "name_key": "SCHOOL_MAGE_NAME", "value": -10.0},
		],
		"status_rows": custom_rows,
		"race_multipliers": [
			{"id": "dragon", "name_key": "UI_MONSTER_RACE_DRAGON", "mult": 2.0, "state": "SLAYER"},
		],
	}
	s_aff.set_affinity_data(custom_aff)
	d_aff.set_affinity_data(custom_aff)
	var expected_custom_ids: Array[String] = ["sleep", "poison", "fear"]
	_assert(
		s_aff.get_status_ids_order() == expected_custom_ids
		and d_aff.get_status_ids_order() == expected_custom_ids,
		"[18/SharedP2] Dynamic status list changes synchronize identically across CHARACTER_DUAL_HAND & ITEM_SINGLE modes"
	)

	# 음수 값 위험색(#D14D41) 및 마스킹('?') 검증
	var fire_atk_lbl: Label = d_aff.get_element_rows()[0]["atk_lbl"] as Label
	var poison_res_lbl: Label = d_aff.get_status_rows()[1]["resist_lbl"] as Label
	var sp_res_lbl: Label = d_aff.get_spell_resist_cells()[0]["val_lbl"] as Label
	_assert(
		fire_atk_lbl.get_theme_color("font_color") == UIPalette.STATUS_DANGER
		and poison_res_lbl.get_theme_color("font_color") == UIPalette.STATUS_DANGER
		and sp_res_lbl.get_theme_color("font_color") == UIPalette.STATUS_DANGER,
		"[18/SharedP2] Negative element/status/spell values render in STATUS_DANGER (#D14D41)"
	)

	d_aff.set_masked(true)
	d_aff.set_race_expanded(true)
	var sp_res_masked_lbl: Label = d_aff.get_spell_resist_cells()[0]["val_lbl"] as Label
	_assert(
		fire_atk_lbl.text == "?"
		and poison_res_lbl.text == "?"
		and sp_res_masked_lbl.text == "?"
		and (d_aff.get_race_grid_cells()[0]["val_lbl"] as Label).text == "?",
		"[18/SharedP2] set_masked(true) masks element, spell resist, status, and 8x2 race grid values as '?'"
	)

	status_ui.queue_free()
	detail_ui.queue_free()
	await process_frame
	TranslationServer.set_locale(prev_locale)


## 72. SPEC-18 상단 키 네비게이션 통일, 중복 힌트 제거, TownUI/CampUI 장비 상세 입력·가드·언어 전환 E2E 검증
func test_spec18_top_nav_unification_and_town_camp_equip_detail_flow() -> void:
	print("-- test_spec18_top_nav_unification_and_town_camp_equip_detail_flow --")
	var loc: Node = root.get_node_or_null("LocalizationManager")
	var prev_locale: String = TranslationServer.get_locale()
	if loc != null:
		loc.call("set_locale", "ko")
	else:
		TranslationServer.set_locale("ko")

	var tr_fn: Callable = func(key: String) -> String:
		if loc != null and loc.has_method("t"):
			return String(loc.call("t", key))
		return TranslationServer.translate(key)

	var main_scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main: Node = main_scene.instantiate()
	root.add_child(main)
	await process_frame
	await process_frame

	var gs: Node = main.get_node("GameState")
	var pm: Node = main.get_node("PartyManager")
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var camp_ui: Control = main.get_node("DebugHUD/CampUI") as Control
	var player: Node = main.get_node("PlayerController")

	# 1. 주점 메인 상단 네비게이션 디버그 빌드 분기 검증
	town_ui._debug_bar_allowed_override = true
	town_ui._refresh_header()
	var hint_debug: String = town_ui.get_top_nav_hint_text()
	town_ui._debug_bar_allowed_override = false
	town_ui._refresh_header()
	var hint_release: String = town_ui.get_top_nav_hint_text()
	_assert(
		hint_debug.contains("P: 디버그 바") and not hint_release.contains("P: 디버그 바"),
		"[18/TopNav] Town main hint appends 'P: 디버그 바' only when debug bar is enabled (hidden in release)"
	)
	town_ui._debug_bar_allowed_override = null

	# 2. 주점 상태창 진입: 우상단 [Q/E] 중복 힌트 완전 제거 & 상단 바 P1 <-> P2 동적 전환
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_MAIN
	town_ui._input(_make_key_event(KEY_S))     # 1: remove
	town_ui._input(_make_key_event(KEY_S))     # 2: status
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_SELECT
	var hint_party_sel: String = town_ui.get_top_nav_hint_text()
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_RESULT (P1)
	var status_ui: StatusPanelUI = town_ui.get_status_panel_ui()
	var hint_sp1: String = town_ui.get_top_nav_hint_text()
	town_ui._input(_make_key_event(KEY_E))     # Status P2
	var hint_sp2: String = town_ui.get_top_nav_hint_text()
	_assert(
		hint_party_sel.contains("A/D: 파티원 선택")
		and not status_ui.get_all_pages_text().contains("[Q/E] 탭 전환")
		and hint_sp1 == String(tr_fn.call("UI_NAV_STATUS_P1"))
		and hint_sp2 == String(tr_fn.call("UI_NAV_STATUS_P2")),
		"[18/TopNav] StatusPanelUI removed duplicate '[Q/E] 탭 전환' and top bar dynamically updates P1 <-> P2"
	)

	# 3. 스펠 화면 상단 네비게이션(UI_NAV_SPELL_TIER) 및 Q/E 파티원 전환 (SPEC-19)
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_SPELLS (sub menu idx 0)
	var sp_party_before: int = town_ui.get_selected_party_index()
	town_ui._input(_make_key_event(KEY_E))
	_assert(
		town_ui.get_top_nav_hint_text() == String(tr_fn.call("UI_NAV_SPELL_TIER"))
		and town_ui.get_selected_party_index() != sp_party_before,
		"[18/TopNav] Spell view shows UI_NAV_SPELL_TIER and supports Q/E party member switching in TIER_SELECT"
	)
	town_ui._input(_make_key_event(KEY_SPACE)) # back to TAVERN_STATUS_RESULT

	# 4. 장비 관리 진입: Before/After 비교 바 + 상단 바 슬롯/후보 전환 + KEY_I 장비 상세 플로우
	var hero: CharacterData = pm.get_member_at(town_ui.get_selected_party_index())
	pm.party_inventory.add_item_instance("item_great_axe", gs.data_db, 1, true)
	town_ui._input(_make_key_event(KEY_S))     # sub menu idx 1: [장비]
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_EQUIP (pane 0)

	var eq_hint_slot: String = town_ui.get_top_nav_hint_text()
	var cmp_bar: EquipmentCompareBarUI = town_ui.get_equipment_compare_bar_ui()
	var detail_ui: EquipmentDetailPanelUI = town_ui.get_equipment_detail_panel_ui()
	_assert(
		eq_hint_slot == String(tr_fn.call("UI_NAV_EQUIP_SLOT"))
		and cmp_bar != null
		and cmp_bar.visible
		and town_ui.get_status_equip_panel().size == Vector2(760.0, 450.0)
		and not town_ui.get_status_equip_text().contains("변화 미리보기:"),
		"[18/TownEquip] Equipment screen shows UI_NAV_EQUIP_SLOT & 2-row CompareBarUI without legacy delta/hint"
	)

	# 비어 있는 슬롯(arms/feet 등)에 KEY_I 입력 시 무시(크래시 없음)
	var empty_slot_idx: int = -1
	for si: int in range(EquipmentSystem.SLOT_KEYS.size()):
		var sk: String = EquipmentSystem.SLOT_KEYS[si]
		if hero.get_equipped_instance(sk).is_empty() and String(hero.equipped_slots.get(sk, "")) != EquipmentSystem.OCCUPIED_BY_MAIN:
			empty_slot_idx = si
			break
	if empty_slot_idx >= 0:
		for _step: int in range(empty_slot_idx):
			town_ui._input(_make_key_event(KEY_S))
		town_ui._input(_make_key_event(KEY_I))
		_assert(not detail_ui.is_open(), "[18/TownEquip] KEY_I on empty equipment slot is safely ignored")
		for _back: int in range(EquipmentSystem.SLOT_KEYS.size() - empty_slot_idx):
			town_ui._input(_make_key_event(KEY_S))

	# 후보 페인(pane 1) 진입 -> UI_NAV_EQUIP_CANDIDATE & [장비 해제] 포커스 시 After 없음 + KEY_I 무시
	town_ui._input(_make_key_event(KEY_D))
	_assert(
		town_ui.get_equip_focus_pane() == 1
		and town_ui.get_top_nav_hint_text() == String(tr_fn.call("UI_NAV_EQUIP_CANDIDATE")),
		"[18/TownEquip] Switching to candidate pane updates top nav to UI_NAV_EQUIP_CANDIDATE"
	)
	if not hero.get_equipped_instance("main_hand").is_empty():
		_assert(
			(cmp_bar.get_after_row_nodes()["type_col"]["val_lbl"] as Label).text == "없음",
			"[18/TownEquip] Focusing [장비 해제] candidate renders After [유형] 없음"
		)
		town_ui._input(_make_key_event(KEY_I))
		_assert(not detail_ui.is_open(), "[18/TownEquip] KEY_I on [장비 해제] entry is safely ignored")
		town_ui._input(_make_key_event(KEY_S)) # 다음 실제 장비 후보로 이동

	# 실제 장비 후보에서 KEY_I -> 2페이지 장비 상세 열기 + 하위 입력 차단 + Q/E/Tab/Space 복귀
	var cand_slot_before: int = town_ui.get_selected_equip_slot_index()
	town_ui._input(_make_key_event(KEY_I))
	_assert(
		detail_ui.is_open()
		and detail_ui.position == Vector2(242.0, 66.0)
		and detail_ui.size == Vector2(810.0, 490.0)
		and not town_ui.get_status_equip_panel().visible
		and town_ui.get_standing_portrait_ui().visible
		and town_ui.get_party_bar_ui().visible
		and town_ui.get_top_nav_hint_text() == String(tr_fn.call("UI_NAV_EQUIP_DETAIL_P1")),
		"[18/TownEquip] KEY_I opens 810x490 detail panel over StandingPortraitUI & PartyBarUI with UI_NAV_EQUIP_DETAIL_P1"
	)

	# 상세 열린 상태에서 W/S/Enter 입력 차단 + Tab/E/Tab 페이지 & 매트릭스 동작
	town_ui._input(_make_key_event(KEY_S))
	town_ui._input(_make_key_event(KEY_ENTER))
	town_ui._input(_make_key_event(KEY_TAB))
	_assert(
		town_ui.get_selected_equip_slot_index() == cand_slot_before
		and detail_ui.is_open()
		and detail_ui.is_conditions_expanded(),
		"[18/TownEquip] Detail panel blocks underlying W/S/Enter and toggles Page 1 conditions matrix on Tab"
	)
	town_ui._input(_make_key_event(KEY_E))
	town_ui._input(_make_key_event(KEY_TAB))
	_assert(
		detail_ui.get_current_page() == EquipmentDetailPanelUI.Page.AFFINITY
		and not detail_ui.is_conditions_expanded()
		and detail_ui.is_race_expanded()
		and town_ui.get_top_nav_hint_text() == String(tr_fn.call("UI_NAV_EQUIP_DETAIL_P2")),
		"[18/TownEquip] E switches detail panel to Page 2 (UI_NAV_EQUIP_DETAIL_P2) and Tab expands 16-race 8x2 grid"
	)

	# 실시간 언어 전환(ko -> en) 0px 레이아웃 시프트 검증 (상세 패널 열린 상태)
	var detail_metrics_ko: Dictionary = detail_ui.get_layout_metrics()
	if loc != null:
		loc.call("set_locale", "en")
	else:
		TranslationServer.set_locale("en")
	await process_frame
	var detail_metrics_en: Dictionary = detail_ui.get_layout_metrics()
	_assert(
		detail_metrics_ko == detail_metrics_en
		and town_ui.get_top_nav_hint_text() == String(tr_fn.call("UI_NAV_EQUIP_DETAIL_P2")),
		"[18/i18n] Live ko -> en switch while detail panel is open produces 0px layout shift & re-translates top nav"
	)
	if loc != null:
		loc.call("set_locale", "ko")
	else:
		TranslationServer.set_locale("ko")
	await process_frame

	# is_transitioning 가드 검증
	gs.set_transitioning(true)
	town_ui._input(_make_key_event(KEY_SPACE))
	town_ui._input(_make_key_event(KEY_I))
	_assert(detail_ui.is_open(), "[18/Guard] is_transitioning blocks Space/I closing EquipmentDetailPanelUI")
	gs.set_transitioning(false)

	# Space로 상세 닫기 -> 직전 후보 포커스 및 상단 네비게이션 완벽 복구
	town_ui._input(_make_key_event(KEY_SPACE))
	_assert(
		not detail_ui.is_open()
		and town_ui.get_status_equip_panel().visible
		and town_ui.get_equip_focus_pane() == 1
		and town_ui.get_top_nav_hint_text() == String(tr_fn.call("UI_NAV_EQUIP_CANDIDATE")),
		"[18/TownEquip] Space closes detail panel cleanly and restores equip panel, focus pane, and top nav"
	)

	# 5. CampUI 통합 검증 (상단 바 동적 전환 + 인벤토리 장비 비교 바 + 공용 EquipmentDetailPanelUI)
	pm.party_inventory.clear()
	pm.party_inventory.add_item_instance("item_iron_sword", gs.data_db, 1, true)
	pm.party_inventory.add_item_instance("item_healing_herb", gs.data_db, 2, true)
	player.enter_dungeon(MapData.START_FLOOR)
	await process_frame

	camp_ui._input(_make_key_event(KEY_C))     # CAMP_MAIN
	camp_ui._input(_make_key_event(KEY_S))     # 1
	camp_ui._input(_make_key_event(KEY_S))     # 2: status
	camp_ui._input(_make_key_event(KEY_ENTER)) # CAMP_STATUS_SELECT
	camp_ui._input(_make_key_event(KEY_ENTER)) # CAMP_STATUS_VIEW (P1)
	var camp_hint_p1: String = camp_ui.get_top_nav_hint_text()
	camp_ui._input(_make_key_event(KEY_E))     # P2
	var camp_hint_p2: String = camp_ui.get_top_nav_hint_text()
	_assert(
		camp_hint_p1 == String(tr_fn.call("UI_NAV_STATUS_P1"))
		and camp_hint_p2 == String(tr_fn.call("UI_NAV_STATUS_P2")),
		"[18/CampUI] Camp StatusPanelUI dynamically updates top nav P1 <-> P2"
	)
	camp_ui._input(_make_key_event(KEY_SPACE)) # CAMP_STATUS_SELECT
	camp_ui._input(_make_key_event(KEY_SPACE)) # CAMP_MAIN

	camp_ui._input(_make_key_event(KEY_S))     # 3: [스펠]
	camp_ui._input(_make_key_event(KEY_S))     # 4: [인벤토리]
	camp_ui._input(_make_key_event(KEY_ENTER)) # CAMP_INVENTORY (idx 0 = item_iron_sword)
	var c_cmp: EquipmentCompareBarUI = camp_ui.get_equipment_compare_bar_ui()
	var c_detail: EquipmentDetailPanelUI = camp_ui.get_equipment_detail_panel_ui()
	_assert(
		c_cmp != null
		and c_cmp.visible
		and camp_ui.get_top_nav_hint_text() == String(tr_fn.call("UI_NAV_CAMP_INV_EQUIP")),
		"[18/CampUI] Camp inventory shows EquipmentCompareBarUI & UI_NAV_CAMP_INV_EQUIP on equipment item"
	)

	camp_ui._input(_make_key_event(KEY_I))
	_assert(
		c_detail.is_open()
		and c_detail.get_script() == detail_ui.get_script()
		and c_detail.position == Vector2(242.0, 66.0)
		and c_detail.size == Vector2(810.0, 490.0)
		and camp_ui.get_top_nav_hint_text() == String(tr_fn.call("UI_NAV_EQUIP_DETAIL_P1")),
		"[18/CampUI] KEY_I in Camp inventory opens shared 810x490 EquipmentDetailPanelUI"
	)
	camp_ui._input(_make_key_event(KEY_E))
	_assert(
		camp_ui.get_top_nav_hint_text() == String(tr_fn.call("UI_NAV_EQUIP_DETAIL_P2")),
		"[18/CampUI] E switches Camp EquipmentDetailPanelUI to Page 2 & updates top nav"
	)
	camp_ui._input(_make_key_event(KEY_I))
	_assert(
		not c_detail.is_open() and camp_ui.get_inventory_panel().visible,
		"[18/CampUI] Second KEY_I closes Camp EquipmentDetailPanelUI back to inventory"
	)

	# 소모품(idx 1) 선택 시 비교 바 숨김 & KEY_I 무시
	camp_ui._input(_make_key_event(KEY_S))
	camp_ui._input(_make_key_event(KEY_I))
	_assert(
		not c_cmp.visible
		and not c_detail.is_open()
		and camp_ui.get_top_nav_hint_text() == String(tr_fn.call("UI_CAMP_HINT_INVENTORY")),
		"[18/CampUI] Consumable hides compare bar, switches top nav back to UI_CAMP_HINT_INVENTORY, and ignores KEY_I"
	)

	main.queue_free()
	await process_frame
	if loc != null:
		loc.call("set_locale", prev_locale)
	else:
		TranslationServer.set_locale(prev_locale)


## =========================================================
## SPEC-19 자동화 테스트 스위트 (73 ~ 78)
## =========================================================

## 73. SPEC-19 SpellDetailViewModel MAX 4 계통/슬롯 상한, 심플 잔여 표기, 설명 훅, DataDB Bool 검증
func test_spec19_spell_detail_vm_max4_and_desc_hook() -> void:
	print("-- test_spec19_spell_detail_vm_max4_and_desc_hook --")
	var db: DataDB = DataDB.new()
	_assert(db.load_all() == OK and db.validate_all().is_empty(), "[19/DB] Master DataDB including spells usable_in_camp/usable_in_town loads cleanly")

	var loc: Node = root.get_node_or_null("LocalizationManager")
	var tr_fn: Callable = func(k: String) -> String:
		if loc != null:
			return String(loc.call("t", k))
		return TranslationServer.translate(k)

	# 1. 마스터 데이터 13개 주문에 usable_in_camp / usable_in_town bool 명시 검증
	var all_have_flags: bool = true
	for sp_raw: Variant in db.get_all_spells():
		var sp: Dictionary = sp_raw as Dictionary
		if not (sp.has("usable_in_camp") and sp["usable_in_camp"] is bool and sp.has("usable_in_town") and sp["usable_in_town"] is bool):
			all_have_flags = false
			break
	_assert(all_have_flags and db.get_all_spells().size() == 13, "[19/DB] All 13 master spells define explicit bool usable_in_camp and usable_in_town")

	# 2. DataDB._validate_spells() 비-bool 타입 오류 탐지 검증
	var bad_db: DataDB = DataDB.new()
	bad_db.load_all()
	var bad_sp: Dictionary = (bad_db._spells["spell_minor_heal"] as Dictionary).duplicate(true)
	bad_sp["usable_in_town"] = "yes"
	bad_db._spells["spell_minor_heal"] = bad_sp
	var bad_errs: Array[String] = bad_db.validate_all()
	var caught_bool_err: bool = false
	for e: String in bad_errs:
		if e.contains("'usable_in_town' must be a bool"):
			caught_bool_err = true
			break
	_assert(caught_bool_err, "[19/DB] DataDB._validate_spells catches non-bool usable_in_town field")

	# 3. MAX_SPELL_SCHOOLS = 4 및 MAX_SPELLS_PER_TIER = 4 상한, 심플 잔여 횟수 포맷 검증
	var ch: CharacterData = _make_test_char("spec19_c1", "에리나", 60)
	ch.spell_slots = {
		"school_a": {1: {"current": 4, "max": 6}, 2: {"current": 2, "max": 3}},
		"school_b": {1: {"current": 3, "max": 4}, 3: {"current": 1, "max": 2}},
		"school_c": {1: {"current": 2, "max": 2}},
		"school_d": {1: {"current": 1, "max": 1}},
		"school_e": {1: {"current": 5, "max": 5}}, # 5번째 계통 -> MAX 4로 제한
	}
	# 합성 DB에 Tier 1 주문 5개 등록하여 MAX_SPELLS_PER_TIER=4 검증
	var syn_db: DataDB = DataDB.new()
	syn_db.load_all()
	for k: int in range(1, 6):
		var sid: String = "spell_syn_t1_%d" % k
		syn_db._spells[sid] = {
			"id": sid,
			"name_key": "SPELL_MINOR_HEAL_NAME",
			"desc_key": "SPELL_MINOR_HEAL_DESC",
			"school_id": "school_b",
			"tier": 1,
			"usable_in": ["combat", "camp"],
			"usable_in_camp": true,
			"usable_in_town": true,
			"target_scope": "single_ally",
			"effect_type": "hp_heal",
			"base_power": 10.0,
		}
		ch.learn_spell(sid)

	var vm: Dictionary = SpellDetailViewModel.build(ch, syn_db, "town", SpellSystem.new())
	var schools: Array = vm.get("schools", []) as Array
	_assert(schools.size() == SpellDetailViewModel.MAX_SPELL_SCHOOLS, "[19/VM] SpellDetailViewModel caps displayed schools to MAX_SPELL_SCHOOLS (4)")

	var school_b_entry: Dictionary = {}
	var school_a_entry: Dictionary = {}
	for sc: Variant in schools:
		var sc_d: Dictionary = sc as Dictionary
		if String(sc_d.get("school_id", "")) == "school_b":
			school_b_entry = sc_d
		elif String(sc_d.get("school_id", "")) == "school_a":
			school_a_entry = sc_d

	var arcane_line: String = String(school_a_entry.get("formatted_line", ""))
	_assert(
		arcane_line == "4 / 2 / 0 / 0 / 0 / 0 / 0"
		and not arcane_line.contains("T1:")
		and not arcane_line.contains("4/6"),
		"[19/VM] Tier counts line outputs pure remaining counts only ('4 / 2 / 0 / 0 / 0 / 0 / 0')"
	)
	var school_b_tiers: Array = school_b_entry.get("tier_spells", []) as Array
	var school_b_t1: Array = school_b_tiers[0] as Array if not school_b_tiers.is_empty() else []
	_assert(school_b_t1.size() == SpellDetailViewModel.MAX_SPELLS_PER_TIER, "[19/VM] Tier spell list caps to MAX_SPELLS_PER_TIER (4)")

	# 4. format_spell_description() 단일 진입점 훅 검증 (CSV desc_key 원문 반환)
	var heal_def: Dictionary = db.get_spell("spell_minor_heal")
	var expected_desc: String = String(tr_fn.call(String(heal_def.get("desc_key", ""))))
	var hooked_desc: String = SpellDetailViewModel.format_spell_description(heal_def, ch, tr_fn)
	_assert(
		not expected_desc.is_empty() and hooked_desc == expected_desc,
		"[19/VM] format_spell_description() returns raw localized desc_key text cleanly"
	)


## 74. SPEC-19 거점(TOWN) vs 캠프(CAMP) 컨텍스트 활성/비활성 및 폴백 규칙 검증
func test_spec19_town_vs_camp_context_activation() -> void:
	print("-- test_spec19_town_vs_camp_context_activation --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var sp_sys: SpellSystem = SpellSystem.new()

	var caster: CharacterData = _make_test_char("spec19_ctx", "세라", 80)
	caster.spell_slots = {
		"school_b": {1: {"current": 3, "max": 3}},
		"school_a": {1: {"current": 3, "max": 3}, 3: {"current": 2, "max": 2}},
	}
	caster.learn_spell("spell_minor_heal")   # school_b T1: usable_in_town=true, usable_in_camp=true
	caster.learn_spell("spell_escape_warp")  # school_a T3: usable_in_town=false, usable_in_camp=true (캠프 전용)
	caster.learn_spell("spell_fire_bolt")    # school_a T1: usable_in_town=false, usable_in_camp=false (전투 전용)

	var d_heal: Dictionary = db.get_spell("spell_minor_heal")
	var d_warp: Dictionary = db.get_spell("spell_escape_warp")
	var d_fire: Dictionary = db.get_spell("spell_fire_bolt")

	_assert(
		sp_sys.can_cast_in_context(caster, d_heal, "town")
		and sp_sys.can_cast_in_context(caster, d_heal, "camp"),
		"[19/Context] Healing spell is active in BOTH Town and Camp contexts"
	)
	_assert(
		not sp_sys.can_cast_in_context(caster, d_warp, "town")
		and sp_sys.can_cast_in_context(caster, d_warp, "camp"),
		"[19/Context] Camp-only spell (spell_escape_warp) is DISABLED in Town and ACTIVE in Camp"
	)
	_assert(
		not sp_sys.can_cast_in_context(caster, d_fire, "town")
		and not sp_sys.can_cast_in_context(caster, d_fire, "camp"),
		"[19/Context] Combat-only spell (spell_fire_bolt) is DISABLED in both Town and Camp"
	)

	# 태그 키 검증
	var tag_heal: Dictionary = SpellDetailViewModel.get_context_tag_info(d_heal)
	var tag_warp: Dictionary = SpellDetailViewModel.get_context_tag_info(d_warp)
	var tag_fire: Dictionary = SpellDetailViewModel.get_context_tag_info(d_fire)
	_assert(
		String(tag_heal.get("key", "")) == "UI_SPELL_TAG_TOWN_CAMP"
		and String(tag_warp.get("key", "")) == "UI_SPELL_TAG_CAMP_ONLY"
		and String(tag_fire.get("key", "")) == "UI_SPELL_TAG_COMBAT_ONLY",
		"[19/Context] Context tag classification maps town+camp, camp-only, and combat-only accurately"
	)

	# 미습득 / 슬롯 0 / 사망 시전자 비활성 검증
	var d_purify: Dictionary = db.get_spell("spell_purify")
	_assert(not sp_sys.can_cast_in_context(caster, d_purify, "town"), "[19/Context] Unlearned spell cannot be cast")

	caster.spell_slots["school_b"][1]["current"] = 0
	_assert(not sp_sys.can_cast_in_context(caster, d_heal, "camp"), "[19/Context] 0 remaining slots disables spell immediately")
	caster.spell_slots["school_b"][1]["current"] = 2

	caster.set_dead()
	_assert(not sp_sys.can_cast_in_context(caster, d_heal, "town"), "[19/Context] Dead caster cannot cast any out-of-combat spell")

	# 필드 미기재 폴백 규칙 검증
	var legacy_heal: Dictionary = {"id": "leg_heal", "effect_type": "hp_heal", "usable_in": ["combat", "camp"]}
	var legacy_warp: Dictionary = {"id": "leg_warp", "effect_type": "warp", "usable_in": ["camp"]}
	var legacy_atk: Dictionary = {"id": "leg_atk", "effect_type": "element_damage", "usable_in": ["combat"]}
	_assert(
		SpellSystem.is_spell_usable_in_town(legacy_heal) and SpellSystem.is_spell_usable_in_camp(legacy_heal)
		and not SpellSystem.is_spell_usable_in_town(legacy_warp) and SpellSystem.is_spell_usable_in_camp(legacy_warp)
		and not SpellSystem.is_spell_usable_in_town(legacy_atk) and not SpellSystem.is_spell_usable_in_camp(legacy_atk),
		"[19/Context] Fallback rules safely infer camp/town usability when explicit bool fields are omitted"
	)


## 75. SPEC-19 비전투 주문 직접 시전(회복/부활/슬롯 소진/무효 대상/forgets_on_use) 검증
func test_spec19_out_of_combat_heal_cast_and_slot_depletion() -> void:
	print("-- test_spec19_out_of_combat_heal_cast_and_slot_depletion --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var sp_sys: SpellSystem = SpellSystem.new()

	var cleric: CharacterData = _make_test_char("spec19_cleric", "클레릭", 70)
	cleric.level = 5
	cleric.stats["pie"] = 16
	cleric.spell_slots = {
		"school_b": {
			1: {"current": 1, "max": 2},
			4: {"current": 1, "max": 1},
			7: {"current": 2, "max": 2},
		}
	}
	cleric.learn_spell("spell_minor_heal")
	cleric.learn_spell("spell_revive_grace")
	cleric.learn_spell("spell_miracle_heal")

	var warrior: CharacterData = _make_test_char("spec19_war", "전사", 100)
	warrior.chp = 20

	# 1. 거점에서 단일 회복 시전 -> HP 회복(mhp 상한) + 슬롯 1 -> 0 소진 + 재시전 불가
	var res1: Dictionary = sp_sys.cast_out_of_combat(cleric, [warrior] as Array[CharacterData], "spell_minor_heal", db, "town")
	_assert(
		bool(res1.get("success", false))
		and int(res1.get("total_healed", 0)) > 0
		and warrior.chp > 20 and warrior.chp <= warrior.mhp
		and int(cleric.get_spell_slot("school_b", 1).get("current", -1)) == 0
		and not sp_sys.can_cast_in_context(cleric, db.get_spell("spell_minor_heal"), "town"),
		"[19/Cast] Single heal restores HP, depletes tier slot to 0, and immediately disables further casts"
	)

	# 2. 사망 아군에게 hp_heal 시도 -> 실패(no_valid_target), 슬롯 미소비
	cleric.spell_slots["school_b"][1]["current"] = 2
	warrior.set_dead()
	var res_dead_heal: Dictionary = sp_sys.cast_out_of_combat(cleric, [warrior] as Array[CharacterData], "spell_minor_heal", db, "camp")
	_assert(
		not bool(res_dead_heal.get("success", true))
		and String(res_dead_heal.get("reason", "")) == "no_valid_target"
		and int(cleric.get_spell_slot("school_b", 1).get("current", -1)) == 2,
		"[19/Cast] Casting hp_heal on dead ally fails cleanly without consuming spell slot"
	)

	# 3. 사망 아군에게 부활 주문(spell_revive_grace, Tier 4) 시전 -> 부활 성공 + Tier 4 슬롯 소모
	var res_rev: Dictionary = sp_sys.cast_out_of_combat(cleric, [warrior] as Array[CharacterData], "spell_revive_grace", db, "camp")
	_assert(
		bool(res_rev.get("success", false))
		and int(res_rev.get("revived_count", 0)) == 1
		and warrior.is_alive() and warrior.chp >= 1
		and int(cleric.get_spell_slot("school_b", 4).get("current", -1)) == 0,
		"[19/Cast] Revive spell revives dead ally and consumes Tier 4 slot"
	)

	# 4. forgets_on_use(spell_miracle_heal) 전체 회복 -> 최대 슬롯 영구 -1
	warrior.chp = 10
	cleric.chp = 20
	var res_mir: Dictionary = sp_sys.cast_out_of_combat(cleric, [cleric, warrior] as Array[CharacterData], "spell_miracle_heal", db, "town")
	var t7_slot: Dictionary = cleric.get_spell_slot("school_b", 7)
	_assert(
		bool(res_mir.get("success", false))
		and warrior.chp > 10 and cleric.chp > 20
		and int(t7_slot.get("current", -1)) == 1
		and int(t7_slot.get("max", -1)) == 1,
		"[19/Cast] Party-wide forgets_on_use heal restores all allies and permanently decrements max slot"
	)


## 76. SPEC-19 SpellDetailPanelUI 고정 기하, 3단계 포커스 흐름, 비활성 주문 열람, 한/영 0px 시프트 검증
func test_spec19_spell_detail_panel_ui_3stage_flow_and_locale() -> void:
	print("-- test_spec19_spell_detail_panel_ui_3stage_flow_and_locale --")
	var db: DataDB = DataDB.new()
	db.load_all()
	var loc: Node = root.get_node_or_null("LocalizationManager")
	var prev_locale: String = TranslationServer.get_locale()
	if loc != null:
		loc.call("set_locale", "ko")
	else:
		TranslationServer.set_locale("ko")

	var caster: CharacterData = _make_test_char("spec19_ui_c", "마법사", 70)
	caster.stats["pie"] = 15
	caster.stats["int"] = 15
	caster.spell_slots = {
		"school_b": {1: {"current": 2, "max": 3}},
		"school_a": {1: {"current": 2, "max": 2}, 3: {"current": 1, "max": 1}},
	}
	caster.learn_spell("spell_minor_heal")  # school_b T1 (active in town)
	caster.learn_spell("spell_fire_bolt")   # school_a T1 (disabled in town)
	caster.learn_spell("spell_escape_warp") # school_a T3 (disabled in town, active in camp)

	var ally: CharacterData = _make_test_char("spec19_ui_a", "동료", 100)
	ally.chp = 35
	var party: Array[CharacterData] = [caster, ally, null, null, null, null]

	var panel: SpellDetailPanelUI = SpellDetailPanelUI.new()
	root.add_child(panel)
	await process_frame
	panel.setup(SpellDetailPanelUI.Context.TOWN, null)
	panel.set_character(caster, db, party, SpellSystem.new(), true)

	var m_ko: Dictionary = panel.get_layout_metrics()
	_assert(
		m_ko["position"] == Vector2(242.0, 66.0)
		and m_ko["size"] == Vector2(810.0, 490.0)
		and m_ko["stocks_size"] == Vector2(778.0, 172.0)
		and m_ko["list_size"] == Vector2(300.0, 238.0)
		and m_ko["desc_size"] == Vector2(466.0, 238.0)
		and panel.get_school_rows().size() == 4
		and panel.get_spell_slot_rows().size() == 4,
		"[19/PanelUI] SpellDetailPanelUI matches fixed 810x490 geometry, 3 cards, and MAX 4 fixed rows/slots"
	)

	var vis_txt: String = panel.get_visible_text()
	_assert(
		not vis_txt.contains("T1:")
		and not vis_txt.contains("[T1]")
		and not vis_txt.contains("1~7단계 슬롯")
		and vis_txt.contains("2 / 0 / 0 / 0 / 0 / 0 / 0"),
		"[19/PanelUI] Stocks & list render pure remaining counts and pure spell names without legacy prefixes"
	)

	# 3단계 상태 머신 추적용 시그널 플래그
	var switch_deltas: Array[int] = []
	var target_changes: Array[int] = []
	var cast_count: Array[int] = [0]
	var closed_flag: Array[bool] = [false]
	panel.party_switch_requested.connect(func(d: int) -> void: switch_deltas.append(d))
	panel.target_cursor_changed.connect(func(idx: int) -> void: target_changes.append(idx))
	panel.spell_cast_completed.connect(func(_r: Dictionary, _c: CharacterData, _t: Array[CharacterData]) -> void: cast_count[0] += 1)
	panel.closed.connect(func() -> void: closed_flag[0] = true)

	# 1) TIER_SELECT: Q/E는 party_switch_requested 방출, 비어있는 티어(T2) Enter는 무시
	panel.handle_key_code(KEY_E)
	panel.handle_key_code(KEY_Q)
	_assert(switch_deltas == [1, -1], "[19/PanelUI] Q/E in TIER_SELECT emits party_switch_requested(-1/+1)")

	# 현재 포커스된 계통(arcane 정렬 첫 번째)의 T1에서 T2(빈 티어)로 이동 -> Enter 무시 확인
	panel.handle_key_code(KEY_D) # T2 (empty)
	panel.handle_key_code(KEY_ENTER)
	_assert(panel.get_sub_state() == SpellDetailPanelUI.SubState.TIER_SELECT, "[19/PanelUI] Enter on empty tier stays in TIER_SELECT")
	panel.handle_key_code(KEY_A) # back to T1 (arcane: spell_fire_bolt -> disabled)

	# 2) SPELL_SELECT 진입: 비활성 주문(화염탄)에도 포커스 이동하여 상세 설명·태그 열람 가능, Enter는 무시, Q/E는 잠금
	panel.handle_key_code(KEY_ENTER)
	var desc_fire: String = panel.get_description_text()
	var tag_fire: String = panel.get_description_tag_text()
	var switches_before_lock: int = switch_deltas.size()
	panel.handle_key_code(KEY_E)
	panel.handle_key_code(KEY_ENTER) # disabled spell -> must ignore
	_assert(
		panel.get_sub_state() == SpellDetailPanelUI.SubState.SPELL_SELECT
		and not desc_fire.is_empty()
		and tag_fire == "전투 전용"
		and switch_deltas.size() == switches_before_lock
		and cast_count[0] == 0,
		"[19/PanelUI] Disabled spell in SPELL_SELECT shows description & combat-only tag, blocks Enter & Q/E"
	)

	# Space -> TIER_SELECT 복귀 -> S로 divine 계통 이동 -> Enter(SPELL_SELECT) -> Enter(TARGET_SELECT)
	panel.handle_key_code(KEY_SPACE)
	_assert(panel.get_sub_state() == SpellDetailPanelUI.SubState.TIER_SELECT, "[19/PanelUI] Space returns from SPELL_SELECT to TIER_SELECT")
	panel.handle_key_code(KEY_S) # divine
	panel.handle_key_code(KEY_ENTER) # SPELL_SELECT (spell_minor_heal)
	_assert(
		panel.get_sub_state() == SpellDetailPanelUI.SubState.SPELL_SELECT
		and panel.get_description_tag_text() == "거점·캠프",
		"[19/PanelUI] Active heal spell displays town/camp tag in description card"
	)

	# 3) TARGET_SELECT: 기본 포커스 부상 아군(slot 1), Space는 시전 없이 복귀, Enter는 시전 + HP/슬롯 즉시 갱신
	panel.handle_key_code(KEY_ENTER) # TARGET_SELECT
	_assert(
		panel.get_sub_state() == SpellDetailPanelUI.SubState.TARGET_SELECT
		and panel.get_selected_target_slot() == 1,
		"[19/PanelUI] Entering TARGET_SELECT auto-focuses most injured ally (slot 1)"
	)
	panel.handle_key_code(KEY_SPACE) # cancel without cast
	_assert(
		panel.get_sub_state() == SpellDetailPanelUI.SubState.SPELL_SELECT
		and cast_count[0] == 0 and ally.chp == 35,
		"[19/PanelUI] Space in TARGET_SELECT cancels back to SPELL_SELECT without casting"
	)

	panel.handle_key_code(KEY_ENTER) # TARGET_SELECT again
	panel.handle_key_code(KEY_A)     # move to slot 0
	panel.handle_key_code(KEY_D)     # move back to slot 1
	panel.handle_key_code(KEY_ENTER) # cast on ally!
	_assert(
		panel.get_sub_state() == SpellDetailPanelUI.SubState.SPELL_SELECT
		and cast_count[0] == 1
		and ally.chp > 35
		and int(caster.get_spell_slot("school_b", 1).get("current", -1)) == 1
		and panel.get_visible_text().contains("1 / 0 / 0 / 0 / 0 / 0 / 0"),
		"[19/PanelUI] Confirming TARGET_SELECT casts heal, updates ally HP & slot count immediately, returns to SPELL_SELECT"
	)

	# 4) 실시간 한/영 전환 0px 레이아웃 시프트 검증
	if loc != null:
		loc.call("set_locale", "en")
	else:
		TranslationServer.set_locale("en")
	await process_frame
	var m_en: Dictionary = panel.get_layout_metrics()
	_assert(
		m_ko == m_en and panel.get_description_tag_text() == "Town · Camp",
		"[19/i18n] Live ko -> en switch on SpellDetailPanelUI has 0px layout shift and updates localized tags"
	)

	# TIER_SELECT에서 Space -> closed 시그널
	panel.handle_key_code(KEY_SPACE) # TIER_SELECT
	panel.handle_key_code(KEY_SPACE) # closed
	_assert(closed_flag[0], "[19/PanelUI] Space in TIER_SELECT emits closed signal")

	panel.queue_free()
	await process_frame
	if loc != null:
		loc.call("set_locale", prev_locale)
	else:
		TranslationServer.set_locale(prev_locale)


## 77. SPEC-19 CampUI 상태/스펠 메뉴 분리 및 TownUI/CampUI 100% 공용 SpellDetailPanelUI E2E 검증
func test_spec19_camp_status_spell_split_and_town_shared_integration() -> void:
	print("-- test_spec19_camp_status_spell_split_and_town_shared_integration --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "[19/E2E] main.tscn loaded for SPEC-19 integration test")
		return
	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame

	var loc: Node = root.get_node_or_null("LocalizationManager")
	var prev_locale: String = TranslationServer.get_locale()
	if loc != null:
		loc.call("set_locale", "ko")
	else:
		TranslationServer.set_locale("ko")
	var tr_fn: Callable = func(k: String) -> String:
		if loc != null:
			return String(loc.call("t", k))
		return TranslationServer.translate(k)

	var gs: GameState = main.get_node("GameState") as GameState
	var pm: PartyManager = main.get_node("PartyManager") as PartyManager
	var player: Node = main.get_node("PlayerController")
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var camp_ui: Control = main.get_node("DebugHUD/CampUI") as Control

	# 파티원 0번을 치유(school_b T1) + 화염탄(school_a T1) + 캠프전용 워프(school_a T3) 시전자로 구성, 파티원 1번 부상 설정
	var caster: CharacterData = pm.get_member_at(0)
	var injured: CharacterData = pm.get_member_at(1)
	caster.spell_slots = {
		"school_b": {1: {"current": 3, "max": 3}},
		"school_a": {1: {"current": 2, "max": 2}, 3: {"current": 2, "max": 2}},
	}
	caster.learned_spells.clear()
	caster.learn_spell("spell_fire_bolt")
	caster.learn_spell("spell_escape_warp")
	caster.learn_spell("spell_minor_heal")
	injured.chp = maxi(1, injured.mhp - 25)
	var hp_before_town_heal: int = injured.chp

	# 1. TownUI: 주점 -> 상태 -> slot 0 -> [스펠] 진입 (auto-focus: school_a T1)
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_MAIN
	town_ui._input(_make_key_event(KEY_S))     # 1
	town_ui._input(_make_key_event(KEY_S))     # 2: 상태
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_SELECT
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_RESULT
	town_ui._input(_make_key_event(KEY_ENTER)) # TAVERN_STATUS_SPELLS (Context.TOWN)

	var town_sp: SpellDetailPanelUI = town_ui.get_spell_detail_panel_ui()
	_assert(
		town_sp != null
		and town_sp.visible
		and town_sp.get_context() == SpellDetailPanelUI.Context.TOWN
		and town_ui.get_top_nav_hint_text() == String(tr_fn.call("UI_NAV_SPELL_TIER")),
		"[19/TownE2E] TownUI [Spells] opens SpellDetailPanelUI(TOWN) with UI_NAV_SPELL_TIER"
	)

	# TownUI에서 school_b(index 1) T1 선택 -> SPELL_SELECT(UI_NAV_SPELL_LIST) -> TARGET_SELECT(UI_NAV_SPELL_TARGET) -> 회복 시전
	town_ui._input(_make_key_event(KEY_S))     # school_b (T1)
	town_ui._input(_make_key_event(KEY_ENTER)) # SPELL_SELECT
	var nav_list_town: String = town_ui.get_top_nav_hint_text()
	town_ui._input(_make_key_event(KEY_ENTER)) # TARGET_SELECT (auto-focus injured slot 1)
	var nav_tgt_town: String = town_ui.get_top_nav_hint_text()

	# is_transitioning 가드 검증 (전환 중 시전 차단)
	gs.set_transitioning(true)
	town_ui._input(_make_key_event(KEY_ENTER))
	_assert(injured.chp == hp_before_town_heal, "[19/TownE2E] is_transitioning blocks spell cast in TownUI")
	gs.set_transitioning(false)

	town_ui._input(_make_key_event(KEY_ENTER)) # execute heal in town!
	_assert(
		nav_list_town == String(tr_fn.call("UI_NAV_SPELL_LIST"))
		and nav_tgt_town == String(tr_fn.call("UI_NAV_SPELL_TARGET"))
		and injured.chp > hp_before_town_heal
		and int(caster.get_spell_slot("school_b", 1).get("current", -1)) == 2
		and town_ui.get_top_nav_hint_text() == String(tr_fn.call("UI_NAV_SPELL_LIST")),
		"[19/TownE2E] TownUI 3-stage spell cast updates top nav, heals ally HP immediately, and decrements slot"
	)

	# 2. 던전 진입 -> CampUI 6종 분리 메뉴 검증 (상태 index 2 / 스펠 index 3)
	player.enter_dungeon(MapData.START_FLOOR)
	await process_frame

	injured.chp = maxi(1, injured.mhp - 25)
	var hp_before_camp_heal: int = injured.chp

	camp_ui._input(_make_key_event(KEY_C)) # CAMP_MAIN
	var c_btns: Array = camp_ui.get_left_menu_buttons()
	_assert(
		c_btns.size() == 6
		and (c_btns[2] as Button).text.contains("상태") and not (c_btns[2] as Button).text.contains("스펠")
		and (c_btns[3] as Button).text.contains("스펠"),
		"[19/CampE2E] CampUI left menu splits combined entry into separate [상태](2) and [스펠](3)"
	)

	# index 2: [상태] -> StatusPanelUI 공유 검증
	camp_ui._input(_make_key_event(KEY_S))     # 1
	camp_ui._input(_make_key_event(KEY_S))     # 2: [상태]
	camp_ui._input(_make_key_event(KEY_ENTER)) # CAMP_STATUS_SELECT
	camp_ui._input(_make_key_event(KEY_ENTER)) # CAMP_STATUS_VIEW
	_assert(
		int(camp_ui.get_screen_state()) == 3
		and camp_ui.get_status_panel_ui().visible
		and camp_ui.get_status_panel_ui().get_script() == town_ui.get_status_panel_ui().get_script(),
		"[19/CampE2E] Camp [상태] opens shared StatusPanelUI"
	)
	camp_ui._input(_make_key_event(KEY_SPACE)) # CAMP_STATUS_SELECT
	camp_ui._input(_make_key_event(KEY_SPACE)) # CAMP_MAIN

	# index 3: [스펠] -> CAMP_SPELL_SELECT (6) -> CAMP_SPELL_VIEW (7) -> TownUI와 100% 동일 SpellDetailPanelUI 스크립트 공유
	camp_ui._input(_make_key_event(KEY_S))     # 3: [스펠]
	camp_ui._input(_make_key_event(KEY_ENTER)) # CAMP_SPELL_SELECT (6)
	_assert(int(camp_ui.get_screen_state()) == 6, "[19/CampE2E] Camp [스펠] enters CAMP_SPELL_SELECT (6)")
	camp_ui._input(_make_key_event(KEY_ENTER)) # CAMP_SPELL_VIEW (7)

	var camp_sp: SpellDetailPanelUI = camp_ui.get_spell_detail_panel_ui()
	_assert(
		int(camp_ui.get_screen_state()) == 7
		and camp_sp != null
		and camp_sp.visible
		and camp_sp.get_script() == town_sp.get_script()
		and camp_sp.get_context() == SpellDetailPanelUI.Context.CAMP
		and camp_ui.get_top_nav_hint_text() == String(tr_fn.call("UI_NAV_SPELL_TIER")),
		"[19/CampE2E] Camp [스펠] opens shared SpellDetailPanelUI(CAMP) with UI_NAV_SPELL_TIER"
	)

	# 캠프에서는 school_a T3(spell_escape_warp)가 활성 상태임을 확인 (Town에서는 비활성)
	var warp_camp_ok: bool = false
	for sc_raw: Variant in (camp_sp.get_snapshot().get("schools", []) as Array):
		var sc_d: Dictionary = sc_raw as Dictionary
		if String(sc_d.get("school_id", "")) == "school_a":
			var t_arr: Array = sc_d.get("tier_spells", []) as Array
			var t3_arr: Array = t_arr[2] as Array if t_arr.size() > 2 else []
			if not t3_arr.is_empty():
				warp_camp_ok = bool((t3_arr[0] as Dictionary).get("can_cast", false))
	var warp_town_ok: bool = true
	for sc_raw: Variant in (town_sp.get_snapshot().get("schools", []) as Array):
		var sc_d: Dictionary = sc_raw as Dictionary
		if String(sc_d.get("school_id", "")) == "school_a":
			var t_arr: Array = sc_d.get("tier_spells", []) as Array
			var t3_arr: Array = t_arr[2] as Array if t_arr.size() > 2 else []
			if not t3_arr.is_empty():
				warp_town_ok = bool((t3_arr[0] as Dictionary).get("can_cast", false))
	_assert(
		warp_camp_ok and not warp_town_ok,
		"[19/CampE2E] Same character sees spell_escape_warp ACTIVE in CampUI and DISABLED in TownUI"
	)

	# CampUI에서 school_b T1 회복 주문 3단계 시전 -> 즉시 HP 회복 & 슬롯 감소
	camp_ui._input(_make_key_event(KEY_S))     # school_b (T1)
	camp_ui._input(_make_key_event(KEY_ENTER)) # SPELL_SELECT
	camp_ui._input(_make_key_event(KEY_ENTER)) # TARGET_SELECT
	camp_ui._input(_make_key_event(KEY_ENTER)) # cast heal in camp!
	_assert(
		injured.chp > hp_before_camp_heal
		and int(caster.get_spell_slot("school_b", 1).get("current", -1)) == 1
		and camp_ui.get_top_nav_hint_text() == String(tr_fn.call("UI_NAV_SPELL_LIST")),
		"[19/CampE2E] CampUI 3-stage spell cast heals ally HP immediately and decrements slot"
	)

	# Space 2회로 CAMP_SPELL_VIEW -> CAMP_SPELL_SELECT 복귀 확인
	camp_ui._input(_make_key_event(KEY_SPACE)) # TIER_SELECT
	camp_ui._input(_make_key_event(KEY_SPACE)) # CAMP_SPELL_SELECT (6)
	_assert(int(camp_ui.get_screen_state()) == 6, "[19/CampE2E] Space exits SpellDetailPanelUI cleanly to CAMP_SPELL_SELECT")

	main.queue_free()
	await process_frame
	if loc != null:
		loc.call("set_locale", prev_locale)
	else:
		TranslationServer.set_locale(prev_locale)


## 78. SPEC-19 전역 UI 스크롤바 0개 감사 및 SPEC-18 장비 상세 Tab 매트릭스 정리 검증
func test_spec19_global_no_scrollbar_and_equip_matrix_cleanup() -> void:
	print("-- test_spec19_global_no_scrollbar_and_equip_matrix_cleanup --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_assert(false, "[19/NoScroll] main.tscn loaded for global scrollbar audit")
		return
	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame

	var gs: GameState = main.get_node("GameState") as GameState
	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var camp_ui: Control = main.get_node("DebugHUD/CampUI") as Control

	# 1. TownUI, CampUI, StatusPanelUI, EquipmentDetailPanelUI, SpellDetailPanelUI 전역 노드 트리 스크롤바 감사
	var found_scrolls: Array[String] = []
	_collect_scrollbar_nodes(town_ui, found_scrolls)
	_collect_scrollbar_nodes(camp_ui, found_scrolls)
	_assert(
		found_scrolls.is_empty(),
		"[19/NoScroll] Zero ScrollContainer/VScrollBar/HScrollBar across TownUI, CampUI, StatusPanelUI, EquipmentDetailPanelUI, SpellDetailPanelUI (found=%s)" % [str(found_scrolls)]
	)

	# 2. EquipmentDetailPanelUI Page 1 Tab 매트릭스 정리 검증 (제목 제거, 스크롤바 0개, 성별|성향 1행 2열)
	var eq_ui: EquipmentDetailPanelUI = town_ui.get_equipment_detail_panel_ui()
	var db: DataDB = gs.data_db
	var inst: Dictionary = {
		"instance_id": "spec19_eq_1",
		"item_id": "item_iron_sword",
		"identified": true,
	}
	eq_ui.open_item(inst, db.get_item("item_iron_sword"), db)
	eq_ui.handle_key_code(KEY_TAB) # expand conditions matrix

	var eq_scrolls: Array[String] = []
	_collect_scrollbar_nodes(eq_ui, eq_scrolls)
	var eq_txt: String = eq_ui.get_visible_text()
	var ga_row: Node = eq_ui.find_child("MatrixGenderAlignmentRow", true, false)
	_assert(
		eq_scrolls.is_empty()
		and eq_ui.is_conditions_expanded()
		and not eq_txt.contains("전체 장착 조건 매트릭스")
		and not eq_txt.contains("Full Equip Conditions Matrix")
		and ga_row is HBoxContainer
		and (ga_row as HBoxContainer).get_child_count() == 2,
		"[19/EquipMatrix] Page 1 Tab matrix removes title & ScrollContainer and renders Gender|Alignment 1-row 2-col split"
	)

	eq_ui.close_panel()
	main.queue_free()
	await process_frame


## =========================================================
## SPEC-20 자동화 테스트 스위트 (79 ~ 82)
## =========================================================

## 79. SPEC-20 DungeonEdgePlanner Floor 3 불변량·앵커/정면 방향·완전 결정론적 재현성 검증
func test_spec20_edge_planner_floor3_invariants() -> void:
	print("-- test_spec20_edge_planner_floor3_invariants --")
	var plan: Dictionary = DungeonEdgePlanner.generate(MapData.FOREST_FLOOR)

	var ground: Array = plan.get("ground", []) as Array
	var edges: Array = plan.get("edges", []) as Array
	var counts: Dictionary = plan.get("counts", {}) as Dictionary
	var edge_lookup: Dictionary = plan.get("edge_lookup", {}) as Dictionary

	var floor_cells: int = 0
	var door_cells: int = 0
	for p_raw: Variant in ground:
		var p: Vector2i = p_raw as Vector2i
		var tile: int = MapData.get_tile(p, MapData.FOREST_FLOOR)
		if tile == MapData.TILE_FLOOR:
			floor_cells += 1
		elif tile == MapData.TILE_DOOR:
			door_cells += 1

	_assert(
		ground.size() == 201 and floor_cells == 198 and door_cells == 3,
		"[20/Planner] Floor 3 ground == 201 (floor=%d, door=%d)" % [floor_cells, door_cells]
	)
	_assert(edges.size() == 328, "[20/Planner] Floor 3 exposed edges == 328 (got %d)" % edges.size())

	var c1: int = 0
	var c2: int = 0
	var c3: int = 0
	for wall_key: Variant in counts.keys():
		var cnt: int = int(counts[wall_key])
		if cnt == 1:
			c1 += 1
		elif cnt == 2:
			c2 += 1
		elif cnt == 3:
			c3 += 1
	_assert(
		counts.size() == 175 and c1 == 61 and c2 == 75 and c3 == 39,
		"[20/Planner] Floor 3 wall counts == 175 (1-face=%d, 2-face=%d, 3-face=%d)" % [c1, c2, c3]
	)
	_assert(
		int(counts.get(Vector2i(2, 2), -1)) == 3,
		"[20/Planner] Floor 3 counts[(2,2)] == 3 (got %d)" % int(counts.get(Vector2i(2, 2), -1))
	)

	# 중복 edge_key 0건 + 모든 앵커/정면 방향이 기존 DungeonBuilder 평면 벽 바닥 중심/노멀과 수학적 일치
	var seen_keys: Dictionary = {}
	var dup_keys: int = 0
	var geometry_ok: bool = true
	var area_ok: bool = true
	var expected_normals: Array[Vector3] = [
		Vector3.BACK,    # 0: N wall faces +Z into corridor
		Vector3.LEFT,    # 1: E wall faces -X into corridor
		Vector3.FORWARD, # 2: S wall faces -Z into corridor
		Vector3.RIGHT,   # 3: W wall faces +X into corridor
	]
	var half: float = DungeonEdgePlanner.DEFAULT_TILE_SIZE * 0.5
	for e_raw: Variant in edges:
		var e: Dictionary = e_raw as Dictionary
		var ek: Vector3i = e["edge_key"] as Vector3i
		if seen_keys.has(ek):
			dup_keys += 1
		seen_keys[ek] = true
		if not edge_lookup.has(ek):
			geometry_ok = false

		var p: Vector2i = e["p"] as Vector2i
		var dir_idx: int = int(e["dir"])
		var d: Vector2i = MapData.DIR_VECTORS[dir_idx]
		var xf: Transform3D = e["xf"] as Transform3D
		var expected_origin: Vector3 = Vector3(
			float(p.x) * DungeonEdgePlanner.DEFAULT_TILE_SIZE + float(d.x) * half,
			0.0,
			float(p.y) * DungeonEdgePlanner.DEFAULT_TILE_SIZE + float(d.y) * half
		)
		var expected_front: Vector3 = expected_normals[dir_idx]
		if not xf.origin.is_equal_approx(expected_origin) or not (-xf.basis.z).is_equal_approx(expected_front):
			geometry_ok = false

		var expected_area: Vector2i = Vector2i(floori(float(p.x) / 5.0), floori(float(p.y) / 5.0))
		if (e["area"] as Vector2i) != expected_area:
			area_ok = false

	_assert(
		dup_keys == 0 and edge_lookup.size() == 328,
		"[20/Planner] Zero duplicate edge_keys and edge_lookup size == 328 (dups=%d, lookup=%d)" % [dup_keys, edge_lookup.size()]
	)
	_assert(
		geometry_ok and area_ok,
		"[20/Planner] Every edge origin, -basis.z normal, and 5x5 region matches DungeonBuilder flat walls exactly"
	)

	# 동일 입력 2회 호출 완전 재현성 검증
	var run_a: Dictionary = DungeonEdgePlanner.generate(MapData.FOREST_FLOOR, 2.0, 5, 52, 1.2, [], 3, 2)
	var run_b: Dictionary = DungeonEdgePlanner.generate(MapData.FOREST_FLOOR, 2.0, 5, 52, 1.2, [], 3, 2)
	var deterministic_ok: bool = (
		(run_a["ground"] as Array) == (run_b["ground"] as Array)
		and (run_a["counts"] as Dictionary) == (run_b["counts"] as Dictionary)
		and (run_a["reserved"] as Array) == (run_b["reserved"] as Array)
		and (run_a["edge_lookup"] as Dictionary) == (run_b["edge_lookup"] as Dictionary)
		and (run_a["edges"] as Array).size() == (run_b["edges"] as Array).size()
		and (run_a["trees"] as Array).size() == (run_b["trees"] as Array).size()
	)
	if deterministic_ok:
		var ea_list: Array = run_a["edges"] as Array
		var eb_list: Array = run_b["edges"] as Array
		for i: int in range(ea_list.size()):
			var ea: Dictionary = ea_list[i] as Dictionary
			var eb: Dictionary = eb_list[i] as Dictionary
			if (
				ea["edge_key"] != eb["edge_key"]
				or int(ea["variant"]) != int(eb["variant"])
				or not (ea["xf"] as Transform3D).is_equal_approx(eb["xf"] as Transform3D)
			):
				deterministic_ok = false
				break
	if deterministic_ok:
		var ta_list: Array = run_a["trees"] as Array
		var tb_list: Array = run_b["trees"] as Array
		for i: int in range(ta_list.size()):
			var ta: Dictionary = ta_list[i] as Dictionary
			var tb: Dictionary = tb_list[i] as Dictionary
			if (
				ta["edge_key"] != tb["edge_key"]
				or int(ta["variant"]) != int(tb["variant"])
				or not (ta["xf"] as Transform3D).is_equal_approx(tb["xf"] as Transform3D)
			):
				deterministic_ok = false
				break
	_assert(deterministic_ok, "[20/Planner] Repeated generate() calls with identical arguments are 100% deterministic")


## 80. SPEC-20 DungeonEdgePlanner 벽 칸당 최대 1나무, 문/이벤트/사용자 예약 배제 및 최소 간격 검증
func test_spec20_edge_planner_tree_exclusions_and_spacing() -> void:
	print("-- test_spec20_edge_planner_tree_exclusions_and_spacing --")
	var custom_reserved: Array[Vector2i] = [Vector2i(2, 1), Vector2i(7, 3)]
	var min_spacing: float = 1.2
	var plan: Dictionary = DungeonEdgePlanner.generate(
		MapData.FOREST_FLOOR,
		2.0,
		5,
		100,
		min_spacing,
		custom_reserved,
		2,
		3
	)

	var reserved: Array = plan.get("reserved", []) as Array
	var reserved_set: Dictionary = {}
	for r_raw: Variant in reserved:
		reserved_set[r_raw as Vector2i] = true

	var floor_events: Dictionary = MapData.get_floor_events(MapData.FOREST_FLOOR)
	var all_events_reserved: bool = true
	for ev_key: Variant in floor_events.keys():
		if not reserved_set.has(ev_key):
			all_events_reserved = false
	var all_custom_reserved: bool = reserved_set.has(Vector2i(2, 1)) and reserved_set.has(Vector2i(7, 3))
	_assert(
		all_events_reserved and all_custom_reserved,
		"[20/Trees] Reserved set merges MapData floor events and caller-supplied reserved_cells"
	)

	var trees: Array = plan.get("trees", []) as Array
	_assert(trees.size() > 0, "[20/Trees] Tree planner produces non-empty trees at density=100 (got %d)" % trees.size())

	var seen_walls: Dictionary = {}
	var dup_wall_tree: int = 0
	var door_violations: int = 0
	var reserved_violations: int = 0
	var variant_ok: bool = true
	for t_raw: Variant in trees:
		var t: Dictionary = t_raw as Dictionary
		var wall: Vector2i = t["wall"] as Vector2i
		var p: Vector2i = t["p"] as Vector2i
		if seen_walls.has(wall):
			dup_wall_tree += 1
		seen_walls[wall] = true
		if MapData.is_door(p, MapData.FOREST_FLOOR):
			door_violations += 1
		if reserved_set.has(p):
			reserved_violations += 1
		var expected_var: int = DungeonEdgePlanner.seed_for(MapData.FOREST_FLOOR, wall, int(t["dir"]), 131) % 3
		if int(t.get("variant", -1)) != expected_var:
			variant_ok = false

	_assert(dup_wall_tree == 0, "[20/Trees] At most 1 tree selected per wall cell (duplicates=%d)" % dup_wall_tree)
	_assert(
		door_violations == 0 and reserved_violations == 0,
		"[20/Trees] Zero trees placed on door or reserved/event cells (door=%d, reserved=%d)" % [door_violations, reserved_violations]
	)
	_assert(variant_ok, "[20/Trees] Tree variants follow deterministic salt-131 formula without mutating wall edges")

	# 모든 채택 나무 쌍의 수평 거리 >= min_tree_spacing 검증
	var min_pair_dist: float = INF
	var spacing_violations: int = 0
	for i: int in range(trees.size()):
		var a_org: Vector3 = ((trees[i] as Dictionary)["xf"] as Transform3D).origin
		var a_2d: Vector2 = Vector2(a_org.x, a_org.z)
		for j: int in range(i + 1, trees.size()):
			var b_org: Vector3 = ((trees[j] as Dictionary)["xf"] as Transform3D).origin
			var b_2d: Vector2 = Vector2(b_org.x, b_org.z)
			var dist: float = a_2d.distance_to(b_2d)
			min_pair_dist = minf(min_pair_dist, dist)
			if dist < min_spacing - 0.0001:
				spacing_violations += 1
	_assert(
		spacing_violations == 0,
		"[20/Trees] All accepted tree pairs respect min_tree_spacing=%.2fm (min_dist=%.4fm, violations=%d)" % [min_spacing, min_pair_dist, spacing_violations]
	)

	# 밀도 0% 및 큰 최소 간격(3.5m) 동작 검증
	var zero_plan: Dictionary = DungeonEdgePlanner.generate(MapData.FOREST_FLOOR, 2.0, 5, 0, 1.2)
	var wide_plan: Dictionary = DungeonEdgePlanner.generate(MapData.FOREST_FLOOR, 2.0, 5, 100, 3.5)
	var wide_trees: Array = wide_plan.get("trees", []) as Array
	var wide_ok: bool = wide_trees.size() > 0 and wide_trees.size() < trees.size()
	for i: int in range(wide_trees.size()):
		var a_org: Vector3 = ((wide_trees[i] as Dictionary)["xf"] as Transform3D).origin
		for j: int in range(i + 1, wide_trees.size()):
			var b_org: Vector3 = ((wide_trees[j] as Dictionary)["xf"] as Transform3D).origin
			if Vector2(a_org.x, a_org.z).distance_to(Vector2(b_org.x, b_org.z)) < 3.5 - 0.0001:
				wide_ok = false
	_assert(
		(zero_plan.get("trees", []) as Array).is_empty() and wide_ok,
		"[20/Trees] Density=0 yields 0 trees and larger min_tree_spacing=3.5m reduces/enforces spacing cleanly"
	)


## 81. SPEC-20 DungeonBuilder use_modular_edges 토글, 문 높이 분리, 레이어별 독립 폴백 및 3->1->3 층 전환 정리 검증
func test_spec20_dungeon_builder_modular_toggle_and_fallbacks() -> void:
	print("-- test_spec20_dungeon_builder_modular_toggle_and_fallbacks --")
	# BiomeConfig 기본 @export 필드 검증
	var default_cfg: BiomeConfig = BiomeConfig.new()
	_assert(
		not default_cfg.use_modular_edges
		and default_cfg.edge_region_size == 5
		and default_cfg.modular_wall_paths.is_empty()
		and default_cfg.modular_tree_paths.is_empty()
		and default_cfg.modular_tree_density_pct == 52
		and is_equal_approx(default_cfg.modular_tree_min_spacing, 1.2)
		and default_cfg.keep_procedural_canopy_with_modular_trees,
		"[20/BiomeConfig] Default BiomeConfig @export modular fields match SPEC-20 defaults"
	)

	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame

	# 1. use_modular_edges = false -> 기존 평면 벽 328면 및 문 높이 100% 보존
	var off_cfg: BiomeConfig = BiomeConfig.new()
	off_cfg.use_modular_edges = false
	builder.set_biome_modular_override("forest", off_cfg)
	builder.build_floor(MapData.FOREST_FLOOR)

	var legacy_door_aabb: AABB = builder.door_mesh_instance.mesh.get_aabb()
	var legacy_wall_aabb: AABB = builder.wall_mesh_instance.mesh.get_aabb()
	_assert(
		builder.last_wall_quad_count == 328
		and builder.wall_mesh_instance.mesh != null
		and builder.outdoor_props_root == null
		and builder.trunk_multimesh_instance != null
		and builder.foliage_multimesh_instance != null
		and is_equal_approx(legacy_wall_aabb.size.y, 1.87)
		and is_equal_approx(legacy_door_aabb.size.y, 1.87),
		"[20/Builder] use_modular_edges=false preserves exact 328 flat walls, procedural forest props, and 1.87m door height"
	)

	# 2. 야외 벽 높이(outdoor_wall_height_scale) 변경 시 문 높이 불변 검증
	builder.outdoor_wall_height_scale = 0.55
	builder.build_floor(MapData.FOREST_FLOOR)
	var short_wall_aabb: AABB = builder.wall_mesh_instance.mesh.get_aabb()
	var door_after_wall_resize: AABB = builder.door_mesh_instance.mesh.get_aabb()
	_assert(
		is_equal_approx(short_wall_aabb.size.y, builder.wall_height * 0.55)
		and door_after_wall_resize.is_equal_approx(legacy_door_aabb),
		"[20/Builder] Adjusting outdoor_wall_height_scale changes wall height without altering door height/position by even 1px"
	)
	builder.outdoor_wall_height_scale = 0.85

	# 3. use_modular_edges = true + 누락 GLB 경로 -> 크래시 없이 벽/나무/수관 전체 폴백
	var missing_cfg: BiomeConfig = BiomeConfig.new()
	missing_cfg.use_modular_edges = true
	missing_cfg.enable_modular_trees = true
	missing_cfg.enable_procedural_tree_fallback = true
	missing_cfg.enable_procedural_canopy = true
	missing_cfg.modular_wall_paths = PackedStringArray(["res://assets/models/forest/__missing_bank_20__.glb"])
	missing_cfg.modular_tree_paths = PackedStringArray(["res://assets/models/forest/__missing_tree_20__.glb"])
	builder.set_biome_modular_override("forest", missing_cfg)
	builder.build_floor(MapData.FOREST_FLOOR)
	var missing_walls_node: Node = builder.outdoor_props_root.get_node_or_null("ModularWalls") if builder.outdoor_props_root != null else null
	var missing_trees_node: Node = builder.outdoor_props_root.get_node_or_null("ModularTrees") if builder.outdoor_props_root != null else null
	_assert(
		builder.last_wall_quad_count == 328
		and builder.wall_mesh_instance.mesh != null
		and missing_walls_node == null
		and missing_trees_node == null
		and builder.trunk_multimesh_instance != null
		and builder.foliage_multimesh_instance != null
		and builder.door_mesh_instance.mesh.get_aabb().is_equal_approx(legacy_door_aabb),
		"[20/Builder] Missing wall & tree GLB paths safely fall back to 328 flat walls + procedural trunks/canopy"
	)

	# 4. 레이어별 독립 폴백 A: 유효 BoxMesh 벽체 주입 + 나무 GLB 누락 -> 벽체 모듈/평면 생략 + 절차적 줄기 폴백 유지
	var wall_box: BoxMesh = BoxMesh.new()
	wall_box.size = Vector3(2.0, 1.5, 0.3)
	builder.set_modular_mesh_overrides([wall_box] as Array[Mesh], [] as Array[Mesh])
	builder.build_floor(MapData.FOREST_FLOOR)

	var walls_node: Node = builder.outdoor_props_root.get_node_or_null("ModularWalls") if builder.outdoor_props_root != null else null
	var trees_node: Node = builder.outdoor_props_root.get_node_or_null("ModularTrees") if builder.outdoor_props_root != null else null
	var wall_stats: Dictionary = _inspect_modular_multimesh_group(walls_node)
	_assert(
		builder.last_wall_quad_count == 0
		and builder.wall_mesh_instance.mesh == null
		and walls_node != null
		and trees_node == null
		and int(wall_stats["mmi_count"]) > 0
		and int(wall_stats["total_instances"]) == 328
		and bool(wall_stats["all_custom_aabb_valid"])
		and bool(wall_stats["all_names_valid"])
		and builder.trunk_multimesh_instance != null
		and builder.foliage_multimesh_instance != null
		and builder.door_mesh_instance.mesh.get_aabb().is_equal_approx(legacy_door_aabb),
		"[20/Builder] Wall BoxMesh omits 328 flat walls, builds OutdoorProps/ModularWalls MultiMeshes with valid custom_aabb, preserves door height & procedural trunk fallback"
	)

	# 5. 레이어별 독립 폴백 B: 벽체 GLB 누락 + 유효 BoxMesh 나무 주입 + keep_procedural_canopy=false
	var tree_box: BoxMesh = BoxMesh.new()
	tree_box.size = Vector3(0.6, 3.8, 0.6)
	missing_cfg.keep_procedural_canopy_with_modular_trees = false
	builder.set_modular_mesh_overrides([] as Array[Mesh], [tree_box] as Array[Mesh])
	builder.build_floor(MapData.FOREST_FLOOR)

	var walls_node_b: Node = builder.outdoor_props_root.get_node_or_null("ModularWalls") if builder.outdoor_props_root != null else null
	var trees_node_b: Node = builder.outdoor_props_root.get_node_or_null("ModularTrees") if builder.outdoor_props_root != null else null
	var tree_stats_b: Dictionary = _inspect_modular_multimesh_group(trees_node_b)
	var planned_tree_count: int = (builder.last_modular_plan.get("trees", []) as Array).size()
	_assert(
		builder.last_wall_quad_count == 328
		and builder.wall_mesh_instance.mesh != null
		and walls_node_b == null
		and trees_node_b != null
		and int(tree_stats_b["total_instances"]) == planned_tree_count
		and bool(tree_stats_b["all_custom_aabb_valid"])
		and builder.trunk_multimesh_instance == null
		and builder.foliage_multimesh_instance == null,
		"[20/Builder] Missing wall + modular tree BoxMesh keeps flat walls, builds ModularTrees, omits procedural trunks & respects keep_procedural_canopy=false"
	)

	# 6. 기본 forest 바이옴 실제 GLB(bank.glb, tree.glb) 로드 + floor 3 -> 1 -> 3 왕복 전환 정리 및 누수 0 검증
	builder.clear_modular_mesh_overrides()
	builder.clear_biome_modular_overrides()
	builder.build_floor(MapData.FOREST_FLOOR)

	var glb_walls: Node = builder.outdoor_props_root.get_node_or_null("ModularWalls") if builder.outdoor_props_root != null else null
	var glb_trees: Node = builder.outdoor_props_root.get_node_or_null("ModularTrees") if builder.outdoor_props_root != null else null
	var glb_wall_stats: Dictionary = _inspect_modular_multimesh_group(glb_walls)
	var glb_tree_stats: Dictionary = _inspect_modular_multimesh_group(glb_trees)
	var glb_planned_trees: int = (builder.last_modular_plan.get("trees", []) as Array).size()
	_assert(
		builder.last_wall_quad_count == 0
		and builder.wall_mesh_instance.mesh == null
		and int(glb_wall_stats["total_instances"]) == 328
		and bool(glb_wall_stats["all_custom_aabb_valid"])
		and int(glb_tree_stats["total_instances"]) == glb_planned_trees
		and glb_planned_trees > 0
		and bool(glb_tree_stats["all_custom_aabb_valid"])
		and builder.trunk_multimesh_instance == null
		and builder.foliage_multimesh_instance != null
		and builder.door_mesh_instance.mesh.get_aabb().is_equal_approx(legacy_door_aabb),
		"[20/Builder] Default forest biome builds 328 bank.glb wall instances + %d tree.glb instances with canopy & unchanged door" % glb_planned_trees
	)

	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var f3_child_count_before: int = builder.get_child_count()
	var f3_outdoor_nodes_before: int = _count_subtree_nodes(builder.outdoor_props_root)

	builder.build_floor(MapData.START_FLOOR)
	_assert(
		builder.trunk_multimesh_instance == null
		and builder.foliage_multimesh_instance == null
		and (builder.outdoor_props_root == null or builder.outdoor_props_root.get_node_or_null("ModularTrees") == null)
		and (builder.outdoor_props_root == null or builder.outdoor_props_root.get_node_or_null("ModularBankFoliage") == null)
		and builder.ceiling_mesh_instance != null
		and builder.ceiling_mesh_instance.mesh != null
		and is_equal_approx(builder.door_mesh_instance.mesh.get_aabb().size.y, builder.wall_height),
		"[20/Builder] Switching floor 3 -> 1 removes all forest trees/foliage and restores indoor dungeon ceiling/2.2m doors"
	)

	builder.build_floor(MapData.FOREST_FLOOR)
	var f3_child_count_after: int = builder.get_child_count()
	var f3_outdoor_nodes_after: int = _count_subtree_nodes(builder.outdoor_props_root)
	var orphan_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert(
		f3_child_count_after == f3_child_count_before
		and f3_outdoor_nodes_after == f3_outdoor_nodes_before
		and orphan_after == orphan_before,
		"[20/Builder] Round-trip floor 3 -> 1 -> 3 preserves exact node count (%d) & OutdoorProps subtree (%d) with 0 orphan leaks" % [f3_child_count_after, f3_outdoor_nodes_after]
	)

	builder.queue_free()
	await process_frame


## 82. SPEC-20 AssetRegistry.load_static_module_mesh 안전 폴백·캐시·규격 위반 차단 및 ObjectDB 누수 0 검증
func test_spec20_asset_registry_static_module_mesh_safety() -> void:
	print("-- test_spec20_asset_registry_static_module_mesh_safety --")
	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var reg: AssetRegistry = AssetRegistry.new()

	# 1. 빈 문자열 및 미존재 경로 -> 에러/경고 없이 null 반환
	var missing_path: String = "res://assets/models/forest/__nonexistent_module_999__.glb"
	_assert(
		reg.load_static_module_mesh("") == null
		and reg.load_static_module_mesh("   ") == null,
		"[20/AssetRegistry] Empty or whitespace path returns null safely"
	)
	_assert(
		reg.load_static_module_mesh(missing_path) == null
		and reg.load_static_module_mesh(missing_path) == null
		and not reg.has_logged_static_module_warning(missing_path),
		"[20/AssetRegistry] Non-existent path returns null safely (cached) without spurious warnings"
	)

	# 2. 유효 GLB 로드 및 캐시 재사용 검증 (BiomeConfig forest 기본 경로 연동)
	var forest_cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")
	var sample_bank_path: String = forest_cfg.modular_wall_paths[0] if not forest_cfg.modular_wall_paths.is_empty() else "res://assets/models/forest/bank_a.glb"
	var sample_tree_path: String = forest_cfg.modular_tree_paths[0] if not forest_cfg.modular_tree_paths.is_empty() else "res://assets/models/forest/tree_a.glb"
	var bank_mesh_1: Mesh = reg.load_static_module_mesh(sample_bank_path)
	var bank_mesh_2: Mesh = reg.load_static_module_mesh(sample_bank_path)
	var tree_mesh: Mesh = reg.load_static_module_mesh(sample_tree_path)
	_assert(
		bank_mesh_1 != null
		and bank_mesh_1 == bank_mesh_2
		and bank_mesh_1.get_aabb().has_volume()
		and tree_mesh != null
		and tree_mesh.get_aabb().has_volume(),
		"[20/AssetRegistry] Valid %s and %s load as cached Mesh with valid volume" % [sample_bank_path.get_file(), sample_tree_path.get_file()]
	)

	# 3. 비-PackedScene 및 메시 조건 불일치 PackedScene -> 1회 경고 후 null 반환 + 임시 노드 즉시 해제
	var non_scene_path: String = "res://resources/vfx/impact_gold.tres"
	var invalid_scene_path: String = "res://scenes/ui/dialog_ui.tscn"
	_assert(
		reg.load_static_module_mesh(non_scene_path) == null
		and reg.has_logged_static_module_warning(non_scene_path)
		and reg.load_static_module_mesh(invalid_scene_path) == null
		and reg.has_logged_static_module_warning(invalid_scene_path),
		"[20/AssetRegistry] Non-PackedScene or invalid scene (0 MeshInstance3D) logs warning once and returns null safely"
	)

	reg.clear_cache()
	var orphan_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert(
		not reg.has_logged_static_module_warning(invalid_scene_path)
		and orphan_after == orphan_before,
		"[20/AssetRegistry] clear_cache() resets static module cache/warnings and leaves 0 orphan nodes"
	)


## =========================================================
## SPEC-21 자동화 테스트 스위트 (83 ~ 87)
## =========================================================

## 83. SPEC-21 외각/내각 모서리 분류, 대각선 단독 접촉 배제, 벽면 소형 프롭 및 결정론성 검증
func test_spec21_corner_classification_and_invariants() -> void:
	print("-- test_spec21_corner_classification_and_invariants --")
	var plan: Dictionary = DungeonEdgePlanner.generate(MapData.FOREST_FLOOR)
	var outer_corners: Array = plan.get("outer_corners", []) as Array
	var edges: Array = plan.get("edges", []) as Array
	var counts: Dictionary = plan.get("counts", {}) as Dictionary
	var edge_props: Array = plan.get("edge_props", []) as Array

	_assert(outer_corners.size() > 0, "[21/Corners] Floor 3 produces outer corners (got %d)" % outer_corners.size())

	# 1. 벽 칸 (2, 2)는 정확히 2개의 외각 모서리(북서 corner_id=3, 남서 corner_id=2)를 산출해야 함
	var c22_ids: Array[int] = []
	var c22_geom_ok: bool = true
	for c_raw: Variant in outer_corners:
		var c: Dictionary = c_raw as Dictionary
		if (c["wall"] as Vector2i) == Vector2i(2, 2):
			var cid: int = int(c["corner_id"])
			c22_ids.append(cid)
			var xf: Transform3D = c["xf"] as Transform3D
			if cid == 3: # NW: anchor (3, 0, 3), front (-1, 0, -1).normalized()
				if not xf.origin.is_equal_approx(Vector3(3.0, 0.0, 3.0)) or not (-xf.basis.z).is_equal_approx(Vector3(-1.0, 0.0, -1.0).normalized()):
					c22_geom_ok = false
			elif cid == 2: # SW: anchor (3, 0, 5), front (-1, 0, 1).normalized()
				if not xf.origin.is_equal_approx(Vector3(3.0, 0.0, 5.0)) or not (-xf.basis.z).is_equal_approx(Vector3(-1.0, 0.0, 1.0).normalized()):
					c22_geom_ok = false
	c22_ids.sort()
	_assert(
		c22_ids == [2, 3] and c22_geom_ok,
		"[21/Corners] Wall (2,2) produces exactly 2 outer corners (SW=2, NW=3) with exact vertex anchor and diagonal outward normal"
	)

	# 2. 대각선 단독 접촉 벽(노출면 0개)은 outer_corners에 절대 포함되지 않음
	var diag_only_walls: Dictionary = {}
	for gy: int in range(MapData.MAP_HEIGHT):
		for gx: int in range(MapData.MAP_WIDTH):
			var wp: Vector2i = Vector2i(gx, gy)
			if not MapData.is_wall(wp, MapData.FOREST_FLOOR) or counts.has(wp):
				continue
			for dy: int in [-1, 1]:
				for dx: int in [-1, 1]:
					if MapData.is_walkable(Vector2i(gx + dx, gy + dy), MapData.FOREST_FLOOR):
						diag_only_walls[wp] = true
						break
	var diag_leaked: int = 0
	var low_count_leaked: int = 0
	for c_raw: Variant in outer_corners:
		var w: Vector2i = (c_raw as Dictionary)["wall"] as Vector2i
		if diag_only_walls.has(w):
			diag_leaked += 1
		if int(counts.get(w, 0)) < 2:
			low_count_leaked += 1
	_assert(
		diag_only_walls.size() > 0 and diag_leaked == 0 and low_count_leaked == 0,
		"[21/Corners] Diagonal-only walls (%d found) and 1-face walls are never emitted as outer_corners" % diag_only_walls.size()
	)

	# 3. 내각 모서리 플래그(inner_corner_left / inner_corner_right) 전수 검증 + (1,1) 대표 확인
	var inner_flags_ok: bool = true
	var checked_11_n: bool = false
	var checked_11_w: bool = false
	for e_raw: Variant in edges:
		var e: Dictionary = e_raw as Dictionary
		var p: Vector2i = e["p"] as Vector2i
		var dir_idx: int = int(e["dir"])
		var left_d: Vector2i = MapData.DIR_VECTORS[(dir_idx + 3) % 4]
		var right_d: Vector2i = MapData.DIR_VECTORS[(dir_idx + 1) % 4]
		var exp_l: bool = MapData.is_wall(p + left_d, MapData.FOREST_FLOOR)
		var exp_r: bool = MapData.is_wall(p + right_d, MapData.FOREST_FLOOR)
		if bool(e.get("inner_corner_left", false)) != exp_l or bool(e.get("inner_corner_right", false)) != exp_r:
			inner_flags_ok = false
		if p == Vector2i(1, 1) and dir_idx == 0:
			checked_11_n = bool(e["inner_corner_left"]) and not bool(e["inner_corner_right"])
		elif p == Vector2i(1, 1) and dir_idx == 3:
			checked_11_w = not bool(e["inner_corner_left"]) and bool(e["inner_corner_right"])
	_assert(
		inner_flags_ok and checked_11_n and checked_11_w,
		"[21/Corners] inner_corner_left/right flags match concave corner adjacency across all 328 edges"
	)

	# 4. 벽면 소형 프롭(edge_props) 예약/문 배제 및 돌출 범위([0.10, 0.25]m, |x|<=0.55m) 검증
	var reserved_set: Dictionary = {}
	for r_raw: Variant in (plan.get("reserved", []) as Array):
		reserved_set[r_raw as Vector2i] = true
	var edge_by_key: Dictionary = {}
	for e_raw: Variant in edges:
		var e: Dictionary = e_raw as Dictionary
		edge_by_key[e["edge_key"]] = e
	var props_ok: bool = not edge_props.is_empty()
	for pr_raw: Variant in edge_props:
		var pr: Dictionary = pr_raw as Dictionary
		var p: Vector2i = pr["p"] as Vector2i
		if MapData.is_door(p, MapData.FOREST_FLOOR) or reserved_set.has(p):
			props_ok = false
			break
		var base_edge: Dictionary = edge_by_key[pr["edge_key"]] as Dictionary
		var base_xf: Transform3D = base_edge["xf"] as Transform3D
		var local_off: Vector3 = base_xf.affine_inverse() * (pr["xf"] as Transform3D).origin
		if absf(local_off.x) > 0.551 or (-local_off.z) < 0.099 or (-local_off.z) > 0.251 or not is_equal_approx(local_off.y, 0.0):
			props_ok = false
			break
	_assert(
		props_ok,
		"[21/EdgeProps] %d deterministic edge_props exclude doors/reserved cells and stay within |x|<=0.55m, prot in [0.10,0.25]m" % edge_props.size()
	)

	# 5. 동일 입력 2회 호출 100% 결정론성 검증
	var run_a: Dictionary = DungeonEdgePlanner.generate(MapData.FOREST_FLOOR, 2.0, 5, 52, 1.2, [], 2, 2, 3, 45, 2, 0.85)
	var run_b: Dictionary = DungeonEdgePlanner.generate(MapData.FOREST_FLOOR, 2.0, 5, 52, 1.2, [], 2, 2, 3, 45, 2, 0.85)
	var det_ok: bool = (
		(run_a["outer_corners"] as Array).size() == (run_b["outer_corners"] as Array).size()
		and (run_a["edge_props"] as Array).size() == (run_b["edge_props"] as Array).size()
	)
	if det_ok:
		var ca: Array = run_a["outer_corners"] as Array
		var cb: Array = run_b["outer_corners"] as Array
		for i: int in range(ca.size()):
			var a: Dictionary = ca[i] as Dictionary
			var b: Dictionary = cb[i] as Dictionary
			if a["wall"] != b["wall"] or int(a["corner_id"]) != int(b["corner_id"]) or int(a["variant"]) != int(b["variant"]) or not (a["xf"] as Transform3D).is_equal_approx(b["xf"] as Transform3D):
				det_ok = false
				break
	if det_ok:
		var pa: Array = run_a["edge_props"] as Array
		var pb: Array = run_b["edge_props"] as Array
		for i: int in range(pa.size()):
			var a: Dictionary = pa[i] as Dictionary
			var b: Dictionary = pb[i] as Dictionary
			if a["edge_key"] != b["edge_key"] or int(a["variant"]) != int(b["variant"]) or not (a["xf"] as Transform3D).is_equal_approx(b["xf"] as Transform3D):
				det_ok = false
				break
	_assert(det_ok, "[21/Corners] Repeated generate() calls produce 100% identical outer_corners and edge_props")


## 84. SPEC-21 수관 생성 분리 및 ModularTrees 좌표·가지 높이(>= 2.3m) 재연결 검증
func test_spec21_canopy_snapped_to_modular_trees() -> void:
	print("-- test_spec21_canopy_snapped_to_modular_trees --")
	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame

	# 1. 기본 forest(use_modular_edges=true, tree_a/b 활성, canopy.glb 미존재 -> plan.trees 기반 절차적 알파 카드 폴백)
	builder.build_floor(MapData.FOREST_FLOOR)
	var forest_cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")
	var cards_per_tree: int = maxi(forest_cfg.modular_canopy_cards_per_tree, 1)
	var planned_trees: Array = builder.last_modular_plan.get("trees", []) as Array
	var foliage_mm: MultiMesh = builder.foliage_multimesh_instance.multimesh if builder.foliage_multimesh_instance != null else null
	var expected_cards: int = planned_trees.size() * cards_per_tree

	var min_card_y: float = INF
	var snapped_to_trees: bool = builder.last_canopy_transforms.size() == expected_cards
	for i: int in range(builder.last_canopy_transforms.size()):
		var c_org: Vector3 = builder.last_canopy_transforms[i].origin
		min_card_y = minf(min_card_y, c_org.y)
		var tree_idx: int = i / cards_per_tree
		if tree_idx < planned_trees.size():
			var t_org: Vector3 = ((planned_trees[tree_idx] as Dictionary)["xf"] as Transform3D).origin
			if Vector2(c_org.x, c_org.z).distance_to(Vector2(t_org.x, t_org.z)) > builder.tile_size * 0.50:
				snapped_to_trees = false

	_assert(
		foliage_mm != null
		and foliage_mm.instance_count == expected_cards
		and foliage_mm.instance_count != 764
		and foliage_mm.custom_aabb.has_volume()
		and snapped_to_trees
		and min_card_y >= 2.3,
		"[21/Canopy] Modular tree canopy snaps to plan.trees (%d x %d = %d cards, not legacy 764) with min_y=%.3fm >= 2.30m" % [planned_trees.size(), cards_per_tree, foliage_mm.instance_count if foliage_mm != null else -1, min_card_y]
	)

	# 2. modular_canopy_height_offset <= 0.0 -> tree_mesh.get_aabb().end.y * 0.72 자동 클램프([2.4, 3.8]) 동작 검증
	var auto_cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")
	auto_cfg.modular_canopy_height_offset = 0.0
	builder.set_biome_modular_override("forest", auto_cfg)
	builder.build_floor(MapData.FOREST_FLOOR)
	var auto_mm: MultiMesh = builder.foliage_multimesh_instance.multimesh if builder.foliage_multimesh_instance != null else null
	var auto_min_y: float = INF
	for xf: Transform3D in builder.last_canopy_transforms:
		auto_min_y = minf(auto_min_y, xf.origin.y)
	_assert(
		auto_mm != null
		and auto_mm.instance_count == expected_cards
		and builder.last_canopy_transforms.size() == expected_cards
		and auto_min_y >= 2.3,
		"[21/Canopy] Auto canopy height (offset=0) derives height from tree.glb AABB safely (min_y=%.3fm >= 2.30m)" % auto_min_y
	)

	# 3. 외부 수관 메시 주입 시 OutdoorProps/ModularCanopy 배치 및 절차적 FoliageMultiMesh 생략 검증
	var canopy_box: BoxMesh = BoxMesh.new()
	canopy_box.size = Vector3(1.6, 0.8, 1.6)
	builder.clear_biome_modular_overrides()
	builder.set_modular_detail_mesh_overrides([] as Array[Mesh], [canopy_box] as Array[Mesh], [] as Array[Mesh])
	builder.build_floor(MapData.FOREST_FLOOR)

	var canopy_root: Node = builder.outdoor_props_root.get_node_or_null("ModularCanopy") if builder.outdoor_props_root != null else null
	var canopy_stats: Dictionary = _inspect_modular_multimesh_group(canopy_root)
	_assert(
		canopy_root != null
		and int(canopy_stats["total_instances"]) == planned_trees.size()
		and bool(canopy_stats["all_custom_aabb_valid"])
		and builder.foliage_multimesh_instance == null,
		"[21/Canopy] External canopy mesh populates OutdoorProps/ModularCanopy (%d instances, valid custom_aabb) and omits procedural FoliageMultiMesh" % int(canopy_stats["total_instances"])
	)

	builder.queue_free()
	await process_frame


## 85. SPEC-21 이벤트 3D 랜드마크 생성·가시성 토글·AssetRegistry.load_prop_scene 및 min_event_clearance 검증
func test_spec21_event_prop_spawn_clearance_and_visibility() -> void:
	print("-- test_spec21_event_prop_spawn_clearance_and_visibility --")
	# 1. AssetRegistry.load_prop_scene() 안전성 및 캐싱 검증
	var reg: AssetRegistry = AssetRegistry.new()
	var missing_prop: String = "res://assets/models/forest/__missing_event_flower__.glb"
	var valid_scene: PackedScene = reg.load_prop_scene("res://scenes/ui/dialog_ui.tscn")
	var valid_scene_2: PackedScene = reg.load_prop_scene("res://scenes/ui/dialog_ui.tscn")
	_assert(
		reg.load_prop_scene("") == null
		and reg.load_prop_scene(missing_prop) == null
		and not reg.has_logged_prop_scene_warning(missing_prop)
		and reg.load_prop_scene("res://resources/vfx/impact_gold.tres") == null
		and reg.has_logged_prop_scene_warning("res://resources/vfx/impact_gold.tres")
		and valid_scene != null and valid_scene == valid_scene_2,
		"[21/AssetRegistry] load_prop_scene() safely handles empty/missing/wrong-type paths and caches valid PackedScene"
	)
	reg.clear_cache()

	# 2. Floor 3 (3,1) f1_plaque_01 이벤트 3D 랜드마크(glow_flower 폴백) 생성, 오프셋 및 가시성 토글 검증
	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.FOREST_FLOOR)

	var event_props_root: Node = builder.event_props_root
	var flower_node: Node3D = builder.get_event_prop_node("f1_plaque_01")
	var expected_pos: Vector3 = MapData.grid_to_world(Vector2i(3, 1), builder.tile_size, 0.0) + Vector3(0.42, 0.0, -0.38)
	var has_glow_light: bool = flower_node != null and (
		flower_node.get_node_or_null("GlowLight") is OmniLight3D
		or flower_node.get_node_or_null("EventPropLight") is OmniLight3D
	)
	var has_emission: bool = _subtree_has_emissive_mesh(flower_node)
	_assert(
		event_props_root != null
		and flower_node != null
		and flower_node.get_parent() == event_props_root
		and flower_node.position.is_equal_approx(expected_pos)
		and has_glow_light
		and has_emission,
		"[21/EventProps] Floor 3 spawns glowing 3D landmark for f1_plaque_01 at offset (0.42, 0, -0.38) with emission & OmniLight3D"
	)

	builder.set_event_prop_visible("f1_plaque_01", false)
	var hidden_ok: bool = not flower_node.visible
	builder.set_event_prop_visible("f1_plaque_01", true)
	var shown_ok: bool = flower_node.visible
	builder.set_event_prop_visible("__nonexistent_event__", false) # no crash
	_assert(hidden_ok and shown_ok, "[21/EventProps] set_event_prop_visible() toggles landmark visibility cleanly")

	# 3. min_event_clearance 확장 예약 영역 배제 검증 (기본 0.85m 밀도 보존 + 1.5m 확장 클리어런스 실작동 확인)
	var plan_default: Dictionary = DungeonEdgePlanner.generate(MapData.FOREST_FLOOR, 2.0, 5, 52, 1.2)
	var plan_no_clr: Dictionary = DungeonEdgePlanner.generate(MapData.FOREST_FLOOR, 2.0, 5, 100, 1.2, [], 1, 1, 1, 38, 1, 0.0)
	var plan_wide_clr: Dictionary = DungeonEdgePlanner.generate(MapData.FOREST_FLOOR, 2.0, 5, 100, 1.2, [], 1, 1, 1, 38, 1, 1.5)
	var wide_trees: Array = plan_wide_clr.get("trees", []) as Array
	var clearance_targets: Array[Vector2i] = []
	for r_raw: Variant in (plan_wide_clr.get("reserved", []) as Array):
		clearance_targets.append(r_raw as Vector2i)
	for g_raw: Variant in (plan_wide_clr.get("ground", []) as Array):
		var gp: Vector2i = g_raw as Vector2i
		if MapData.is_door(gp, MapData.FOREST_FLOOR) and not clearance_targets.has(gp):
			clearance_targets.append(gp)

	var clr_violations: int = 0
	var limit: float = 1.0 + 1.5
	for t_raw: Variant in wide_trees:
		var xf: Transform3D = (t_raw as Dictionary)["xf"] as Transform3D
		var org_2d: Vector2 = Vector2(xf.origin.x, xf.origin.z)
		var fwd: Vector3 = -xf.basis.z
		var fwd_2d: Vector2 = Vector2(fwd.x, fwd.z)
		for prot: Vector2i in clearance_targets:
			var pw: Vector3 = MapData.grid_to_world(prot, 2.0)
			var to_p: Vector2 = Vector2(pw.x, pw.z) - org_2d
			if to_p.length() < limit and to_p.dot(fwd_2d) > 0.0:
				clr_violations += 1
	_assert(
		(plan_default.get("trees", []) as Array).size() >= 60
		and clr_violations == 0
		and wide_trees.size() < (plan_no_clr.get("trees", []) as Array).size(),
		"[21/Clearance] Default Floor 3 keeps %d trees while expanded min_event_clearance=1.5m excludes protruding trees near doors/events (%d -> %d, violations=%d)" % [
			(plan_default.get("trees", []) as Array).size(),
			(plan_no_clr.get("trees", []) as Array).size(),
			wide_trees.size(),
			clr_violations,
		]
	)

	builder.queue_free()
	await process_frame


## 86. SPEC-21 바닥 표면 태그 분리(FloorMesh vs SwampFloorMesh 비중복 분할 및 거품 입자) 검증
func test_spec21_swamp_surface_partition_zero_overlap() -> void:
	print("-- test_spec21_swamp_surface_partition_zero_overlap --")
	_assert(
		MapData.get_surface_tag(Vector2i(8, 3), MapData.FOREST_FLOOR) == "swamp"
		and MapData.get_surface_tag(Vector2i(9, 3), MapData.FOREST_FLOOR) == "swamp"
		and MapData.get_surface_tag(Vector2i(10, 3), MapData.FOREST_FLOOR) == "swamp"
		and MapData.get_surface_tag(Vector2i(1, 1), MapData.FOREST_FLOOR) == "default"
		and MapData.get_surface_tag(Vector2i(8, 3), MapData.START_FLOOR) == "default",
		"[21/Swamp] MapData.get_surface_tag() maps Floor 3 (7,3)-east swamp corridor and defaults elsewhere"
	)

	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.FOREST_FLOOR)

	_assert(
		builder.swamp_floor_mesh_instance != null
		and builder.swamp_floor_mesh_instance.mesh != null
		and builder.last_swamp_floor_quad_count >= 1
		and builder.last_default_floor_quad_count + builder.last_swamp_floor_quad_count == 201,
		"[21/Swamp] FloorMesh (%d) + SwampFloorMesh (%d) == 201 walkable tiles" % [builder.last_default_floor_quad_count, builder.last_swamp_floor_quad_count]
	)

	# 실제 생성된 삼각형 면 중심 좌표로 FloorMesh와 SwampFloorMesh 간 동일 좌표 중복 0건 검증
	var floor_tiles: Dictionary = _collect_horizontal_mesh_tile_coords(builder.floor_mesh_instance.mesh, builder.tile_size)
	var swamp_tiles: Dictionary = _collect_horizontal_mesh_tile_coords(builder.swamp_floor_mesh_instance.mesh, builder.tile_size)
	var overlap_count: int = 0
	for k: Variant in swamp_tiles.keys():
		if floor_tiles.has(k):
			overlap_count += 1
	_assert(
		overlap_count == 0
		and floor_tiles.size() == builder.last_default_floor_quad_count
		and swamp_tiles.size() == builder.last_swamp_floor_quad_count,
		"[21/Swamp] Zero coplanar overlap between FloorMesh and SwampFloorMesh triangles (overlap=%d)" % overlap_count
	)

	# 습지 머티리얼 및 SurfaceEffects 거품 입자 생성 검증
	var swamp_mat: StandardMaterial3D = builder.swamp_floor_mesh_instance.material_override as StandardMaterial3D
	var fx_root: Node = builder.outdoor_props_root.get_node_or_null("SurfaceEffects") if builder.outdoor_props_root != null else null
	var bubbles: CPUParticles3D = fx_root.get_node_or_null("SwampBubbles") as CPUParticles3D if fx_root != null else null
	_assert(
		swamp_mat != null
		and is_equal_approx(swamp_mat.roughness, 0.22)
		and fx_root != null
		and bubbles != null
		and bubbles.emitting,
		"[21/Swamp] SwampFloorMesh uses low-roughness swamp material (0.22) and spawns OutdoorProps/SurfaceEffects/SwampBubbles"
	)

	builder.queue_free()
	await process_frame


## 87. SPEC-21 선택 디테일 레이어(ModularCorners/ModularEdgeProps) 폴백 및 Floor 3 -> 1 -> 3 왕복 정리·누수 0 검증
func test_spec21_roundtrip_cleanup_and_optional_fallbacks() -> void:
	print("-- test_spec21_roundtrip_cleanup_and_optional_fallbacks --")
	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame

	# 1. 외각 코너·벽면 하단 프롭 메시 주입 시 OutdoorProps/ModularCorners 및 ModularEdgeProps 생성 검증
	var corner_box: BoxMesh = BoxMesh.new()
	corner_box.size = Vector3(0.45, 1.4, 0.45)
	var prop_box: BoxMesh = BoxMesh.new()
	prop_box.size = Vector3(0.4, 0.5, 0.3)
	builder.set_modular_detail_mesh_overrides([corner_box] as Array[Mesh], [] as Array[Mesh], [prop_box] as Array[Mesh])
	builder.build_floor(MapData.FOREST_FLOOR)

	var corners_node: Node = builder.outdoor_props_root.get_node_or_null("ModularCorners") if builder.outdoor_props_root != null else null
	var edge_props_node: Node = builder.outdoor_props_root.get_node_or_null("ModularEdgeProps") if builder.outdoor_props_root != null else null
	var corner_stats: Dictionary = _inspect_modular_multimesh_group(corners_node)
	var edge_prop_stats: Dictionary = _inspect_modular_multimesh_group(edge_props_node)
	var exp_corners: int = (builder.last_modular_plan.get("outer_corners", []) as Array).size()
	var exp_edge_props: int = (builder.last_modular_plan.get("edge_props", []) as Array).size()
	_assert(
		corners_node != null
		and int(corner_stats["total_instances"]) == exp_corners
		and bool(corner_stats["all_custom_aabb_valid"])
		and edge_props_node != null
		and int(edge_prop_stats["total_instances"]) == exp_edge_props
		and bool(edge_prop_stats["all_custom_aabb_valid"]),
		"[21/Details] ModularCorners (%d) and ModularEdgeProps (%d) build regional MultiMeshes with valid custom_aabb" % [exp_corners, exp_edge_props]
	)

	# 2. 선택 코너/하단 프롭 GLB 누락 시 오류 없이 안전 생략 확인
	builder.clear_modular_mesh_overrides()
	var missing_detail_cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")
	missing_detail_cfg.modular_outer_corner_paths = PackedStringArray(["res://assets/models/forest/__missing_corner_21__.glb"])
	missing_detail_cfg.modular_base_prop_paths = PackedStringArray(["res://assets/models/forest/__missing_prop_21__.glb"])
	builder.set_biome_modular_override("forest", missing_detail_cfg)
	builder.build_floor(MapData.FOREST_FLOOR)
	_assert(
		builder.outdoor_props_root != null
		and builder.outdoor_props_root.get_node_or_null("ModularCorners") == null
		and builder.outdoor_props_root.get_node_or_null("ModularEdgeProps") == null
		and builder.event_props_root != null
		and builder.outdoor_props_root.get_node_or_null("SurfaceEffects") != null,
		"[21/Details] Missing optional corner/prop GLBs are silently omitted while EventProps & SurfaceEffects remain active"
	)
	builder.clear_biome_modular_overrides()
	builder.build_floor(MapData.FOREST_FLOOR)

	# 3. Floor 3 -> 1 -> 3 -> 1 -> 3 반복 왕복 전환 시 잔존 노드 0 및 ObjectDB 고아 노드 누수 0 검증
	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var f3_children_before: int = builder.get_child_count()
	var f3_outdoor_before: int = _count_subtree_nodes(builder.outdoor_props_root)

	builder.build_floor(MapData.START_FLOOR)
	_assert(
		builder.swamp_floor_mesh_instance == null
		and builder.get_node_or_null("SwampFloorMesh") == null
		and (builder.outdoor_props_root == null or builder.outdoor_props_root.get_node_or_null("ModularTrees") == null)
		and (builder.outdoor_props_root == null or builder.outdoor_props_root.get_node_or_null("SurfaceEffects") == null)
		and builder.get_event_prop_node("f1_plaque_01") == null
		and builder.last_swamp_floor_quad_count == 0
		and is_equal_approx(builder.door_mesh_instance.mesh.get_aabb().size.y, builder.wall_height),
		"[21/Cleanup] Floor 3 -> 1 completely removes SwampFloorMesh, forest EventProps, ModularTrees, and SurfaceEffects"
	)

	builder.build_floor(MapData.FOREST_FLOOR)
	builder.build_floor(MapData.START_FLOOR)
	builder.build_floor(MapData.FOREST_FLOOR)
	var f3_children_after: int = builder.get_child_count()
	var f3_outdoor_after: int = _count_subtree_nodes(builder.outdoor_props_root)
	var orphan_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert(
		f3_children_after == f3_children_before
		and f3_outdoor_after == f3_outdoor_before
		and builder.swamp_floor_mesh_instance != null
		and builder.get_event_prop_node("f1_plaque_01") != null
		and is_equal_approx(builder.door_mesh_instance.mesh.get_aabb().size.y, 1.87)
		and orphan_after == orphan_before,
		"[21/Cleanup] Repeated 3 -> 1 -> 3 round-trips restore exact subtree counts (%d/%d), 1.87m door, and 0 orphan leaks" % [f3_children_after, f3_outdoor_after]
	)

	builder.queue_free()
	await process_frame


## =========================================================
## SPEC-22 자동화 테스트 스위트 (88 ~ 90)
## =========================================================

## 88. SPEC-22 숲 8종 GLB 모듈 로드, UV(ARRAY_TEX_UV) 및 재질 슬롯 0 누락 검증
func test_spec22_forest_8_modules_load_uv_and_materials() -> void:
	print("-- test_spec22_forest_8_modules_load_uv_and_materials --")
	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var reg: AssetRegistry = AssetRegistry.new()

	var static_paths: Array[String] = [
		"res://assets/models/forest/bank_a.glb",
		"res://assets/models/forest/bank_b.glb",
		"res://assets/models/forest/bank_c.glb",
		"res://assets/models/forest/corner_outer.glb",
		"res://assets/models/forest/tree_a.glb",
		"res://assets/models/forest/tree_b.glb",
		"res://assets/models/forest/prop_tuft_a.glb",
	]

	var loaded_ok: int = 0
	var uv_mat_ok: int = 0
	var banks_contract_ok: bool = true
	for path: String in static_paths:
		var mesh: Mesh = reg.load_static_module_mesh(path)
		if mesh != null and mesh.get_aabb().has_volume():
			loaded_ok += 1
			if _mesh_has_complete_uv_and_materials(mesh):
				uv_mat_ok += 1
			if path.get_file().begins_with("bank"):
				var box: AABB = mesh.get_aabb()
				if absf(box.size.x - 2.0) >= 0.002 or not (box.position.y < 0.0):
					banks_contract_ok = false

	_assert(
		loaded_ok == 7 and uv_mat_ok == 7 and banks_contract_ok,
		"[22/Assets] All 7 static forest GLB modules load cleanly with complete UVs, materials, and exact 2.0m bank bounds (%d/7, uv+mat=%d/7)" % [loaded_ok, uv_mat_ok]
	)

	var flower_scene: PackedScene = reg.load_prop_scene("res://assets/models/forest/event_flower.glb")
	var flower_mesh_count: int = 0
	var flower_uv_mat_ok: bool = true
	var flower_emissive_ok: bool = false
	if flower_scene != null:
		var root_node: Node = flower_scene.instantiate()
		if root_node != null:
			flower_emissive_ok = _subtree_has_emissive_mesh(root_node)
			var stack: Array[Node] = [root_node]
			while not stack.is_empty():
				var cur: Node = stack.pop_back()
				if cur is MeshInstance3D:
					var mi: MeshInstance3D = cur as MeshInstance3D
					if mi.mesh != null:
						flower_mesh_count += 1
						if not _mesh_has_complete_uv_and_materials(mi.mesh):
							flower_uv_mat_ok = false
				for ch: Node in cur.get_children():
					stack.append(ch)
			root_node.free()

	reg.clear_cache()
	var orphan_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert(
		flower_scene != null
		and flower_mesh_count >= 1
		and flower_uv_mat_ok
		and flower_emissive_ok
		and orphan_after == orphan_before,
		"[22/Assets] event_flower.glb loads as PackedScene with UVs, materials, emissive bloom, and 0 orphan leaks"
	)


## 89. SPEC-22 Floor 3 다중 변형 배치(ModularWalls 3변형/328, Corners 108, Trees 2변형, EdgeProps 132) 및 custom_aabb 검증
func test_spec22_forest_floor3_multi_variant_batches() -> void:
	print("-- test_spec22_forest_floor3_multi_variant_batches --")
	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.FOREST_FLOOR)

	var walls_node: Node = builder.outdoor_props_root.get_node_or_null("ModularWalls") if builder.outdoor_props_root != null else null
	var corners_node: Node = builder.outdoor_props_root.get_node_or_null("ModularCorners") if builder.outdoor_props_root != null else null
	var trees_node: Node = builder.outdoor_props_root.get_node_or_null("ModularTrees") if builder.outdoor_props_root != null else null
	var props_node: Node = builder.outdoor_props_root.get_node_or_null("ModularEdgeProps") if builder.outdoor_props_root != null else null

	var w_stats: Dictionary = _inspect_modular_multimesh_group(walls_node)
	var c_stats: Dictionary = _inspect_modular_multimesh_group(corners_node)
	var t_stats: Dictionary = _inspect_modular_multimesh_group(trees_node)
	var p_stats: Dictionary = _inspect_modular_multimesh_group(props_node)

	var w_variants: Dictionary = _collect_multimesh_variant_tags(walls_node)
	var t_variants: Dictionary = _collect_multimesh_variant_tags(trees_node)
	var exp_trees: int = (builder.last_modular_plan.get("trees", []) as Array).size()
	var exp_corners: int = (builder.last_modular_plan.get("outer_corners", []) as Array).size()
	var exp_props: int = (builder.last_modular_plan.get("edge_props", []) as Array).size()

	_assert(
		builder.last_wall_quad_count == 0
		and int(w_stats["total_instances"]) == 328
		and bool(w_stats["all_custom_aabb_valid"])
		and w_variants.size() == 3,
		"[22/Batches] ModularWalls places 328 instances across all 3 variants (bank_a/b/c) with valid custom_aabb"
	)
	_assert(
		int(c_stats["total_instances"]) == 108
		and exp_corners == 108
		and bool(c_stats["all_custom_aabb_valid"]),
		"[22/Batches] ModularCorners places 108 corner_outer.glb instances with valid custom_aabb"
	)
	_assert(
		int(t_stats["total_instances"]) == exp_trees
		and exp_trees > 0
		and bool(t_stats["all_custom_aabb_valid"])
		and t_variants.size() == 2,
		"[22/Batches] ModularTrees places %d instances across both variants (tree_a/b) with valid custom_aabb" % exp_trees
	)
	_assert(
		int(p_stats["total_instances"]) == exp_props
		and exp_props > 0
		and bool(p_stats["all_custom_aabb_valid"])
		and is_equal_approx(builder.door_mesh_instance.mesh.get_aabb().size.y, 1.87),
		"[22/Batches] ModularEdgeProps places %d prop_tuft_a.glb instances with valid custom_aabb & unchanged 1.87m door" % exp_props
	)

	builder.queue_free()
	await process_frame


## 90. SPEC-22 event_flower.glb 실씬 교체(절차적 폴백 미사용) 및 Floor 3 -> 1 -> 3 누수 0 검증
func test_spec22_event_flower_glb_replaces_fallback_and_cleanup() -> void:
	print("-- test_spec22_event_flower_glb_replaces_fallback_and_cleanup --")
	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.FOREST_FLOOR)

	var flower_holder: Node3D = builder.get_event_prop_node("f1_plaque_01")
	var used_fallback: bool = flower_holder != null and (
		flower_holder.get_node_or_null("GlowBud") != null
		or flower_holder.get_node_or_null("StemLower") != null
	)
	var has_glb_mesh: bool = _subtree_has_mesh_instance(flower_holder)
	var has_emissive: bool = _subtree_has_emissive_mesh(flower_holder)
	_assert(
		flower_holder != null
		and not used_fallback
		and has_glb_mesh
		and has_emissive,
		"[22/EventFlower] Floor 3 (3,1) instantiates real event_flower.glb scene (not procedural fallback) with emissive bloom"
	)

	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var f3_children_before: int = builder.get_child_count()
	var f3_outdoor_before: int = _count_subtree_nodes(builder.outdoor_props_root)

	builder.build_floor(MapData.START_FLOOR)
	_assert(
		(builder.outdoor_props_root == null or builder.outdoor_props_root.get_node_or_null("ModularTrees") == null)
		and (builder.outdoor_props_root == null or builder.outdoor_props_root.get_node_or_null("ModularBankFoliage") == null)
		and builder.get_event_prop_node("f1_plaque_01") == null
		and builder.swamp_floor_mesh_instance == null,
		"[22/Cleanup] Switching Floor 3 -> 1 removes event_flower.glb and all forest-only batches cleanly"
	)

	builder.build_floor(MapData.FOREST_FLOOR)
	var f3_children_after: int = builder.get_child_count()
	var f3_outdoor_after: int = _count_subtree_nodes(builder.outdoor_props_root)
	var orphan_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert(
		f3_children_after == f3_children_before
		and f3_outdoor_after == f3_outdoor_before
		and builder.get_event_prop_node("f1_plaque_01") != null
		and orphan_after == orphan_before,
		"[22/Cleanup] Floor 3 -> 1 -> 3 round-trip restores exact node counts (%d/%d) with 0 orphan leaks" % [f3_children_after, f3_outdoor_after]
	)

	builder.queue_free()
	await process_frame


## =========================================================
## SPEC-23 자동화 테스트 스위트 (91 ~ 94)
## =========================================================

## 91. SPEC-23 상단 수관 울창함(88 x 8 = 704장), 통로 아치 걸침 및 시야 여유 높이(>= 2.45m) 검증
func test_spec23_canopy_density_and_overhang_clearance() -> void:
	print("-- test_spec23_canopy_density_and_overhang_clearance --")
	var cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")
	_assert(
		cfg.modular_canopy_cards_per_tree == 8
		and is_equal_approx(cfg.modular_canopy_height_offset, 2.85)
		and is_equal_approx(cfg.modular_canopy_scale_multiplier, 1.45)
		and is_equal_approx(cfg.modular_canopy_corridor_inward_offset, 0.45),
		"[23/Canopy] Forest BiomeConfig defines SPEC-23 canopy density/scale/overhang defaults"
	)

	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.FOREST_FLOOR)

	var planned_trees: Array = builder.last_modular_plan.get("trees", []) as Array
	var expected_cards: int = planned_trees.size() * cfg.modular_canopy_cards_per_tree
	var foliage_node: MultiMeshInstance3D = builder.foliage_multimesh_instance
	var foliage_mm: MultiMesh = foliage_node.multimesh if foliage_node != null else null

	var min_y: float = INF
	var overhang_count: int = 0
	for i: int in range(builder.last_canopy_transforms.size()):
		var c_org: Vector3 = builder.last_canopy_transforms[i].origin
		min_y = minf(min_y, c_org.y)
		var tree_idx: int = i / cfg.modular_canopy_cards_per_tree
		if tree_idx < planned_trees.size():
			var t_xf: Transform3D = (planned_trees[tree_idx] as Dictionary)["xf"] as Transform3D
			var front: Vector3 = (-t_xf.basis.z).normalized()
			var rel: Vector3 = c_org - t_xf.origin
			if rel.dot(front) >= 0.18:
				overhang_count += 1

	_assert(
		foliage_mm != null
		and foliage_mm.instance_count == expected_cards
		and expected_cards == planned_trees.size() * 8
		and min_y >= 2.45
		and overhang_count >= planned_trees.size() * 4
		and foliage_node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
		"[23/Canopy] FoliageMultiMesh builds %d lush arch cards (min_y=%.3fm >= 2.45m, overhang=%d, shadows=ON)" % [expected_cards, min_y, overhang_count]
	)

	builder.queue_free()
	await process_frame


## 92. SPEC-23 ModularBankFoliage 구역 배치 및 3D 이벤트 칸 임시 바닥 초록 마커 자동 생략 검증
func test_spec23_bank_foliage_and_event_pad_suppression() -> void:
	print("-- test_spec23_bank_foliage_and_event_pad_suppression --")
	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.FOREST_FLOOR)

	var bf_node: Node = builder.outdoor_props_root.get_node_or_null("ModularBankFoliage") if builder.outdoor_props_root != null else null
	var bf_stats: Dictionary = _inspect_modular_multimesh_group(bf_node)
	_assert(
		bf_node != null
		and int(bf_stats["mmi_count"]) > 0
		and int(bf_stats["total_instances"]) > 0
		and bool(bf_stats["all_custom_aabb_valid"]),
		"[23/BankFoliage] OutdoorProps/ModularBankFoliage builds %d instances across %d regions with valid custom_aabb" % [int(bf_stats["total_instances"]), int(bf_stats["mmi_count"])]
	)

	# Floor 3 (3,1)은 3D event_flower.glb가 있으므로 임시 초록 바닥 패드 생략, (1,2)는 유지
	var marker_tiles: Dictionary = _collect_horizontal_mesh_tile_coords(builder.event_marker_mesh_instance.mesh, builder.tile_size)
	_assert(
		not builder.last_event_marker_positions.has(Vector2i(3, 1))
		and not marker_tiles.has(Vector2i(3, 1))
		and builder.last_event_marker_positions.has(Vector2i(1, 2))
		and marker_tiles.has(Vector2i(1, 2)),
		"[23/EventPad] Floor 3 suppresses temporary green floor pad on 3D landmark tile (3,1) while preserving non-3D event tile (1,2)"
	)

	# modular_bank_foliage_enabled = false 토글 시 깔끔히 생략
	var no_bf_cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")
	no_bf_cfg.modular_bank_foliage_enabled = false
	builder.set_biome_modular_override("forest", no_bf_cfg)
	builder.build_floor(MapData.FOREST_FLOOR)
	_assert(
		builder.outdoor_props_root != null and builder.outdoor_props_root.get_node_or_null("ModularBankFoliage") == null,
		"[23/BankFoliage] Disabling modular_bank_foliage_enabled omits ModularBankFoliage cleanly"
	)

	# Floor 1(dungeon): BIOME-01에서 (3,1)에 3D 석비 프롭 부착 -> (3,1) 평면 마커 생략, 비-3D 이벤트 칸 (1,2) 마커 보존
	builder.clear_biome_modular_overrides()
	builder.build_floor(MapData.START_FLOOR)
	var b1_marker_tiles: Dictionary = _collect_horizontal_mesh_tile_coords(builder.event_marker_mesh_instance.mesh, builder.tile_size)
	_assert(
		not builder.last_event_marker_positions.has(Vector2i(3, 1))
		and not b1_marker_tiles.has(Vector2i(3, 1))
		and builder.last_event_marker_positions.has(Vector2i(1, 2))
		and b1_marker_tiles.has(Vector2i(1, 2)),
		"[23/EventPad] Indoor dungeon Floor 1 suppresses flat marker on 3D landmark (3,1) while preserving non-3D event tile (1,2)"
	)

	builder.queue_free()
	await process_frame


## 93. SPEC-23 EnvironmentController SSAO·소프트 섀도우 및 단일 WorldEnvironment / background_canvas_max_layer==2 불변 검증
func test_spec23_environment_ssao_and_glow_layer_preserved() -> void:
	print("-- test_spec23_environment_ssao_and_glow_layer_preserved --")
	var main_scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main: Node = main_scene.instantiate()
	root.add_child(main)
	await process_frame

	var env_ctrl: Node = main.get_node_or_null("EnvironmentController")
	var world_env: WorldEnvironment = main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var sun: DirectionalLight3D = main.get_node_or_null("DirectionalLight3D") as DirectionalLight3D

	var world_env_count: int = _count_nodes_of_type(main, "WorldEnvironment")
	_assert(
		env_ctrl != null and world_env != null and sun != null and world_env_count == 1,
		"[23/Env] Main scene maintains strictly 1 WorldEnvironment node (count=%d)" % world_env_count
	)

	# Forest 바이옴 적용 -> SSAO, 소프트 섀도우, 조명 대비, background_canvas_max_layer == 2 검증
	env_ctrl.call("apply_floor", MapData.FOREST_FLOOR)
	var env: Environment = world_env.environment
	_assert(
		env != null
		and env.ssao_enabled
		and is_equal_approx(env.ssao_radius, 0.85)
		and is_equal_approx(env.ssao_intensity, 1.6)
		and is_equal_approx(env.ssao_power, 1.5)
		and is_equal_approx(env.ssao_detail, 0.4)
		and env.glow_enabled
		and env.background_canvas_max_layer == 2,
		"[23/Env] Forest applies SSAO (radius=0.85, intensity=1.6, power=1.5, detail=0.4) while preserving glow & background_canvas_max_layer==2"
	)
	_assert(
		sun.visible
		and sun.shadow_enabled
		and is_equal_approx(sun.shadow_blur, 1.4)
		and is_equal_approx(sun.light_energy, 1.45),
		"[23/Env] Forest DirectionalLight3D enables soft shadow_blur=1.4 and sun_energy=1.45"
	)

	# 전투 2D BG_CANVAS 전환 왕복 및 dungeon 복귀 후에도 background_canvas_max_layer == 2 및 단일 WorldEnvironment 불변
	env_ctrl.call("set_combat_canvas_glow_active", true)
	var combat_layer_ok: bool = env.background_mode == Environment.BG_CANVAS and env.background_canvas_max_layer == 2
	env_ctrl.call("set_combat_canvas_glow_active", false)
	env_ctrl.call("apply_floor", MapData.START_FLOOR)
	_assert(
		combat_layer_ok
		and env.ssao_enabled
		and is_equal_approx(env.ssao_radius, 0.72)
		and is_equal_approx(env.ssao_intensity, 1.35)
		and env.background_canvas_max_layer == 2
		and _count_nodes_of_type(main, "WorldEnvironment") == 1,
		"[23/Env] Combat canvas toggle and Dungeon return preserve single WorldEnvironment, SSAO, and background_canvas_max_layer==2"
	)

	main.queue_free()
	await process_frame


## 94. SPEC-23 구역 크기(4x4 / 5x5 / 20x20) 총 인스턴스 불변 및 5회 왕복(3 <-> 1) 누수 0 검증
func test_spec23_region_sizes_and_5x_roundtrip_zero_leaks() -> void:
	print("-- test_spec23_region_sizes_and_5x_roundtrip_zero_leaks --")
	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame

	var totals: Array[int] = []
	var batches: Array[int] = []
	for region_sz: int in [4, 5, 20]:
		var cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")
		cfg.edge_region_size = region_sz
		builder.set_biome_modular_override("forest", cfg)
		builder.build_floor(MapData.FOREST_FLOOR)

		var sum_inst: int = 0
		var sum_batch: int = 0
		for g_name: String in ["ModularWalls", "ModularCorners", "ModularTrees", "ModularEdgeProps", "ModularBankFoliage"]:
			var g_stats: Dictionary = _inspect_modular_multimesh_group(
				builder.outdoor_props_root.get_node_or_null(g_name) if builder.outdoor_props_root != null else null
			)
			sum_inst += int(g_stats["total_instances"])
			sum_batch += int(g_stats["mmi_count"])
		if builder.foliage_multimesh_instance != null and builder.foliage_multimesh_instance.multimesh != null:
			sum_inst += builder.foliage_multimesh_instance.multimesh.instance_count
		totals.append(sum_inst)
		batches.append(sum_batch)

	_assert(
		totals.size() == 3
		and totals[0] > 0
		and totals[0] == totals[1]
		and totals[1] == totals[2]
		and batches[0] >= batches[1]
		and batches[1] >= batches[2]
		and batches[2] < batches[0],
		"[23/Regions] Region sizes 4x4/5x5/20x20 emit identical total instances (%d) while reducing batch count (%d -> %d -> %d)" % [totals[0], batches[0], batches[1], batches[2]]
	)

	# 5x5 기준 Floor 3 <-> Floor 1 5회 연속 왕복 후 잔존 자식·고아 노드 누수 0 검증
	builder.clear_biome_modular_overrides()
	builder.build_floor(MapData.FOREST_FLOOR)
	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var children_before: int = builder.get_child_count()
	var outdoor_before: int = _count_subtree_nodes(builder.outdoor_props_root)

	for _k: int in range(5):
		builder.build_floor(MapData.START_FLOOR)
		builder.build_floor(MapData.FOREST_FLOOR)

	var orphan_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var children_after: int = builder.get_child_count()
	var outdoor_after: int = _count_subtree_nodes(builder.outdoor_props_root)
	_assert(
		children_after == children_before
		and outdoor_after == outdoor_before
		and orphan_after == orphan_before,
		"[23/Regions] 5x consecutive Floor 3 <-> 1 round-trips keep exact node counts (%d/%d) with 0 orphan leaks" % [children_after, outdoor_after]
	)

	builder.queue_free()
	await process_frame


## =========================================================
## SPEC-24 자동화 테스트 스위트 (95 ~ 98)
## =========================================================

## 95. SPEC-24 2K PBR 재질 캐시 로더(bark/rock/floor 9장, 2048x2048, normal/rough/triplanar/uv1) 및 안전 폴백 검증
func test_spec24_pbr_2k_material_loader_and_fallback() -> void:
	print("-- test_spec24_pbr_2k_material_loader_and_fallback --")
	var cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")
	_assert(
		cfg.pbr_floor_base_path == "res://assets/textures/forest/pbr_2k/floor"
		and cfg.pbr_wall_rock_base_path == "res://assets/textures/forest/pbr_2k/rock"
		and cfg.pbr_tree_bark_base_path == "res://assets/textures/forest/pbr_2k/bark"
		and is_equal_approx(cfg.pbr_normal_scale, 0.80)
		and is_equal_approx(cfg.pbr_rock_triplanar_scale, 1.8)
		and is_equal_approx(cfg.pbr_rock_triplanar_sharpness, 4.0)
		and cfg.pbr_bark_uv_scale.is_equal_approx(Vector2(1.0, 2.2)),
		"[24/PBR] Forest BiomeConfig defines 2K PBR base paths and validated projection parameters"
	)

	var reg: AssetRegistry = AssetRegistry.new()
	var rock_cfg: Dictionary = {
		"base_path": cfg.pbr_wall_rock_base_path,
		"normal_scale": cfg.pbr_normal_scale,
		"triplanar": true,
		"triplanar_scale": cfg.pbr_rock_triplanar_scale,
		"triplanar_sharpness": cfg.pbr_rock_triplanar_sharpness,
	}
	var bark_cfg: Dictionary = {
		"base_path": cfg.pbr_tree_bark_base_path,
		"normal_scale": cfg.pbr_normal_scale,
		"triplanar": false,
		"uv1_scale": Vector3(cfg.pbr_bark_uv_scale.x, cfg.pbr_bark_uv_scale.y, 1.0),
	}
	var floor_cfg: Dictionary = {
		"base_path": cfg.pbr_floor_base_path,
		"normal_scale": cfg.pbr_normal_scale,
		"triplanar": false,
		"uv1_scale": Vector3.ONE,
	}

	var rock_mat: StandardMaterial3D = reg.load_pbr_material(rock_cfg)
	var bark_mat: StandardMaterial3D = reg.load_pbr_material(bark_cfg)
	var floor_mat: StandardMaterial3D = reg.load_pbr_material(floor_cfg)

	var all_9_maps_2k: bool = true
	var all_mipmaps_ok: bool = true
	var mats: Array[StandardMaterial3D] = [rock_mat, bark_mat, floor_mat]
	for m: StandardMaterial3D in mats:
		if m == null:
			all_9_maps_2k = false
			all_mipmaps_ok = false
			continue
		var maps_ok: bool = (
			m.albedo_texture != null and m.albedo_texture.get_size() == Vector2(2048.0, 2048.0)
			and m.albedo_color == Color.WHITE
			and is_equal_approx(m.metallic, 0.0)
			and m.texture_filter == BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			and m.texture_repeat
			and m.normal_enabled
			and m.normal_texture != null and m.normal_texture.get_size() == Vector2(2048.0, 2048.0)
			and is_equal_approx(m.normal_scale, 0.80)
			and m.roughness_texture != null and m.roughness_texture.get_size() == Vector2(2048.0, 2048.0)
			and is_equal_approx(m.roughness, 1.0)
			and m.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_RED
		)
		if not maps_ok:
			all_9_maps_2k = false
		for tex: Texture2D in [m.albedo_texture, m.normal_texture, m.roughness_texture]:
			if tex == null:
				all_mipmaps_ok = false
			else:
				var img: Image = tex.get_image()
				if img == null or not img.has_mipmaps():
					all_mipmaps_ok = false

	_assert(
		all_9_maps_2k and all_mipmaps_ok,
		"[24/PBR] AssetRegistry.load_pbr_material() loads all 9 2048x2048 bark/rock/floor maps with mipmaps, normal_scale=0.80, roughness RED, metallic=0"
	)

	_assert(
		rock_mat != null
		and rock_mat.uv1_triplanar
		and rock_mat.uv1_world_triplanar
		and rock_mat.uv1_scale.is_equal_approx(Vector3.ONE / 1.8)
		and is_equal_approx(rock_mat.uv1_triplanar_sharpness, 4.0)
		and bark_mat != null
		and not bark_mat.uv1_triplanar
		and is_equal_approx(bark_mat.uv1_scale.x, 1.0)
		and is_equal_approx(bark_mat.uv1_scale.y, 2.2)
		and floor_mat != null
		and not floor_mat.uv1_triplanar
		and floor_mat.uv1_scale.is_equal_approx(Vector3.ONE),
		"[24/PBR] Projection settings match spec (rock triplanar 1.8m/sharp 4.0, bark uv1_scale.y=2.2, floor uv1_scale=1.0)"
	)

	var rock_mat_cached: StandardMaterial3D = reg.load_pbr_material(rock_cfg)
	var bark_mat_cached: StandardMaterial3D = reg.load_pbr_material(bark_cfg)
	var floor_mat_cached: StandardMaterial3D = reg.load_pbr_material(floor_cfg)
	var missing_mat: StandardMaterial3D = reg.load_pbr_material({"base_path": "res://assets/textures/forest/pbr_2k/does_not_exist"})
	var empty_mat: StandardMaterial3D = reg.load_pbr_material({"base_path": ""})
	reg.clear_cache()
	var rock_mat_reloaded: StandardMaterial3D = reg.load_pbr_material(rock_cfg)
	reg.clear_cache()

	_assert(
		rock_mat_cached == rock_mat
		and bark_mat_cached == bark_mat
		and floor_mat_cached == floor_mat
		and missing_mat == null
		and empty_mat == null
		and rock_mat_reloaded != null
		and rock_mat_reloaded != rock_mat,
		"[24/PBR] Cache returns identical StandardMaterial3D instances, missing/empty paths return null safely, and clear_cache() resets cache"
	)


## 96. SPEC-24 DungeonBuilder 2K PBR 비파괴 오버라이드(Floor/Walls/Corners/Trees), 습지·프롭 격리 및 원본 GLB 무변형 검증
func test_spec24_dungeon_builder_pbr_overrides_and_swamp_isolation() -> void:
	print("-- test_spec24_dungeon_builder_pbr_overrides_and_swamp_isolation --")
	var pre_reg: AssetRegistry = AssetRegistry.new()
	var bank_mesh: Mesh = pre_reg.load_static_module_mesh("res://assets/models/forest/bank_a.glb")
	var corner_mesh: Mesh = pre_reg.load_static_module_mesh("res://assets/models/forest/corner_outer.glb")
	var tree_mesh: Mesh = pre_reg.load_static_module_mesh("res://assets/models/forest/tree_a.glb")
	var bank_orig_mat: Material = bank_mesh.surface_get_material(0) if bank_mesh != null else null
	var corner_orig_mat: Material = corner_mesh.surface_get_material(0) if corner_mesh != null else null
	var tree_orig_mat: Material = tree_mesh.surface_get_material(0) if tree_mesh != null else null

	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.FOREST_FLOOR)

	var floor_mat: StandardMaterial3D = builder.floor_mesh_instance.material_override as StandardMaterial3D if builder.floor_mesh_instance != null else null
	var swamp_mat: StandardMaterial3D = builder.swamp_floor_mesh_instance.material_override as StandardMaterial3D if builder.swamp_floor_mesh_instance != null else null
	var cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")

	_assert(
		floor_mat != null
		and floor_mat.albedo_texture != null
		and floor_mat.albedo_texture.get_size() == Vector2(2048.0, 2048.0)
		and floor_mat.normal_enabled
		and floor_mat.roughness_texture != null
		and swamp_mat != null
		and swamp_mat != floor_mat
		and swamp_mat.roughness_texture == null
		and is_equal_approx(swamp_mat.roughness, cfg.swamp_floor_roughness)
		and swamp_mat.albedo_color.is_equal_approx(cfg.swamp_floor_color),
		"[24/Builder] FloorMesh uses 2K PBR material_override while SwampFloorMesh stays completely isolated"
	)

	var walls_node: Node = builder.outdoor_props_root.get_node_or_null("ModularWalls") if builder.outdoor_props_root != null else null
	var corners_node: Node = builder.outdoor_props_root.get_node_or_null("ModularCorners") if builder.outdoor_props_root != null else null
	var trees_node: Node = builder.outdoor_props_root.get_node_or_null("ModularTrees") if builder.outdoor_props_root != null else null
	var edge_props_node: Node = builder.outdoor_props_root.get_node_or_null("ModularEdgeProps") if builder.outdoor_props_root != null else null
	var bank_foliage_node: Node = builder.outdoor_props_root.get_node_or_null("ModularBankFoliage") if builder.outdoor_props_root != null else null

	var wall_mat: StandardMaterial3D = null
	var walls_ok: bool = walls_node != null and walls_node.get_child_count() > 0
	if walls_ok:
		for ch: Node in walls_node.get_children():
			var mmi: MultiMeshInstance3D = ch as MultiMeshInstance3D
			var m: StandardMaterial3D = mmi.material_override as StandardMaterial3D if mmi != null else null
			if m == null or not m.uv1_triplanar or m.albedo_texture == null or m.albedo_texture.get_size() != Vector2(2048.0, 2048.0):
				walls_ok = false
				break
			if wall_mat == null:
				wall_mat = m
			elif wall_mat != m:
				walls_ok = false
				break

	var corners_ok: bool = corners_node != null and corners_node.get_child_count() > 0 and wall_mat != null
	if corners_ok:
		for ch: Node in corners_node.get_children():
			var mmi: MultiMeshInstance3D = ch as MultiMeshInstance3D
			if mmi == null or mmi.material_override != wall_mat:
				corners_ok = false
				break

	var tree_mat: StandardMaterial3D = null
	var trees_ok: bool = trees_node != null and trees_node.get_child_count() > 0
	if trees_ok:
		for ch: Node in trees_node.get_children():
			var mmi: MultiMeshInstance3D = ch as MultiMeshInstance3D
			var m: StandardMaterial3D = mmi.material_override as StandardMaterial3D if mmi != null else null
			if m == null or m.uv1_triplanar or not is_equal_approx(m.uv1_scale.y, 2.2) or m.albedo_texture == null or m.albedo_texture.get_size() != Vector2(2048.0, 2048.0):
				trees_ok = false
				break
			if tree_mat == null:
				tree_mat = m
			elif tree_mat != m:
				trees_ok = false
				break

	_assert(
		walls_ok and corners_ok and trees_ok and wall_mat != tree_mat,
		"[24/Builder] ModularWalls & ModularCorners share 2K triplanar rock override and ModularTrees share 2K bark override (uv1_scale.y=2.2)"
	)

	var preserved_ok: bool = true
	for group_n: Node in [edge_props_node, bank_foliage_node]:
		if group_n == null:
			preserved_ok = false
			continue
		for ch: Node in group_n.get_children():
			var mmi: MultiMeshInstance3D = ch as MultiMeshInstance3D
			if mmi == null or mmi.material_override != null:
				preserved_ok = false
				break
	if builder.foliage_multimesh_instance == null or builder.foliage_multimesh_instance.material_override != null:
		preserved_ok = false
	var flower_holder: Node3D = builder.get_event_prop_node("f1_plaque_01")
	if flower_holder == null or not _subtree_has_emissive_mesh(flower_holder):
		preserved_ok = false

	# 원본 GLB 캐시 메시의 내장 서페이스 재질은 전혀 변형되지 않았음을 검증
	var glb_unmodified: bool = (
		bank_mesh != null and bank_mesh.surface_get_material(0) == bank_orig_mat and bank_orig_mat != wall_mat
		and corner_mesh != null and corner_mesh.surface_get_material(0) == corner_orig_mat and corner_orig_mat != wall_mat
		and tree_mesh != null and tree_mesh.surface_get_material(0) == tree_orig_mat and tree_orig_mat != tree_mat
	)

	_assert(
		preserved_ok and glb_unmodified,
		"[24/Builder] ModularEdgeProps/ModularBankFoliage/FoliageMultiMesh/EventProps keep unique materials and source GLB surface materials remain unmodified"
	)

	# PBR 경로 비활성/미존재 시 기존 재질로 안전 폴백 검증
	var fallback_cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")
	fallback_cfg.pbr_floor_base_path = ""
	fallback_cfg.pbr_wall_rock_base_path = "res://assets/textures/forest/pbr_2k/missing_rock"
	fallback_cfg.pbr_tree_bark_base_path = ""
	builder.set_biome_modular_override("forest", fallback_cfg)
	builder.build_floor(MapData.FOREST_FLOOR)

	var fb_floor_mat: StandardMaterial3D = builder.floor_mesh_instance.material_override as StandardMaterial3D
	var fb_wall_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularWalls").get_child(0) as MultiMeshInstance3D
	var fb_tree_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularTrees").get_child(0) as MultiMeshInstance3D
	_assert(
		fb_floor_mat != null
		and fb_floor_mat != floor_mat
		and fb_floor_mat.roughness_texture == null
		and fb_wall_mmi.material_override == null
		and fb_tree_mmi.material_override == null,
		"[24/Fallback] Empty/missing PBR paths fall back cleanly to legacy floor material and embedded GLB materials"
	)

	pre_reg.clear_cache()
	builder.queue_free()
	await process_frame


## 97. SPEC-24 바이옴별 태양 각도(-60, -32, 0)·그림자 최대 거리 데이터화 및 실내 복원·단일 WorldEnvironment 불변 검증
func test_spec24_environment_biome_sun_rotation_and_glow_preserved() -> void:
	print("-- test_spec24_environment_biome_sun_rotation_and_glow_preserved --")
	var forest_cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")
	var dungeon_cfg: BiomeConfig = BiomeConfig.get_modular_config("dungeon")
	_assert(
		forest_cfg.sun_rotation_degrees.is_equal_approx(Vector3(-60.0, -32.0, 0.0))
		and is_equal_approx(forest_cfg.sun_shadow_max_distance, 0.0)
		and dungeon_cfg.sun_rotation_degrees.is_equal_approx(Vector3(-45.0, -30.0, 0.0))
		and is_equal_approx(dungeon_cfg.sun_shadow_max_distance, 0.0),
		"[24/Sun] BiomeConfig exposes sun_rotation_degrees (forest=(-60,-32,0)) and sun_shadow_max_distance (0.0 default)"
	)

	var main_scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main: Node = main_scene.instantiate()
	root.add_child(main)
	await process_frame

	var env_ctrl: Node = main.get_node_or_null("EnvironmentController")
	var world_env: WorldEnvironment = main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var sun: DirectionalLight3D = main.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	var torch: OmniLight3D = main.get_node_or_null("PlayerController/TorchLight") as OmniLight3D
	var initial_shadow_dist: float = sun.directional_shadow_max_distance if sun != null else 0.0

	env_ctrl.call("apply_floor", MapData.FOREST_FLOOR)
	var env: Environment = world_env.environment if world_env != null else null
	_assert(
		sun != null
		and sun.visible
		and sun.rotation_degrees.is_equal_approx(Vector3(-60.0, -32.0, 0.0))
		and is_equal_approx(sun.directional_shadow_max_distance, initial_shadow_dist)
		and env != null
		and env.background_mode == Environment.BG_SKY
		and env.background_canvas_max_layer == 2
		and _count_nodes_of_type(main, "WorldEnvironment") == 1,
		"[24/Sun] EnvironmentController.apply_floor(3) sets sun rotation (-60,-32,0), preserves default shadow max distance & background_canvas_max_layer==2"
	)

	# Floor 1(실내 던전) 전환 시 실내 환경 정상 복원 및 단일 WorldEnvironment / Glow 레이어 불변
	env_ctrl.call("apply_floor", MapData.START_FLOOR)
	_assert(
		not sun.visible
		and (torch == null or torch.visible)
		and env.background_mode == Environment.BG_COLOR
		and env.background_canvas_max_layer == 2
		and _count_nodes_of_type(main, "WorldEnvironment") == 1,
		"[24/Sun] Switching to indoor Floor 1 restores BG_COLOR, hides sun, enables torch, and keeps single WorldEnvironment & max_layer==2"
	)

	main.queue_free()
	await process_frame


## 98. SPEC-24 Floor 3 -> 1 -> 3 왕복 빌드 시 2K PBR 캐시 재사용·노드 정리 및 ObjectDB 누수 0 검증
func test_spec24_roundtrip_pbr_cleanup_and_zero_leaks() -> void:
	print("-- test_spec24_roundtrip_pbr_cleanup_and_zero_leaks --")
	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame

	builder.build_floor(MapData.FOREST_FLOOR)
	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var children_before: int = builder.get_child_count()
	var outdoor_before: int = _count_subtree_nodes(builder.outdoor_props_root)

	var floor_mat_first: Material = builder.floor_mesh_instance.material_override
	var wall_mat_first: Material = (builder.outdoor_props_root.get_node("ModularWalls").get_child(0) as MultiMeshInstance3D).material_override
	var tree_mat_first: Material = (builder.outdoor_props_root.get_node("ModularTrees").get_child(0) as MultiMeshInstance3D).material_override

	# Floor 3 -> 1 전환: 실내 던전 바닥 전환 및 숲 전용 노드 완전 정리
	builder.build_floor(MapData.START_FLOOR)
	var indoor_floor_mat: StandardMaterial3D = builder.floor_mesh_instance.material_override as StandardMaterial3D
	var indoor_clean: bool = (
		(builder.outdoor_props_root == null or builder.outdoor_props_root.get_node_or_null("ModularTrees") == null)
		and (builder.outdoor_props_root == null or builder.outdoor_props_root.get_node_or_null("ModularBankFoliage") == null)
		and builder.swamp_floor_mesh_instance == null
		and indoor_floor_mat != null
		and indoor_floor_mat != floor_mat_first
	)

	# Floor 1 -> 3 복귀: 캐시된 2K PBR 재질 동일 인스턴스 재사용 및 노드/고아 0 누수
	builder.build_floor(MapData.FOREST_FLOOR)
	var floor_mat_second: Material = builder.floor_mesh_instance.material_override
	var wall_mat_second: Material = (builder.outdoor_props_root.get_node("ModularWalls").get_child(0) as MultiMeshInstance3D).material_override
	var tree_mat_second: Material = (builder.outdoor_props_root.get_node("ModularTrees").get_child(0) as MultiMeshInstance3D).material_override

	var orphan_after_rt: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var children_after: int = builder.get_child_count()
	var outdoor_after: int = _count_subtree_nodes(builder.outdoor_props_root)

	_assert(
		indoor_clean
		and floor_mat_second == floor_mat_first
		and wall_mat_second == wall_mat_first
		and tree_mat_second == tree_mat_first,
		"[24/RoundTrip] Floor 3 -> 1 restores indoor floor cleanly and Floor 1 -> 3 reuses cached 2K PBR StandardMaterial3D instances"
	)

	builder.queue_free()
	await process_frame
	var orphan_after_free: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_assert(
		children_after == children_before
		and outdoor_after == outdoor_before
		and orphan_after_rt == orphan_before
		and orphan_after_free == orphan_before,
		"[24/RoundTrip] Floor 3 -> 1 -> 3 round-trip and teardown preserve exact node counts (%d/%d) with 0 ObjectDB orphan leaks" % [children_after, outdoor_after]
	)


## =========================================================
## SPEC-25 자동화 테스트 스위트 (99 ~ 102)
## =========================================================

## 99. SPEC-25 비-숲 바이옴 의도적 레이어 생략(OFF) 시 숲 원기둥/수관/덤불 0 누출 및 모듈 벽체+2K PBR 정상 동작 검증
func test_spec25_biome_intentional_omission_no_forest_leak() -> void:
	print("-- test_spec25_biome_intentional_omission_no_forest_leak --")
	var default_cfg: BiomeConfig = BiomeConfig.new()
	var dungeon_cfg: BiomeConfig = BiomeConfig.get_modular_config("dungeon")
	var forest_cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")
	_assert(
		default_cfg.enable_modular_walls
		and default_cfg.enable_modular_corners
		and not default_cfg.enable_modular_trees
		and not default_cfg.enable_procedural_tree_fallback
		and not default_cfg.enable_procedural_canopy
		and default_cfg.enable_modular_edge_props
		and not default_cfg.modular_bank_foliage_enabled
		and not dungeon_cfg.enable_modular_trees
		and not dungeon_cfg.enable_procedural_tree_fallback
		and not dungeon_cfg.enable_procedural_canopy
		and not dungeon_cfg.modular_bank_foliage_enabled
		and forest_cfg.enable_modular_trees
		and forest_cfg.enable_procedural_tree_fallback
		and forest_cfg.enable_procedural_canopy
		and forest_cfg.modular_bank_foliage_enabled,
		"[25/Biome] BiomeConfig separates intentional omission defaults (false) from forest-only tree/canopy/foliage toggles (true)"
	)

	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame

	# 비-숲 모듈형 야외 바이옴(예: 사막/유적): 나무·절차적 폴백·수관·덤불·하단소품 모두 의도적 OFF
	var ruins_cfg: BiomeConfig = BiomeConfig.new()
	ruins_cfg.use_modular_edges = true
	ruins_cfg.enable_modular_walls = true
	ruins_cfg.enable_modular_corners = true
	ruins_cfg.enable_modular_trees = false
	ruins_cfg.enable_procedural_tree_fallback = false
	ruins_cfg.enable_procedural_canopy = false
	ruins_cfg.enable_modular_edge_props = false
	ruins_cfg.modular_bank_foliage_enabled = false
	ruins_cfg.modular_wall_paths = PackedStringArray(["res://assets/models/forest/bank_a.glb"])
	ruins_cfg.modular_outer_corner_paths = PackedStringArray(["res://assets/models/forest/corner_outer.glb"])
	ruins_cfg.pbr_wall_rock_base_path = "res://assets/textures/forest/pbr_2k/rock"
	ruins_cfg.pbr_floor_base_path = "res://assets/textures/forest/pbr_2k/floor"

	builder.set_biome_modular_override("forest", ruins_cfg)
	builder.build_floor(MapData.FOREST_FLOOR)

	var walls_node: Node = builder.outdoor_props_root.get_node_or_null("ModularWalls") if builder.outdoor_props_root != null else null
	var corners_node: Node = builder.outdoor_props_root.get_node_or_null("ModularCorners") if builder.outdoor_props_root != null else null
	var walls_stats: Dictionary = _inspect_modular_multimesh_group(walls_node)
	var first_wall_mmi: MultiMeshInstance3D = walls_node.get_child(0) as MultiMeshInstance3D if walls_node != null and walls_node.get_child_count() > 0 else null
	var wall_pbr_mat: StandardMaterial3D = first_wall_mmi.material_override as StandardMaterial3D if first_wall_mmi != null else null
	var floor_pbr_mat: StandardMaterial3D = builder.floor_mesh_instance.material_override as StandardMaterial3D if builder.floor_mesh_instance != null else null

	_assert(
		builder.trunk_multimesh_instance == null
		and builder.foliage_multimesh_instance == null
		and builder.outdoor_props_root != null
		and builder.outdoor_props_root.get_node_or_null("ModularTrees") == null
		and builder.outdoor_props_root.get_node_or_null("ModularCanopy") == null
		and builder.outdoor_props_root.get_node_or_null("ModularBankFoliage") == null
		and builder.outdoor_props_root.get_node_or_null("ModularEdgeProps") == null
		and int(walls_stats["total_instances"]) == 328
		and corners_node != null
		and wall_pbr_mat != null and wall_pbr_mat.uv1_triplanar
		and floor_pbr_mat != null and floor_pbr_mat.roughness_texture != null,
		"[25/Omission] Non-forest modular biome emits 0 trunks/canopy/bank_foliage/edge_props while building 328 PBR walls & corners"
	)

	# enable_modular_trees=true + 누락 GLB + enable_procedural_tree_fallback=false -> 원기둥/수관 누출 0건 검증
	ruins_cfg.enable_modular_trees = true
	ruins_cfg.modular_tree_paths = PackedStringArray(["res://assets/models/forest/__missing_spec25_tree__.glb"])
	ruins_cfg.enable_procedural_tree_fallback = false
	ruins_cfg.enable_procedural_canopy = false
	builder.build_floor(MapData.FOREST_FLOOR)
	_assert(
		builder.trunk_multimesh_instance == null
		and builder.foliage_multimesh_instance == null
		and builder.outdoor_props_root.get_node_or_null("ModularTrees") == null,
		"[25/Omission] Missing tree GLB with enable_procedural_tree_fallback=false omits procedural forest cylinders cleanly"
	)

	builder.clear_biome_modular_overrides()
	builder.queue_free()
	await process_frame


## 100. SPEC-25 실내(dungeon, use_modular_edges=false) 공통 EventProps 단일/다중 props 배치, 바닥 마커 자동 생략 및 가시성 API 검증
func test_spec25_unified_indoor_outdoor_event_props() -> void:
	print("-- test_spec25_unified_indoor_outdoor_event_props --")
	var base_events: Dictionary = MapData.get_floor_events(MapData.START_FLOOR).duplicate(true)

	# 단일 3D 이벤트 프롭 (rotation/scale 포함) — (3, 1) 기존 석판 이벤트에 적용
	var single_ev: Dictionary = (base_events[Vector2i(3, 1)] as Dictionary).duplicate(true)
	single_ev["prop_scene"] = "res://assets/models/forest/event_flower.glb"
	single_ev["prop_offset"] = Vector3(0.20, 0.0, -0.30)
	single_ev["prop_rotation_degrees"] = Vector3(0.0, 90.0, 0.0)
	single_ev["prop_scale"] = Vector3(1.1, 1.1, 1.1)
	base_events[Vector2i(3, 1)] = single_ev

	# 다중 props 배열 이벤트 — (5, 1)에 제단 + 화로 2개 배치 (상위 prop_scene이 함께 있어도 props 우선·중복 0건)
	base_events[Vector2i(5, 1)] = {
		"id": "b1f_altar_multi",
		"type": "message",
		"trigger": "on_interact",
		"once": false,
		"prop_scene": "res://assets/models/forest/event_flower.glb",
		"props": [
			{
				"name": "altar",
				"prop_scene": "res://assets/models/forest/event_flower.glb",
				"prop_offset": Vector3(0.0, 0.0, -0.35),
				"prop_rotation_degrees": Vector3(0.0, 180.0, 0.0),
				"prop_scale": Vector3(1.2, 1.2, 1.2),
			},
			{
				"name": "brazier_l",
				"prop_fallback": "glow_flower",
				"prop_offset": Vector3(-0.55, 0.0, -0.25),
				"prop_light_color": Color(1.0, 0.666667, 0.333333, 1.0),
				"prop_light_energy": 0.8,
				"prop_light_range": 3.5,
			},
		],
		"data": {
			"text": "EVENT_CRYPT_B1F_PLAQUE",
		},
	}

	MapData.set_floor_events_override(MapData.START_FLOOR, base_events)

	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	# SPEC-25: use_modular_edges=false 실내 바이옴에서도 공통 EventProps가 동작함을 명시 검증
	var non_modular_indoor_cfg: BiomeConfig = BiomeConfig.get_modular_config("dungeon")
	non_modular_indoor_cfg.use_modular_edges = false
	builder.set_biome_modular_override("dungeon", non_modular_indoor_cfg)
	builder.build_floor(MapData.START_FLOOR)

	var single_node: Node3D = builder.get_event_prop_node("b1f_plaque_01")
	var multi_node: Node3D = builder.get_event_prop_node("b1f_altar_multi")
	var altar_child: Node3D = multi_node.get_node_or_null("altar") as Node3D if multi_node != null else null
	var brazier_child: Node3D = multi_node.get_node_or_null("brazier_l") as Node3D if multi_node != null else null
	var exp_single_pos: Vector3 = MapData.grid_to_world(Vector2i(3, 1), builder.tile_size, 0.0) + Vector3(0.20, 0.0, -0.30)

	_assert(
		builder.outdoor_props_root == null
		and builder.event_props_root != null
		and builder.event_props_root.get_parent() == builder
		and single_node != null
		and single_node.get_parent() == builder.event_props_root
		and single_node.position.is_equal_approx(exp_single_pos)
		and single_node.rotation_degrees.is_equal_approx(Vector3(0.0, 90.0, 0.0))
		and single_node.scale.is_equal_approx(Vector3(1.1, 1.1, 1.1)),
		"[25/EventProps] Indoor dungeon (use_modular_edges=false) spawns single EventProp under DungeonBuilder/EventProps with offset/rot/scale"
	)

	_assert(
		multi_node != null
		and multi_node.get_child_count() == 2
		and altar_child != null
		and altar_child.position.is_equal_approx(Vector3(0.0, 0.0, -0.35))
		and altar_child.rotation_degrees.is_equal_approx(Vector3(0.0, 180.0, 0.0))
		and altar_child.scale.is_equal_approx(Vector3(1.2, 1.2, 1.2))
		and brazier_child != null
		and brazier_child.position.is_equal_approx(Vector3(-0.55, 0.0, -0.25))
		and _subtree_has_emissive_mesh(brazier_child),
		"[25/EventProps] Multi-prop array spawns exact 2 children (altar + brazier_l) with transforms and ignores duplicate top-level prop_scene"
	)

	# 3D EventProp이 생성된 실내 칸((3,1), (5,1))은 바닥 평면 마커 자동 생략, 일반 이벤트 칸((1,2))은 유지
	var marker_tiles: Dictionary = _collect_horizontal_mesh_tile_coords(builder.event_marker_mesh_instance.mesh, builder.tile_size)
	builder.set_event_prop_visible("b1f_altar_multi", false)
	var hidden_ok: bool = multi_node != null and not multi_node.visible
	builder.set_event_prop_visible("b1f_altar_multi", true)
	var shown_ok: bool = multi_node != null and multi_node.visible
	_assert(
		not builder.last_event_marker_positions.has(Vector2i(3, 1))
		and not marker_tiles.has(Vector2i(3, 1))
		and not builder.last_event_marker_positions.has(Vector2i(5, 1))
		and not marker_tiles.has(Vector2i(5, 1))
		and builder.last_event_marker_positions.has(Vector2i(1, 2))
		and marker_tiles.has(Vector2i(1, 2))
		and hidden_ok
		and shown_ok,
		"[25/EventProps] Indoor 3D EventProps suppress flat floor markers at (3,1)/(5,1), keep (1,2), and support set_event_prop_visible()"
	)

	MapData.clear_floor_events_overrides()
	builder.queue_free()
	await process_frame


## 101. SPEC-25 hide_when_triggered 완료 상태 복원(sync_triggered_event_props + EventManager) 및 1->3->1 왕복 0 누수 검증
func test_spec25_event_prop_triggered_visibility_and_cleanup() -> void:
	print("-- test_spec25_event_prop_triggered_visibility_and_cleanup --")
	var test_events: Dictionary = {
		Vector2i(3, 1): {
			"id": "b1f_hide_once_prop",
			"type": "message",
			"trigger": "on_interact",
			"once": true,
			"hide_when_triggered": true,
			"prop_fallback": "glow_flower",
			"data": {"text": "EVENT_CRYPT_B1F_PLAQUE"},
		},
		Vector2i(5, 1): {
			"id": "b1f_keep_once_prop",
			"type": "message",
			"trigger": "on_interact",
			"once": true,
			"hide_when_triggered": false,
			"prop_fallback": "glow_flower",
			"data": {"text": "EVENT_CRYPT_B1F_PLAQUE"},
		},
	}
	MapData.set_floor_events_override(MapData.START_FLOOR, test_events)

	var gs: GameState = GameState.new()
	var builder: DungeonBuilder = DungeonBuilder.new()
	builder.game_state = gs
	var ev_mgr_script: Script = load("res://scripts/event_manager.gd") as Script
	var ev_mgr: Node = ev_mgr_script.new() as Node
	ev_mgr.set("game_state", gs)
	ev_mgr.set("dungeon_builder", builder)
	root.add_child(gs)
	root.add_child(builder)
	root.add_child(ev_mgr)
	await process_frame

	builder.build_floor(MapData.START_FLOOR)
	var hide_node: Node3D = builder.get_event_prop_node("b1f_hide_once_prop")
	var keep_node: Node3D = builder.get_event_prop_node("b1f_keep_once_prop")
	var initial_visible: bool = hide_node != null and hide_node.visible and keep_node != null and keep_node.visible

	# EventManager 1회성 트리거 -> hide_when_triggered=true 프롭만 즉시 숨김
	var trig1: bool = bool(ev_mgr.call("try_trigger", MapData.START_FLOOR, Vector2i(3, 1), "on_interact"))
	var trig2: bool = bool(ev_mgr.call("try_trigger", MapData.START_FLOOR, Vector2i(5, 1), "on_interact"))
	var after_trigger_ok: bool = trig1 and trig2 and not hide_node.visible and keep_node.visible

	# 층 재빌드 시 GameState.triggered_events 기반 sync_triggered_event_props() 자동 복원 검증
	builder.build_floor(MapData.START_FLOOR)
	var rebuilt_hide: Node3D = builder.get_event_prop_node("b1f_hide_once_prop")
	var rebuilt_keep: Node3D = builder.get_event_prop_node("b1f_keep_once_prop")
	var auto_sync_ok: bool = rebuilt_hide != null and not rebuilt_hide.visible and rebuilt_keep != null and rebuilt_keep.visible

	# 명시적 sync_triggered_event_props({}) 호출 시 미완료 상태로 재표시 검증
	builder.sync_triggered_event_props({})
	var reset_sync_ok: bool = rebuilt_hide.visible and rebuilt_keep.visible

	_assert(
		initial_visible and after_trigger_ok and auto_sync_ok and reset_sync_ok,
		"[25/Triggered] hide_when_triggered hides prop on EventManager 1-time trigger and restores state via sync_triggered_event_props()"
	)

	# Floor 1 -> 3 -> 1 왕복 시 EventProps 잔존 노드 0 및 ObjectDB 고아 노드 누수 0 검증
	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var f1_children_before: int = builder.get_child_count()
	var f1_ep_before: int = _count_subtree_nodes(builder.event_props_root)

	builder.build_floor(MapData.FOREST_FLOOR)
	var f3_has_only_forest_prop: bool = (
		builder.get_event_prop_node("f1_plaque_01") != null
		and builder.get_event_prop_node("b1f_hide_once_prop") == null
	)
	builder.build_floor(MapData.START_FLOOR)

	var f1_children_after: int = builder.get_child_count()
	var f1_ep_after: int = _count_subtree_nodes(builder.event_props_root)
	var f1_has_only_b1_props: bool = (
		builder.get_event_prop_node("b1f_hide_once_prop") != null
		and builder.get_event_prop_node("f1_plaque_01") == null
	)
	var orphan_after_rt: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	MapData.clear_floor_events_overrides()
	ev_mgr.queue_free()
	builder.queue_free()
	gs.queue_free()
	await process_frame
	var orphan_after_free: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_assert(
		f3_has_only_forest_prop
		and f1_has_only_b1_props
		and f1_children_after == f1_children_before
		and f1_ep_after == f1_ep_before
		and orphan_after_rt == orphan_before
		and orphan_after_free == orphan_before,
		"[25/Cleanup] Floor 1 -> 3 -> 1 round-trip cleanly swaps EventProps with exact counts (%d/%d) and 0 ObjectDB leaks" % [f1_children_after, f1_ep_after]
	)


## 102. SPEC-25 MapData extra_reserved_cells 플래너 병합 및 Floor 3 숲 1867 인스턴스 100% 회귀 검증
func test_spec25_extra_reserved_cells_and_forest_regression() -> void:
	print("-- test_spec25_extra_reserved_cells_and_forest_regression --")
	var base_plan: Dictionary = DungeonEdgePlanner.generate(MapData.FOREST_FLOOR)
	var base_edge_props: Array = base_plan.get("edge_props", []) as Array
	var sample_cell: Vector2i = Vector2i(5, 1)
	if not base_edge_props.is_empty():
		sample_cell = (base_edge_props[0] as Dictionary).get("p", Vector2i(5, 1)) as Vector2i

	MapData.set_floor_extra_reserved_cells_override(MapData.FOREST_FLOOR, [sample_cell])
	var fetched_extra: Array[Vector2i] = MapData.get_floor_extra_reserved_cells(MapData.FOREST_FLOOR)

	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.FOREST_FLOOR)

	var reserved_list: Array = builder.last_modular_plan.get("reserved", []) as Array
	var filtered_edge_props: Array = builder.last_modular_plan.get("edge_props", []) as Array
	var filtered_trees: Array = builder.last_modular_plan.get("trees", []) as Array
	var sample_prop_count: int = 0
	for ep_raw: Variant in filtered_edge_props:
		if (ep_raw as Dictionary).get("p", Vector2i(-1, -1)) == sample_cell:
			sample_prop_count += 1
	var sample_tree_count: int = 0
	for tr_raw: Variant in filtered_trees:
		if (tr_raw as Dictionary).get("p", Vector2i(-1, -1)) == sample_cell:
			sample_tree_count += 1

	_assert(
		fetched_extra.size() == 1
		and fetched_extra[0] == sample_cell
		and reserved_list.has(sample_cell)
		and sample_prop_count == 0
		and sample_tree_count == 0,
		"[25/Reserved] MapData.extra_reserved_cells merges %s into DungeonEdgePlanner reserved list and clears auto edge_props/trees" % str(sample_cell)
	)

	# 기본 Floor 3 (forest) 100% 회귀 보존 (328 walls, 108 corners, 88 trees, 132 edge_props, 507 bank_foliage, 704 canopy = 1867)
	MapData.clear_floor_extra_reserved_cells_overrides()
	builder.build_floor(MapData.FOREST_FLOOR)

	var w_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularWalls"))["total_instances"])
	var c_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularCorners"))["total_instances"])
	var t_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularTrees"))["total_instances"])
	var p_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularEdgeProps"))["total_instances"])
	var bf_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularBankFoliage"))["total_instances"])
	var can_cnt: int = builder.foliage_multimesh_instance.multimesh.instance_count if builder.foliage_multimesh_instance != null and builder.foliage_multimesh_instance.multimesh != null else 0
	var total_inst: int = w_cnt + c_cnt + t_cnt + p_cnt + bf_cnt + can_cnt

	_assert(
		w_cnt == 328
		and c_cnt == 108
		and t_cnt == 88
		and p_cnt == 132
		and bf_cnt == 507
		and can_cnt == 704
		and total_inst == 1867
		and builder.event_props_root != null
		and builder.get_event_prop_node("f1_plaque_01") != null,
		"[25/Regression] Default Floor 3 preserves exact 1867 forest instances (W=%d C=%d T=%d P=%d BF=%d Can=%d) and common EventProps/f1_plaque_01" % [w_cnt, c_cnt, t_cnt, p_cnt, bf_cnt, can_cnt]
	)

	builder.queue_free()
	await process_frame


## =========================================================
## SPEC-26 자동화 테스트 스위트 (103 ~ 106)
## =========================================================

## 103. SPEC-26 지하 저수조 5종 GLB 모듈 로드, UV(ARRAY_TEX_UV), 재질 슬롯 및 2.2m 치수 계약 검증
func test_spec26_dungeon_5_modules_load_uv_and_materials() -> void:
	print("-- test_spec26_dungeon_5_modules_load_uv_and_materials --")
	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var reg: AssetRegistry = AssetRegistry.new()

	var dungeon_paths: Array[String] = [
		"res://assets/models/dungeon/bank_a.glb",
		"res://assets/models/dungeon/bank_b.glb",
		"res://assets/models/dungeon/bank_c.glb",
		"res://assets/models/dungeon/corner_outer.glb",
		"res://assets/models/dungeon/prop_lantern_a.glb",
	]

	var loaded_ok: int = 0
	var uv_mat_ok: int = 0
	var bounds_ok: bool = true
	var lantern_emissive_ok: bool = false

	for path: String in dungeon_paths:
		var mesh: Mesh = reg.load_static_module_mesh(path)
		if mesh != null and mesh.get_aabb().has_volume():
			loaded_ok += 1
			if _mesh_has_complete_uv_and_materials(mesh):
				uv_mat_ok += 1
			var box: AABB = mesh.get_aabb()
			var fname: String = path.get_file().to_lower()
			if fname.begins_with("bank"):
				if absf(box.size.x - 2.0) >= 0.002 or not (box.position.y < 0.0) or not is_equal_approx(box.end.y, 2.55):
					bounds_ok = false
			elif fname.begins_with("corner"):
				if box.size.x > 0.85 or box.size.z > 0.85 or not is_equal_approx(box.end.y, 2.55):
					bounds_ok = false
			elif fname.begins_with("prop_lantern"):
				if box.size.x > 0.45 or box.size.y > 0.65 or box.size.z > 0.32:
					bounds_ok = false
				for s: int in range(mesh.get_surface_count()):
					var m: Material = mesh.surface_get_material(s)
					if m is BaseMaterial3D and (m as BaseMaterial3D).emission_enabled:
						lantern_emissive_ok = true

	reg.clear_cache()
	var orphan_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert(
		loaded_ok == 5
		and uv_mat_ok == 5
		and bounds_ok
		and lantern_emissive_ok
		and orphan_after == orphan_before,
		"[26/Assets] All 5 dungeon cistern GLBs load cleanly with complete UVs/materials, 2.55m ceiling fit, emissive lantern, and 0 leaks (%d/5)" % loaded_ok
	)


## 104. SPEC-26 Floor 1(dungeon) 모듈 빌드(Walls/Corners/벽걸이 Lantern Y>1.0m), 천장·문 보존 및 숲 요소 0 누출 검증
func test_spec26_dungeon_floor1_modular_build_and_zero_forest_leak() -> void:
	print("-- test_spec26_dungeon_floor1_modular_build_and_zero_forest_leak --")
	var cfg: BiomeConfig = BiomeConfig.get_modular_config("dungeon")
	_assert(
		cfg.use_modular_edges
		and cfg.enable_modular_walls
		and cfg.enable_modular_corners
		and cfg.enable_modular_edge_props
		and not cfg.enable_modular_trees
		and not cfg.enable_procedural_tree_fallback
		and not cfg.enable_procedural_canopy
		and not cfg.modular_bank_foliage_enabled
		and is_equal_approx(cfg.modular_edge_prop_height_offset, 1.42),
		"[26/Config] Dungeon BiomeConfig enables cistern modular walls/corners/lanterns (Y=1.42m) while keeping all forest layers OFF"
	)

	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.START_FLOOR)

	var walls_node: Node = builder.outdoor_props_root.get_node_or_null("ModularWalls") if builder.outdoor_props_root != null else null
	var corners_node: Node = builder.outdoor_props_root.get_node_or_null("ModularCorners") if builder.outdoor_props_root != null else null
	var props_node: Node = builder.outdoor_props_root.get_node_or_null("ModularEdgeProps") if builder.outdoor_props_root != null else null

	var w_stats: Dictionary = _inspect_modular_multimesh_group(walls_node)
	var c_stats: Dictionary = _inspect_modular_multimesh_group(corners_node)
	var p_stats: Dictionary = _inspect_modular_multimesh_group(props_node)
	var w_variants: Dictionary = _collect_multimesh_variant_tags(walls_node)

	var exp_edges: int = (builder.last_modular_plan.get("edges", []) as Array).size()
	var exp_corners: int = (builder.last_modular_plan.get("outer_corners", []) as Array).size()
	var exp_props: int = (builder.last_modular_plan.get("edge_props", []) as Array).size()

	# 모든 벽걸이 랜턴의 배치 Transform(Y=1.42m) 및 구역별 MultiMesh custom_aabb.position.y(> 1.0m) 전수 검사
	# (--headless 더미 렌더러는 MultiMesh.get_instance_transform()이 항등 변환을 반환하므로 CPU 계획 + custom_aabb를 검증)
	var planned_edge_props: Array = builder.last_modular_plan.get("edge_props", []) as Array
	var all_lanterns_elevated: bool = (not planned_edge_props.is_empty()) and int(p_stats["total_instances"]) == planned_edge_props.size()
	var min_lantern_y: float = INF
	for ep_raw: Variant in planned_edge_props:
		var ly: float = ((ep_raw as Dictionary).get("xf", Transform3D.IDENTITY) as Transform3D).origin.y
		min_lantern_y = minf(min_lantern_y, ly)
		if ly <= 1.0:
			all_lanterns_elevated = false
	if props_node != null:
		for ch: Node in props_node.get_children():
			var mmi: MultiMeshInstance3D = ch as MultiMeshInstance3D
			if mmi == null or mmi.custom_aabb.position.y <= 1.0:
				all_lanterns_elevated = false

	_assert(
		builder.last_wall_quad_count == 0
		and int(w_stats["total_instances"]) == exp_edges and exp_edges > 0 and w_variants.size() == 3 and bool(w_stats["all_custom_aabb_valid"])
		and int(c_stats["total_instances"]) == exp_corners and exp_corners > 0 and bool(c_stats["all_custom_aabb_valid"])
		and int(p_stats["total_instances"]) == exp_props and exp_props > 0 and bool(p_stats["all_custom_aabb_valid"])
		and all_lanterns_elevated and is_equal_approx(min_lantern_y, 1.42),
		"[26/Builder] Floor 1 builds %d walls (3 variants), %d corners, and %d elevated wall lanterns (min_y=%.2fm > 1.0m)" % [exp_edges, exp_corners, exp_props, min_lantern_y]
	)

	_assert(
		builder.trunk_multimesh_instance == null
		and builder.foliage_multimesh_instance == null
		and builder.swamp_floor_mesh_instance == null
		and builder.outdoor_props_root.get_node_or_null("ModularTrees") == null
		and builder.outdoor_props_root.get_node_or_null("ModularCanopy") == null
		and builder.outdoor_props_root.get_node_or_null("ModularBankFoliage") == null
		and builder.outdoor_props_root.get_node_or_null("SurfaceEffects") == null
		and builder.ceiling_mesh_instance != null and builder.ceiling_mesh_instance.mesh != null
		and builder.door_mesh_instance != null and is_equal_approx(builder.door_mesh_instance.mesh.get_aabb().size.y, 2.2),
		"[26/Builder] Floor 1 emits 0 forest elements while preserving indoor CeilingMesh and 2.2m DoorMesh"
	)

	builder.queue_free()
	await process_frame


## 105. SPEC-26 Floor 1 WaterFloorMesh 비중복 분할(중복 0건) 및 dungeon 2K PBR 비파괴 적용 검증
func test_spec26_dungeon_water_floor_partition_and_2k_pbr() -> void:
	print("-- test_spec26_dungeon_water_floor_partition_and_2k_pbr --")
	var pre_reg: AssetRegistry = AssetRegistry.new()
	var bank_mesh: Mesh = pre_reg.load_static_module_mesh("res://assets/models/dungeon/bank_a.glb")
	var corner_mesh: Mesh = pre_reg.load_static_module_mesh("res://assets/models/dungeon/corner_outer.glb")
	var bank_orig_mat: Material = bank_mesh.surface_get_material(0) if bank_mesh != null else null
	var corner_orig_mat: Material = corner_mesh.surface_get_material(0) if corner_mesh != null else null

	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.START_FLOOR)

	var total_walkable: int = (builder.last_modular_plan.get("ground", []) as Array).size()
	var floor_tiles: Dictionary = _collect_horizontal_mesh_tile_coords(builder.floor_mesh_instance.mesh, builder.tile_size)
	var water_tiles: Dictionary = _collect_horizontal_mesh_tile_coords(
		builder.water_floor_mesh_instance.mesh if builder.water_floor_mesh_instance != null else null,
		builder.tile_size
	)
	var overlap_count: int = 0
	for k: Variant in water_tiles.keys():
		if floor_tiles.has(k):
			overlap_count += 1

	var water_mat: StandardMaterial3D = builder.water_floor_mesh_instance.material_override as StandardMaterial3D if builder.water_floor_mesh_instance != null else null
	var cfg: BiomeConfig = BiomeConfig.get_modular_config("dungeon")
	_assert(
		builder.water_floor_mesh_instance != null
		and builder.last_water_floor_quad_count == 4
		and builder.last_default_floor_quad_count + builder.last_water_floor_quad_count == total_walkable
		and overlap_count == 0
		and water_mat != null
		and is_equal_approx(water_mat.roughness, cfg.water_floor_roughness)
		and water_mat.albedo_color.is_equal_approx(cfg.water_floor_color),
		"[26/Water] Floor 1 partitions FloorMesh (%d) + WaterFloorMesh (%d) == %d walkable tiles with 0 overlap and teal low-roughness (%.2f)" % [builder.last_default_floor_quad_count, builder.last_water_floor_quad_count, total_walkable, cfg.water_floor_roughness]
	)

	var floor_mat: StandardMaterial3D = builder.floor_mesh_instance.material_override as StandardMaterial3D
	var ceiling_mat: StandardMaterial3D = builder.ceiling_mesh_instance.material_override as StandardMaterial3D
	var wall_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularWalls").get_child(0) as MultiMeshInstance3D
	var corner_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularCorners").get_child(0) as MultiMeshInstance3D
	var lantern_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularEdgeProps").get_child(0) as MultiMeshInstance3D
	var wall_mat: StandardMaterial3D = _get_mmi_surface_material(wall_mmi, 0) as StandardMaterial3D
	var corner_mat: StandardMaterial3D = _get_mmi_surface_material(corner_mmi, 0) as StandardMaterial3D

	var pbr_ok: bool = (
		floor_mat != null
		and floor_mat.albedo_texture != null and floor_mat.albedo_texture.get_size() == Vector2(2048.0, 2048.0)
		and floor_mat.normal_enabled and floor_mat.roughness_texture != null
		and floor_mat != water_mat
		and wall_mat != null
		and not wall_mat.uv1_triplanar
		and wall_mat.albedo_texture != null and wall_mat.albedo_texture.get_size() == Vector2(2048.0, 2048.0)
		and wall_mat.normal_enabled and wall_mat.roughness_texture != null
		and corner_mat != null
		and corner_mat.albedo_texture != null and corner_mat.albedo_texture.get_size() == Vector2(2048.0, 2048.0)
		and corner_mat.normal_enabled and corner_mat.roughness_texture != null
		and ceiling_mat != null
		and ceiling_mat.albedo_texture != null and ceiling_mat.albedo_texture.get_size() == Vector2(2048.0, 2048.0)
		and ceiling_mat.normal_enabled and ceiling_mat.roughness_texture != null
		and lantern_mmi.material_override == null
	)
	var glb_untouched: bool = (
		bank_mesh != null and bank_mesh.surface_get_material(0) == bank_orig_mat and bank_orig_mat != wall_mat
		and corner_mesh != null and corner_mesh.surface_get_material(0) == corner_orig_mat and corner_orig_mat != corner_mat
	)

	_assert(
		pbr_ok and glb_untouched,
		"[26/PBR] Dungeon 2K PBR applies non-destructively to FloorMesh & Walls/Corners/Ceiling while preserving lantern materials and source GLBs"
	)

	pre_reg.clear_cache()
	builder.queue_free()
	await process_frame


## 106. SPEC-26 Floor 1(dungeon) <-> Floor 3(forest) 왕복 누수 0, 숲 1867 회귀 및 청록 안개/호박색 횃불 대비 검증
func test_spec26_dungeon_forest_roundtrip_and_environment_contrast() -> void:
	print("-- test_spec26_dungeon_forest_roundtrip_and_environment_contrast --")
	var main_scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main: Node = main_scene.instantiate()
	root.add_child(main)
	await process_frame

	var env_ctrl: Node = main.get_node_or_null("EnvironmentController")
	var world_env: WorldEnvironment = main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var sun: DirectionalLight3D = main.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	var torch: OmniLight3D = main.get_node_or_null("PlayerController/TorchLight") as OmniLight3D
	var env: Environment = world_env.environment if world_env != null else null

	env_ctrl.call("apply_floor", MapData.START_FLOOR)
	var dungeon_env_ok: bool = (
		env != null
		and env.background_mode == Environment.BG_COLOR
		and env.fog_enabled
		and env.fog_light_color.is_equal_approx(Color(0.176471, 0.388235, 0.458824, 1.0))
		and is_equal_approx(env.fog_depth_begin, 3.5)
		and is_equal_approx(env.fog_depth_end, 15.0)
		and env.ambient_light_color.is_equal_approx(Color(0.274510, 0.431373, 0.521569, 1.0))
		and is_equal_approx(env.ambient_light_energy, 0.62)
		and env.ssao_enabled
		and is_equal_approx(env.ssao_radius, 0.72)
		and is_equal_approx(env.ssao_intensity, 1.35)
		and torch != null and torch.visible
		and torch.light_color.is_equal_approx(Color(1.0, 0.886275, 0.768627, 1.0))
		and is_equal_approx(torch.light_energy, 0.62)
		and is_equal_approx(torch.omni_range, 5.5)
		and not sun.visible
		and env.background_canvas_max_layer == 2
		and _count_nodes_of_type(main, "WorldEnvironment") == 1
	)

	env_ctrl.call("apply_floor", MapData.FOREST_FLOOR)
	var forest_env_ok: bool = (
		sun.visible
		and sun.rotation_degrees.is_equal_approx(Vector3(-60.0, -32.0, 0.0))
		and not torch.visible
		and env.background_mode == Environment.BG_SKY
		and env.background_canvas_max_layer == 2
		and _count_nodes_of_type(main, "WorldEnvironment") == 1
	)

	env_ctrl.call("apply_floor", MapData.START_FLOOR)
	var dungeon_return_ok: bool = (
		not sun.visible
		and torch.visible
		and env.background_mode == Environment.BG_COLOR
		and env.background_canvas_max_layer == 2
	)

	_assert(
		dungeon_env_ok and forest_env_ok and dungeon_return_ok,
		"[26/Env] Dungeon applies teal fog (#2d6375, 3.5..15.0m), cool ambient (#466e85, 0.62), neutral fill torch (#ffe2c4, 0.62, 5.5m), SSAO (0.72/1.35) and toggles cleanly with Forest"
	)

	main.queue_free()
	await process_frame

	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.FOREST_FLOOR)

	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var f3_children_before: int = builder.get_child_count()
	var f3_outdoor_before: int = _count_subtree_nodes(builder.outdoor_props_root)

	for _k: int in range(2):
		builder.build_floor(MapData.START_FLOOR)
		builder.build_floor(MapData.FOREST_FLOOR)

	var f3_children_after: int = builder.get_child_count()
	var f3_outdoor_after: int = _count_subtree_nodes(builder.outdoor_props_root)
	var w_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularWalls"))["total_instances"])
	var c_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularCorners"))["total_instances"])
	var t_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularTrees"))["total_instances"])
	var p_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularEdgeProps"))["total_instances"])
	var bf_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularBankFoliage"))["total_instances"])
	var can_cnt: int = builder.foliage_multimesh_instance.multimesh.instance_count if builder.foliage_multimesh_instance != null and builder.foliage_multimesh_instance.multimesh != null else 0
	var forest_total: int = w_cnt + c_cnt + t_cnt + p_cnt + bf_cnt + can_cnt
	var no_water_on_forest: bool = (builder.water_floor_mesh_instance == null)
	var orphan_after_rt: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	builder.queue_free()
	await process_frame
	var orphan_after_free: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_assert(
		f3_children_after == f3_children_before
		and f3_outdoor_after == f3_outdoor_before
		and no_water_on_forest
		and forest_total == 1867
		and orphan_after_rt == orphan_before
		and orphan_after_free == orphan_before,
		"[26/RoundTrip] Dungeon <-> Forest round-trips preserve exact 1867 forest instances, node counts (%d/%d), and 0 ObjectDB leaks" % [f3_children_after, f3_outdoor_after]
	)


## =========================================================
## SPEC-27 자동화 테스트 스위트 (107 ~ 110)
## =========================================================

## 107. SPEC-27 지하 저수조 6종 GLB(vault_rib.glb 포함) 로드, 치수/헤드룸, UV/재질 및 랜턴 발광 강화 검증
func test_spec27_dungeon_vault_rib_module_and_6_module_validation() -> void:
	print("-- test_spec27_dungeon_vault_rib_module_and_6_module_validation --")
	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var reg: AssetRegistry = AssetRegistry.new()

	var dungeon_6_paths: Array[String] = [
		"res://assets/models/dungeon/bank_a.glb",
		"res://assets/models/dungeon/bank_b.glb",
		"res://assets/models/dungeon/bank_c.glb",
		"res://assets/models/dungeon/corner_outer.glb",
		"res://assets/models/dungeon/prop_lantern_a.glb",
		"res://assets/models/dungeon/vault_rib.glb",
	]

	var loaded_ok: int = 0
	var uv_mat_ok: int = 0
	var bank_corner_255_ok: bool = true
	var lantern_emissive_energy: float = 0.0

	for path: String in dungeon_6_paths:
		var mesh: Mesh = reg.load_static_module_mesh(path)
		if mesh != null and mesh.get_aabb().has_volume():
			loaded_ok += 1
			if _mesh_has_complete_uv_and_materials(mesh):
				uv_mat_ok += 1
			var fname: String = path.get_file().to_lower()
			var box: AABB = mesh.get_aabb()
			if fname.begins_with("bank") or fname.begins_with("corner"):
				if not is_equal_approx(box.end.y, 2.55):
					bank_corner_255_ok = false
			elif fname.begins_with("prop_lantern"):
				for s: int in range(mesh.get_surface_count()):
					var m: Material = mesh.surface_get_material(s)
					if m is BaseMaterial3D and (m as BaseMaterial3D).emission_enabled:
						lantern_emissive_energy = maxf(lantern_emissive_energy, (m as BaseMaterial3D).emission_energy_multiplier)

	var vault_mesh: Mesh = reg.load_static_module_mesh("res://assets/models/dungeon/vault_rib.glb")
	var vault_box: AABB = vault_mesh.get_aabb() if vault_mesh != null else AABB()
	var min_center_y: float = INF
	if vault_mesh != null:
		var faces: PackedVector3Array = vault_mesh.get_faces()
		for v: Vector3 in faces:
			if absf(v.x) <= 0.25:
				min_center_y = minf(min_center_y, v.y)

	reg.clear_cache()
	var orphan_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_assert(
		loaded_ok == 6
		and uv_mat_ok == 6
		and bank_corner_255_ok
		and lantern_emissive_energy >= 2.0
		and orphan_after == orphan_before,
		"[27/Assets] All 6 dungeon GLBs load with UV+materials, 2.55m walls/corners, boosted lantern emission (%.2f >= 2.0), and 0 leaks" % lantern_emissive_energy
	)
	_assert(
		vault_mesh != null
		and absf(vault_box.size.x - 2.0) <= 0.02
		and vault_box.position.y >= 1.80
		and vault_box.end.y <= 2.58
		and vault_box.size.z > 0.05 and vault_box.size.z <= 0.60
		and min_center_y >= 2.30,
		"[27/VaultRib] vault_rib.glb matches contract (width=%.3fm, y=[%.3f..%.3f], z=%.3fm, center_clearance=%.3fm >= 2.30m)" % [vault_box.size.x, vault_box.position.y, vault_box.end.y, vault_box.size.z, min_center_y]
	)


## 108. SPEC-27 Floor 1 ModularVaultRibs 배치, 2.55m 천장 + 문 상단 인방 마감, pbr_wall_rock_scale=1.4 및 수로 약발광 검증
func test_spec27_dungeon_vault_ribs_plan_and_ceiling_255_build() -> void:
	print("-- test_spec27_dungeon_vault_ribs_plan_and_ceiling_255_build --")
	var cfg: BiomeConfig = BiomeConfig.get_modular_config("dungeon")
	_assert(
		is_equal_approx(cfg.indoor_ceiling_height, 2.55)
		and cfg.enable_modular_vault_ribs
		and cfg.vault_rib_stride == 2
		and cfg.modular_vault_rib_paths.size() == 1
		and cfg.modular_vault_rib_paths[0] == "res://assets/models/dungeon/vault_rib.glb"
		and is_equal_approx(cfg.pbr_wall_rock_scale, 1.4)
		and is_equal_approx(cfg.pbr_rock_triplanar_scale, 1.4),
		"[27/Config] Dungeon BiomeConfig enables 2.55m ceiling, vault_ribs (stride=2), and pbr_wall_rock_scale=1.4"
	)

	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.START_FLOOR)

	var planned_ribs: Array = builder.last_modular_plan.get("vault_ribs", []) as Array
	var ribs_node: Node = builder.outdoor_props_root.get_node_or_null("ModularVaultRibs") if builder.outdoor_props_root != null else null
	var ribs_stats: Dictionary = _inspect_modular_multimesh_group(ribs_node)
	var wall_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularWalls").get_child(0) as MultiMeshInstance3D
	var rib_mmi: MultiMeshInstance3D = ribs_node.get_child(0) as MultiMeshInstance3D if ribs_node != null and ribs_node.get_child_count() > 0 else null
	var corner_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularCorners").get_child(0) as MultiMeshInstance3D
	var wall_mat: StandardMaterial3D = _get_mmi_surface_material(wall_mmi, 0) as StandardMaterial3D
	var rib_mat: StandardMaterial3D = _get_mmi_surface_material(rib_mmi, 0) as StandardMaterial3D
	var corner_mat: StandardMaterial3D = _get_mmi_surface_material(corner_mmi, 0) as StandardMaterial3D

	var all_ribs_valid_corridors: bool = not planned_ribs.is_empty()
	for rib_raw: Variant in planned_ribs:
		var rib: Dictionary = rib_raw as Dictionary
		var p: Vector2i = rib.get("p", Vector2i(-1, -1)) as Vector2i
		if MapData.is_door(p, MapData.START_FLOOR) or ((p.x + p.y) % 2 != 0):
			all_ribs_valid_corridors = false
			break
		var ns_walls: bool = MapData.is_wall(Vector2i(p.x, p.y - 1), MapData.START_FLOOR) and MapData.is_wall(Vector2i(p.x, p.y + 1), MapData.START_FLOOR)
		var ew_walls: bool = MapData.is_wall(Vector2i(p.x - 1, p.y), MapData.START_FLOOR) and MapData.is_wall(Vector2i(p.x + 1, p.y), MapData.START_FLOOR)
		if ns_walls == ew_walls:
			all_ribs_valid_corridors = false
			break

	_assert(
		ribs_node != null
		and int(ribs_stats["total_instances"]) == planned_ribs.size()
		and planned_ribs.size() >= 1
		and bool(ribs_stats["all_custom_aabb_valid"])
		and all_ribs_valid_corridors
		and wall_mat != null
		and rib_mat != null
		and rib_mat == corner_mat
		and rib_mat.albedo_texture != null and rib_mat.albedo_texture.get_size() == Vector2(2048.0, 2048.0),
		"[27/VaultRibs] Floor 1 builds %d ModularVaultRibs on valid stride-2 corridors sharing 2K trim PBR with ModularCorners" % planned_ribs.size()
	)

	var ceil_box: AABB = builder.ceiling_mesh_instance.mesh.get_aabb() if builder.ceiling_mesh_instance != null and builder.ceiling_mesh_instance.mesh != null else AABB()
	var door_box: AABB = builder.door_mesh_instance.mesh.get_aabb() if builder.door_mesh_instance != null and builder.door_mesh_instance.mesh != null else AABB()
	var lintel_box: AABB = builder.door_lintel_mesh_instance.mesh.get_aabb() if builder.door_lintel_mesh_instance != null and builder.door_lintel_mesh_instance.mesh != null else AABB()
	var lintel_mat: StandardMaterial3D = builder.door_lintel_mesh_instance.material_override as StandardMaterial3D if builder.door_lintel_mesh_instance != null else null
	var water_mat: StandardMaterial3D = builder.water_floor_mesh_instance.material_override as StandardMaterial3D if builder.water_floor_mesh_instance != null else null

	_assert(
		is_equal_approx(ceil_box.position.y, 2.55)
		and is_equal_approx(ceil_box.end.y, 2.55)
		and is_equal_approx(door_box.size.y, 2.2)
		and builder.door_lintel_mesh_instance != null
		and is_equal_approx(lintel_box.position.y, 2.2)
		and is_equal_approx(lintel_box.end.y, 2.55)
		and lintel_mat == rib_mat
		and builder.last_wall_quad_count == 0,
		"[27/Ceiling] CeilingMesh sits at Y=2.55m, DoorMesh stays 2.20m, and DoorLintelMesh seals 2.20..2.55m with shared 2K trim PBR"
	)
	_assert(
		water_mat != null
		and water_mat.albedo_color.is_equal_approx(Color(0.121569, 0.619608, 0.619608, 1.0))
		and is_equal_approx(water_mat.roughness, 0.06)
		and is_equal_approx(water_mat.metallic, 0.08)
		and water_mat.emission_enabled
		and water_mat.emission.is_equal_approx(Color(0.086275, 0.478431, 0.509804, 1.0))
		and is_equal_approx(water_mat.emission_energy_multiplier, 0.35),
		"[27/Water] WaterFloorMesh enables glossy teal reflection (rough=0.06, metallic=0.08) and subtle cyan emission (#167a82, 0.35)"
	)

	builder.queue_free()
	await process_frame


## 109. SPEC-27 Floor 1 LanternLights 경량 OmniLight3D 상한(1..24, shadowless) 및 1 <-> 3 3회 왕복 누수 0 검증
func test_spec27_dungeon_lantern_lights_budget_and_roundtrip_zero_leak() -> void:
	print("-- test_spec27_dungeon_lantern_lights_budget_and_roundtrip_zero_leak --")
	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.START_FLOOR)

	var lights_root: Node3D = builder.lantern_lights_root
	var light_count: int = lights_root.get_child_count() if lights_root != null else 0
	var all_lights_valid: bool = (lights_root != null and lights_root == builder.get_node_or_null("LanternLights") and light_count >= 1 and light_count <= 24)
	if lights_root != null:
		for ch: Node in lights_root.get_children():
			var omni: OmniLight3D = ch as OmniLight3D
			if (
				omni == null
				or omni.shadow_enabled
				or not omni.light_color.is_equal_approx(Color(1.0, 0.580392, 0.188235, 1.0))
				or not is_equal_approx(omni.light_energy, 1.15)
				or not is_equal_approx(omni.omni_range, 3.2)
				or omni.position.y <= 1.0
			):
				all_lights_valid = false
				break

	_assert(
		all_lights_valid,
		"[27/LanternLights] Floor 1 spawns %d shadowless amber OmniLight3D nodes (1..24, #ff9430, energy=1.15, range=3.2m)" % light_count
	)

	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var f1_children_before: int = builder.get_child_count()
	var f1_outdoor_before: int = _count_subtree_nodes(builder.outdoor_props_root)
	var f3_clean_all_passes: bool = true

	for _k: int in range(3):
		builder.build_floor(MapData.FOREST_FLOOR)
		if (
			builder.lantern_lights_root != null
			or builder.get_node_or_null("LanternLights") != null
			or builder.door_lintel_mesh_instance != null
			or (builder.outdoor_props_root != null and builder.outdoor_props_root.get_node_or_null("ModularVaultRibs") != null)
		):
			f3_clean_all_passes = false
		builder.build_floor(MapData.START_FLOOR)

	var f1_children_after: int = builder.get_child_count()
	var f1_outdoor_after: int = _count_subtree_nodes(builder.outdoor_props_root)
	var f1_lights_after: int = builder.lantern_lights_root.get_child_count() if builder.lantern_lights_root != null else 0
	var orphan_after_rt: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	builder.queue_free()
	await process_frame
	var orphan_after_free: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_assert(
		f3_clean_all_passes
		and f1_lights_after == light_count
		and f1_children_after == f1_children_before
		and f1_outdoor_after == f1_outdoor_before
		and orphan_after_rt == orphan_before
		and orphan_after_free == orphan_before,
		"[27/RoundTrip] 3x Floor 1 <-> 3 round-trips remove LanternLights/VaultRibs on Floor 3 and restore exact counts (%d lights, 0 leaks)" % f1_lights_after
	)


## 110. SPEC-27 던전 근거리 청록 안개(3.5~15.0m)·중성 횃불 및 숲(Floor 3) 1867 회귀 100% 보존 검증
func test_spec27_dungeon_cool_teal_fog_and_forest_regression_guard() -> void:
	print("-- test_spec27_dungeon_cool_teal_fog_and_forest_regression_guard --")
	var main_scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main: Node = main_scene.instantiate()
	root.add_child(main)
	await process_frame

	var env_ctrl: Node = main.get_node_or_null("EnvironmentController")
	var world_env: WorldEnvironment = main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var torch: OmniLight3D = main.get_node_or_null("PlayerController/TorchLight") as OmniLight3D
	var env: Environment = world_env.environment if world_env != null else null

	env_ctrl.call("apply_floor", MapData.START_FLOOR)
	_assert(
		env != null
		and env.fog_enabled
		and env.fog_light_color.is_equal_approx(Color(0.176471, 0.388235, 0.458824, 1.0))
		and is_equal_approx(env.fog_depth_begin, 3.5)
		and is_equal_approx(env.fog_depth_end, 15.0)
		and env.ambient_light_color.is_equal_approx(Color(0.274510, 0.431373, 0.521569, 1.0))
		and is_equal_approx(env.ambient_light_energy, 0.62)
		and env.ssao_enabled
		and is_equal_approx(env.ssao_radius, 0.72)
		and is_equal_approx(env.ssao_intensity, 1.35)
		and torch != null and torch.visible
		and torch.light_color.is_equal_approx(Color(1.0, 0.886275, 0.768627, 1.0))
		and is_equal_approx(torch.light_energy, 0.62)
		and is_equal_approx(torch.omni_range, 5.5)
		and env.background_canvas_max_layer == 2
		and _count_nodes_of_type(main, "WorldEnvironment") == 1,
		"[27/Env] Dungeon applies close-range teal fog (#2d6375, 3.5..15.0m), cool ambient (#466e85), soft torch (0.62, 5.5m) & max_layer==2"
	)

	main.queue_free()
	await process_frame

	var forest_cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")
	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.FOREST_FLOOR)

	var w_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularWalls"))["total_instances"])
	var c_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularCorners"))["total_instances"])
	var t_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularTrees"))["total_instances"])
	var p_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularEdgeProps"))["total_instances"])
	var bf_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularBankFoliage"))["total_instances"])
	var can_cnt: int = builder.foliage_multimesh_instance.multimesh.instance_count if builder.foliage_multimesh_instance != null and builder.foliage_multimesh_instance.multimesh != null else 0
	var forest_total: int = w_cnt + c_cnt + t_cnt + p_cnt + bf_cnt + can_cnt
	var forest_wall_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularWalls").get_child(0) as MultiMeshInstance3D
	var forest_wall_mat: StandardMaterial3D = forest_wall_mmi.material_override as StandardMaterial3D if forest_wall_mmi != null else null

	_assert(
		is_equal_approx(forest_cfg.pbr_wall_rock_scale, 1.8)
		and is_equal_approx(forest_cfg.pbr_rock_triplanar_scale, 1.8)
		and not forest_cfg.enable_modular_vault_ribs
		and not forest_cfg.lantern_lights_enabled
		and forest_cfg.sun_rotation_degrees.is_equal_approx(Vector3(-60.0, -32.0, 0.0))
		and forest_total == 1867
		and forest_wall_mat != null and forest_wall_mat.uv1_scale.is_equal_approx(Vector3.ONE / 1.8)
		and builder.outdoor_props_root.get_node_or_null("ModularVaultRibs") == null
		and builder.lantern_lights_root == null
		and builder.swamp_floor_mesh_instance != null
		and builder.water_floor_mesh_instance == null,
		"[27/Regression] Forest Floor 3 preserves 100% regression baseline (1867 instances, rock_scale=1.8, no vault_ribs/lantern_lights)"
	)

	builder.queue_free()
	await process_frame


## =========================================================
## SPEC-28 자동화 테스트 스위트 (111 ~ 114)
## =========================================================

## 111. SPEC-28 바이옴별 재질 매핑 전략 설정(dungeon UV+ceiling+trim vs forest triplanar) 및 빈 경로 안전 폴백 검증
func test_spec28_biome_material_strategy_config_and_fallback() -> void:
	print("-- test_spec28_biome_material_strategy_config_and_fallback --")
	var default_cfg: BiomeConfig = BiomeConfig.new()
	var dungeon_cfg: BiomeConfig = BiomeConfig.get_modular_config("dungeon")
	var forest_cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")

	_assert(
		default_cfg.pbr_wall_use_triplanar
		and default_cfg.pbr_ceiling_base_path.is_empty()
		and default_cfg.pbr_trim_base_path.is_empty()
		and not dungeon_cfg.pbr_wall_use_triplanar
		and dungeon_cfg.pbr_wall_rock_base_path == "res://assets/textures/dungeon/pbr_2k/rock"
		and dungeon_cfg.pbr_ceiling_base_path == "res://assets/textures/dungeon/pbr_2k/ceiling"
		and dungeon_cfg.pbr_trim_base_path == "res://assets/textures/dungeon/pbr_2k/trim"
		and forest_cfg.pbr_wall_use_triplanar
		and forest_cfg.pbr_ceiling_base_path.is_empty()
		and forest_cfg.pbr_trim_base_path.is_empty(),
		"[28/Config] BiomeConfig cleanly separates dungeon architectural UV/ceiling/trim strategy from forest organic triplanar defaults"
	)

	# 빈 ceiling/trim 경로 설정 시 기존 wall PBR로 안전 폴백 검증
	var fb_cfg: BiomeConfig = BiomeConfig.get_modular_config("dungeon")
	fb_cfg.pbr_ceiling_base_path = ""
	fb_cfg.pbr_trim_base_path = ""
	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.set_biome_modular_override("dungeon", fb_cfg)
	builder.build_floor(MapData.START_FLOOR)

	var fb_wall_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularWalls").get_child(0) as MultiMeshInstance3D
	var fb_corner_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularCorners").get_child(0) as MultiMeshInstance3D
	var fb_rib_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularVaultRibs").get_child(0) as MultiMeshInstance3D
	var fb_wall_mat: Material = _get_mmi_surface_material(fb_wall_mmi, 0)
	var fb_corner_mat: Material = _get_mmi_surface_material(fb_corner_mmi, 0)
	var fb_rib_mat: Material = _get_mmi_surface_material(fb_rib_mmi, 0)
	var fb_ceil_mat: Material = builder.ceiling_mesh_instance.material_override
	var fb_lintel_mat: Material = builder.door_lintel_mesh_instance.material_override

	_assert(
		fb_wall_mat != null
		and fb_ceil_mat == fb_wall_mat
		and fb_corner_mat == fb_wall_mat
		and fb_rib_mat == fb_wall_mat
		and fb_lintel_mat == fb_wall_mat,
		"[28/Fallback] Empty pbr_ceiling_base_path / pbr_trim_base_path cleanly falls back to wall PBR across ceiling/corners/ribs/lintel"
	)

	builder.clear_biome_modular_overrides()
	builder.queue_free()
	await process_frame


## 112. SPEC-28 AssetRegistry.load_pbr_material() use_triplanar 토글 및 던전 2K PBR 4세트(12장) 밉맵 로드 검증
func test_spec28_pbr_triplanar_toggle_and_12_dungeon_maps_load() -> void:
	print("-- test_spec28_pbr_triplanar_toggle_and_12_dungeon_maps_load --")
	var reg: AssetRegistry = AssetRegistry.new()

	var uv_wall_mat: StandardMaterial3D = reg.load_pbr_material({
		"base_path": "res://assets/textures/dungeon/pbr_2k/rock",
		"normal_scale": 0.80,
		"use_triplanar": false,
	})
	var tp_wall_mat: StandardMaterial3D = reg.load_pbr_material({
		"base_path": "res://assets/textures/dungeon/pbr_2k/rock",
		"normal_scale": 0.80,
		"use_triplanar": true,
		"triplanar_scale": 1.4,
	})
	var default_tp_mat: StandardMaterial3D = reg.load_pbr_material({
		"base_path": "res://assets/textures/dungeon/pbr_2k/rock",
		"normal_scale": 0.80,
		"triplanar_scale": 1.4,
	})

	_assert(
		uv_wall_mat != null
		and not uv_wall_mat.uv1_triplanar
		and not uv_wall_mat.uv1_world_triplanar
		and uv_wall_mat.uv1_scale.is_equal_approx(Vector3.ONE)
		and tp_wall_mat != null
		and tp_wall_mat.uv1_triplanar
		and tp_wall_mat.uv1_world_triplanar
		and tp_wall_mat.uv1_scale.is_equal_approx(Vector3.ONE / 1.4)
		and default_tp_mat == tp_wall_mat
		and uv_wall_mat != tp_wall_mat,
		"[28/PBR] load_pbr_material() toggles use_triplanar=false (UV 1:1) vs true/default (World Triplanar) with isolated cache entries"
	)

	var slots: Array[String] = ["rock", "floor", "ceiling", "trim"]
	var loaded_sets: int = 0
	var all_12_2k_mipmaps: bool = true
	for slot: String in slots:
		var mat: StandardMaterial3D = reg.load_pbr_material({
			"base_path": "res://assets/textures/dungeon/pbr_2k/%s" % slot,
			"normal_scale": 0.80,
			"use_triplanar": false,
		})
		if mat == null:
			all_12_2k_mipmaps = false
			continue
		var set_ok: bool = (
			mat.albedo_texture != null and mat.albedo_texture.get_size() == Vector2(2048.0, 2048.0)
			and mat.normal_enabled and mat.normal_texture != null and mat.normal_texture.get_size() == Vector2(2048.0, 2048.0)
			and mat.roughness_texture != null and mat.roughness_texture.get_size() == Vector2(2048.0, 2048.0)
			and mat.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_RED
			and is_equal_approx(mat.metallic, 0.0)
		)
		for tex: Texture2D in [mat.albedo_texture, mat.normal_texture, mat.roughness_texture]:
			if tex == null:
				set_ok = false
			else:
				var img: Image = tex.get_image()
				if img == null or not img.has_mipmaps():
					set_ok = false
		if set_ok:
			loaded_sets += 1
		else:
			all_12_2k_mipmaps = false

	reg.clear_cache()
	_assert(
		loaded_sets == 4 and all_12_2k_mipmaps,
		"[28/Maps] All 4 dungeon 2K PBR sets (rock/floor/ceiling/trim = 12 maps, 2048x2048, mipmaps+normal+rough RED) load cleanly (%d/4)" % loaded_sets
	)


## 113. SPEC-28 Floor 1 3-재질 분리(wall/ceiling/trim), 수직 0..1 UV 방향 및 bank_b 2서페이스 비파괴 적용 검증
func test_spec28_dungeon_3_material_split_wall_ceiling_trim() -> void:
	print("-- test_spec28_dungeon_3_material_split_wall_ceiling_trim --")
	var pre_reg: AssetRegistry = AssetRegistry.new()
	var orig_bank_a: Mesh = pre_reg.load_static_module_mesh("res://assets/models/dungeon/bank_a.glb")
	var orig_bank_b: Mesh = pre_reg.load_static_module_mesh("res://assets/models/dungeon/bank_b.glb")
	var orig_b_mat0: Material = orig_bank_b.surface_get_material(0) if orig_bank_b != null and orig_bank_b.get_surface_count() >= 1 else null

	# bank_a Surface 0 수직 UV 정렬 수치 검증 (Godot UV: Y<=0 하단 이끼 uv.y≈1.0, Y>=2.54 상단 코니스 uv.y≈0.0)
	var bottom_uv_ok: bool = false
	var top_uv_ok: bool = false
	var u_min: float = INF
	var u_max: float = -INF
	if orig_bank_a != null and orig_bank_a.get_surface_count() >= 1:
		var arr: Array = orig_bank_a.surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array
		var bot_checked: int = 0
		var bot_valid: int = 0
		var top_checked: int = 0
		var top_valid: int = 0
		for i: int in range(verts.size()):
			var v: Vector3 = verts[i]
			var uv: Vector2 = uvs[i]
			u_min = minf(u_min, uv.x)
			u_max = maxf(u_max, uv.x)
			if v.y <= 0.01:
				bot_checked += 1
				if absf(uv.y - 1.0) <= 0.02:
					bot_valid += 1
			elif v.y >= 2.54:
				top_checked += 1
				if absf(uv.y - 0.0) <= 0.02:
					top_valid += 1
		bottom_uv_ok = bot_checked > 0 and bot_valid == bot_checked
		top_uv_ok = top_checked > 0 and top_valid == top_checked

	_assert(
		bottom_uv_ok
		and top_uv_ok
		and is_equal_approx(u_min, 0.0)
		and is_equal_approx(u_max, 1.0)
		and orig_bank_b != null
		and orig_bank_b.get_surface_count() == 1
		and orig_b_mat0 != null,
		"[28/UV] bank_a maps U=[%.2f..%.2f], floor Y=0 -> uv.y=1.0 & ceiling Y=2.55 -> uv.y=0.0, and bank_b exposes 1 wall surface" % [u_min, u_max]
	)

	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.START_FLOOR)

	var ceiling_mat: StandardMaterial3D = builder.ceiling_mesh_instance.material_override as StandardMaterial3D
	var lintel_mat: StandardMaterial3D = builder.door_lintel_mesh_instance.material_override as StandardMaterial3D
	var corner_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularCorners").get_child(0) as MultiMeshInstance3D
	var rib_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularVaultRibs").get_child(0) as MultiMeshInstance3D
	var corner_mat: StandardMaterial3D = _get_mmi_surface_material(corner_mmi, 0) as StandardMaterial3D
	var rib_mat: StandardMaterial3D = _get_mmi_surface_material(rib_mmi, 0) as StandardMaterial3D

	var walls_node: Node = builder.outdoor_props_root.get_node("ModularWalls")
	var bank_a_mmi: MultiMeshInstance3D = null
	var bank_b_mmi: MultiMeshInstance3D = null
	for ch: Node in walls_node.get_children():
		if ch is MultiMeshInstance3D:
			if ch.name.ends_with("_V0") and bank_a_mmi == null:
				bank_a_mmi = ch as MultiMeshInstance3D
			elif ch.name.ends_with("_V1") and bank_b_mmi == null:
				bank_b_mmi = ch as MultiMeshInstance3D

	var wall_mat: StandardMaterial3D = _get_mmi_surface_material(bank_a_mmi, 0) as StandardMaterial3D if bank_a_mmi != null else null
	var bank_b_s0: StandardMaterial3D = _get_mmi_surface_material(bank_b_mmi, 0) as StandardMaterial3D if bank_b_mmi != null else null

	_assert(
		wall_mat != null and not wall_mat.uv1_triplanar and wall_mat.uv1_scale.is_equal_approx(Vector3.ONE)
		and ceiling_mat != null and not ceiling_mat.uv1_triplanar and ceiling_mat.uv1_scale.is_equal_approx(Vector3.ONE)
		and corner_mat != null and not corner_mat.uv1_triplanar
		and ceiling_mat != wall_mat
		and corner_mat != wall_mat
		and corner_mat != ceiling_mat
		and rib_mat == corner_mat
		and lintel_mat == corner_mat,
		"[28/Split] Floor 1 cleanly separates 3 distinct 2K PBR materials: wall (UV 1:1), ceiling (CeilingMesh), and trim (Corners/VaultRibs/DoorLintel)"
	)
	_assert(
		bank_b_mmi != null
		and bank_b_mmi.multimesh != null
		and bank_b_mmi.multimesh.mesh != null
		and bank_b_mmi.multimesh.mesh.get_surface_count() == 1
		and bank_b_s0 == wall_mat
		and orig_bank_b.surface_get_material(0) == orig_b_mat0,
		"[28/BankB] bank_b MultiMesh applies 1-surface wall PBR non-destructively without mutating source GLB"
	)

	pre_reg.clear_cache()
	builder.queue_free()
	await process_frame


## 114. SPEC-28 Floor 1 <-> Floor 3 3회 왕복 0 누수 및 숲(1867 인스턴스·triplanar=true·max_layer=2) 100% 회귀 검증
func test_spec28_dungeon_forest_roundtrip_and_zero_regression() -> void:
	print("-- test_spec28_dungeon_forest_roundtrip_and_zero_regression --")
	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.FOREST_FLOOR)

	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var f3_children_before: int = builder.get_child_count()
	var f3_outdoor_before: int = _count_subtree_nodes(builder.outdoor_props_root)

	for _k: int in range(3):
		builder.build_floor(MapData.START_FLOOR)
		builder.build_floor(MapData.FOREST_FLOOR)

	var f3_children_after: int = builder.get_child_count()
	var f3_outdoor_after: int = _count_subtree_nodes(builder.outdoor_props_root)
	var w_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularWalls"))["total_instances"])
	var c_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularCorners"))["total_instances"])
	var t_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularTrees"))["total_instances"])
	var p_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularEdgeProps"))["total_instances"])
	var bf_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularBankFoliage"))["total_instances"])
	var can_cnt: int = builder.foliage_multimesh_instance.multimesh.instance_count if builder.foliage_multimesh_instance != null and builder.foliage_multimesh_instance.multimesh != null else 0
	var forest_total: int = w_cnt + c_cnt + t_cnt + p_cnt + bf_cnt + can_cnt

	var f3_wall_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularWalls").get_child(0) as MultiMeshInstance3D
	var f3_corner_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularCorners").get_child(0) as MultiMeshInstance3D
	var f3_wall_mat: StandardMaterial3D = _get_mmi_surface_material(f3_wall_mmi, 0) as StandardMaterial3D
	var f3_corner_mat: StandardMaterial3D = _get_mmi_surface_material(f3_corner_mmi, 0) as StandardMaterial3D
	var orphan_after_rt: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	builder.queue_free()
	await process_frame
	var orphan_after_free: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var forest_cfg: BiomeConfig = BiomeConfig.get_modular_config("forest")
	_assert(
		f3_children_after == f3_children_before
		and f3_outdoor_after == f3_outdoor_before
		and forest_total == 1867
		and forest_cfg.pbr_wall_use_triplanar
		and f3_wall_mat != null
		and f3_wall_mat.uv1_triplanar
		and f3_wall_mat.uv1_world_triplanar
		and f3_wall_mat.uv1_scale.is_equal_approx(Vector3.ONE / 1.8)
		and f3_corner_mat == f3_wall_mat
		and orphan_after_rt == orphan_before
		and orphan_after_free == orphan_before,
		"[28/RoundTrip] 3x Floor 1 <-> 3 round-trips leak 0 ObjectDB nodes and keep Forest 1867 instances + triplanar 1.8m intact"
	)

	var main_scene: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main: Node = main_scene.instantiate()
	root.add_child(main)
	await process_frame
	var env_ctrl: Node = main.get_node_or_null("EnvironmentController")
	var world_env: WorldEnvironment = main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	env_ctrl.call("apply_floor", MapData.START_FLOOR)
	var b1_layer_ok: bool = world_env != null and world_env.environment != null and world_env.environment.background_canvas_max_layer == 2
	env_ctrl.call("apply_floor", MapData.FOREST_FLOOR)
	var f3_layer_ok: bool = world_env != null and world_env.environment != null and world_env.environment.background_canvas_max_layer == 2
	var env_count: int = _count_nodes_of_type(main, "WorldEnvironment")
	main.queue_free()
	await process_frame

	_assert(
		b1_layer_ok and f3_layer_ok and env_count == 1,
		"[28/EnvGuard] Single WorldEnvironment & background_canvas_max_layer==2 remain invariant across Dungeon <-> Forest switches"
	)


## =========================================================
## SPEC-29 자동화 테스트 스위트 (115 ~ 119)
## =========================================================

## 115. SPEC-29 EventConditionEvaluator 단위 테스트 및 item_rusty_key 마스터 데이터 검증
func test_spec29_event_condition_evaluator() -> void:
	print("-- test_spec29_event_condition_evaluator --")
	var db: DataDB = DataDB.new()
	var load_err: Error = db.load_all()
	var val_errs: Array[String] = db.validate_all()
	var key_def: Dictionary = db.get_item("item_rusty_key")
	var key_tags: Array = key_def.get("tags", []) as Array
	_assert(
		load_err == OK
		and val_errs.is_empty()
		and not key_def.is_empty()
		and String(key_def.get("category", "")) == "key_item"
		and bool(key_def.get("stackable", false))
		and String(key_def.get("slot_type", "x")).is_empty()
		and key_tags.has("key"),
		"[29/DataDB] item_rusty_key exists as stackable key_item with tag 'key' and DataDB validates with 0 errors"
	)

	var gs: GameState = GameState.new()
	var inv: PartyInventory = PartyInventory.new()

	var empty_res: Dictionary = EventConditionEvaluator.evaluate({}, gs, inv)
	_assert(
		bool(empty_res.get("passed", false)) and String(empty_res.get("reason", "x")).is_empty(),
		"[29/Cond] Empty conditions always pass"
	)

	var miss_item_res: Dictionary = EventConditionEvaluator.evaluate({"required_item_id": "item_rusty_key"}, gs, inv)
	_assert(
		not bool(miss_item_res.get("passed", true))
		and String(miss_item_res.get("reason", "")) == "missing_item"
		and String(miss_item_res.get("fail_text_key", "")) == "EVENT_CONDITION_MISSING_ITEM"
		and String(miss_item_res.get("missing_item_id", "")) == "item_rusty_key",
		"[29/Cond] Missing required_item_id fails with missing_item and default EVENT_CONDITION_MISSING_ITEM"
	)

	inv.add_item_instance("item_rusty_key", db, 1, true)
	var have1_res: Dictionary = EventConditionEvaluator.evaluate({"required_item_id": "item_rusty_key"}, gs, inv)
	var need2_fail: Dictionary = EventConditionEvaluator.evaluate({"required_item_id": "item_rusty_key", "required_item_qty": 2}, gs, inv)
	inv.add_item_instance("item_rusty_key", db, 1, true)
	var need2_pass: Dictionary = EventConditionEvaluator.evaluate({"required_item_id": "item_rusty_key", "required_item_qty": 2}, gs, inv)
	_assert(
		bool(have1_res.get("passed", false))
		and not bool(need2_fail.get("passed", true))
		and String(need2_fail.get("reason", "")) == "missing_item"
		and bool(need2_pass.get("passed", false)),
		"[29/Cond] required_item_id + required_item_qty checks exact stacked quantity"
	)

	var req_ev_fail: Dictionary = EventConditionEvaluator.evaluate({"required_event_id": "spec29_lever_01"}, gs, inv)
	gs.mark_event_triggered("spec29_lever_01")
	var req_ev_pass: Dictionary = EventConditionEvaluator.evaluate({"required_event_id": "spec29_lever_01"}, gs, inv)
	_assert(
		not bool(req_ev_fail.get("passed", true))
		and String(req_ev_fail.get("reason", "")) == "missing_event"
		and String(req_ev_fail.get("fail_text_key", "")) == "EVENT_CONDITION_LOCKED"
		and bool(req_ev_pass.get("passed", false)),
		"[29/Cond] required_event_id fails until GameState.mark_event_triggered() is recorded"
	)

	var state_cond: Dictionary = {
		"required_event_state": {"event_id": "spec29_gate_01", "state": "unlocked"},
		"fail_text_key": "EVENT_DOOR_LOCKED",
	}
	var state_fail: Dictionary = EventConditionEvaluator.evaluate(state_cond, gs, inv)
	gs.set_event_state("spec29_gate_01", "unlocked")
	var state_pass: Dictionary = EventConditionEvaluator.evaluate(state_cond, gs, inv)
	_assert(
		not bool(state_fail.get("passed", true))
		and String(state_fail.get("reason", "")) == "wrong_state"
		and String(state_fail.get("fail_text_key", "")) == "EVENT_DOOR_LOCKED"
		and bool(state_pass.get("passed", false)),
		"[29/Cond] required_event_state verifies state match and honors custom fail_text_key"
	)

	var forb_pass: Dictionary = EventConditionEvaluator.evaluate({"forbidden_event_id": "spec29_collapse_01"}, gs, inv)
	gs.mark_event_triggered("spec29_collapse_01")
	var forb_fail: Dictionary = EventConditionEvaluator.evaluate({"forbidden_event_id": "spec29_collapse_01"}, gs, inv)
	_assert(
		bool(forb_pass.get("passed", false))
		and not bool(forb_fail.get("passed", true))
		and String(forb_fail.get("reason", "")) == "forbidden_event",
		"[29/Cond] forbidden_event_id blocks execution once the forbidden event is triggered"
	)

	gs.free()


## 116. SPEC-29 GameState event_states/event_counters 및 SaveManager v1/v2 하위 호환 검증
func test_spec29_game_state_and_save_manager_event_states_compat() -> void:
	print("-- test_spec29_game_state_and_save_manager_event_states_compat --")
	var gs: GameState = GameState.new()
	var pm: PartyManager = PartyManager.new()
	var sm: SaveManager = SaveManager.new()
	sm.game_state = gs
	sm.party_manager = pm
	pm.init_default_party()

	_assert(
		gs.get_event_state("spec29_chest_a") == "default"
		and not gs.has_event_state("spec29_chest_a")
		and gs.get_event_counter("spec29_spring_a") == 0,
		"[29/State] Unset event_state defaults to 'default' and unset event_counter defaults to 0"
	)

	gs.set_event_state("spec29_chest_a", "opened")
	gs.set_event_state("spec29_door_a", "unlocked")
	var c1: int = gs.increment_event_counter("spec29_spring_a")
	var c2: int = gs.increment_event_counter("spec29_spring_a", 2)
	_assert(
		gs.has_event_state("spec29_chest_a")
		and gs.get_event_state("spec29_chest_a") == "opened"
		and gs.get_event_state("spec29_door_a") == "unlocked"
		and c1 == 1 and c2 == 3 and gs.get_event_counter("spec29_spring_a") == 3,
		"[29/State] GameState event_states and event_counters CRUD works accurately"
	)

	var payload: Dictionary = sm.to_dict()
	_assert(
		int(payload.get("version", 0)) == SaveManager.SAVE_VERSION
		and SaveManager.SAVE_VERSION == 2
		and payload.has("event_states")
		and payload.has("event_counters"),
		"[29/Save] SaveManager keeps SAVE_VERSION==2 and serializes event_states & event_counters"
	)

	gs.reset_progress()
	_assert(
		gs.event_states.is_empty() and gs.event_counters.is_empty() and gs.triggered_events.is_empty(),
		"[29/State] reset_progress() clears triggered_events, event_states, and event_counters"
	)

	_assert(
		sm.from_dict(payload)
		and gs.get_event_state("spec29_chest_a") == "opened"
		and gs.get_event_state("spec29_door_a") == "unlocked"
		and gs.get_event_counter("spec29_spring_a") == 3,
		"[29/Save] SaveManager round-trip restores event_states and event_counters accurately"
	)

	# 구버전 v1/v2 세이브(event_states/event_counters 누락) 및 오염 타입 안전 복원 검증
	var legacy_v1: Dictionary = {
		"version": 1,
		"gold": 120,
		"party": [
			{"id": "fighter_1", "display_name": "전사1", "level": 1, "exp": 0, "mhp": 42, "chp": 42, "atk": 10, "dex": 9},
		],
		"explored_tiles": {"1": [[1, 1]]},
		"triggered_events": ["legacy_ev_01"],
	}
	var loaded_v1: bool = sm.from_dict(legacy_v1)
	var v1_ok: bool = (
		loaded_v1
		and gs.has_triggered_event("legacy_ev_01")
		and gs.event_states.is_empty()
		and gs.event_counters.is_empty()
	)

	var malformed_v2: Dictionary = legacy_v1.duplicate(true)
	malformed_v2["version"] = 2
	malformed_v2["event_states"] = "corrupted_not_dict"
	malformed_v2["event_counters"] = [1, 2, 3]
	var loaded_mal: bool = sm.from_dict(malformed_v2)
	_assert(
		v1_ok and loaded_mal and gs.event_states.is_empty() and gs.event_counters.is_empty(),
		"[29/SaveCompat] Legacy v1/v2 saves missing or mistyping event_states/event_counters load without crash and default to {}"
	)

	sm.free()
	pm.free()
	gs.free()


## 117. SPEC-29 DungeonBuilder 9종 DecorProps 앵커 계산, DecorProps 독립 정리 및 state_scenes 상태 교체 검증
func test_spec29_state_scenes_and_decor_props_anchors() -> void:
	print("-- test_spec29_state_scenes_and_decor_props_anchors --")
	# 1. 9종 고정 앵커 위치 및 로컬 -Z(정면) 회전 검증
	var expected_anchors: Dictionary = {
		"center": {"pos": Vector3(0.0, 0.0, 0.0), "yaw": 0.0},
		"north_wall": {"pos": Vector3(0.0, 0.0, -0.96), "yaw": 180.0},
		"south_wall": {"pos": Vector3(0.0, 0.0, 0.96), "yaw": 0.0},
		"east_wall": {"pos": Vector3(0.96, 0.0, 0.0), "yaw": 90.0},
		"west_wall": {"pos": Vector3(-0.96, 0.0, 0.0), "yaw": -90.0},
		"ne_corner": {"pos": Vector3(0.75, 0.0, -0.75), "yaw": 135.0},
		"nw_corner": {"pos": Vector3(-0.75, 0.0, -0.75), "yaw": -135.0},
		"se_corner": {"pos": Vector3(0.75, 0.0, 0.75), "yaw": 45.0},
		"sw_corner": {"pos": Vector3(-0.75, 0.0, 0.75), "yaw": -45.0},
	}
	var anchor_pass_count: int = 0
	for anchor_key: String in expected_anchors.keys():
		var spec: Dictionary = expected_anchors[anchor_key] as Dictionary
		var exp_pos: Vector3 = spec["pos"] as Vector3
		var exp_yaw_rad: float = deg_to_rad(float(spec["yaw"]))
		var exp_fwd: Vector3 = Basis(Vector3.UP, exp_yaw_rad) * Vector3.FORWARD
		var xf: Transform3D = DungeonBuilder.resolve_decor_anchor_transform(anchor_key, 2.0)
		var got_fwd: Vector3 = xf.basis * Vector3.FORWARD
		if xf.origin.distance_to(exp_pos) <= 0.001 and got_fwd.distance_to(exp_fwd) <= 0.001:
			anchor_pass_count += 1

	_assert(
		anchor_pass_count == 9,
		"[29/Anchors] All 9 DecorProps fixed anchors match exact position and -Z hallway-facing rotation (%d/9)" % anchor_pass_count
	)

	# 2. DecorProps 독립 빌드·정리 및 state_scenes 교체·숨김·미존재 GLB 스킵·0 누수 검증
	MapData.set_floor_decor_props_override(MapData.START_FLOOR, [
		{
			"id": "spec29_decor_east",
			"pos": Vector2i(2, 1),
			"anchor": "east_wall",
			"prop_scene": "res://assets/models/forest/event_flower.glb",
			"prop_offset": Vector3(0.0, 1.35, 0.0),
			"prop_rotation_degrees": Vector3(0.0, 0.0, 0.0),
			"prop_scale": Vector3.ONE,
			"prop_light_color": Color(1.0, 0.85, 0.6, 1.0),
			"prop_light_energy": 0.65,
			"prop_light_range": 3.0,
		},
		{
			"id": "spec29_decor_missing",
			"pos": Vector2i(3, 1),
			"anchor": "north_wall",
			"prop_scene": "res://assets/models/dungeon/does_not_exist_decor_spec29.glb",
		},
	])
	MapData.set_floor_events_override(MapData.START_FLOOR, {
		Vector2i(4, 1): {
			"id": "spec29_state_chest",
			"type": "chest",
			"trigger": "on_interact",
			"once": false,
			"state_scenes": {
				"default": "res://assets/models/forest/event_flower.glb",
				"opened": {
					"prop_scene": "res://assets/models/dungeon/prop_lantern_a.glb",
					"prop_offset": Vector3(0.0, 0.25, 0.0),
					"prop_rotation_degrees": Vector3(0.0, 90.0, 0.0),
				},
				"hidden": "",
				"missing_glb": "res://assets/models/dungeon/does_not_exist_state_spec29.glb",
			},
			"data": {"gold": 10},
		},
	})

	var gs: GameState = GameState.new()
	var builder: DungeonBuilder = DungeonBuilder.new()
	builder.game_state = gs
	root.add_child(gs)
	root.add_child(builder)
	await process_frame

	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	builder.build_floor(MapData.START_FLOOR)

	var decor_root: Node3D = builder.decor_props_root
	var decor_east: Node3D = builder.get_decor_prop_node("spec29_decor_east")
	var decor_missing: Node3D = builder.get_decor_prop_node("spec29_decor_missing")
	var expected_east_pos: Vector3 = MapData.grid_to_world(Vector2i(2, 1), builder.tile_size, 0.0) + Vector3(0.96, 1.35, 0.0)
	var decor_has_light: bool = decor_east != null and decor_east.get_node_or_null("DecorPropLight") is OmniLight3D
	_assert(
		decor_root != null
		and decor_root.name == "DecorProps"
		and decor_east != null
		and decor_east.position.distance_to(expected_east_pos) <= 0.002
		and decor_has_light
		and decor_missing == null,
		"[29/DecorProps] DecorProps builds independently with east_wall anchor + OmniLight3D and safely skips missing GLB"
	)

	var state_holder: Node3D = builder.get_event_prop_node("spec29_state_chest")
	var default_ok: bool = state_holder != null and state_holder.visible and state_holder.get_child_count() > 0

	builder.set_event_prop_state("spec29_state_chest", "opened")
	var opened_base: Vector3 = MapData.grid_to_world(Vector2i(4, 1), builder.tile_size, 0.0)
	var opened_ok: bool = (
		state_holder != null
		and state_holder.visible
		and state_holder.get_child_count() > 0
		and state_holder.position.distance_to(opened_base + Vector3(0.0, 0.25, 0.0)) <= 0.002
		and is_equal_approx(state_holder.rotation_degrees.y, 90.0)
	)

	builder.set_event_prop_state("spec29_state_chest", "hidden")
	var hidden_ok: bool = state_holder != null and not state_holder.visible and state_holder.get_child_count() == 0

	builder.set_event_prop_state("spec29_state_chest", "missing_glb")
	var missing_ok: bool = state_holder != null and not state_holder.visible and state_holder.get_child_count() == 0

	builder.set_event_prop_state("spec29_state_chest", "unregistered_fallback")
	var fallback_ok: bool = state_holder != null and state_holder.visible and state_holder.get_child_count() > 0

	# GameState.event_states 기반 build_floor() 자동 sync_event_prop_states() 복원 검증
	gs.set_event_state("spec29_state_chest", "opened")
	builder.build_floor(MapData.START_FLOOR)
	var synced_holder: Node3D = builder.get_event_prop_node("spec29_state_chest")
	var auto_sync_ok: bool = (
		synced_holder != null
		and synced_holder.visible
		and synced_holder.position.distance_to(opened_base + Vector3(0.0, 0.25, 0.0)) <= 0.002
		and is_equal_approx(synced_holder.rotation_degrees.y, 90.0)
	)

	_assert(
		default_ok and opened_ok and hidden_ok and missing_ok and fallback_ok and auto_sync_ok,
		"[29/StateScenes] state_scenes swaps models, hides empty state, skips missing GLB, falls back to default, and auto-syncs on build_floor()"
	)

	# 층 전환(Floor 3) 및 clear_dungeon() 후 ObjectDB 고아 노드 누수 0 검증
	builder.build_floor(MapData.FOREST_FLOOR)
	var f3_no_decor: bool = builder.decor_props_root == null and builder.get_decor_prop_node("spec29_decor_east") == null
	builder.clear_dungeon()
	var orphan_after_clear: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	MapData.clear_floor_decor_props_overrides()
	MapData.clear_floor_events_overrides()
	builder.queue_free()
	gs.queue_free()
	await process_frame
	var orphan_after_free: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_assert(
		f3_no_decor and orphan_after_clear == orphan_before and orphan_after_free == orphan_before,
		"[29/Cleanup] DecorProps and state_scenes clear cleanly across floor switch and clear_dungeon() with 0 ObjectDB leaks"
	)


## 118. SPEC-29 기본 던전 기믹 3종(chest, locked_door, healing_spring) 및 main.tscn 참조 연결 통합 검증
func test_spec29_basic_gimmicks_chest_locked_door_healing_spring() -> void:
	print("-- test_spec29_basic_gimmicks_chest_locked_door_healing_spring --")
	MapData.set_floor_events_override(MapData.START_FLOOR, {
		Vector2i(3, 1): {
			"id": "spec29_chest_01",
			"type": "chest",
			"trigger": "on_interact",
			"once": false,
			"state_scenes": {
				"default": "res://assets/models/forest/event_flower.glb",
				"opened": "",
			},
			"data": {
				"gold": 75,
				"items": [
					{"item_id": "item_rusty_key", "quantity": 1, "identified": true},
				],
			},
		},
		Vector2i(4, 1): {
			"id": "spec29_door_keep",
			"type": "locked_door",
			"trigger": "on_interact",
			"once": false,
			"conditions": {
				"required_item_id": "item_rusty_key",
			},
			"data": {
				"consume_key": false,
			},
		},
		Vector2i(5, 1): {
			"id": "spec29_door_consume",
			"type": "locked_door",
			"trigger": "on_interact",
			"once": false,
			"conditions": {
				"required_item_id": "item_rusty_key",
			},
			"data": {
				"consume_key": true,
			},
		},
		Vector2i(6, 1): {
			"id": "spec29_spring_unlimited",
			"type": "healing_spring",
			"trigger": "on_interact",
			"once": false,
			"data": {
				"heal_mode": "alive_full",
				"max_uses": 0,
			},
		},
		Vector2i(7, 1): {
			"id": "spec29_spring_limited",
			"type": "healing_spring",
			"trigger": "on_interact",
			"once": false,
			"data": {
				"heal_mode": "hp_only",
				"max_uses": 2,
			},
		},
		Vector2i(8, 1): {
			"id": "spec29_spring_revive",
			"type": "healing_spring",
			"trigger": "on_interact",
			"once": false,
			"data": {
				"heal_mode": "all_with_revive",
				"max_uses": 1,
			},
		},
	})

	var gs: GameState = GameState.new()
	var pm: PartyManager = PartyManager.new()
	var builder: DungeonBuilder = DungeonBuilder.new()
	builder.game_state = gs
	var ev_mgr_script: Script = load("res://scripts/event_manager.gd") as Script
	var ev_mgr: Node = ev_mgr_script.new() as Node
	ev_mgr.set("game_state", gs)
	ev_mgr.set("party_manager", pm)
	ev_mgr.set("dungeon_builder", builder)

	root.add_child(gs)
	root.add_child(pm)
	root.add_child(builder)
	root.add_child(ev_mgr)
	await process_frame

	builder.build_floor(MapData.START_FLOOR)

	# 1. Chest: 인벤토리 가득 참 -> 개봉 보류("default" 유지) -> 공간 확보 -> 지급 & "opened" -> 재상호작용 중복 방지
	pm.party_inventory.clear()
	pm.party_inventory.max_capacity = 2
	pm.party_inventory.add_item("dummy_a", 1)
	pm.party_inventory.add_item("dummy_b", 1)
	var gold_initial: int = pm.gold
	var chest_node: Node3D = builder.get_event_prop_node("spec29_chest_01")

	ev_mgr.call("try_trigger", MapData.START_FLOOR, Vector2i(3, 1), "on_interact")
	var chest_deferred_ok: bool = (
		gs.get_event_state("spec29_chest_01") == "default"
		and not gs.has_triggered_event("spec29_chest_01")
		and pm.gold == gold_initial
		and pm.party_inventory.find_items_by_id("item_rusty_key").is_empty()
		and chest_node != null and chest_node.visible
	)

	pm.party_inventory.max_capacity = 20
	ev_mgr.call("try_trigger", MapData.START_FLOOR, Vector2i(3, 1), "on_interact")
	var chest_opened_ok: bool = (
		gs.get_event_state("spec29_chest_01") == "opened"
		and gs.has_triggered_event("spec29_chest_01")
		and pm.gold == gold_initial + 75
		and pm.party_inventory.find_items_by_id("item_rusty_key").size() == 1
		and chest_node != null and not chest_node.visible
	)

	ev_mgr.call("try_trigger", MapData.START_FLOOR, Vector2i(3, 1), "on_interact")
	var chest_no_dup_ok: bool = (
		pm.gold == gold_initial + 75
		and pm.party_inventory.find_items_by_id("item_rusty_key").size() == 1
		and int(pm.party_inventory.find_items_by_id("item_rusty_key")[0].get("quantity", 0)) == 1
	)
	_assert(
		chest_deferred_ok and chest_opened_ok and chest_no_dup_ok,
		"[29/Chest] Chest defers when full, grants gold+item & swaps prop to opened, and prevents duplicate rewards"
	)

	# 2. Locked Door: 잠금 차단 -> 키 없음 유지 -> 키 소지 후 consume_key=false/true 해금 및 통행 허용
	pm.party_inventory.consume_stackable("item_rusty_key", 1)
	var locked_initially: bool = not bool(ev_mgr.call("can_enter_tile", MapData.START_FLOOR, Vector2i(4, 1)))
	ev_mgr.call("try_trigger", MapData.START_FLOOR, Vector2i(4, 1), "on_bump")
	var still_locked_no_key: bool = (
		gs.get_event_state("spec29_door_keep") == "default"
		and not bool(ev_mgr.call("can_enter_tile", MapData.START_FLOOR, Vector2i(4, 1)))
	)

	pm.party_inventory.add_item_instance("item_rusty_key", gs.data_db, 1, true)
	ev_mgr.call("try_trigger", MapData.START_FLOOR, Vector2i(4, 1), "on_bump")
	var unlocked_keep_ok: bool = (
		gs.get_event_state("spec29_door_keep") == "unlocked"
		and bool(ev_mgr.call("can_enter_tile", MapData.START_FLOOR, Vector2i(4, 1)))
		and pm.party_inventory.find_items_by_id("item_rusty_key").size() == 1
	)
	var already_unlocked_skip: bool = not bool(ev_mgr.call("try_trigger", MapData.START_FLOOR, Vector2i(4, 1), "on_interact"))

	ev_mgr.call("try_trigger", MapData.START_FLOOR, Vector2i(5, 1), "on_interact")
	var unlocked_consume_ok: bool = (
		gs.get_event_state("spec29_door_consume") == "unlocked"
		and bool(ev_mgr.call("can_enter_tile", MapData.START_FLOOR, Vector2i(5, 1)))
		and pm.party_inventory.find_items_by_id("item_rusty_key").is_empty()
	)
	_assert(
		locked_initially and still_locked_no_key and unlocked_keep_ok and already_unlocked_skip and unlocked_consume_ok,
		"[29/LockedDoor] locked_door blocks entry until unlocked with key (verified consume_key=false & true)"
	)

	# 3. Healing Spring: 무제한형(alive_full) + 2회 한정(hp_only -> depleted 차단) + 부활형(all_with_revive)
	var fighter: CharacterData = pm.get_member_at(0)
	var dead_ally: CharacterData = pm.get_member_at(1)
	var mage: CharacterData = pm.get_member_at(4)
	fighter.chp = 5
	dead_ally.set_dead()
	mage.set_spell_slot("school_a", 1, 3, 0)

	ev_mgr.call("try_trigger", MapData.START_FLOOR, Vector2i(6, 1), "on_interact")
	var unlim_1_ok: bool = (
		fighter.chp == fighter.mhp
		and int(mage.get_spell_slot("school_a", 1).get("current", -1)) == 3
		and not dead_ally.is_alive()
		and gs.get_event_state("spec29_spring_unlimited") == "default"
	)
	fighter.chp = 8
	ev_mgr.call("try_trigger", MapData.START_FLOOR, Vector2i(6, 1), "on_interact")
	var unlim_2_ok: bool = fighter.chp == fighter.mhp and gs.get_event_counter("spec29_spring_unlimited") == 0

	fighter.chp = 10
	mage.set_spell_slot("school_a", 1, 3, 0)
	ev_mgr.call("try_trigger", MapData.START_FLOOR, Vector2i(7, 1), "on_interact")
	var lim_1_ok: bool = (
		fighter.chp == fighter.mhp
		and int(mage.get_spell_slot("school_a", 1).get("current", -1)) == 0
		and gs.get_event_counter("spec29_spring_limited") == 1
		and gs.get_event_state("spec29_spring_limited") == "default"
	)
	fighter.chp = 12
	ev_mgr.call("try_trigger", MapData.START_FLOOR, Vector2i(7, 1), "on_interact")
	var lim_2_ok: bool = (
		fighter.chp == fighter.mhp
		and gs.get_event_counter("spec29_spring_limited") == 2
		and gs.get_event_state("spec29_spring_limited") == "depleted"
	)
	fighter.chp = 14
	ev_mgr.call("try_trigger", MapData.START_FLOOR, Vector2i(7, 1), "on_interact")
	var lim_3_blocked: bool = (
		fighter.chp == 14
		and gs.get_event_counter("spec29_spring_limited") == 2
		and gs.get_event_state("spec29_spring_limited") == "depleted"
	)

	ev_mgr.call("try_trigger", MapData.START_FLOOR, Vector2i(8, 1), "on_interact")
	var revive_ok: bool = (
		dead_ally.chp == dead_ally.mhp
		and fighter.chp == fighter.mhp
		and gs.get_event_state("spec29_spring_revive") == "depleted"
	)
	_assert(
		unlim_1_ok and unlim_2_ok and lim_1_ok and lim_2_ok and lim_3_blocked and revive_ok,
		"[29/Spring] healing_spring supports unlimited alive_full, max_uses=2 hp_only->depleted block, and all_with_revive"
	)

	MapData.clear_floor_events_overrides()
	ev_mgr.queue_free()
	builder.queue_free()
	pm.queue_free()
	gs.queue_free()
	await process_frame

	# main.tscn의 EventManager.party_manager 참조 연결 검증
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame
	var scene_ev_mgr: Node = main.get_node_or_null("EventManager")
	var scene_pm: Node = main.get_node_or_null("PartyManager")
	_assert(
		scene_ev_mgr != null and scene_pm != null and scene_ev_mgr.get("party_manager") == scene_pm,
		"[29/SceneWiring] main.tscn connects EventManager.party_manager -> PartyManager"
	)
	main.queue_free()
	await process_frame


## 119. SPEC-29 MapData.get_surface_tags_at() 단일 문자열·다중 배열 호환 정규화 검증
func test_spec29_map_data_surface_tags_multi_compat() -> void:
	print("-- test_spec29_map_data_surface_tags_multi_compat --")
	# 기존 Floor 3 단일 문자열("swamp") 타일 조회 호환 검증
	var f3_swamp_pos: Vector2i = Vector2i(4, 11)
	var found_real_swamp: bool = false
	for gy: int in range(MapData.MAP_HEIGHT):
		for gx: int in range(MapData.MAP_WIDTH):
			var p: Vector2i = Vector2i(gx, gy)
			if MapData.get_surface_tag(p, MapData.FOREST_FLOOR) == "swamp":
				f3_swamp_pos = p
				found_real_swamp = true
				break
		if found_real_swamp:
			break

	var real_swamp_tags: Array[String] = MapData.get_surface_tags_at(f3_swamp_pos, MapData.FOREST_FLOOR)
	_assert(
		found_real_swamp and real_swamp_tags == ["swamp"] and MapData.get_surface_tag(f3_swamp_pos, MapData.FOREST_FLOOR) == "swamp",
		"[29/SurfaceTags] Existing Floor 3 single-string 'swamp' tile normalizes to ['swamp'] without altering get_surface_tag()"
	)

	MapData.set_floor_surface_tags_override(MapData.START_FLOOR, {
		Vector2i(1, 1): "swamp",
		Vector2i(2, 1): ["swamp", "dark"],
	})
	var single_tags: Array[String] = MapData.get_surface_tags_at(Vector2i(1, 1), MapData.START_FLOOR)
	var multi_tags: Array[String] = MapData.get_surface_tags_at(Vector2i(2, 1), MapData.START_FLOOR)
	var empty_tags: Array[String] = MapData.get_surface_tags_at(Vector2i(3, 1), MapData.START_FLOOR)
	var primary_multi: String = MapData.get_surface_tag(Vector2i(2, 1), MapData.START_FLOOR)
	var primary_empty: String = MapData.get_surface_tag(Vector2i(3, 1), MapData.START_FLOOR)
	MapData.clear_floor_surface_tags_overrides()

	_assert(
		single_tags == ["swamp"]
		and multi_tags == ["swamp", "dark"]
		and empty_tags.is_empty()
		and primary_multi == "swamp"
		and primary_empty == "default",
		"[29/SurfaceTags] get_surface_tags_at() normalizes single String, multi Array ['swamp','dark'], and untagged tiles cleanly"
	)


## =========================================================
## BIOME-01 자동화 테스트 스위트 (120 ~ 122)
## =========================================================

## 120. BIOME-01 지하 저수조 신규 프롭 8종 GLB 로드, 전 서페이스 UV·재질, 치수 계약 및 0 누수 검증
func test_biome01_8_dungeon_prop_glbs_load_and_contract() -> void:
	print("-- test_biome01_8_dungeon_prop_glbs_load_and_contract --")
	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var reg: AssetRegistry = AssetRegistry.new()

	var prop_paths: Array[String] = [
		"res://assets/models/dungeon/event_chest_closed.glb",
		"res://assets/models/dungeon/event_chest_open.glb",
		"res://assets/models/dungeon/event_spring_basin.glb",
		"res://assets/models/dungeon/event_spring_dry.glb",
		"res://assets/models/dungeon/event_lock_seal.glb",
		"res://assets/models/dungeon/event_plaque_stone.glb",
		"res://assets/models/dungeon/decor_wall_medallion.glb",
		"res://assets/models/dungeon/decor_urn_cluster.glb",
	]

	var loaded_ok: int = 0
	var uv_mat_bounds_ok: int = 0
	var basin_emissive: bool = false
	var dry_emissive: bool = true

	for path: String in prop_paths:
		var packed: PackedScene = reg.load_prop_scene(path)
		if packed == null:
			continue
		var inst: Node = packed.instantiate()
		if inst == null:
			continue
		loaded_ok += 1

		var mesh_count: int = 0
		var all_uv_mat: bool = true
		var has_bounds: bool = false
		var merged_box: AABB = AABB()
		var stack: Array = [[inst, Transform3D.IDENTITY]]
		while not stack.is_empty():
			var item: Array = stack.pop_back() as Array
			var node: Node = item[0] as Node
			var pxf: Transform3D = item[1] as Transform3D
			var cxf: Transform3D = pxf * (node as Node3D).transform if node is Node3D else pxf
			if node is MeshInstance3D:
				var mi: MeshInstance3D = node as MeshInstance3D
				if mi.mesh != null:
					mesh_count += 1
					if not _mesh_has_complete_uv_and_materials(mi.mesh):
						all_uv_mat = false
					var box: AABB = cxf * mi.mesh.get_aabb()
					if not has_bounds:
						merged_box = box
						has_bounds = true
					else:
						merged_box = merged_box.merge(box)
			for ch: Node in node.get_children():
				stack.append([ch, cxf])

		if path.ends_with("event_spring_basin.glb"):
			basin_emissive = _subtree_has_emissive_mesh(inst)
		elif path.ends_with("event_spring_dry.glb"):
			dry_emissive = _subtree_has_emissive_mesh(inst)

		inst.free()

		if (
			mesh_count >= 1
			and all_uv_mat
			and has_bounds
			and merged_box.size.x <= 1.20
			and merged_box.size.z <= 1.20
			and merged_box.size.y <= 2.20
		):
			uv_mat_bounds_ok += 1

	reg.clear_cache()
	var orphan_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_assert(
		loaded_ok == 8
		and uv_mat_bounds_ok == 8
		and basin_emissive
		and not dry_emissive
		and orphan_after == orphan_before,
		"[BIOME-01/Assets] All 8 dungeon prop GLBs load cleanly via AssetRegistry with UV+materials, <=1.2x2.2x1.2m bounds, active/dry water contrast, and 0 leaks (%d/8)" % loaded_ok
	)


## 121. BIOME-01 1~2층 실제 MapData 배치(EventProps/DecorProps) 및 상자->열쇠->잠긴문 / 2회 한정 회복샘 상태 전환 통합 검증
func test_biome01_floor1_floor2_live_placement_and_state_transitions() -> void:
	print("-- test_biome01_floor1_floor2_live_placement_and_state_transitions --")
	MapData.clear_floor_events_overrides()
	MapData.clear_floor_decor_props_overrides()

	var gs: GameState = GameState.new()
	var pm: PartyManager = PartyManager.new()
	var builder: DungeonBuilder = DungeonBuilder.new()
	builder.game_state = gs
	var ev_mgr_script: Script = load("res://scripts/event_manager.gd") as Script
	var ev_mgr: Node = ev_mgr_script.new() as Node
	ev_mgr.set("game_state", gs)
	ev_mgr.set("party_manager", pm)
	ev_mgr.set("dungeon_builder", builder)

	root.add_child(gs)
	root.add_child(pm)
	root.add_child(builder)
	root.add_child(ev_mgr)
	await process_frame

	# 1. Floor 1 (B1F) 실제 빌드 및 EventProps 4종 + DecorProps 3종 배치 검증
	builder.build_floor(1)
	var f1_plaque: Node3D = builder.get_event_prop_node("b1f_plaque_01")
	var f1_chest: Node3D = builder.get_event_prop_node("b1f_chest_01")
	var f1_spring: Node3D = builder.get_event_prop_node("b1f_healing_spring_01")
	var f1_lock: Node3D = builder.get_event_prop_node("b1f_locked_door_01")
	var f1_d1: Node3D = builder.get_decor_prop_node("b1f_decor_medallion_01")
	var f1_d2: Node3D = builder.get_decor_prop_node("b1f_decor_urns_01")
	var f1_d3: Node3D = builder.get_decor_prop_node("b1f_decor_urns_02")

	var f1_spring_light: OmniLight3D = f1_spring.get_node_or_null("EventPropLight") as OmniLight3D if f1_spring != null else null
	_assert(
		builder.event_props_root != null
		and builder.event_props_root.get_child_count() == 4
		and f1_plaque != null and _subtree_has_mesh_instance(f1_plaque)
		and f1_chest != null and _subtree_has_mesh_instance(f1_chest)
		and f1_spring != null and _subtree_has_mesh_instance(f1_spring) and f1_spring_light != null and is_equal_approx(f1_spring_light.light_energy, 0.75)
		and f1_lock != null and f1_lock.visible and _subtree_has_mesh_instance(f1_lock)
		and builder.decor_props_root != null
		and builder.decor_props_root.get_child_count() == 3
		and f1_d1 != null and is_equal_approx(f1_d1.position.y, 1.35)
		and f1_d2 != null and f1_d3 != null,
		"[BIOME-01/B1F] Floor 1 spawns live EventProps (4) with cyan spring light and DecorProps (3) at exact anchors"
	)

	# 2. B1F 보물상자(1,3) 개봉 -> event_chest_open.glb 교체 + 녹슨 열쇠 획득 -> 잠긴 문(12,5) 해금 + 봉인 숨김
	var gold_before: int = pm.gold
	var closed_chest_child: Node = f1_chest.get_child(0) if f1_chest != null and f1_chest.get_child_count() > 0 else null
	var closed_chest_h: float = _measure_subtree_height_y(f1_chest)
	var door_blocked_before: bool = not bool(ev_mgr.call("can_enter_tile", 1, Vector2i(12, 5)))

	ev_mgr.call("try_trigger", 1, Vector2i(1, 3), "on_interact")
	var opened_chest_child: Node = f1_chest.get_child(0) if f1_chest != null and f1_chest.get_child_count() > 0 else null
	var opened_chest_h: float = _measure_subtree_height_y(f1_chest)
	var chest_flow_ok: bool = (
		gs.get_event_state("b1f_chest_01") == "opened"
		and pm.gold == gold_before + 50
		and pm.party_inventory.find_items_by_id("item_rusty_key").size() == 1
		and f1_chest.visible
		and opened_chest_child != null and opened_chest_child != closed_chest_child
		and opened_chest_h > closed_chest_h + 0.15
	)

	ev_mgr.call("try_trigger", 1, Vector2i(12, 5), "on_interact")
	var door_unlocked_ok: bool = (
		door_blocked_before
		and gs.get_event_state("b1f_locked_door_01") == "unlocked"
		and bool(ev_mgr.call("can_enter_tile", 1, Vector2i(12, 5)))
		and f1_lock != null and not f1_lock.visible and f1_lock.get_child_count() == 0
		and pm.party_inventory.find_items_by_id("item_rusty_key").size() == 1
	)

	# B1F 영구 회복 샘(3,3) 확인
	var hero: CharacterData = pm.get_member_at(0)
	hero.chp = 6
	ev_mgr.call("try_trigger", 1, Vector2i(3, 3), "on_interact")
	var b1f_spring_ok: bool = hero.chp == hero.mhp and gs.get_event_state("b1f_healing_spring_01") == "default"

	_assert(
		chest_flow_ok and door_unlocked_ok and b1f_spring_ok,
		"[BIOME-01/B1F-Flow] Chest swaps closed->open GLB & grants rusty key, unlocking B1F (12,5) door and hiding seal; B1F spring heals cleanly"
	)

	# 3. Floor 2 (B2F) 실제 빌드: 2회 한정 회복 샘(5,1) 활성->고갈(event_spring_dry.glb + 라이트 제거) 및 DecorProps 1종 검증
	builder.build_floor(2)
	var f2_spring: Node3D = builder.get_event_prop_node("b2f_healing_spring_01")
	var f2_decor: Node3D = builder.get_decor_prop_node("b2f_decor_medallion_01")
	var f2_init_ok: bool = (
		builder.event_props_root != null
		and builder.event_props_root.get_child_count() == 1
		and f2_spring != null and f2_spring.visible
		and f2_spring.get_node_or_null("EventPropLight") is OmniLight3D
		and _subtree_has_emissive_mesh(f2_spring)
		and builder.decor_props_root != null
		and builder.decor_props_root.get_child_count() == 1
		and f2_decor != null and is_equal_approx(f2_decor.position.y, 1.35)
	)

	hero.chp = 10
	ev_mgr.call("try_trigger", 2, Vector2i(5, 1), "on_interact")
	var f2_use1_ok: bool = hero.chp == hero.mhp and gs.get_event_counter("b2f_healing_spring_01") == 1 and gs.get_event_state("b2f_healing_spring_01") == "default"

	hero.chp = 12
	ev_mgr.call("try_trigger", 2, Vector2i(5, 1), "on_interact")
	var f2_use2_depleted_ok: bool = (
		hero.chp == hero.mhp
		and gs.get_event_counter("b2f_healing_spring_01") == 2
		and gs.get_event_state("b2f_healing_spring_01") == "depleted"
		and f2_spring.visible
		and f2_spring.get_node_or_null("EventPropLight") == null
		and not _subtree_has_emissive_mesh(f2_spring)
	)

	hero.chp = 14
	ev_mgr.call("try_trigger", 2, Vector2i(5, 1), "on_interact")
	var f2_use3_blocked: bool = hero.chp == 14 and gs.get_event_counter("b2f_healing_spring_01") == 2

	_assert(
		f2_init_ok and f2_use1_ok and f2_use2_depleted_ok and f2_use3_blocked,
		"[BIOME-01/B2F] Floor 2 builds spring+medallion, heals 2x, swaps to dry GLB without light on 'depleted', and blocks 3rd use"
	)

	ev_mgr.queue_free()
	builder.queue_free()
	pm.queue_free()
	gs.queue_free()
	await process_frame


## 122. BIOME-01 Floor 1 <-> Floor 2 <-> Floor 3 3회 왕복 0 누수 및 Floor 3(forest) 불변식 검증
func test_biome01_floor1_floor2_floor3_roundtrip_zero_leaks_and_forest_invariants() -> void:
	print("-- test_biome01_floor1_floor2_floor3_roundtrip_zero_leaks_and_forest_invariants --")
	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame

	builder.build_floor(MapData.FOREST_FLOOR)
	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var f3_children_before: int = builder.get_child_count()
	var f3_outdoor_before: int = _count_subtree_nodes(builder.outdoor_props_root)
	var all_passes_ok: bool = (
		f3_children_before == 11
		and f3_outdoor_before == 133
		and builder.decor_props_root == null
	)

	for _k: int in range(3):
		builder.build_floor(1)
		if (
			builder.event_props_root == null or builder.event_props_root.get_child_count() != 4
			or builder.decor_props_root == null or builder.decor_props_root.get_child_count() != 3
		):
			all_passes_ok = false
		builder.build_floor(2)
		if (
			builder.event_props_root == null or builder.event_props_root.get_child_count() != 1
			or builder.decor_props_root == null or builder.decor_props_root.get_child_count() != 1
		):
			all_passes_ok = false
		builder.build_floor(MapData.FOREST_FLOOR)
		if (
			builder.decor_props_root != null
			or builder.get_node_or_null("DecorProps") != null
			or builder.get_child_count() != 11
			or _count_subtree_nodes(builder.outdoor_props_root) != 133
			or builder.get_event_prop_node("f1_plaque_01") == null
			or builder.get_event_prop_node("b1f_chest_01") != null
		):
			all_passes_ok = false

	var orphan_after_rt: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	builder.queue_free()
	await process_frame
	var orphan_after_free: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_assert(
		all_passes_ok and orphan_after_rt == orphan_before and orphan_after_free == orphan_before,
		"[BIOME-01/RoundTrip] 3x Floor 1 <-> 2 <-> 3 round-trips leak 0 ObjectDB nodes and keep Forest DecorProps==null, children==11, outdoor==133 intact"
	)


## =========================================================
## BIOME-01.1 자동화 테스트 스위트 (123 ~ 124)
## =========================================================

## 123. BIOME-01.1 res://assets/textures/props/pbr_2k/ 9장 2K PBR 로드(밉맵/노멀/거칠기) 및 미존재 안전 폴백 검증
func test_biome01_1_props_pbr_2k_9_maps_load_and_fallback() -> void:
	print("-- test_biome01_1_props_pbr_2k_9_maps_load_and_fallback --")
	var reg: AssetRegistry = AssetRegistry.new()
	var slots: Array[String] = ["wood", "metal", "terracotta"]
	var loaded_sets: int = 0
	var all_9_2k_mipmaps: bool = true

	for slot: String in slots:
		var mat: StandardMaterial3D = reg.load_pbr_material({
			"base_path": "res://assets/textures/props/pbr_2k/%s" % slot,
			"normal_scale": 1.0,
			"use_triplanar": false,
			"uv1_scale": Vector3(1.5, 1.5, 1.5),
		})
		if mat == null:
			all_9_2k_mipmaps = false
			continue
		var set_ok: bool = (
			mat.albedo_texture != null and mat.albedo_texture.get_size() == Vector2(2048.0, 2048.0)
			and mat.normal_enabled and mat.normal_texture != null and mat.normal_texture.get_size() == Vector2(2048.0, 2048.0)
			and mat.roughness_texture != null and mat.roughness_texture.get_size() == Vector2(2048.0, 2048.0)
			and mat.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_RED
			and is_equal_approx(mat.normal_scale, 1.0)
			and not mat.uv1_triplanar
			and mat.uv1_scale.is_equal_approx(Vector3(1.5, 1.5, 1.5))
		)
		for tex: Texture2D in [mat.albedo_texture, mat.normal_texture, mat.roughness_texture]:
			if tex == null:
				set_ok = false
			else:
				var img: Image = tex.get_image()
				if img == null or not img.has_mipmaps():
					set_ok = false
		if set_ok:
			loaded_sets += 1
		else:
			all_9_2k_mipmaps = false

	var missing_mat: StandardMaterial3D = reg.load_pbr_material({
		"base_path": "res://assets/textures/props/pbr_2k/__missing_prop_pbr__",
	})
	reg.clear_cache()

	_assert(
		loaded_sets == 3 and all_9_2k_mipmaps and missing_mat == null,
		"[BIOME-01.1/Maps] All 3 prop 2K PBR sets (wood/metal/terracotta = 9 maps, 2048x2048, mipmaps+normal+rough RED) load cleanly and missing paths return null (%d/3)" % loaded_sets
	)


## 124. BIOME-01.1 EventProps/DecorProps 비파괴 2K PBR 오버라이드, 수면/내부/숲 꽃 보존, 안전 폴백 및 0 누수 검증
func test_biome01_1_nondestructive_prop_pbr_overrides_and_zero_leaks() -> void:
	print("-- test_biome01_1_nondestructive_prop_pbr_overrides_and_zero_leaks --")
	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame

	# 1. Floor 1: 4종 EventProps + 3종 DecorProps PBR 바인딩 + 수면 발광/어두운 상자 내부 보존 검증
	builder.build_floor(1)
	var f1_plaque: Node3D = builder.get_event_prop_node("b1f_plaque_01")
	var f1_chest: Node3D = builder.get_event_prop_node("b1f_chest_01")
	var f1_spring: Node3D = builder.get_event_prop_node("b1f_healing_spring_01")
	var f1_lock: Node3D = builder.get_event_prop_node("b1f_locked_door_01")
	var f1_med: Node3D = builder.get_decor_prop_node("b1f_decor_medallion_01")
	var f1_urn1: Node3D = builder.get_decor_prop_node("b1f_decor_urns_01")

	var plaque_ok: bool = _check_prop_pbr_node(f1_plaque, 3, 0, true)
	var chest_closed_ok: bool = _check_prop_pbr_node(f1_chest, 3, 1, true) # wood + iron + bronze overridden, wood_dark preserved
	var spring_active_ok: bool = _check_prop_pbr_node(f1_spring, 3, 1, true) and _subtree_has_emissive_mesh(f1_spring) # stone*3 overridden, water emissive preserved
	var lock_ok: bool = _check_prop_pbr_node(f1_lock, 3, 0, true)
	var med_ok: bool = _check_prop_pbr_node(f1_med, 4, 0, true)
	var urn_ok: bool = _check_prop_pbr_node(f1_urn1, 4, 0, true)

	# 상자 열린 상태 전환 직후에도 event_chest_open.glb에 동일 비파괴 PBR 적용 검증
	builder.set_event_prop_state("b1f_chest_01", "opened")
	var chest_open_ok: bool = _check_prop_pbr_node(f1_chest, 3, 1, true)

	_assert(
		plaque_ok and chest_closed_ok and chest_open_ok and spring_active_ok and lock_ok and med_ok and urn_ok,
		"[BIOME-01.1/B1F] Floor 1 EventProps (plaque/chest closed+open/spring/lock) & DecorProps (medallion/urns) apply non-destructive 2K PBR while preserving water emission, chest cavity, and source GLBs"
	)

	# 2. Floor 2: 회복 샘 활성->고갈 전환 및 동쪽 벽면 문장 릴리프 PBR 검증
	builder.build_floor(2)
	var f2_spring: Node3D = builder.get_event_prop_node("b2f_healing_spring_01")
	var f2_med: Node3D = builder.get_decor_prop_node("b2f_decor_medallion_01")
	var f2_active_ok: bool = _check_prop_pbr_node(f2_spring, 3, 1, true) and _subtree_has_emissive_mesh(f2_spring)
	var f2_med_ok: bool = _check_prop_pbr_node(f2_med, 4, 0, true)
	builder.set_event_prop_state("b2f_healing_spring_01", "depleted")
	var f2_dry_ok: bool = _check_prop_pbr_node(f2_spring, 3, 0, true) and not _subtree_has_emissive_mesh(f2_spring)
	_assert(
		f2_active_ok and f2_dry_ok and f2_med_ok,
		"[BIOME-01.1/B2F] Floor 2 active/dry spring and east_wall medallion receive non-destructive 2K PBR across state swaps"
	)

	# 3. Floor 3 (forest): 자체 텍스처 보유 event_flower.glb 서페이스 무덮어쓰기(0 overrides) 검증
	builder.build_floor(MapData.FOREST_FLOOR)
	var f3_flower: Node3D = builder.get_event_prop_node("f1_plaque_01")
	var f3_flower_untouched: bool = _check_prop_pbr_node(f3_flower, 0, 3, false)

	# 4. 미존재 석재 PBR 경로 폴백 검증 (크래시 없이 원본 석재 재질 유지)
	var missing_trim_cfg: BiomeConfig = BiomeConfig.get_modular_config("dungeon")
	missing_trim_cfg.pbr_trim_base_path = "res://assets/textures/dungeon/pbr_2k/__nonexistent_trim__"
	builder.set_biome_modular_override("dungeon", missing_trim_cfg)
	builder.build_floor(1)
	var fallback_plaque: Node3D = builder.get_event_prop_node("b1f_plaque_01")
	var fallback_plaque_ok: bool = _check_prop_pbr_node(fallback_plaque, 0, 3, false)
	builder.clear_biome_modular_overrides()

	_assert(
		f3_flower_untouched and fallback_plaque_ok,
		"[BIOME-01.1/Safety] Forest event_flower.glb (3 surfaces) stays untouched and missing PBR base path falls back cleanly to original GLB materials"
	)

	# 5. Floor 1 <-> 2 <-> 3 3회 왕복 0 누수 및 clear_dungeon() 시 _prop_pbr_cache 정리 검증
	builder.build_floor(MapData.FOREST_FLOOR)
	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	for _k: int in range(3):
		builder.build_floor(1)
		builder.build_floor(2)
		builder.build_floor(MapData.FOREST_FLOOR)
	var orphan_after_rt: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	builder.clear_dungeon()
	var cache_cleared: bool = (builder.get("_prop_pbr_cache") as Dictionary).is_empty()
	builder.queue_free()
	await process_frame
	var orphan_after_free: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_assert(
		cache_cleared and orphan_after_rt == orphan_before and orphan_after_free == orphan_before,
		"[BIOME-01.1/Cleanup] 3x Floor 1 <-> 2 <-> 3 round-trips leak 0 ObjectDB nodes and clear_dungeon() clears _prop_pbr_cache"
	)


## =========================================================
## BIOME-02 / Arena_GPT 자동화 테스트 스위트 (125 ~ 128)
## =========================================================

## 125. BIOME-02 dungeon_arena 바이옴 설정, 전용 6종 GLB 계약(UV·재질·치수) 및 18장 2K PBR 로드 검증
func test_biome02_arena_config_6_glbs_and_18_pbr_maps() -> void:
	print("-- test_biome02_arena_config_6_glbs_and_18_pbr_maps --")
	var has_arena: bool = BiomeConfig.has_biome("dungeon_arena")
	var biome: Dictionary = BiomeConfig.get_biome("dungeon_arena")
	var cfg: BiomeConfig = BiomeConfig.get_modular_config("dungeon_arena")

	_assert(
		has_arena
		and not bool(biome.get("is_outdoor", true))
		and not bool(biome.get("torch_enabled", true))
		and is_equal_approx(cfg.indoor_ceiling_height, 2.56)
		and cfg.enable_arched_ceiling
		and is_equal_approx(cfg.arched_ceiling_spring_y, 1.90)
		and cfg.arched_ceiling_segments == 16
		and cfg.enable_modular_vault_ribs
		and cfg.vault_rib_stride == 2
		and not cfg.enable_modular_edge_props
		and cfg.lantern_lights_enabled
		and is_equal_approx(cfg.lantern_light_height, 1.68)
		and is_equal_approx(cfg.lantern_light_corridor_inset, 0.32)
		and is_equal_approx(cfg.lantern_light_entrance_energy, 2.65)
		and is_equal_approx(cfg.lantern_light_entrance_range, 4.2)
		and is_equal_approx(cfg.fog_depth_curve, 1.25)
		and not cfg.pbr_wall_use_triplanar
		and cfg.modular_grate_wall_path == "res://assets/models/dungeon_arena/bank_grate.glb"
		and cfg.pbr_grate_base_path == "res://assets/textures/dungeon_arena/pbr_2k/forged_iron"
		and cfg.pbr_sand_base_path == "res://assets/textures/dungeon_arena/pbr_2k/arena_sand",
		"[BIOME-02/Config] BiomeConfig registers dungeon_arena with arched ceiling, grate/sand PBR, shadowless wall lights, and fog_depth_curve=1.25"
	)

	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var reg: AssetRegistry = AssetRegistry.new()
	var glb_paths: Array[String] = [
		"res://assets/models/dungeon_arena/bank_a.glb",
		"res://assets/models/dungeon_arena/bank_b.glb",
		"res://assets/models/dungeon_arena/bank_c.glb",
		"res://assets/models/dungeon_arena/bank_grate.glb",
		"res://assets/models/dungeon_arena/corner_outer.glb",
		"res://assets/models/dungeon_arena/vault_rib.glb",
	]
	var loaded_glbs: int = 0
	var all_glbs_ok: bool = true
	var bank_a_uv_ok: bool = false
	var grate_surfaces_ok: bool = false
	var vault_dims_ok: bool = false

	for path: String in glb_paths:
		var mesh: Mesh = reg.load_static_module_mesh(path)
		if mesh == null or not _mesh_has_complete_uv_and_materials(mesh):
			all_glbs_ok = false
			continue
		loaded_glbs += 1
		var box: AABB = mesh.get_aabb()
		var fname: String = path.get_file()
		if fname.begins_with("bank_"):
			var max_allowed_d: float = 0.24
			if fname == "bank_a.glb":
				max_allowed_d = 0.125
			elif fname == "bank_b.glb":
				max_allowed_d = 0.165
			elif fname == "bank_c.glb":
				max_allowed_d = 0.205
			elif fname == "bank_grate.glb":
				max_allowed_d = 0.225
			var prot: float = -box.position.z
			if absf(box.size.x - 2.0) > 0.002 or box.position.y >= 0.0 or box.end.y < 2.55 or prot > max_allowed_d:
				all_glbs_ok = false
		if fname == "bank_a.glb":
			var arr: Array = mesh.surface_get_arrays(0)
			var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var uvs: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] as PackedVector2Array
			var bot_n: int = 0
			var bot_ok: int = 0
			var top_n: int = 0
			var top_ok: int = 0
			var clamp_ok: bool = true
			for i: int in range(verts.size()):
				var v: Vector3 = verts[i]
				var uv: Vector2 = uvs[i]
				if uv.y < 0.0001 or uv.y > 0.9999:
					clamp_ok = false
				if v.y <= 0.005:
					bot_n += 1
					if absf(uv.y - 1.0) <= 0.02:
						bot_ok += 1
				elif v.y >= 2.55:
					top_n += 1
					if absf(uv.y - 0.0) <= 0.02:
						top_ok += 1
			bank_a_uv_ok = clamp_ok and bot_n > 0 and bot_ok == bot_n and top_n > 0 and top_ok == top_n
		elif fname == "bank_grate.glb":
			var has_rock: bool = false
			var has_trim: bool = false
			var has_iron: bool = false
			for s: int in range(mesh.get_surface_count()):
				var m: Material = mesh.surface_get_material(s)
				var mn: String = m.resource_name.to_lower() if m != null else ""
				if mn.contains("rock"):
					has_rock = true
				elif mn.contains("trim"):
					has_trim = true
				elif mn.contains("iron") or mn.contains("grate"):
					has_iron = true
			grate_surfaces_ok = mesh.get_surface_count() >= 3 and has_rock and has_trim and has_iron
		elif fname == "corner_outer.glb":
			if box.size.x > 1.2 or box.size.z > 1.2 or box.position.y >= 0.0 or (-box.position.z) >= 0.401:
				all_glbs_ok = false
		elif fname == "vault_rib.glb":
			vault_dims_ok = (
				absf(box.size.x - 2.0) <= 0.02
				and box.position.y >= 1.80
				and box.end.y <= 2.60
				and box.size.z > 0.05
				and box.size.z <= 0.60
				and is_equal_approx(box.size.z, 0.09)
			)

	var pbr_slots: Array[String] = ["rock", "floor", "ceiling", "trim", "forged_iron", "arena_sand"]
	var loaded_pbr_sets: int = 0
	var all_18_2k_ok: bool = true
	for slot: String in pbr_slots:
		var exp_metal: float = 0.64 if slot == "forged_iron" else 0.0
		var pmat: StandardMaterial3D = reg.load_pbr_material({
			"base_path": "res://assets/textures/dungeon_arena/pbr_2k/%s" % slot,
			"normal_scale": 0.80,
			"use_triplanar": false,
			"metallic": exp_metal,
		})
		if pmat == null:
			all_18_2k_ok = false
			continue
		var ok: bool = (
			pmat.albedo_texture != null and pmat.albedo_texture.get_size() == Vector2(2048.0, 2048.0)
			and pmat.normal_enabled and pmat.normal_texture != null and pmat.normal_texture.get_size() == Vector2(2048.0, 2048.0)
			and pmat.roughness_texture != null and pmat.roughness_texture.get_size() == Vector2(2048.0, 2048.0)
			and pmat.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_RED
			and is_equal_approx(pmat.metallic, exp_metal)
		)
		for tex: Texture2D in [pmat.albedo_texture, pmat.normal_texture, pmat.roughness_texture]:
			var img: Image = tex.get_image() if tex != null else null
			if img == null or not img.has_mipmaps():
				ok = false
		if ok:
			loaded_pbr_sets += 1
		else:
			all_18_2k_ok = false

	reg.clear_cache()
	var orphan_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_assert(
		loaded_glbs == 6
		and all_glbs_ok
		and bank_a_uv_ok
		and grate_surfaces_ok
		and vault_dims_ok
		and orphan_after == orphan_before,
		"[BIOME-02/GLBs] All 6 dungeon_arena GLBs load with exact dims, UV clamping, bank_grate 3+ surfaces, vault_rib 0.09m thickness, and 0 leaks (%d/6)" % loaded_glbs
	)
	_assert(
		loaded_pbr_sets == 6 and all_18_2k_ok,
		"[BIOME-02/PBR] All 6 dungeon_arena 2K PBR sets (18 maps, 2048x2048, mipmaps+normal+rough RED, iron metallic=0.64) load cleanly (%d/6)" % loaded_pbr_sets
	)


## 126. BIOME-02 Arena_GPT(floor_id=4) 맵·표면 분리·철창 6면 비파괴 PBR·아치 천장·TownUI 연동 검증
func test_biome02_arena_gpt_map_surfaces_grates_and_vault_build() -> void:
	print("-- test_biome02_arena_gpt_map_surfaces_grates_and_vault_build --")
	var walkable_cnt: int = 0
	var sand_cnt: int = 0
	var default_cnt: int = 0
	for gy: int in range(MapData.MAP_HEIGHT):
		for gx: int in range(MapData.MAP_WIDTH):
			var p: Vector2i = Vector2i(gx, gy)
			if MapData.is_walkable(p, MapData.ARENA_GPT_FLOOR):
				walkable_cnt += 1
				var tag: String = MapData.get_surface_tag(p, MapData.ARENA_GPT_FLOOR)
				if tag == "arena_sand":
					sand_cnt += 1
				elif tag == "default":
					default_cnt += 1

	var wall_ov: Dictionary = MapData.get_floor_wall_overrides(MapData.ARENA_GPT_FLOOR)
	var arch_open: bool = (
		MapData.get_tile(Vector2i(9, 8), MapData.ARENA_GPT_FLOOR) == MapData.TILE_FLOOR
		and MapData.get_tile(Vector2i(9, 7), MapData.ARENA_GPT_FLOOR) == MapData.TILE_FLOOR
	)
	var town_exit_ev: Dictionary = MapData.get_event(MapData.ARENA_GPT_FLOOR, Vector2i(9, 17))
	_assert(
		MapData.ARENA_GPT_FLOOR == 4
		and MapData.get_dungeon_id(4) == "arena_gpt"
		and MapData.get_dungeon_name(4) == "Arena_GPT"
		and MapData.get_floor_name(4) == "Arena_GPT (F1)"
		and MapData.get_floor_biome(4) == "dungeon_arena"
		and MapData.get_floor_start_pos(4) == Vector2i(9, 17)
		and MapData.get_floor_start_facing(4) == 0
		and walkable_cnt == 52
		and sand_cnt == 20
		and default_cnt == 32
		and wall_ov.size() == 6
		and arch_open
		and String(town_exit_ev.get("type", "")) == "town_exit",
		"[BIOME-02/Map] Arena_GPT (floor_id=4) has 52 walkable cells (20 arena_sand + 32 flagstone), 6 grate overrides, open (9,8)<->(9,7), and (9,17) town_exit"
	)

	# 원천 bank_grate.glb 비파괴 보호 확인용 사전 참조
	var pre_reg: AssetRegistry = AssetRegistry.new()
	var orig_grate_mesh: Mesh = pre_reg.load_static_module_mesh("res://assets/models/dungeon_arena/bank_grate.glb")
	var orig_grate_mats: Array[Material] = []
	if orig_grate_mesh != null:
		for s: int in range(orig_grate_mesh.get_surface_count()):
			orig_grate_mats.append(orig_grate_mesh.surface_get_material(s))

	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.ARENA_GPT_FLOOR)

	# 바닥 Z-fighting 0건 검증
	var floor_coords: Dictionary = _collect_horizontal_mesh_tile_coords(
		builder.floor_mesh_instance.mesh if builder.floor_mesh_instance != null else null,
		builder.tile_size
	)
	var sand_coords: Dictionary = _collect_horizontal_mesh_tile_coords(
		builder.arena_sand_floor_mesh_instance.mesh if builder.arena_sand_floor_mesh_instance != null else null,
		builder.tile_size
	)
	var floor_overlap: int = 0
	for k: Variant in sand_coords.keys():
		if floor_coords.has(k):
			floor_overlap += 1
	var sand_mat: StandardMaterial3D = (
		builder.arena_sand_floor_mesh_instance.material_override as StandardMaterial3D
		if builder.arena_sand_floor_mesh_instance != null else null
	)
	_assert(
		builder.arena_sand_floor_mesh_instance != null
		and builder.last_arena_sand_floor_quad_count == 20
		and builder.last_default_floor_quad_count == 32
		and floor_coords.size() == 32
		and sand_coords.size() == 20
		and floor_overlap == 0
		and sand_mat != null and sand_mat.albedo_texture != null and is_equal_approx(sand_mat.metallic, 0.0)
		and builder.water_floor_mesh_instance == null
		and builder.swamp_floor_mesh_instance == null
		and builder.event_props_root == null
		and builder.decor_props_root == null
		and builder.last_wall_quad_count == 0,
		"[BIOME-02/Floor] ArenaSandFloorMesh (20) & FloorMesh (32) have 0 overlap, metallic=0.0, and 0 water/swamp/EventProps/DecorProps"
	)

	# 철창 6면 + 멀티서피스 비파괴 키워드 PBR(forged_iron metallic=0.64, trim=0.0, rock=0.0, cavity 보존) + 아치 천장/리브 검증
	var grate_node: Node = builder.outdoor_props_root.get_node_or_null("ModularGrateWalls") if builder.outdoor_props_root != null else null
	var grate_stats: Dictionary = _inspect_modular_multimesh_group(grate_node)
	var grate_mmi: MultiMeshInstance3D = grate_node.get_child(0) as MultiMeshInstance3D if grate_node != null and grate_node.get_child_count() > 0 else null
	var grate_mesh_live: Mesh = grate_mmi.multimesh.mesh if grate_mmi != null and grate_mmi.multimesh != null else null
	var iron_metallic_ok: bool = false
	var trim_bound_ok: bool = false
	var rock_bound_ok: bool = false
	var cavity_preserved_ok: bool = false
	var orig_unmutated: bool = (orig_grate_mesh != null)
	if orig_grate_mesh != null:
		for s: int in range(orig_grate_mesh.get_surface_count()):
			if orig_grate_mesh.surface_get_material(s) != orig_grate_mats[s]:
				orig_unmutated = false
	if grate_mesh_live != null and orig_grate_mesh != null:
		for s: int in range(grate_mesh_live.get_surface_count()):
			var orig_m: Material = orig_grate_mesh.surface_get_material(s)
			var live_m: Material = grate_mesh_live.surface_get_material(s)
			var mn: String = orig_m.resource_name.to_lower() if orig_m != null else ""
			if mn.contains("iron") or mn.contains("grate"):
				var sm: StandardMaterial3D = live_m as StandardMaterial3D
				if sm != null and sm.albedo_texture != null and is_equal_approx(sm.metallic, 0.64):
					iron_metallic_ok = true
			elif mn.contains("trim") or mn.contains("frame"):
				var sm: StandardMaterial3D = live_m as StandardMaterial3D
				if sm != null and sm.albedo_texture != null and is_equal_approx(sm.metallic, 0.0):
					trim_bound_ok = true
			elif mn.contains("cavity") or mn.contains("interior") or mn.contains("glow"):
				if live_m == orig_m:
					cavity_preserved_ok = true
			else:
				var sm: StandardMaterial3D = live_m as StandardMaterial3D
				if sm != null and sm.albedo_texture != null and is_equal_approx(sm.metallic, 0.0):
					rock_bound_ok = true

	var ribs_node: Node = builder.outdoor_props_root.get_node_or_null("ModularVaultRibs") if builder.outdoor_props_root != null else null
	var ribs_stats: Dictionary = _inspect_modular_multimesh_group(ribs_node)
	var rib_mmi: MultiMeshInstance3D = ribs_node.get_child(0) as MultiMeshInstance3D if ribs_node != null and ribs_node.get_child_count() > 0 else null
	var corner_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularCorners").get_child(0) as MultiMeshInstance3D
	var rib_mat: StandardMaterial3D = _get_mmi_surface_material(rib_mmi, 0) as StandardMaterial3D
	var corner_mat: StandardMaterial3D = _get_mmi_surface_material(corner_mmi, 0) as StandardMaterial3D
	var ceil_box: AABB = builder.ceiling_mesh_instance.mesh.get_aabb() if builder.ceiling_mesh_instance != null and builder.ceiling_mesh_instance.mesh != null else AABB()
	var ceil_mat: StandardMaterial3D = builder.ceiling_mesh_instance.material_override as StandardMaterial3D if builder.ceiling_mesh_instance != null else null

	# 통행 가능한 방향에 wall_override를 지정해도 절대 철창을 생성하지 않음 검증
	MapData.set_floor_wall_overrides_override(MapData.ARENA_GPT_FLOOR, {
		Vector3i(9, 8, 0): "grate", # (9, 7)은 통행 가능 -> 무시되어야 함
		Vector3i(9, 11, 1): "grate",
	})
	var safe_plan: Dictionary = DungeonEdgePlanner.generate(MapData.ARENA_GPT_FLOOR)
	var safe_grates: Array = safe_plan.get("grate_walls", []) as Array
	MapData.clear_floor_wall_overrides_overrides()

	_assert(
		int(grate_stats["total_instances"]) == 6
		and grate_mmi != null and grate_mmi.material_override == null
		and iron_metallic_ok and trim_bound_ok and rock_bound_ok and cavity_preserved_ok and orig_unmutated
		and safe_grates.size() == 1
		and int(ribs_stats["total_instances"]) == 5
		and rib_mat != null and rib_mat == corner_mat and is_equal_approx(rib_mat.metallic, 0.0)
		and ceil_mat != null and ceil_mat.albedo_texture != null and is_equal_approx(ceil_mat.metallic, 0.0)
		and is_equal_approx(ceil_box.position.y, 1.90)
		and is_equal_approx(ceil_box.end.y, 2.56),
		"[BIOME-02/GrateVault] 6 grate walls apply non-destructive keyword PBR (iron=0.64/trim/rock/cavity), walkable override rejected, 5 trim vault ribs, and 1.90..2.56m arched ceiling"
	)

	pre_reg.clear_cache()
	builder.queue_free()
	await process_frame

	# TownUI 월드맵 3번째 항목(depart_arena_gpt) 및 ko<->en 0px 레이아웃/무스크롤바 검증
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame

	var town_ui: Control = main.get_node("DebugHUD/TownUI") as Control
	var gs: GameState = main.get_node("GameState") as GameState
	town_ui.call("_set_screen_state", 2) # ScreenState.TOWN_WORLD_MAP
	var loc: Node = root.get_node_or_null("LocalizationManager")
	var prev_locale: String = String(loc.get("current_locale")) if loc != null else TranslationServer.get_locale()
	if loc != null:
		loc.call("set_locale", "ko")
	else:
		TranslationServer.set_locale("ko")
	var ko_labels: Array = town_ui.call("get_left_menu_labels") as Array
	var ko_sizes: Dictionary = town_ui.call("get_fixed_panel_sizes") as Dictionary
	if loc != null:
		loc.call("set_locale", "en")
	else:
		TranslationServer.set_locale("en")
	var en_labels: Array = town_ui.call("get_left_menu_labels") as Array
	var en_sizes: Dictionary = town_ui.call("get_fixed_panel_sizes") as Dictionary
	if loc != null:
		loc.call("set_locale", prev_locale)
	else:
		TranslationServer.set_locale(prev_locale)

	var scrollbars: Array[String] = []
	_collect_scrollbar_nodes(town_ui, scrollbars)
	town_ui.set("screen_transition", null)
	town_ui.call("on_depart_arena_gpt_pressed")
	await process_frame

	_assert(
		ko_labels.size() == 3
		and String(ko_labels[2]).contains("Arena_GPT")
		and en_labels.size() == 3
		and String(en_labels[2]).contains("Arena_GPT")
		and ko_sizes == en_sizes
		and scrollbars.is_empty()
		and gs.current_floor == MapData.ARENA_GPT_FLOOR
		and gs.current_mode == GameState.Mode.EXPLORE,
		"[BIOME-02/TownUI] TOWN_WORLD_MAP exposes Arena_GPT (3rd entry, 0px ko<->en shift, 0 scrollbars) and departs to floor_id=4"
	)

	main.queue_free()
	await process_frame


## 127. BIOME-02 환경광/안개(fog_depth_curve=1.25)·LanternLights(입구 강조 2개 포함)·3회 전환 누수 0 검증
func test_biome02_arena_env_lantern_lights_and_3x_roundtrip_zero_leaks() -> void:
	print("-- test_biome02_arena_env_lantern_lights_and_3x_roundtrip_zero_leaks --")
	var main_packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	var main: Node = main_packed.instantiate()
	root.add_child(main)
	await process_frame

	var env_ctrl: Node = main.get_node_or_null("EnvironmentController")
	var world_env: WorldEnvironment = main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	var torch: OmniLight3D = main.get_node_or_null("PlayerController/TorchLight") as OmniLight3D
	var sun: DirectionalLight3D = main.get_node_or_null("DirectionalLight3D") as DirectionalLight3D
	var env: Environment = world_env.environment if world_env != null else null

	env_ctrl.call("apply_floor", MapData.ARENA_GPT_FLOOR)
	_assert(
		env != null
		and _count_nodes_of_type(main, "WorldEnvironment") == 1
		and env.background_canvas_max_layer == 2
		and env.background_color.is_equal_approx(Color("#4A485B"))
		and env.ambient_light_color.is_equal_approx(Color("#969FC5"))
		and is_equal_approx(env.ambient_light_energy, 0.48)
		and env.fog_enabled
		and env.fog_light_color.is_equal_approx(Color("#726F89"))
		and is_equal_approx(env.fog_light_energy, 0.62)
		and is_equal_approx(env.fog_depth_begin, 3.5)
		and is_equal_approx(env.fog_depth_end, 16.0)
		and is_equal_approx(env.fog_depth_curve, 1.25)
		and env.ssao_enabled
		and torch != null and not torch.visible
		and sun != null and not sun.visible,
		"[BIOME-02/Env] Arena_GPT applies cool ambient (#969FC5) / fog (#726F89, 3.5..16.0m, curve=1.25), torch=OFF, single WorldEnvironment (max_layer=2)"
	)

	# 기존 바이옴 복귀 시 fog_depth_curve가 1.0으로 정확히 복원되는지 확인
	env_ctrl.call("apply_floor", MapData.START_FLOOR)
	var d_curve: float = env.fog_depth_curve
	env_ctrl.call("apply_floor", MapData.FOREST_FLOOR)
	var f_curve: float = env.fog_depth_curve
	_assert(
		is_equal_approx(d_curve, 1.0) and is_equal_approx(f_curve, 1.0),
		"[BIOME-02/EnvReset] Switching back to dungeon/forest resets fog_depth_curve to 1.0 cleanly"
	)

	main.queue_free()
	await process_frame

	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame
	builder.build_floor(MapData.ARENA_GPT_FLOOR)

	var lights_root: Node3D = builder.lantern_lights_root
	var light_count: int = lights_root.get_child_count() if lights_root != null else 0
	var all_shadowless_warm: bool = (lights_root != null and light_count >= 1 and light_count <= 24)
	var entrance_count: int = 0
	var positions: Array[Vector3] = []
	var min_pair_dist: float = INF
	if lights_root != null:
		for ch: Node in lights_root.get_children():
			var omni: OmniLight3D = ch as OmniLight3D
			if omni == null or omni.shadow_enabled or not omni.light_color.is_equal_approx(Color("#FFAE60")):
				all_shadowless_warm = false
				break
			if is_equal_approx(omni.light_energy, 2.65) and is_equal_approx(omni.omni_range, 4.2):
				if is_equal_approx(omni.position.y, 1.68) and is_equal_approx(omni.position.z, 16.0):
					if is_equal_approx(absf(omni.position.x - 18.0), 0.68):
						entrance_count += 1
			for prev_p: Vector3 in positions:
				min_pair_dist = minf(min_pair_dist, prev_p.distance_to(omni.position))
			positions.append(omni.position)

	_assert(
		all_shadowless_warm and entrance_count == 2 and min_pair_dist >= 0.5,
		"[BIOME-02/Lights] Arena_GPT spawns %d shadowless #FFAE60 LanternLights (<=24, 2 entrance accent lights at (9,8), min_dist=%.2fm >= 0.5m)" % [light_count, min_pair_dist]
	)

	# dungeon(1) -> arena_gpt(4) -> forest(3) -> arena_gpt(4) 3회 전환 및 누수 0 검증
	var orphan_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var arena_children_before: int = builder.get_child_count()
	var arena_outdoor_before: int = _count_subtree_nodes(builder.outdoor_props_root)
	var all_cycles_clean: bool = true

	for _k: int in range(3):
		builder.build_floor(1)
		if builder.arena_sand_floor_mesh_instance != null or builder.get_node_or_null("ArenaSandFloorMesh") != null:
			all_cycles_clean = false
		builder.build_floor(MapData.ARENA_GPT_FLOOR)
		if builder.lantern_lights_root == null or builder.lantern_lights_root.get_child_count() != light_count:
			all_cycles_clean = false
		builder.build_floor(MapData.FOREST_FLOOR)
		if (
			builder.lantern_lights_root != null
			or builder.get_node_or_null("LanternLights") != null
			or builder.arena_sand_floor_mesh_instance != null
			or builder.get_node_or_null("ArenaSandFloorMesh") != null
			or builder.get_child_count() != 11
		):
			all_cycles_clean = false
		builder.build_floor(MapData.ARENA_GPT_FLOOR)

	var arena_children_after: int = builder.get_child_count()
	var arena_outdoor_after: int = _count_subtree_nodes(builder.outdoor_props_root)
	var arena_lights_after: int = builder.lantern_lights_root.get_child_count() if builder.lantern_lights_root != null else 0
	var orphan_after_rt: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	builder.queue_free()
	await process_frame
	var orphan_after_free: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	_assert(
		all_cycles_clean
		and arena_children_after == arena_children_before
		and arena_outdoor_after == arena_outdoor_before
		and arena_lights_after == light_count
		and orphan_after_rt == orphan_before
		and orphan_after_free == orphan_before,
		"[BIOME-02/RoundTrip] 3x dungeon(1)->arena_gpt(4)->forest(3)->arena_gpt(4) transitions leave 0 stale lights and 0 ObjectDB leaks"
	)


## 128. BIOME-02 기존 바이옴(forest Floor 3 / dungeon Floor 1~2) 0 회귀 종합 검증
func test_biome02_existing_biomes_zero_regression() -> void:
	print("-- test_biome02_existing_biomes_zero_regression --")
	var builder: DungeonBuilder = DungeonBuilder.new()
	root.add_child(builder)
	await process_frame

	# Forest (Floor 3) 회귀 검증
	builder.build_floor(MapData.FOREST_FLOOR)
	var w_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularWalls"))["total_instances"])
	var c_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularCorners"))["total_instances"])
	var t_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularTrees"))["total_instances"])
	var p_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularEdgeProps"))["total_instances"])
	var bf_cnt: int = int(_inspect_modular_multimesh_group(builder.outdoor_props_root.get_node_or_null("ModularBankFoliage"))["total_instances"])
	var can_cnt: int = builder.foliage_multimesh_instance.multimesh.instance_count if builder.foliage_multimesh_instance != null and builder.foliage_multimesh_instance.multimesh != null else 0
	var forest_total: int = w_cnt + c_cnt + t_cnt + p_cnt + bf_cnt + can_cnt
	var forest_wall_mmi: MultiMeshInstance3D = builder.outdoor_props_root.get_node("ModularWalls").get_child(0) as MultiMeshInstance3D
	var forest_wall_mat: StandardMaterial3D = forest_wall_mmi.material_override as StandardMaterial3D
	var forest_ok: bool = (
		forest_total == 1867
		and builder.get_child_count() == 11
		and builder.decor_props_root == null
		and builder.swamp_floor_mesh_instance != null
		and builder.arena_sand_floor_mesh_instance == null
		and builder.outdoor_props_root.get_node_or_null("ModularGrateWalls") == null
		and forest_wall_mat != null and forest_wall_mat.uv1_triplanar
		and forest_wall_mat.uv1_scale.is_equal_approx(Vector3.ONE / 1.8)
	)

	# Dungeon (Floor 1) 회귀 검증
	builder.build_floor(MapData.START_FLOOR)
	var d1_ceil_box: AABB = builder.ceiling_mesh_instance.mesh.get_aabb()
	var d1_lights: int = builder.lantern_lights_root.get_child_count() if builder.lantern_lights_root != null else 0
	var dungeon_ok: bool = (
		is_equal_approx(d1_ceil_box.position.y, 2.55)
		and is_equal_approx(d1_ceil_box.end.y, 2.55)
		and builder.door_lintel_mesh_instance != null
		and d1_lights == 24
		and builder.water_floor_mesh_instance != null
		and builder.arena_sand_floor_mesh_instance == null
		and builder.outdoor_props_root.get_node_or_null("ModularGrateWalls") == null
	)

	builder.queue_free()
	await process_frame

	_assert(
		forest_ok and dungeon_ok,
		"[BIOME-02/Regression] Forest (1867 inst, children=11, DecorProps=null, 1.8m triplanar) & Dungeon (2.55m flat ceiling, DoorLintel, 24 LanternLights, WaterFloor) keep 0 regressions"
	)


func _check_prop_pbr_node(
	holder: Node,
	expected_overridden: int,
	expected_unoverridden: int,
	verify_source_untextured: bool
) -> bool:
	if holder == null:
		return false
	var overridden_cnt: int = 0
	var unoverridden_cnt: int = 0
	var stack: Array = [holder]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				for s: int in range(mi.mesh.get_surface_count()):
					var ov: Material = mi.get_surface_override_material(s)
					var orig: BaseMaterial3D = mi.mesh.surface_get_material(s) as BaseMaterial3D
					if ov != null:
						var sm: StandardMaterial3D = ov as StandardMaterial3D
						if sm == null or sm.albedo_texture == null or sm.normal_texture == null or sm.roughness_texture == null:
							return false
						if not sm.normal_enabled or not is_equal_approx(sm.normal_scale, 1.0):
							return false
						if (
							sm.albedo_color.r < 0.849 or sm.albedo_color.r > 1.051
							or sm.albedo_color.g < 0.849 or sm.albedo_color.g > 1.051
							or sm.albedo_color.b < 0.849 or sm.albedo_color.b > 1.051
						):
							return false
						if verify_source_untextured and orig != null and orig.albedo_texture != null:
							return false
						overridden_cnt += 1
					else:
						unoverridden_cnt += 1
		for ch: Node in cur.get_children():
			stack.append(ch)
	return overridden_cnt == expected_overridden and unoverridden_cnt == expected_unoverridden


func _measure_subtree_height_y(node: Node) -> float:
	if node == null:
		return 0.0
	var has_b: bool = false
	var merged: AABB = AABB()
	var stack: Array = [[node, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back() as Array
		var cur: Node = item[0] as Node
		var pxf: Transform3D = item[1] as Transform3D
		var cxf: Transform3D = pxf * (cur as Node3D).transform if cur is Node3D and cur != node else pxf
		if cur is MeshInstance3D:
			var mi: MeshInstance3D = cur as MeshInstance3D
			if mi.mesh != null:
				var box: AABB = cxf * mi.mesh.get_aabb()
				if not has_b:
					merged = box
					has_b = true
				else:
					merged = merged.merge(box)
		for ch: Node in cur.get_children():
			stack.append([ch, cxf])
	return merged.size.y if has_b else 0.0


func _get_mmi_surface_material(mmi: MultiMeshInstance3D, surface_idx: int) -> Material:
	if mmi == null:
		return null
	if mmi.material_override != null:
		return mmi.material_override
	if mmi.multimesh != null and mmi.multimesh.mesh != null and surface_idx < mmi.multimesh.mesh.get_surface_count():
		return mmi.multimesh.mesh.surface_get_material(surface_idx)
	return null


func _count_nodes_of_type(node: Node, target_class: String) -> int:
	if node == null:
		return 0
	var count: int = 1 if node.get_class() == target_class else 0
	for ch: Node in node.get_children():
		count += _count_nodes_of_type(ch, target_class)
	return count


func _mesh_has_complete_uv_and_materials(mesh: Mesh) -> bool:
	if mesh == null or mesh.get_surface_count() < 1:
		return false
	for s: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(s)
		if arrays.size() <= Mesh.ARRAY_TEX_UV:
			return false
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var uvs_raw: Variant = arrays[Mesh.ARRAY_TEX_UV]
		if not (uvs_raw is PackedVector2Array):
			return false
		if verts.is_empty() or (uvs_raw as PackedVector2Array).size() != verts.size():
			return false
		if mesh.surface_get_material(s) == null:
			return false
	return true


func _subtree_has_mesh_instance(node: Node) -> bool:
	if node == null:
		return false
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		return true
	for ch: Node in node.get_children():
		if _subtree_has_mesh_instance(ch):
			return true
	return false


func _subtree_has_emissive_mesh(node: Node) -> bool:
	if node == null:
		return false
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.material_override is BaseMaterial3D and (mi.material_override as BaseMaterial3D).emission_enabled:
			return true
		if mi.mesh != null:
			for s: int in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s)
				if mat == null:
					mat = mi.mesh.surface_get_material(s)
				if mat is BaseMaterial3D and (mat as BaseMaterial3D).emission_enabled:
					return true
	for ch: Node in node.get_children():
		if _subtree_has_emissive_mesh(ch):
			return true
	return false


func _collect_multimesh_variant_tags(group_node: Node) -> Dictionary:
	var tags: Dictionary = {}
	if group_node == null:
		return tags
	for child: Node in group_node.get_children():
		if child is MultiMeshInstance3D:
			var idx: int = child.name.rfind("_V")
			if idx >= 0:
				tags[child.name.substr(idx + 1)] = true
	return tags


func _collect_horizontal_mesh_tile_coords(mesh: Mesh, tile_sz: float) -> Dictionary:
	var coords: Dictionary = {}
	if mesh == null:
		return coords
	var faces: PackedVector3Array = mesh.get_faces()
	var tri_count: int = faces.size() / 3
	for i: int in range(tri_count):
		var centroid: Vector3 = (faces[i * 3] + faces[i * 3 + 1] + faces[i * 3 + 2]) / 3.0
		var gx: int = roundi(centroid.x / tile_sz)
		var gy: int = roundi(centroid.z / tile_sz)
		coords[Vector2i(gx, gy)] = true
	return coords


func _inspect_modular_multimesh_group(group_node: Node) -> Dictionary:
	var mmi_count: int = 0
	var total_instances: int = 0
	var all_custom_aabb_valid: bool = true
	var all_names_valid: bool = true
	if group_node != null:
		for child: Node in group_node.get_children():
			if child is MultiMeshInstance3D:
				var mmi: MultiMeshInstance3D = child as MultiMeshInstance3D
				mmi_count += 1
				if not mmi.name.begins_with("Area_"):
					all_names_valid = false
				var mm: MultiMesh = mmi.multimesh
				if mm == null:
					all_custom_aabb_valid = false
					continue
				total_instances += mm.instance_count
				if not mm.custom_aabb.has_volume() or not mmi.custom_aabb.has_volume():
					all_custom_aabb_valid = false
	return {
		"mmi_count": mmi_count,
		"total_instances": total_instances,
		"all_custom_aabb_valid": all_custom_aabb_valid and mmi_count > 0,
		"all_names_valid": all_names_valid and mmi_count > 0,
	}


func _count_subtree_nodes(node: Node) -> int:
	if node == null:
		return 0
	var total: int = 1
	for child: Node in node.get_children():
		total += _count_subtree_nodes(child)
	return total


func _collect_scrollbar_nodes(node: Node, out_paths: Array[String]) -> void:
	if node == null:
		return
	if node is MessageLogUI:
		return
	if node is ScrollContainer or node is VScrollBar or node is HScrollBar:
		out_paths.append(String(node.get_path()))
	for child: Node in node.get_children():
		_collect_scrollbar_nodes(child, out_paths)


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
