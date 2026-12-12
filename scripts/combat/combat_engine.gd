class_name CombatEngine
extends RefCounted

## UI 비의존 추상 전투 코어 엔진 (SPEC-10: C01~C12, 순수 RefCounted).
## - 라운드 일괄 커맨드 수집 -> PriorityTier 오름차순 -> AGI(+편차) 내림차순 정렬 실행 (C02)
## - 선제/기습(경계로 적 기습 차단) 및 숨기 -> 기습 루프 (C08)
## - 전투 한정 소환수 +1 슬롯(아이템/도주 제외, HP 0 시 unsummon, 전투 종료 자동 해제) (C09)
## - 2단계 훔치기(장비해제 -> 훔치기 -> PartyInventory 직행) (C10)
## - 일반/확정 도주 및 전멸 판정(소환수 제외) (C11)
## - 적 기습/행동 불가 턴 이후에도 직전 플레이어 커맨드 히스토리 보존 리피트 + 자동 공격 (C12)

signal combat_log_emitted(entry: Dictionary)
signal round_started(round_num: int)
signal unit_acted(action_result: Dictionary)
signal combat_ended(outcome: String) # "victory", "fled", "wiped"

enum PriorityTier {
	QUICK = 0,
	BARRIER = 1,
	NORMAL = 2,
	SLOW = 3,
}

enum AmbushState {
	NORMAL,
	ALLY_PREEMPTIVE,
	ENEMY_AMBUSH,
}

const MAX_ENEMY_GROUPS: int = 4
const SUMMON_SLOT_INDEX: int = PartyManager.MAX_PARTY_SIZE # +1 슬롯 (인덱스 6)
const ALLY_PREEMPTIVE_THRESHOLD: float = 0.15
const ENEMY_AMBUSH_THRESHOLD: float = 0.85

var damage_calc: DamageCalculator = DamageCalculator.new()
var status_sys: StatusSystem = StatusSystem.new()
var steal_sys: StealSystem = StealSystem.new()
var skill_engine: SkillModifierEngine = SkillModifierEngine.new()
var spell_sys: SpellSystem = SpellSystem.new()
var equip_sys: EquipmentSystem = EquipmentSystem.new()

var ally_units: Array[CombatUnit] = []
var summon_unit: CombatUnit = null
var enemy_units: Array[CombatUnit] = []
var enemy_groups: Array = [] # 최대 4개 그룹(Array[CombatUnit])

var data_db: DataDB = null
var party_inventory: PartyInventory = null
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var round_num: int = 0
var ambush_state: AmbushState = AmbushState.NORMAL
var is_active: bool = false
var outcome: String = ""

var _queued_commands: Dictionary = {}       # unit_id -> CommandDict
var _last_player_commands: Dictionary = {}  # unit_id -> CommandDict (적 기습/행동불가 턴 이후에도 보존)
var _round_extra_attacks: Dictionary = {}   # unit_id -> int (라운드당 연격 상한 MAX_EXTRA_ATTACKS 적용)


func start_combat(
	party_members: Array[CharacterData],
	p_enemy_groups: Array,
	p_data_db: DataDB,
	p_party_inventory: PartyInventory,
	party_alert_active: bool = false,
	p_rng: RandomNumberGenerator = null,
	force_ambush_roll: float = -1.0
) -> void:
	var slots: Array = [null, null, null, null, null, null]
	for i: int in range(mini(party_members.size(), PartyManager.MAX_PARTY_SIZE)):
		slots[i] = party_members[i]
	start_combat_from_slots(slots, p_enemy_groups, p_data_db, p_party_inventory, party_alert_active, p_rng, force_ambush_roll)


func start_combat_from_slots(
	party_slots: Array,
	p_enemy_groups: Array,
	p_data_db: DataDB,
	p_party_inventory: PartyInventory,
	party_alert_active: bool = false,
	p_rng: RandomNumberGenerator = null,
	force_ambush_roll: float = -1.0
) -> void:
	data_db = p_data_db
	party_inventory = p_party_inventory
	if p_rng != null:
		rng = p_rng
	else:
		rng = RandomNumberGenerator.new()
		rng.randomize()

	ally_units.clear()
	summon_unit = null
	enemy_units.clear()
	enemy_groups.clear()
	_queued_commands.clear()
	round_num = 0
	outcome = ""
	is_active = true

	# 1. 아군 파티원(고정 6슬롯) 래핑
	for slot_idx: int in range(mini(party_slots.size(), PartyManager.MAX_PARTY_SIZE)):
		var raw_ch: Variant = party_slots[slot_idx]
		if raw_ch is CharacterData:
			ally_units.append(CombatUnit.from_character(raw_ch as CharacterData, slot_idx, data_db))

	# 2. 적 그룹(최대 4열/그룹) 래핑
	var enemy_seq: int = 0
	var group_limit: int = mini(p_enemy_groups.size(), MAX_ENEMY_GROUPS)
	for g_idx: int in range(group_limit):
		var raw_group: Variant = p_enemy_groups[g_idx]
		var group_units: Array[CombatUnit] = []
		if raw_group is Array:
			for raw_entry: Variant in (raw_group as Array):
				var mon_def: Dictionary = _resolve_monster_def(raw_entry)
				var base_id: String = String(mon_def.get("id", "enemy"))
				var uid: String = "%s_%d" % [base_id, enemy_seq]
				var eu: CombatUnit = CombatUnit.from_monster_def(
					mon_def,
					uid,
					CombatUnit.Side.ENEMY,
					CombatUnit.UnitKind.ENEMY_MONSTER,
					enemy_seq,
					g_idx,
					rng
				)
				group_units.append(eu)
				enemy_units.append(eu)
				enemy_seq += 1
		enemy_groups.append(group_units)

	# 3. SPEC-11 스킬 수집 + on_stat_calc + on_battle_start 실행
	var initial_units: Array[CombatUnit] = []
	initial_units.append_array(ally_units)
	initial_units.append_array(enemy_units)
	for u: CombatUnit in initial_units:
		u.reset_battle_skill_state()
		skill_engine.sync_unit_skills(u, data_db)
		refresh_unit_stat_modifiers(u)
		apply_battle_start_modifiers(u)

	# 4. 선제/기습 판정 (C08: 경계 활성화 시 적 기습 원천 차단)
	var roll: float = force_ambush_roll if force_ambush_roll >= 0.0 else rng.randf()
	if roll < ALLY_PREEMPTIVE_THRESHOLD:
		ambush_state = AmbushState.ALLY_PREEMPTIVE
		_emit_log("ambush_ally", {"ambush_state": ambush_state})
	elif roll >= ENEMY_AMBUSH_THRESHOLD and not party_alert_active:
		ambush_state = AmbushState.ENEMY_AMBUSH
		_emit_log("ambush_enemy", {"ambush_state": ambush_state})
	else:
		ambush_state = AmbushState.NORMAL
		_emit_log("combat_start", {"ambush_state": ambush_state, "alert_blocked_ambush": party_alert_active and roll >= ENEMY_AMBUSH_THRESHOLD})


func clear_command_history() -> void:
	_last_player_commands.clear()


func has_last_player_commands() -> bool:
	return not _last_player_commands.is_empty()


func get_last_player_commands() -> Dictionary:
	return _last_player_commands.duplicate(true)


func get_unit_by_id(uid: String) -> CombatUnit:
	for u: CombatUnit in ally_units:
		if u.unit_id == uid:
			return u
	for u: CombatUnit in enemy_units:
		if u.unit_id == uid:
			return u
	return null


func get_party_member_units() -> Array[CombatUnit]:
	var res: Array[CombatUnit] = []
	for u: CombatUnit in ally_units:
		if u.kind == CombatUnit.UnitKind.PARTY_MEMBER:
			res.append(u)
	return res


func get_living_allies() -> Array[CombatUnit]:
	var res: Array[CombatUnit] = []
	for u: CombatUnit in ally_units:
		if u.is_alive():
			res.append(u)
	return res


func get_living_enemies() -> Array[CombatUnit]:
	var res: Array[CombatUnit] = []
	for u: CombatUnit in enemy_units:
		if u.is_alive():
			res.append(u)
	return res


## C11: 전멸 판정 (소환수 제외 — 모든 파티원이 DEAD이면 전멸)
func is_party_wiped() -> bool:
	var party_units: Array[CombatUnit] = get_party_member_units()
	if party_units.is_empty():
		return true
	for u: CombatUnit in party_units:
		if u.is_alive():
			return false
	return true


func are_all_enemies_defeated() -> bool:
	return get_living_enemies().is_empty()


## C09: 전투 한정 소환수 +1 슬롯 추가 (전투 종료 시 자동 해제)
func summon_ally(monster_id: String, p_data_db: DataDB = null) -> CombatUnit:
	if not is_active:
		return null
	if summon_unit != null and summon_unit.is_alive():
		return null

	# 기존 소멸된 소환수 정리
	if summon_unit != null:
		ally_units.erase(summon_unit)
		summon_unit = null

	var db: DataDB = p_data_db if p_data_db != null else data_db
	var mon_def: Dictionary = _resolve_monster_def(monster_id, db)
	if mon_def.is_empty():
		return null

	var uid: String = "summon_%s" % monster_id
	var su: CombatUnit = CombatUnit.from_monster_def(
		mon_def,
		uid,
		CombatUnit.Side.ALLY,
		CombatUnit.UnitKind.SUMMON,
		SUMMON_SLOT_INDEX,
		0,
		rng
	)
	su.is_front_row = true
	summon_unit = su
	ally_units.append(su)
	skill_engine.sync_unit_skills(su, data_db)
	refresh_unit_stat_modifiers(su)
	apply_battle_start_modifiers(su)
	_emit_log("summon_join", {"unit_id": su.unit_id, "name": su.display_name})
	return su


## SPEC-11: on_stat_calc 페이즈 평가 및 유닛 파생 모디파이어 캐시 갱신
func refresh_unit_stat_modifiers(unit: CombatUnit) -> Dictionary:
	if unit == null:
		return {}
	var eval_res: Dictionary = skill_engine.evaluate_phase(unit, "on_stat_calc", data_db, {"data_db": data_db})
	var scalars: Dictionary = eval_res.get("scalars", {}) as Dictionary
	unit.mod_ac_add = int(round(float(scalars.get("ac_add", 0.0))))
	unit.mod_hits_add = int(round(float(scalars.get("hits_add", 0.0))))
	unit.mod_hit_rate_add = int(round(float(scalars.get("hit_rate_add", 0.0))))
	unit.mod_resist_add = (eval_res.get("resist_add", {}) as Dictionary).duplicate(true)
	unit.mod_element_atk_add = (eval_res.get("element_atk_add", {}) as Dictionary).duplicate(true)
	unit.mod_element_def_add = (eval_res.get("element_def_add", {}) as Dictionary).duplicate(true)
	unit.mod_race_mult_step = (eval_res.get("race_mult_step", {}) as Dictionary).duplicate(true)
	unit.mod_range_override = String(eval_res.get("range_override", ""))
	unit.unlocked_commands = skill_engine.get_unlocked_commands(unit, data_db, {"data_db": data_db})
	return eval_res


