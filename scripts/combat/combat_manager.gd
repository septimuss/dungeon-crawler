class_name CombatManager
extends Node

## 위저드리 스타일 턴제 라운드 전투 상태 머신.
## 0) 조우 배너 연출 (ENCOUNTER_INTRO — encounter_banner_duration 대기 후 자동 전환)
## 1) 생존 아군 전원 커맨드 일괄 입력 (INPUT_PHASE)
## 2) 아군 + 적 전체 DEX 내림차순 정렬 및 간략 전투 로그 순차 실행 (EXECUTE_PHASE)
## 3) 승리(경험치·골드 지급) / 도주 / 전멸(마을 이송) 판정 및 결과 요약 출력 (ENDING)

enum Phase {
	IDLE,
	ENCOUNTER_INTRO,
	INPUT_PHASE,
	EXECUTE_PHASE,
	ENDING,
}

enum ActionType {
	ATTACK,
	SKILL,
	DEFEND,
	FLEE,
	HIDE,
	AMBUSH,
	DISARM,
	STEAL,
	SPELL,
	ITEM,
}

signal encounter_intro_started(enemies: Array)
signal combat_started(enemies: Array)
signal input_member_changed(member_index: int)
signal combat_state_changed()
signal battle_log_cleared()
signal battle_log_line(text: String, color: Color)
signal enemy_damaged(enemy_index: int, damage: int, defeated: bool)
signal ally_damaged(member_index: int, damage: int, defeated: bool)
signal ally_healed(member_index: int, heal_amount: int)
signal vfx_requested(vfx_preset: VFXPreset, vfx_color: Color, vfx_duration: float, spawn_center: bool, target_is_ally: bool, target_indices: Array[int])
signal spell_vfx_requested(vfx_id: String, target_is_ally: bool, target_indices: Array[int])
signal direct_vfx_requested(scene_path: String, preset_path: String, target_is_ally: bool, target_indices: Array[int])
signal combat_ended(result: String)

# TODO(VFX-CLEANUP): 기본 공격 VFX 임시 하드코딩. 추후 items.json / monsters_combat.json / audio.json의 attack_vfx_id 데이터 바인딩으로 교체 예정.
const TEMP_BASIC_ATTACK_VFX_SCENE: String = "res://scenes/vfx/base_vfx.tscn"
const TEMP_BASIC_ATTACK_VFX_PRESET: String = "res://resources/vfx/impact_gold.tres"

const MAX_ENEMIES: int = 3
const ENEMY_RESOURCE_DIR: String = "res://resources/enemies"
const DEFAULT_ENEMY_PATHS: Array[String] = [
	"res://resources/enemies/slime.tres",
	"res://resources/enemies/goblin.tres",
]

const COLOR_COMBAT_HEADER: Color = Color(1.0, 0.72, 0.42)
const COLOR_LOG_ACTOR: Color = Color(1.0, 0.92, 0.62)
const COLOR_ALLY_ACTION: Color = Color(0.92, 0.96, 1.0)
const COLOR_ENEMY_ACTION: Color = Color(1.0, 0.62, 0.56)
const COLOR_LOG_DAMAGE: Color = Color(1.0, 0.80, 0.48)
const COLOR_LOG_HEAL: Color = Color(0.50, 0.96, 0.66)
const COLOR_VICTORY: Color = Color(0.55, 0.95, 0.62)
const COLOR_FLEE: Color = Color(0.75, 0.88, 1.0)
const COLOR_DEFEAT: Color = Color(1.0, 0.36, 0.36)

@export var game_state: GameState
@export var party_manager: PartyManager
@export var save_manager: SaveManager
@export var audio_manager: AudioManager
@export var message_log: MessageLogUI
@export var dungeon_builder: DungeonBuilder
@export var player_controller: PlayerController
@export var screen_transition: ScreenTransitionManager
@export var enemy_resources: Array[EnemyData] = []
@export_range(0.0, 1.0, 0.05) var flee_chance: float = 0.60
@export_range(0.0, 3.0, 0.05) var encounter_banner_duration: float = 1.0
@export_range(0.0, 1.5, 0.05) var action_delay: float = 0.45
@export_range(0.0, 1.0, 0.05) var log_line_delay: float = 0.25

var phase: Phase = Phase.IDLE
var round_number: int = 0
var enemies: Array[EnemyInstance] = []
var combat_engine: CombatEngine = CombatEngine.new()

var _enemy_registry: Dictionary = {}
var _input_queue: Array[int] = []
var _input_cursor: int = 0
var _queued_commands: Dictionary = {}
var _defending_members: Dictionary = {}
var _hidden_members: Dictionary = {}
var _combat_session_id: int = 0


class EnemyInstance extends RefCounted:
	var data: EnemyData
	var slot_index: int = 0
	var base_name_key: String = ""
	var suffix: String = ""
	var mhp: int = 1
	var chp: int = 1
	var atk: int = 1
	var dex: int = 1
	var exp_reward: int = 0
	var gold_reward: int = 0

	var display_name: String:
		get:
			var translated: String = TranslationServer.translate(base_name_key) if not base_name_key.is_empty() else ""
			if suffix.is_empty():
				return translated
			return "%s %s" % [translated, suffix]

	func _init(source_data: EnemyData, slot: int, name_key: String, name_suffix: String = "") -> void:
		data = source_data
		slot_index = slot
		base_name_key = name_key
		suffix = name_suffix
		mhp = source_data.mhp
		chp = source_data.mhp
		atk = source_data.atk
		dex = source_data.dex
		exp_reward = source_data.exp_reward
		gold_reward = source_data.gold_reward

	func is_alive() -> bool:
		return chp > 0

	func take_damage(amount: int) -> int:
		var dmg: int = maxi(0, amount)
		chp = maxi(0, chp - dmg)
		return dmg


func _ready() -> void:
	_load_enemy_registry()


func _load_enemy_registry() -> void:
	_enemy_registry.clear()

	# 1. 인스펙터에 직접 등록된 EnemyData 우선 등록
	for res: EnemyData in enemy_resources:
		if res != null and not res.id.is_empty():
			_enemy_registry[res.id] = res

	# 2. res://resources/enemies/ 폴더의 .tres 자동 스캔
	var dir: DirAccess = DirAccess.open(ENEMY_RESOURCE_DIR)
	if dir != null:
		dir.list_dir_begin()
		var file_name: String = dir.get_next()
		while not file_name.is_empty():
			if not dir.current_is_dir() and file_name.ends_with(".tres"):
				var full_path: String = "%s/%s" % [ENEMY_RESOURCE_DIR, file_name]
				_register_enemy_path(full_path)
			file_name = dir.get_next()
		dir.list_dir_end()

	# 3. 기본 몬스터 경로 폴백 보장
	for path: String in DEFAULT_ENEMY_PATHS:
		_register_enemy_path(path)


func _register_enemy_path(path: String) -> void:
	if not ResourceLoader.exists(path):
		return
	var loaded: Resource = load(path)
	if loaded is EnemyData:
		var enemy_res: EnemyData = loaded as EnemyData
		if not enemy_res.id.is_empty() and not _enemy_registry.has(enemy_res.id):
			_enemy_registry[enemy_res.id] = enemy_res


func get_registered_enemy_ids() -> Array[String]:
	var ids: Array[String] = []
	for key: Variant in _enemy_registry.keys():
		ids.append(String(key))
	ids.sort()
	return ids


func is_in_combat() -> bool:
	return phase != Phase.IDLE


static func get_default_action_name(action_type: ActionType) -> String:
	match action_type:
		ActionType.ATTACK:
			return TranslationServer.translate("UI_CMD_ATTACK")
		ActionType.SKILL:
			return TranslationServer.translate("UI_CMD_SKILL")
		ActionType.DEFEND:
			return TranslationServer.translate("UI_CMD_DEFEND")
		ActionType.FLEE:
			return TranslationServer.translate("UI_CMD_FLEE")
		ActionType.HIDE:
			return TranslationServer.translate("UI_CMD_HIDE")
		ActionType.AMBUSH:
			return TranslationServer.translate("UI_CMD_AMBUSH")
		ActionType.DISARM:
			return TranslationServer.translate("UI_CMD_DISARM")
		ActionType.STEAL:
			return TranslationServer.translate("UI_CMD_STEAL")
		ActionType.SPELL:
			return TranslationServer.translate("UI_CMD_SPELL")
		ActionType.ITEM:
			return TranslationServer.translate("UI_CMD_ITEM")
		_:
			return TranslationServer.translate("UI_CMD_ACTION_FALLBACK")


static func format_attack_log(
	actor_name: String,
	action_name: String,
	hits_landed: int,
	total_damage: int
) -> String:
	return CombatEngine.format_attack_log(actor_name, action_name, hits_landed, total_damage)


func start_random_combat() -> bool:
	if _enemy_registry.is_empty():
		_load_enemy_registry()
	var pool: Array[String] = get_registered_enemy_ids()
	if pool.is_empty():
		push_warning("CombatManager: 등록된 몬스터 리소스가 없습니다.")
		return false

	var count: int = randi_range(1, MAX_ENEMIES)
	var chosen: Array[String] = []
	for _i: int in range(count):
		chosen.append(pool[randi() % pool.size()])
	return start_combat(chosen)


func start_combat(enemy_ids: Array = []) -> bool:
	if phase != Phase.IDLE:
		return false
	if game_state != null and game_state.is_transitioning:
		return false
	if party_manager == null or party_manager.is_wiped_out():
		return false

	if _enemy_registry.is_empty():
		_load_enemy_registry()

	var resolved_ids: Array[String] = []
	for raw_id: Variant in enemy_ids:
		var id_str: String = String(raw_id)
		if _enemy_registry.has(id_str):
			resolved_ids.append(id_str)
		else:
			push_warning("CombatManager: 알 수 없는 몬스터 ID '%s'" % id_str)
		if resolved_ids.size() >= MAX_ENEMIES:
			break

	if resolved_ids.is_empty():
		var pool: Array[String] = get_registered_enemy_ids()
		if pool.is_empty():
			return false
		resolved_ids.append(pool[0])

	_combat_session_id += 1
	var session_id: int = _combat_session_id

	enemies = _spawn_enemy_instances(resolved_ids)
	round_number = 0
	_defending_members.clear()
	_hidden_members.clear()
	_queued_commands.clear()
	phase = Phase.ENCOUNTER_INTRO

	# 추상 전투 코어 엔진(CombatEngine) 동기화 초기화 (SPEC-10)
	var db_ref: DataDB = game_state.data_db if game_state != null else null
	var inv_ref: PartyInventory = party_manager.party_inventory if party_manager != null else null
	combat_engine.start_combat_from_slots(
		party_manager.get_slots(),
		[resolved_ids],
		db_ref,
		inv_ref,
		false,
		null,
		0.5
	)

	if game_state != null:
		game_state.set_mode(GameState.Mode.COMBAT)

	var names: PackedStringArray = PackedStringArray()
	for enemy: EnemyInstance in enemies:
		names.append(enemy.display_name)
	_log(LocalizationManager.t("COMBAT_ENCOUNTER_LOG", {"enemies": ", ".join(names)}), COLOR_COMBAT_HEADER)

	encounter_intro_started.emit(enemies)
	combat_state_changed.emit()

	_run_encounter_intro(session_id)
	return true


