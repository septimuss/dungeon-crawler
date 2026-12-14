"""BIOME-01 지하 저수조(dungeon 1~2층) EventProps & DecorProps 8종 3D 프롭 생성기 (Blender 5.3 CLI 전용).

실행:
    "D:\\Blender Foundation\\Blender 5.3\\blender.exe" --background --python tools/blender/build_biome01_props.py

기존 구조 모듈 6종(bank_a/b/c, corner_outer, prop_lantern_a, vault_rib)은 절대 건드리지 않으며,
res://assets/models/dungeon/ 아래에 아래 8종 프롭 GLB만 독립 생성한다:
    1. event_chest_closed.glb    (닫힌 보물상자 0.86 x 0.62 x 0.56)
    2. event_chest_open.glb      (열린 보물상자 0.86 x 0.88 x 0.68)
    3. event_spring_basin.glb    (맑은 수면 석조 회복 샘 1.04 x 0.78 x 1.04)
    4. event_spring_dry.glb      (마른 석조 회복 샘 1.04 x 0.78 x 1.04)
    5. event_lock_seal.glb       (잠긴 문 철제 빗장·자물쇠 봉인 0.72 x 0.96 x 0.22)
    6. event_plaque_stone.glb    (각인 석조 비석/안내판 0.68 x 1.28 x 0.26)
    7. decor_wall_medallion.glb  (벽면 저수조 문장 릴리프 0.74 x 0.74 x 0.12, 원점 중심)
    8. decor_urn_cluster.glb     (코너 석조·도기 항아리 3개 묶음 0.78 x 0.72 x 0.74)
"""

from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Callable

import bmesh
import bpy
from mathutils import Vector

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import common_rules as cr  # noqa: E402


# ---------------------------------------------------------------------------
# 공통 중립 JRPG 과슈 톤 재질 (베이킹된 주황/노란 조명 금지)
# ---------------------------------------------------------------------------

def _make_materials() -> dict[str, bpy.types.Material]:
    return {
        "wood": cr.create_pbr_material(
            "Mat_Prop_Wood",
            texture_filename=None,
            fallback_color=(0.24, 0.17, 0.12, 1.0),
            roughness=0.78,
            metallic=0.0,
            specular=0.20,
        ),
        "wood_dark": cr.create_pbr_material(
            "Mat_Prop_Wood_Dark",
            texture_filename=None,
            fallback_color=(0.09, 0.07, 0.06, 1.0),
            roughness=0.84,
            metallic=0.0,
            specular=0.12,
        ),
        "iron": cr.create_pbr_material(
            "Mat_Prop_Iron",
            texture_filename=None,
            fallback_color=(0.20, 0.23, 0.27, 1.0),
            roughness=0.46,
            metallic=0.78,
            specular=0.45,
        ),
        "bronze": cr.create_pbr_material(
            "Mat_Prop_Bronze",
            texture_filename=None,
            fallback_color=(0.42, 0.37, 0.26, 1.0),
            roughness=0.44,
            metallic=0.72,
            specular=0.48,
        ),
        "stone": cr.create_pbr_material(
            "Mat_Prop_Stone",
            texture_filename=None,
            fallback_color=(0.35, 0.41, 0.46, 1.0),
            roughness=0.84,
            metallic=0.0,
            specular=0.18,
        ),
        "stone_light": cr.create_pbr_material(
            "Mat_Prop_Stone_Light",
            texture_filename=None,
            fallback_color=(0.50, 0.56, 0.60, 1.0),
            roughness=0.80,
            metallic=0.0,
            specular=0.20,
        ),
        "stone_dark": cr.create_pbr_material(
            "Mat_Prop_Stone_Dark",
            texture_filename=None,
            fallback_color=(0.19, 0.23, 0.27, 1.0),
            roughness=0.87,
            metallic=0.0,
            specular=0.14,
        ),
        "water": cr.create_pbr_material(
            "Mat_Prop_Water",
            texture_filename=None,
            fallback_color=(0.16, 0.56, 0.62, 1.0),
            roughness=0.15,
            metallic=0.05,
            specular=0.58,
            emission_color=(0.14, 0.62, 0.70, 1.0),
            emission_strength=0.25,
        ),
        "ceramic_a": cr.create_pbr_material(
            "Mat_Prop_Ceramic_A",
            texture_filename=None,
            fallback_color=(0.42, 0.35, 0.30, 1.0),
            roughness=0.80,
            metallic=0.0,
            specular=0.20,
        ),
        "ceramic_b": cr.create_pbr_material(
            "Mat_Prop_Ceramic_B",
            texture_filename=None,
            fallback_color=(0.31, 0.38, 0.43, 1.0),
            roughness=0.82,
            metallic=0.0,
            specular=0.18,
        ),
        "ceramic_c": cr.create_pbr_material(
            "Mat_Prop_Ceramic_C",
            texture_filename=None,
            fallback_color=(0.47, 0.45, 0.41, 1.0),
            roughness=0.84,
            metallic=0.0,
            specular=0.18,
        ),
    }