## SPEC-11: on_battle_start 페이즈 평가 (초기 방어 장벽 부여 등)
func apply_battle_start_modifiers(unit: CombatUnit) -> Dictionary:
	if unit == null or not unit.is_alive():
		return {}
	var eval_res: Dictionary = skill_engine.evaluate_phase(unit, "on_battle_start", data_db, {"data_db": data_db})
	var barrier_grants: Dictionary = eval_res.get("barrier_stack_grant", {}) as Dictionary
	for b_type_raw: Variant in barrier_grants.keys():
		var b_type: String = String(b_type_raw)
		var stacks: int = int(barrier_grants[b_type_raw])
		if stacks > 0:
			var total_stacks: int = status_sys.add_barrier(unit, b_type, stacks)
			_emit_log("barrier_added", {
				"actor_id": unit.unit_id,
				"target_id": unit.unit_id,
				"barrier_type": b_type,
				"stacks": total_stacks,
				"source": "on_battle_start",
			})
	return eval_res


## SPEC-11: on_command_select 기반 유닛별 사용 가능 커맨드 목록(unlock_command 반영)
func get_available_commands(unit_id: String) -> Array[String]:
	var unit: CombatUnit = get_unit_by_id(unit_id)
	if unit == null:
		return []
	if unit.kind == CombatUnit.UnitKind.SUMMON:
		return ["attack", "skill", "defend"]
	var cmds: Array[String] = ["attack", "skill", "defend", "item", "flee"]
	var unlocked: Array[String] = skill_engine.get_unlocked_commands(unit, data_db, {"data_db": data_db})
	unit.unlocked_commands = unlocked
	for u_cmd: String in unlocked:
		if not cmds.has(u_cmd):
			cmds.append(u_cmd)
	if unit.is_hidden and not cmds.has("ambush"):
		cmds.append("ambush")
	if unlocked.has("steal") and not cmds.has("disarm"):
		cmds.append("disarm")
	return cmds


func is_command_unlocked(unit_id: String, command_name: String) -> bool:
	return get_available_commands(unit_id).has(command_name.to_lower())


## SPEC-16: 숨기/기습 보유 여부 조회 (스킬 서브메뉴 전용 노출 조건)
func has_hide_skill(unit_id: String) -> bool:
	var unit: CombatUnit = get_unit_by_id(unit_id)
	if unit == null:
		return false
	if unit.is_hidden:
		return true
	var unlocked: Array[String] = skill_engine.get_unlocked_commands(unit, data_db, {"data_db": data_db})
	return unlocked.has("hide")


## SPEC-16: 훔치기 보유 여부 조회 (스킬 서브메뉴 전용 노출 조건)
func has_steal_skill(unit_id: String) -> bool:
	var unit: CombatUnit = get_unit_by_id(unit_id)
	if unit == null:
		return false
	var unlocked: Array[String] = skill_engine.get_unlocked_commands(unit, data_db, {"data_db": data_db})
	return unlocked.has("steal")


func get_unit_active_skills(unit_id: String) -> Array[Dictionary]:
	var unit: CombatUnit = get_unit_by_id(unit_id)
	if unit == null:
		return []
	return skill_engine.get_unit_active_skills(unit, data_db)


func unsummon_ally() -> void:
	if summon_unit == null:
		return
	var gone_name: String = summon_unit.display_name
	var gone_id: String = summon_unit.unit_id
	summon_unit.is_unsummoned = true
	summon_unit.hp = 0
	ally_units.erase(summon_unit)
	summon_unit = null
	_emit_log("summon_gone", {"unit_id": gone_id, "name": gone_name})


## 플레이어/소환수 커맨드 등록 (C09 소환수 제약 & C12 히스토리 기록)
func queue_command(unit_id: String, command: Dictionary, record_history: bool = true) -> bool:
	if not is_active:
		return false
	var unit: CombatUnit = get_unit_by_id(unit_id)
	if unit == null or unit.side != CombatUnit.Side.ALLY or not unit.is_alive():
		return false

	var action: String = String(command.get("action", "attack"))
	if unit.kind == CombatUnit.UnitKind.SUMMON and (action == "item" or action == "flee" or action == "flee_guaranteed"):
		return false

	var cmd_copy: Dictionary = command.duplicate(true)
	cmd_copy["unit_id"] = unit_id
	if not cmd_copy.has("priority_tier"):
		var resolved_tier: int = _default_priority_for_action(action)
		if action == "skill" and data_db != null and data_db.is_loaded():
			var sk_id: String = String(cmd_copy.get("skill_id", ""))
			if not sk_id.is_empty():
				var sk_def: Dictionary = data_db.get_skill(sk_id)
				if not sk_def.is_empty():
					resolved_tier = SkillModifierEngine.priority_tier_from_string(String(sk_def.get("priority_tier", "NORMAL")))
		elif action == "spell" and data_db != null and data_db.is_loaded():
			var sp_id: String = String(cmd_copy.get("spell_id", ""))
			if not sp_id.is_empty():
				var sp_def: Dictionary = data_db.get_spell(sp_id)
				if not sp_def.is_empty():
					resolved_tier = SkillModifierEngine.priority_tier_from_string(String(sp_def.get("priority_tier", "NORMAL")))
		elif action == "item" and data_db != null and data_db.is_loaded():
			var item_id_q: String = String(cmd_copy.get("item_id", ""))
			if not item_id_q.is_empty() and data_db.has_item(item_id_q):
				var use_sp_q: String = String(data_db.get_item(item_id_q).get("use_spell_id", ""))
				if not use_sp_q.is_empty():
					var sp_def_q: Dictionary = data_db.get_spell(use_sp_q)
					if not sp_def_q.is_empty():
						resolved_tier = SkillModifierEngine.priority_tier_from_string(String(sp_def_q.get("priority_tier", "NORMAL")))
		cmd_copy["priority_tier"] = resolved_tier
	_queued_commands[unit_id] = cmd_copy

	if record_history and unit.kind == CombatUnit.UnitKind.PARTY_MEMBER:
		_last_player_commands[unit_id] = cmd_copy.duplicate(true)
	return true


## C12: 직전 플레이어 커맨드 일괄 리피트 (사망/소멸 대상 자동 보정)
func apply_repeat_commands() -> Array[Dictionary]:
	var applied: Array[Dictionary] = []
	if not is_active:
		return applied

	for u: CombatUnit in ally_units:
		if not u.can_act():
			continue
		if not _last_player_commands.has(u.unit_id):
			continue
		var prev_cmd: Dictionary = (_last_player_commands[u.unit_id] as Dictionary).duplicate(true)
		var action: String = String(prev_cmd.get("action", "attack"))
		if action in ["attack", "ambush", "disarm", "steal", "skill", "spell"]:
			var tid: String = String(prev_cmd.get("target_id", ""))
			var t_unit: CombatUnit = get_unit_by_id(tid)
			if t_unit == null or not t_unit.is_alive():
				var fallback_enemy: CombatUnit = _find_first_reachable_enemy(u)
				if fallback_enemy != null:
					prev_cmd["target_id"] = fallback_enemy.unit_id
				else:
					var any_enemy: Array[CombatUnit] = get_living_enemies()
					if not any_enemy.is_empty():
						prev_cmd["target_id"] = any_enemy[0].unit_id
		prev_cmd["unit_id"] = u.unit_id
		if queue_command(u.unit_id, prev_cmd, true):
			applied.append(prev_cmd)

	return applied


## C12: 행동 가능 아군 전원 사거리 내 유효 적 대상 일반 공격 일괄 배정
func apply_auto_attack_commands() -> Array[Dictionary]:
	var applied: Array[Dictionary] = []
	if not is_active:
		return applied

	for u: CombatUnit in ally_units:
		if not u.can_act():
			continue
		var target: CombatUnit = _find_first_reachable_enemy(u)
		var cmd: Dictionary
		if target != null:
			var act: String = "ambush" if u.is_hidden else "attack"
			cmd = {
				"unit_id": u.unit_id,
				"action": act,
				"target_id": target.unit_id,
				"priority_tier": PriorityTier.NORMAL,
			}
		else:
			cmd = {
				"unit_id": u.unit_id,
				"action": "defend",
				"priority_tier": PriorityTier.BARRIER,
			}
		if queue_command(u.unit_id, cmd, true):
			applied.append(cmd)

	return applied


## C02: PriorityTier 오름차순 -> AGI(+편차) 내림차순 턴 순서 정렬
func build_turn_order(
	commands_by_unit_id: Dictionary,
	units_pool: Array[CombatUnit] = [],
	agi_variance: int = 2
) -> Array[Dictionary]:
	var pool: Array[CombatUnit] = units_pool
	if pool.is_empty():
		pool = []
		pool.append_array(ally_units)
		pool.append_array(enemy_units)

	var entries: Array[Dictionary] = []
	for u: CombatUnit in pool:
		if not u.is_alive():
			continue
		if not commands_by_unit_id.has(u.unit_id):
			continue
		var cmd: Dictionary = commands_by_unit_id[u.unit_id] as Dictionary
		var tier: int = int(cmd.get("priority_tier", _default_priority_for_action(String(cmd.get("action", "attack")))))
		var variance: int = rng.randi_range(-agi_variance, agi_variance) if agi_variance > 0 else 0
		var speed_score: int = u.get_effective_agi() + variance
		entries.append({
			"unit": u,
			"unit_id": u.unit_id,
			"priority_tier": tier,
			"speed": speed_score,
			"tie": rng.randf(),
			"command": cmd,
		})

	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var tier_a: int = int(a["priority_tier"])
		var tier_b: int = int(b["priority_tier"])
		if tier_a != tier_b:
			return tier_a < tier_b
		var spd_a: int = int(a["speed"])
		var spd_b: int = int(b["speed"])
		if spd_a != spd_b:
			return spd_a > spd_b
		return float(a["tie"]) > float(b["tie"])
	)
	return entries