func _run_encounter_intro(session_id: int) -> void:
	if encounter_banner_duration > 0.0:
		await get_tree().create_timer(encounter_banner_duration).timeout
		if not is_inside_tree() or _combat_session_id != session_id or phase != Phase.ENCOUNTER_INTRO:
			return

	var enter_battle_stage: Callable = func() -> void:
		if not is_inside_tree() or _combat_session_id != session_id or phase != Phase.ENCOUNTER_INTRO:
			return
		combat_started.emit(enemies)
		_start_input_phase()

	if screen_transition != null:
		await screen_transition.play(&"dungeon_to_combat", enter_battle_stage)
	else:
		enter_battle_stage.call()


func get_current_input_member_index() -> int:
	if phase != Phase.INPUT_PHASE:
		return -1
	if _input_cursor < 0 or _input_cursor >= _input_queue.size():
		return -1
	return _input_queue[_input_cursor]


func can_cancel_command() -> bool:
	return phase == Phase.INPUT_PHASE and _input_cursor > 0


func get_alive_enemy_indices() -> Array[int]:
	var alive: Array[int] = []
	for i: int in range(enemies.size()):
		if enemies[i].is_alive():
			alive.append(i)
	return alive


func submit_command(
	action_type: ActionType,
	target_index: int = -1,
	action_name: String = "",
	data_skill_id: String = "",
	spell_id: String = "",
	item_instance_id: String = "",
	item_slot_key: String = ""
) -> bool:
	if phase != Phase.INPUT_PHASE:
		return false

	var member_idx: int = get_current_input_member_index()
	if member_idx < 0:
		return false

	var resolved_target: int = target_index
	var resolved_data_skill_def: Dictionary = {}
	var resolved_spell_def: Dictionary = {}
	var resolved_item_def: Dictionary = {}
	if action_type in [ActionType.ATTACK, ActionType.AMBUSH, ActionType.DISARM, ActionType.STEAL]:
		if resolved_target < 0 or resolved_target >= enemies.size() or not enemies[resolved_target].is_alive():
			var alive_enemies: Array[int] = get_alive_enemy_indices()
			if alive_enemies.is_empty():
				return false
			resolved_target = alive_enemies[0]
	elif action_type == ActionType.SKILL:
		if not data_skill_id.is_empty():
			var db_ref: DataDB = game_state.data_db if game_state != null else combat_engine.data_db
			if db_ref == null or not db_ref.is_loaded():
				return false
			resolved_data_skill_def = db_ref.get_skill(data_skill_id)
			if resolved_data_skill_def.is_empty():
				return false
			if not can_use_data_skill(member_idx, resolved_data_skill_def):
				return false
			var scope: String = String(resolved_data_skill_def.get("target_scope", "self"))
			match scope:
				"enemy_single", "enemy_group":
					if resolved_target < 0 or resolved_target >= enemies.size() or not enemies[resolved_target].is_alive():
						var alive_enemies: Array[int] = get_alive_enemy_indices()
						if alive_enemies.is_empty():
							return false
						resolved_target = alive_enemies[0]
				"ally_single":
					var t_ally_check: CharacterData = party_manager.get_member_at(resolved_target)
					if t_ally_check == null or not t_ally_check.is_alive():
						var alive_allies: Array[int] = party_manager.get_alive_indices()
						if alive_allies.is_empty():
							return false
						resolved_target = alive_allies[0]
				_:
					resolved_target = -1
		else:
			return false
	elif action_type == ActionType.SPELL:
		if spell_id.is_empty():
			return false
		var db_sp: DataDB = game_state.data_db if game_state != null else combat_engine.data_db
		if db_sp == null or not db_sp.is_loaded():
			return false
		resolved_spell_def = db_sp.get_spell(spell_id)
		if resolved_spell_def.is_empty() or not can_cast_combat_spell(member_idx, resolved_spell_def):
			return false
		var sp_scope: String = String(resolved_spell_def.get("target_scope", "self"))
		var sp_eff: String = String(resolved_spell_def.get("effect_type", ""))
		match sp_scope:
			"single_enemy", "enemy_group":
				if resolved_target < 0 or resolved_target >= enemies.size() or not enemies[resolved_target].is_alive():
					var alive_e: Array[int] = get_alive_enemy_indices()
					if alive_e.is_empty():
						return false
					resolved_target = alive_e[0]
			"single_ally":
				var ally_ch: CharacterData = party_manager.get_member_at(resolved_target)
				if sp_eff == "revive":
					if ally_ch == null or ally_ch.is_alive():
						var found_dead: int = -1
						for s_i: int in range(PartyManager.MAX_PARTY_SIZE):
							var m: CharacterData = party_manager.get_member_at(s_i)
							if m != null and not m.is_alive():
								found_dead = s_i
								break
						resolved_target = found_dead if found_dead >= 0 else member_idx
				elif ally_ch == null or not ally_ch.is_alive():
					var alive_a: Array[int] = party_manager.get_alive_indices()
					if alive_a.is_empty():
						return false
					resolved_target = alive_a[0]
			_:
				resolved_target = -1
	elif action_type == ActionType.ITEM:
		var actor_u_item: CombatUnit = get_combat_unit_for_slot(member_idx)
		if actor_u_item != null and actor_u_item.kind == CombatUnit.UnitKind.SUMMON:
			return false
		var db_it: DataDB = game_state.data_db if game_state != null else combat_engine.data_db
		if db_it == null or not db_it.is_loaded():
			return false
		var inst_item: Dictionary = {}
		if not item_slot_key.is_empty():
			var ch_it: CharacterData = party_manager.get_member_at(member_idx)
			if ch_it != null:
				inst_item = ch_it.get_equipped_instance(item_slot_key)
		elif not item_instance_id.is_empty() and party_manager != null:
			inst_item = party_manager.party_inventory.get_instance(item_instance_id)
		if inst_item.is_empty():
			return false
		var it_id: String = String(inst_item.get("item_id", ""))
		if not db_it.has_item(it_id):
			return false
		resolved_item_def = db_it.get_item(it_id)
		var it_sp_id: String = String(resolved_item_def.get("use_spell_id", ""))
		var it_usable: Variant = resolved_item_def.get("usable_in", [])
		if it_sp_id.is_empty() or not (it_usable is Array) or not (it_usable as Array).has("combat"):
			return false
		var it_sp_def: Dictionary = db_it.get_spell(it_sp_id)
		var it_scope: String = String(it_sp_def.get("target_scope", "self"))
		var it_eff: String = String(it_sp_def.get("effect_type", ""))
		match it_scope:
			"single_enemy", "enemy_group":
				if resolved_target < 0 or resolved_target >= enemies.size() or not enemies[resolved_target].is_alive():
					var alive_ei: Array[int] = get_alive_enemy_indices()
					if alive_ei.is_empty():
						return false
					resolved_target = alive_ei[0]
			"single_ally":
				var ally_it_ch: CharacterData = party_manager.get_member_at(resolved_target)
				if it_eff == "revive":
					if ally_it_ch == null or ally_it_ch.is_alive():
						var found_dead_i: int = -1
						for s_i: int in range(PartyManager.MAX_PARTY_SIZE):
							var m_i: CharacterData = party_manager.get_member_at(s_i)
							if m_i != null and not m_i.is_alive():
								found_dead_i = s_i
								break
						resolved_target = found_dead_i if found_dead_i >= 0 else member_idx
				elif ally_it_ch == null or not ally_it_ch.is_alive():
					var alive_ai: Array[int] = party_manager.get_alive_indices()
					if alive_ai.is_empty():
						return false
					resolved_target = alive_ai[0]
			_:
				resolved_target = -1

	var resolved_action_name: String = action_name
	if resolved_action_name.is_empty():
		if action_type == ActionType.SKILL and not resolved_data_skill_def.is_empty():
			resolved_action_name = LocalizationManager.t(String(resolved_data_skill_def.get("name_key", data_skill_id)))
		elif action_type == ActionType.SPELL and not resolved_spell_def.is_empty():
			resolved_action_name = LocalizationManager.t(String(resolved_spell_def.get("name_key", spell_id)))
		elif action_type == ActionType.ITEM and not resolved_item_def.is_empty():
			resolved_action_name = LocalizationManager.t(String(resolved_item_def.get("name_key", String(resolved_item_def.get("id", "")))))
		else:
			resolved_action_name = get_default_action_name(action_type)

	_queued_commands[member_idx] = {
		"type": action_type,
		"target_index": resolved_target,
		"action_name": resolved_action_name,
		"data_skill_id": data_skill_id,
		"spell_id": spell_id,
		"item_instance_id": item_instance_id,
		"item_slot_key": item_slot_key,
	}
	# C12: 플레이어 커맨드 히스토리 보존 (CombatEngine 연동)
	var actor_ch: CharacterData = party_manager.get_member_at(member_idx)
	if actor_ch != null:
		var uid: String = actor_ch.id if not actor_ch.id.is_empty() else ("ally_%d" % member_idx)
		combat_engine.queue_command(uid, {
			"action": _action_type_to_engine_name(action_type),
			"action_type": int(action_type),
			"target_index": resolved_target,
			"action_name": resolved_action_name,
			"skill_id": data_skill_id,
			"spell_id": spell_id,
			"item_instance_id": item_instance_id,
			"item_slot_key": item_slot_key,
			"item_id": String(resolved_item_def.get("id", "")),
		}, true)
	_input_cursor += 1

	if _input_cursor < _input_queue.size():
		input_member_changed.emit(_input_queue[_input_cursor])
		combat_state_changed.emit()
	else:
		_execute_round(_combat_session_id)

	return true


