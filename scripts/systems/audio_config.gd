class_name AudioConfig
extends RefCounted

## 순수 RefCounted 오디오 정책·볼륨 변환·SFX/BGM 해석 및 MISS 피격음 억제기 (SPEC-14).
## SceneTree에 의존하지 않으므로 헤드리스 단위 테스트에서 단독 검증 가능하다.

const MIN_VOLUME_STEP: int = 0
const MAX_VOLUME_STEP: int = 10
const DEFAULT_VOLUME_STEP: int = 8
const MUTE_DB: float = -80.0

const BUS_MASTER: String = "Master"
const BUS_BGM: String = "BGM"
const BUS_SFX: String = "SFX"


## 볼륨 단계를 0..10 범위로 클램프한다.
static func clamp_volume_step(step: int) -> int:
	return clampi(step, MIN_VOLUME_STEP, MAX_VOLUME_STEP)


## 0..10 단계를 dB로 변환한다 (0 -> -80.0 dB 음소거, 1..10 -> linear_to_db(step / 10.0)).
static func step_to_db(step: int) -> float:
	var clamped: int = clamp_volume_step(step)
	if clamped <= 0:
		return MUTE_DB
	return linear_to_db(clampf(float(clamped) / float(MAX_VOLUME_STEP), 0.0, 1.0))


static func is_muted_step(step: int) -> bool:
	return clamp_volume_step(step) <= 0


static func make_default_audio_settings() -> Dictionary:
	return {
		"bgm_volume": DEFAULT_VOLUME_STEP,
		"sfx_volume": DEFAULT_VOLUME_STEP,
	}


## 세이브/입력 딕셔너리를 정규화한다 (누락 시 기본값 8, 8).
static func normalize_audio_settings(raw: Variant) -> Dictionary:
	var out: Dictionary = make_default_audio_settings()
	if not (raw is Dictionary):
		return out
	var d: Dictionary = raw as Dictionary
	if d.has("bgm_volume"):
		out["bgm_volume"] = clamp_volume_step(int(d["bgm_volume"]))
	if d.has("sfx_volume"):
		out["sfx_volume"] = clamp_volume_step(int(d["sfx_volume"]))
	return out


## 마을 BGM ID 해석 (마을별 오버라이드 -> audio.json defaults.town_bgm_id).
static func resolve_town_bgm_id(data_db: DataDB, town_bgm_override: String = "") -> String:
	var clean_override: String = town_bgm_override.strip_edges()
	if not clean_override.is_empty():
		return clean_override
	if data_db != null and data_db.is_loaded():
		var def_id: String = data_db.get_audio_default("town_bgm_id")
		if not def_id.is_empty():
			return def_id
	return "bgm_town_default"


## 던전 층 BGM ID 해석 (MapData floor bgm_id -> audio.json defaults.town_bgm_id).
static func resolve_floor_bgm_id(floor_id: int, data_db: DataDB = null) -> String:
	var floor_bgm: String = MapData.get_floor_bgm_id(floor_id)
	if not floor_bgm.is_empty():
		return floor_bgm
	return resolve_town_bgm_id(data_db)


## 전투 BGM ID 해석 (보스/몬스터 오버라이드 -> audio.json defaults.battle_bgm_id).
static func resolve_battle_bgm_id(data_db: DataDB, battle_bgm_override: String = "") -> String:
	var clean_override: String = battle_bgm_override.strip_edges()
	if not clean_override.is_empty():
		return clean_override
	if data_db != null and data_db.is_loaded():
		var def_id: String = data_db.get_audio_default("battle_bgm_id")
		if not def_id.is_empty():
			return def_id
	return "bgm_battle_default"


## 스킬(skills.json) 발동/피격 SFX ID 해석 (미지정 시 빈 문자열).
static func resolve_skill_sfx(skill_def: Dictionary) -> Dictionary:
	return {
		"cast_sfx_id": String(skill_def.get("cast_sfx_id", "")).strip_edges(),
		"hit_sfx_id": String(skill_def.get("hit_sfx_id", "")).strip_edges(),
	}


## 스펠(spells.json) 발동/피격 SFX ID 해석 (미지정 시 빈 문자열).
static func resolve_spell_sfx(spell_def: Dictionary) -> Dictionary:
	return {
		"cast_sfx_id": String(spell_def.get("cast_sfx_id", "")).strip_edges(),
		"hit_sfx_id": String(spell_def.get("hit_sfx_id", "")).strip_edges(),
	}


