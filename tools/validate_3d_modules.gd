extends SceneTree

## SPEC-20 / SPEC-21 / SPEC-22 / SPEC-25 / SPEC-27 / BIOME-01 헤드리스 3D 모듈(.glb) 다중 바이옴 규격 검수 러너.
## 실행:
##   godot --headless --path . --script res://tools/validate_3d_modules.gd
##   godot --headless --path . --script res://tools/validate_3d_modules.gd -- --biome dungeon
## - 기본 바이옴은 "forest"이며 res://assets/models/<biome>/ 하위 폴더 또는 .glb가 없으면 SKIP 메시지와 함께 exit code 0 종료.
## - 파일명 접두사별(bank*, tree*, corner*, canopy*, prop*, vault*, event*, decor*) Model Contract +
##   모든 서페이스의 UV(ARRAY_TEX_UV) 및 재질 슬롯(surface_get_material != null)을 엄격 검증한다.

const DEFAULT_BIOME: String = "forest"
const TARGET_ROOT_DIR: String = "res://assets/models"
const HEADROOM_CUT_Y: float = 2.10
const MAX_CORRIDOR_PROTRUSION: float = 0.401
const MAX_HALF_WIDTH_X: float = 1.001
const BRANCH_PROTRUSION_THRESHOLD: float = 0.4
const MIN_UPPER_BRANCH_Y: float = 2.3
const BANK_TARGET_WIDTH: float = 2.0
const BANK_WIDTH_EPS: float = 0.002

const CORNER_MAX_PROTRUSION: float = 0.45
const CORNER_MAX_EXTENT_XZ: float = 1.2
const CANOPY_MIN_POS_Y: float = -0.5
const PROP_MAX_SIZE_Y: float = 1.2
const PROP_MAX_SIZE_X: float = 1.0
const PROP_MAX_SIZE_Z: float = 0.6
const PROP_LANTERN_MAX_SIZE_X: float = 0.45
const PROP_LANTERN_MAX_SIZE_Y: float = 0.65
const PROP_LANTERN_MAX_SIZE_Z: float = 0.32
const PROP_LANTERN_MAX_PROTRUSION: float = 0.28
const VAULT_TARGET_WIDTH: float = 2.0
const VAULT_WIDTH_EPS: float = 0.02
const VAULT_MIN_POS_Y: float = 1.80
const VAULT_MAX_END_Y: float = 2.60
const VAULT_MIN_SIZE_Z: float = 0.05
const VAULT_MAX_SIZE_Z: float = 0.60
const EVENT_MAX_SIZE_XZ: float = 1.2
const EVENT_MAX_SIZE_Y: float = 2.2
const DECOR_MAX_SIZE_XZ: float = 1.2
const DECOR_MAX_SIZE_Y: float = 2.2


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var biome_name: String = _parse_biome_arg()
	var target_dir: String = "%s/%s" % [TARGET_ROOT_DIR, biome_name]
	print("=== SPEC-20 / SPEC-21 / SPEC-22 / SPEC-25 / SPEC-27 3D Module Contract Validator (biome=%s) ===" % biome_name)

	var glb_paths: Array[String] = []
	_collect_glb_files(target_dir, glb_paths)
	glb_paths.sort()

	if glb_paths.is_empty():
		print("SKIP: No 3D modules under %s" % target_dir)
		quit(0)
		return

	var registry: AssetRegistry = AssetRegistry.new()
	var failures: Array[String] = []

	for path: String in glb_paths:
		var file_failures: Array[String] = _validate_module(path, registry)
		for msg: String in file_failures:
			failures.append(msg)

	registry.clear_cache()

	if failures.is_empty():
		print("OK: Validated %d 3D module(s) under %s (0 violations)." % [glb_paths.size(), target_dir])
		quit(0)
	else:
		printerr("FAIL: %d violation(s) found across %d module(s):" % [failures.size(), glb_paths.size()])
		for msg: String in failures:
			printerr("  - %s" % msg)
		quit(1)


func _parse_biome_arg() -> String:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var resolved: String = DEFAULT_BIOME
	var i: int = 0
	while i < args.size():
		var token: String = String(args[i]).strip_edges()
		if token == "--biome" and i + 1 < args.size():
			resolved = String(args[i + 1]).strip_edges()
			i += 2
			continue
		if token.begins_with("--biome="):
			resolved = token.substr(8).strip_edges()
		i += 1
	resolved = resolved.trim_prefix("/").trim_suffix("/")
	if resolved.is_empty():
		return DEFAULT_BIOME
	return resolved