func cancel_previous_command() -> bool:
	if not can_cancel_command():
		return false

	_input_cursor -= 1
	var prev_idx: int = _input_queue[_input_cursor]
	_queued_commands.erase(prev_idx)
	input_member_changed.emit(prev_idx)
	combat_state_changed.emit()
	return true


func is_member_hidden(slot_idx: int) -> bool:
	return bool(_hidden_members.get(slot_idx, false))


func get_combat_unit_for_slot(slot_idx: int) -> CombatUnit:
	if party_manager == null:
		return null
	var ch: CharacterData = party_manager.get_member_at(slot_idx)
	if ch == null:
		return null
	var uid: String = ch.id if not ch.id.is_empty() else ("ally_%d" % slot_idx)
	return combat_engine.get_unit_by_id(uid)


## SPEC-11: 해당 파티 슬롯이 보유한 skills.json ACTIVE 스킬 목록 조회
func get_active_data_skills_for_slot(slot_idx: int) -> Array[Dictionary]:
	var u: CombatUnit = get_combat_unit_for_slot(slot_idx)
	if u == null:
		return []
	var db_ref: DataDB = game_state.data_db if game_state != null else combat_engine.data_db
	return combat_engine.skill_engine.get_unit_active_skills(u, db_ref)


## SPEC-11: 해당 파티 슬롯의 ACTIVE 스킬 비용·조건 충족 여부 조회
func can_use_data_skill(slot_idx: int, skill_def: Dictionary) -> bool:
	var u: CombatUnit = get_combat_unit_for_slot(slot_idx)
	if u == null or skill_def.is_empty():
		return false
	var ch: CharacterData = party_manager.get_member_at(slot_idx)
	if ch != null:
		u.hp = clampi(ch.chp, 0, u.mhp)
	if not combat_engine.skill_engine.can_pay_cost(u, skill_def):
		return false
	var conds: Array = skill_def.get("conditions", []) as Array if skill_def.get("conditions", null) is Array else []
	if conds.is_empty():
		return true
	var db_ref: DataDB = game_state.data_db if game_state != null else combat_engine.data_db
	var first_enemy: CombatUnit = combat_engine.enemy_units[0] if not combat_engine.enemy_units.is_empty() else null
	return combat_engine.skill_engine.evaluate_conditions(conds, u, {"target": first_enemy, "data_db": db_ref})


func get_data_skill_remaining_uses(slot_idx: int, skill_def: Dictionary) -> int:
	var u: CombatUnit = get_combat_unit_for_slot(slot_idx)
	if u == null:
		return -1
	return combat_engine.skill_engine.get_remaining_uses(u, skill_def)


## SPEC-11: on_command_select / unlock_command 기반 커맨드 해금 여부 조회
func is_command_unlocked_for_slot(slot_idx: int, command_name: String) -> bool:
	var u: CombatUnit = get_combat_unit_for_slot(slot_idx)
	if u == null:
		return false
	return combat_engine.is_command_unlocked(u.unit_id, command_name)


## SPEC-12: 해당 파티 슬롯이 습득한 전투용 주문 목록 조회 (school_id, tier, id 정렬)
func get_combat_spells_for_slot(slot_idx: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if party_manager == null:
		return result
	var ch: CharacterData = party_manager.get_member_at(slot_idx)
	var db_ref: DataDB = game_state.data_db if game_state != null else combat_engine.data_db
	if ch == null or db_ref == null or not db_ref.is_loaded():
		return result
	for sp_id: String in ch.learned_spells:
		var sp_def: Dictionary = db_ref.get_spell(sp_id)
		if sp_def.is_empty():
			continue
		var usable_raw: Variant = sp_def.get("usable_in", [])
		if usable_raw is Array and (usable_raw as Array).has("combat"):
			result.append(sp_def)
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var sa: String = String(a.get("school_id", ""))
		var sb: String = String(b.get("school_id", ""))
		if sa != sb:
			return sa < sb
		var ta: int = int(a.get("tier", 1))
		var tb: int = int(b.get("tier", 1))
		if ta != tb:
			return ta < tb
		return String(a.get("id", "")) < String(b.get("id", ""))
	)
	return result


## SPEC-12: 해당 파티 슬롯의 전투 주문 시전 가능 여부 (침묵·슬롯 잔여 포함)
func can_cast_combat_spell(slot_idx: int, spell_def: Dictionary) -> bool:
	var u: CombatUnit = get_combat_unit_for_slot(slot_idx)
	if u == null or spell_def.is_empty():
		return false
	var check: Dictionary = combat_engine.spell_sys.can_cast_spell(u, spell_def, "combat")
	return bool(check.get("ok", false))


func get_spell_slot_for_slot(slot_idx: int, school_id: String, tier: int) -> Dictionary:
	if party_manager == null:
		return {"current": 0, "max": 0}
	var ch: CharacterData = party_manager.get_member_at(slot_idx)
	if ch == null:
		return {"current": 0, "max": 0}
	return ch.get_spell_slot(school_id, tier)