## 라운드 일괄 실행 (C01~C12 통합 실행 루프)
func execute_round(enemy_commands: Dictionary = {}) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	if not is_active:
		return results

	round_num += 1
	_round_extra_attacks.clear()
	round_started.emit(round_num)

	# 1. 라운드 커맨드 통합 (선제/기습 시 라운드 1 한쪽 진영만 행동 — _last_player_commands 절대 미초기화!)
	var round_commands: Dictionary = {}
	var allies_can_act_this_round: bool = not (round_num == 1 and ambush_state == AmbushState.ENEMY_AMBUSH)
	var enemies_can_act_this_round: bool = not (round_num == 1 and ambush_state == AmbushState.ALLY_PREEMPTIVE)

	if allies_can_act_this_round:
		for uid_raw: Variant in _queued_commands.keys():
			var uid: String = String(uid_raw)
			round_commands[uid] = _queued_commands[uid]

	if enemies_can_act_this_round:
		for eu: CombatUnit in enemy_units:
			if not eu.is_alive():
				continue
			if enemy_commands.has(eu.unit_id):
				round_commands[eu.unit_id] = enemy_commands[eu.unit_id]
			else:
				var ai_target: CombatUnit = _pick_random_living_ally()
				if ai_target != null:
					round_commands[eu.unit_id] = {
						"action": "attack",
						"target_id": ai_target.unit_id,
						"priority_tier": PriorityTier.NORMAL,
					}

	# 2. 방어(defend) 태세는 라운드 시작 시 선적용
	for uid_raw: Variant in round_commands.keys():
		var uid: String = String(uid_raw)
		var cmd: Dictionary = round_commands[uid] as Dictionary
		if String(cmd.get("action", "")) == "defend":
			var u: CombatUnit = get_unit_by_id(uid)
			if u != null and u.can_act():
				u.is_guarding = true

	# 3. PriorityTier -> AGI 순 정렬 실행
	var order: Array[Dictionary] = build_turn_order(round_commands)
	for item: Dictionary in order:
		if not is_active:
			break
		var actor: CombatUnit = item["unit"] as CombatUnit
		var cmd: Dictionary = item["command"] as Dictionary
		if not actor.is_alive():
			continue

		if not actor.can_act():
			var skip_res: Dictionary = {
				"actor_id": actor.unit_id,
				"action": "skipped_status",
				"success": false,
			}
			results.append(skip_res)
			unit_acted.emit(skip_res)
			continue

		var act_res: Dictionary = _execute_unit_command(actor, cmd)
		results.append(act_res)
		unit_acted.emit(act_res)

		# 소환수 HP 0 -> 즉시 unsummon 정리
		if summon_unit != null and summon_unit.is_unsummoned:
			unsummon_ally()

		if not is_active:
			break
		if are_all_enemies_defeated():
			_end_combat("victory")
			break
		if is_party_wiped():
			_end_combat("wiped")
			break

	# 4. 턴 종료 맹독 데미지, 상태이상 자연 회복 (C05) 및 on_turn_end 스킬 모디파이어 (SPEC-11)
	if is_active:
		var all_units: Array[CombatUnit] = []
		all_units.append_array(ally_units)
		all_units.append_array(enemy_units)
		for u: CombatUnit in all_units:
			u.is_guarding = false
			if not u.is_alive():
				continue
			var poison_dmg: int = status_sys.process_turn_end_poison(u)
			if poison_dmg > 0:
				_emit_log("poison_tick", {"unit_id": u.unit_id, "damage": poison_dmg})
			if u.is_alive():
				var rec: Array[int] = status_sys.process_turn_end_recovery(u, data_db, rng)
				if not rec.is_empty():
					_emit_log("status_recovered", {"unit_id": u.unit_id, "recovered": rec})
			if u.is_alive():
				var turn_end_mods: Dictionary = skill_engine.evaluate_phase(u, "on_turn_end", data_db, {"data_db": data_db})
				var te_scalars: Dictionary = turn_end_mods.get("scalars", {}) as Dictionary
				var regen_amt: int = int(round(float(te_scalars.get("turn_hp_regen", 0.0))))
				if regen_amt > 0:
					var actual_heal: int = u.heal(regen_amt)
					if actual_heal > 0:
						_emit_log("turn_hp_regen", {"unit_id": u.unit_id, "heal": actual_heal})
				var te_barriers: Dictionary = turn_end_mods.get("barrier_stack_grant", {}) as Dictionary
				for b_raw: Variant in te_barriers.keys():
					var b_stacks: int = int(te_barriers[b_raw])
					if b_stacks > 0:
						var total_b: int = status_sys.add_barrier(u, String(b_raw), b_stacks)
						_emit_log("barrier_added", {"actor_id": u.unit_id, "target_id": u.unit_id, "barrier_type": String(b_raw), "stacks": total_b})

		if summon_unit != null and summon_unit.is_unsummoned:
			unsummon_ally()

		if are_all_enemies_defeated():
			_end_combat("victory")
		elif is_party_wiped():
			_end_combat("wiped")

	# 큐만 비우고 _last_player_commands는 보존 (C12)
	_queued_commands.clear()
	return results


## C11: 일반 도주 / 확정 도주 주문
func attempt_flee(guaranteed: bool = false) -> bool:
	if not is_active:
		return false
	if guaranteed:
		_end_combat("fled")
		return true

	var living_party: Array[CombatUnit] = []
	for u: CombatUnit in get_party_member_units():
		if u.is_alive():
			living_party.append(u)
	var living_enemies: Array[CombatUnit] = get_living_enemies()
	if living_party.is_empty():
		return false
	if living_enemies.is_empty():
		_end_combat("fled")
		return true

	var ally_score: float = 0.0
	for u: CombatUnit in living_party:
		ally_score += float(u.get_effective_agi() + u.luc) * 0.5
	ally_score /= float(living_party.size())

	var enemy_score: float = 0.0
	for eu: CombatUnit in living_enemies:
		enemy_score += float(eu.get_effective_agi())
	enemy_score /= float(living_enemies.size())

	var flee_pct: float = clampf(50.0 + (ally_score - enemy_score) * 3.0, 20.0, 85.0)
	if (rng.randf() * 100.0) < flee_pct:
		_end_combat("fled")
		return true
	return false


func _execute_unit_command(actor: CombatUnit, cmd: Dictionary) -> Dictionary:
	var action: String = String(cmd.get("action", "attack"))

	# 공포(FEAR) 상태: 40% 확률로 행동 위축
	if status_sys.has_status(actor, StatusSystem.StatusId.FEAR):
		if rng.randf() < 0.40:
			_emit_log("fear_hesitate", {"actor_id": actor.unit_id})
			return {"actor_id": actor.unit_id, "action": "fear_hesitate", "success": false}

	# 침묵(SILENCE) 상태: 주문/스킬 차단
	if action in ["skill", "spell"] and status_sys.has_status(actor, StatusSystem.StatusId.SILENCE):
		_emit_log("silenced", {"actor_id": actor.unit_id, "action": action})
		return {"actor_id": actor.unit_id, "action": action, "success": false, "reason": "silenced"}

	match action:
		"attack", "ambush":
			return _exec_physical_attack(actor, cmd, action == "ambush")
		"hide":
			return _exec_hide(actor, cmd)
		"defend":
			actor.is_guarding = true
			var def_entry: Dictionary = {
				"actor_name": actor.display_name,
				"action_name": _tr_engine_key("UI_CMD_DEFEND"),
				"has_hit_roll": false,
				"outcomes": [{"type": "defend"}],
				"died_targets": [],
			}
			var def_res: Dictionary = {
				"actor_id": actor.unit_id,
				"action": "defend",
				"success": true,
				"log_entry": def_entry,
				"log_lines": CombatLogFormatter.format_lines(def_entry),
				"log_text": CombatLogFormatter.format_entry(def_entry),
			}
			_emit_log("defend", def_res)
			return def_res
		"disarm":
			return _exec_disarm(actor, cmd)
		"steal":
			return _exec_steal(actor, cmd)
		"barrier":
			var b_type: String = String(cmd.get("barrier_type", "drain"))
			var stacks: int = maxi(1, int(cmd.get("stacks", 1)))
			var target: CombatUnit = _resolve_ally_target(actor, String(cmd.get("target_id", actor.unit_id)))
			var total_stacks: int = status_sys.add_barrier(target, b_type, stacks)
			var bar_entry: Dictionary = {
				"actor_name": actor.display_name,
				"action_name": _tr_engine_key("UI_CMD_SKILL"),
				"has_hit_roll": false,
				"outcomes": [{"type": "buff", "stat": b_type.to_upper(), "applied": true}],
				"died_targets": [],
			}
			var bar_res: Dictionary = {
				"actor_id": actor.unit_id,
				"action": "barrier",
				"target_id": target.unit_id,
				"barrier_type": b_type,
				"stacks": total_stacks,
				"success": true,
				"log_entry": bar_entry,
				"log_lines": CombatLogFormatter.format_lines(bar_entry),
				"log_text": CombatLogFormatter.format_entry(bar_entry),
			}
			_emit_log("barrier_added", bar_res)
			return bar_res
		"skill":
			return _exec_skill(actor, cmd)
		"spell":
			return _exec_spell(actor, cmd)
		"item":
			return _exec_item(actor, cmd)
		"flee":
			var fled: bool = attempt_flee(false)
			var flee_entry: Dictionary = {
				"actor_name": actor.display_name,
				"action_name": _tr_engine_key("UI_CMD_FLEE"),
				"has_hit_roll": false,
				"outcomes": [{"type": "flee", "success": fled}],
				"died_targets": [],
			}
			var flee_res: Dictionary = {
				"actor_id": actor.unit_id,
				"action": "flee",
				"success": fled,
				"log_entry": flee_entry,
				"log_lines": CombatLogFormatter.format_lines(flee_entry),
				"log_text": CombatLogFormatter.format_entry(flee_entry),
			}
			_emit_log("flee", flee_res)
			return flee_res
		"flee_guaranteed":
			var fled_g: bool = attempt_flee(true)
			var fleeg_entry: Dictionary = {
				"actor_name": actor.display_name,
				"action_name": _tr_engine_key("UI_CMD_FLEE"),
				"has_hit_roll": false,
				"outcomes": [{"type": "flee", "success": fled_g}],
				"died_targets": [],
			}
			var fleeg_res: Dictionary = {
				"actor_id": actor.unit_id,
				"action": "flee_guaranteed",
				"success": fled_g,
				"log_entry": fleeg_entry,
				"log_lines": CombatLogFormatter.format_lines(fleeg_entry),
				"log_text": CombatLogFormatter.format_entry(fleeg_entry),
			}
			_emit_log("flee", fleeg_res)
			return fleeg_res
		_:
			return {"actor_id": actor.unit_id, "action": action, "success": false}


