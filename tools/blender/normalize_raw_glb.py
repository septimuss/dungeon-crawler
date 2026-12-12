"""SPEC-22 외부/AI 3D 원재료(.glb) 자동 정규화·경량화·익스포트 CLI 스크립트 (Blender 5.3).

실행:
    "D:\\Blender Foundation\\Blender 5.3\\blender.exe" -b --factory-startup -P tools/blender/normalize_raw_glb.py -- --input tools/blender/raw --output assets/models/forest

동작 규칙:
    1. --input 폴더에 .glb가 없으면 SKIP 메시지를 출력하고 exit code 0 종료.
    2. 파일명 접두사(bank*, tree*, corner*, prop*, event*)에 따라 목표 치수 및 폴리곤 예산 적용:
       - bank*   : X 폭 2.0m, min_y = -0.05m, <= 3500 tris
       - tree*   : Y 높이 4.4m, min_y = -0.08m, <= 5000 tris
       - corner* : XZ <= 1.05m, Y <= 1.65m, min_y = -0.05m, <= 1500 tris
       - prop*   : X <= 0.80m, Y <= 0.65m, Z <= 0.45m, min_y = -0.02m, <= 1500 tris
       - event*  : XZ <= 0.90m, Y <= 1.35m, min_y = -0.02m, <= 4000 tris (다중 재질 보존)
    3. 메시 결합·Transform Apply·바닥 중앙 (0,0,0) 피벗 정렬·Decimate·UV 누락 자동 투영 후 GLB 익스포트.
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import common_rules as cr  # noqa: E402


PREFIX_PROFILES: dict[str, dict[str, float | int]] = {
    "bank": {"max_tris": 3500, "target_x": 2.0, "max_y": 1.85, "max_z": 0.60, "min_y": -0.05},
    "tree": {"max_tris": 5000, "target_y": 4.4, "max_x": 1.95, "max_z": 1.95, "min_y": -0.08},
    "corner": {"max_tris": 1500, "max_x": 1.05, "max_y": 1.65, "max_z": 1.05, "min_y": -0.05},
    "prop": {"max_tris": 1500, "max_x": 0.80, "max_y": 0.65, "max_z": 0.45, "min_y": -0.02},
    "event": {"max_tris": 4000, "max_x": 0.90, "max_y": 1.35, "max_z": 0.90, "min_y": -0.02},
}


def _parse_args() -> argparse.Namespace:
    argv = sys.argv
    script_args = argv[argv.index("--") + 1 :] if "--" in argv else []
    parser = argparse.ArgumentParser(description="Normalize raw GLB files into SPEC-20/21/22 forest modules.")
    parser.add_argument("--input", default="tools/blender/raw", help="Input directory containing raw .glb files")
    parser.add_argument("--output", default="assets/models/forest", help="Output directory for normalized .glb files")
    return parser.parse_args(script_args)


def _detect_profile(filename: str) -> tuple[str, dict[str, float | int]]:
    lower = filename.lower()
    for prefix, prof in PREFIX_PROFILES.items():
        if lower.startswith(prefix):
            return prefix, prof
    return "prop", PREFIX_PROFILES["prop"]


def _count_tris(obj: bpy.types.Object) -> int:
    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = obj.evaluated_get(depsgraph)
    mesh = eval_obj.to_mesh()
    mesh.calc_loop_triangles()
    count = len(mesh.loop_triangles)
    eval_obj.to_mesh_clear()
    return count


def _normalize_single_glb(raw_path: Path, out_dir: Path) -> None:
    prefix, prof = _detect_profile(raw_path.name)
    cr.reset_scene()

    bpy.ops.import_scene.gltf(filepath=str(raw_path))
    mesh_objs = [o for o in bpy.context.scene.objects if o.type == "MESH" and len(o.data.vertices) > 0]
    if not mesh_objs:
        print(f"[WARN] Skipping {raw_path.name}: no mesh objects found.")
        return

    # 스킨/아마추어 및 부모 계층 해제 + 월드 변환 베이킹
    for obj in mesh_objs:
        world_mat = obj.matrix_world.copy()
        obj.parent = None
        obj.matrix_world = world_mat
        for mod in list(obj.modifiers):
            if mod.type == "ARMATURE":
                obj.modifiers.remove(mod)
        obj.vertex_groups.clear()

    # 비-메시 오브젝트 제거
    for obj in list(bpy.context.scene.objects):
        if obj not in mesh_objs:
            bpy.data.objects.remove(obj, do_unlink=True)

    # 단일 메시로 결합 (다중 재질 슬롯 자동 보존)
    bpy.ops.object.select_all(action="DESELECT")
    for obj in mesh_objs:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = mesh_objs[0]
    if len(mesh_objs) > 1:
        bpy.ops.object.join()

    merged = bpy.context.view_layer.objects.active
    merged.name = raw_path.stem
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)

    # 현재 Godot-space 바운딩 박스 측정
    m0 = cr.measure_godot_metrics([merged])
    sx, sy, sz = float(m0["size_x"]), float(m0["size_y"]), float(m0["size_z"])

    # 접두사별 목표 스케일 산출
    scale_x = scale_y = scale_z = 1.0
    if prefix == "bank":
        if sx > 1e-4:
            scale_x = float(prof["target_x"]) / sx
            # 높이와 깊이는 비례 유지하되 상한 초과 시 추가 클램프
            uniform = scale_x
            scale_y = min(uniform, float(prof["max_y"]) / sy) if sy > 1e-4 else uniform
            scale_z = min(uniform, float(prof["max_z"]) / sz) if sz > 1e-4 else uniform
    elif prefix == "tree":
        if sy > 1e-4:
            uniform = float(prof["target_y"]) / sy
            scale_x = scale_y = scale_z = uniform
            if sx * scale_x > float(prof["max_x"]):
                scale_x = float(prof["max_x"]) / sx
            if sz * scale_z > float(prof["max_z"]):
                scale_z = float(prof["max_z"]) / sz
    else:
        factors = [1.0]
        if sx > 1e-4:
            factors.append(float(prof["max_x"]) / sx)
        if sy > 1e-4:
            factors.append(float(prof["max_y"]) / sy)
        if sz > 1e-4:
            factors.append(float(prof["max_z"]) / sz)
        uniform = min(factors)
        scale_x = scale_y = scale_z = uniform

    # Blender Z-up 축 대응: (gx->bx, gy->bz, gz->by)
    merged.scale = (scale_x, scale_z, scale_y)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

    # 바닥 중앙 (0, min_y, 0) 피벗 정렬
    coords = [merged.matrix_world @ v.co for v in merged.data.vertices]
    bx_min = min(c.x for c in coords)
    bx_max = max(c.x for c in coords)
    by_min = min(c.y for c in coords)
    by_max = max(c.y for c in coords)
    bz_min = min(c.z for c in coords)

    target_min_y = float(prof["min_y"])
    offset = Vector((-(bx_min + bx_max) * 0.5, -(by_min + by_max) * 0.5, target_min_y - bz_min))
    merged.location = offset
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)

    # 폴리곤 예산 초과 시 Decimate 적용
    max_tris = int(prof["max_tris"])
    cur_tris = _count_tris(merged)
    if cur_tris > max_tris and cur_tris > 0:
        ratio = max(0.05, min(0.99, (max_tris * 0.96) / float(cur_tris)))
        dec = merged.modifiers.new(name="Spec22Decimate", type="DECIMATE")
        dec.ratio = ratio
        bpy.ops.object.modifier_apply(modifier=dec.name)

    # 삼각화, 노멀 재계산, 누락 UV 자동 복구
    bm = bmesh.new()
    bm.from_mesh(merged.data)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=bm.faces[:])
    bm.normal_update()
    if len(bm.loops.layers.uv) == 0:
        cr.apply_deterministic_uvs(bm, mode="cylindrical" if prefix == "tree" else "box", uv_scale=0.5)
    bm.to_mesh(merged.data)
    bm.free()

    # 재질 슬롯 비어 있을 경우 폴백 PBR 재질 부착
    if len(merged.data.materials) == 0 or all(m is None for m in merged.data.materials):
        fallback_mat = cr.create_pbr_material(
            name=f"mat_norm_{merged.name}",
            texture_filename="trunk.png" if prefix == "tree" else "wall.png",
        )
        merged.data.materials.clear()
        merged.data.materials.append(fallback_mat)
    else:
        for idx, mat in enumerate(merged.data.materials):
            if mat is None:
                merged.data.materials[idx] = cr.create_pbr_material(name=f"mat_norm_{merged.name}_{idx}")

    merged.data.update()
    out_path = out_dir / raw_path.name
    metrics = cr.export_glb([merged], out_path)
    print(
        f"[NORMALIZED:{prefix}] {raw_path.name} -> {out_path} | tris={metrics['tri_count']} | "
        f"size=({metrics['size_x']:.4f}, {metrics['size_y']:.4f}, {metrics['size_z']:.4f}) | "
        f"min_y={metrics['min_y']:+.4f} | Y<2.10: max_d={metrics['max_d_low']:.4f} max_x={metrics['max_x_low']:.4f}"
    )


def main() -> None:
    cr.ensure_background_mode()
    args = _parse_args()
    in_dir = Path(args.input)
    if not in_dir.is_absolute():
        in_dir = (cr.PROJECT_ROOT / in_dir).resolve()
    out_dir = Path(args.output)
    if not out_dir.is_absolute():
        out_dir = (cr.PROJECT_ROOT / out_dir).resolve()

    if not in_dir.is_dir():
        print("SKIP: No raw GLB files found.")
        return

    raw_glbs = sorted(p for p in in_dir.iterdir() if p.is_file() and p.suffix.lower() == ".glb")
    if not raw_glbs:
        print("SKIP: No raw GLB files found.")
        return

    out_dir.mkdir(parents=True, exist_ok=True)
    for raw_path in raw_glbs:
        _normalize_single_glb(raw_path, out_dir)
    print(f"OK: Normalized {len(raw_glbs)} raw GLB file(s) into {out_dir}.")


if __name__ == "__main__":
    main()
