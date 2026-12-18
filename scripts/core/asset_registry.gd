class_name AssetRegistry
extends RefCounted

## 논리 ID 기반 에셋 로더 및 안전 폴백 레지스트리.
## - 텍스처/오디오 누락 시 크래시 없이 플레이스홀더 Texture2D 또는 null(무음)을 반환하고 최초 1회만 경고한다.
## - 고해상도 2D 기조(use_pixel_filter = false, LINEAR_WITH_MIPMAPS)를 준수한다.

const TEXTURE_EXTENSIONS: Array[String] = ["png", "webp", "jpg"]
const PBR_TEXTURE_EXTENSIONS: Array[String] = ["png", "jpg"]
const AUDIO_EXTENSIONS: Array[String] = ["ogg", "wav", "mp3"]
const FALLBACK_COLOR: Color = Color(0.28, 0.20, 0.34, 1.0)

var use_pixel_filter: bool = false

var _texture_cache: Dictionary = {}
var _ui_texture_cache: Dictionary = {}
var _entity_icon_cache: Dictionary = {}
var _audio_cache: Dictionary = {}
var _vfx_scene_cache: Dictionary = {}
var _vfx_preset_cache: Dictionary = {}
var _static_module_mesh_cache: Dictionary = {}
var _prop_scene_cache: Dictionary = {}
var _pbr_material_cache: Dictionary = {}
var _missing_logged: Dictionary = {}
var _fallback_texture: ImageTexture = null


func get_texture(category: String, asset_id: String, allow_null: bool = false) -> Texture2D:
	var cache_key: String = "%s:%s" % [category, asset_id]
	if _texture_cache.has(cache_key):
		var cached: Variant = _texture_cache[cache_key]
		if cached is Texture2D:
			return cached as Texture2D
		return null if allow_null else _get_fallback_texture()

	var loaded: Texture2D = _resolve_texture(category, asset_id)
	if loaded != null:
		_texture_cache[cache_key] = loaded
		return loaded

	_texture_cache[cache_key] = null
	_log_missing_once("tex:" + cache_key, "AssetRegistry: 텍스처를 찾을 수 없습니다 (category='%s', id='%s')." % [category, asset_id])
	return null if allow_null else _get_fallback_texture()


func get_audio(category: String, asset_id: String) -> AudioStream:
	var cache_key: String = "%s:%s" % [category, asset_id]
	if _audio_cache.has(cache_key):
		var cached: Variant = _audio_cache[cache_key]
		return cached as AudioStream if cached is AudioStream else null

	var loaded: AudioStream = _resolve_audio(category, asset_id)
	if loaded != null:
		_audio_cache[cache_key] = loaded
		return loaded

	_audio_cache[cache_key] = null
	_log_missing_once("audio:" + cache_key, "AssetRegistry: 오디오를 찾을 수 없습니다 (category='%s', id='%s')." % [category, asset_id])
	return null


## SPEC-14: 명시적 리소스 경로 기반 오디오 안전 폴백 로더 (파일 부재 시 최초 1회 경고 후 null 반환).
func load_audio_stream(path: String) -> AudioStream:
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty():
		return null

	var cache_key: String = "path:%s" % clean_path
	if _audio_cache.has(cache_key):
		var cached: Variant = _audio_cache[cache_key]
		return cached as AudioStream if cached is AudioStream else null

	if ResourceLoader.exists(clean_path):
		var res: Resource = load(clean_path)
		if res is AudioStream:
			_audio_cache[cache_key] = res
			return res as AudioStream

	_audio_cache[cache_key] = null
	_log_missing_once("audio_path:" + clean_path, "AssetRegistry: 오디오 파일을 찾을 수 없습니다 (path='%s')." % clean_path)
	return null


## SPEC-15: VFX 씬(PackedScene) 안전 폴백 로더 (누락/타입 불일치 시 경로당 최초 1회 경고 후 null 반환).
func load_vfx_scene(path: String) -> PackedScene:
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty():
		return null

	if _vfx_scene_cache.has(clean_path):
		var cached: Variant = _vfx_scene_cache[clean_path]
		return cached as PackedScene if cached is PackedScene else null

	if ResourceLoader.exists(clean_path):
		var res: Resource = load(clean_path)
		if res is PackedScene:
			_vfx_scene_cache[clean_path] = res
			return res as PackedScene

	_vfx_scene_cache[clean_path] = null
	_log_missing_once("vfx_scene:" + clean_path, "AssetRegistry: VFX 씬을 찾을 수 없거나 타입이 잘못되었습니다 (path='%s')." % clean_path)
	return null