# ---------------------------------------------------------------------------
# 공통 BMesh 지오메트리 헬퍼 (Godot Y-up, 로컬 -Z 정면 좌표 입력)
# ---------------------------------------------------------------------------

def _add_box(
    bm: bmesh.types.BMesh,
    min_g: tuple[float, float, float],
    max_g: tuple[float, float, float],
    mat_idx: int = 0,
    xform: Callable[[float, float, float], tuple[float, float, float]] | None = None,
) -> None:
    x0, y0, z0 = min_g
    x1, y1, z1 = max_g
    raw = (
        (x0, y0, z0),
        (x1, y0, z0),
        (x1, y0, z1),
        (x0, y0, z1),
        (x0, y1, z0),
        (x1, y1, z0),
        (x1, y1, z1),
        (x0, y1, z1),
    )
    verts = []
    for p in raw:
        gp = xform(*p) if xform is not None else p
        verts.append(bm.verts.new(cr.godot_to_blender(*gp)))

    faces = (
        (0, 3, 2, 1),  # bottom
        (4, 5, 6, 7),  # top
        (0, 1, 5, 4),  # front (-Z)
        (2, 3, 7, 6),  # back (+Z)
        (3, 0, 4, 7),  # left (-X)
        (1, 2, 6, 5),  # right (+X)
    )
    for idxs in faces:
        f = bm.faces.new(tuple(verts[i] for i in idxs))
        f.material_index = mat_idx


def _add_rotated_bar_xy(
    bm: bmesh.types.BMesh,
    cx: float,
    cy: float,
    half_len: float,
    half_w: float,
    half_d: float,
    angle_rad: float,
    mat_idx: int = 0,
) -> None:
    """XY 평면(정면 -Z 기준)에서 angle_rad만큼 기울어진 사각 빗장 바를 생성한다."""
    ca, sa = math.cos(angle_rad), math.sin(angle_rad)

    def _xf(lx: float, ly: float, lz: float) -> tuple[float, float, float]:
        gx = cx + lx * ca - ly * sa
        gy = cy + lx * sa + ly * ca
        return (gx, gy, lz)

    _add_box(bm, (-half_len, -half_w, -half_d), (half_len, half_w, half_d), mat_idx=mat_idx, xform=_xf)


def _add_extruded_arch_x(
    bm: bmesh.types.BMesh,
    x0: float,
    x1: float,
    base_y: float,
    arch_h: float,
    half_z: float,
    segs: int = 10,
    mat_idx: int = 0,
    xform: Callable[[float, float, float], tuple[float, float, float]] | None = None,
) -> None:
    """X축을 따라 펼쳐진 아치형(반타원 단면) 볼륨을 생성한다 (보물상자 뚜껑·철제 띠용)."""
    profile_yz: list[tuple[float, float]] = []
    for i in range(segs + 1):
        ang = math.pi * (i / float(segs))  # 0 (front -Z) -> pi (back +Z)
        pz = -math.cos(ang) * half_z
        py = base_y + math.sin(ang) * arch_h
        profile_yz.append((py, pz))

    ring_l: list[bmesh.types.BMVert] = []
    ring_r: list[bmesh.types.BMVert] = []
    for py, pz in profile_yz:
        pl = xform(x0, py, pz) if xform is not None else (x0, py, pz)
        pr = xform(x1, py, pz) if xform is not None else (x1, py, pz)
        ring_l.append(bm.verts.new(cr.godot_to_blender(*pl)))
        ring_r.append(bm.verts.new(cr.godot_to_blender(*pr)))

    # 아치 외피
    for i in range(segs):
        f = bm.faces.new((ring_l[i], ring_r[i], ring_r[i + 1], ring_l[i + 1]))
        f.material_index = mat_idx
    # 하단 마감
    f_bot = bm.faces.new((ring_l[0], ring_l[-1], ring_r[-1], ring_r[0]))
    f_bot.material_index = mat_idx
    # 좌·우 끝면 캡
    f_l = bm.faces.new(tuple(reversed(ring_l)))
    f_l.material_index = mat_idx
    f_r = bm.faces.new(tuple(ring_r))
    f_r.material_index = mat_idx