## SPEC-13 I09: 해당 파티 슬롯이 전투 중 사용 가능한 아이템(파티 인벤토리 전투용 소모품 + 장착 특수사용 장비) 목록 조회 (소환수 제외).
func get_usable_combat_items_for_slot(slot_idx: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if party_manager == null:
		return result
	var u: CombatUnit = get_combat_unit_for_slot(slot_idx)
	if u != null and u.kind == CombatUnit.UnitKind.SUMMON:
		return result
	var db_ref: DataDB = game_state.data_db if game_state != null else combat_engine.data_db
	if db_ref == null or not db_ref.is_loaded():
		return result

	# 1. 파티 인벤토리 내 전투용 소모품
	for entry: Dictionary in party_manager.party_inventory.items:
		var item_id: String = String(entry.get("item_id", ""))
		if item_id.is_empty() or not db_ref.has_item(item_id):
			continue
		var item_def: Dictionary = db_ref.get_item(item_id)
		var use_sp: String = String(item_def.get("use_spell_id", ""))
		var usable_raw: Variant = item_def.get("usable_in", [])
		if not use_sp.is_empty() and usable_raw is Array and (usable_raw as Array).has("combat"):
			if String(item_def.get("category", "")) == "consumable":
				result.append({
					"source": "inventory",
					"instance": entry,
					"instance_id": String(entry.get("instance_id", "")),
					"slot_key": "",
					"item_def": item_def,
					"spell_def": db_ref.get_spell(use_sp),
				})

	# 2. 해당 캐릭터가 장착 중인 특수 사용(use_spell_id) 장비
	var ch: CharacterData = party_manager.get_member_at(slot_idx)
	if ch != null:
		for sk: String in EquipmentSystem.SLOT_KEYS:
			var inst: Dictionary = ch.get_equipped_instance(sk)
			if inst.is_empty():
				continue
			var eq_item_id: String = String(inst.get("item_id", ""))
			if eq_item_id.is_empty() or not db_ref.has_item(eq_item_id):
				continue
			var eq_def: Dictionary = db_ref.get_item(eq_item_id)
			var eq_sp: String = String(eq_def.get("use_spell_id", ""))
			var eq_usable: Variant = eq_def.get("usable_in", [])
			if not eq_sp.is_empty() and eq_usable is Array and (eq_usable as Array).has("combat"):
				result.append({
					"source": "equipped",
					"instance": inst,
					"instance_id": String(inst.get("instance_id", "")),
					"slot_key": sk,
					"item_def": eq_def,
					"spell_def": db_ref.get_spell(eq_sp),
				})

	return result


func can_slot_use_items(slot_idx: int) -> bool:
	return not get_usable_combat_items_for_slot(slot_idx).is_empty()


func has_repeat_commands() -> bool:
	return combat_engine.has_last_player_commands()


## C12: 직전 플레이어 커맨드 일괄 리피트 (사망 대상 자동 보정)
func submit_repeat_commands() -> bool:
	if phase != Phase.INPUT_PHASE or not has_repeat_commands():
		return false
	var history: Dictionary = combat_engine.get_last_player_commands()
	while phase == Phase.INPUT_PHASE and _input_cursor < _input_queue.size():
		var slot_idx: int = _input_queue[_input_cursor]
		var ch: CharacterData = party_manager.get_member_at(slot_idx)
		var uid: String = ch.id if (ch != null and not ch.id.is_empty()) else ("ally_%d" % slot_idx)
		if history.has(uid):
			var rec: Dictionary = history[uid] as Dictionary
			var a_type: ActionType = int(rec.get("action_type", ActionType.ATTACK)) as ActionType
			var t_idx: int = int(rec.get("target_index", -1))
			var a_name: String = String(rec.get("action_name", ""))
			var data_sk_id: String = String(rec.get("skill_id", ""))
			var sp_id: String = String(rec.get("spell_id", ""))
			var it_inst_id: String = String(rec.get("item_instance_id", ""))
			var it_slot_k: String = String(rec.get("item_slot_key", ""))
			if not submit_command(a_type, t_idx, a_name, data_sk_id, sp_id, it_inst_id, it_slot_k):
				submit_command(ActionType.ATTACK)
		else:
			submit_command(ActionType.ATTACK)
	return true


## C12: 남은 행동 가능 아군 전원에게 일반 공격(숨기 상태면 기습) 일괄 배정
func submit_auto_attack_commands() -> bool:
	if phase != Phase.INPUT_PHASE:
		return false
	var alive_enemies: Array[int] = get_alive_enemy_indices()
	if alive_enemies.is_empty():
		return false
	while phase == Phase.INPUT_PHASE and _input_cursor < _input_queue.size():
		var slot_idx: int = _input_queue[_input_cursor]
		var act: ActionType = ActionType.AMBUSH if is_member_hidden(slot_idx) else ActionType.ATTACK
		if not submit_command(act, alive_enemies[0]):
			break
	return true


## C11: 전멸 시 필드 진입 스냅샷 복원 훅
func on_party_wiped() -> bool:
	var sm: SaveManager = _resolve_save_manager()
	if sm != null and sm.has_field_entry_snapshot():
		var restored: bool = sm.restore_field_entry_snapshot()
		if restored:
			_log(LocalizationManager.t("COMBAT_LOG_WIPE_RESTORE"), COLOR_DEFEAT)
			return true
	return false


func _resolve_save_manager() -> SaveManager:
	if save_manager != null:
		return save_manager
	var parent_node: Node = get_parent()
	if parent_node != null:
		var found: Node = parent_node.get_node_or_null("SaveManager")
		if found is SaveManager:
			return found as SaveManager
	return null


func _resolve_audio_manager() -> AudioManager:
	if audio_manager != null:
		return audio_manager
	var parent_node: Node = get_parent()
	if parent_node != null:
		var found: Node = parent_node.get_node_or_null("AudioManager")
		if found is AudioManager:
			return found as AudioManager
	return null


func _play_sfx_safe(sfx_id: String) -> void:
	if sfx_id.is_empty():
		return
	var am: AudioManager = _resolve_audio_manager()
	if am != null:
		am.play_sfx(sfx_id)


func _can_emit_combat_vfx() -> bool:
	if game_state != null:
		if game_state.current_mode != GameState.Mode.COMBAT:
			return false
		if game_state.is_transitioning:
			return false
	return true


func _emit_spell_vfx(vfx_id: String, target_is_ally: bool, target_indices: Array[int]) -> void:
	var clean_id: String = vfx_id.strip_edges()
	if clean_id.is_empty() or target_indices.is_empty() or not _can_emit_combat_vfx():
		return
	spell_vfx_requested.emit(clean_id, target_is_ally, target_indices)


func _emit_basic_attack_vfx(target_is_ally: bool, target_indices: Array[int]) -> void:
	if target_indices.is_empty() or not _can_emit_combat_vfx():
		return
	direct_vfx_requested.emit(
		TEMP_BASIC_ATTACK_VFX_SCENE,
		TEMP_BASIC_ATTACK_VFX_PRESET,
		target_is_ally,
		target_indices
	)


func _resolve_ally_vfx_indices(scope: String, caster_idx: int, target_idx: int) -> Array[int]:
	var indices: Array[int] = []
	if scope == "all_allies":
		if party_manager != null:
			indices = party_manager.get_alive_indices()
	elif scope == "self":
		if caster_idx >= 0:
			indices.append(caster_idx)
	else:
		var resolved: int = target_idx if target_idx >= 0 else caster_idx
		if resolved >= 0:
			indices.append(resolved)
	return indices


func _action_type_to_engine_name(action_type: ActionType) -> String:
	match action_type:
		ActionType.ATTACK:
			return "attack"
		ActionType.SKILL:
			return "skill"
		ActionType.DEFEND:
			return "defend"
		ActionType.FLEE:
			return "flee"
		ActionType.HIDE:
			return "hide"
		ActionType.AMBUSH:
			return "ambush"
		ActionType.DISARM:
			return "disarm"
		ActionType.STEAL:
			return "steal"
		ActionType.SPELL:
			return "spell"
		ActionType.ITEM:
			return "item"
		_:
			return "attack"


func _spawn_enemy_instances(enemy_ids: Array[String]) -> Array[EnemyInstance]:
	var total_counts: Dictionary = {}
	for id_str: String in enemy_ids:
		total_counts[id_str] = int(total_counts.get(id_str, 0)) + 1

	var seen_counts: Dictionary = {}
	var suffixes: Array[String] = ["A", "B", "C"]
	var result: Array[EnemyInstance] = []

	for i: int in range(enemy_ids.size()):
		var id_str: String = enemy_ids[i]
		var res: EnemyData = _enemy_registry[id_str]
		var seen: int = int(seen_counts.get(id_str, 0))
		seen_counts[id_str] = seen + 1

		var name_suffix: String = ""
		if int(total_counts[id_str]) > 1:
			name_suffix = suffixes[seen] if seen < suffixes.size() else str(seen + 1)

		result.append(EnemyInstance.new(res, i, res.display_name, name_suffix))

	return result


func _start_input_phase() -> void:
	if party_manager == null or party_manager.is_wiped_out():
		_finish_defeat(_combat_session_id)
		return
	if get_alive_enemy_indices().is_empty():
		_finish_victory(_combat_session_id)
		return

	round_number += 1
	phase = Phase.INPUT_PHASE
	_defending_members.clear()
	_queued_commands.clear()
	_input_queue = party_manager.get_alive_indices()
	_input_cursor = 0

	input_member_changed.emit(_input_queue[0])
	combat_state_changed.emit()


func _execute_round(session_id: int) -> void:
	phase = Phase.EXECUTE_PHASE
	input_member_changed.emit(-1)
	battle_log_cleared.emit()
	combat_state_changed.emit()

	# 방어 선택한 아군은 라운드 시작 시점부터 방어 적용 (선공 적의 공격도 반감)
	_defending_members.clear()
	for member_idx: Variant in _queued_commands.keys():
		var cmd: Dictionary = _queued_commands[member_idx]
		if int(cmd.get("type", ActionType.ATTACK)) == ActionType.DEFEND:
			_defending_members[int(member_idx)] = true

	# 적 행동 사전 결정 (생존 아군 중 무작위 1명 공격)
	var enemy_targets: Dictionary = {}
	var alive_allies_start: Array[int] = party_manager.get_alive_indices()
	for enemy_idx: int in get_alive_enemy_indices():
		if not alive_allies_start.is_empty():
			enemy_targets[enemy_idx] = alive_allies_start[randi() % alive_allies_start.size()]

	# 아군 + 적 전체 DEX 내림차순 정렬 (동점 시 랜덤 타이브레이커)
	var turn_order: Array[Dictionary] = []
	for idx: int in _input_queue:
		var slot_member: CharacterData = party_manager.get_member_at(idx)
		if slot_member != null and slot_member.is_alive():
			turn_order.append({
				"is_ally": true,
				"index": idx,
				"dex": slot_member.dex,
				"tie": randf(),
			})
	for enemy_idx: int in get_alive_enemy_indices():
		turn_order.append({
			"is_ally": false,
			"index": enemy_idx,
			"dex": enemies[enemy_idx].dex,
			"tie": randf(),
		})

	turn_order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var dex_a: int = int(a["dex"])
		var dex_b: int = int(b["dex"])
		if dex_a != dex_b:
			return dex_a > dex_b
		return float(a["tie"]) > float(b["tie"])
	)

	for i: int in range(turn_order.size()):
		if not _is_active_execute_session(session_id):
			return

		if i > 0 and action_delay > 0.0:
			await get_tree().create_timer(action_delay).timeout
			if not _is_active_execute_session(session_id):
				return

		var actor: Dictionary = turn_order[i]
		var is_ally: bool = bool(actor["is_ally"])
		var idx: int = int(actor["index"])

		if is_ally:
			if await _execute_ally_turn(idx, session_id):
				return
		else:
			if await _execute_enemy_turn(idx, int(enemy_targets.get(idx, -1)), session_id):
				return

	if _is_active_execute_session(session_id):
		if action_delay > 0.0:
			await get_tree().create_timer(action_delay * 0.6).timeout
			if not _is_active_execute_session(session_id):
				return
		_defending_members.clear()
		_start_input_phase()


func _is_active_execute_session(session_id: int) -> bool:
	return is_inside_tree() and _combat_session_id == session_id and phase == Phase.EXECUTE_PHASE


func _wait_log_step(session_id: int) -> bool:
	if log_line_delay > 0.0:
		await get_tree().create_timer(log_line_delay).timeout
	return _is_active_execute_session(session_id)


func _wait_vfx_impact(vfx_duration: float, session_id: int) -> bool:
	if log_line_delay <= 0.0:
		return _is_active_execute_session(session_id)
	var impact_delay: float = minf(maxf(0.05, vfx_duration) * 0.40, log_line_delay * 1.1)
	if impact_delay > 0.0:
		await get_tree().create_timer(impact_delay).timeout
	return _is_active_execute_session(session_id)


func _wait_vfx_tail(vfx_duration: float, session_id: int) -> bool:
	if log_line_delay <= 0.0:
		return _is_active_execute_session(session_id)
	var tail_delay: float = (
		maxf(log_line_delay, vfx_duration * 0.60) if log_line_delay >= 0.05
		else log_line_delay
	)
	if tail_delay > 0.0:
		await get_tree().create_timer(tail_delay).timeout
	return _is_active_execute_session(session_id)