func _exec_physical_attack(
	actor: CombatUnit,
	cmd: Dictionary,
	is_ambush_cmd: bool,
	is_counter: bool = false,
	extra_attack_depth: int = 0,
	active_skill_def: Dictionary = {}
) -> Dictionary:
	var target: CombatUnit = _resolve_hostile_target(actor, String(cmd.get("target_id", "")))
	if target == null:
		return {"actor_id": actor.unit_id, "action": "attack", "success": false, "reason": "no_target"}

	# 혼란(CONFUSE)/매료(CHARM) 시 대상 변조 (반격 제외)
	if not is_counter:
		if status_sys.has_status(actor, StatusSystem.StatusId.CHARM):
			var same_side: Array[CombatUnit] = get_living_allies() if actor.side == CombatUnit.Side.ALLY else get_living_enemies()
			if not same_side.is_empty():
				target = same_side[rng.randi() % same_side.size()]
		elif status_sys.has_status(actor, StatusSystem.StatusId.CONFUSE):
			var everyone: Array[CombatUnit] = []
			everyone.append_array(get_living_allies())
			everyone.append_array(get_living_enemies())
			if not everyone.is_empty():
				target = everyone[rng.randi() % everyone.size()]

	var extra_defs: Array[Dictionary] = []
	if not active_skill_def.is_empty():
		extra_defs.append(active_skill_def)
	var atk_ctx: Dictionary = {"target": target, "data_db": data_db}

	# SPEC-11: on_before_attack 페이즈 평가 (명중/타수 보정 및 range_override)
	var before_mods: Dictionary = skill_engine.evaluate_phase(actor, "on_before_attack", data_db, atk_ctx, extra_defs)
	var before_scalars: Dictionary = before_mods.get("scalars", {}) as Dictionary
	var eff_range_override: String = String(before_mods.get("range_override", ""))

	# C01: 사거리 필터 검사 (아군/적 모두 준수, 혼란/매료 예외)
	var check_range: bool = bool(cmd.get("check_range", true))
	if check_range and actor.side != target.side and not damage_calc.can_reach_target(actor, target, eff_range_override):
		_emit_log("out_of_range", {"actor_id": actor.unit_id, "target_id": target.unit_id})
		return {"actor_id": actor.unit_id, "action": "attack", "target_id": target.unit_id, "success": false, "reason": "out_of_range"}

	var was_hidden: bool = actor.is_hidden
	var used_ambush: bool = is_ambush_cmd or was_hidden
	var target_was_alive: bool = target.is_alive()

	var eff_hits: int = maxi(1, actor.get_effective_hits() + int(round(float(before_scalars.get("hits_add", 0.0)))))
	var eff_hit_bonus: int = int(cmd.get("hit_bonus", 0)) + int(round(float(before_scalars.get("hit_rate_add", 0.0))))

	var hit_res: Dictionary = damage_calc.resolve_physical_hits(
		actor,
		target,
		eff_hits,
		eff_hit_bonus,
		actor.base_dmg_min,
		actor.base_dmg_max,
		rng
	)
	var raw_total: int = int(hit_res.get("total_damage", 0))
	var hits_landed: int = int(hit_res.get("hits_landed", 0))
	var elem_id: String = String(cmd.get("element", actor.attack_element))

	# SPEC-11: on_damage_calc 페이즈 평가 (물리 배율, 피격 경감, 속성 공·방%, 종족 배가 스텝)
	var atk_dmg_mods: Dictionary = skill_engine.evaluate_phase(actor, "on_damage_calc", data_db, atk_ctx, extra_defs)
	var def_dmg_mods: Dictionary = skill_engine.evaluate_phase(target, "on_damage_calc", data_db, {"target": actor, "data_db": data_db})
	var atk_scalars: Dictionary = atk_dmg_mods.get("scalars", {}) as Dictionary
	var def_scalars: Dictionary = def_dmg_mods.get("scalars", {}) as Dictionary

	var phys_mult_pct: float = float(atk_scalars.get("phys_dmg_mult_pct", 0.0))
	var dmg_taken_pct: float = float(def_scalars.get("dmg_taken_mult_pct", 0.0))
	var atk_elem_pct: float = (
		float(actor.element_attack_pct.get(elem_id, 0.0))
		+ float(actor.mod_element_atk_add.get(elem_id, 0.0))
		+ float((atk_dmg_mods.get("element_atk_add", {}) as Dictionary).get(elem_id, 0.0))
	)
	var tgt_elem_res: float = (
		float(target.element_resists.get(elem_id, 0.0))
		+ float(target.mod_element_def_add.get(elem_id, 0.0))
		+ float((def_dmg_mods.get("element_def_add", {}) as Dictionary).get(elem_id, 0.0))
	)
	var race_tier: String = _resolve_effective_race_tier(actor, target, atk_dmg_mods.get("race_mult_step", {}) as Dictionary)

	var final_dmg: int = 0
	var absorbed: bool = false
	var immune: bool = false
	if raw_total > 0:
		var scaled_raw: float = float(raw_total) * maxf(0.0, 1.0 + phys_mult_pct / 100.0) * maxf(0.0, 1.0 + dmg_taken_pct / 100.0)
		var mult_res: Dictionary = damage_calc.apply_element_and_race_multipliers(
			scaled_raw,
			elem_id,
			atk_elem_pct,
			tgt_elem_res,
			race_tier
		)
		final_dmg = int(mult_res["damage"])
		absorbed = bool(mult_res["absorbed"])
		immune = bool(mult_res["immune"])
		if absorbed and final_dmg < 0:
			target.heal(-final_dmg)
		elif final_dmg > 0:
			target.take_damage(final_dmg)

	# C08: 기습 공격 실행 후 숨기 상태 해제
	if was_hidden and not is_counter:
		actor.is_hidden = false

	var inflicted_effects: Array[Dictionary] = []
	var extra_attacks: Array[Dictionary] = []
	var counter_result: Dictionary = {}

	# SPEC-11: on_after_hit 페이즈 평가 (상태이상/특수공격 부여 + 연격 extra_attack_chance)
	if hits_landed > 0 and actor.is_alive():
		var after_mods: Dictionary = skill_engine.evaluate_phase(actor, "on_after_hit", data_db, atk_ctx, extra_defs)
		var after_scalars: Dictionary = after_mods.get("scalars", {}) as Dictionary
		if target.is_alive():
			var merged_inflict: Dictionary = (after_mods.get("status_inflict_add", {}) as Dictionary).duplicate(true)
			for eq_st_k: Variant in actor.equip_status_inflict.keys():
				var k_s: String = String(eq_st_k).to_lower()
				merged_inflict[k_s] = float(merged_inflict.get(k_s, 0.0)) + float(actor.equip_status_inflict[eq_st_k])
			for eq_sp_k: Variant in actor.equip_special_inflict.keys():
				var sp_s: String = String(eq_sp_k).to_lower()
				merged_inflict[sp_s] = float(merged_inflict.get(sp_s, 0.0)) + float(actor.equip_special_inflict[eq_sp_k])
			inflicted_effects = _apply_inflict_modifiers(actor, target, merged_inflict)

		# 연격(extra_attack_chance): 반격 중 제외 & 라운드당 MAX_EXTRA_ATTACKS 상한 엄수
		if not is_counter and target.is_alive() and actor.is_alive():
			var used_extras: int = int(_round_extra_attacks.get(actor.unit_id, 0))
			var extra_chance: float = clampf(float(after_scalars.get("extra_attack_chance", 0.0)), 0.0, 100.0)
			if extra_chance > 0.0 and used_extras < SkillModifierEngine.MAX_EXTRA_ATTACKS and extra_attack_depth < SkillModifierEngine.MAX_EXTRA_ATTACKS:
				if extra_chance >= 100.0 or (rng.randf() * 100.0) < extra_chance:
					_round_extra_attacks[actor.unit_id] = used_extras + 1
					_emit_log("extra_attack", {"actor_id": actor.unit_id, "target_id": target.unit_id, "depth": extra_attack_depth + 1})
					var follow_cmd: Dictionary = {
						"action": "attack",
						"target_id": target.unit_id,
						"check_range": check_range,
						"hit_bonus": int(cmd.get("hit_bonus", 0)),
					}
					var ex_res: Dictionary = _exec_physical_attack(actor, follow_cmd, false, false, extra_attack_depth + 1)
					extra_attacks.append(ex_res)
					if ex_res.has("extra_attacks") and ex_res["extra_attacks"] is Array:
						for nested: Variant in (ex_res["extra_attacks"] as Array):
							if nested is Dictionary:
								extra_attacks.append(nested as Dictionary)

	# SPEC-11: on_receive_hit 페이즈 평가 (생존 + 사거리 충족 시 반격 1회, 재반격 금지)
	if hits_landed > 0 and not is_counter and target.is_alive() and actor.is_alive() and actor.side != target.side:
		var recv_mods: Dictionary = skill_engine.evaluate_phase(target, "on_receive_hit", data_db, {"target": actor, "data_db": data_db})
		var recv_scalars: Dictionary = recv_mods.get("scalars", {}) as Dictionary
		var counter_chance: float = clampf(float(recv_scalars.get("counter_attack_chance", 0.0)), 0.0, 100.0)
		var counter_range_override: String = String(recv_mods.get("range_override", ""))
		if counter_chance > 0.0 and damage_calc.can_reach_target(target, actor, counter_range_override):
			if counter_chance >= 100.0 or (rng.randf() * 100.0) < counter_chance:
				_emit_log("counter_attack", {"actor_id": target.unit_id, "target_id": actor.unit_id})
				counter_result = _exec_physical_attack(
					target,
					{"action": "attack", "target_id": actor.unit_id, "check_range": true},
					false,
					true,
					0
				)

	var action_display_name: String = _tr_engine_key("UI_CMD_ATTACK")
	if not active_skill_def.is_empty():
		var sk_nk: String = String(active_skill_def.get("name_key", active_skill_def.get("id", "")))
		action_display_name = _tr_engine_key(sk_nk)
	elif used_ambush:
		action_display_name = _tr_engine_key("UI_CMD_AMBUSH")

	var atk_outcomes: Array[Dictionary] = []
	if hits_landed <= 0:
		atk_outcomes.append({"type": "miss"})
	elif absorbed and final_dmg < 0:
		atk_outcomes.append({"type": "absorb", "amount": -final_dmg})
	elif immune:
		atk_outcomes.append({"type": "immune"})
	else:
		atk_outcomes.append({"type": "damage", "amount": final_dmg})

	for inf_ev: Dictionary in inflicted_effects:
		var eff_id_ev: String = String(inf_ev.get("effect_id", inf_ev.get("special_type", ""))).to_lower()
		if eff_id_ev in ["instant_death", "behead"] and bool(inf_ev.get("triggered", false)):
			atk_outcomes.append({"type": "instant_death"})
		elif bool(inf_ev.get("triggered", false)) and inf_ev.has("status_id"):
			atk_outcomes.append({"type": "status_applied", "status_id": eff_id_ev})

	var atk_died: Array[String] = []
	if target_was_alive and not target.is_alive():
		atk_died.append(target.display_name)

	var atk_log_entry: Dictionary = {
		"actor_name": actor.display_name,
		"action_name": action_display_name,
		"has_hit_roll": true,
		"hit_count": hits_landed,
		"outcomes": atk_outcomes,
		"died_targets": atk_died,
	}

	var res: Dictionary = {
		"actor_id": actor.unit_id,
		"target_id": target.unit_id,
		"action": "counter" if is_counter else ("ambush" if used_ambush else "attack"),
		"is_counter": is_counter,
		"ambush_bonus_applied": was_hidden and not is_counter,
		"hits_attempted": int(hit_res["hits_attempted"]),
		"hits_landed": hits_landed,
		"damage": final_dmg,
		"absorbed": absorbed,
		"immune": immune,
		"race_tier": race_tier,
		"phys_dmg_mult_pct": phys_mult_pct,
		"dmg_taken_mult_pct": dmg_taken_pct,
		"inflicted_effects": inflicted_effects,
		"extra_attacks": extra_attacks,
		"counter_attack": counter_result,
		"target_alive": target.is_alive(),
		"log_entry": atk_log_entry,
		"log_lines": CombatLogFormatter.format_lines(atk_log_entry),
		"log_text": CombatLogFormatter.format_entry(atk_log_entry),
		"success": hits_landed > 0,
	}
	_emit_log("physical_attack", res)
	return res


