"""SPEC-22 Blender 5.3 공용 3D 모듈 제작·정규화 유틸리티 라이브러리.

규격 계약 (Model Contract):
- Godot 1 unit = 1.0m, Y-up, 원점 (0, 0, 0) = 벽 경계 하단 중앙, 로컬 -Z = 통로 정면.
- Blender Z-up -> glTF/Godot Y-up (export_yup=True) 변환:
    (gx, gy, gz) <-> (bx = gx, by = -gz, bz = gy)
- 모든 정적 모듈(bank*, corner*, tree*, prop*)은 단일 메시, 항등 Transform, 스킨 없음,
  재계산 노멀, 삼각화, UV 매핑 및 임베드 PBR 재질을 보장한다.
"""

from __future__ import annotations

import math
from pathlib import Path
from typing import Iterable, Sequence

import bpy
import bmesh
from mathutils import Vector

PROJECT_ROOT: Path = Path(__file__).resolve().parents[2]
FOREST_TEX_DIR: Path = PROJECT_ROOT / "assets" / "textures" / "forest"
FOREST_MODEL_DIR: Path = PROJECT_ROOT / "assets" / "models" / "forest"
DUNGEON_TEX_DIR: Path = PROJECT_ROOT / "assets" / "textures"
DUNGEON_MODEL_DIR: Path = PROJECT_ROOT / "assets" / "models" / "dungeon"

HEADROOM_CUT_Y: float = 2.10
BRANCH_PROTRUSION_THRESHOLD: float = 0.40
MIN_UPPER_BRANCH_Y: float = 2.30


def ensure_background_mode() -> None:
    if not bpy.app.background:
        raise RuntimeError(
            "SPEC-22 Blender scripts must run in background CLI mode (-b --factory-startup -P ...)."
        )


def reset_scene() -> None:
    """현재 씬의 모든 오브젝트·메시·재질·이미지를 깨끗하게 초기화한다."""
    bpy.ops.wm.read_factory_settings(use_empty=True)


def godot_to_blender(gx: float, gy: float, gz: float) -> Vector:
    """Godot Y-up(-Z front) 좌표를 Blender Z-up(+Y front) 좌표로 변환."""
    return Vector((float(gx), float(-gz), float(gy)))


def blender_to_godot(v: Vector) -> tuple[float, float, float]:
    """Blender Z-up 좌표를 glTF export_yup=True 적용 후의 Godot Y-up 좌표로 변환."""
    return (float(v.x), float(v.z), float(-v.y))


def _load_texture_image(
    filename: str | None,
    max_size: int = 1024,
    texture_dir: Path | None = None,
) -> bpy.types.Image | None:
    if not filename:
        return None
    base_dir: Path = texture_dir if texture_dir is not None else FOREST_TEX_DIR
    tex_path: Path = Path(filename) if Path(filename).is_absolute() else (base_dir / filename)
    if not tex_path.is_file():
        return None

    img_name = f"tex_{tex_path.parent.name}_{tex_path.stem}_{max_size}"
    existing = bpy.data.images.get(img_name)
    if existing is not None:
        return existing

    img = bpy.data.images.load(str(tex_path), check_existing=False)
    img.name = img_name
    try:
        img.colorspace_settings.name = "sRGB"
    except Exception:
        pass

    w, h = int(img.size[0]), int(img.size[1])
    if max_size > 0 and (w > max_size or h > max_size):
        scale = min(max_size / float(w), max_size / float(h))
        nw = max(16, int(round(w * scale)))
        nh = max(16, int(round(h * scale)))
        img.scale(nw, nh)

    # 메모리 버퍼를 패킹해 원본 PNG 수정 없이 GLB에 안정적으로 임베드
    try:
        img.pack()
    except Exception:
        pass
    return img