## 무기(items.json) 일반 공격 VFX/SFX 해석 (미지정 시 audio.json defaults 폴백).
static func resolve_weapon_attack_audio(weapon_def: Dictionary, data_db: DataDB) -> Dictionary:
	var def_vfx: String = data_db.get_audio_default("attack_vfx_id") if (data_db != null and data_db.is_loaded()) else "vfx_slash"
	var def_cast: String = data_db.get_audio_default("attack_cast_sfx_id") if (data_db != null and data_db.is_loaded()) else "sfx_attack_swing"
	var def_hit: String = data_db.get_audio_default("attack_hit_sfx_id") if (data_db != null and data_db.is_loaded()) else "sfx_attack_hit"

	var w_vfx: String = String(weapon_def.get("attack_vfx_id", "")).strip_edges()
	var w_cast: String = String(weapon_def.get("attack_cast_sfx_id", "")).strip_edges()
	var w_hit: String = String(weapon_def.get("attack_hit_sfx_id", "")).strip_edges()

	return {
		"attack_vfx_id": w_vfx if not w_vfx.is_empty() else def_vfx,
		"cast_sfx_id": w_cast if not w_cast.is_empty() else def_cast,
		"hit_sfx_id": w_hit if not w_hit.is_empty() else def_hit,
	}


## 캐릭터의 주무기(main_hand) 기준 일반 공격 VFX/SFX 해석.
static func resolve_character_attack_audio(ch: CharacterData, data_db: DataDB) -> Dictionary:
	var weapon_def: Dictionary = {}
	if ch != null and data_db != null and data_db.is_loaded():
		var main_inst: Dictionary = ch.get_equipped_instance("main_hand")
		var item_id: String = String(main_inst.get("item_id", ""))
		if not item_id.is_empty() and data_db.has_item(item_id):
			weapon_def = data_db.get_item(item_id)
	return resolve_weapon_attack_audio(weapon_def, data_db)


## 몬스터(monsters_combat.json) 일반 공격 VFX/SFX 해석 (미지정 시 audio.json defaults 폴백).
static func resolve_monster_attack_audio(monster_def: Dictionary, data_db: DataDB) -> Dictionary:
	var def_vfx: String = data_db.get_audio_default("attack_vfx_id") if (data_db != null and data_db.is_loaded()) else "vfx_slash"
	var def_cast: String = data_db.get_audio_default("attack_cast_sfx_id") if (data_db != null and data_db.is_loaded()) else "sfx_attack_swing"
	var def_hit: String = data_db.get_audio_default("attack_hit_sfx_id") if (data_db != null and data_db.is_loaded()) else "sfx_attack_hit"

	var m_vfx: String = String(monster_def.get("attack_vfx_id", "")).strip_edges()
	var m_cast: String = String(monster_def.get("attack_cast_sfx_id", "")).strip_edges()
	var m_hit: String = String(monster_def.get("attack_hit_sfx_id", "")).strip_edges()

	return {
		"attack_vfx_id": m_vfx if not m_vfx.is_empty() else def_vfx,
		"cast_sfx_id": m_cast if not m_cast.is_empty() else def_cast,
		"hit_sfx_id": m_hit if not m_hit.is_empty() else def_hit,
	}


## 단일 대상 피격 SFX 재생 여부 판정.
## - 회피(evaded == true) 또는 0 HIT / MISS(hits <= 0 && !effect_applied) 시 절대 재생하지 않는다.
static func should_play_hit_sfx(hits: int, evaded: bool = false, effect_applied: bool = false) -> bool:
	if evaded:
		return false
	return hits > 0 or effect_applied


## 광역/다중 대상 피격 SFX 재생 여부 판정 (대상 중 1명 이상 명중/적용 성공 시 1회 재생, 전원 MISS/회피 시 미재생).
static func should_play_multi_target_hit_sfx(target_results: Array) -> bool:
	for entry: Variant in target_results:
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry as Dictionary
		var evaded: bool = bool(d.get("evaded", false))
		var hits: int = int(d.get("hits_landed", d.get("hits", 0)))
		var eff_ok: bool = (
			bool(d.get("effect_applied", false))
			or int(d.get("damage", 0)) > 0
			or int(d.get("heal", 0)) > 0
			or bool(d.get("status_applied", false))
			or bool(d.get("applied", false))
			or bool(d.get("revived", false))
		)
		if should_play_hit_sfx(hits, evaded, eff_ok):
			return true
	return false