## SPEC-13.1 / SPEC-16.1: 물리/다단 공격 로그 통일 포맷 (CombatLogFormatter 위임 — "\n" 결합)
static func format_attack_log(
	actor_name: String,
	action_name: String,
	hits_landed: int,
	total_damage: int,
	died_targets: Array[String] = []
) -> String:
	return "\n".join(PackedStringArray(format_attack_log_lines(
		actor_name,
		action_name,
		hits_landed,
		total_damage,
		died_targets
	)))


## SPEC-16.1 / SPEC-06 4.4: 물리/다단 공격 순차 라인 배열 반환
static func format_attack_log_lines(
	actor_name: String,
	action_name: String,
	hits_landed: int,
	total_damage: int,
	died_targets: Array[String] = []
) -> Array[String]:
	var outcomes: Array[Dictionary] = []
	if hits_landed <= 0:
		outcomes.append({"type": "miss"})
	else:
		outcomes.append({"type": "damage", "amount": total_damage})
	var entry: Dictionary = {
		"actor_name": actor_name,
		"action_name": action_name,
		"has_hit_roll": true,
		"hit_count": maxi(0, hits_landed),
		"outcomes": outcomes,
		"died_targets": died_targets,
	}
	return CombatLogFormatter.format_lines(entry)


func _exec_hide(actor: CombatUnit, cmd: Dictionary) -> Dictionary:
	var guaranteed: bool = bool(cmd.get("guaranteed", false))
	var chance: float = clampf(50.0 + float(actor.get_effective_agi() + actor.luc) * 1.5, 25.0, 95.0)
	var ok: bool = guaranteed or ((rng.randf() * 100.0) < chance)
	if ok:
		actor.is_hidden = true
	var hide_entry: Dictionary = {
		"actor_name": actor.display_name,
		"action_name": _tr_engine_key("UI_CMD_HIDE"),
		"has_hit_roll": false,
		"outcomes": [{"type": "hide", "success": ok}],
		"died_targets": [],
	}
	var res: Dictionary = {
		"actor_id": actor.unit_id,
		"action": "hide",
		"success": ok,
		"is_hidden": actor.is_hidden,
		"log_entry": hide_entry,
		"log_lines": CombatLogFormatter.format_lines(hide_entry),
		"log_text": CombatLogFormatter.format_entry(hide_entry),
	}
	_emit_log("hide", res)
	return res


func _exec_disarm(actor: CombatUnit, cmd: Dictionary) -> Dictionary:
	var target: CombatUnit = _resolve_hostile_target(actor, String(cmd.get("target_id", "")))
	var res: Dictionary = steal_sys.attempt_disarm(actor, target, rng)
	res["actor_id"] = actor.unit_id
	res["target_id"] = target.unit_id if target != null else ""
	res["action"] = "disarm"
	var dis_entry: Dictionary = {
		"actor_name": actor.display_name,
		"action_name": _tr_engine_key("UI_CMD_DISARM"),
		"has_hit_roll": false,
		"outcomes": [{
			"type": "disarm",
			"success": bool(res.get("success", false)),
			"target_name": target.display_name if target != null else "",
		}],
		"died_targets": [],
	}
	res["log_entry"] = dis_entry
	res["log_lines"] = CombatLogFormatter.format_lines(dis_entry)
	res["log_text"] = CombatLogFormatter.format_entry(dis_entry)
	_emit_log("disarm", res)
	return res


func _exec_steal(actor: CombatUnit, cmd: Dictionary) -> Dictionary:
	var target: CombatUnit = _resolve_hostile_target(actor, String(cmd.get("target_id", "")))
	var res: Dictionary = steal_sys.attempt_steal(actor, target, party_inventory, rng, data_db)
	res["actor_id"] = actor.unit_id
	res["target_id"] = target.unit_id if target != null else ""
	res["action"] = "steal"
	var stolen_id: String = String(res.get("item_id", ""))
	var stolen_name: String = stolen_id
	if not stolen_id.is_empty() and data_db != null and data_db.is_loaded() and data_db.has_item(stolen_id):
		var item_def: Dictionary = data_db.get_item(stolen_id)
		stolen_name = _tr_engine_key(String(item_def.get("name_key", stolen_id)))
	var steal_entry: Dictionary = {
		"actor_name": actor.display_name,
		"action_name": _tr_engine_key("UI_CMD_STEAL"),
		"has_hit_roll": false,
		"outcomes": [{
			"type": "steal",
			"success": bool(res.get("success", false)),
			"item_name": stolen_name,
		}],
		"died_targets": [],
	}
	res["log_entry"] = steal_entry
	res["log_lines"] = CombatLogFormatter.format_lines(steal_entry)
	res["log_text"] = CombatLogFormatter.format_entry(steal_entry)
	_emit_log("steal", res)
	return res


func _exec_skill(actor: CombatUnit, cmd: Dictionary) -> Dictionary:
	var skill_id: String = String(cmd.get("skill_id", ""))
	if not skill_id.is_empty() and data_db != null and data_db.is_loaded():
		return _exec_data_skill(actor, skill_id, cmd)

	var elem_id: String = String(cmd.get("element", "fire"))
	var power: float = float(cmd.get("power", 12.0))
	var target: CombatUnit = _resolve_hostile_target(actor, String(cmd.get("target_id", "")))
	if target == null:
		return {"actor_id": actor.unit_id, "action": "skill", "success": false}

	var atk_dmg_mods: Dictionary = skill_engine.evaluate_phase(actor, "on_damage_calc", data_db, {"target": target, "data_db": data_db})
	var def_dmg_mods: Dictionary = skill_engine.evaluate_phase(target, "on_damage_calc", data_db, {"target": actor, "data_db": data_db})
	var atk_scalars: Dictionary = atk_dmg_mods.get("scalars", {}) as Dictionary
	var def_scalars: Dictionary = def_dmg_mods.get("scalars", {}) as Dictionary
	var spell_mult_pct: float = float(atk_scalars.get("spell_dmg_mult_pct", 0.0))
	var dmg_taken_pct: float = float(def_scalars.get("dmg_taken_mult_pct", 0.0))

	var atk_elem_pct: float = (
		float(actor.element_attack_pct.get(elem_id, 0.0))
		+ float(actor.mod_element_atk_add.get(elem_id, 0.0))
		+ float((atk_dmg_mods.get("element_atk_add", {}) as Dictionary).get(elem_id, 0.0))
	)
	var tgt_elem_res: float = (
		float(target.element_resists.get(elem_id, 0.0))
		+ float(target.mod_element_def_add.get(elem_id, 0.0))
		+ float((def_dmg_mods.get("element_def_add", {}) as Dictionary).get(elem_id, 0.0))
	)
	var race_tier: String = _resolve_effective_race_tier(actor, target, atk_dmg_mods.get("race_mult_step", {}) as Dictionary)
	var scaled_power: float = power * maxf(0.0, 1.0 + spell_mult_pct / 100.0) * maxf(0.0, 1.0 + dmg_taken_pct / 100.0)
	var mult_res: Dictionary = damage_calc.apply_element_and_race_multipliers(scaled_power, elem_id, atk_elem_pct, tgt_elem_res, race_tier)

	var sk_target_was_alive: bool = target.is_alive()
	var dmg: int = int(mult_res["damage"])
	if bool(mult_res["absorbed"]) and dmg < 0:
		target.heal(-dmg)
	elif dmg > 0:
		target.take_damage(dmg)

	var sk_outcomes: Array[Dictionary] = []
	if bool(mult_res["absorbed"]) and dmg < 0:
		sk_outcomes.append({"type": "absorb", "amount": -dmg})
	elif bool(mult_res["immune"]):
		sk_outcomes.append({"type": "immune"})
	else:
		sk_outcomes.append({"type": "damage", "amount": dmg})
	var sk_died: Array[String] = []
	if sk_target_was_alive and not target.is_alive():
		sk_died.append(target.display_name)
	var sk_action_name: String = String(cmd.get("action_name", _tr_engine_key("UI_CMD_SKILL")))
	var sk_entry: Dictionary = {
		"actor_name": actor.display_name,
		"action_name": sk_action_name,
		"has_hit_roll": true,
		"hit_count": 1,
		"outcomes": sk_outcomes,
		"died_targets": sk_died,
	}

	var res: Dictionary = {
		"actor_id": actor.unit_id,
		"target_id": target.unit_id,
		"action": "skill",
		"element": elem_id,
		"damage": dmg,
		"absorbed": bool(mult_res["absorbed"]),
		"immune": bool(mult_res["immune"]),
		"log_entry": sk_entry,
		"log_lines": CombatLogFormatter.format_lines(sk_entry),
		"log_text": CombatLogFormatter.format_entry(sk_entry),
		"success": true,
	}
	_emit_log("skill", res)
	return res


## SPEC-11: skills.json 기반 ACTIVE 스킬 범용 실행기 (고유명사 하드코딩 없음)
func execute_active_skill_for_unit(actor: CombatUnit, skill_id: String, preferred_target_id: String = "") -> Dictionary:
	return _exec_data_skill(actor, skill_id, {"action": "skill", "skill_id": skill_id, "target_id": preferred_target_id})


## SPEC-12: spells.json 기반 전투 주문 범용 실행기
func cast_combat_spell_for_unit(actor: CombatUnit, spell_id: String, preferred_target_id: String = "") -> Dictionary:
	return _exec_spell(actor, {"action": "spell", "spell_id": spell_id, "target_id": preferred_target_id})


## SPEC-13 I06: 전투 중 소모품 또는 장착 장비 특수 사용(use_spell_id) 실행기 (소환수 제외).
func use_combat_item_for_unit(
	actor: CombatUnit,
	instance: Dictionary,
	preferred_target_id: String = "",
	slot_key: String = ""
) -> Dictionary:
	return _exec_item(actor, {
		"action": "item",
		"instance": instance,
		"instance_id": String(instance.get("instance_id", "")),
		"slot_key": slot_key,
		"target_id": preferred_target_id,
	})