func _collect_glb_files(dir_path: String, out_paths: Array[String]) -> void:
	var dir: DirAccess = DirAccess.open(dir_path)
	if dir == null:
		return

	dir.list_dir_begin()
	while true:
		var entry: String = dir.get_next()
		if entry.is_empty():
			break
		if entry.begins_with("."):
			continue
		var full_path: String = "%s/%s" % [dir_path, entry]
		if dir.current_is_dir():
			_collect_glb_files(full_path, out_paths)
		elif entry.to_lower().ends_with(".glb"):
			out_paths.append(full_path)
	dir.list_dir_end()


func _validate_module(path: String, registry: AssetRegistry) -> Array[String]:
	var file_name: String = path.get_file().to_lower()

	if file_name.begins_with("event"):
		return _validate_event_scene(path, registry)
	if file_name.begins_with("decor"):
		return _validate_decor_module(path, registry)
	if file_name.begins_with("corner"):
		return _validate_corner_module(path, registry)
	if file_name.begins_with("canopy"):
		return _validate_canopy_module(path, registry)
	if file_name.begins_with("prop"):
		return _validate_prop_module(path, registry)
	if file_name.begins_with("vault"):
		return _validate_vault_module(path, registry)

	return _validate_bank_or_tree_module(path, registry, file_name.begins_with("bank"))


func _validate_mesh_uv_and_materials(path: String, mesh: Mesh) -> Array[String]:
	var errors: Array[String] = []
	var surface_count: int = mesh.get_surface_count()
	if surface_count < 1:
		errors.append("%s: mesh has 0 surfaces" % path)
		return errors

	for s: int in range(surface_count):
		var arrays: Array = mesh.surface_get_arrays(s)
		if arrays.size() <= Mesh.ARRAY_TEX_UV:
			errors.append("%s: surface %d missing ARRAY_TEX_UV slot" % [path, s])
		else:
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var uvs_raw: Variant = arrays[Mesh.ARRAY_TEX_UV]
			if not (uvs_raw is PackedVector2Array):
				errors.append("%s: surface %d has null/non-PackedVector2Array UV channel" % [path, s])
			else:
				var uvs: PackedVector2Array = uvs_raw as PackedVector2Array
				if verts.is_empty() or uvs.size() != verts.size():
					errors.append(
						"%s: surface %d UV count mismatch (uvs=%d, verts=%d)" % [path, s, uvs.size(), verts.size()]
					)
		if mesh.surface_get_material(s) == null:
			errors.append("%s: surface %d has no assigned material (surface_get_material == null)" % [path, s])
	return errors


func _validate_bank_or_tree_module(path: String, registry: AssetRegistry, is_bank: bool) -> Array[String]:
	var errors: Array[String] = []
	var mesh: Mesh = registry.load_static_module_mesh(path)
	if mesh == null:
		errors.append(
			"%s: AssetRegistry.load_static_module_mesh() returned null (must be single non-skinned MeshInstance3D with identity transform)" % path
		)
		return errors

	errors.append_array(_validate_mesh_uv_and_materials(path, mesh))

	var box: AABB = mesh.get_aabb()
	if is_bank:
		var width_err: float = absf(box.size.x - BANK_TARGET_WIDTH)
		if not (width_err < BANK_WIDTH_EPS):
			errors.append(
				"%s: bank width %.5fm violates |size.x - %.1f| < %.3f (delta=%.5f)"
				% [path, box.size.x, BANK_TARGET_WIDTH, BANK_WIDTH_EPS, width_err]
			)
		if not (box.position.y < 0.0):
			errors.append(
				"%s: bank aabb.position.y=%.5fm must be < 0.0 (ground embed required)"
				% [path, box.position.y]
			)

	var scan: Dictionary = _scan_mesh_headroom(mesh)
	if not bool(scan["valid_faces"]):
		errors.append("%s: invalid triangle face buffer (vertex_count=%d)" % [path, int(scan["vertex_count"])])
		return errors

	var has_low_sample: bool = bool(scan["has_low_sample"])
	var max_d: float = float(scan["max_d"])
	var max_x: float = float(scan["max_x"])
	var bad_branch_count: int = int(scan["bad_branch_count"])

	if has_low_sample:
		if not (max_d < MAX_CORRIDOR_PROTRUSION):
			errors.append(
				"%s: corridor protrusion below Y=%.2fm is max_d=%.5fm (must be < %.3fm)"
				% [path, HEADROOM_CUT_Y, max_d, MAX_CORRIDOR_PROTRUSION]
			)
		if not (max_x <= MAX_HALF_WIDTH_X):
			errors.append(
				"%s: lateral half-width below Y=%.2fm is max_x=%.5fm (must be <= %.3fm)"
				% [path, HEADROOM_CUT_Y, max_x, MAX_HALF_WIDTH_X]
			)

	if bad_branch_count > 0:
		errors.append(
			"%s: %d upper vertex/vertices with Y>=%.2fm and -z>%.2fm violate Y>%.2fm (min_y=%.5fm, max_branch_d=%.4fm)"
			% [
				path,
				bad_branch_count,
				HEADROOM_CUT_Y,
				BRANCH_PROTRUSION_THRESHOLD,
				MIN_UPPER_BRANCH_Y,
				float(scan["min_bad_branch_y"]),
				float(scan["max_branch_protrusion"]),
			]
		)

	if errors.is_empty():
		print(
			"[OK] %s | size=(%.4f, %.4f, %.4f) min_y=%.4f | Y<2.10: max_d=%.4f max_x=%.4f | tris=%d | surfs=%d uv+mat=OK"
			% [
				path,
				box.size.x,
				box.size.y,
				box.size.z,
				box.position.y,
				max_d if has_low_sample else 0.0,
				max_x,
				int(scan["tri_count"]),
				mesh.get_surface_count(),
			]
		)

	return errors


