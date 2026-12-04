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

	# 3. 선제/기습 판정 (C08: 경계 활성화 시 적 기습 원천 차단)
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
	_emit_log("summon_join", {"unit_id": su.unit_id, "name": su.display_name})
	return su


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
		cmd_copy["priority_tier"] = _default_priority_for_action(action)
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
		if action in ["attack", "ambush", "disarm", "steal", "skill"]:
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

	# 4. 턴 종료 맹독 데미지 & 상태이상 자연 회복 (C05)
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
	if action == "skill" and status_sys.has_status(actor, StatusSystem.StatusId.SILENCE):
		_emit_log("silenced", {"actor_id": actor.unit_id})
		return {"actor_id": actor.unit_id, "action": "silenced", "success": false}

	match action:
		"attack", "ambush":
			return _exec_physical_attack(actor, cmd, action == "ambush")
		"hide":
			return _exec_hide(actor, cmd)
		"defend":
			actor.is_guarding = true
			_emit_log("defend", {"actor_id": actor.unit_id})
			return {"actor_id": actor.unit_id, "action": "defend", "success": true}
		"disarm":
			return _exec_disarm(actor, cmd)
		"steal":
			return _exec_steal(actor, cmd)
		"barrier":
			var b_type: String = String(cmd.get("barrier_type", "drain"))
			var stacks: int = maxi(1, int(cmd.get("stacks", 1)))
			var target: CombatUnit = _resolve_ally_target(actor, String(cmd.get("target_id", actor.unit_id)))
			var total_stacks: int = status_sys.add_barrier(target, b_type, stacks)
			_emit_log("barrier_added", {"actor_id": actor.unit_id, "target_id": target.unit_id, "barrier_type": b_type, "stacks": total_stacks})
			return {"actor_id": actor.unit_id, "action": "barrier", "target_id": target.unit_id, "barrier_type": b_type, "stacks": total_stacks, "success": true}
		"skill":
			return _exec_skill(actor, cmd)
		"flee":
			var fled: bool = attempt_flee(false)
			return {"actor_id": actor.unit_id, "action": "flee", "success": fled}
		"flee_guaranteed":
			var fled_g: bool = attempt_flee(true)
			return {"actor_id": actor.unit_id, "action": "flee_guaranteed", "success": fled_g}
		_:
			return {"actor_id": actor.unit_id, "action": action, "success": false}


