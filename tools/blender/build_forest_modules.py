"""SPEC-22 숲 바이옴(Floor 3) 8종 3D 모듈 자동 생성기 (Blender 5.3 CLI 전용).

실행:
    "D:\\Blender Foundation\\Blender 5.3\\blender.exe" -b --factory-startup -P tools/blender/build_forest_modules.py

산출물 (res://assets/models/forest/):
    - bank_a.glb, bank_b.glb, bank_c.glb (양 끝 단면 100% 동일, 중앙 변형 3종)
    - corner_outer.glb                   (외각 모서리 108곳 필러)
    - tree_a.glb, tree_b.glb             (고목 줄기·뿌리·Y>2.35m 아치 가지 2종)
    - prop_tuft_a.glb                    (벽 하단 132곳 이끼 바위 + 풀뭉치)
    - event_flower.glb                   ((3,1) 이벤트용 발광 푸른 종꽃 3송이 랜드마크)
"""

from __future__ import annotations

import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Vector

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import common_rules as cr  # noqa: E402


# ---------------------------------------------------------------------------
# 1. 벽체 모듈 3변형 (bank_a / bank_b / bank_c) — 양 끝 단면 100% 일치 보장
# ---------------------------------------------------------------------------

BANK_PROFILE_Y: tuple[float, ...] = (-0.06, 0.16, 0.48, 0.82, 1.16, 1.44, 1.62)
BANK_END_FRONT_D: tuple[float, ...] = (0.15, 0.19, 0.17, 0.14, 0.11, 0.08, 0.03)
BANK_BACK_Z: float = 0.20  # Godot +Z (벽 안쪽 두께)


def _bank_displacement(variant: str, u: float, v: float) -> tuple[float, float]:
    """(delta_y, delta_d) 반환. u=0 및 u=1에서 반드시 (0.0, 0.0)을 보장한다."""
    env = math.sin(math.pi * u) ** 1.45
    if env <= 1e-9:
        return (0.0, 0.0)

    top_weight = v * v
    mid_bell = math.sin(math.pi * v)

    if variant == "bank_a":
        # 중앙이 완만히 솟은 이끼 언덕 벽
        dy = 0.15 * env * top_weight + 0.03 * math.sin(math.pi * 2.0 * u) * env * mid_bell
        dd = 0.08 * env * mid_bell + 0.03 * math.cos(math.pi * 2.0 * (u - 0.5)) * env * (1.0 - 0.5 * v)
    elif variant == "bank_b":
        # 좌우 비대칭 바위 턱 + 이끼 층 굴곡
        skew = math.sin(math.pi * (u ** 0.72))
        ledge = 0.085 * math.exp(-((v - 0.42) / 0.18) ** 2) * (0.65 + 0.35 * math.sin(math.pi * 2.0 * u))
        dy = (0.12 * skew - 0.05 * math.sin(math.pi * 2.0 * u)) * env * top_weight
        dd = (0.055 * mid_bell + ledge) * env
    else:  # bank_c
        # 상단 능선이 2단으로 출렁이는 덤불·흙벽
        double_wave = 0.55 + 0.45 * math.cos(math.pi * 4.0 * (u - 0.25))
        dy = (0.13 * double_wave + 0.04 * math.sin(math.pi * 3.0 * u)) * env * top_weight
        dd = (0.075 * double_wave * mid_bell + 0.025 * math.sin(math.pi * 3.0 * u) * (1.0 - v)) * env

    return (dy, dd)