func _validate_corner_module(path: String, registry: AssetRegistry) -> Array[String]:
	var errors: Array[String] = []
	var mesh: Mesh = registry.load_static_module_mesh(path)
	if mesh == null:
		errors.append("%s: corner module failed AssetRegistry.load_static_module_mesh()" % path)
		return errors

	errors.append_array(_validate_mesh_uv_and_materials(path, mesh))

	var box: AABB = mesh.get_aabb()
	if box.size.x > CORNER_MAX_EXTENT_XZ:
		errors.append("%s: corner box.size.x=%.4fm exceeds %.2fm" % [path, box.size.x, CORNER_MAX_EXTENT_XZ])
	if box.size.z > CORNER_MAX_EXTENT_XZ:
		errors.append("%s: corner box.size.z=%.4fm exceeds %.2fm" % [path, box.size.z, CORNER_MAX_EXTENT_XZ])

	var scan: Dictionary = _scan_mesh_headroom(mesh)
	if not bool(scan["valid_faces"]):
		errors.append("%s: corner has invalid triangle face buffer" % path)
		return errors
	if bool(scan["has_low_sample"]) and not (float(scan["max_d"]) < CORNER_MAX_PROTRUSION):
		errors.append(
			"%s: corner protrusion below Y=%.2fm is max_d=%.4fm (must be < %.2fm)"
			% [path, HEADROOM_CUT_Y, float(scan["max_d"]), CORNER_MAX_PROTRUSION]
		)

	if errors.is_empty():
		print(
			"[OK] %s [corner] | size=(%.4f, %.4f, %.4f) min_y=%.4f | Y<2.10: max_d=%.4f | tris=%d | surfs=%d uv+mat=OK"
			% [
				path,
				box.size.x,
				box.size.y,
				box.size.z,
				box.position.y,
				float(scan["max_d"]) if bool(scan["has_low_sample"]) else 0.0,
				int(scan["tri_count"]),
				mesh.get_surface_count(),
			]
		)
	return errors


func _validate_canopy_module(path: String, registry: AssetRegistry) -> Array[String]:
	var errors: Array[String] = []
	var mesh: Mesh = registry.load_static_module_mesh(path)
	if mesh == null:
		errors.append("%s: canopy module failed AssetRegistry.load_static_module_mesh()" % path)
		return errors

	errors.append_array(_validate_mesh_uv_and_materials(path, mesh))

	var box: AABB = mesh.get_aabb()
	var faces: PackedVector3Array = mesh.get_faces()
	if faces.size() < 3 or faces.size() % 3 != 0:
		errors.append("%s: canopy mesh is empty or invalid (vertex_count=%d)" % [path, faces.size()])
	if box.position.y < CANOPY_MIN_POS_Y:
		errors.append("%s: canopy box.position.y=%.4fm must be >= %.2fm" % [path, box.position.y, CANOPY_MIN_POS_Y])

	if errors.is_empty():
		print(
			"[OK] %s [canopy] | size=(%.4f, %.4f, %.4f) min_y=%.4f | tris=%d | surfs=%d uv+mat=OK"
			% [path, box.size.x, box.size.y, box.size.z, box.position.y, faces.size() / 3, mesh.get_surface_count()]
		)
	return errors


