class_name BaseVFX
extends SkillVfxBase

## 공용 재사용 스프라이트 시트 VFX 씬 스크립트.
## VFXPreset을 받아 공용 셰이더(mix/add), 프레임 순차 재생, 스케일 펀치,
## HDR 발광 보조 스파크 파티클을 자동 실행하고 종료 후 queue_free()한다.

signal playback_finished()

const SHADER_MIX_PATH: String = "res://vfx/shaders/vfx_master.gdshader"
const SHADER_ADD_PATH: String = "res://vfx/shaders/vfx_master_add.gdshader"

static var _shader_mix: Shader = null
static var _shader_add: Shader = null
static var _spark_texture: GradientTexture2D = null

@onready var sprite: Sprite2D = $Sprite2D
@onready var particles: GPUParticles2D = $GPUParticles2D

var _current_preset: VFXPreset = null
var _shader_mat: ShaderMaterial = null
var _frame_tween: Tween = null
var _punch_tween: Tween = null
var _play_generation: int = 0
var _auto_free_enabled: bool = true
var _current_frame_count: int = 15


func _ready() -> void:
	super._ready()
	_ensure_nodes()


func _ensure_nodes() -> void:
	if sprite == null:
		sprite = get_node_or_null("Sprite2D") as Sprite2D
	if particles == null:
		particles = get_node_or_null("GPUParticles2D") as GPUParticles2D


func play_preset(preset: VFXPreset, auto_free: bool = true) -> void:
	_ensure_nodes()
	_stop_active_tweens()

	var resolved_preset: VFXPreset = preset if preset != null else VFXPreset.new()
	_current_preset = resolved_preset
	_auto_free_enabled = auto_free
	_play_generation += 1
	var gen: int = _play_generation

	var h_frames: int = maxi(1, resolved_preset.hframes)
	var v_frames: int = maxi(1, resolved_preset.vframes)
	var max_cells: int = h_frames * v_frames
	_current_frame_count = clampi(resolved_preset.total_frames, 1, max_cells)
	var duration: float = float(_current_frame_count) / maxf(1.0, resolved_preset.fps)
	var base_vec: Vector2 = Vector2.ONE * maxf(0.05, resolved_preset.base_scale)

	# 1. Sprite2D 및 공용 셰이더 세팅
	if sprite != null:
		sprite.texture = resolved_preset.resolve_texture()
		sprite.hframes = h_frames
		sprite.vframes = v_frames
		sprite.frame = 0
		sprite.centered = true
		sprite.visible = true
		apply_preset_shader(resolved_preset)

		# 2. 프레임 순차 재생 Tween (0 .. total_frames - 1)
		_frame_tween = create_tween()
		_frame_tween.tween_method(_set_frame_progress, 0.0, 1.0, duration)
		_frame_tween.finished.connect(func() -> void:
			if _play_generation == gen and is_instance_valid(sprite):
				sprite.visible = false
		)

		# 3. 탄력 있는 스케일 펀치 (초기 0.08초 동안 0.65 -> 1.15 -> 1.0)
		if resolved_preset.scale_punch:
			sprite.scale = base_vec * 0.65
			var up_time: float = minf(0.04, duration * 0.25)
			var settle_time: float = minf(0.04, duration * 0.25)
			_punch_tween = create_tween()
			_punch_tween.tween_property(sprite, "scale", base_vec * 1.15, up_time) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			_punch_tween.tween_property(sprite, "scale", base_vec, settle_time) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
		else:
			sprite.scale = base_vec

	# 4. 보조 HDR 스파크 파티클
	var spark_life: float = 0.0
	if particles != null:
		if resolved_preset.spawn_sparks:
			_configure_sparks(resolved_preset)
			particles.visible = true
			particles.one_shot = true
			particles.explosiveness = 0.85
			particles.restart()
			particles.emitting = true
			spark_life = particles.lifetime
		else:
			particles.emitting = false
			particles.visible = false

	# 5. 스프라이트 + 파티클 모두 종료된 뒤 자동 소멸
	var total_lifetime: float = maxf(duration, spark_life) + 0.08
	if is_inside_tree():
		var timer: SceneTreeTimer = get_tree().create_timer(total_lifetime)
		timer.timeout.connect(func() -> void:
			if _play_generation != gen or not is_instance_valid(self):
				return
			playback_finished.emit()
			if _auto_free_enabled:
				queue_free()
		)
	elif _auto_free_enabled:
		queue_free()


func apply_preset_shader(preset: VFXPreset) -> void:
	_ensure_nodes()
	if sprite == null or preset == null:
		return

	var target_shader: Shader = _get_master_shader(preset.use_additive)
	if _shader_mat == null:
		_shader_mat = ShaderMaterial.new()
	if _shader_mat.shader != target_shader:
		_shader_mat.shader = target_shader

	_shader_mat.set_shader_parameter("remove_black_bg", preset.remove_black_bg)
	_shader_mat.set_shader_parameter("black_cutoff", preset.black_cutoff)
	_shader_mat.set_shader_parameter("hdr_boost", preset.hdr_boost)
	_shader_mat.set_shader_parameter("glow_threshold", preset.glow_threshold)
	_shader_mat.set_shader_parameter("tint_color", preset.tint_color)
	sprite.material = _shader_mat


