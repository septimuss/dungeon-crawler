class_name DamageCalculator
extends RefCounted

## 전투 데미지·명중·사거리·속성·종족 배가 순수 도메인 계산기 (SPEC-10: C01, C03, C04).
## - 사거리 S/M/L 전열·후열 필터
## - 역방향 AC(음수 허용) 기반 다단 타수별 개별 명중 판정 (치명타 배율 배제)
## - 속성 공·방%(100% 무효, >100% 흡수) 및 종족 배가 데이터 테이블 파이프라인

## 종족 배가 배율표 (C04 — 데이터 테이블 분리)
const RACE_MULTIPLIER_TABLE: Dictionary = {
	"×": 0.5,
	"△": 0.75,
	"-": 1.0,
	"○": 1.5,
	"☆": 2.0,
	"S": 2.5,
	"!": 3.0,
}

const MIN_HIT_CHANCE_PCT: float = 5.0
const MAX_HIT_CHANCE_PCT: float = 95.0
const AMBUSH_HIT_BONUS: int = 8
const AMBUSH_DAMAGE_MULT: float = 1.5


## C01: 사거리 S/M/L 전열·후열 공격 가능 여부 판정 (SPEC-11 range_override 반영)
func can_reach_target(attacker: CombatUnit, target: CombatUnit, range_override: String = "") -> bool:
	if attacker == null or target == null:
		return false
	var range_tag: String = attacker.get_effective_range(range_override)
	match range_tag:
		"L":
			return true
		"M":
			# 공격자 전열 -> 대상 전열·후열 가능 / 공격자 후열 -> 대상 전열만 가능
			return attacker.is_front_row or target.is_front_row
		"S":
			# 공격자 전열 -> 대상 전열만 가능
			return attacker.is_front_row and target.is_front_row
		_:
			return attacker.is_front_row and target.is_front_row


## C03: 역방향 AC(음수 허용) 명중률 계산 (%)
func calc_hit_chance_pct(attacker: CombatUnit, target: CombatUnit, hit_bonus: int = 0) -> float:
	if attacker == null or target == null:
		return MIN_HIT_CHANCE_PCT
	var eff_ac: int = target.get_effective_ac()
	var eff_hit: int = (
		hit_bonus
		+ attacker.get_effective_hit_bonus()
		+ int(round(attacker.get_buff_value("hit")))
		+ int(attacker.level / 2)
		+ (AMBUSH_HIT_BONUS if attacker.is_hidden else 0)
	)
	var raw_pct: float = 50.0 + float(eff_ac + eff_hit) * 4.0
	return clampf(raw_pct, MIN_HIT_CHANCE_PCT, MAX_HIT_CHANCE_PCT)


## C03: 다단 타수(base_hits)별 개별 명중 판정 및 피해 합산 (치명타 배율 없음)
func resolve_physical_hits(
	attacker: CombatUnit,
	target: CombatUnit,
	base_hits: int,
	hit_bonus: int,
	base_dmg_min: int,
	base_dmg_max: int,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	var hits_attempted: int = maxi(1, base_hits)
	var r: RandomNumberGenerator = rng if rng != null else _make_default_rng()
	var hit_chance: float = calc_hit_chance_pct(attacker, target, hit_bonus)

	var lo: int = maxi(1, base_dmg_min)
	var hi: int = maxi(lo, base_dmg_max)
	var atk_buff: int = int(round(attacker.get_buff_value("atk"))) if attacker != null else 0
	var is_ambush: bool = attacker != null and attacker.is_hidden
	var is_guarding: bool = target != null and target.is_guarding

	var hits_landed: int = 0
	var total_damage: int = 0
	var per_hit_damages: Array[int] = []

	for _i: int in range(hits_attempted):
		var roll: float = r.randf() * 100.0
		if roll < hit_chance:
			hits_landed += 1
			var raw_hit: float = float(maxi(1, r.randi_range(lo, hi) + atk_buff))
			if is_ambush:
				raw_hit *= AMBUSH_DAMAGE_MULT
			if is_guarding:
				raw_hit *= 0.5
			var hit_dmg: int = maxi(1, int(round(raw_hit)))
			per_hit_damages.append(hit_dmg)
			total_damage += hit_dmg

	return {
		"hits_attempted": hits_attempted,
		"hits_landed": hits_landed,
		"total_damage": total_damage,
		"hit_chance_pct": hit_chance,
		"per_hit_damages": per_hit_damages,
	}


## C04: 종족 배가 등급 -> 배율 조회
func get_race_multiplier(race_tier: String) -> float:
	if RACE_MULTIPLIER_TABLE.has(race_tier):
		return float(RACE_MULTIPLIER_TABLE[race_tier])
	return 1.0


## C04: 속성 공·방%(100% 무효, >100% 흡수) 및 종족 배가 파이프라인
func apply_element_and_race_multipliers(
	raw_damage: float,
	element_id: String,
	attacker_elem_pct: float,
	target_elem_resist_pct: float,
	race_tier: String = "-"
) -> Dictionary:
	var race_mult: float = get_race_multiplier(race_tier)
	var attack_scale: float = maxf(0.0, 1.0 + attacker_elem_pct / 100.0)
	var scaled_dmg: float = maxf(0.0, raw_damage) * attack_scale * race_mult

	if is_equal_approx(target_elem_resist_pct, 100.0):
		return {
			"damage": 0,
			"absorbed": false,
			"immune": true,
			"element": element_id,
			"race_multiplier": race_mult,
		}

	if target_elem_resist_pct > 100.0:
		var absorb_ratio: float = (target_elem_resist_pct - 100.0) / 100.0
		var abs_heal: int = int(round(scaled_dmg * absorb_ratio))
		if scaled_dmg > 0.0 and abs_heal <= 0:
			abs_heal = 1
		return {
			"damage": -abs_heal,
			"absorbed": true,
			"immune": false,
			"element": element_id,
			"race_multiplier": race_mult,
		}

	var resist_factor: float = (100.0 - target_elem_resist_pct) / 100.0
	var final_dmg: int = maxi(0, int(round(scaled_dmg * resist_factor)))
	return {
		"damage": final_dmg,
		"absorbed": false,
		"immune": false,
		"element": element_id,
		"race_multiplier": race_mult,
	}


func _make_default_rng() -> RandomNumberGenerator:
	var r: RandomNumberGenerator = RandomNumberGenerator.new()
	r.randomize()
	return r