func _validate_prop_module(path: String, registry: AssetRegistry) -> Array[String]:
	var errors: Array[String] = []
	var mesh: Mesh = registry.load_static_module_mesh(path)
	if mesh == null:
		errors.append("%s: prop module failed AssetRegistry.load_static_module_mesh()" % path)
		return errors

	errors.append_array(_validate_mesh_uv_and_materials(path, mesh))

	var box: AABB = mesh.get_aabb()
	var file_name: String = path.get_file().to_lower()
	if box.size.y > PROP_MAX_SIZE_Y:
		errors.append("%s: prop box.size.y=%.4fm exceeds %.2fm" % [path, box.size.y, PROP_MAX_SIZE_Y])
	if box.size.x > PROP_MAX_SIZE_X:
		errors.append("%s: prop box.size.x=%.4fm exceeds %.2fm" % [path, box.size.x, PROP_MAX_SIZE_X])
	if box.size.z > PROP_MAX_SIZE_Z:
		errors.append("%s: prop box.size.z=%.4fm exceeds %.2fm" % [path, box.size.z, PROP_MAX_SIZE_Z])
	if file_name.begins_with("prop_lantern"):
		if box.size.x > PROP_LANTERN_MAX_SIZE_X:
			errors.append("%s: wall lantern box.size.x=%.4fm exceeds %.2fm" % [path, box.size.x, PROP_LANTERN_MAX_SIZE_X])
		if box.size.y > PROP_LANTERN_MAX_SIZE_Y:
			errors.append("%s: wall lantern box.size.y=%.4fm exceeds %.2fm" % [path, box.size.y, PROP_LANTERN_MAX_SIZE_Y])
		if box.size.z > PROP_LANTERN_MAX_SIZE_Z:
			errors.append("%s: wall lantern box.size.z=%.4fm exceeds %.2fm" % [path, box.size.z, PROP_LANTERN_MAX_SIZE_Z])
		var lantern_protrusion: float = -box.position.z
		if lantern_protrusion > PROP_LANTERN_MAX_PROTRUSION:
			errors.append("%s: wall lantern protrusion -min_z=%.4fm exceeds %.2fm" % [path, lantern_protrusion, PROP_LANTERN_MAX_PROTRUSION])

	if errors.is_empty():
		print(
			"[OK] %s [prop] | size=(%.4f, %.4f, %.4f) min_y=%.4f | tris=%d | surfs=%d uv+mat=OK"
			% [path, box.size.x, box.size.y, box.size.z, box.position.y, mesh.get_faces().size() / 3, mesh.get_surface_count()]
		)
	return errors


func _validate_vault_module(path: String, registry: AssetRegistry) -> Array[String]:
	var errors: Array[String] = []
	var mesh: Mesh = registry.load_static_module_mesh(path)
	if mesh == null:
		errors.append("%s: vault module failed AssetRegistry.load_static_module_mesh()" % path)
		return errors

	errors.append_array(_validate_mesh_uv_and_materials(path, mesh))

	var box: AABB = mesh.get_aabb()
	var faces: PackedVector3Array = mesh.get_faces()
	if faces.size() < 3 or faces.size() % 3 != 0:
		errors.append("%s: vault mesh is empty or invalid (vertex_count=%d)" % [path, faces.size()])
	var width_err: float = absf(box.size.x - VAULT_TARGET_WIDTH)
	if width_err > VAULT_WIDTH_EPS:
		errors.append(
			"%s: vault width %.5fm violates |size.x - %.1f| <= %.3f (delta=%.5f)"
			% [path, box.size.x, VAULT_TARGET_WIDTH, VAULT_WIDTH_EPS, width_err]
		)
	if box.position.y < VAULT_MIN_POS_Y:
		errors.append(
			"%s: vault aabb.position.y=%.4fm must be >= %.2fm (headroom clearance)"
			% [path, box.position.y, VAULT_MIN_POS_Y]
		)
	if box.end.y > VAULT_MAX_END_Y:
		errors.append(
			"%s: vault aabb.end.y=%.4fm exceeds %.2fm"
			% [path, box.end.y, VAULT_MAX_END_Y]
		)
	if box.size.z <= VAULT_MIN_SIZE_Z or box.size.z > VAULT_MAX_SIZE_Z:
		errors.append(
			"%s: vault box.size.z=%.4fm out of range (%.2f, %.2f]"
			% [path, box.size.z, VAULT_MIN_SIZE_Z, VAULT_MAX_SIZE_Z]
		)

	if errors.is_empty():
		print(
			"[OK] %s [vault] | size=(%.4f, %.4f, %.4f) y=[%.4f..%.4f] | tris=%d | surfs=%d uv+mat=OK"
			% [path, box.size.x, box.size.y, box.size.z, box.position.y, box.end.y, faces.size() / 3, mesh.get_surface_count()]
		)
	return errors