func _exec_item(actor: CombatUnit, cmd: Dictionary) -> Dictionary:
	if actor == null or data_db == null or not data_db.is_loaded():
		return {"actor_id": actor.unit_id if actor != null else "", "action": "item", "success": false, "reason": "invalid_context"}
	if actor.kind == CombatUnit.UnitKind.SUMMON:
		return {"actor_id": actor.unit_id, "action": "item", "success": false, "reason": "summon_item_forbidden"}

	var slot_key: String = String(cmd.get("slot_key", ""))
	var inst: Dictionary = {}
	if cmd.get("instance", null) is Dictionary and not (cmd["instance"] as Dictionary).is_empty():
		inst = cmd["instance"] as Dictionary
	elif not slot_key.is_empty() and actor.source_character != null:
		inst = actor.source_character.get_equipped_instance(slot_key)
	elif party_inventory != null:
		var inst_id: String = String(cmd.get("instance_id", ""))
		if not inst_id.is_empty():
			inst = party_inventory.get_instance(inst_id)
		else:
			var item_id_fb: String = String(cmd.get("item_id", ""))
			if not item_id_fb.is_empty():
				var found: Array[Dictionary] = party_inventory.find_items_by_id(item_id_fb)
				if not found.is_empty():
					inst = found[0]

	if inst.is_empty():
		return {"actor_id": actor.unit_id, "action": "item", "success": false, "reason": "item_not_found"}

	var item_id: String = String(inst.get("item_id", ""))
	if item_id.is_empty() or not data_db.has_item(item_id):
		return {"actor_id": actor.unit_id, "action": "item", "item_id": item_id, "success": false, "reason": "unknown_item"}

	var item_def: Dictionary = data_db.get_item(item_id)
	var sp_id: String = String(item_def.get("use_spell_id", ""))
	if sp_id.is_empty():
		return {"actor_id": actor.unit_id, "action": "item", "item_id": item_id, "success": false, "reason": "no_use_effect"}

	var sp_def: Dictionary = data_db.get_spell(sp_id)
	if sp_def.is_empty():
		return {"actor_id": actor.unit_id, "action": "item", "item_id": item_id, "success": false, "reason": "unknown_spell"}

	var scope: String = String(sp_def.get("target_scope", "self"))
	var eff_type: String = String(sp_def.get("effect_type", ""))
	var preferred_tid: String = String(cmd.get("target_id", ""))
	var targets: Array[CombatUnit] = _resolve_spell_targets(actor, scope, eff_type, preferred_tid)

	var alive_before: Dictionary = _snapshot_alive_map(targets)
	var res: Dictionary = equip_sys.use_item_effect(
		actor,
		targets,
		inst,
		self,
		spell_sys,
		party_inventory,
		data_db,
		rng,
		slot_key,
		"combat"
	)
	if bool(res.get("success", false)):
		var id_svc: IdentifyService = IdentifyService.new()
		var item_disp: String = _tr_engine_key(id_svc.get_display_name_key(inst, data_db))
		var item_log_entry: Dictionary = _build_spell_log_entry(actor, item_disp, sp_def, res, alive_before)
		res["log_entry"] = item_log_entry
		res["log_lines"] = CombatLogFormatter.format_lines(item_log_entry)
		res["log_text"] = CombatLogFormatter.format_entry(item_log_entry)
	_emit_log("item_used", res)
	return res


func _exec_spell(actor: CombatUnit, cmd: Dictionary) -> Dictionary:
	var spell_id: String = String(cmd.get("spell_id", ""))
	if actor == null or spell_id.is_empty() or data_db == null or not data_db.is_loaded():
		return {"actor_id": actor.unit_id if actor != null else "", "action": "spell", "spell_id": spell_id, "success": false, "reason": "invalid_context"}

	var sp_def: Dictionary = data_db.get_spell(spell_id)
	if sp_def.is_empty():
		return {"actor_id": actor.unit_id, "action": "spell", "spell_id": spell_id, "success": false, "reason": "unknown_spell"}

	var scope: String = String(sp_def.get("target_scope", "self"))
	var eff_type: String = String(sp_def.get("effect_type", ""))
	var preferred_tid: String = String(cmd.get("target_id", ""))
	var targets: Array[CombatUnit] = _resolve_spell_targets(actor, scope, eff_type, preferred_tid)
	var alive_before: Dictionary = _snapshot_alive_map(targets)

	var res: Dictionary = spell_sys.cast_combat_spell(actor, targets, spell_id, self, data_db, rng)
	if bool(res.get("success", false)):
		var sp_disp: String = _tr_engine_key(String(sp_def.get("name_key", spell_id)))
		var sp_log_entry: Dictionary = _build_spell_log_entry(actor, sp_disp, sp_def, res, alive_before)
		res["log_entry"] = sp_log_entry
		res["log_lines"] = CombatLogFormatter.format_lines(sp_log_entry)
		res["log_text"] = CombatLogFormatter.format_entry(sp_log_entry)
	_emit_log("spell_cast", res)
	return res


func _resolve_spell_targets(actor: CombatUnit, scope: String, effect_type: String, preferred_tid: String) -> Array[CombatUnit]:
	var out: Array[CombatUnit] = []
	match scope:
		"self":
			out.append(actor)
		"single_ally":
			if effect_type == "revive":
				var pref_dead: CombatUnit = get_unit_by_id(preferred_tid)
				if pref_dead != null and pref_dead.side == actor.side and not pref_dead.is_alive() and pref_dead.kind != CombatUnit.UnitKind.SUMMON:
					out.append(pref_dead)
				else:
					var pool: Array[CombatUnit] = ally_units if actor.side == CombatUnit.Side.ALLY else enemy_units
					for u: CombatUnit in pool:
						if not u.is_alive() and u.kind != CombatUnit.UnitKind.SUMMON:
							out.append(u)
							break
			else:
				out.append(_resolve_ally_target(actor, preferred_tid))
		"all_allies":
			out = get_living_allies() if actor.side == CombatUnit.Side.ALLY else get_living_enemies()
		"single_enemy":
			var t: CombatUnit = _resolve_hostile_target(actor, preferred_tid)
			if t != null:
				out.append(t)
		"all_enemies":
			out = get_living_enemies() if actor.side == CombatUnit.Side.ALLY else get_living_allies()
		"enemy_group":
			var t_grp: CombatUnit = _resolve_hostile_target(actor, preferred_tid)
			if t_grp != null:
				var pool: Array[CombatUnit] = get_living_enemies() if actor.side == CombatUnit.Side.ALLY else get_living_allies()
				for u: CombatUnit in pool:
					if u.group_index == t_grp.group_index:
						out.append(u)
		_:
			out.append(actor)
	return out


