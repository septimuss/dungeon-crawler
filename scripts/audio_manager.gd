class_name AudioManager
extends Node

## 프로젝트 오디오 도메인 관리자 (SPEC-14, Autoload 금지 — scenes/main.tscn 직속 노드).
## - BGM 자동 리피트(Ogg/MP3 loop + finished 시그널 폴백) 및 짧은 크로스페이드(0.30초)
## - SFX 8슬롯 동시 재생 풀 (SFX 버스) 및 파일 부재 시 무음 안전 폴백
## - BGM/SFX 10단계(0..10) 버스 볼륨/음소거 제어 및 GameState 모드/층 자동 동기화

signal bgm_changed(bgm_id: String)
signal sfx_triggered(sfx_id: String)
signal volumes_changed(bgm_step: int, sfx_step: int)

const SFX_POOL_SIZE: int = 8
const DEFAULT_BGM_FADE_DURATION: float = 0.30
const MAX_SFX_HISTORY: int = 32

@export var game_state: GameState
@export_range(0.0, 1.0, 0.05) var bgm_fade_duration: float = DEFAULT_BGM_FADE_DURATION

var current_bgm_id: String = ""
var bgm_volume_step: int = AudioConfig.DEFAULT_VOLUME_STEP
var sfx_volume_step: int = AudioConfig.DEFAULT_VOLUME_STEP

var _bgm_player: AudioStreamPlayer = null
var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_rr_cursor: int = 0
var _bgm_should_loop: bool = true
var _bgm_fade_tween: Tween = null
var _sfx_history: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_audio_buses()
	_build_players()
	apply_volumes(bgm_volume_step, sfx_volume_step)
	_connect_game_state()
	_sync_bgm_for_current_state()


func _exit_tree() -> void:
	_bgm_should_loop = false
	_kill_bgm_tween()
	if _bgm_player != null:
		_bgm_player.stop()
		_bgm_player.stream = null
	for p: AudioStreamPlayer in _sfx_pool:
		if p != null:
			p.stop()
			p.stream = null


func _ensure_audio_buses() -> void:
	for bus_name: String in [AudioConfig.BUS_BGM, AudioConfig.BUS_SFX]:
		if AudioServer.get_bus_index(bus_name) < 0:
			var new_idx: int = AudioServer.bus_count
			AudioServer.add_bus(new_idx)
			AudioServer.set_bus_name(new_idx, bus_name)
			AudioServer.set_bus_send(new_idx, StringName(AudioConfig.BUS_MASTER))


func _build_players() -> void:
	if _bgm_player == null:
		_bgm_player = AudioStreamPlayer.new()
		_bgm_player.name = "BgmPlayer"
		_bgm_player.bus = StringName(AudioConfig.BUS_BGM)
		_bgm_player.process_mode = Node.PROCESS_MODE_ALWAYS
		if not _bgm_player.finished.is_connected(_on_bgm_finished):
			_bgm_player.finished.connect(_on_bgm_finished)
		add_child(_bgm_player)

	if _sfx_pool.is_empty():
		for i: int in range(SFX_POOL_SIZE):
			var p: AudioStreamPlayer = AudioStreamPlayer.new()
			p.name = "SfxPlayer_%d" % i
			p.bus = StringName(AudioConfig.BUS_SFX)
			p.process_mode = Node.PROCESS_MODE_ALWAYS
			add_child(p)
			_sfx_pool.append(p)


func _connect_game_state() -> void:
	if game_state == null:
		return
	if not game_state.mode_changed.is_connected(_on_mode_changed):
		game_state.mode_changed.connect(_on_mode_changed)
	if not game_state.floor_changed.is_connected(_on_floor_changed):
		game_state.floor_changed.connect(_on_floor_changed)


func _sync_bgm_for_current_state() -> void:
	if game_state == null:
		return
	match game_state.current_mode:
		GameState.Mode.TOWN:
			play_town_bgm()
		GameState.Mode.EXPLORE, GameState.Mode.EVENT, GameState.Mode.CAMP:
			play_floor_bgm(game_state.current_floor)
		GameState.Mode.COMBAT:
			play_battle_bgm()