func _validate_event_scene(path: String, registry: AssetRegistry) -> Array[String]:
	var errors: Array[String] = []
	var scene: PackedScene = registry.load_prop_scene(path)
	if scene == null:
		errors.append("%s: event scene failed AssetRegistry.load_prop_scene()" % path)
		return errors

	var root_node: Node = scene.instantiate()
	if root_node == null:
		errors.append("%s: event PackedScene failed to instantiate" % path)
		return errors

	var mesh_count: int = 0
	var total_surfs: int = 0
	var total_tris: int = 0
	var has_bounds: bool = false
	var merged_box: AABB = AABB()
	var stack: Array = [[root_node, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back() as Array
		var node: Node = item[0] as Node
		var parent_xf: Transform3D = item[1] as Transform3D
		var cur_xf: Transform3D = parent_xf * (node as Node3D).transform if node is Node3D else parent_xf
		if node is MeshInstance3D:
			var mi: MeshInstance3D = node as MeshInstance3D
			if mi.mesh != null:
				mesh_count += 1
				total_surfs += mi.mesh.get_surface_count()
				total_tris += mi.mesh.get_faces().size() / 3
				errors.append_array(_validate_mesh_uv_and_materials(path, mi.mesh))
				var inst_aabb: AABB = cur_xf * mi.mesh.get_aabb()
				if not has_bounds:
					merged_box = inst_aabb
					has_bounds = true
				else:
					merged_box = merged_box.merge(inst_aabb)
		for child: Node in node.get_children():
			stack.append([child, cur_xf])

	root_node.free()

	if mesh_count < 1:
		errors.append("%s: event scene must contain at least 1 MeshInstance3D with a mesh" % path)
		return errors

	if merged_box.size.x > EVENT_MAX_SIZE_XZ:
		errors.append("%s: event box.size.x=%.4fm exceeds %.2fm" % [path, merged_box.size.x, EVENT_MAX_SIZE_XZ])
	if merged_box.size.z > EVENT_MAX_SIZE_XZ:
		errors.append("%s: event box.size.z=%.4fm exceeds %.2fm" % [path, merged_box.size.z, EVENT_MAX_SIZE_XZ])
	if merged_box.size.y > EVENT_MAX_SIZE_Y:
		errors.append("%s: event box.size.y=%.4fm exceeds %.2fm" % [path, merged_box.size.y, EVENT_MAX_SIZE_Y])

	if errors.is_empty():
		print(
			"[OK] %s [event] | meshes=%d surfs=%d tris=%d | size=(%.4f, %.4f, %.4f) min_y=%.4f | uv+mat=OK"
			% [path, mesh_count, total_surfs, total_tris, merged_box.size.x, merged_box.size.y, merged_box.size.z, merged_box.position.y]
		)
	return errors


func _validate_decor_module(path: String, registry: AssetRegistry) -> Array[String]:
	var errors: Array[String] = []
	var scene: PackedScene = registry.load_prop_scene(path)
	if scene == null:
		errors.append("%s: decor scene failed AssetRegistry.load_prop_scene()" % path)
		return errors

	var root_node: Node = scene.instantiate()
	if root_node == null:
		errors.append("%s: decor PackedScene failed to instantiate" % path)
		return errors

	var mesh_count: int = 0
	var total_surfs: int = 0
	var total_tris: int = 0
	var has_bounds: bool = false
	var merged_box: AABB = AABB()
	var stack: Array = [[root_node, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var item: Array = stack.pop_back() as Array
		var node: Node = item[0] as Node
		var parent_xf: Transform3D = item[1] as Transform3D
		var cur_xf: Transform3D = parent_xf * (node as Node3D).transform if node is Node3D else parent_xf
		if node is MeshInstance3D:
			var mi: MeshInstance3D = node as MeshInstance3D
			if mi.mesh != null:
				mesh_count += 1
				total_surfs += mi.mesh.get_surface_count()
				total_tris += mi.mesh.get_faces().size() / 3
				errors.append_array(_validate_mesh_uv_and_materials(path, mi.mesh))
				var inst_aabb: AABB = cur_xf * mi.mesh.get_aabb()
				if not has_bounds:
					merged_box = inst_aabb
					has_bounds = true
				else:
					merged_box = merged_box.merge(inst_aabb)
		for child: Node in node.get_children():
			stack.append([child, cur_xf])

	root_node.free()

	if mesh_count < 1:
		errors.append("%s: decor scene must contain at least 1 MeshInstance3D with a mesh" % path)
		return errors

	if merged_box.size.x > DECOR_MAX_SIZE_XZ:
		errors.append("%s: decor box.size.x=%.4fm exceeds %.2fm" % [path, merged_box.size.x, DECOR_MAX_SIZE_XZ])
	if merged_box.size.z > DECOR_MAX_SIZE_XZ:
		errors.append("%s: decor box.size.z=%.4fm exceeds %.2fm" % [path, merged_box.size.z, DECOR_MAX_SIZE_XZ])
	if merged_box.size.y > DECOR_MAX_SIZE_Y:
		errors.append("%s: decor box.size.y=%.4fm exceeds %.2fm" % [path, merged_box.size.y, DECOR_MAX_SIZE_Y])

	if errors.is_empty():
		print(
			"[OK] %s [decor] | meshes=%d surfs=%d tris=%d | size=(%.4f, %.4f, %.4f) min_y=%.4f | uv+mat=OK"
			% [path, mesh_count, total_surfs, total_tris, merged_box.size.x, merged_box.size.y, merged_box.size.z, merged_box.position.y]
		)
	return errors


func _scan_mesh_headroom(mesh: Mesh) -> Dictionary:
	var faces: PackedVector3Array = mesh.get_faces()
	if faces.size() < 3 or faces.size() % 3 != 0:
		return {
			"valid_faces": false,
			"vertex_count": faces.size(),
		}

	var max_d: float = -INF
	var max_x: float = 0.0
	var has_low_sample: bool = false
	var bad_branch_count: int = 0
	var min_bad_branch_y: float = INF
	var max_branch_protrusion: float = 0.0

	var tri_count: int = faces.size() / 3
	for t_idx: int in range(tri_count):
		var a: Vector3 = faces[t_idx * 3]
		var b: Vector3 = faces[t_idx * 3 + 1]
		var c: Vector3 = faces[t_idx * 3 + 2]
		var verts: Array[Vector3] = [a, b, c]

		for v: Vector3 in verts:
			if v.y < HEADROOM_CUT_Y:
				has_low_sample = true
				max_d = maxf(max_d, -v.z)
				max_x = maxf(max_x, absf(v.x))
			else:
				var prot: float = -v.z
				if prot > BRANCH_PROTRUSION_THRESHOLD:
					max_branch_protrusion = maxf(max_branch_protrusion, prot)
					if not (v.y > MIN_UPPER_BRANCH_Y):
						bad_branch_count += 1
						min_bad_branch_y = minf(min_bad_branch_y, v.y)

		var edges: Array = [[a, b], [b, c], [c, a]]
		for edge_pair: Variant in edges:
			var pair: Array = edge_pair as Array
			var p0: Vector3 = pair[0] as Vector3
			var p1: Vector3 = pair[1] as Vector3
			if (p0.y < HEADROOM_CUT_Y and p1.y >= HEADROOM_CUT_Y) or (p1.y < HEADROOM_CUT_Y and p0.y >= HEADROOM_CUT_Y):
				var frac: float = (HEADROOM_CUT_Y - p0.y) / (p1.y - p0.y)
				var cut: Vector3 = p0.lerp(p1, frac)
				has_low_sample = true
				max_d = maxf(max_d, -cut.z)
				max_x = maxf(max_x, absf(cut.x))

	return {
		"valid_faces": true,
		"vertex_count": faces.size(),
		"tri_count": tri_count,
		"has_low_sample": has_low_sample,
		"max_d": max_d,
		"max_x": max_x,
		"bad_branch_count": bad_branch_count,
		"min_bad_branch_y": min_bad_branch_y,
		"max_branch_protrusion": max_branch_protrusion,
	}