func _execute_ally_turn(member_idx: int, session_id: int) -> bool:
	var ally: CharacterData = party_manager.get_member_at(member_idx)
	if ally == null or not ally.is_alive():
		return false

	var cmd: Dictionary = _queued_commands.get(
		member_idx,
		{ "type": ActionType.ATTACK, "target_index": 0, "action_name": get_default_action_name(ActionType.ATTACK) }
	)
	var action_type: int = int(cmd.get("type", ActionType.ATTACK))
	var action_label: String = LocalizationManager.t(
		String(cmd.get("action_name", get_default_action_name(action_type as ActionType)))
	)

	match action_type:
		ActionType.ATTACK:
			var target_idx: int = int(cmd.get("target_index", -1))
			if target_idx < 0 or target_idx >= enemies.size() or not enemies[target_idx].is_alive():
				var remaining: Array[int] = get_alive_enemy_indices()
				if remaining.is_empty():
					_finish_victory(session_id)
					return true
				target_idx = remaining[0]

			var target_enemy: EnemyInstance = enemies[target_idx]
			var actor_u: CombatUnit = get_combat_unit_for_slot(member_idx)
			var target_u: CombatUnit = (
				combat_engine.enemy_units[target_idx]
				if target_idx < combat_engine.enemy_units.size()
				else null
			)

			var hits_landed: int = 1
			var raw_dmg: int = ally.atk
			var db_ref: DataDB = game_state.data_db if game_state != null else combat_engine.data_db
			var atk_audio: Dictionary = AudioConfig.resolve_character_attack_audio(ally, db_ref)
			_play_sfx_safe(String(atk_audio.get("cast_sfx_id", "")))
			if actor_u != null and target_u != null:
				actor_u.hp = clampi(ally.chp, 0, actor_u.mhp)
				target_u.hp = clampi(target_enemy.chp, 0, target_u.mhp)
				var hit_res: Dictionary = combat_engine.damage_calc.resolve_physical_hits(
					actor_u,
					target_u,
					actor_u.get_effective_hits(),
					0,
					actor_u.base_dmg_min,
					actor_u.base_dmg_max,
					combat_engine.rng
				)
				hits_landed = int(hit_res.get("hits_landed", 0))
				raw_dmg = int(hit_res.get("total_damage", 0))

			var dmg: int = 0
			var defeated: bool = false
			if hits_landed > 0 and raw_dmg > 0:
				dmg = target_enemy.take_damage(raw_dmg)
				if target_u != null:
					target_u.hp = target_enemy.chp
				defeated = not target_enemy.is_alive()
				enemy_damaged.emit(target_idx, dmg, defeated)
			if AudioConfig.should_play_hit_sfx(hits_landed, false, false):
				_play_sfx_safe(String(atk_audio.get("hit_sfx_id", "")))
				_emit_basic_attack_vfx(false, [target_idx])

			# SPEC-13.1: 통일 공격 로그 포맷 "{actor} / {action} / {hits} HIT / {damage}" (0타 시 MISS)
			var atk_log_line: String = format_attack_log(ally.display_name, action_label, hits_landed, dmg)
			battle_log_cleared.emit()
			battle_log_line.emit(atk_log_line, COLOR_LOG_DAMAGE if hits_landed > 0 else COLOR_ALLY_ACTION)
			_log(atk_log_line, COLOR_ALLY_ACTION)
			combat_state_changed.emit()

			# 사망 알림 (대상 사망 시에만 표시)
			if defeated:
				if not await _wait_log_step(session_id):
					return true
				_log(
					LocalizationManager.t("COMBAT_DETAIL_ENEMY_DEFEATED", {"target": target_enemy.display_name}),
					COLOR_VICTORY
				)
				battle_log_line.emit(
					LocalizationManager.t("COMBAT_LOG_DEFEAT", {"target": target_enemy.display_name}),
					COLOR_VICTORY
				)

			if get_alive_enemy_indices().is_empty():
				if not await _wait_log_step(session_id):
					return true
				_finish_victory(session_id)
				return true

		ActionType.SKILL:
			return await _execute_ally_skill(member_idx, ally, cmd, session_id)

		ActionType.SPELL:
			return await _execute_ally_spell(member_idx, ally, cmd, session_id)

		ActionType.ITEM:
			return await _execute_ally_item(member_idx, ally, cmd, session_id)

		ActionType.DEFEND:
			battle_log_cleared.emit()
			battle_log_line.emit(ally.display_name, COLOR_LOG_ACTOR)
			if not await _wait_log_step(session_id):
				return true
			battle_log_line.emit(action_label, COLOR_ALLY_ACTION)
			if not await _wait_log_step(session_id):
				return true
			battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_DEFEND_STANCE"), COLOR_ALLY_ACTION)
			_log(LocalizationManager.t("COMBAT_DETAIL_DEFEND", {"actor": ally.display_name}), COLOR_ALLY_ACTION)

		ActionType.FLEE:
			battle_log_cleared.emit()
			battle_log_line.emit(ally.display_name, COLOR_LOG_ACTOR)
			if not await _wait_log_step(session_id):
				return true
			battle_log_line.emit(action_label, COLOR_ALLY_ACTION)
			if not await _wait_log_step(session_id):
				return true

			if randf() < flee_chance:
				battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_FLEE_SUCCESS"), COLOR_FLEE)
				_log(LocalizationManager.t("COMBAT_DETAIL_FLEE_SUCCESS", {"actor": ally.display_name}), COLOR_FLEE)
				if not await _wait_log_step(session_id):
					return true
				_finish_flee(session_id)
				return true
			else:
				battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_FLEE_FAIL"), COLOR_ALLY_ACTION)
				_log(LocalizationManager.t("COMBAT_DETAIL_FLEE_FAIL", {"actor": ally.display_name}), COLOR_ALLY_ACTION)

		ActionType.HIDE:
			battle_log_cleared.emit()
			battle_log_line.emit(ally.display_name, COLOR_LOG_ACTOR)
			if not await _wait_log_step(session_id):
				return true
			var hide_ok: bool = randf() < 0.75
			if hide_ok:
				_hidden_members[member_idx] = true
				var msg_ok: String = LocalizationManager.t("COMBAT_LOG_HIDE_OK", {"actor": ally.display_name})
				battle_log_line.emit(msg_ok, COLOR_ALLY_ACTION)
				_log(msg_ok, COLOR_ALLY_ACTION)
			else:
				var msg_fail: String = LocalizationManager.t("COMBAT_LOG_HIDE_FAIL", {"actor": ally.display_name})
				battle_log_line.emit(msg_fail, COLOR_ALLY_ACTION)
				_log(msg_fail, COLOR_ALLY_ACTION)

		ActionType.AMBUSH:
			var amb_target_idx: int = int(cmd.get("target_index", -1))
			if amb_target_idx < 0 or amb_target_idx >= enemies.size() or not enemies[amb_target_idx].is_alive():
				var rem_e: Array[int] = get_alive_enemy_indices()
				if rem_e.is_empty():
					_finish_victory(session_id)
					return true
				amb_target_idx = rem_e[0]
			var amb_enemy: EnemyInstance = enemies[amb_target_idx]
			var was_hid: bool = is_member_hidden(member_idx)
			_hidden_members.erase(member_idx)

			var amb_actor_u: CombatUnit = get_combat_unit_for_slot(member_idx)
			var amb_target_u: CombatUnit = (
				combat_engine.enemy_units[amb_target_idx]
				if amb_target_idx < combat_engine.enemy_units.size()
				else null
			)
			var amb_hits: int = 1
			var amb_raw: int = int(round(float(ally.atk) * (DamageCalculator.AMBUSH_DAMAGE_MULT if was_hid else 1.0)))
			var amb_db: DataDB = game_state.data_db if game_state != null else combat_engine.data_db
			var amb_audio: Dictionary = AudioConfig.resolve_character_attack_audio(ally, amb_db)
			_play_sfx_safe(String(amb_audio.get("cast_sfx_id", "")))
			if amb_actor_u != null and amb_target_u != null:
				amb_actor_u.is_hidden = was_hid
				amb_actor_u.hp = clampi(ally.chp, 0, amb_actor_u.mhp)
				amb_target_u.hp = clampi(amb_enemy.chp, 0, amb_target_u.mhp)
				var amb_res: Dictionary = combat_engine.damage_calc.resolve_physical_hits(
					amb_actor_u,
					amb_target_u,
					amb_actor_u.get_effective_hits(),
					0,
					amb_actor_u.base_dmg_min,
					amb_actor_u.base_dmg_max,
					combat_engine.rng
				)
				amb_actor_u.is_hidden = false
				amb_hits = int(amb_res.get("hits_landed", 0))
				amb_raw = int(amb_res.get("total_damage", 0))

			var amb_dmg: int = 0
			var amb_def: bool = false
			if amb_hits > 0 and amb_raw > 0:
				amb_dmg = amb_enemy.take_damage(amb_raw)
				if amb_target_u != null:
					amb_target_u.hp = amb_enemy.chp
				amb_def = not amb_enemy.is_alive()
				enemy_damaged.emit(amb_target_idx, amb_dmg, amb_def)
			if AudioConfig.should_play_hit_sfx(amb_hits, false, false):
				_play_sfx_safe(String(amb_audio.get("hit_sfx_id", "")))
				_emit_basic_attack_vfx(false, [amb_target_idx])

			var amb_log_line: String = format_attack_log(ally.display_name, action_label, amb_hits, amb_dmg)
			battle_log_cleared.emit()
			battle_log_line.emit(amb_log_line, COLOR_LOG_DAMAGE if amb_hits > 0 else COLOR_ALLY_ACTION)
			_log(amb_log_line, COLOR_ALLY_ACTION)
			combat_state_changed.emit()
			if amb_def:
				if not await _wait_log_step(session_id):
					return true
				battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_DEFEAT", {"target": amb_enemy.display_name}), COLOR_VICTORY)
			if get_alive_enemy_indices().is_empty():
				if not await _wait_log_step(session_id):
					return true
				_finish_victory(session_id)
				return true

		ActionType.DISARM, ActionType.STEAL:
			var st_target_idx: int = int(cmd.get("target_index", -1))
			if st_target_idx < 0 or st_target_idx >= enemies.size() or not enemies[st_target_idx].is_alive():
				var rem_s: Array[int] = get_alive_enemy_indices()
				if rem_s.is_empty():
					return false
				st_target_idx = rem_s[0]
			var st_enemy_inst: EnemyInstance = enemies[st_target_idx]
			var thief_u: CombatUnit = combat_engine.get_unit_by_id(ally.id if not ally.id.is_empty() else ("ally_%d" % member_idx))
			var tgt_u: CombatUnit = combat_engine.enemy_units[st_target_idx] if st_target_idx < combat_engine.enemy_units.size() else null
			battle_log_cleared.emit()
			battle_log_line.emit(ally.display_name, COLOR_LOG_ACTOR)
			if not await _wait_log_step(session_id):
				return true
			if tgt_u != null and not tgt_u.equipment_unlocked:
				var d_res: Dictionary = combat_engine.steal_sys.attempt_disarm(thief_u, tgt_u, combat_engine.rng)
				var d_key: String = "COMBAT_LOG_DISARM_OK" if bool(d_res.get("success", false)) else "COMBAT_LOG_DISARM_FAIL"
				var d_msg: String = LocalizationManager.t(d_key, {"target": st_enemy_inst.display_name})
				battle_log_line.emit(d_msg, COLOR_ALLY_ACTION)
				_log(d_msg, COLOR_ALLY_ACTION)
			elif tgt_u != null:
				var s_res: Dictionary = combat_engine.steal_sys.attempt_steal(thief_u, tgt_u, party_manager.party_inventory, combat_engine.rng)
				if bool(s_res.get("success", false)):
					var s_msg: String = LocalizationManager.t("COMBAT_LOG_STEAL_OK", {
						"target": st_enemy_inst.display_name,
						"item": String(s_res.get("item_id", "")),
					})
					battle_log_line.emit(s_msg, COLOR_VICTORY)
					_log(s_msg, COLOR_VICTORY)
				else:
					var sf_msg: String = LocalizationManager.t("COMBAT_LOG_STEAL_FAIL", {"target": st_enemy_inst.display_name})
					battle_log_line.emit(sf_msg, COLOR_ALLY_ACTION)
					_log(sf_msg, COLOR_ALLY_ACTION)

	return false


func _execute_ally_skill(member_idx: int, ally: CharacterData, cmd: Dictionary, session_id: int) -> bool:
	var data_skill_id: String = String(cmd.get("data_skill_id", ""))
	if data_skill_id.is_empty():
		return false
	return await _execute_ally_data_skill(member_idx, ally, data_skill_id, cmd, session_id)