def create_pbr_material(
    name: str,
    texture_filename: str | None = None,
    fallback_color: tuple[float, float, float, float] = (0.20, 0.32, 0.18, 1.0),
    tint_color: tuple[float, float, float, float] | None = None,
    tint_factor: float = 0.25,
    roughness: float = 0.88,
    metallic: float = 0.0,
    specular: float = 0.22,
    emission_color: tuple[float, float, float, float] | None = None,
    emission_strength: float = 0.0,
    max_tex_size: int = 1024,
    texture_dir: Path | None = None,
) -> bpy.types.Material:
    """기존 숲 2D 텍스처(없을 시 폴백 색상)를 바인딩한 Principled BSDF 머티리얼을 생성한다."""
    mat = bpy.data.materials.new(name=name)
    if mat.node_tree is None:
        mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links

    bsdf = nodes.get("Principled BSDF")
    if bsdf is None:
        nodes.clear()
        out = nodes.new("ShaderNodeOutputMaterial")
        bsdf = nodes.new("ShaderNodeBsdfPrincipled")
        links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    bsdf.inputs["Base Color"].default_value = fallback_color
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular

    if emission_color is not None and emission_strength > 0.0:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission_color
        if "Emission Strength" in bsdf.inputs:
            bsdf.inputs["Emission Strength"].default_value = emission_strength

    img = _load_texture_image(texture_filename, max_size=max_tex_size, texture_dir=texture_dir)
    if img is not None:
        tex_node = nodes.new("ShaderNodeTexImage")
        tex_node.image = img
        tex_node.location = (-560, 260)

        if tint_color is not None and tint_factor > 0.0:
            eff_tint = (
                1.0 + (tint_color[0] - 1.0) * tint_factor,
                1.0 + (tint_color[1] - 1.0) * tint_factor,
                1.0 + (tint_color[2] - 1.0) * tint_factor,
                1.0,
            )
            mix = nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            mix.inputs[7].default_value = eff_tint  # B input in RGBA mode
            mix.location = (-260, 260)
            links.new(tex_node.outputs["Color"], mix.inputs[6])  # A input
            links.new(mix.outputs[2], bsdf.inputs["Base Color"])  # Result
        else:
            links.new(tex_node.outputs["Color"], bsdf.inputs["Base Color"])

    return mat


def apply_deterministic_uvs(
    bm: bmesh.types.BMesh,
    mode: str = "box",
    uv_scale: float = 0.5,
) -> None:
    """모든 면의 루프에 결정론적 박스 또는 원통형 UV 좌표를 기록한다."""
    uv_layer = bm.loops.layers.uv.verify()

    if mode == "cylindrical":
        for face in bm.faces:
            # 면 중심 각도를 기준으로 seam wrap 보정
            cx = sum(loop.vert.co.x for loop in face.loops) / max(len(face.loops), 1)
            cy = sum(loop.vert.co.y for loop in face.loops) / max(len(face.loops), 1)
            ref_u = (math.atan2(cy, cx) / (2.0 * math.pi)) + 0.5
            for loop in face.loops:
                v = loop.vert.co
                u = (math.atan2(v.y, v.x) / (2.0 * math.pi)) + 0.5
                if u - ref_u > 0.5:
                    u -= 1.0
                elif ref_u - u > 0.5:
                    u += 1.0
                loop[uv_layer].uv = (u * 2.0, v.z * uv_scale)
        return

    # 기본값: Triplanar Box 투영 (벽면·바위·풀·꽃 등 전방향 왜곡 최소화)
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            v = loop.vert.co
            if ay >= ax and ay >= az:
                # 정면/후면(Blender Y) -> (X, Z)
                u, tv = (v.x + 1.0) * uv_scale, v.z * uv_scale
            elif ax >= ay and ax >= az:
                # 좌우 측면(Blender X) -> (Y, Z)
                u, tv = (v.y + 1.0) * uv_scale, v.z * uv_scale
            else:
                # 상하 평면(Blender Z) -> (X, Y)
                u, tv = (v.x + 1.0) * uv_scale, (v.y + 1.0) * uv_scale
            loop[uv_layer].uv = (u, tv)


