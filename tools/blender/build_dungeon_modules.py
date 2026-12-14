"""SPEC-26 / SPEC-27 / SPEC-28 지하 저수조 바이옴(dungeon, B1F) 6종 3D 모듈 자동 생성기 (Blender 5.3 CLI 전용).

실행:
    "D:\\Blender Foundation\\Blender 5.3\\blender.exe" -b --factory-startup -P tools/blender/build_dungeon_modules.py

산출물 (res://assets/models/dungeon/):
    - bank_a.glb         (표준 석조 벽 2.0 x 2.55m, 수직 0..1 웨더링 UV 정렬 + 하단 주춧돌 + 상단 아치 코벨)
    - bank_b.glb         (미세 석재 요철 변형 벽 2.0 x 2.55m, 1-서페이스 Mat_Cistern_Wall, 수직 0..1 UV 정렬, 양 끝 단면 bank_a와 100% 동일)
    - bank_c.glb         (하단 습기·이끼 턱 + 석재 블록 요철 리듬 변형 벽, 수직 0..1 UV 정렬, 양 끝 단면 bank_a와 100% 동일)
    - corner_outer.glb   (외각 모서리 마감용 각진 석조 기둥 Corner Pilaster 2.55m, Mat_Cistern_Trim UV 정리)
    - prop_lantern_a.glb (벽걸이 주철 브래킷 + 강화 호박색 발광 #ff8c24 / Strength 2.4 유리 랜턴)
    - vault_rib.glb      (통로 천장을 가로지르는 석조 배럴 볼트 아치 리브 + 쐐기석·중앙 쐐기돌, Mat_Cistern_Trim UV 정리)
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

DUNGEON_PBR_DIR: Path = cr.PROJECT_ROOT / "assets" / "textures" / "dungeon" / "pbr_2k"
WALL_UV_HEIGHT: float = 2.55
TRIM_UV_SCALE: float = 0.625


def _resolve_stone_texture() -> tuple[str, Path]:
    """쿨톤 2K rock_diff.jpg가 있으면 우선 사용하고, 없으면 기본 wall.png를 사용한다."""
    if (DUNGEON_PBR_DIR / "rock_diff.jpg").is_file():
        return ("rock_diff.jpg", DUNGEON_PBR_DIR)
    return ("wall.png", cr.DUNGEON_TEX_DIR)


def _resolve_trim_texture() -> tuple[str, Path]:
    """깎은 석재 2K trim_diff.jpg가 있으면 우선 사용하고, 없으면 벽 석재 텍스처로 폴백한다."""
    if (DUNGEON_PBR_DIR / "trim_diff.jpg").is_file():
        return ("trim_diff.jpg", DUNGEON_PBR_DIR)
    return _resolve_stone_texture()


# ---------------------------------------------------------------------------
# 1. 지하 저수조 석조 벽체 3변형 (bank_a / bank_b / bank_c)
#    - 실내 천장 Y = 2.55m에 정확히 맞닿아 틈 0, 바닥 Y = -0.06m 묻힘
#    - Y < 2.10m 구간 max_d <= 0.24m 엄수, Y = 2.10..2.55m 상단 코벨 max_d <= 0.36m
#    - 양 끝 단면(u = 0, u = 1) 100% 일치
# ---------------------------------------------------------------------------

BANK_PROFILE_Y: tuple[float, ...] = (
    -0.06,
    0.00,
    0.22,
    0.28,
    0.46,
    0.66,
    0.88,
    1.10,
    1.28,
    1.46,
    1.68,
    1.88,
    1.98,
    2.08,
    2.20,
    2.34,
    2.46,
    2.55,
)
BANK_END_FRONT_D: tuple[float, ...] = (
    0.16,
    0.16,
    0.16,
    0.10,
    0.10,
    0.10,
    0.10,
    0.10,
    0.10,
    0.10,
    0.10,
    0.10,
    0.15,
    0.21,
    0.26,
    0.31,
    0.34,
    0.35,
)
BANK_BACK_Z: float = 0.18  # Godot +Z (벽 안쪽 두께)


def _end_pilaster_offset(u: float, gy: float) -> float:
    """양 끝(u=0, u=1)에서 동일한 얇은 필라스터 단면을 형성한다 (3변형 100% 동일)."""
    if gy < 0.26 or gy > 1.92:
        return 0.0
    edge_dist = min(u, 1.0 - u)
    width = 0.09
    if edge_dist >= width:
        return 0.0
    t = 1.0 - (edge_dist / width)
    return 0.028 * (0.5 - 0.5 * math.cos(math.pi * t))


def _bank_interior_displacement(variant: str, u: float, gx: float, gy: float) -> float:
    """u=0 및 u=1에서 반드시 0.0을 보장하는 중앙부 석재 요철(delta_d) 반환."""
    env = math.sin(math.pi * u) ** 1.35
    if env <= 1e-9:
        return 0.0
    if gy <= 0.01 or gy >= 2.52:
        return 0.0

    if variant == "bank_a":
        if 0.30 <= gy <= 1.86:
            course = math.sin((gy - 0.28) * (math.pi * 5.0 / 1.60))
            return 0.008 * course * env
        return 0.0

    if variant == "bank_b":
        # 미세한 석재 블록 요철 변형만 유지 (1-서페이스 Mat_Cistern_Wall, 양 끝 u=0/1 단면 bank_a와 100% 동일)
        if 0.30 <= gy <= 1.86:
            course = math.sin((gy - 0.36) * (math.pi * 4.0 / 1.56))
            masonry_rhythm = 0.55 + 0.45 * math.cos(math.pi * 2.0 * u)
            return 0.012 * course * masonry_rhythm * env
        return 0.0

    # bank_c: 하단 습기·이끼 석재 턱 + 교차 애슐러 블록 리듬
    dd = 0.0
    if 0.20 <= gy <= 0.64:
        ledge_env = math.sin(math.pi * ((gy - 0.20) / 0.44))
        block_wave = 0.65 + 0.35 * math.cos(math.pi * 4.0 * u)
        dd += 0.042 * ledge_env * block_wave * env
    elif 0.64 < gy <= 1.86:
        row_idx = int((gy - 0.64) / 0.30)
        phase = 0.5 if (row_idx % 2 == 1) else 0.0
        block = math.sin(math.pi * (3.0 * u + phase))
        dd += 0.018 * block * env
    return dd


def _add_box_godot(
    bm: bmesh.types.BMesh,
    min_g: tuple[float, float, float],
    max_g: tuple[float, float, float],
    material_index: int = 0,
) -> None:
    x0, y0, z0 = min_g
    x1, y1, z1 = max_g
    corners = [
        bm.verts.new(cr.godot_to_blender(x0, y0, z0)),  # 0
        bm.verts.new(cr.godot_to_blender(x1, y0, z0)),  # 1
        bm.verts.new(cr.godot_to_blender(x1, y0, z1)),  # 2
        bm.verts.new(cr.godot_to_blender(x0, y0, z1)),  # 3
        bm.verts.new(cr.godot_to_blender(x0, y1, z0)),  # 4
        bm.verts.new(cr.godot_to_blender(x1, y1, z0)),  # 5
        bm.verts.new(cr.godot_to_blender(x1, y1, z1)),  # 6
        bm.verts.new(cr.godot_to_blender(x0, y1, z1)),  # 7
    ]
    faces = (
        (0, 3, 2, 1),  # bottom
        (4, 5, 6, 7),  # top
        (0, 1, 5, 4),  # front (-Z)
        (2, 3, 7, 6),  # back (+Z)
        (3, 0, 4, 7),  # left (-X)
        (1, 2, 6, 5),  # right (+X)
    )
    for f_idx in faces:
        f = bm.faces.new(tuple(corners[i] for i in f_idx))
        f.material_index = material_index


def _add_revolved_profile(
    bm: bmesh.types.BMesh,
    center_xz: tuple[float, float],
    profile_yr: list[tuple[float, float]],
    segs: int,
    material_index: int = 0,
    cap_bottom: bool = True,
    cap_top: bool = True,
) -> None:
    cx, cz = center_xz
    rings: list[list[bmesh.types.BMVert]] = []
    for gy, r in profile_yr:
        ring: list[bmesh.types.BMVert] = []
        for s in range(segs):
            ang = (2.0 * math.pi * s) / segs + (math.pi / segs)
            gx = cx + math.cos(ang) * r
            gz = cz + math.sin(ang) * r
            ring.append(bm.verts.new(cr.godot_to_blender(gx, gy, gz)))
        rings.append(ring)

    for li in range(len(rings) - 1):
        r0, r1 = rings[li], rings[li + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            f = bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))
            f.material_index = material_index

    if cap_bottom and len(rings) > 0:
        f = bm.faces.new(tuple(reversed(rings[0])))
        f.material_index = material_index
    if cap_top and len(rings) > 0:
        f = bm.faces.new(tuple(rings[-1]))
        f.material_index = material_index


def _apply_bank_architectural_uvs(obj: bpy.types.Object) -> None:
    """SPEC-28: 벽체(Surface 0)에 수평 U∈[0,1] · 수직 V∈[0,1](Y=0..2.55m) 정렬 UV를 기록한다."""
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_data = mesh.uv_layers.active.data
    verts = mesh.vertices

    for poly in mesh.polygons:
        nx, _ny, _nz = cr.blender_to_godot(poly.normal)
        is_side_cap = abs(nx) >= 0.72
        for loop_idx in poly.loop_indices:
            v_co = verts[mesh.loops[loop_idx].vertex_index].co
            gx, gy, gz = cr.blender_to_godot(v_co)
            v_b = min(max(gy / WALL_UV_HEIGHT, 0.0), 1.0)
            if is_side_cap:
                u_b = min(max((gz + 0.36) / 0.54, 0.0), 1.0)
            else:
                u_b = min(max((gx + 1.0) * 0.5, 0.0), 1.0)
            uv_data[loop_idx].uv = (u_b, v_b)
    mesh.update()


def build_bank(variant: str) -> dict[str, float | int | bool]:
    cr.reset_scene()
    bm = bmesh.new()

    nx = 20
    ny = len(BANK_PROFILE_Y)

    front_grid: list[list[bmesh.types.BMVert]] = []
    back_grid: list[list[bmesh.types.BMVert]] = []

    for ix in range(nx + 1):
        u = ix / float(nx)
        gx = -1.0 + 2.0 * u
        f_col: list[bmesh.types.BMVert] = []
        b_col: list[bmesh.types.BMVert] = []

        for iy in range(ny):
            gy = BANK_PROFILE_Y[iy]
            base_d = BANK_END_FRONT_D[iy]
            d_pil = _end_pilaster_offset(u, gy)
            d_var = _bank_interior_displacement(variant, u, gx, gy)
            d_cap = 0.238 if gy < 2.10 else 0.360
            front_d = min(max(base_d + d_pil + d_var, 0.04), d_cap)

            f_col.append(bm.verts.new(cr.godot_to_blender(gx, gy, -front_d)))
            b_col.append(bm.verts.new(cr.godot_to_blender(gx, gy, BANK_BACK_Z)))

        front_grid.append(f_col)
        back_grid.append(b_col)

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

    tex_name, tex_dir = _resolve_stone_texture()
    mat_wall = cr.create_pbr_material(
        name="Mat_Cistern_Wall",
        texture_filename=tex_name,
        texture_dir=tex_dir,
        fallback_color=(0.24, 0.32, 0.38, 1.0),
        tint_color=None,
        tint_factor=0.0,
        roughness=0.88,
        specular=0.22,
    )

    obj = cr.finalize_bmesh_object(variant, bm, mat_wall, uv_mode="box", uv_scale=0.5, smooth=False)
    _apply_bank_architectural_uvs(obj)
    return cr.export_glb([obj], cr.DUNGEON_MODEL_DIR / f"{variant}.glb")


# ---------------------------------------------------------------------------
# 2. 외각 모서리 각진 석조 기둥 (corner_outer.glb, 2.55m + 상단 아치 코벨)
# ---------------------------------------------------------------------------

def _chamfered_square_ring(half_size: float, chamfer: float) -> list[tuple[float, float]]:
    h = half_size
    c = min(chamfer, h * 0.45)
    return [
        (h - c, -h),
        (h, -h + c),
        (h, h - c),
        (h - c, h),
        (-h + c, h),
        (-h, h - c),
        (-h, -h + c),
        (-h + c, -h),
    ]


def build_corner_outer() -> dict[str, float | int | bool]:
    cr.reset_scene()
    bm = bmesh.new()

    # 주춧돌 -> 각진 석주 몸통 -> 상단 아치 코벨 주두 (Y = -0.06..2.55m)
    levels: tuple[tuple[float, float, float], ...] = (
        (-0.06, 0.26, 0.045),
        (0.22, 0.26, 0.045),
        (0.28, 0.20, 0.035),
        (0.92, 0.20, 0.035),
        (1.56, 0.20, 0.035),
        (1.92, 0.20, 0.035),
        (2.00, 0.24, 0.042),
        (2.08, 0.26, 0.046),
        (2.22, 0.30, 0.052),
        (2.38, 0.34, 0.058),
        (2.55, 0.36, 0.060),
    )

    z_bias = 0.02
    rings: list[list[bmesh.types.BMVert]] = []
    for gy, half_sz, ch in levels:
        pts_2d = _chamfered_square_ring(half_sz, ch)
        ring = [bm.verts.new(cr.godot_to_blender(px, gy, pz + z_bias)) for px, pz in pts_2d]
        rings.append(ring)

    segs = len(rings[0])
    for li in range(len(rings) - 1):
        r0, r1 = rings[li], rings[li + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new((r0[s], r0[sn], r1[sn], r1[s]))

    bm.faces.new(tuple(reversed(rings[0])))
    bm.faces.new(tuple(rings[-1]))

    trim_tex, trim_dir = _resolve_trim_texture()
    mat = cr.create_pbr_material(
        name="Mat_Cistern_Trim",
        texture_filename=trim_tex,
        texture_dir=trim_dir,
        fallback_color=(0.44, 0.49, 0.51, 1.0),
        tint_color=None,
        tint_factor=0.0,
        roughness=0.72,
        specular=0.26,
    )
    obj = cr.finalize_bmesh_object("corner_outer", bm, mat, uv_mode="box", uv_scale=TRIM_UV_SCALE, smooth=False)
    return cr.export_glb([obj], cr.DUNGEON_MODEL_DIR / "corner_outer.glb")


# ---------------------------------------------------------------------------
# 3. 벽걸이 주철 브래킷 + 강화 호박색 발광 유리 랜턴 (prop_lantern_a.glb)
# ---------------------------------------------------------------------------

def build_prop_lantern_a() -> dict[str, float | int | bool]:
    cr.reset_scene()
    bm = bmesh.new()

    lantern_z = -0.13

    # 1. 주철 벽면 부착 백플레이트 (slot 0)
    _add_box_godot(bm, (-0.052, -0.02, 0.00), (0.052, 0.25, 0.06), material_index=0)

    # 2. 상단 수평 브래킷 암 + 대각선 지지 버팀대 (slot 0)
    _add_box_godot(bm, (-0.016, 0.20, lantern_z - 0.02), (0.016, 0.23, 0.02), material_index=0)
    cr.add_swept_tube(
        bm,
        [(0.0, 0.02, 0.01), (0.0, 0.11, -0.06), (0.0, 0.20, lantern_z + 0.01)],
        [0.013, 0.012, 0.012],
        radial_segments=6,
        material_index=0,
    )
    cr.add_swept_tube(
        bm,
        [(0.0, 0.205, lantern_z), (0.0, 0.17, lantern_z)],
        [0.010, 0.010],
        radial_segments=6,
        material_index=0,
    )

    # 3. 랜턴 상단 원뿔형 주철 지붕 캡 (slot 0)
    _add_revolved_profile(
        bm,
        (0.0, lantern_z),
        [
            (0.105, 0.085),
            (0.125, 0.082),
            (0.160, 0.038),
            (0.178, 0.016),
        ],
        segs=8,
        material_index=0,
    )

    # 4. 랜턴 하단 주철 받침대 + 장식 끝단 (slot 0)
    _add_revolved_profile(
        bm,
        (0.0, lantern_z),
        [
            (-0.120, 0.014),
            (-0.098, 0.048),
            (-0.084, 0.074),
            (-0.068, 0.066),
        ],
        segs=8,
        material_index=0,
    )

    # 5. 주철 세로 보호 살대 4개 (slot 0)
    for k in range(4):
        ang = (math.pi * 0.25) + k * (math.pi * 0.5)
        bx = math.cos(ang) * 0.068
        bz = lantern_z + math.sin(ang) * 0.068
        cr.add_swept_tube(
            bm,
            [(bx * 0.88, -0.075, lantern_z + math.sin(ang) * 0.060), (bx, 0.110, bz)],
            [0.008, 0.008],
            radial_segments=5,
            material_index=0,
        )

    # 6. 강화 호박색 발광 유리 본체 (slot 1 — SPEC-27: Emission #ff8c24, Strength 2.4)
    _add_revolved_profile(
        bm,
        (0.0, lantern_z),
        [
            (-0.070, 0.046),
            (-0.025, 0.056),
            (0.050, 0.060),
            (0.106, 0.054),
        ],
        segs=8,
        material_index=1,
    )

    mat_iron = cr.create_pbr_material(
        name="mat_lantern_iron",
        texture_filename=None,
        fallback_color=(0.14, 0.15, 0.18, 1.0),
        roughness=0.46,
        metallic=0.78,
        specular=0.40,
    )
    mat_amber_glass = cr.create_pbr_material(
        name="mat_lantern_amber_glass",
        texture_filename=None,
        fallback_color=(1.0, 0.62, 0.20, 1.0),
        roughness=0.20,
        metallic=0.0,
        specular=0.45,
        emission_color=(1.0, 0.549020, 0.141176, 1.0),  # #ff8c24
        emission_strength=2.4,
    )

    obj = cr.finalize_bmesh_object(
        "prop_lantern_a",
        bm,
        [mat_iron, mat_amber_glass],
        uv_mode="box",
        uv_scale=2.0,
        smooth=True,
    )
    return cr.export_glb([obj], cr.DUNGEON_MODEL_DIR / "prop_lantern_a.glb")


# ---------------------------------------------------------------------------
# 4. 석조 배럴 볼트 아치 리브 (vault_rib.glb) — SPEC-27 신규 모듈
#    - 폭 X: -1.00 ~ +1.00m (양쪽 벽 상단 코벨에 빈틈없이 맞물림)
#    - 하부 스프링잉 Y = 1.88m -> 중앙 내경 정점 Y = 2.34m (>= 2.30m) -> 천장 Y = 2.55m
#    - 두께 Z: -0.14 ~ +0.14m (쐐기석 베벨 + 중앙 쐐기돌 Keystone 실루엣 포함)
# ---------------------------------------------------------------------------

def _arch_intrados_y(gx: float) -> float:
    """(-1.0, 1.88) ~ (0.0, 2.34) ~ (+1.0, 1.88) 원호 아치 하단 높이 반환."""
    half_span = 1.0
    spring_y = 1.88
    crown_y = 2.34
    rise = crown_y - spring_y
    radius = (half_span * half_span + rise * rise) / (2.0 * rise)
    center_y = crown_y - radius
    clamped_x = max(min(gx, half_span), -half_span)
    return center_y + math.sqrt(max(radius * radius - clamped_x * clamped_x, 0.0))


def build_vault_rib() -> dict[str, float | int | bool]:
    cr.reset_scene()
    bm = bmesh.new()

    # 1. 스팬드럴 천장 접합부 (양쪽 모서리 ~ 천장 Y=2.55m, 두께 Z = ±0.095m)
    segs = 16
    top_y = 2.55
    spandrel_hz = 0.095

    sp_front_bot: list[bmesh.types.BMVert] = []
    sp_front_top: list[bmesh.types.BMVert] = []
    sp_back_bot: list[bmesh.types.BMVert] = []
    sp_back_top: list[bmesh.types.BMVert] = []

    for i in range(segs + 1):
        t = i / float(segs)
        gx = -1.0 + 2.0 * t
        iy = _arch_intrados_y(gx)
        sp_front_bot.append(bm.verts.new(cr.godot_to_blender(gx, iy, -spandrel_hz)))
        sp_front_top.append(bm.verts.new(cr.godot_to_blender(gx, top_y, -spandrel_hz)))
        sp_back_bot.append(bm.verts.new(cr.godot_to_blender(gx, iy, spandrel_hz)))
        sp_back_top.append(bm.verts.new(cr.godot_to_blender(gx, top_y, spandrel_hz)))

    for i in range(segs):
        # 정면(-Z) / 후면(+Z) / 상단(+Y) / 하단 아치 내경
        bm.faces.new((sp_front_bot[i], sp_front_bot[i + 1], sp_front_top[i + 1], sp_front_top[i]))
        bm.faces.new((sp_back_bot[i + 1], sp_back_bot[i], sp_back_top[i], sp_back_top[i + 1]))
        bm.faces.new((sp_front_top[i], sp_front_top[i + 1], sp_back_top[i + 1], sp_back_top[i]))
        bm.faces.new((sp_back_bot[i], sp_back_bot[i + 1], sp_front_bot[i + 1], sp_front_bot[i]))

    # 좌(-1.0) / 우(+1.0) 양 끝 캡
    bm.faces.new((sp_back_bot[0], sp_front_bot[0], sp_front_top[0], sp_back_top[0]))
    bm.faces.new((sp_front_bot[-1], sp_back_bot[-1], sp_back_top[-1], sp_front_top[-1]))

    # 2. 아치 내경을 따라 돌출한 쐐기석(Voussoir) 분할 리브 블록 11개 (두께 Z = ±0.135m)
    voussoir_count = 11
    rib_depth = 0.145
    rib_hz = 0.135
    gap_frac = 0.04

    for k in range(voussoir_count):
        if k == voussoir_count // 2:
            # 중앙은 별도 쐐기돌(Keystone)로 처리
            continue
        t0 = (k + gap_frac) / float(voussoir_count)
        t1 = (k + 1.0 - gap_frac) / float(voussoir_count)
        x0 = -1.0 + 2.0 * t0
        x1 = -1.0 + 2.0 * t1
        y0_in = _arch_intrados_y(x0)
        y1_in = _arch_intrados_y(x1)
        y0_out = min(y0_in + rib_depth, top_y)
        y1_out = min(y1_in + rib_depth, top_y)
        # 미세 교대 요철로 석조 쐐기석 리듬 강화
        hz = rib_hz + (0.008 if (k % 2 == 0) else 0.0)

        v_f0i = bm.verts.new(cr.godot_to_blender(x0, y0_in, -hz))
        v_f1i = bm.verts.new(cr.godot_to_blender(x1, y1_in, -hz))
        v_f1o = bm.verts.new(cr.godot_to_blender(x1, y1_out, -hz))
        v_f0o = bm.verts.new(cr.godot_to_blender(x0, y0_out, -hz))
        v_b0i = bm.verts.new(cr.godot_to_blender(x0, y0_in, hz))
        v_b1i = bm.verts.new(cr.godot_to_blender(x1, y1_in, hz))
        v_b1o = bm.verts.new(cr.godot_to_blender(x1, y1_out, hz))
        v_b0o = bm.verts.new(cr.godot_to_blender(x0, y0_out, hz))

        for quad in (
            (v_f0i, v_f1i, v_f1o, v_f0o),  # front
            (v_b1i, v_b0i, v_b0o, v_b1o),  # back
            (v_f0o, v_f1o, v_b1o, v_b0o),  # top
            (v_b0i, v_b1i, v_f1i, v_f0i),  # bottom
            (v_b0i, v_f0i, v_f0o, v_b0o),  # left
            (v_f1i, v_b1i, v_b1o, v_f1o),  # right
        ):
            bm.faces.new(quad)

    # 3. 중앙 쐐기돌(Keystone) — 사다리꼴 실루엣, 하단 Y = 2.31m >= 2.30m, Z = ±0.145m
    ks_hz = 0.145
    ks_bot_y = 2.31
    ks_top_y = top_y
    ks_bot_hx = 0.095
    ks_top_hx = 0.135

    kf_bl = bm.verts.new(cr.godot_to_blender(-ks_bot_hx, ks_bot_y, -ks_hz))
    kf_br = bm.verts.new(cr.godot_to_blender(ks_bot_hx, ks_bot_y, -ks_hz))
    kf_tr = bm.verts.new(cr.godot_to_blender(ks_top_hx, ks_top_y, -ks_hz))
    kf_tl = bm.verts.new(cr.godot_to_blender(-ks_top_hx, ks_top_y, -ks_hz))
    kb_bl = bm.verts.new(cr.godot_to_blender(-ks_bot_hx, ks_bot_y, ks_hz))
    kb_br = bm.verts.new(cr.godot_to_blender(ks_bot_hx, ks_bot_y, ks_hz))
    kb_tr = bm.verts.new(cr.godot_to_blender(ks_top_hx, ks_top_y, ks_hz))
    kb_tl = bm.verts.new(cr.godot_to_blender(-ks_top_hx, ks_top_y, ks_hz))

    for quad in (
        (kf_bl, kf_br, kf_tr, kf_tl),
        (kb_br, kb_bl, kb_tl, kb_tr),
        (kf_tl, kf_tr, kb_tr, kb_tl),
        (kb_bl, kb_br, kf_br, kf_bl),
        (kb_bl, kf_bl, kf_tl, kb_tl),
        (kf_br, kb_br, kb_tr, kf_tr),
    ):
        bm.faces.new(quad)

    trim_tex, trim_dir = _resolve_trim_texture()
    mat = cr.create_pbr_material(
        name="Mat_Cistern_Trim",
        texture_filename=trim_tex,
        texture_dir=trim_dir,
        fallback_color=(0.44, 0.49, 0.51, 1.0),
        tint_color=None,
        tint_factor=0.0,
        roughness=0.72,
        specular=0.26,
    )
    obj = cr.finalize_bmesh_object("vault_rib", bm, mat, uv_mode="box", uv_scale=TRIM_UV_SCALE, smooth=False)
    return cr.export_glb([obj], cr.DUNGEON_MODEL_DIR / "vault_rib.glb")


def main() -> None:
    cr.ensure_background_mode()
    print("=== SPEC-26/27/28 Dungeon Cistern 6-Module Blender 5.3 Builder ===")
    print(f"Texture Dir : {cr.DUNGEON_TEX_DIR} (PBR: {DUNGEON_PBR_DIR})")
    print(f"Output Dir  : {cr.DUNGEON_MODEL_DIR}")

    builders = [
        ("bank_a.glb", lambda: build_bank("bank_a")),
        ("bank_b.glb", lambda: build_bank("bank_b")),
        ("bank_c.glb", lambda: build_bank("bank_c")),
        ("corner_outer.glb", build_corner_outer),
        ("prop_lantern_a.glb", build_prop_lantern_a),
        ("vault_rib.glb", build_vault_rib),
    ]

    for filename, fn in builders:
        m = fn()
        print(
            f"[BUILT] {filename:18s} | tris={m['tri_count']:4d} | "
            f"size=({m['size_x']:.4f}, {m['size_y']:.4f}, {m['size_z']:.4f}) | "
            f"min_y={m['min_y']:+.4f} | Y<2.10: max_d={m['max_d_low']:.4f} max_x={m['max_x_low']:.4f} | "
            f"bad_branch={m['bad_branch_count']} | uv={m['has_uv']} mat={m['has_material']}"
        )

    print("OK: Generated all 6 dungeon cistern 3D modules cleanly.")


if __name__ == "__main__":
    main()