## SPEC-15: VFXPreset 리소스 안전 폴백 로더 (누락/타입 불일치 시 경로당 최초 1회 경고 후 null 반환).
func load_vfx_preset(path: String) -> VFXPreset:
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty():
		return null

	if _vfx_preset_cache.has(clean_path):
		var cached: Variant = _vfx_preset_cache[clean_path]
		return cached as VFXPreset if cached is VFXPreset else null

	if ResourceLoader.exists(clean_path):
		var res: Resource = load(clean_path)
		if res is VFXPreset:
			_vfx_preset_cache[clean_path] = res
			return res as VFXPreset

	_vfx_preset_cache[clean_path] = null
	_log_missing_once("vfx_preset:" + clean_path, "AssetRegistry: VFXPreset을 찾을 수 없거나 타입이 잘못되었습니다 (path='%s')." % clean_path)
	return null


## SPEC-16: 명시적 경로 기반 공용 UI 텍스처 안전 폴백 로더 (PNG 미존재 시 경로당 최초 1회 경고 후 null 반환).
func load_ui_texture(path: String) -> Texture2D:
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty():
		return null

	if _ui_texture_cache.has(clean_path):
		var cached: Variant = _ui_texture_cache[clean_path]
		return cached as Texture2D if cached is Texture2D else null

	if ResourceLoader.exists(clean_path):
		var res: Resource = load(clean_path)
		if res is Texture2D:
			_ui_texture_cache[clean_path] = res
			return res as Texture2D
	elif FileAccess.file_exists(clean_path):
		var img: Image = Image.load_from_file(ProjectSettings.globalize_path(clean_path))
		if img != null and not img.is_empty():
			if not use_pixel_filter and not img.has_mipmaps():
				img.generate_mipmaps()
			var img_tex: ImageTexture = ImageTexture.create_from_image(img)
			_ui_texture_cache[clean_path] = img_tex
			return img_tex

	_ui_texture_cache[clean_path] = null
	_log_missing_once("ui_tex:" + clean_path, "AssetRegistry: UI 텍스처를 찾을 수 없습니다 (path='%s')." % clean_path)
	return null


func has_logged_missing_ui_texture(path: String) -> bool:
	return _missing_logged.has("ui_tex:" + path.strip_edges())


## SPEC-18: 선택적 엔티티 아이콘 로더 (직업/종족/성별/성향 등 칩 아이콘용, 미존재 시 경고 없이 null 안전 폴백).
func load_entity_icon(category: String, entity_id: String) -> Texture2D:
	var clean_cat: String = category.strip_edges().trim_prefix("/").trim_suffix("/")
	var clean_id: String = entity_id.strip_edges()
	if clean_cat.is_empty() or clean_id.is_empty():
		return null

	var cache_key: String = "%s:%s" % [clean_cat, clean_id]
	if _entity_icon_cache.has(cache_key):
		var cached: Variant = _entity_icon_cache[cache_key]
		return cached as Texture2D if cached is Texture2D else null

	for ext: String in TEXTURE_EXTENSIONS:
		var candidates: Array[String] = [
			"res://assets/ui/icons/%s/%s.%s" % [clean_cat, clean_id, ext],
			"res://assets/icons/%s/%s.%s" % [clean_cat, clean_id, ext],
			"res://assets/ui/%s/%s.%s" % [clean_cat, clean_id, ext],
		]
		for path: String in candidates:
			if ResourceLoader.exists(path):
				var res: Resource = load(path)
				if res is Texture2D:
					_entity_icon_cache[cache_key] = res
					return res as Texture2D
			elif FileAccess.file_exists(path):
				var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
				if img != null and not img.is_empty():
					if not use_pixel_filter and not img.has_mipmaps():
						img.generate_mipmaps()
					var img_tex: ImageTexture = ImageTexture.create_from_image(img)
					_entity_icon_cache[cache_key] = img_tex
					return img_tex

	_entity_icon_cache[cache_key] = null
	return null