def finalize_bmesh_object(
    name: str,
    bm: bmesh.types.BMesh,
    materials: bpy.types.Material | Sequence[bpy.types.Material],
    uv_mode: str = "box",
    uv_scale: float = 0.5,
    smooth: bool = True,
    merge_dist: float = 0.0,
) -> bpy.types.Object:
    """BMesh 노멀 재계산·삼각화·UV 투영 후 항등 변환 단일 오브젝트를 씬에 생성한다."""
    if merge_dist > 0.0 and len(bm.verts) > 0:
        bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=merge_dist)

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.normal_update()
    apply_deterministic_uvs(bm, mode=uv_mode, uv_scale=uv_scale)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    mat_list = [materials] if isinstance(materials, bpy.types.Material) else list(materials)
    for m in mat_list:
        mesh.materials.append(m)

    if smooth and len(mesh.polygons) > 0:
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = (0.0, 0.0, 0.0)
    obj.rotation_euler = (0.0, 0.0, 0.0)
    obj.scale = (1.0, 1.0, 1.0)
    bpy.context.scene.collection.objects.link(obj)
    return obj


def add_swept_tube(
    bm: bmesh.types.BMesh,
    godot_points: Sequence[tuple[float, float, float]],
    radii: Sequence[float],
    radial_segments: int = 8,
    material_index: int = 0,
    cap_start: bool = True,
    cap_end: bool = True,
    flatten_z: float = 1.0,
) -> None:
    """Godot Y-up 좌표열을 따라 반지름이 변하는 유기적 원통 튜브를 BMesh에 추가한다."""
    if len(godot_points) < 2 or len(godot_points) != len(radii):
        raise ValueError("godot_points and radii must have equal length >= 2")

    pts = [godot_to_blender(*p) for p in godot_points]
    rings: list[list[bmesh.types.BMVert]] = []

    prev_tangent: Vector | None = None
    prev_normal: Vector | None = None

    for idx, p in enumerate(pts):
        if idx == 0:
            tangent = (pts[1] - pts[0]).normalized()
        elif idx == len(pts) - 1:
            tangent = (pts[-1] - pts[-2]).normalized()
        else:
            tangent = (pts[idx + 1] - pts[idx - 1]).normalized()

        if tangent.length < 1e-6:
            tangent = Vector((0.0, 0.0, 1.0))

        if prev_normal is None:
            ref = Vector((1.0, 0.0, 0.0)) if abs(tangent.x) < 0.85 else Vector((0.0, 1.0, 0.0))
            n_vec = tangent.cross(ref).normalized()
        else:
            # Parallel transport to minimize twist along bends
            rot = prev_tangent.rotation_difference(tangent)
            n_vec = (rot @ prev_normal).normalized()
            n_vec = (n_vec - tangent * n_vec.dot(tangent)).normalized()

        b_vec = tangent.cross(n_vec).normalized()
        prev_tangent = tangent
        prev_normal = n_vec

        r = float(radii[idx])
        ring: list[bmesh.types.BMVert] = []
        for s in range(radial_segments):
            ang = (2.0 * math.pi * s) / radial_segments
            ca, sa = math.cos(ang), math.sin(ang)
            offset = (n_vec * ca + b_vec * (sa * flatten_z)) * r
            ring.append(bm.verts.new(p + offset))
        rings.append(ring)

    for r_idx in range(len(rings) - 1):
        r0 = rings[r_idx]
        r1 = rings[r_idx + 1]
        for s in range(radial_segments):
            sn = (s + 1) % radial_segments
            try:
                f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
                f.material_index = material_index
            except ValueError:
                pass

    if cap_start:
        try:
            f = bm.faces.new(tuple(reversed(rings[0])))
            f.material_index = material_index
        except ValueError:
            pass

    if cap_end:
        try:
            f = bm.faces.new(tuple(rings[-1]))
            f.material_index = material_index
        except ValueError:
            pass