def _add_revolved_y(
    bm: bmesh.types.BMesh,
    center_xz: tuple[float, float],
    profile_yr: list[tuple[float, float]],
    segs: int = 8,
    phase_offset: float | None = None,
    mat_idx: int = 0,
    cap_bottom: bool = True,
    cap_top: bool = True,
) -> None:
    """Godot Y축 회전체(석조 수반·항아리 등)를 생성한다."""
    cx, cz = center_xz
    phase = (math.pi / segs) if phase_offset is None else phase_offset
    rings: list[list[bmesh.types.BMVert]] = []
    for gy, r in profile_yr:
        ring: list[bmesh.types.BMVert] = []
        for s in range(segs):
            ang = (2.0 * math.pi * s) / segs + phase
            gx = cx + math.cos(ang) * r
            gz = cz + math.sin(ang) * r
            ring.append(bm.verts.new(cr.godot_to_blender(gx, gy, gz)))
        rings.append(ring)

    for li in range(len(rings) - 1):
        r0, r1 = rings[li], rings[li + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_idx

    if cap_bottom and rings:
        f = bm.faces.new(tuple(reversed(rings[0])))
        f.material_index = mat_idx
    if cap_top and rings:
        f = bm.faces.new(tuple(rings[-1]))
        f.material_index = mat_idx


def _add_revolved_z(
    bm: bmesh.types.BMesh,
    center_xy: tuple[float, float],
    profile_zr: list[tuple[float, float]],
    segs: int = 16,
    phase_offset: float = 0.0,
    mat_idx: int = 0,
    cap_front: bool = True,
    cap_back: bool = True,
) -> None:
    """Godot Z축 회전체(벽면 원형/팔각 문장 릴리프 등)를 생성한다."""
    cx, cy = center_xy
    rings: list[list[bmesh.types.BMVert]] = []
    for gz, r in profile_zr:
        ring: list[bmesh.types.BMVert] = []
        for s in range(segs):
            ang = (2.0 * math.pi * s) / segs + phase_offset
            gx = cx + math.cos(ang) * r
            gy = cy + math.sin(ang) * r
            ring.append(bm.verts.new(cr.godot_to_blender(gx, gy, gz)))
        rings.append(ring)

    for li in range(len(rings) - 1):
        r0, r1 = rings[li], rings[li + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = mat_idx

    if cap_front and rings:
        f = bm.faces.new(tuple(reversed(rings[0])))
        f.material_index = mat_idx
    if cap_back and rings:
        f = bm.faces.new(tuple(rings[-1]))
        f.material_index = mat_idx


def _add_octagonal_ring_z(
    bm: bmesh.types.BMesh,
    z_front: float,
    z_back: float,
    r_inner: float,
    r_outer: float,
    segs: int = 16,
    phase: float = 0.0,
    mat_idx: int = 0,
) -> None:
    """Z축 평면의 돌출 원형/다각 몰딩 링을 생성한다."""
    f_in, f_out, b_in, b_out = [], [], [], []
    for s in range(segs):
        ang = (2.0 * math.pi * s) / segs + phase
        ca, sa = math.cos(ang), math.sin(ang)
        f_in.append(bm.verts.new(cr.godot_to_blender(ca * r_inner, sa * r_inner, z_front)))
        f_out.append(bm.verts.new(cr.godot_to_blender(ca * r_outer, sa * r_outer, z_front)))
        b_in.append(bm.verts.new(cr.godot_to_blender(ca * r_inner, sa * r_inner, z_back)))
        b_out.append(bm.verts.new(cr.godot_to_blender(ca * r_outer, sa * r_outer, z_back)))

    for s in range(segs):
        sn = (s + 1) % segs
        for quad in (
            (f_in[s], f_out[s], f_out[sn], f_in[sn]),  # front face
            (b_out[s], b_in[s], b_in[sn], b_out[sn]),  # back face
            (f_out[s], b_out[s], b_out[sn], f_out[sn]),  # outer rim
            (b_in[s], f_in[s], f_in[sn], b_in[sn]),  # inner rim
        ):
            f = bm.faces.new(quad)
            f.material_index = mat_idx


def _add_rhombus_prism_z(
    bm: bmesh.types.BMesh,
    half_w: float,
    half_h: float,
    z_front: float,
    z_back: float,
    mat_idx: int = 0,
) -> None:
    """정면(-Z)에 양각되는 Astrolabe 마름모 릴리프를 생성한다."""
    pts_xy = ((0.0, half_h), (half_w, 0.0), (0.0, -half_h), (-half_w, 0.0))
    front = [bm.verts.new(cr.godot_to_blender(x, y, z_front)) for x, y in pts_xy]
    back = [bm.verts.new(cr.godot_to_blender(x, y, z_back)) for x, y in pts_xy]
    f_f = bm.faces.new(tuple(front))
    f_f.material_index = mat_idx
    f_b = bm.faces.new(tuple(reversed(back)))
    f_b.material_index = mat_idx
    for i in range(4):
        ni = (i + 1) % 4
        f_s = bm.faces.new((front[i], back[i], back[ni], front[ni]))
        f_s.material_index = mat_idx


# ---------------------------------------------------------------------------
# 1 & 2. 보물상자 닫힘 / 열림 (event_chest_closed.glb, event_chest_open.glb)
# ---------------------------------------------------------------------------

def _build_chest(is_open: bool) -> dict[str, float | int | bool]:
    cr.reset_scene()
    mats = _make_materials()
    mat_list = [mats["wood"], mats["iron"], mats["bronze"], mats["wood_dark"]]
    bm = bmesh.new()

    # 하단 받침 레일 & 몸통 (닫힘/열림 공통, 바닥 Y=0.0)
    _add_box(bm, (-0.41, 0.00, -0.25), (-0.31, 0.05, 0.25), mat_idx=1)
    _add_box(bm, (0.31, 0.00, -0.25), (0.41, 0.05, 0.25), mat_idx=1)

    if not is_open:
        # 닫힘 몸통(솔리드)
        _add_box(bm, (-0.40, 0.04, -0.25), (0.40, 0.38, 0.25), mat_idx=0)
    else:
        # 열림 몸통(속이 빈 목재 4벽 + 어두운 내부 바닥)
        t = 0.055
        _add_box(bm, (-0.40, 0.04, -0.25), (0.40, 0.10, 0.25), mat_idx=3)  # 내부 바닥
        _add_box(bm, (-0.40, 0.10, -0.25), (0.40, 0.38, -0.25 + t), mat_idx=0)  # 앞벽
        _add_box(bm, (-0.40, 0.10, 0.25 - t), (0.40, 0.38, 0.25), mat_idx=0)  # 뒷벽
        _add_box(bm, (-0.40, 0.10, -0.25 + t), (-0.40 + t, 0.38, 0.25 - t), mat_idx=0)  # 좌벽
        _add_box(bm, (0.40 - t, 0.10, -0.25 + t), (0.40, 0.38, 0.25 - t), mat_idx=0)  # 우벽
        # 어두운 내벽 안감
        _add_box(bm, (-0.34, 0.10, -0.19), (0.34, 0.35, -0.18), mat_idx=3)
        _add_box(bm, (-0.34, 0.10, 0.18), (0.34, 0.35, 0.19), mat_idx=3)

    # 하단·상단 수평 철제 테두리 띠
    _add_box(bm, (-0.415, 0.045, -0.262), (0.415, 0.085, 0.262), mat_idx=1)
    _add_box(bm, (-0.415, 0.345, -0.262), (0.415, 0.382, 0.262), mat_idx=1)

    # 양측·중앙 수직 철제 보강 띠 3줄 (몸통 구간)
    for bx0, bx1 in ((-0.43, -0.365), (-0.032, 0.032), (0.365, 0.43)):
        _add_box(bm, (bx0, 0.04, -0.268), (bx1, 0.382, 0.268), mat_idx=1)

    # 측면 철제 손잡이 고리
    for sx in (-0.43, 0.41):
        _add_box(bm, (sx, 0.21, -0.07), (sx + 0.02, 0.25, 0.07), mat_idx=2)

    # 정면(-Z) 청동 자물쇠 본체
    _add_box(bm, (-0.068, 0.25, -0.280), (0.068, 0.375, -0.248), mat_idx=2)
    _add_box(bm, (-0.015, 0.285, -0.284), (0.015, 0.340, -0.275), mat_idx=3)

    # 아치형 뚜껑 + 보강 띠 3줄 (열림 시 뒤쪽 힌지 기준 ~97° 열어젖힘)
    hinge_y = 0.38
    hinge_z = 0.25
    lid_arch_h = 0.165 if is_open else 0.225

    def _lid_xf(gx: float, gy: float, gz: float) -> tuple[float, float, float]:
        if not is_open:
            return (gx, gy, gz)
        alpha = math.radians(95.0)
        ca, sa = math.cos(alpha), math.sin(alpha)
        dy = gy - hinge_y
        dz = gz - hinge_z
        ny = hinge_y + dy * ca - dz * sa
        nz = hinge_z + dy * sa + dz * ca
        return (gx, ny, nz)

    _add_extruded_arch_x(
        bm,
        x0=-0.405,
        x1=0.405,
        base_y=hinge_y,
        arch_h=lid_arch_h,
        half_z=0.252,
        segs=10,
        mat_idx=0,
        xform=_lid_xf,
    )
    for bx0, bx1 in ((-0.43, -0.365), (-0.032, 0.032), (0.365, 0.43)):
        _add_extruded_arch_x(
            bm,
            x0=bx0,
            x1=bx1,
            base_y=hinge_y,
            arch_h=lid_arch_h + 0.015,
            half_z=0.268,
            segs=10,
            mat_idx=1,
            xform=_lid_xf,
        )
    # 뚜껑 앞쪽 걸쇠
    _add_box(bm, (-0.042, hinge_y - 0.01, -0.278), (0.042, hinge_y + 0.075, -0.248), mat_idx=2, xform=_lid_xf)

    name = "event_chest_open" if is_open else "event_chest_closed"
    obj = cr.finalize_bmesh_object(name, bm, mat_list, uv_mode="box", uv_scale=1.2, smooth=False)
    out_path = cr.DUNGEON_MODEL_DIR / f"{name}.glb"
    return cr.export_glb([obj], out_path)


# ---------------------------------------------------------------------------
# 3 & 4. 회복 샘 활성 / 고갈 (event_spring_basin.glb, event_spring_dry.glb)
# ---------------------------------------------------------------------------

def _build_spring(has_water: bool) -> dict[str, float | int | bool]:
    cr.reset_scene()
    mats = _make_materials()
    mat_list = [mats["stone"], mats["stone_light"], mats["stone_dark"], mats["water"]]
    bm = bmesh.new()

    # 팔각형 석조 받침대 + 홈이 파인 수반 (flat-to-flat 1.04m -> r = 1.04 / (2*cos(pi/8)) = 0.5628)
    r_outer = 0.5628
    # 외곽 프로파일 (바닥 Y=0 -> 상단 림 Y=0.78 -> 내벽 하강 -> 내측 바닥 Y=0.56)
    pedestal_profile = [
        (0.00, 0.48),
        (0.09, 0.48),
        (0.13, 0.42),
        (0.18, 0.31),
        (0.42, 0.29),
        (0.49, 0.43),
        (0.62, r_outer),
        (0.75, r_outer),
    ]
    _add_revolved_y(bm, (0.0, 0.0), pedestal_profile, segs=8, mat_idx=0, cap_bottom=True, cap_top=False)

    # 상단 베벨 림 (밝은 절단 석재)
    rim_profile = [
        (0.75, r_outer),
        (0.78, r_outer - 0.03),
        (0.78, 0.43),
        (0.74, 0.41),
    ]
    _add_revolved_y(bm, (0.0, 0.0), rim_profile, segs=8, mat_idx=1, cap_bottom=False, cap_top=False)

    # 수반 내부 벽 + 어두운 석재 바닥
    inner_profile = [
        (0.74, 0.41),
        (0.58, 0.35),
        (0.56, 0.31),
    ]
    _add_revolved_y(bm, (0.0, 0.0), inner_profile, segs=8, mat_idx=2, cap_bottom=False, cap_top=True)

    if has_water:
        # 맑은 청록색 수면 디스크 + 중앙 잔물결 링
        water_profile = [
            (0.695, 0.405),
            (0.715, 0.412),
        ]
        _add_revolved_y(bm, (0.0, 0.0), water_profile, segs=16, mat_idx=3, cap_bottom=False, cap_top=True)
        ripple_profile = [
            (0.715, 0.19),
            (0.722, 0.16),
            (0.715, 0.13),
        ]
        _add_revolved_y(bm, (0.0, 0.0), ripple_profile, segs=16, mat_idx=3, cap_bottom=False, cap_top=False)
    else:
        # 마른 수반 바닥에 작은 마른 석조 파편 2개 배치
        _add_box(bm, (-0.14, 0.56, -0.06), (-0.05, 0.60, 0.04), mat_idx=0)
        _add_box(bm, (0.08, 0.56, 0.05), (0.16, 0.59, 0.13), mat_idx=0)

    name = "event_spring_basin" if has_water else "event_spring_dry"
    obj = cr.finalize_bmesh_object(name, bm, mat_list, uv_mode="box", uv_scale=1.0, smooth=False)
    out_path = cr.DUNGEON_MODEL_DIR / f"{name}.glb"
    return cr.export_glb([obj], out_path)


# ---------------------------------------------------------------------------
# 5. 잠긴 문 철제 자물쇠·사슬 봉인 (event_lock_seal.glb, 0.72 x 0.96 x 0.22)
# ---------------------------------------------------------------------------

def build_lock_seal() -> dict[str, float | int | bool]:
    cr.reset_scene()
    mats = _make_materials()
    mat_list = [mats["iron"], mats["bronze"], mats["stone_dark"]]
    bm = bmesh.new()

    cy = 0.48
    # 교차된 대각선 철제 빗장 2본 (양면 돌출로 문 패널 양쪽에서 뚜렷하게 보임)
    # 53° 대각선: 폭 ~0.72m, 높이 ~0.96m 정확 매칭
    diag_angle = math.radians(53.0)
    _add_rotated_bar_xy(bm, 0.0, cy, half_len=0.56, half_w=0.042, half_d=0.082, angle_rad=diag_angle, mat_idx=0)
    _add_rotated_bar_xy(bm, 0.0, cy, half_len=0.56, half_w=0.042, half_d=0.082, angle_rad=-diag_angle, mat_idx=0)

    # 상·하 수평 철제 결속대 (폭 0.72m)
    _add_box(bm, (-0.36, 0.00, -0.088), (0.36, 0.075, 0.088), mat_idx=0)
    _add_box(bm, (-0.36, 0.885, -0.088), (0.36, 0.960, 0.088), mat_idx=0)

    # 사슬 고리 리벳 4곳
    for rx in (-0.28, 0.28):
        for ry in (0.038, 0.922):
            _add_box(bm, (rx - 0.032, ry - 0.032, -0.102), (rx + 0.032, ry + 0.032, 0.102), mat_idx=1)

    # 중앙 대형 청동 자물쇠 문장 (양면 대칭, 두께 Z = [-0.11, +0.11] -> 0.22m)
    _add_box(bm, (-0.145, cy - 0.165, -0.105), (0.145, cy + 0.135, 0.105), mat_idx=1)
    # 자물쇠 상단 U자 쇠고리
    _add_box(bm, (-0.095, cy + 0.135, -0.095), (-0.050, cy + 0.265, 0.095), mat_idx=0)
    _add_box(bm, (0.050, cy + 0.135, -0.095), (0.095, cy + 0.265, 0.095), mat_idx=0)
    _add_box(bm, (-0.095, cy + 0.225, -0.095), (0.095, cy + 0.275, 0.095), mat_idx=0)
    # 양면 열쇠구멍
    _add_box(bm, (-0.026, cy - 0.095, -0.110), (0.026, cy + 0.035, 0.110), mat_idx=2)
    _add_box(bm, (-0.042, cy + 0.015, -0.110), (0.042, cy + 0.075, 0.110), mat_idx=2)

    obj = cr.finalize_bmesh_object("event_lock_seal", bm, mat_list, uv_mode="box", uv_scale=1.2, smooth=False)
    return cr.export_glb([obj], cr.DUNGEON_MODEL_DIR / "event_lock_seal.glb")


# ---------------------------------------------------------------------------
# 6. 석조 비석/안내판 (event_plaque_stone.glb, 0.68 x 1.28 x 0.26, 정면 -Z)
# ---------------------------------------------------------------------------

def build_plaque_stone() -> dict[str, float | int | bool]:
    cr.reset_scene()
    mats = _make_materials()
    mat_list = [mats["stone"], mats["stone_light"], mats["stone_dark"]]
    bm = bmesh.new()

    # 2단 받침석 (폭 0.68m, 깊이 0.26m, 바닥 Y=0.0)
    _add_box(bm, (-0.34, 0.00, -0.13), (0.34, 0.13, 0.13), mat_idx=0)
    _add_box(bm, (-0.30, 0.13, -0.11), (0.30, 0.23, 0.11), mat_idx=1)

    # 석비 몸통
    _add_box(bm, (-0.265, 0.23, -0.088), (0.265, 1.02, 0.088), mat_idx=0)

    # 상단 아치형 캡 (Y=1.02 -> 1.28)
    segs = 10
    arch_r_x = 0.275
    arch_h = 0.26
    z0, z1 = -0.098, 0.098
    f_verts: list[bmesh.types.BMVert] = []
    b_verts: list[bmesh.types.BMVert] = []
    for i in range(segs + 1):
        ang = math.pi * (i / float(segs))
        gx = -math.cos(ang) * arch_r_x
        gy = 1.02 + math.sin(ang) * arch_h
        f_verts.append(bm.verts.new(cr.godot_to_blender(gx, gy, z0)))
        b_verts.append(bm.verts.new(cr.godot_to_blender(gx, gy, z1)))
    for i in range(segs):
        f_arc = bm.faces.new((f_verts[i], f_verts[i + 1], b_verts[i + 1], b_verts[i]))
        f_arc.material_index = 1
    bm.faces.new(tuple(f_verts)).material_index = 1
    bm.faces.new(tuple(reversed(b_verts))).material_index = 1
    bm.faces.new((f_verts[0], b_verts[0], b_verts[-1], f_verts[-1])).material_index = 1

    # 정면(-Z) 양각 석조 프레임 + 어두운 음각 비문 패널
    _add_box(bm, (-0.225, 0.34, -0.106), (0.225, 0.96, -0.084), mat_idx=1)
    _add_box(bm, (-0.185, 0.38, -0.112), (0.185, 0.92, -0.096), mat_idx=2)

    # 비문 각인 라인 4줄
    for ly in (0.82, 0.71, 0.60, 0.49):
        half_lw = 0.135 if ly > 0.55 else 0.095
        _add_box(bm, (-half_lw, ly - 0.014, -0.118), (half_lw, ly + 0.014, -0.108), mat_idx=1)

    obj = cr.finalize_bmesh_object("event_plaque_stone", bm, mat_list, uv_mode="box", uv_scale=1.0, smooth=False)
    return cr.export_glb([obj], cr.DUNGEON_MODEL_DIR / "event_plaque_stone.glb")


# ---------------------------------------------------------------------------
# 7. 벽면 부착 고대 저수조 문장 릴리프 (decor_wall_medallion.glb, 0.74 x 0.74 x 0.12)
#    원점 (0, 0, 0) 중심, 뒷면 Z=+0.02 평면 밀착, 정면 -Z 돌출 (-0.10)
# ---------------------------------------------------------------------------

def build_wall_medallion() -> dict[str, float | int | bool]:
    cr.reset_scene()
    mats = _make_materials()
    mat_list = [mats["stone"], mats["stone_light"], mats["stone_dark"], mats["bronze"]]
    bm = bmesh.new()

    # 외곽 16각 원형 석판 (직경 0.74m -> r = 0.37m, Z = [-0.04, +0.02])
    _add_revolved_z(
        bm,
        center_xy=(0.0, 0.0),
        profile_zr=[(-0.04, 0.355), (-0.025, 0.370), (0.02, 0.370)],
        segs=16,
        phase_offset=math.pi / 16.0,
        mat_idx=0,
        cap_front=True,
        cap_back=True,
    )

    # 어두운 내측 배경 원반
    _add_revolved_z(
        bm,
        center_xy=(0.0, 0.0),
        profile_zr=[(-0.048, 0.285), (-0.036, 0.285)],
        segs=16,
        phase_offset=math.pi / 16.0,
        mat_idx=2,
        cap_front=True,
        cap_back=False,
    )

    # 외곽 양각 석조 링 몰딩 + 내측 Astrolabe 링
    _add_octagonal_ring_z(bm, z_front=-0.075, z_back=-0.036, r_inner=0.280, r_outer=0.345, segs=16, phase=math.pi / 16.0, mat_idx=1)
    _add_octagonal_ring_z(bm, z_front=-0.072, z_back=-0.044, r_inner=0.165, r_outer=0.205, segs=16, phase=math.pi / 16.0, mat_idx=3)

    # 중앙 양각 마름모(Rhombus) 문장 + 청동 중앙 보스 (정면 최대 돌출 Z = -0.10 -> 총 두께 0.12m)
    _add_rhombus_prism_z(bm, half_w=0.215, half_h=0.215, z_front=-0.088, z_back=-0.044, mat_idx=1)
    _add_rhombus_prism_z(bm, half_w=0.105, half_h=0.105, z_front=-0.100, z_back=-0.082, mat_idx=3)

    obj = cr.finalize_bmesh_object("decor_wall_medallion", bm, mat_list, uv_mode="box", uv_scale=1.5, smooth=False)
    return cr.export_glb([obj], cr.DUNGEON_MODEL_DIR / "decor_wall_medallion.glb")


# ---------------------------------------------------------------------------
# 8. 코너 석조·도기 항아리 3개 묶음 (decor_urn_cluster.glb, 0.78 x 0.72 x 0.74)
# ---------------------------------------------------------------------------

def _add_urn(
    bm: bmesh.types.BMesh,
    center_xz: tuple[float, float],
    height: float,
    max_r: float,
    mat_idx: int,
    rim_mat_idx: int,
    segs: int = 14,
) -> None:
    """바닥 Y=0에 안정 접지되고 상단 입구가 살짝 오목한 도기 항아리를 생성한다."""
    h = height
    r = max_r
    outer_prof = [
        (0.00 * h, 0.56 * r),
        (0.06 * h, 0.62 * r),
        (0.22 * h, 0.88 * r),
        (0.46 * h, 1.00 * r),
        (0.68 * h, 0.86 * r),
        (0.82 * h, 0.54 * r),
        (0.92 * h, 0.50 * r),
        (0.98 * h, 0.62 * r),
        (1.00 * h, 0.58 * r),
    ]
    _add_revolved_y(bm, center_xz, outer_prof, segs=segs, phase_offset=0.0, mat_idx=mat_idx, cap_bottom=True, cap_top=False)
    # 입구 안쪽 어두운 오목부
    inner_prof = [
        (1.00 * h, 0.58 * r),
        (0.96 * h, 0.44 * r),
        (0.82 * h, 0.36 * r),
    ]
    _add_revolved_y(bm, center_xz, inner_prof, segs=segs, phase_offset=0.0, mat_idx=rim_mat_idx, cap_bottom=False, cap_top=True)


def build_urn_cluster() -> dict[str, float | int | bool]:
    cr.reset_scene()
    mats = _make_materials()
    mat_list = [mats["ceramic_a"], mats["ceramic_b"], mats["ceramic_c"], mats["stone_dark"]]
    bm = bmesh.new()

    # 대/중/소 항아리 3개 비대칭 군집 (바닥 Y=0 접지, 총 크기 ~0.78 x 0.72 x 0.74)
    # 1. 대형 암포라 (좌후방)
    _add_urn(bm, center_xz=(-0.15, 0.13), height=0.72, max_r=0.23, mat_idx=0, rim_mat_idx=3, segs=14)
    # 대형 항아리 양측 손잡이
    _add_box(bm, (-0.39, 0.44, 0.10), (-0.31, 0.58, 0.16), mat_idx=0)
    _add_box(bm, (0.01, 0.44, 0.10), (0.09, 0.58, 0.16), mat_idx=0)

    # 2. 중형 석기 항아리 (우측)
    _add_urn(bm, center_xz=(0.21, 0.04), height=0.52, max_r=0.18, mat_idx=1, rim_mat_idx=3, segs=14)

    # 3. 소형 토기 단지 (전방)
    _add_urn(bm, center_xz=(-0.02, -0.22), height=0.34, max_r=0.15, mat_idx=2, rim_mat_idx=3, segs=12)

    obj = cr.finalize_bmesh_object("decor_urn_cluster", bm, mat_list, uv_mode="box", uv_scale=1.4, smooth=True)
    return cr.export_glb([obj], cr.DUNGEON_MODEL_DIR / "decor_urn_cluster.glb")


# ---------------------------------------------------------------------------
# 메인 엔트리포인트
# ---------------------------------------------------------------------------

def main() -> None:
    cr.ensure_background_mode()
    print("=== BIOME-01 Dungeon EventProps & DecorProps Builder (Blender 5.3) ===")
    print(f"Output directory: {cr.DUNGEON_MODEL_DIR}")

    builders: list[tuple[str, Callable[[], dict[str, float | int | bool]]]] = [
        ("event_chest_closed.glb", lambda: _build_chest(False)),
        ("event_chest_open.glb", lambda: _build_chest(True)),
        ("event_spring_basin.glb", lambda: _build_spring(True)),
        ("event_spring_dry.glb", lambda: _build_spring(False)),
        ("event_lock_seal.glb", build_lock_seal),
        ("event_plaque_stone.glb", build_plaque_stone),
        ("decor_wall_medallion.glb", build_wall_medallion),
        ("decor_urn_cluster.glb", build_urn_cluster),
    ]

    for fname, fn in builders:
        m = fn()
        print(
            f"[BUILT] {fname:<26s} | tris={int(m['tri_count']):4d} | "
            f"size=({m['size_x']:.4f}, {m['size_y']:.4f}, {m['size_z']:.4f}) | "
            f"min_y={m['min_y']:.4f} | uv={m['has_uv']} mat={m['has_material']}"
        )

    print("OK: Built all 8 BIOME-01 dungeon event & decor prop GLBs (existing 6 structure GLBs untouched).")


if __name__ == "__main__":
    main()