## SPEC-20: 정적 3D 경계 모듈(.glb/.tscn) 안전 메시 로더.
## - 미존재·빈 경로 시 에러 없이 null 반환.
## - 단일 MeshInstance3D, 루트까지 항등 Transform3D, skin == null 조건 만족 시 mesh 캐시 후 반환.
## - 조건 불일치 시 경로당 최초 1회 push_warning 후 null 반환하며 임시 노드는 즉시 free()한다.
func load_static_module_mesh(path: String) -> Mesh:
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty():
		return null

	if _static_module_mesh_cache.has(clean_path):
		var cached: Variant = _static_module_mesh_cache[clean_path]
		return cached as Mesh if cached is Mesh else null

	if not ResourceLoader.exists(clean_path):
		_static_module_mesh_cache[clean_path] = null
		return null

	var res: Resource = load(clean_path)
	if not (res is PackedScene):
		_static_module_mesh_cache[clean_path] = null
		_log_missing_once(
			"static_module_mesh:" + clean_path,
			"AssetRegistry: 정적 3D 모듈 리소스가 PackedScene이 아닙니다 (path='%s')." % clean_path
		)
		return null

	var root_node: Node = (res as PackedScene).instantiate()
	if root_node == null:
		_static_module_mesh_cache[clean_path] = null
		_log_missing_once(
			"static_module_mesh:" + clean_path,
			"AssetRegistry: 정적 3D 모듈 씬을 인스턴스화할 수 없습니다 (path='%s')." % clean_path
		)
		return null

	var mesh_nodes: Array[MeshInstance3D] = []
	_collect_mesh_instances(root_node, mesh_nodes)

	if mesh_nodes.size() != 1:
		root_node.free()
		_static_module_mesh_cache[clean_path] = null
		_log_missing_once(
			"static_module_mesh:" + clean_path,
			"AssetRegistry: 정적 3D 모듈은 단일 MeshInstance3D만 포함해야 합니다 (path='%s', count=%d)." % [clean_path, mesh_nodes.size()]
		)
		return null

	var part: MeshInstance3D = mesh_nodes[0]
	if part.mesh == null:
		root_node.free()
		_static_module_mesh_cache[clean_path] = null
		_log_missing_once(
			"static_module_mesh:" + clean_path,
			"AssetRegistry: 정적 3D 모듈 MeshInstance3D에 메시가 비어 있습니다 (path='%s')." % clean_path
		)
		return null

	if part.skin != null:
		root_node.free()
		_static_module_mesh_cache[clean_path] = null
		_log_missing_once(
			"static_module_mesh:" + clean_path,
			"AssetRegistry: 정적 3D 모듈은 스킨(Skin)이 없어야 합니다 (path='%s')." % clean_path
		)
		return null

	var identity_ok: bool = true
	var cur: Node = part
	while cur != null:
		if cur is Node3D:
			if not (cur as Node3D).transform.is_equal_approx(Transform3D.IDENTITY):
				identity_ok = false
				break
		if cur == root_node:
			break
		cur = cur.get_parent()

	if not identity_ok:
		root_node.free()
		_static_module_mesh_cache[clean_path] = null
		_log_missing_once(
			"static_module_mesh:" + clean_path,
			"AssetRegistry: 정적 3D 모듈의 루트~메시 경로에 비항등 변환이 포함되어 있습니다 (path='%s')." % clean_path
		)
		return null

	var extracted_mesh: Mesh = part.mesh
	root_node.free()
	_static_module_mesh_cache[clean_path] = extracted_mesh
	return extracted_mesh


func has_logged_static_module_warning(path: String) -> bool:
	return _missing_logged.has("static_module_mesh:" + path.strip_edges())


## SPEC-21: 이벤트 3D 랜드마크 등 개별 씬(.glb/.tscn) 안전 로더.
## - 빈 경로 또는 미존재 파일 시 경고 없이 null 캐시/반환(폴백 절차적 프롭 전환 허용).
## - PackedScene이 아닌 잘못된 리소스 지정 시 최초 1회 경고 후 null 반환.
func load_prop_scene(path: String) -> PackedScene:
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty():
		return null

	if _prop_scene_cache.has(clean_path):
		var cached: Variant = _prop_scene_cache[clean_path]
		return cached as PackedScene if cached is PackedScene else null

	if not ResourceLoader.exists(clean_path):
		_prop_scene_cache[clean_path] = null
		return null

	var res: Resource = load(clean_path)
	if res is PackedScene:
		_prop_scene_cache[clean_path] = res
		return res as PackedScene

	_prop_scene_cache[clean_path] = null
	_log_missing_once(
		"prop_scene:" + clean_path,
		"AssetRegistry: 3D 프롭 씬 리소스가 PackedScene이 아닙니다 (path='%s')." % clean_path
	)
	return null


