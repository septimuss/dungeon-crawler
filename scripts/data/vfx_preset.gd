class_name VFXPreset
extends Resource

## 데이터 주도 4x4 스프라이트 시트 VFX 프리셋 리소스.
## 텍스처, 프레임/FPS, 공용 셰이더(검은 배경 제거·HDR Glow), 스케일 펀치 및 보조 스파크 파라미터를 통합 관리한다.

@export_group("Sprite Sheet")
@export var texture: Texture2D
@export var fallback_texture_path: String = ""
@export var hframes: int = 4
@export var vframes: int = 4
@export var total_frames: int = 15
@export_range(1.0, 60.0, 1.0) var fps: float = 24.0
@export var base_scale: float = 1.0

@export_group("Shader & HDR Glow")
@export var use_additive: bool = true
@export var remove_black_bg: bool = false
@export_range(0.0, 0.5, 0.01) var black_cutoff: float = 0.05
@export_range(0.5, 5.0, 0.05) var hdr_boost: float = 1.8
@export_range(0.0, 1.0, 0.05) var glow_threshold: float = 0.5
@export var tint_color: Color = Color.WHITE

@export_group("Juice & Sparks")
@export var scale_punch: bool = true
@export var spawn_sparks: bool = true
@export var spark_color: Color = Color(1.0, 0.75, 0.3, 1.0)

static var _procedural_fallback_cache: Dictionary = {}


func get_duration() -> float:
	var safe_frames: int = maxi(1, total_frames)
	return float(safe_frames) / maxf(1.0, fps)


func is_using_fallback_texture() -> bool:
	if texture != null:
		return false
	if not fallback_texture_path.is_empty():
		if ResourceLoader.exists(fallback_texture_path) or FileAccess.file_exists(fallback_texture_path):
			return false
	return true


func resolve_texture() -> Texture2D:
	if texture != null:
		return texture

	if not fallback_texture_path.is_empty():
		if ResourceLoader.exists(fallback_texture_path):
			var loaded: Resource = load(fallback_texture_path)
			if loaded is Texture2D:
				return loaded as Texture2D
		elif FileAccess.file_exists(fallback_texture_path):
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(fallback_texture_path))
			if img != null and not img.is_empty():
				return ImageTexture.create_from_image(img)

	return _get_or_build_procedural_sheet(spark_color, maxi(1, hframes), maxi(1, vframes))


static func _get_or_build_procedural_sheet(accent: Color, cols: int, rows: int) -> Texture2D:
	var key: String = "%s_%dx%d" % [accent.to_html(false), cols, rows]
	if _procedural_fallback_cache.has(key):
		return _procedural_fallback_cache[key] as Texture2D

	var cell_size: int = 96
	var width: int = cols * cell_size
	var height: int = rows * cell_size
	var img: Image = Image.create(width, height, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 1.0))

	var total: int = maxi(1, cols * rows)
	var half_cell: float = float(cell_size) * 0.5
	var max_radius: float = half_cell * 0.88

	for frame_idx: int in range(total):
		var col: int = frame_idx % cols
		var row: int = int(frame_idx / cols)
		var ox: int = col * cell_size
		var oy: int = row * cell_size

		# 마지막 프레임은 소멸 빈 프레임 (검은 배경 유지)
		if frame_idx == total - 1 and total > 1:
			continue

		var t: float = float(frame_idx) / float(maxi(1, total - 2))
		var envelope: float = sin(t * PI)
		var expand: float = lerpf(0.28, 1.0, pow(t, 0.65))
		var ring_r: float = max_radius * expand
		var ring_thickness: float = max_radius * lerpf(0.32, 0.14, t)
		var core_r: float = max_radius * lerpf(0.42, 0.12, t)

		for py: int in range(cell_size):
			var dy: float = (float(py) + 0.5) - half_cell
			for px: int in range(cell_size):
				var dx: float = (float(px) + 0.5) - half_cell
				var dist: float = sqrt(dx * dx + dy * dy)
				if dist > max_radius:
					continue

				var angle: float = atan2(dy, dx)
				var rays: float = 0.72 + 0.28 * pow(absf(cos(angle * 4.0 + t * 1.4)), 2.0)

				var core_val: float = clampf(1.0 - dist / maxf(1.0, core_r), 0.0, 1.0)
				core_val = core_val * core_val * (1.0 - t * 0.55)

				var ring_dist: float = absf(dist - ring_r)
				var ring_val: float = clampf(1.0 - ring_dist / maxf(1.0, ring_thickness), 0.0, 1.0)
				ring_val = ring_val * ring_val * rays * envelope

				var intensity: float = clampf(core_val * 1.15 + ring_val * 0.95, 0.0, 1.0)
				if intensity <= 0.004:
					continue

				var c: Color = accent.lerp(Color.WHITE, clampf(core_val * 0.95 + intensity * 0.35, 0.0, 1.0))
				var out_r: float = clampf(c.r * intensity, 0.0, 1.0)
				var out_g: float = clampf(c.g * intensity, 0.0, 1.0)
				var out_b: float = clampf(c.b * intensity, 0.0, 1.0)
				img.set_pixel(ox + px, oy + py, Color(out_r, out_g, out_b, 1.0))

	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_procedural_fallback_cache[key] = tex
	return tex