## 프리뷰 씬 등에서 재생 중 실시간 슬라이더·체크박스 값을 즉시 반영한다.
func update_live_preset(preset: VFXPreset) -> void:
	if preset == null:
		return
	_current_preset = preset
	apply_preset_shader(preset)
	if sprite != null and (_punch_tween == null or not _punch_tween.is_running()):
		sprite.scale = Vector2.ONE * maxf(0.05, preset.base_scale)
	if particles != null and particles.process_material is ParticleProcessMaterial:
		var pmat: ParticleProcessMaterial = particles.process_material as ParticleProcessMaterial
		pmat.color = _make_hdr_spark_color(preset)


func _on_play(color: Color, duration: float) -> void:
	var temp_preset: VFXPreset = VFXPreset.new()
	temp_preset.tint_color = color
	temp_preset.spark_color = color
	temp_preset.fps = float(temp_preset.total_frames) / maxf(0.05, duration)
	play_preset(temp_preset, false)


func _set_frame_progress(t: float) -> void:
	if sprite == null or not is_instance_valid(sprite):
		return
	var max_frame: int = mini(_current_frame_count - 1, maxi(0, sprite.hframes * sprite.vframes - 1))
	var frame_idx: int = clampi(int(floorf(t * float(_current_frame_count))), 0, max_frame)
	sprite.frame = frame_idx


func _configure_sparks(preset: VFXPreset) -> void:
	if particles == null:
		return

	var scale_factor: float = maxf(0.35, preset.base_scale)
	var pmat: ParticleProcessMaterial = ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pmat.emission_sphere_radius = 16.0 * scale_factor
	pmat.direction = Vector3(0.0, -0.25, 0.0)
	pmat.spread = 180.0
	pmat.initial_velocity_min = 120.0 * scale_factor
	pmat.initial_velocity_max = 280.0 * scale_factor
	pmat.gravity = Vector3(0.0, 150.0, 0.0)
	pmat.damping_min = 90.0
	pmat.damping_max = 170.0
	pmat.scale_min = 0.22 * scale_factor
	pmat.scale_max = 0.56 * scale_factor

	var scale_curve: Curve = Curve.new()
	scale_curve.add_point(Vector2(0.0, 1.0))
	scale_curve.add_point(Vector2(0.65, 0.55))
	scale_curve.add_point(Vector2(1.0, 0.0))
	var scale_tex: CurveTexture = CurveTexture.new()
	scale_tex.curve = scale_curve
	pmat.scale_curve = scale_tex

	var alpha_grad: Gradient = Gradient.new()
	alpha_grad.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	alpha_grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.85),
		Color(1.0, 1.0, 1.0, 0.0),
	])
	var alpha_tex: GradientTexture1D = GradientTexture1D.new()
	alpha_tex.gradient = alpha_grad
	pmat.color_ramp = alpha_tex

	pmat.color = _make_hdr_spark_color(preset)

	var add_canvas_mat: CanvasItemMaterial = CanvasItemMaterial.new()
	add_canvas_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	particles.material = add_canvas_mat
	particles.process_material = pmat
	particles.texture = _get_spark_texture()
	particles.amount = 24
	particles.lifetime = 0.52


func _make_hdr_spark_color(preset: VFXPreset) -> Color:
	var hdr_mult: float = maxf(1.0, preset.hdr_boost)
	var sc: Color = preset.spark_color
	return Color(sc.r * hdr_mult, sc.g * hdr_mult, sc.b * hdr_mult, sc.a)


func _stop_active_tweens() -> void:
	if _frame_tween != null and _frame_tween.is_running():
		_frame_tween.kill()
	_frame_tween = null
	if _punch_tween != null and _punch_tween.is_running():
		_punch_tween.kill()
	_punch_tween = null


static func _get_master_shader(use_additive: bool) -> Shader:
	if use_additive:
		if _shader_add == null:
			_shader_add = load(SHADER_ADD_PATH) as Shader
		return _shader_add
	if _shader_mix == null:
		_shader_mix = load(SHADER_MIX_PATH) as Shader
	return _shader_mix


static func _get_spark_texture() -> GradientTexture2D:
	if _spark_texture != null:
		return _spark_texture

	var grad: Gradient = Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 1.0, 1.0, 1.0),
		Color(1.0, 1.0, 1.0, 0.75),
		Color(1.0, 1.0, 1.0, 0.0),
	])

	var tex: GradientTexture2D = GradientTexture2D.new()
	tex.width = 24
	tex.height = 24
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	tex.gradient = grad

	_spark_texture = tex
	return _spark_texture