func has_logged_prop_scene_warning(path: String) -> bool:
	return _missing_logged.has("prop_scene:" + path.strip_edges())


## SPEC-24 / SPEC-28: 바이옴 2K PBR 공유 재질 캐시 로더 (Diffuse sRGB + OpenGL Normal +Y + Roughness RED).
## - base_path 기준 _diff / _nor_gl / _rough 에 대해 .png -> .jpg 순으로 ResourceLoader.exists() 탐색.
## - _diff 미존재·빈 경로 시 경고 스팸 없이 null 캐시/반환(호출부 기존 재질 안전 폴백).
## - use_triplanar (기본 true; 하위 호환 키 triplanar 지원)가 false일 때 표준 UV1(1:1) 매핑을 사용한다.
## - 동일 config 키에 대해 단일 StandardMaterial3D 인스턴스를 공유한다.
func load_pbr_material(config: Dictionary) -> StandardMaterial3D:
	var base_path: String = String(config.get("base_path", "")).strip_edges()
	if base_path.is_empty():
		return null

	var normal_scale: float = float(config.get("normal_scale", 0.80))
	var triplanar: bool = bool(config.get("use_triplanar", config.get("triplanar", true)))
	var triplanar_scale: float = maxf(float(config.get("triplanar_scale", 1.8)), 0.05)
	var triplanar_sharpness: float = maxf(float(config.get("triplanar_sharpness", 4.0)), 0.01)
	var uv1_scale: Vector3 = Vector3.ONE
	var raw_uv1: Variant = config.get("uv1_scale", Vector3.ONE)
	if raw_uv1 is Vector3:
		uv1_scale = raw_uv1 as Vector3
	elif raw_uv1 is Vector2:
		var uv2: Vector2 = raw_uv1 as Vector2
		uv1_scale = Vector3(uv2.x, uv2.y, 1.0)
	var cull_mode: int = int(config.get("cull_mode", BaseMaterial3D.CULL_DISABLED))
	var metallic_val: float = clampf(float(config.get("metallic", 0.0)), 0.0, 1.0)

	var cache_key: String = "%s|ns=%.4f|tp=%d|ts=%.4f|tsh=%.4f|uv=%.4f,%.4f,%.4f|cm=%d|met=%.3f|px=%d" % [
		base_path,
		normal_scale,
		1 if triplanar else 0,
		triplanar_scale,
		triplanar_sharpness,
		uv1_scale.x,
		uv1_scale.y,
		uv1_scale.z,
		cull_mode,
		metallic_val,
		1 if use_pixel_filter else 0,
	]
	if _pbr_material_cache.has(cache_key):
		var cached: Variant = _pbr_material_cache[cache_key]
		return cached as StandardMaterial3D if cached is StandardMaterial3D else null

	var albedo_tex: Texture2D = _load_pbr_map_texture(base_path, "_diff", false)
	if albedo_tex == null:
		_pbr_material_cache[cache_key] = null
		return null

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = albedo_tex
	mat.albedo_color = Color.WHITE
	mat.metallic = metallic_val
	mat.cull_mode = cull_mode as BaseMaterial3D.CullMode
	mat.texture_filter = (
		BaseMaterial3D.TEXTURE_FILTER_NEAREST if use_pixel_filter
		else BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	)
	mat.texture_repeat = true

	var normal_tex: Texture2D = _load_pbr_map_texture(base_path, "_nor_gl", true)
	if normal_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = normal_tex
		mat.normal_scale = normal_scale

	var rough_tex: Texture2D = _load_pbr_map_texture(base_path, "_rough", false)
	if rough_tex != null:
		mat.roughness = 1.0
		mat.roughness_texture = rough_tex
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	else:
		mat.roughness = 0.86

	if triplanar:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE / triplanar_scale
		mat.uv1_triplanar_sharpness = triplanar_sharpness
	else:
		mat.uv1_triplanar = false
		mat.uv1_world_triplanar = false
		mat.uv1_scale = uv1_scale

	_pbr_material_cache[cache_key] = mat
	return mat