func _execute_ally_data_skill(
	member_idx: int,
	ally: CharacterData,
	data_skill_id: String,
	cmd: Dictionary,
	session_id: int
) -> bool:
	var actor_u: CombatUnit = get_combat_unit_for_slot(member_idx)
	var db_ref: DataDB = game_state.data_db if game_state != null else combat_engine.data_db
	if actor_u == null or db_ref == null or not db_ref.is_loaded():
		return false

	var sk_def: Dictionary = db_ref.get_skill(data_skill_id)
	if sk_def.is_empty():
		return false

	var skill_name: String = LocalizationManager.t(String(sk_def.get("name_key", data_skill_id)))

	# CombatUnit 현재 HP 동기화
	actor_u.hp = clampi(ally.chp, 0, actor_u.mhp)
	for e_i: int in range(mini(enemies.size(), combat_engine.enemy_units.size())):
		combat_engine.enemy_units[e_i].hp = enemies[e_i].chp

	var scope: String = String(sk_def.get("target_scope", "self"))
	var target_idx: int = int(cmd.get("target_index", -1))
	var preferred_tid: String = ""
	if scope in ["enemy_single", "enemy_group"]:
		if target_idx < 0 or target_idx >= enemies.size() or not enemies[target_idx].is_alive():
			var alive_e: Array[int] = get_alive_enemy_indices()
			if alive_e.is_empty():
				_finish_victory(session_id)
				return true
			target_idx = alive_e[0]
		if target_idx < combat_engine.enemy_units.size():
			preferred_tid = combat_engine.enemy_units[target_idx].unit_id
	elif scope == "ally_single":
		var t_ally_u: CombatUnit = get_combat_unit_for_slot(target_idx)
		if t_ally_u != null:
			preferred_tid = t_ally_u.unit_id

	var res: Dictionary = combat_engine.execute_active_skill_for_unit(actor_u, data_skill_id, preferred_tid)
	if not bool(res.get("success", false)):
		battle_log_cleared.emit()
		battle_log_line.emit(ally.display_name, COLOR_LOG_ACTOR)
		if not await _wait_log_step(session_id):
			return true
		battle_log_line.emit(skill_name, COLOR_ALLY_ACTION)
		if not await _wait_log_step(session_id):
			return true
		if String(res.get("reason", "")) == "cost_unmet":
			var fail_msg: String = LocalizationManager.t("COMBAT_LOG_SKILL_COST_FAIL", {"actor": ally.display_name, "skill": skill_name})
			battle_log_line.emit(fail_msg, COLOR_DEFEAT)
			_log(fail_msg, COLOR_ALLY_ACTION)
		return false

	# 비용 차감(HP/Lv 등) 결과 파티원 반영
	ally.chp = clampi(actor_u.hp, 0, ally.mhp)
	party_manager.party_updated.emit()

	var sk_sfx: Dictionary = AudioConfig.resolve_skill_sfx(sk_def)
	_play_sfx_safe(String(sk_sfx.get("cast_sfx_id", "")))

	var dmg_total: int = int(res.get("damage", 0))
	if scope in ["enemy_single", "enemy_group", "enemy_all"] and target_idx >= 0 and target_idx < enemies.size():
		var target_enemy: EnemyInstance = enemies[target_idx]
		var is_phys_skill: bool = res.has("hits_landed") or res.has("attack_results")
		var sk_hits: int = int(res.get("hits_landed", 1 if dmg_total > 0 else 0))
		var applied_dmg: int = 0
		var defeated: bool = false
		if dmg_total > 0:
			applied_dmg = target_enemy.take_damage(dmg_total)
			defeated = not target_enemy.is_alive()
			enemy_damaged.emit(target_idx, applied_dmg, defeated)
		var sk_play_hit: bool = (
			AudioConfig.should_play_hit_sfx(sk_hits, false, false)
			if is_phys_skill
			else AudioConfig.should_play_hit_sfx(0, false, applied_dmg > 0)
		)
		if sk_play_hit:
			_play_sfx_safe(String(sk_sfx.get("hit_sfx_id", "")))
		combat_state_changed.emit()

		battle_log_cleared.emit()
		if is_phys_skill:
			# SPEC-13.1: 물리/다단 스킬 공격 로그 통일 포맷
			var sk_atk_line: String = format_attack_log(ally.display_name, skill_name, sk_hits, applied_dmg)
			battle_log_line.emit(sk_atk_line, COLOR_LOG_DAMAGE if sk_hits > 0 else COLOR_ALLY_ACTION)
			_log(sk_atk_line, COLOR_ALLY_ACTION)
		else:
			battle_log_line.emit(ally.display_name, COLOR_LOG_ACTOR)
			if not await _wait_log_step(session_id):
				return true
			battle_log_line.emit(skill_name, COLOR_ALLY_ACTION)
			if not await _wait_log_step(session_id):
				return true
			battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_DAMAGE", {"damage": applied_dmg}), COLOR_LOG_DAMAGE)
			_log(
				LocalizationManager.t("COMBAT_DETAIL_ATTACK", {
					"actor": ally.display_name,
					"skill": skill_name,
					"target": target_enemy.display_name,
					"damage": applied_dmg,
				}),
				COLOR_ALLY_ACTION
			)
		if defeated:
			if not await _wait_log_step(session_id):
				return true
			battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_DEFEAT", {"target": target_enemy.display_name}), COLOR_VICTORY)
		if get_alive_enemy_indices().is_empty():
			if not await _wait_log_step(session_id):
				return true
			_finish_victory(session_id)
			return true
	elif int(res.get("heal", 0)) > 0:
		battle_log_cleared.emit()
		battle_log_line.emit(ally.display_name, COLOR_LOG_ACTOR)
		if not await _wait_log_step(session_id):
			return true
		battle_log_line.emit(skill_name, COLOR_ALLY_ACTION)
		if not await _wait_log_step(session_id):
			return true
		var h_amt: int = int(res["heal"])
		_play_sfx_safe(String(sk_sfx.get("hit_sfx_id", "")))
		ally_healed.emit(member_idx, h_amt)
		combat_state_changed.emit()
		battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_HEAL_TARGET", {"target": ally.display_name, "heal": h_amt}), COLOR_LOG_HEAL)
	elif not (res.get("barriers_granted", {}) as Dictionary).is_empty():
		battle_log_cleared.emit()
		battle_log_line.emit(ally.display_name, COLOR_LOG_ACTOR)
		if not await _wait_log_step(session_id):
			return true
		battle_log_line.emit(skill_name, COLOR_ALLY_ACTION)
		if not await _wait_log_step(session_id):
			return true
		_play_sfx_safe(String(sk_sfx.get("hit_sfx_id", "")))
		var b_map: Dictionary = res["barriers_granted"] as Dictionary
		for b_type_raw: Variant in b_map.keys():
			var b_msg: String = LocalizationManager.t("COMBAT_LOG_BARRIER_BLOCK", {"target": ally.display_name, "type": String(b_type_raw)})
			battle_log_line.emit(b_msg, COLOR_ALLY_ACTION)

	return false