def build_bank(variant: str) -> dict[str, float | int | bool]:
    cr.reset_scene()
    bm = bmesh.new()

    nx = 12
    ny = len(BANK_PROFILE_Y)

    front_grid: list[list[bmesh.types.BMVert]] = []
    back_grid: list[list[bmesh.types.BMVert]] = []

    for ix in range(nx + 1):
        u = ix / float(nx)
        gx = -1.0 + 2.0 * u
        f_col: list[bmesh.types.BMVert] = []
        b_col: list[bmesh.types.BMVert] = []

        for iy in range(ny):
            v = iy / float(ny - 1)
            base_y = BANK_PROFILE_Y[iy]
            base_d = BANK_END_FRONT_D[iy]
            dy, dd = _bank_displacement(variant, u, v)

            # 바닥 y=-0.06은 묻힘 고정, 통로 돌출은 최대 0.285m로 안전 클램프
            gy = base_y if iy == 0 else max(base_y + dy, -0.05)
            front_d = min(max(base_d + dd, 0.01), 0.285)

            f_col.append(bm.verts.new(cr.godot_to_blender(gx, gy, -front_d)))
            b_col.append(bm.verts.new(cr.godot_to_blender(gx, gy, BANK_BACK_Z)))

        front_grid.append(f_col)
        back_grid.append(b_col)

    # 정면 및 후면 쿼드
    for ix in range(nx):
        for iy in range(ny - 1):
            bm.faces.new((
                front_grid[ix][iy],
                front_grid[ix + 1][iy],
                front_grid[ix + 1][iy + 1],
                front_grid[ix][iy + 1],
            ))
            bm.faces.new((
                back_grid[ix + 1][iy],
                back_grid[ix][iy],
                back_grid[ix][iy + 1],
                back_grid[ix + 1][iy + 1],
            ))

    # 상단 능선 및 하단 닫기
    for ix in range(nx):
        bm.faces.new((
            front_grid[ix][ny - 1],
            front_grid[ix + 1][ny - 1],
            back_grid[ix + 1][ny - 1],
            back_grid[ix][ny - 1],
        ))
        bm.faces.new((
            back_grid[ix][0],
            back_grid[ix + 1][0],
            front_grid[ix + 1][0],
            front_grid[ix][0],
        ))

    # 좌(-1.0) / 우(+1.0) 끝단 캡
    for iy in range(ny - 1):
        bm.faces.new((
            back_grid[0][iy],
            front_grid[0][iy],
            front_grid[0][iy + 1],
            back_grid[0][iy + 1],
        ))
        bm.faces.new((
            front_grid[nx][iy],
            back_grid[nx][iy],
            back_grid[nx][iy + 1],
            front_grid[nx][iy + 1],
        ))

    tint_map = {
        "bank_a": (None, 0.0),
        "bank_b": ((0.84, 0.90, 0.86, 1.0), 0.30),
        "bank_c": ((0.92, 0.96, 0.80, 1.0), 0.25),
    }
    tint, factor = tint_map[variant]
    mat = cr.create_pbr_material(
        name=f"mat_{variant}",
        texture_filename="wall.png",
        fallback_color=(0.16, 0.28, 0.14, 1.0),
        tint_color=tint,
        tint_factor=factor,
        roughness=0.90,
        specular=0.18,
    )
    obj = cr.finalize_bmesh_object(variant, bm, mat, uv_mode="box", uv_scale=0.5, smooth=True)
    return cr.export_glb([obj], cr.FOREST_MODEL_DIR / f"{variant}.glb")


# ---------------------------------------------------------------------------
# 2. 외각 모서리 필러 (corner_outer.glb)
# ---------------------------------------------------------------------------

