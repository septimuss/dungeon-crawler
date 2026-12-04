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
signal skill_vfx_requested(skill: SkillData, target_is_ally: bool, target_indices: Array[int])
signal combat_ended(result: String)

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
		_:
			return TranslationServer.translate("UI_CMD_ACTION_FALLBACK")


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
	skill_data: SkillData = null,
	data_skill_id: String = ""
) -> bool:
	if phase != Phase.INPUT_PHASE:
		return false

	var member_idx: int = get_current_input_member_index()
	if member_idx < 0:
		return false

	var resolved_target: int = target_index
	var resolved_data_skill_def: Dictionary = {}
	if action_type in [ActionType.ATTACK, ActionType.AMBUSH, ActionType.DISARM, ActionType.STEAL]:
		if resolved_target < 0 or resolved_target >= enemies.size() or not enemies[resolved_target].is_alive():
			var alive_enemies: Array[int] = get_alive_enemy_indices()
			if alive_enemies.is_empty():
				return false
			resolved_target = alive_enemies[0]
	elif action_type == ActionType.SKILL:
		if skill_data != null:
			match skill_data.target_type:
				SkillData.TargetType.ENEMY_SINGLE:
					if resolved_target < 0 or resolved_target >= enemies.size() or not enemies[resolved_target].is_alive():
						var alive_enemies: Array[int] = get_alive_enemy_indices()
						if alive_enemies.is_empty():
							return false
						resolved_target = alive_enemies[0]
				SkillData.TargetType.ALLY_SINGLE:
					var target_ally_check: CharacterData = party_manager.get_member_at(resolved_target)
					if target_ally_check == null or not target_ally_check.is_alive():
						var alive_allies: Array[int] = party_manager.get_alive_indices()
						if alive_allies.is_empty():
							return false
						resolved_target = alive_allies[0]
				_:
					resolved_target = -1
		elif not data_skill_id.is_empty():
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

	var resolved_action_name: String = action_name
	if resolved_action_name.is_empty():
		if action_type == ActionType.SKILL and skill_data != null and not skill_data.display_name.is_empty():
			resolved_action_name = LocalizationManager.t(skill_data.display_name)
		elif action_type == ActionType.SKILL and not resolved_data_skill_def.is_empty():
			resolved_action_name = LocalizationManager.t(String(resolved_data_skill_def.get("name_key", data_skill_id)))
		else:
			resolved_action_name = get_default_action_name(action_type)

	_queued_commands[member_idx] = {
		"type": action_type,
		"target_index": resolved_target,
		"action_name": resolved_action_name,
		"skill": skill_data,
		"data_skill_id": data_skill_id,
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
			"skill": skill_data,
			"skill_id": data_skill_id,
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
			var sk: SkillData = rec.get("skill", null) as SkillData
			var data_sk_id: String = String(rec.get("skill_id", ""))
			if not submit_command(a_type, t_idx, a_name, sk, data_sk_id):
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

			# 1. 행동자 이름
			battle_log_cleared.emit()
			battle_log_line.emit(ally.display_name, COLOR_LOG_ACTOR)
			if not await _wait_log_step(session_id):
				return true

			# 2. 사용 행동/무기/마법명
			battle_log_line.emit(action_label, COLOR_ALLY_ACTION)
			if not await _wait_log_step(session_id):
				return true

			# 3. 데미지 결과 적용 및 표시
			var dmg: int = target_enemy.take_damage(ally.atk)
			var defeated: bool = not target_enemy.is_alive()

			_log(
				LocalizationManager.t("COMBAT_DETAIL_ATTACK", {
					"actor": ally.display_name,
					"skill": action_label,
					"target": target_enemy.display_name,
					"damage": dmg,
				}),
				COLOR_ALLY_ACTION
			)
			enemy_damaged.emit(target_idx, dmg, defeated)
			combat_state_changed.emit()
			battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_DAMAGE", {"damage": dmg}), COLOR_LOG_DAMAGE)

			# 4. 사망 알림 (대상 사망 시에만 표시)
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
			battle_log_cleared.emit()
			battle_log_line.emit(ally.display_name, COLOR_LOG_ACTOR)
			if not await _wait_log_step(session_id):
				return true
			var amb_label: String = LocalizationManager.t("COMBAT_LOG_AMBUSH", {"actor": ally.display_name})
			battle_log_line.emit(amb_label, COLOR_ALLY_ACTION)
			if not await _wait_log_step(session_id):
				return true
			var amb_raw: int = int(round(float(ally.atk) * (DamageCalculator.AMBUSH_DAMAGE_MULT if was_hid else 1.0)))
			var amb_dmg: int = amb_enemy.take_damage(maxi(1, amb_raw))
			var amb_def: bool = not amb_enemy.is_alive()
			enemy_damaged.emit(amb_target_idx, amb_dmg, amb_def)
			combat_state_changed.emit()
			battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_DAMAGE", {"damage": amb_dmg}), COLOR_LOG_DAMAGE)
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
	var skill: SkillData = cmd.get("skill", null) as SkillData
	if skill == null:
		var data_skill_id: String = String(cmd.get("data_skill_id", ""))
		if not data_skill_id.is_empty():
			return await _execute_ally_data_skill(member_idx, ally, data_skill_id, cmd, session_id)
		return false

	var raw_skill_name: String = (
		skill.display_name if not skill.display_name.is_empty()
		else String(cmd.get("action_name", "UI_CMD_SKILL"))
	)
	var skill_name: String = LocalizationManager.t(raw_skill_name)

	# 1. 행동자 이름
	battle_log_cleared.emit()
	battle_log_line.emit(ally.display_name, COLOR_LOG_ACTOR)
	if not await _wait_log_step(session_id):
		return true

	# 2. 스킬명
	battle_log_line.emit(skill_name, COLOR_ALLY_ACTION)
	if not await _wait_log_step(session_id):
		return true

	# 실행 시점 MP 확인
	if not ally.has_mp(skill.mp_cost):
		battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_MP_LACK"), COLOR_DEFEAT)
		_log(
			LocalizationManager.t("COMBAT_DETAIL_MP_LACK", {"actor": ally.display_name, "skill": skill_name}),
			COLOR_ALLY_ACTION
		)
		return false

	# MP 차감
	ally.spend_mp(skill.mp_cost)
	party_manager.party_updated.emit()

	match skill.effect_type:
		SkillData.EffectType.DAMAGE:
			if skill.target_type == SkillData.TargetType.ENEMY_ALL:
				var alive_enemies: Array[int] = get_alive_enemy_indices()
				if alive_enemies.is_empty():
					_finish_victory(session_id)
					return true

				skill_vfx_requested.emit(skill, false, alive_enemies)
				if not await _wait_vfx_impact(skill.vfx_duration, session_id):
					return true

				var defeated_names: PackedStringArray = PackedStringArray()
				for e_idx: int in alive_enemies:
					var enemy_inst: EnemyInstance = enemies[e_idx]
					var dmg: int = enemy_inst.take_damage(skill.power)
					var defeated: bool = not enemy_inst.is_alive()
					enemy_damaged.emit(e_idx, dmg, defeated)
					if defeated:
						defeated_names.append(enemy_inst.display_name)

				combat_state_changed.emit()
				battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_ALL_DAMAGE", {"damage": skill.power}), COLOR_LOG_DAMAGE)
				_log(
					LocalizationManager.t("COMBAT_DETAIL_ALL_DAMAGE", {
						"actor": ally.display_name,
						"skill": skill_name,
						"damage": skill.power,
					}),
					COLOR_ALLY_ACTION
				)

				if not defeated_names.is_empty():
					if not await _wait_log_step(session_id):
						return true
					var defeated_str: String = ", ".join(defeated_names)
					_log(
						LocalizationManager.t("COMBAT_DETAIL_ENEMY_DEFEATED", {"target": defeated_str}),
						COLOR_VICTORY
					)
					battle_log_line.emit(
						LocalizationManager.t("COMBAT_LOG_DEFEAT", {"target": defeated_str}),
						COLOR_VICTORY
					)

				if not await _wait_vfx_tail(skill.vfx_duration, session_id):
					return true

				if get_alive_enemy_indices().is_empty():
					_finish_victory(session_id)
					return true
			else:
				var target_idx: int = int(cmd.get("target_index", -1))
				if target_idx < 0 or target_idx >= enemies.size() or not enemies[target_idx].is_alive():
					var remaining: Array[int] = get_alive_enemy_indices()
					if remaining.is_empty():
						_finish_victory(session_id)
						return true
					target_idx = remaining[0]

				var single_targets: Array[int] = [target_idx]
				skill_vfx_requested.emit(skill, false, single_targets)
				if not await _wait_vfx_impact(skill.vfx_duration, session_id):
					return true

				var target_enemy: EnemyInstance = enemies[target_idx]
				var dmg: int = target_enemy.take_damage(skill.power)
				var defeated: bool = not target_enemy.is_alive()

				_log(
					LocalizationManager.t("COMBAT_DETAIL_ATTACK", {
						"actor": ally.display_name,
						"skill": skill_name,
						"target": target_enemy.display_name,
						"damage": dmg,
					}),
					COLOR_ALLY_ACTION
				)
				enemy_damaged.emit(target_idx, dmg, defeated)
				combat_state_changed.emit()
				battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_DAMAGE", {"damage": dmg}), COLOR_LOG_DAMAGE)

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

				if not await _wait_vfx_tail(skill.vfx_duration, session_id):
					return true

				if get_alive_enemy_indices().is_empty():
					_finish_victory(session_id)
					return true

		SkillData.EffectType.HEAL:
			if skill.target_type == SkillData.TargetType.ALLY_ALL:
				var alive_allies: Array[int] = party_manager.get_alive_indices()
				skill_vfx_requested.emit(skill, true, alive_allies)
				if not await _wait_vfx_impact(skill.vfx_duration, session_id):
					return true

				for a_idx: int in alive_allies:
					var heal_member: CharacterData = party_manager.get_member_at(a_idx)
					if heal_member != null:
						heal_member.heal_hp(skill.power)
						ally_healed.emit(a_idx, skill.power)

				party_manager.party_updated.emit()
				combat_state_changed.emit()
				battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_HEAL_ALL", {"heal": skill.power}), COLOR_LOG_HEAL)
				_log(
					LocalizationManager.t("COMBAT_DETAIL_HEAL_ALL", {
						"actor": ally.display_name,
						"skill": skill_name,
						"heal": skill.power,
					}),
					COLOR_VICTORY
				)

				if not await _wait_vfx_tail(skill.vfx_duration, session_id):
					return true
			else:
				var target_idx: int = int(cmd.get("target_index", -1))
				var single_check: CharacterData = party_manager.get_member_at(target_idx)
				if single_check == null or not single_check.is_alive():
					var alive_allies: Array[int] = party_manager.get_alive_indices()
					if alive_allies.is_empty():
						return false
					target_idx = alive_allies[0]

				var single_ally: Array[int] = [target_idx]
				skill_vfx_requested.emit(skill, true, single_ally)
				if not await _wait_vfx_impact(skill.vfx_duration, session_id):
					return true

				var target_ally: CharacterData = party_manager.get_member_at(target_idx)
				if target_ally == null:
					return false
				target_ally.heal_hp(skill.power)
				party_manager.party_updated.emit()
				ally_healed.emit(target_idx, skill.power)
				combat_state_changed.emit()
				battle_log_line.emit(
					LocalizationManager.t("COMBAT_LOG_HEAL_TARGET", {
						"target": target_ally.display_name,
						"heal": skill.power,
					}),
					COLOR_LOG_HEAL
				)
				_log(
					LocalizationManager.t("COMBAT_DETAIL_HEAL", {
						"actor": ally.display_name,
						"skill": skill_name,
						"target": target_ally.display_name,
						"heal": skill.power,
					}),
					COLOR_VICTORY
				)

				if not await _wait_vfx_tail(skill.vfx_duration, session_id):
					return true

	return false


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
	battle_log_cleared.emit()
	battle_log_line.emit(ally.display_name, COLOR_LOG_ACTOR)
	if not await _wait_log_step(session_id):
		return true
	battle_log_line.emit(skill_name, COLOR_ALLY_ACTION)
	if not await _wait_log_step(session_id):
		return true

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
		if String(res.get("reason", "")) == "cost_unmet":
			var fail_msg: String = LocalizationManager.t("COMBAT_LOG_SKILL_COST_FAIL", {"actor": ally.display_name, "skill": skill_name})
			battle_log_line.emit(fail_msg, COLOR_DEFEAT)
			_log(fail_msg, COLOR_ALLY_ACTION)
		return false

	# 비용 차감(HP/Lv 등) 결과 파티원 반영
	ally.chp = clampi(actor_u.hp, 0, ally.mhp)
	party_manager.party_updated.emit()

	var dmg_total: int = int(res.get("damage", 0))
	if scope in ["enemy_single", "enemy_group", "enemy_all"] and target_idx >= 0 and target_idx < enemies.size():
		var target_enemy: EnemyInstance = enemies[target_idx]
		var applied_dmg: int = target_enemy.take_damage(dmg_total)
		var defeated: bool = not target_enemy.is_alive()
		enemy_damaged.emit(target_idx, applied_dmg, defeated)
		combat_state_changed.emit()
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
		var h_amt: int = int(res["heal"])
		ally_healed.emit(member_idx, h_amt)
		combat_state_changed.emit()
		battle_log_line.emit(LocalizationManager.t("COMBAT_LOG_HEAL_TARGET", {"target": ally.display_name, "heal": h_amt}), COLOR_LOG_HEAL)
	elif not (res.get("barriers_granted", {}) as Dictionary).is_empty():
		var b_map: Dictionary = res["barriers_granted"] as Dictionary
		for b_type_raw: Variant in b_map.keys():
			var b_msg: String = LocalizationManager.t("COMBAT_LOG_BARRIER_BLOCK", {"target": ally.display_name, "type": String(b_type_raw)})
			battle_log_line.emit(b_msg, COLOR_ALLY_ACTION)

	return false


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

	# 1. 행동자 이름
	battle_log_cleared.emit()
	battle_log_line.emit(enemy.display_name, COLOR_ENEMY_ACTION)
	if not await _wait_log_step(session_id):
		return true

	# 2. 사용 행동명
	battle_log_line.emit(LocalizationManager.t("UI_CMD_ATTACK"), COLOR_ALLY_ACTION)
	if not await _wait_log_step(session_id):
		return true

	# 3. 데미지 적용 및 표시
	var is_defending: bool = _defending_members.has(target_idx)
	var raw_dmg: int = maxi(1, int(enemy.atk / 2)) if is_defending else enemy.atk
	var dmg: int = target_ally.take_damage(raw_dmg)
	var defeated: bool = not target_ally.is_alive()

	party_manager.party_updated.emit()

	var detail_key: String = "COMBAT_DETAIL_ENEMY_ATTACK_DEFEND" if is_defending else "COMBAT_DETAIL_ENEMY_ATTACK"
	var short_key: String = "COMBAT_LOG_DAMAGE_TARGET_DEFEND" if is_defending else "COMBAT_LOG_DAMAGE_TARGET"
	_log(
		LocalizationManager.t(detail_key, {
			"actor": enemy.display_name,
			"target": target_ally.display_name,
			"damage": dmg,
		}),
		COLOR_ENEMY_ACTION
	)
	ally_damaged.emit(target_idx, dmg, defeated)
	combat_state_changed.emit()
	battle_log_line.emit(
		LocalizationManager.t(short_key, {"target": target_ally.display_name, "damage": dmg}),
		COLOR_LOG_DAMAGE
	)

	# 4. 사망 알림 (대상 사망 시에만 표시)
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