func _on_mode_changed(new_mode: GameState.Mode) -> void:
	match new_mode:
		GameState.Mode.TOWN:
			play_town_bgm()
		GameState.Mode.EXPLORE:
			if game_state != null:
				play_floor_bgm(game_state.current_floor)
		GameState.Mode.COMBAT:
			play_battle_bgm()
		GameState.Mode.CAMP, GameState.Mode.EVENT:
			# 캠프·이벤트 중에는 현재 층 BGM을 끊지 않고 유지한다.
			pass


func _on_floor_changed(new_floor: int) -> void:
	if game_state == null:
		return
	if game_state.current_mode in [GameState.Mode.EXPLORE, GameState.Mode.EVENT, GameState.Mode.CAMP]:
		play_floor_bgm(new_floor)


func _on_bgm_finished() -> void:
	if not _bgm_should_loop or current_bgm_id.is_empty() or _bgm_player == null:
		return
	if _bgm_player.stream != null:
		_bgm_player.play()


func play_town_bgm(town_bgm_override: String = "") -> bool:
	var db: DataDB = _get_data_db()
	var bgm_id: String = AudioConfig.resolve_town_bgm_id(db, town_bgm_override)
	return play_bgm(bgm_id)


func play_floor_bgm(floor_id: int) -> bool:
	var db: DataDB = _get_data_db()
	var bgm_id: String = AudioConfig.resolve_floor_bgm_id(floor_id, db)
	return play_bgm(bgm_id)


func play_battle_bgm(battle_bgm_override: String = "") -> bool:
	var db: DataDB = _get_data_db()
	var bgm_id: String = AudioConfig.resolve_battle_bgm_id(db, battle_bgm_override)
	return play_bgm(bgm_id)


## BGM 재생 (동일 트랙 재생 중이면 재시작 생략, 트랙 변경 시 짧은 페이드 후 전환).
func play_bgm(bgm_id: String, force_restart: bool = false, fade_override: float = -1.0) -> bool:
	var clean_id: String = bgm_id.strip_edges()
	if clean_id.is_empty():
		return false

	_ensure_audio_buses()
	_build_players()

	if not force_restart and clean_id == current_bgm_id:
		if _bgm_player != null and _bgm_player.playing:
			return true
		if _bgm_player != null and _bgm_player.stream == null:
			# 파일 부재로 무음 상태이지만 논리 BGM ID는 이미 동일 트랙으로 설정됨
			return false

	var db: DataDB = _get_data_db()
	var reg: AssetRegistry = _get_asset_registry()
	var path: String = db.get_bgm_path(clean_id) if (db != null and db.is_loaded()) else ""
	var stream: AudioStream = reg.load_audio_stream(path) if (reg != null and not path.is_empty()) else null

	current_bgm_id = clean_id
	_bgm_should_loop = true
	bgm_changed.emit(current_bgm_id)

	if stream == null:
		_kill_bgm_tween()
		if _bgm_player != null and _bgm_player.playing:
			_bgm_player.stop()
		if _bgm_player != null:
			_bgm_player.stream = null
		return false

	_enable_stream_loop(stream)
	var fade_dur: float = bgm_fade_duration if fade_override < 0.0 else fade_override

	if _bgm_player.playing and fade_dur > 0.0 and is_inside_tree():
		_kill_bgm_tween()
		var half_dur: float = maxf(0.05, fade_dur * 0.5)
		_bgm_fade_tween = create_tween()
		_bgm_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_bgm_fade_tween.tween_property(_bgm_player, "volume_db", -24.0, half_dur)
		_bgm_fade_tween.tween_callback(func() -> void:
			if _bgm_player != null and current_bgm_id == clean_id:
				_bgm_player.stream = stream
				_bgm_player.play()
		)
		_bgm_fade_tween.tween_property(_bgm_player, "volume_db", 0.0, half_dur)
	else:
		_kill_bgm_tween()
		_bgm_player.volume_db = 0.0
		_bgm_player.stream = stream
		_bgm_player.play()
	return true


func stop_bgm(fade_dur: float = 0.0) -> void:
	_bgm_should_loop = false
	current_bgm_id = ""
	if _bgm_player == null:
		return
	_kill_bgm_tween()
	if fade_dur > 0.0 and _bgm_player.playing and is_inside_tree():
		_bgm_fade_tween = create_tween()
		_bgm_fade_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_bgm_fade_tween.tween_property(_bgm_player, "volume_db", -40.0, fade_dur)
		_bgm_fade_tween.tween_callback(func() -> void:
			if _bgm_player != null:
				_bgm_player.stop()
				_bgm_player.volume_db = 0.0
		)
	else:
		_bgm_player.stop()
		_bgm_player.volume_db = 0.0