def build_corner_outer() -> dict[str, float | int | bool]:
    cr.reset_scene()
    bm = bmesh.new()

    segs = 10
    levels = (
        (-0.06, 0.35),
        (0.18, 0.34),
        (0.52, 0.31),
        (0.88, 0.28),
        (1.24, 0.25),
        (1.50, 0.22),
        (1.64, 0.16),
    )

    rings: list[list[bmesh.types.BMVert]] = []
    for li, (gy, base_r) in enumerate(levels):
        ring: list[bmesh.types.BMVert] = []
        v_norm = li / float(len(levels) - 1)
        for s in range(segs):
            ang = (2.0 * math.pi * s) / segs
            flute = 1.0 + 0.09 * math.cos(3.0 * ang + v_norm * 1.4) + 0.05 * math.sin(5.0 * ang)
            r = base_r * flute
            gx = math.cos(ang) * r
            # 중심을 벽 쪽(+Z 0.04m)으로 살짝 당겨 통로 돌출 max_d <= 0.37m 유지
            gz = math.sin(ang) * r + 0.04
            ring.append(bm.verts.new(cr.godot_to_blender(gx, gy, gz)))
        rings.append(ring)

    for li in range(len(rings) - 1):
        r0 = rings[li]
        r1 = rings[li + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    # 상단 돔 캡 & 하단 캡
    top_center = bm.verts.new(cr.godot_to_blender(0.0, 1.70, 0.04))
    bot_center = bm.verts.new(cr.godot_to_blender(0.0, -0.06, 0.04))
    for s in range(segs):
        sn = (s + 1) % segs
        bm.faces.new((rings[-1][s], rings[-1][sn], top_center))
        bm.faces.new((rings[0][sn], rings[0][s], bot_center))

    mat = cr.create_pbr_material(
        name="mat_corner_outer",
        texture_filename="wall.png",
        fallback_color=(0.18, 0.29, 0.16, 1.0),
        tint_color=(0.82, 0.88, 0.78, 1.0),
        tint_factor=0.32,
        roughness=0.91,
        specular=0.18,
    )
    obj = cr.finalize_bmesh_object("corner_outer", bm, mat, uv_mode="box", uv_scale=0.65, smooth=True)
    return cr.export_glb([obj], cr.FOREST_MODEL_DIR / "corner_outer.glb")


# ---------------------------------------------------------------------------
# 3. 고목 나무 2변형 (tree_a.glb / tree_b.glb)
# ---------------------------------------------------------------------------

def build_tree(variant: str) -> dict[str, float | int | bool]:
    cr.reset_scene()
    bm = bmesh.new()

    if variant == "tree_a":
        # 굽은 고목 줄기 (벽 안쪽 +Z=0.16m 기준, Y<2.10m에서 -Z 돌출 <= 0.36m 보장)
        trunk_pts = [
            (0.00, -0.08, 0.16),
            (-0.04, 0.55, 0.13),
            (-0.11, 1.25, 0.08),
            (-0.08, 1.98, 0.05),
            (-0.02, 2.68, -0.04),
            (0.05, 3.45, -0.14),
            (0.08, 4.35, -0.22),
        ]
        trunk_r = [0.27, 0.22, 0.19, 0.17, 0.15, 0.12, 0.07]
        cr.add_swept_tube(bm, trunk_pts, trunk_r, radial_segments=9)

        # 밑동 뿌리 3갈래 (Y<2.10m 돌출 max_d <= 0.36m, |X| <= 0.86m)
        roots = [
            ([(-0.10, 0.52, 0.10), (-0.42, 0.22, -0.04), (-0.76, -0.07, -0.16)], [0.11, 0.08, 0.04]),
            ([(0.12, 0.46, 0.12), (0.45, 0.18, -0.02), (0.78, -0.07, -0.12)], [0.10, 0.07, 0.04]),
            ([(-0.02, 0.48, 0.04), (0.04, 0.16, -0.18), (0.06, -0.07, -0.32)], [0.09, 0.065, 0.035]),
        ]
        for pts, rads in roots:
            cr.add_swept_tube(bm, pts, rads, radial_segments=6)

        # 상단 아치 가지 3갈래 (모두 Y >= 2.58m에서 시작 -> 최저 정점 Y > 2.40m > 2.35m 보장)
        branches = [
            ([(-0.02, 2.68, -0.04), (0.06, 2.94, -0.52), (0.12, 3.22, -1.04)], [0.11, 0.085, 0.045]),
            ([(0.02, 3.08, -0.09), (-0.42, 3.48, -0.44), (-0.82, 3.92, -0.78)], [0.095, 0.07, 0.04]),
            ([(0.06, 3.42, -0.14), (0.46, 3.82, -0.36), (0.76, 4.18, -0.62)], [0.085, 0.06, 0.035]),
        ]
        for pts, rads in branches:
            cr.add_swept_tube(bm, pts, rads, radial_segments=7)

        tint, factor = None, 0.0
    else:  # tree_b
        # 반대 방향 굴곡 + 두꺼운 밑동 + 쌍갈래 상단 아치 가지
        trunk_pts = [
            (0.02, -0.08, 0.18),
            (0.08, 0.58, 0.14),
            (0.14, 1.32, 0.09),
            (0.09, 2.02, 0.06),
            (0.00, 2.66, -0.02),
            (-0.08, 3.50, -0.10),
            (-0.12, 4.55, -0.18),
        ]
        trunk_r = [0.29, 0.24, 0.20, 0.18, 0.155, 0.12, 0.07]
        cr.add_swept_tube(bm, trunk_pts, trunk_r, radial_segments=9)

        roots = [
            ([(0.12, 0.55, 0.10), (0.48, 0.22, -0.05), (0.82, -0.07, -0.14)], [0.12, 0.08, 0.04]),
            ([(-0.12, 0.50, 0.14), (-0.44, 0.20, -0.02), (-0.74, -0.07, -0.14)], [0.11, 0.075, 0.04]),
            ([(0.05, 0.45, 0.04), (-0.08, 0.15, -0.18), (-0.14, -0.07, -0.31)], [0.095, 0.065, 0.035]),
            ([(0.02, 0.42, 0.22), (0.14, 0.14, 0.34), (0.20, -0.07, 0.42)], [0.09, 0.06, 0.035]),
        ]
        for pts, rads in roots:
            cr.add_swept_tube(bm, pts, rads, radial_segments=6)

        # 쌍갈래 상단 가지 (모두 Y >= 2.62m 시작 -> 모든 상단 가지 정점 Y > 2.42m 보장)
        branches = [
            ([(0.00, 2.66, -0.02), (-0.34, 2.98, -0.50), (-0.64, 3.34, -0.98)], [0.11, 0.08, 0.042]),
            ([(0.00, 2.74, -0.04), (0.36, 3.08, -0.48), (0.68, 3.44, -0.96)], [0.105, 0.075, 0.04]),
            ([(-0.08, 3.55, -0.10), (-0.48, 3.98, -0.26), (-0.76, 4.35, -0.44)], [0.085, 0.06, 0.035]),
        ]
        for pts, rads in branches:
            cr.add_swept_tube(bm, pts, rads, radial_segments=7)

        tint, factor = (0.78, 0.76, 0.72, 1.0), 0.35

    mat = cr.create_pbr_material(
        name=f"mat_{variant}",
        texture_filename="trunk.png",
        fallback_color=(0.28, 0.20, 0.14, 1.0),
        tint_color=tint,
        tint_factor=factor,
        roughness=0.92,
        specular=0.15,
    )
    obj = cr.finalize_bmesh_object(variant, bm, mat, uv_mode="cylindrical", uv_scale=0.45, smooth=True)
    return cr.export_glb([obj], cr.FOREST_MODEL_DIR / f"{variant}.glb")


# ---------------------------------------------------------------------------
# 4. 벽 하단 소품 (prop_tuft_a.glb) — 이끼 바위 + 겹친 풀잎 클러스터
# ---------------------------------------------------------------------------

def _add_rock(
    bm: bmesh.types.BMesh,
    center_g: tuple[float, float, float],
    scale_g: tuple[float, float, float],
    seed_angle: float,
    material_index: int,
) -> None:
    res = bmesh.ops.create_icosphere(bm, subdivisions=2, radius=1.0)
    cx, cy, cz = center_g
    sx, sy, sz = scale_g
    for v in res["verts"]:
        p = v.co
        bump = 1.0 + 0.14 * math.sin(p.x * 3.1 + seed_angle) * math.cos(p.y * 2.7 - seed_angle)
        gx = cx + p.x * sx * bump
        gy = cy + p.z * sy * bump
        gz = cz + p.y * sz * bump
        # 바닥 아래 과도한 묻힘 정리
        gy = max(gy, -0.04)
        v.co = cr.godot_to_blender(gx, gy, gz)
    for v in res["verts"]:
        for f in v.link_faces:
            f.material_index = material_index


def _add_curved_blade(
    bm: bmesh.types.BMesh,
    base_g: tuple[float, float, float],
    yaw_rad: float,
    height: float,
    width: float,
    lean: float,
    material_index: int,
) -> None:
    """중앙 등성이 접힌 3D V-단면 풀잎/고사리 잎(양면 가시성 확보)."""
    bx, by, bz = base_g
    dx = math.sin(yaw_rad)
    dz = -math.cos(yaw_rad)
    rx = math.cos(yaw_rad)
    rz = math.sin(yaw_rad)

    steps = 5
    rows: list[tuple[bmesh.types.BMVert, bmesh.types.BMVert, bmesh.types.BMVert]] = []
    for i in range(steps):
        t = i / float(steps - 1)
        w = width * math.sin(math.pi * (0.12 + 0.88 * (1.0 - t))) * (1.0 - 0.85 * t)
        arch = lean * (t * t)
        gy = by + height * (t - 0.18 * (t ** 3))
        cx = bx + dx * arch
        cz = bz + dz * arch

        # V-폴드로 약간의 입체 두께 부여
        ridge_off = 0.012 * (1.0 - t)
        vl = bm.verts.new(cr.godot_to_blender(cx - rx * w, gy, cz - rz * w))
        vm = bm.verts.new(cr.godot_to_blender(cx + dx * ridge_off, gy + 0.008 * (1.0 - t), cz + dz * ridge_off))
        vr = bm.verts.new(cr.godot_to_blender(cx + rx * w, gy, cz + rz * w))
        rows.append((vl, vm, vr))

    for i in range(steps - 1):
        l0, m0, r0 = rows[i]
        l1, m1, r1 = rows[i + 1]
        for quad in ((l0, m0, m1, l1), (m0, r0, r1, m1)):
            try:
                f = bm.faces.new(quad)
                f.material_index = material_index
            except ValueError:
                pass


def build_prop_tuft_a() -> dict[str, float | int | bool]:
    cr.reset_scene()
    bm = bmesh.new()

    # 이끼 바위 2개 (slot 0)
    _add_rock(bm, (-0.14, 0.05, 0.02), (0.16, 0.12, 0.12), 0.7, material_index=0)
    _add_rock(bm, (0.13, 0.03, 0.04), (0.13, 0.09, 0.10), 2.1, material_index=0)

    # 겹친 풀잎 클러스터 9장 (slot 1)
    blades = [
        ((-0.02, -0.02, 0.00), -0.35, 0.52, 0.055, 0.14),
        ((0.03, -0.02, -0.01), 0.42, 0.56, 0.052, 0.15),
        ((-0.10, -0.02, -0.02), -1.05, 0.46, 0.050, 0.16),
        ((0.10, -0.02, -0.02), 1.15, 0.48, 0.050, 0.16),
        ((0.00, -0.02, 0.04), 2.85, 0.44, 0.048, 0.13),
        ((-0.18, -0.02, 0.02), -1.55, 0.38, 0.044, 0.14),
        ((0.18, -0.02, 0.02), 1.62, 0.40, 0.044, 0.14),
        ((-0.05, -0.02, -0.04), -0.05, 0.42, 0.046, 0.12),
        ((0.06, -0.02, 0.03), 2.30, 0.45, 0.046, 0.12),
    ]
    for base_g, yaw, h, w, lean in blades:
        _add_curved_blade(bm, base_g, yaw, h, w, lean, material_index=1)

    mat_rock = cr.create_pbr_material(
        name="mat_prop_moss_rock",
        texture_filename="wall.png",
        fallback_color=(0.20, 0.30, 0.18, 1.0),
        tint_color=(0.82, 0.90, 0.78, 1.0),
        tint_factor=0.30,
        roughness=0.92,
        specular=0.16,
    )
    mat_grass = cr.create_pbr_material(
        name="mat_prop_tuft_grass",
        texture_filename="floor.png",
        fallback_color=(0.18, 0.40, 0.16, 1.0),
        tint_color=(0.62, 0.95, 0.56, 1.0),
        tint_factor=0.55,
        roughness=0.85,
        specular=0.20,
    )
    obj = cr.finalize_bmesh_object(
        "prop_tuft_a",
        bm,
        [mat_rock, mat_grass],
        uv_mode="box",
        uv_scale=1.2,
        smooth=True,
    )
    return cr.export_glb([obj], cr.FOREST_MODEL_DIR / "prop_tuft_a.glb")


# ---------------------------------------------------------------------------
# 5. 이벤트 3D 종꽃 랜드마크 (event_flower.glb)
# ---------------------------------------------------------------------------

def _add_bell_blossom(
    bm: bmesh.types.BMesh,
    tip_g: tuple[float, float, float],
    droop_dir_g: tuple[float, float, float],
    scale: float,
    material_index: int,
) -> None:
    """줄기 끝에서 아래로 드리워진 6각 나팔형 발광 푸른 종꽃 1송이를 추가한다."""
    tx, ty, tz = tip_g
    axis = Vector((droop_dir_g[0], droop_dir_g[1], droop_dir_g[2])).normalized()
    ref = Vector((1.0, 0.0, 0.0)) if abs(axis.x) < 0.85 else Vector((0.0, 0.0, 1.0))
    u_vec = axis.cross(ref).normalized()
    v_vec = axis.cross(u_vec).normalized()

    # 종꽃 단면 프로파일: (축 거리, 반지름)
    profile = (
        (0.00, 0.022),
        (0.04, 0.055),
        (0.10, 0.088),
        (0.16, 0.118),
        (0.21, 0.145),
    )
    segs = 12
    rings: list[list[bmesh.types.BMVert]] = []
    for li, (dist, r_base) in enumerate(profile):
        ring: list[bmesh.types.BMVert] = []
        petal_wave = 0.14 if li == len(profile) - 1 else (0.06 if li == len(profile) - 2 else 0.0)
        for s in range(segs):
            ang = (2.0 * math.pi * s) / segs
            r = r_base * scale * (1.0 + petal_wave * math.cos(6.0 * ang))
            p_g = Vector((tx, ty, tz)) + axis * (dist * scale) + (u_vec * math.cos(ang) + v_vec * math.sin(ang)) * r
            ring.append(bm.verts.new(cr.godot_to_blender(p_g.x, p_g.y, p_g.z)))
        rings.append(ring)

    # 외벽 + 안쪽 벽 두께(종 안쪽이 비어 보이지 않게)
    for li in range(len(rings) - 1):
        r0, r1 = rings[li], rings[li + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = material_index

    # 종 상단 닫기
    top_v = bm.verts.new(cr.godot_to_blender(tx, ty, tz))
    for s in range(segs):
        sn = (s + 1) % segs
        f = bm.faces.new((rings[0][sn], rings[0][s], top_v))
        f.material_index = material_index

    # 발광 수술(꽃술) 코어 구체
    core_pos = Vector((tx, ty, tz)) + axis * (0.14 * scale)
    res = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.042 * scale)
    for v in res["verts"]:
        p = v.co
        v.co = cr.godot_to_blender(core_pos.x + p.x, core_pos.y + p.z, core_pos.z + p.y)
    for v in res["verts"]:
        for f in v.link_faces:
            f.material_index = material_index


def build_event_flower() -> dict[str, float | int | bool]:
    cr.reset_scene()
    bm = bmesh.new()

    # 1. 이끼 낀 뿌리/돌 받침 (slot 0)
    _add_rock(bm, (0.0, 0.04, 0.0), (0.24, 0.11, 0.22), 1.3, material_index=0)

    # 2. 기저 잎 6장 (slot 1)
    for idx in range(6):
        yaw = (2.0 * math.pi * idx) / 6.0 + 0.25
        _add_curved_blade(
            bm,
            (math.sin(yaw) * 0.06, 0.03, -math.cos(yaw) * 0.06),
            yaw,
            height=0.38 + 0.04 * (idx % 2),
            width=0.075,
            lean=0.22,
            material_index=1,
        )

    # 3. 휘어진 3줄기 (slot 1) + 발광 푸른 종꽃 3송이 (slot 2)
    stems_and_bells = [
        # 메인 중앙 높은 종꽃 (y ~ 1.18m)
        (
            [(0.00, 0.04, 0.00), (-0.04, 0.44, -0.03), (-0.12, 0.86, -0.06), (-0.06, 1.16, -0.14), (0.04, 1.12, -0.22)],
            [0.032, 0.025, 0.020, 0.015, 0.011],
            (0.04, 1.12, -0.22),
            (0.28, -0.92, -0.26),
            1.08,
        ),
        # 좌측 중형 종꽃 (y ~ 0.90m)
        (
            [(-0.04, 0.04, 0.02), (-0.14, 0.36, 0.04), (-0.24, 0.68, 0.02), (-0.28, 0.88, -0.05), (-0.24, 0.84, -0.14)],
            [0.026, 0.021, 0.016, 0.013, 0.010],
            (-0.24, 0.84, -0.14),
            (-0.18, -0.94, -0.28),
            0.92,
        ),
        # 우측 소형 종꽃 (y ~ 0.72m)
        (
            [(0.04, 0.04, 0.02), (0.14, 0.30, 0.05), (0.24, 0.56, 0.04), (0.26, 0.72, -0.04), (0.20, 0.68, -0.12)],
            [0.024, 0.019, 0.015, 0.012, 0.009],
            (0.20, 0.68, -0.12),
            (0.24, -0.92, -0.30),
            0.84,
        ),
    ]

    for stem_pts, stem_r, tip_g, droop_dir, bell_scale in stems_and_bells:
        cr.add_swept_tube(bm, stem_pts, stem_r, radial_segments=7, material_index=1)
        _add_bell_blossom(bm, tip_g, droop_dir, bell_scale, material_index=2)

    mat_base = cr.create_pbr_material(
        name="mat_event_flower_base",
        texture_filename="wall.png",
        fallback_color=(0.18, 0.28, 0.16, 1.0),
        tint_color=(0.78, 0.88, 0.74, 1.0),
        tint_factor=0.35,
        roughness=0.92,
        specular=0.16,
    )
    mat_stem = cr.create_pbr_material(
        name="mat_event_flower_stem",
        texture_filename="floor.png",
        fallback_color=(0.14, 0.36, 0.20, 1.0),
        tint_color=(0.45, 0.88, 0.52, 1.0),
        tint_factor=0.60,
        roughness=0.82,
        specular=0.22,
    )
    mat_bloom = cr.create_pbr_material(
        name="mat_event_flower_glow",
        texture_filename=None,
        fallback_color=(0.172549, 0.525490, 0.721569, 1.0),  # #2c86b8
        roughness=0.35,
        specular=0.35,
        emission_color=(0.270588, 0.780392, 0.850980, 1.0),  # #45c7d9
        emission_strength=0.95,
    )

    obj = cr.finalize_bmesh_object(
        "event_flower",
        bm,
        [mat_base, mat_stem, mat_bloom],
        uv_mode="box",
        uv_scale=1.5,
        smooth=True,
    )
    return cr.export_glb([obj], cr.FOREST_MODEL_DIR / "event_flower.glb")


def main() -> None:
    cr.ensure_background_mode()
    print("=== SPEC-22 Forest 8-Module Blender 5.3 Builder ===")
    print(f"Texture Dir : {cr.FOREST_TEX_DIR}")
    print(f"Output Dir  : {cr.FOREST_MODEL_DIR}")

    builders = [
        ("bank_a.glb", lambda: build_bank("bank_a")),
        ("bank_b.glb", lambda: build_bank("bank_b")),
        ("bank_c.glb", lambda: build_bank("bank_c")),
        ("corner_outer.glb", build_corner_outer),
        ("tree_a.glb", lambda: build_tree("tree_a")),
        ("tree_b.glb", lambda: build_tree("tree_b")),
        ("prop_tuft_a.glb", build_prop_tuft_a),
        ("event_flower.glb", build_event_flower),
    ]

    for filename, fn in builders:
        m = fn()
        print(
            f"[BUILT] {filename:18s} | tris={m['tri_count']:4d} | "
            f"size=({m['size_x']:.4f}, {m['size_y']:.4f}, {m['size_z']:.4f}) | "
            f"min_y={m['min_y']:+.4f} | Y<2.10: max_d={m['max_d_low']:.4f} max_x={m['max_x_low']:.4f} | "
            f"bad_branch={m['bad_branch_count']} | uv={m['has_uv']} mat={m['has_material']}"
        )

    print("OK: Generated all 8 forest 3D modules cleanly.")


if __name__ == "__main__":
    main()