func _exec_data_skill(actor: CombatUnit, skill_id: String, cmd: Dictionary) -> Dictionary:
	if actor == null or not actor.is_alive() or data_db == null or not data_db.is_loaded():
		return {"actor_id": actor.unit_id if actor != null else "", "action": "skill", "skill_id": skill_id, "success": false, "reason": "invalid_context"}

	var sk_def: Dictionary = data_db.get_skill(skill_id)
	if sk_def.is_empty():
		return {"actor_id": actor.unit_id, "action": "skill", "skill_id": skill_id, "success": false, "reason": "unknown_skill"}

	var target_scope: String = String(sk_def.get("target_scope", "self"))
	var preferred_tid: String = String(cmd.get("target_id", ""))
	var primary_target: CombatUnit = null
	if target_scope in ["enemy_single", "enemy_all", "enemy_group"]:
		primary_target = _resolve_hostile_target(actor, preferred_tid)
	elif target_scope == "ally_single":
		primary_target = _resolve_ally_target(actor, preferred_tid)
	else:
		primary_target = actor

	var eval_ctx: Dictionary = {"target": primary_target, "data_db": data_db}
	var conds: Array = sk_def.get("conditions", []) as Array if sk_def.get("conditions", null) is Array else []
	if not skill_engine.evaluate_conditions(conds, actor, eval_ctx):
		return {"actor_id": actor.unit_id, "action": "skill", "skill_id": skill_id, "success": false, "reason": "condition_unmet"}

	if not skill_engine.can_pay_cost(actor, sk_def):
		_emit_log("skill_cost_failed", {"actor_id": actor.unit_id, "skill_id": skill_id})
		return {"actor_id": actor.unit_id, "action": "skill", "skill_id": skill_id, "success": false, "reason": "cost_unmet"}

	var cost_type: String = String((sk_def.get("cost", {}) as Dictionary).get("type", "none"))
	if not skill_engine.pay_cost(actor, sk_def, data_db):
		return {"actor_id": actor.unit_id, "action": "skill", "skill_id": skill_id, "success": false, "reason": "cost_unmet"}
	if cost_type == "level_drain":
		skill_engine.sync_unit_skills(actor, data_db)
		refresh_unit_stat_modifiers(actor)

	var sk_mods: Dictionary = skill_engine.evaluate_skill_modifiers(actor, sk_def, eval_ctx)
	var scalars: Dictionary = sk_mods.get("scalars", {}) as Dictionary
	var barrier_grants: Dictionary = sk_mods.get("barrier_stack_grant", {}) as Dictionary
	var status_inflicts: Dictionary = sk_mods.get("status_inflict_add", {}) as Dictionary

	var res: Dictionary = {
		"actor_id": actor.unit_id,
		"action": "skill",
		"skill_id": skill_id,
		"target_scope": target_scope,
		"cost_paid": true,
		"damage": 0,
		"heal": 0,
		"barriers_granted": {},
		"inflicted_effects": [],
		"success": true,
	}

	# 1. 방어 장벽 부여 (barrier_stack_grant)
	if not barrier_grants.is_empty():
		var b_targets: Array[CombatUnit] = _resolve_scope_targets(actor, target_scope, preferred_tid)
		for bt: CombatUnit in b_targets:
			for b_raw: Variant in barrier_grants.keys():
				var b_type: String = String(b_raw)
				var b_stacks: int = int(barrier_grants[b_raw])
				if b_stacks > 0:
					var total_b: int = status_sys.add_barrier(bt, b_type, b_stacks)
					(res["barriers_granted"] as Dictionary)[b_type] = total_b
					_emit_log("barrier_added", {"actor_id": actor.unit_id, "target_id": bt.unit_id, "barrier_type": b_type, "stacks": total_b})

	# 2. HP 회복 (turn_hp_regen on ACTIVE skill)
	var heal_val: int = int(round(float(scalars.get("turn_hp_regen", 0.0))))
	if heal_val > 0:
		var h_targets: Array[CombatUnit] = _resolve_scope_targets(actor, target_scope, preferred_tid)
		var total_healed: int = 0
		for ht: CombatUnit in h_targets:
			total_healed += ht.heal(heal_val)
		res["heal"] = total_healed

	# 3. AC 버프 (ac_add on ACTIVE skill)
	var ac_delta: float = float(scalars.get("ac_add", 0.0))
	if not is_zero_approx(ac_delta):
		var buff_targets: Array[CombatUnit] = _resolve_scope_targets(actor, target_scope, preferred_tid)
		for bt: CombatUnit in buff_targets:
			status_sys.apply_buff(bt, "ac", ac_delta, -20.0 if ac_delta < 0.0 else 20.0)

	# 4. 물리 공격형 액티브 스킬 (phys_dmg_mult_pct / hits_add / hit_rate_add)
	var is_hostile_scope: bool = target_scope in ["enemy_single", "enemy_all", "enemy_group"]
	var has_phys_op: bool = scalars.has("phys_dmg_mult_pct") or scalars.has("hits_add") or scalars.has("hit_rate_add")
	var sk_disp_name: String = _tr_engine_key(String(sk_def.get("name_key", skill_id)))
	var sk_died_names: Array[String] = []
	var sk_has_hit_roll: bool = false
	var sk_hit_count: int = 0
	var sk_outcomes: Array[Dictionary] = []

	if is_hostile_scope and has_phys_op:
		var targets: Array[CombatUnit] = _resolve_scope_targets(actor, target_scope, preferred_tid)
		var total_dmg: int = 0
		var attack_results: Array[Dictionary] = []
		for tgt: CombatUnit in targets:
			if not tgt.is_alive():
				continue
			var tgt_alive_pre: bool = tgt.is_alive()
			var atk_cmd: Dictionary = cmd.duplicate(true)
			atk_cmd["target_id"] = tgt.unit_id
			var atk_res: Dictionary = _exec_physical_attack(actor, atk_cmd, false, false, 0, sk_def)
			attack_results.append(atk_res)
			total_dmg += int(atk_res.get("damage", 0))
			res["target_id"] = tgt.unit_id
			if tgt_alive_pre and not tgt.is_alive() and not sk_died_names.has(tgt.display_name):
				sk_died_names.append(tgt.display_name)
		res["damage"] = total_dmg
		res["attack_results"] = attack_results
		if not attack_results.is_empty():
			var total_hits: int = 0
			var merged_inf: Array[Dictionary] = []
			for ar: Dictionary in attack_results:
				total_hits += int(ar.get("hits_landed", 0))
				var ar_inf: Variant = ar.get("inflicted_effects", [])
				if ar_inf is Array:
					for inf_r: Variant in (ar_inf as Array):
						if inf_r is Dictionary:
							merged_inf.append(inf_r as Dictionary)
			res["hits_landed"] = total_hits
			res["inflicted_effects"] = merged_inf
			sk_has_hit_roll = true
			sk_hit_count = total_hits
			if total_hits <= 0:
				sk_outcomes.append({"type": "miss"})
			else:
				sk_outcomes.append({"type": "damage", "amount": total_dmg})
			for inf_ev: Dictionary in merged_inf:
				var eff_id_ev: String = String(inf_ev.get("effect_id", inf_ev.get("special_type", ""))).to_lower()
				if eff_id_ev in ["instant_death", "behead"] and bool(inf_ev.get("triggered", false)):
					sk_outcomes.append({"type": "instant_death"})
				elif bool(inf_ev.get("triggered", false)) and inf_ev.has("status_id"):
					sk_outcomes.append({"type": "status_applied", "status_id": eff_id_ev})
	elif is_hostile_scope and (scalars.has("spell_dmg_mult_pct") or not (sk_mods.get("element_atk_add", {}) as Dictionary).is_empty()):
		# 주문 피해형 액티브 스킬
		var targets: Array[CombatUnit] = _resolve_scope_targets(actor, target_scope, preferred_tid)
		var base_power: float = float(cmd.get("power", 12.0))
		var elem_id: String = String(cmd.get("element", "fire"))
		var elem_adds: Dictionary = sk_mods.get("element_atk_add", {}) as Dictionary
		if not elem_adds.is_empty():
			elem_id = String(elem_adds.keys()[0])
		var total_sp_dmg: int = 0
		var hit_cnt_sp: int = 0
		for tgt: CombatUnit in targets:
			if not tgt.is_alive():
				continue
			var sp_alive_pre: bool = tgt.is_alive()
			var sp_atk_mods: Dictionary = skill_engine.evaluate_phase(actor, "on_damage_calc", data_db, {"target": tgt, "data_db": data_db}, [sk_def])
			var sp_def_mods: Dictionary = skill_engine.evaluate_phase(tgt, "on_damage_calc", data_db, {"target": actor, "data_db": data_db})
			var sp_mult: float = float((sp_atk_mods.get("scalars", {}) as Dictionary).get("spell_dmg_mult_pct", 0.0))
			var dt_mult: float = float((sp_def_mods.get("scalars", {}) as Dictionary).get("dmg_taken_mult_pct", 0.0))
			var ea_pct: float = float(actor.element_attack_pct.get(elem_id, 0.0)) + float(actor.mod_element_atk_add.get(elem_id, 0.0)) + float((sp_atk_mods.get("element_atk_add", {}) as Dictionary).get(elem_id, 0.0))
			var ed_pct: float = float(tgt.element_resists.get(elem_id, 0.0)) + float(tgt.mod_element_def_add.get(elem_id, 0.0)) + float((sp_def_mods.get("element_def_add", {}) as Dictionary).get(elem_id, 0.0))
			var r_tier: String = _resolve_effective_race_tier(actor, tgt, sp_atk_mods.get("race_mult_step", {}) as Dictionary)
			var m_res: Dictionary = damage_calc.apply_element_and_race_multipliers(
				base_power * maxf(0.0, 1.0 + sp_mult / 100.0) * maxf(0.0, 1.0 + dt_mult / 100.0),
				elem_id,
				ea_pct,
				ed_pct,
				r_tier
			)
			var d_amt: int = int(m_res["damage"])
			if bool(m_res["absorbed"]) and d_amt < 0:
				tgt.heal(-d_amt)
				sk_outcomes.append({"type": "absorb", "amount": -d_amt})
			elif bool(m_res["immune"]):
				sk_outcomes.append({"type": "immune"})
			elif d_amt > 0:
				tgt.take_damage(d_amt)
				hit_cnt_sp += 1
			total_sp_dmg += maxi(0, d_amt)
			res["target_id"] = tgt.unit_id
			if sp_alive_pre and not tgt.is_alive() and not sk_died_names.has(tgt.display_name):
				sk_died_names.append(tgt.display_name)
		res["damage"] = total_sp_dmg
		if hit_cnt_sp > 0:
			sk_has_hit_roll = true
			sk_hit_count = hit_cnt_sp
			sk_outcomes.insert(0, {"type": "damage", "amount": total_sp_dmg})
	elif is_hostile_scope and not status_inflicts.is_empty():
		var targets: Array[CombatUnit] = _resolve_scope_targets(actor, target_scope, preferred_tid)
		var all_inf: Array[Dictionary] = []
		for tgt: CombatUnit in targets:
			if tgt.is_alive():
				var st_alive_pre: bool = tgt.is_alive()
				var inf_chunk: Array[Dictionary] = _apply_inflict_modifiers(actor, tgt, status_inflicts)
				all_inf.append_array(inf_chunk)
				if st_alive_pre and not tgt.is_alive() and not sk_died_names.has(tgt.display_name):
					sk_died_names.append(tgt.display_name)
		res["inflicted_effects"] = all_inf
		if not all_inf.is_empty():
			for inf_ev: Dictionary in all_inf:
				var eff_id_ev: String = String(inf_ev.get("effect_id", inf_ev.get("special_type", ""))).to_lower()
				if eff_id_ev in ["instant_death", "behead"] and bool(inf_ev.get("triggered", false)):
					sk_outcomes.append({"type": "instant_death"})
				elif bool(inf_ev.get("triggered", false)):
					sk_outcomes.append({"type": "status_applied", "status_id": eff_id_ev})
		else:
			for eff_k: Variant in status_inflicts.keys():
				sk_outcomes.append({"type": "status_resisted", "status_id": String(eff_k).to_lower()})

	# 비공격/복합 효과(회복, AC 버프/디버프, 장벽) outcome 보강
	if int(res.get("heal", 0)) > 0:
		sk_outcomes.append({"type": "heal", "amount": int(res["heal"])})
	if not is_zero_approx(ac_delta):
		sk_outcomes.append({
			"type": "buff" if ac_delta < 0.0 else "debuff",
			"stat": "AC",
			"applied": true,
		})
	var granted_b: Dictionary = res.get("barriers_granted", {}) as Dictionary
	if not granted_b.is_empty():
		for b_raw: Variant in granted_b.keys():
			sk_outcomes.append({"type": "buff", "stat": String(b_raw).to_upper(), "applied": true})
	if sk_outcomes.is_empty():
		sk_outcomes.append({"type": "no_effect"})

	var sk_log_entry: Dictionary = {
		"actor_name": actor.display_name,
		"action_name": sk_disp_name,
		"has_hit_roll": sk_has_hit_roll,
		"hit_count": sk_hit_count,
		"outcomes": sk_outcomes,
		"died_targets": sk_died_names,
	}
	res["log_entry"] = sk_log_entry
	res["log_lines"] = CombatLogFormatter.format_lines(sk_log_entry)
	res["log_text"] = CombatLogFormatter.format_entry(sk_log_entry)

	_emit_log("active_skill", res)
	return res


func _resolve_scope_targets(actor: CombatUnit, scope: String, preferred_tid: String) -> Array[CombatUnit]:
	var out: Array[CombatUnit] = []
	match scope:
		"self":
			out.append(actor)
		"ally_single":
			out.append(_resolve_ally_target(actor, preferred_tid))
		"ally_all":
			out = get_living_allies() if actor.side == CombatUnit.Side.ALLY else get_living_enemies()
		"enemy_single":
			var t: CombatUnit = _resolve_hostile_target(actor, preferred_tid)
			if t != null:
				out.append(t)
		"enemy_all":
			out = get_living_enemies() if actor.side == CombatUnit.Side.ALLY else get_living_allies()
		"enemy_group":
			var t_grp: CombatUnit = _resolve_hostile_target(actor, preferred_tid)
			if t_grp != null:
				var pool: Array[CombatUnit] = get_living_enemies() if actor.side == CombatUnit.Side.ALLY else get_living_allies()
				for u: CombatUnit in pool:
					if u.group_index == t_grp.group_index:
						out.append(u)
		_:
			out.append(actor)
	return out


func _apply_inflict_modifiers(actor: CombatUnit, target: CombatUnit, inflict_map: Dictionary) -> Array[Dictionary]:
	var triggered_list: Array[Dictionary] = []
	if target == null or not target.is_alive() or inflict_map.is_empty():
		return triggered_list

	for eff_raw: Variant in inflict_map.keys():
		if not target.is_alive():
			break
		var eff_id: String = String(eff_raw).to_lower()
		var chance: float = float(inflict_map[eff_raw])
		if chance <= 0.0:
			continue
		if eff_id in ["instant_death", "behead", "level_drain", "breath"]:
			var sp_res: Dictionary = status_sys.resolve_special_attack(actor, target, eff_id, chance, data_db, rng)
			if bool(sp_res.get("triggered", false)) or bool(sp_res.get("blocked_by_barrier", false)):
				triggered_list.append(sp_res)
				_emit_log("special_attack", sp_res)
				if eff_id == "level_drain" and bool(sp_res.get("triggered", false)):
					skill_engine.sync_unit_skills(target, data_db)
					refresh_unit_stat_modifiers(target)
		else:
			var st_id: int = StatusSystem.get_status_id_from_key(eff_id)
			if st_id >= 0:
				var ok: bool = status_sys.apply_status(target, st_id as StatusSystem.StatusId, chance, rng)
				if ok:
					var st_ev: Dictionary = {
						"effect_id": eff_id,
						"status_id": st_id,
						"target_id": target.unit_id,
						"triggered": true,
					}
					triggered_list.append(st_ev)
					_emit_log("status_inflicted", st_ev)
	return triggered_list