## SFX 풀(8슬롯) 재생. 파일이 없더라도 안전하게 무음 처리하고 호출 이력을 기록한다.
func play_sfx(sfx_id: String) -> bool:
	var clean_id: String = sfx_id.strip_edges()
	if clean_id.is_empty():
		return false

	_ensure_audio_buses()
	_build_players()

	_sfx_history.append(clean_id)
	if _sfx_history.size() > MAX_SFX_HISTORY:
		_sfx_history.remove_at(0)
	sfx_triggered.emit(clean_id)

	var db: DataDB = _get_data_db()
	var reg: AssetRegistry = _get_asset_registry()
	var path: String = db.get_sfx_path(clean_id) if (db != null and db.is_loaded()) else ""
	var stream: AudioStream = reg.load_audio_stream(path) if (reg != null and not path.is_empty()) else null
	if stream == null:
		return false

	var player: AudioStreamPlayer = _acquire_sfx_player()
	if player == null:
		return false
	player.stream = stream
	player.volume_db = 0.0
	player.play()
	return true


func play_test_sfx() -> bool:
	var db: DataDB = _get_data_db()
	var test_id: String = db.get_audio_default("attack_hit_sfx_id") if (db != null and db.is_loaded()) else "sfx_attack_hit"
	if test_id.is_empty():
		test_id = "sfx_attack_hit"
	return play_sfx(test_id)


func apply_volumes(bgm_step: int, sfx_step: int) -> void:
	_ensure_audio_buses()
	bgm_volume_step = AudioConfig.clamp_volume_step(bgm_step)
	sfx_volume_step = AudioConfig.clamp_volume_step(sfx_step)

	_apply_bus_volume(AudioConfig.BUS_BGM, bgm_volume_step)
	_apply_bus_volume(AudioConfig.BUS_SFX, sfx_volume_step)
	volumes_changed.emit(bgm_volume_step, sfx_volume_step)


func set_bgm_volume_step(step: int) -> void:
	apply_volumes(step, sfx_volume_step)


func set_sfx_volume_step(step: int, with_preview: bool = false) -> void:
	apply_volumes(bgm_volume_step, step)
	if with_preview and sfx_volume_step > 0:
		play_test_sfx()


func get_bgm_volume_step() -> int:
	return bgm_volume_step


func get_sfx_volume_step() -> int:
	return sfx_volume_step


func get_sfx_pool_size() -> int:
	return _sfx_pool.size()


func clear_sfx_history() -> void:
	_sfx_history.clear()


func get_sfx_history() -> Array[String]:
	return _sfx_history.duplicate()


func to_dict() -> Dictionary:
	return {
		"bgm_volume": bgm_volume_step,
		"sfx_volume": sfx_volume_step,
	}


func from_dict(raw: Variant) -> void:
	var norm: Dictionary = AudioConfig.normalize_audio_settings(raw)
	apply_volumes(int(norm["bgm_volume"]), int(norm["sfx_volume"]))


func _apply_bus_volume(bus_name: String, step: int) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	var muted: bool = AudioConfig.is_muted_step(step)
	AudioServer.set_bus_mute(idx, muted)
	AudioServer.set_bus_volume_db(idx, AudioConfig.step_to_db(step))


func _acquire_sfx_player() -> AudioStreamPlayer:
	if _sfx_pool.is_empty():
		return null
	for p: AudioStreamPlayer in _sfx_pool:
		if not p.playing:
			return p
	var chosen: AudioStreamPlayer = _sfx_pool[_sfx_rr_cursor % _sfx_pool.size()]
	_sfx_rr_cursor = (_sfx_rr_cursor + 1) % _sfx_pool.size()
	return chosen


func _enable_stream_loop(stream: AudioStream) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true


func _kill_bgm_tween() -> void:
	if _bgm_fade_tween != null and _bgm_fade_tween.is_running():
		_bgm_fade_tween.kill()
	_bgm_fade_tween = null


func _get_data_db() -> DataDB:
	return game_state.data_db if game_state != null else null


func _get_asset_registry() -> AssetRegistry:
	return game_state.asset_registry if game_state != null else null