func _load_pbr_map_texture(base_path: String, suffix: String, is_normal: bool) -> Texture2D:
	for ext: String in PBR_TEXTURE_EXTENSIONS:
		var path: String = "%s%s.%s" % [base_path, suffix, ext]
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is Texture2D:
				return res as Texture2D

	for ext: String in PBR_TEXTURE_EXTENSIONS:
		var path: String = "%s%s.%s" % [base_path, suffix, ext]
		if FileAccess.file_exists(path):
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			if img != null and not img.is_empty():
				if not use_pixel_filter and not img.has_mipmaps():
					img.generate_mipmaps(is_normal)
				return ImageTexture.create_from_image(img)
	return null


func _collect_mesh_instances(node: Node, out_nodes: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		out_nodes.append(node as MeshInstance3D)
	for child: Node in node.get_children():
		_collect_mesh_instances(child, out_nodes)


func get_recommended_texture_filter() -> CanvasItem.TextureFilter:
	return (
		CanvasItem.TEXTURE_FILTER_NEAREST if use_pixel_filter
		else CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	)


func clear_cache() -> void:
	_texture_cache.clear()
	_ui_texture_cache.clear()
	_entity_icon_cache.clear()
	_audio_cache.clear()
	_vfx_scene_cache.clear()
	_vfx_preset_cache.clear()
	_static_module_mesh_cache.clear()
	_prop_scene_cache.clear()
	_pbr_material_cache.clear()
	_missing_logged.clear()


func has_logged_missing(kind: String, category: String, asset_id: String) -> bool:
	return _missing_logged.has("%s:%s:%s" % [kind, category, asset_id])


func _resolve_texture(category: String, asset_id: String) -> Texture2D:
	if asset_id.is_empty():
		return null

	var candidates: Array[String] = _build_texture_candidates(category, asset_id)
	for path: String in candidates:
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is Texture2D:
				return res as Texture2D
		elif FileAccess.file_exists(path):
			var img: Image = Image.load_from_file(ProjectSettings.globalize_path(path))
			if img != null and not img.is_empty():
				if not use_pixel_filter and not img.has_mipmaps():
					img.generate_mipmaps()
				return ImageTexture.create_from_image(img)
	return null


func _resolve_audio(category: String, asset_id: String) -> AudioStream:
	if asset_id.is_empty():
		return null

	var candidates: Array[String] = _build_audio_candidates(category, asset_id)
	for path: String in candidates:
		if ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is AudioStream:
				return res as AudioStream
	return null


func _build_texture_candidates(category: String, asset_id: String) -> Array[String]:
	var paths: Array[String] = []
	var clean_cat: String = category.strip_edges().trim_prefix("/").trim_suffix("/")
	var clean_id: String = asset_id.strip_edges()

	for ext: String in TEXTURE_EXTENSIONS:
		if clean_cat.is_empty():
			paths.append("res://assets/textures/%s.%s" % [clean_id, ext])
			paths.append("res://assets/%s.%s" % [clean_id, ext])
		else:
			paths.append("res://assets/textures/%s/%s.%s" % [clean_cat, clean_id, ext])
			paths.append("res://assets/%s/%s.%s" % [clean_cat, clean_id, ext])
	return paths


func _build_audio_candidates(category: String, asset_id: String) -> Array[String]:
	var paths: Array[String] = []
	var clean_cat: String = category.strip_edges().trim_prefix("/").trim_suffix("/")
	var clean_id: String = asset_id.strip_edges()

	for ext: String in AUDIO_EXTENSIONS:
		if clean_cat.is_empty():
			paths.append("res://assets/audio/%s.%s" % [clean_id, ext])
		else:
			paths.append("res://assets/audio/%s/%s.%s" % [clean_cat, clean_id, ext])
			paths.append("res://assets/%s/%s.%s" % [clean_cat, clean_id, ext])
	return paths


func _get_fallback_texture() -> ImageTexture:
	if _fallback_texture != null:
		return _fallback_texture

	var img: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(FALLBACK_COLOR)
	if not use_pixel_filter:
		img.generate_mipmaps()
	_fallback_texture = ImageTexture.create_from_image(img)
	return _fallback_texture


func _log_missing_once(log_key: String, message: String) -> void:
	if _missing_logged.has(log_key):
		return
	_missing_logged[log_key] = true
	push_warning(message)