func _end_combat(final_outcome: String) -> void:
	if not is_active:
		return
	is_active = false
	outcome = final_outcome

	# C09: 전투 종료 시 소환수 자동 해제
	if summon_unit != null:
		unsummon_ally()

	# C06/S07: 전투 종료 시 버프/디버프 및 전투당 스킬 사용 횟수 초기화 & 파티원 상태 동기화
	for u: CombatUnit in ally_units:
		status_sys.clear_all_buffs(u)
		u.skill_battle_uses.clear()
		u.is_hidden = false
		u.is_guarding = false
		u.sync_to_character()

	_emit_log("combat_ended", {"outcome": final_outcome})
	combat_ended.emit(final_outcome)


func _resolve_monster_def(raw_entry: Variant, explicit_db: DataDB = null) -> Dictionary:
	if raw_entry is Dictionary:
		return (raw_entry as Dictionary).duplicate(true)
	var mon_id: String = String(raw_entry)
	var db: DataDB = explicit_db if explicit_db != null else data_db
	if db != null and db.is_loaded():
		var found: Dictionary = db.get_monster_combat(mon_id)
		if not found.is_empty():
			return found.duplicate(true)
	return {
		"id": mon_id,
		"display_name": mon_id,
		"ac": 10,
		"hp_range": [20, 20],
		"agi": 8,
		"attacks": [{"count": 1, "min_dmg": 3, "max_dmg": 6, "element": "physical"}],
	}


func _resolve_hostile_target(actor: CombatUnit, preferred_id: String) -> CombatUnit:
	if not preferred_id.is_empty():
		var pref: CombatUnit = get_unit_by_id(preferred_id)
		if pref != null and pref.is_alive():
			return pref
	if actor.side == CombatUnit.Side.ALLY:
		var reachable: CombatUnit = _find_first_reachable_enemy(actor)
		if reachable != null:
			return reachable
		var enemies: Array[CombatUnit] = get_living_enemies()
		return enemies[0] if not enemies.is_empty() else null
	return _pick_random_living_ally()


func _resolve_ally_target(actor: CombatUnit, preferred_id: String) -> CombatUnit:
	var pref: CombatUnit = get_unit_by_id(preferred_id)
	if pref != null and pref.is_alive() and pref.side == actor.side:
		return pref
	return actor


func _find_first_reachable_enemy(attacker: CombatUnit) -> CombatUnit:
	for eu: CombatUnit in enemy_units:
		if eu.is_alive() and damage_calc.can_reach_target(attacker, eu):
			return eu
	return null


func _pick_random_living_ally() -> CombatUnit:
	var living: Array[CombatUnit] = get_living_allies()
	if living.is_empty():
		return null
	return living[rng.randi() % living.size()]


func _resolve_best_race_tier(attacker: CombatUnit, target: CombatUnit) -> String:
	var best_tier: String = "-"
	var best_mult: float = 1.0
	for tag: String in target.race_tags:
		if attacker.race_multiplier_tiers.has(tag):
			var tier: String = String(attacker.race_multiplier_tiers[tag])
			var mult: float = damage_calc.get_race_multiplier(tier)
			if mult > best_mult:
				best_mult = mult
				best_tier = tier
	return best_tier


## SPEC-11: 기본 종족 배가 등급에 on_stat_calc + on_damage_calc의 race_mult_step 스텝을 가산한다.
func _resolve_effective_race_tier(attacker: CombatUnit, target: CombatUnit, phase_steps: Dictionary) -> String:
	var base_tier: String = _resolve_best_race_tier(attacker, target)
	var total_steps: int = int(attacker.mod_race_mult_step.get("all", 0)) + int(phase_steps.get("all", 0))
	var max_tag_step: int = 0
	for tag: String in target.race_tags:
		var t_key: String = tag.to_lower()
		var s: int = int(attacker.mod_race_mult_step.get(t_key, 0)) + int(phase_steps.get(t_key, 0))
		if s > max_tag_step:
			max_tag_step = s
	total_steps += max_tag_step
	if total_steps == 0:
		return base_tier
	return SkillModifierEngine.step_race_tier(base_tier, total_steps)


func _default_priority_for_action(action: String) -> int:
	match action:
		"quick", "flee_guaranteed":
			return PriorityTier.QUICK
		"defend", "barrier", "hide":
			return PriorityTier.BARRIER
		"slow":
			return PriorityTier.SLOW
		_:
			return PriorityTier.NORMAL


func _tr_engine_key(key: String) -> String:
	if key.is_empty():
		return ""
	var tr_s: String = TranslationServer.translate(key)
	return tr_s if not tr_s.is_empty() else key


func _snapshot_alive_map(targets: Array[CombatUnit]) -> Dictionary:
	var out: Dictionary = {}
	for t: CombatUnit in targets:
		if t != null:
			out[t.unit_id] = t.is_alive()
	return out


func _build_spell_log_entry(
	actor: CombatUnit,
	action_name: String,
	sp_def: Dictionary,
	res: Dictionary,
	alive_before: Dictionary
) -> Dictionary:
	var eff_type: String = String(sp_def.get("effect_type", ""))
	var params: Dictionary = sp_def.get("params", {}) as Dictionary if sp_def.get("params", null) is Dictionary else {}
	var target_results: Array = res.get("target_results", []) as Array if res.get("target_results", null) is Array else []

	var has_hit_roll: bool = false
	var hit_count: int = 0
	var outcomes: Array[Dictionary] = []
	var died_targets: Array[String] = []

	match eff_type:
		"element_damage":
			var total_dmg: int = 0
			var hit_targets: int = 0
			for tr_raw: Variant in target_results:
				if not (tr_raw is Dictionary):
					continue
				var tr: Dictionary = tr_raw as Dictionary
				var tid: String = String(tr.get("target_id", ""))
				var d_val: int = int(tr.get("damage", 0))
				if bool(tr.get("absorbed", false)) and d_val < 0:
					outcomes.append({"type": "absorb", "amount": -d_val})
				elif bool(tr.get("immune", false)):
					outcomes.append({"type": "immune"})
				elif d_val > 0:
					total_dmg += d_val
					hit_targets += 1
				if bool(alive_before.get(tid, false)) and not bool(tr.get("target_alive", true)):
					var u_dead: CombatUnit = get_unit_by_id(tid)
					var dead_name: String = u_dead.display_name if u_dead != null else tid
					if not dead_name.is_empty() and not died_targets.has(dead_name):
						died_targets.append(dead_name)
			if hit_targets > 0:
				has_hit_roll = true
				hit_count = hit_targets
				outcomes.insert(0, {"type": "damage", "amount": total_dmg})
			elif outcomes.is_empty():
				outcomes.append({"type": "no_effect"})
		"hp_heal":
			var h_amt: int = int(res.get("heal", 0))
			if h_amt > 0:
				outcomes.append({"type": "heal", "amount": h_amt})
			else:
				outcomes.append({"type": "no_effect"})
		"revive":
			var rev_amt: int = int(res.get("heal", 0))
			var revived_any: bool = false
			for tr_raw: Variant in target_results:
				if tr_raw is Dictionary and bool((tr_raw as Dictionary).get("revived", false)):
					revived_any = true
					break
			if revived_any:
				outcomes.append({"type": "revive", "amount": rev_amt})
			else:
				outcomes.append({"type": "no_effect"})
		"status_inflict":
			for tr_raw: Variant in target_results:
				if not (tr_raw is Dictionary):
					continue
				var tr: Dictionary = tr_raw as Dictionary
				var st_k: String = String(tr.get("status_id", ""))
				if bool(tr.get("applied", false)):
					outcomes.append({"type": "status_applied", "status_id": st_k})
				else:
					outcomes.append({"type": "status_resisted", "status_id": st_k})
			if outcomes.is_empty():
				outcomes.append({"type": "no_effect"})
		"status_cure":
			var cured_any: bool = false
			for tr_raw: Variant in target_results:
				if not (tr_raw is Dictionary):
					continue
				var cured_raw: Variant = (tr_raw as Dictionary).get("cured", [])
				if cured_raw is Array:
					for ck: Variant in (cured_raw as Array):
						outcomes.append({"type": "status_cured", "status_id": String(ck)})
						cured_any = true
			if not cured_any:
				outcomes.append({"type": "no_effect"})
		"buff_debuff":
			var mode: String = String(params.get("mode", "apply"))
			if mode == "clear_all":
				for tr_raw: Variant in target_results:
					if tr_raw is Dictionary:
						var tid_c: String = String((tr_raw as Dictionary).get("target_id", ""))
						var u_c: CombatUnit = get_unit_by_id(tid_c)
						outcomes.append({"type": "buff_cleared", "target_name": u_c.display_name if u_c != null else tid_c})
			else:
				var buff_id: String = String(params.get("buff_id", "ac")).to_lower()
				var delta_v: float = float(params.get("delta", -2.0))
				var is_buff: bool = (delta_v < 0.0) if buff_id == "ac" else (delta_v >= 0.0)
				outcomes.append({
					"type": "buff" if is_buff else "debuff",
					"stat": buff_id.to_upper(),
					"applied": not target_results.is_empty(),
				})
			if outcomes.is_empty():
				outcomes.append({"type": "no_effect"})
		"barrier_grant":
			var b_type: String = String(params.get("barrier_type", "breath")).to_upper()
			outcomes.append({"type": "buff", "stat": b_type, "applied": not target_results.is_empty()})
		"summon":
			var ok_sum: bool = bool(res.get("summoned", false))
			var sum_name: String = summon_unit.display_name if summon_unit != null else String(params.get("monster_id", ""))
			outcomes.append({"type": "summon", "success": ok_sum, "name": sum_name})
		"guaranteed_flee":
			outcomes.append({"type": "flee", "success": bool(res.get("fled", false))})
		_:
			outcomes.append({"type": "no_effect"})

	return {
		"actor_name": actor.display_name if actor != null else "",
		"action_name": action_name,
		"has_hit_roll": has_hit_roll,
		"hit_count": hit_count,
		"outcomes": outcomes,
		"died_targets": died_targets,
	}


func _emit_log(event_type: String, payload: Dictionary) -> void:
	var entry: Dictionary = payload.duplicate(true)
	entry["event"] = event_type
	entry["round"] = round_num
	combat_log_emitted.emit(entry)