func _execute_ally_spell(member_idx: int, ally: CharacterData, cmd: Dictionary, session_id: int) -> bool:
	var spell_id: String = String(cmd.get("spell_id", ""))
	var actor_u: CombatUnit = get_combat_unit_for_slot(member_idx)
	var db_ref: DataDB = game_state.data_db if game_state != null else combat_engine.data_db
	if spell_id.is_empty() or actor_u == null or db_ref == null or not db_ref.is_loaded():
		return false

	var sp_def: Dictionary = db_ref.get_spell(spell_id)
	if sp_def.is_empty():
		return false

	var spell_name: String = LocalizationManager.t(String(sp_def.get("name_key", spell_id)))
	battle_log_cleared.emit()
	battle_log_line.emit(ally.display_name, COLOR_LOG_ACTOR)
	if not await _wait_log_step(session_id):
		return true
	battle_log_line.emit(spell_name, COLOR_ALLY_ACTION)
	if not await _wait_log_step(session_id):
		return true

	# CombatUnit 현재 HP 동기화
	for s_i: int in range(PartyManager.MAX_PARTY_SIZE):
		var m_ch: CharacterData = party_manager.get_member_at(s_i)
		var m_u: CombatUnit = get_combat_unit_for_slot(s_i)
		if m_ch != null and m_u != null:
			m_u.hp = clampi(m_ch.chp, 0, m_u.mhp)
			if not m_ch.is_alive():
				m_u.status_effects[CombatUnit.DEAD_STATUS_KEY] = {"turns": 0}
			else:
				m_u.status_effects.erase(CombatUnit.DEAD_STATUS_KEY)
	for e_i: int in range(mini(enemies.size(), combat_engine.enemy_units.size())):
		combat_engine.enemy_units[e_i].hp = enemies[e_i].chp

	var scope: String = String(sp_def.get("target_scope", "self"))
	var eff_type: String = String(sp_def.get("effect_type", ""))
	var target_idx: int = int(cmd.get("target_index", -1))
	var preferred_tid: String = ""
	if scope in ["single_enemy", "enemy_group"]:
		if target_idx < 0 or target_idx >= enemies.size() or not enemies[target_idx].is_alive():
			var alive_e: Array[int] = get_alive_enemy_indices()
			if alive_e.is_empty():
				_finish_victory(session_id)
				return true
			target_idx = alive_e[0]
		if target_idx < combat_engine.enemy_units.size():
			preferred_tid = combat_engine.enemy_units[target_idx].unit_id
	elif scope == "single_ally":
		var t_ally_u: CombatUnit = get_combat_unit_for_slot(target_idx)
		if t_ally_u != null:
			preferred_tid = t_ally_u.unit_id

	var res: Dictionary = combat_engine.cast_combat_spell_for_unit(actor_u, spell_id, preferred_tid)
	if not bool(res.get("success", false)):
		var reason: String = String(res.get("reason", ""))
		if reason == "silenced":
			var sil_msg: String = LocalizationManager.t("COMBAT_LOG_SPELL_SILENCED", {"actor": ally.display_name})
			battle_log_line.emit(sil_msg, COLOR_DEFEAT)
			_log(sil_msg, COLOR_ALLY_ACTION)
		elif reason == "no_slot":
			var slot_msg: String = LocalizationManager.t("COMBAT_LOG_SPELL_NO_SLOT", {"actor": ally.display_name, "spell": spell_name})
			battle_log_line.emit(slot_msg, COLOR_DEFEAT)
			_log(slot_msg, COLOR_ALLY_ACTION)
		return false

	var sp_sfx: Dictionary = AudioConfig.resolve_spell_sfx(sp_def)
	var sp_vfx_id: String = String(sp_def.get("vfx_id", "")).strip_edges()
	_play_sfx_safe(String(sp_sfx.get("cast_sfx_id", "")))

	if bool(res.get("forgets_on_use", false)):
		var f_msg: String = LocalizationManager.t("COMBAT_LOG_SPELL_FORGOT", {"actor": ally.display_name, "spell": spell_name})
		battle_log_line.emit(f_msg, COLOR_COMBAT_HEADER)
		_log(f_msg, COLOR_COMBAT_HEADER)

	match eff_type:
		"element_damage":
			var target_results: Array = res.get("target_results", []) as Array
			var hit_enemy_indices: Array[int] = []
			for tr_raw: Variant in target_results:
				if not (tr_raw is Dictionary):
					continue
				var tr: Dictionary = tr_raw as Dictionary
				var tid: String = String(tr.get("target_id", ""))
				var e_slot: int = _find_enemy_index_by_unit_id(tid)
				if e_slot < 0:
					continue
				var e_inst: EnemyInstance = enemies[e_slot]
				var d_val: int = int(tr.get("damage", 0))
				if bool(tr.get("absorbed", false)) and d_val < 0:
					e_inst.chp = mini(e_inst.mhp, e_inst.chp + (-d_val))
					battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_ABSORB", {"heal": -d_val}), COLOR_LOG_HEAL)
				elif bool(tr.get("immune", false)):
					battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_IMMUNE"), COLOR_ALLY_ACTION)
				elif d_val > 0:
					var applied: int = e_inst.take_damage(d_val)
					var defeated: bool = not e_inst.is_alive()
					hit_enemy_indices.append(e_slot)
					enemy_damaged.emit(e_slot, applied, defeated)
					battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_DAMAGE", {"damage": applied}), COLOR_LOG_DAMAGE)
					if defeated:
						battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_DEFEAT", {"target": e_inst.display_name}), COLOR_VICTORY)
			if AudioConfig.should_play_multi_target_hit_sfx(target_results):
				_play_sfx_safe(String(sp_sfx.get("hit_sfx_id", "")))
				_emit_spell_vfx(sp_vfx_id, false, hit_enemy_indices)
			combat_state_changed.emit()
			if get_alive_enemy_indices().is_empty():
				if not await _wait_log_step(session_id):
					return true
				_finish_victory(session_id)
				return true

		"hp_heal", "revive":
			for s_i: int in range(PartyManager.MAX_PARTY_SIZE):
				var m_ch: CharacterData = party_manager.get_member_at(s_i)
				var m_u: CombatUnit = get_combat_unit_for_slot(s_i)
				if m_ch != null and m_u != null:
					m_u.sync_to_character()
			party_manager.party_updated.emit()
			var h_amt: int = int(res.get("heal", 0))
			if AudioConfig.should_play_hit_sfx(0, false, h_amt > 0 or eff_type == "revive"):
				_play_sfx_safe(String(sp_sfx.get("hit_sfx_id", "")))
				_emit_spell_vfx(sp_vfx_id, true, _resolve_ally_vfx_indices(scope, member_idx, target_idx))
			if eff_type == "revive":
				var rev_ch: CharacterData = party_manager.get_member_at(target_idx)
				var rev_name: String = rev_ch.display_name if rev_ch != null else ally.display_name
				battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_REVIVE", {"target": rev_name, "hp": h_amt}), COLOR_LOG_HEAL)
			elif h_amt > 0:
				if target_idx >= 0:
					ally_healed.emit(target_idx, h_amt)
				battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_HEAL_ALL" if scope == "all_allies" else "COMBAT_LOG_HEAL_TARGET", {"target": ally.display_name, "heal": h_amt}), COLOR_LOG_HEAL)
			combat_state_changed.emit()

		"guaranteed_flee":
			if bool(res.get("fled", false)):
				_emit_spell_vfx(sp_vfx_id, true, _resolve_ally_vfx_indices(scope, member_idx, target_idx))
				battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_FLEE_SUCCESS"), COLOR_FLEE)
				if not await _wait_log_step(session_id):
					return true
				_finish_flee(session_id)
				return true

		_:
			var sp_extra_tr: Array = res.get("target_results", []) as Array
			if not sp_vfx_id.is_empty():
				if scope in ["single_enemy", "all_enemies", "enemy_group"]:
					if AudioConfig.should_play_multi_target_hit_sfx(sp_extra_tr):
						var eff_e_indices: Array[int] = []
						for tr_raw: Variant in sp_extra_tr:
							if tr_raw is Dictionary:
								var tr_d: Dictionary = tr_raw as Dictionary
								if AudioConfig.should_play_multi_target_hit_sfx([tr_d]):
									var es: int = _find_enemy_index_by_unit_id(String(tr_d.get("target_id", "")))
									if es >= 0:
										eff_e_indices.append(es)
						_emit_spell_vfx(sp_vfx_id, false, eff_e_indices)
				else:
					_emit_spell_vfx(sp_vfx_id, true, _resolve_ally_vfx_indices(scope, member_idx, target_idx))
			party_manager.party_updated.emit()
			combat_state_changed.emit()

	return false


func _execute_ally_item(member_idx: int, ally: CharacterData, cmd: Dictionary, session_id: int) -> bool:
	var actor_u: CombatUnit = get_combat_unit_for_slot(member_idx)
	var db_ref: DataDB = game_state.data_db if game_state != null else combat_engine.data_db
	if actor_u == null or db_ref == null or not db_ref.is_loaded():
		return false

	var item_slot_key: String = String(cmd.get("item_slot_key", ""))
	var item_instance_id: String = String(cmd.get("item_instance_id", ""))
	var inst: Dictionary = {}
	if not item_slot_key.is_empty():
		inst = ally.get_equipped_instance(item_slot_key)
	elif not item_instance_id.is_empty() and party_manager != null:
		inst = party_manager.party_inventory.get_instance(item_instance_id)
	if inst.is_empty():
		return false

	var item_id: String = String(inst.get("item_id", ""))
	if not db_ref.has_item(item_id):
		return false
	var item_def: Dictionary = db_ref.get_item(item_id)
	var sp_id: String = String(item_def.get("use_spell_id", ""))
	var sp_def: Dictionary = db_ref.get_spell(sp_id) if not sp_id.is_empty() else {}
	if sp_def.is_empty():
		return false

	var id_svc: IdentifyService = IdentifyService.new()
	var item_name: String = LocalizationManager.t(id_svc.get_display_name_key(inst, db_ref))
	battle_log_cleared.emit()
	battle_log_line.emit(ally.display_name, COLOR_LOG_ACTOR)
	if not await _wait_log_step(session_id):
		return true
	battle_log_line.emit(item_name, COLOR_ALLY_ACTION)
	if not await _wait_log_step(session_id):
		return true

	for s_i: int in range(PartyManager.MAX_PARTY_SIZE):
		var m_ch: CharacterData = party_manager.get_member_at(s_i)
		var m_u: CombatUnit = get_combat_unit_for_slot(s_i)
		if m_ch != null and m_u != null:
			m_u.hp = clampi(m_ch.chp, 0, m_u.mhp)
			if not m_ch.is_alive():
				m_u.status_effects[CombatUnit.DEAD_STATUS_KEY] = {"turns": 0}
			else:
				m_u.status_effects.erase(CombatUnit.DEAD_STATUS_KEY)
	for e_i: int in range(mini(enemies.size(), combat_engine.enemy_units.size())):
		combat_engine.enemy_units[e_i].hp = enemies[e_i].chp

	var scope: String = String(sp_def.get("target_scope", "self"))
	var eff_type: String = String(sp_def.get("effect_type", ""))
	var target_idx: int = int(cmd.get("target_index", -1))
	var preferred_tid: String = ""
	if scope in ["single_enemy", "enemy_group"]:
		if target_idx < 0 or target_idx >= enemies.size() or not enemies[target_idx].is_alive():
			var alive_e: Array[int] = get_alive_enemy_indices()
			if alive_e.is_empty():
				_finish_victory(session_id)
				return true
			target_idx = alive_e[0]
		if target_idx < combat_engine.enemy_units.size():
			preferred_tid = combat_engine.enemy_units[target_idx].unit_id
	elif scope == "single_ally":
		var t_ally_u: CombatUnit = get_combat_unit_for_slot(target_idx)
		if t_ally_u != null:
			preferred_tid = t_ally_u.unit_id

	var res: Dictionary = combat_engine.use_combat_item_for_unit(actor_u, inst, preferred_tid, item_slot_key)
	if not bool(res.get("success", false)):
		return false

	var item_sp_sfx: Dictionary = AudioConfig.resolve_spell_sfx(sp_def)
	var item_vfx_id: String = String(sp_def.get("vfx_id", "")).strip_edges()
	_play_sfx_safe(String(item_sp_sfx.get("cast_sfx_id", "")))

	if bool(res.get("item_broken", false)):
		var brk_msg: String = LocalizationManager.t("COMBAT_LOG_ITEM_BROKEN", {"item": item_name})
		battle_log_line.emit(brk_msg, COLOR_DEFEAT)
		_log(brk_msg, COLOR_DEFEAT)

	match eff_type:
		"element_damage":
			var target_results: Array = res.get("target_results", []) as Array
			var item_hit_enemies: Array[int] = []
			for tr_raw: Variant in target_results:
				if not (tr_raw is Dictionary):
					continue
				var tr: Dictionary = tr_raw as Dictionary
				var e_slot: int = _find_enemy_index_by_unit_id(String(tr.get("target_id", "")))
				if e_slot < 0:
					continue
				var e_inst: EnemyInstance = enemies[e_slot]
				var d_val: int = int(tr.get("damage", 0))
				if bool(tr.get("absorbed", false)) and d_val < 0:
					e_inst.chp = mini(e_inst.mhp, e_inst.chp + (-d_val))
					battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_ABSORB", {"heal": -d_val}), COLOR_LOG_HEAL)
				elif bool(tr.get("immune", false)):
					battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_IMMUNE"), COLOR_ALLY_ACTION)
				elif d_val > 0:
					var applied: int = e_inst.take_damage(d_val)
					var defeated: bool = not e_inst.is_alive()
					item_hit_enemies.append(e_slot)
					enemy_damaged.emit(e_slot, applied, defeated)
					battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_DAMAGE", {"damage": applied}), COLOR_LOG_DAMAGE)
					if defeated:
						battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_DEFEAT", {"target": e_inst.display_name}), COLOR_VICTORY)
			if AudioConfig.should_play_multi_target_hit_sfx(target_results):
				_play_sfx_safe(String(item_sp_sfx.get("hit_sfx_id", "")))
				_emit_spell_vfx(item_vfx_id, false, item_hit_enemies)
			party_manager.party_updated.emit()
			combat_state_changed.emit()
			if get_alive_enemy_indices().is_empty():
				if not await _wait_log_step(session_id):
					return true
				_finish_victory(session_id)
				return true
		"hp_heal", "revive":
			for s_i: int in range(PartyManager.MAX_PARTY_SIZE):
				var m_ch: CharacterData = party_manager.get_member_at(s_i)
				var m_u: CombatUnit = get_combat_unit_for_slot(s_i)
				if m_ch != null and m_u != null:
					m_u.sync_to_character()
			party_manager.party_updated.emit()
			var h_amt: int = int(res.get("heal", 0))
			if AudioConfig.should_play_hit_sfx(0, false, h_amt > 0 or eff_type == "revive"):
				_play_sfx_safe(String(item_sp_sfx.get("hit_sfx_id", "")))
				_emit_spell_vfx(item_vfx_id, true, _resolve_ally_vfx_indices(scope, member_idx, target_idx))
			if h_amt > 0:
				if target_idx >= 0:
					ally_healed.emit(target_idx, h_amt)
				var tgt_ch: CharacterData = party_manager.get_member_at(target_idx)
				var tgt_name: String = tgt_ch.display_name if tgt_ch != null else ally.display_name
				battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_HEAL_TARGET", {"target": tgt_name, "heal": h_amt}), COLOR_LOG_HEAL)
			combat_state_changed.emit()
		_:
			var extra_tr: Array = res.get("target_results", []) as Array
			if (not extra_tr.is_empty() and AudioConfig.should_play_multi_target_hit_sfx(extra_tr)) or extra_tr.is_empty():
				_play_sfx_safe(String(item_sp_sfx.get("hit_sfx_id", "")))
				if not item_vfx_id.is_empty():
					if scope in ["single_enemy", "all_enemies", "enemy_group"]:
						var eff_e_idx: Array[int] = []
						for tr_raw: Variant in extra_tr:
							if tr_raw is Dictionary:
								var tr_d: Dictionary = tr_raw as Dictionary
								if AudioConfig.should_play_multi_target_hit_sfx([tr_d]):
									var es: int = _find_enemy_index_by_unit_id(String(tr_d.get("target_id", "")))
									if es >= 0:
										eff_e_idx.append(es)
						_emit_spell_vfx(item_vfx_id, false, eff_e_idx)
					else:
						_emit_spell_vfx(item_vfx_id, true, _resolve_ally_vfx_indices(scope, member_idx, target_idx))
			party_manager.party_updated.emit()
			combat_state_changed.emit()

	return false