def measure_godot_metrics(objs: Iterable[bpy.types.Object]) -> dict[str, float | int | bool]:
    """선택 오브젝트의 Godot Y-up 기준 치수, Y<2.10m 절단면 돌출, 상단 가지, UV/재질 유무를 산출한다."""
    min_x = min_y = min_z = float("inf")
    max_x_bb = max_y = max_z = float("-inf")
    max_d_low = float("-inf")
    max_x_low = 0.0
    has_low = False
    bad_branch_count = 0
    tri_count = 0
    has_uv = True
    has_material = True

    depsgraph = bpy.context.evaluated_depsgraph_get()
    for obj in objs:
        if obj.type != "MESH":
            continue
        eval_obj = obj.evaluated_get(depsgraph)
        mesh = eval_obj.to_mesh()
        mesh.calc_loop_triangles()

        if len(mesh.uv_layers) == 0:
            has_uv = False
        if len(mesh.materials) == 0 or any(m is None for m in mesh.materials):
            has_material = False

        mw = eval_obj.matrix_world
        g_verts = [blender_to_godot(mw @ v.co) for v in mesh.vertices]
        for gx, gy, gz in g_verts:
            min_x = min(min_x, gx)
            max_x_bb = max(max_x_bb, gx)
            min_y = min(min_y, gy)
            max_y = max(max_y, gy)
            min_z = min(min_z, gz)
            max_z = max(max_z, gz)

        for lt in mesh.loop_triangles:
            tri_count += 1
            tri = [g_verts[lt.vertices[0]], g_verts[lt.vertices[1]], g_verts[lt.vertices[2]]]
            for vx, vy, vz in tri:
                if vy < HEADROOM_CUT_Y:
                    has_low = True
                    max_d_low = max(max_d_low, -vz)
                    max_x_low = max(max_x_low, abs(vx))
                elif -vz > BRANCH_PROTRUSION_THRESHOLD and not (vy > MIN_UPPER_BRANCH_Y):
                    bad_branch_count += 1

            for p0, p1 in ((tri[0], tri[1]), (tri[1], tri[2]), (tri[2], tri[0])):
                if (p0[1] < HEADROOM_CUT_Y and p1[1] >= HEADROOM_CUT_Y) or (
                    p1[1] < HEADROOM_CUT_Y and p0[1] >= HEADROOM_CUT_Y
                ):
                    t = (HEADROOM_CUT_Y - p0[1]) / (p1[1] - p0[1])
                    cx = p0[0] + (p1[0] - p0[0]) * t
                    cz = p0[2] + (p1[2] - p0[2]) * t
                    has_low = True
                    max_d_low = max(max_d_low, -cz)
                    max_x_low = max(max_x_low, abs(cx))

        eval_obj.to_mesh_clear()

    if tri_count == 0:
        return {
            "tri_count": 0,
            "size_x": 0.0,
            "size_y": 0.0,
            "size_z": 0.0,
            "min_y": 0.0,
            "max_d_low": 0.0,
            "max_x_low": 0.0,
            "bad_branch_count": 0,
            "has_uv": False,
            "has_material": False,
        }

    return {
        "tri_count": tri_count,
        "size_x": max_x_bb - min_x,
        "size_y": max_y - min_y,
        "size_z": max_z - min_z,
        "min_y": min_y,
        "max_d_low": max_d_low if has_low else 0.0,
        "max_x_low": max_x_low,
        "bad_branch_count": bad_branch_count,
        "has_uv": has_uv,
        "has_material": has_material,
    }


def export_glb(
    objs: Sequence[bpy.types.Object],
    out_path: Path,
    image_format: str = "JPEG",
    image_quality: int = 88,
) -> dict[str, float | int | bool]:
    """지정된 오브젝트만 선택해 Blender 5.3 호환 GLB로 익스포트하고 메트릭을 반환한다."""
    out_path.parent.mkdir(parents=True, exist_ok=True)
    metrics = measure_godot_metrics(objs)

    bpy.ops.object.select_all(action="DESELECT")
    for obj in objs:
        obj.select_set(True)
    if objs:
        bpy.context.view_layer.objects.active = objs[0]

    raw_kwargs = {
        "filepath": str(out_path),
        "export_format": "GLB",
        "use_selection": True,
        "export_yup": True,
        "export_materials": "EXPORT",
        "export_normals": True,
        "export_texcoords": True,
        "export_cameras": False,
        "export_lights": False,
        "export_animations": False,
        "export_image_format": image_format,
        "export_image_quality": image_quality,
    }
    supported = set(bpy.ops.export_scene.gltf.get_rna_type().properties.keys())
    safe_kwargs = {k: v for k, v in raw_kwargs.items() if k in supported}
    bpy.ops.export_scene.gltf(**safe_kwargs)
    return metrics