func _exec_physical_attack(actor: CombatUnit, cmd: Dictionary, is_ambush_cmd: bool) -> Dictionary:
	var target: CombatUnit = _resolve_hostile_target(actor, String(cmd.get("target_id", "")))
	if target == null:
		return {"actor_id": actor.unit_id, "action": "attack", "success": false, "reason": "no_target"}

	# 혼란(CONFUSE)/매료(CHARM) 시 대상 변조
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

	# C01: 사거리 필터 검사 (아군/적 모두 준수, 혼란/매료 예외)
	var check_range: bool = bool(cmd.get("check_range", true))
	if check_range and actor.side != target.side and not damage_calc.can_reach_target(actor, target):
		_emit_log("out_of_range", {"actor_id": actor.unit_id, "target_id": target.unit_id})
		return {"actor_id": actor.unit_id, "action": "attack", "target_id": target.unit_id, "success": false, "reason": "out_of_range"}

	var was_hidden: bool = actor.is_hidden
	var used_ambush: bool = is_ambush_cmd or was_hidden

	var hit_res: Dictionary = damage_calc.resolve_physical_hits(
		actor,
		target,
		actor.base_hits,
		int(cmd.get("hit_bonus", 0)),
		actor.base_dmg_min,
		actor.base_dmg_max,
		rng
	)
	var raw_total: int = int(hit_res.get("total_damage", 0))
	var elem_id: String = String(cmd.get("element", actor.attack_element))
	var atk_elem_pct: float = float(actor.element_attack_pct.get(elem_id, 0.0))
	var tgt_elem_res: float = float(target.element_resists.get(elem_id, 0.0))
	var race_tier: String = _resolve_best_race_tier(actor, target)

	var final_dmg: int = 0
	var absorbed: bool = false
	var immune: bool = false
	if raw_total > 0:
		var mult_res: Dictionary = damage_calc.apply_element_and_race_multipliers(
			float(raw_total),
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
	if was_hidden:
		actor.is_hidden = false

	var res: Dictionary = {
		"actor_id": actor.unit_id,
		"target_id": target.unit_id,
		"action": "ambush" if used_ambush else "attack",
		"ambush_bonus_applied": was_hidden,
		"hits_attempted": int(hit_res["hits_attempted"]),
		"hits_landed": int(hit_res["hits_landed"]),
		"damage": final_dmg,
		"absorbed": absorbed,
		"immune": immune,
		"target_alive": target.is_alive(),
		"success": int(hit_res["hits_landed"]) > 0,
	}
	_emit_log("physical_attack", res)
	return res


func _exec_hide(actor: CombatUnit, cmd: Dictionary) -> Dictionary:
	var guaranteed: bool = bool(cmd.get("guaranteed", false))
	var chance: float = clampf(50.0 + float(actor.get_effective_agi() + actor.luc) * 1.5, 25.0, 95.0)
	var ok: bool = guaranteed or ((rng.randf() * 100.0) < chance)
	if ok:
		actor.is_hidden = true
	var res: Dictionary = {
		"actor_id": actor.unit_id,
		"action": "hide",
		"success": ok,
		"is_hidden": actor.is_hidden,
	}
	_emit_log("hide", res)
	return res


func _exec_disarm(actor: CombatUnit, cmd: Dictionary) -> Dictionary:
	var target: CombatUnit = _resolve_hostile_target(actor, String(cmd.get("target_id", "")))
	var res: Dictionary = steal_sys.attempt_disarm(actor, target, rng)
	res["actor_id"] = actor.unit_id
	res["target_id"] = target.unit_id if target != null else ""
	res["action"] = "disarm"
	_emit_log("disarm", res)
	return res


func _exec_steal(actor: CombatUnit, cmd: Dictionary) -> Dictionary:
	var target: CombatUnit = _resolve_hostile_target(actor, String(cmd.get("target_id", "")))
	var res: Dictionary = steal_sys.attempt_steal(actor, target, party_inventory, rng)
	res["actor_id"] = actor.unit_id
	res["target_id"] = target.unit_id if target != null else ""
	res["action"] = "steal"
	_emit_log("steal", res)
	return res


func _exec_skill(actor: CombatUnit, cmd: Dictionary) -> Dictionary:
	var elem_id: String = String(cmd.get("element", "fire"))
	var power: float = float(cmd.get("power", 12.0))
	var target: CombatUnit = _resolve_hostile_target(actor, String(cmd.get("target_id", "")))
	if target == null:
		return {"actor_id": actor.unit_id, "action": "skill", "success": false}

	var atk_elem_pct: float = float(actor.element_attack_pct.get(elem_id, 0.0))
	var tgt_elem_res: float = float(target.element_resists.get(elem_id, 0.0))
	var race_tier: String = _resolve_best_race_tier(actor, target)
	var mult_res: Dictionary = damage_calc.apply_element_and_race_multipliers(power, elem_id, atk_elem_pct, tgt_elem_res, race_tier)

	var dmg: int = int(mult_res["damage"])
	if bool(mult_res["absorbed"]) and dmg < 0:
		target.heal(-dmg)
	elif dmg > 0:
		target.take_damage(dmg)

	var res: Dictionary = {
		"actor_id": actor.unit_id,
		"target_id": target.unit_id,
		"action": "skill",
		"element": elem_id,
		"damage": dmg,
		"absorbed": bool(mult_res["absorbed"]),
		"immune": bool(mult_res["immune"]),
		"success": true,
	}
	_emit_log("skill", res)
	return res


func _end_combat(final_outcome: String) -> void:
	if not is_active:
		return
	is_active = false
	outcome = final_outcome

	# C09: 전투 종료 시 소환수 자동 해제
	if summon_unit != null:
		unsummon_ally()

	# C06: 전투 종료 시 버프/디버프 초기화 & 파티원 상태 동기화
	for u: CombatUnit in ally_units:
		status_sys.clear_all_buffs(u)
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


func _emit_log(event_type: String, payload: Dictionary) -> void:
	var entry: Dictionary = payload.duplicate(true)
	entry["event"] = event_type
	entry["round"] = round_num
	combat_log_emitted.emit(entry)