func _find_enemy_index_by_unit_id(uid: String) -> int:
	for i: int in range(mini(enemies.size(), combat_engine.enemy_units.size())):
		if combat_engine.enemy_units[i].unit_id == uid:
			return i
	return -1


func _execute_enemy_turn(enemy_idx: int, planned_ally_idx: int, session_id: int) -> bool:
	if enemy_idx < 0 or enemy_idx >= enemies.size():
		return false

	var enemy: EnemyInstance = enemies[enemy_idx]
	if not enemy.is_alive():
		return false

	var target_idx: int = planned_ally_idx
	var planned_ally: CharacterData = party_manager.get_member_at(target_idx)
	if planned_ally == null or not planned_ally.is_alive():
		var alive_allies: Array[int] = party_manager.get_alive_indices()
		if alive_allies.is_empty():
			_finish_defeat(session_id)
			return true
		target_idx = alive_allies[randi() % alive_allies.size()]

	var target_ally: CharacterData = party_manager.get_member_at(target_idx)
	if target_ally == null:
		return false

	# SPEC-13.1: 적 물리 공격도 DamageCalculator.resolve_physical_hits() 기반 통일 HIT 로그 출력
	var is_defending: bool = _defending_members.has(target_idx)
	var enemy_u: CombatUnit = (
		combat_engine.enemy_units[enemy_idx]
		if enemy_idx < combat_engine.enemy_units.size()
		else null
	)
	var target_u: CombatUnit = get_combat_unit_for_slot(target_idx)

	var hits_landed: int = 1
	var raw_dmg: int = maxi(1, int(enemy.atk / 2)) if is_defending else enemy.atk
	var e_db_ref: DataDB = game_state.data_db if game_state != null else combat_engine.data_db
	var mon_def_audio: Dictionary = enemy_u.monster_def if enemy_u != null else {}
	var mon_audio: Dictionary = AudioConfig.resolve_monster_attack_audio(mon_def_audio, e_db_ref)
	_play_sfx_safe(String(mon_audio.get("cast_sfx_id", "")))
	if enemy_u != null and target_u != null:
		enemy_u.hp = clampi(enemy.chp, 0, enemy_u.mhp)
		target_u.hp = clampi(target_ally.chp, 0, target_u.mhp)
		target_u.is_guarding = is_defending
		var e_hit_res: Dictionary = combat_engine.damage_calc.resolve_physical_hits(
			enemy_u,
			target_u,
			enemy_u.get_effective_hits(),
			0,
			enemy_u.base_dmg_min,
			enemy_u.base_dmg_max,
			combat_engine.rng
		)
		target_u.is_guarding = false
		hits_landed = int(e_hit_res.get("hits_landed", 0))
		raw_dmg = int(e_hit_res.get("total_damage", 0))

	var dmg: int = 0
	var defeated: bool = false
	if hits_landed > 0 and raw_dmg > 0:
		dmg = target_ally.take_damage(raw_dmg)
		if target_u != null:
			target_u.hp = target_ally.chp
		defeated = not target_ally.is_alive()
		party_manager.party_updated.emit()
		ally_damaged.emit(target_idx, dmg, defeated)
	if AudioConfig.should_play_hit_sfx(hits_landed, false, false):
		_play_sfx_safe(String(mon_audio.get("hit_sfx_id", "")))
		_emit_basic_attack_vfx(true, [target_idx])

	var enemy_atk_line: String = format_attack_log(
		enemy.display_name,
		LocalizationManager.t("UI_CMD_ATTACK"),
		hits_landed,
		dmg
	)
	battle_log_cleared.emit()
	battle_log_line.emit(enemy_atk_line, COLOR_ENEMY_ACTION if hits_landed > 0 else COLOR_ALLY_ACTION)
	_log(enemy_atk_line, COLOR_ENEMY_ACTION)
	combat_state_changed.emit()

	# 사망 알림 (대상 사망 시에만 표시)
	if defeated:
		if not await _wait_log_step(session_id):
			return true
		_log(
			LocalizationManager.t("COMBAT_DETAIL_ALLY_DEFEATED", {"target": target_ally.display_name}),
			COLOR_DEFEAT
		)
		battle_log_line.emit(
			LocalizationManager.t("COMBAT_LOG_DEFEAT", {"target": target_ally.display_name}),
			COLOR_DEFEAT
		)

	if party_manager.is_wiped_out():
		if not await _wait_log_step(session_id):
			return true
		_finish_defeat(session_id)
		return true

	return false


func _finish_victory(session_id: int) -> void:
	phase = Phase.ENDING
	_defending_members.clear()
	combat_state_changed.emit()

	var total_exp: int = 0
	var total_gold: int = 0
	for enemy: EnemyInstance in enemies:
		total_exp += enemy.exp_reward
		total_gold += enemy.gold_reward

	var per_member: int = party_manager.grant_exp_to_alive(total_exp)
	party_manager.add_gold(total_gold)
	_log(
		LocalizationManager.t("COMBAT_DETAIL_VICTORY", {
			"per_member": per_member,
			"gold": total_gold,
			"exp": total_exp,
		}),
		COLOR_VICTORY
	)

	battle_log_cleared.emit()
	battle_log_line.emit(
		LocalizationManager.t("COMBAT_LOG_VICTORY_SHORT", {"exp": total_exp, "gold": total_gold}),
		COLOR_VICTORY
	)

	if action_delay > 0.0:
		await get_tree().create_timer(maxf(action_delay * 1.6, 0.75)).timeout
		if not is_inside_tree() or _combat_session_id != session_id:
			return

	await _complete_combat_exit("victory", GameState.Mode.EXPLORE)


func _finish_flee(session_id: int) -> void:
	phase = Phase.ENDING
	_defending_members.clear()
	combat_state_changed.emit()

	battle_log_cleared.emit()
	battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_FLEE_DONE"), COLOR_FLEE)

	if action_delay > 0.0:
		await get_tree().create_timer(action_delay).timeout
		if not is_inside_tree() or _combat_session_id != session_id:
			return

	await _complete_combat_exit("flee", GameState.Mode.EXPLORE)


func _finish_defeat(session_id: int) -> void:
	phase = Phase.ENDING
	_defending_members.clear()
	combat_state_changed.emit()

	_log(LocalizationManager.t("COMBAT_DETAIL_WIPEOUT"), COLOR_DEFEAT)

	battle_log_cleared.emit()
	battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_WIPEOUT_SHORT"), COLOR_DEFEAT)

	if action_delay > 0.0:
		await get_tree().create_timer(maxf(action_delay * 1.6, 0.75)).timeout
		if not is_inside_tree() or _combat_session_id != session_id:
			return

	# C11: 전멸 시 필드 진입 직전 스냅샷 복원 훅 호출 (스냅샷 미존재 시 기존 마을 이송 폴백 유지)
	on_party_wiped()
	await _complete_combat_exit("defeat", GameState.Mode.TOWN)


func _complete_combat_exit(result: String, next_mode: GameState.Mode = GameState.Mode.EXPLORE) -> void:
	var transition_id: StringName = (
		&"dungeon_to_town" if next_mode == GameState.Mode.TOWN
		else &"combat_to_dungeon"
	)

	var do_exit: Callable = func() -> void:
		_combat_session_id += 1
		enemies.clear()
		_queued_commands.clear()
		_input_queue.clear()
		_input_cursor = 0
		phase = Phase.IDLE

		if game_state != null:
			game_state.set_mode(next_mode)

		combat_ended.emit(result)

	if screen_transition != null:
		await screen_transition.play(transition_id, do_exit)
	else:
		do_exit.call()


func _log(text: String, color: Color = Color.WHITE) -> void:
	if message_log != null:
		message_log.add_message(text, color)
