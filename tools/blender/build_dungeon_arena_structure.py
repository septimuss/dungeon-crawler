"""BIOME_02 · Arena_GPT (dungeon_arena) 전용 6종 3D 구조 모듈 생성기 (Blender 5.3 CLI 전용).

실행:
    "D:\\Blender Foundation\\Blender 5.3\\blender.exe" --background --factory-startup --python-exit-code 1 --python tools/blender/build_dungeon_arena_structure.py
    (기존 .glb가 이미 존재할 경우 덮어쓰지 않고 중단하며, -- --overwrite 인자 명시 시에만 재생성한다.)

산출물 (res://assets/models/dungeon_arena/):
    - bank_a.glb       (표준 석조 회랑 벽 2.000 x -0.04..2.56m, 최대 돌출 0.12m, ArenaWallRock)
    - bank_b.glb       (마모 석재 변형 벽 2.000 x -0.04..2.56m, 최대 돌출 0.16m, ArenaWallRock)
    - bank_c.glb       (깊은 요철 석조 변형 벽 2.000 x -0.04..2.56m, 최대 돌출 0.20m, ArenaWallRock)
    - bank_grate.glb   (감방 철창 벽 2.000 x -0.04..2.56m, 1.48x1.78m 홈 + 단철 봉 9개 + 가로 띠 2개, 최대 돌출 <=0.22m,
                        ArenaWallRock / ArenaTrim / ArenaForgedIron / ArenaCavity)
    - corner_outer.glb (외곽 절석 코너 기둥 -0.04..2.56m, 경계 0.18m 이내, ArenaTrim)
    - vault_rib.glb    (배럴 볼트 석조 리브 폭 2.000m, y=1.90..2.56m, 두께 0.09m, ArenaTrim)
"""

from __future__ import annotations

import math
import sys
from pathlib import Path
from typing import Callable

import bmesh
import bpy

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

import common_rules as cr  # noqa: E402

ARENA_PBR_DIR: Path = cr.PROJECT_ROOT / "assets" / "textures" / "dungeon_arena" / "pbr_2k"
ARENA_MODEL_DIR: Path = cr.PROJECT_ROOT / "assets" / "models" / "dungeon_arena"

WALL_MIN_Y: float = -0.04
WALL_MAX_Y: float = 2.56
ARCH_SPRING_Y: float = 1.90
ARCH_RISE_Y: float = WALL_MAX_Y - ARCH_SPRING_Y  # 0.66m
HALF_TEXEL_2K: float = 0.5 / 2048.0

TRIM_UV_SCALE: float = 1.0 / 1.5  # 1.5m per UV repeat
IRON_UV_SCALE: float = 1.0 / 0.8  # 0.8m per UV repeat
BANK_BACK_Z: float = 0.22

BANK_PROFILE_Y: tuple[float, ...] = (
    -0.04,
    0.00,
    0.12,
    0.20,
    0.26,
    0.44,
    0.64,
    0.86,
    1.08,
    1.30,
    1.52,
    1.72,
    1.90,
    2.04,
    2.20,
    2.38,
    2.56,
)

# 양 끝(u = 0, u = 1) 단면은 bank_a/b/c 및 bank_grate 모두 100% 동일하게 일치시킨다.
BANK_END_FRONT_D: tuple[float, ...] = (
    0.10,
    0.10,
    0.10,
    0.10,
    0.08,
    0.08,
    0.08,
    0.08,
    0.08,
    0.08,
    0.08,
    0.08,
    0.08,
    0.08,
    0.08,
    0.08,
    0.08,
)


def _parse_overwrite_flag() -> bool:
    argv = sys.argv
    user_args = argv[argv.index("--") + 1 :] if "--" in argv else argv[1:]
    return "--overwrite" in user_args or "--overwrite" in argv


def _clamp(val: float, lo: float, hi: float) -> float:
    return min(max(val, lo), hi)


def _make_wall_rock_material() -> bpy.types.Material:
    tex = "rock_diff.jpg" if (ARENA_PBR_DIR / "rock_diff.jpg").is_file() else None
    return cr.create_pbr_material(
        name="ArenaWallRock",
        texture_filename=tex,
        texture_dir=ARENA_PBR_DIR,
        fallback_color=(0.52, 0.47, 0.43, 1.0),
        tint_color=None,
        tint_factor=0.0,
        roughness=0.86,
        metallic=0.0,
        specular=0.22,
    )


def _make_trim_material() -> bpy.types.Material:
    tex = "trim_diff.jpg" if (ARENA_PBR_DIR / "trim_diff.jpg").is_file() else None
    return cr.create_pbr_material(
        name="ArenaTrim",
        texture_filename=tex,
        texture_dir=ARENA_PBR_DIR,
        fallback_color=(0.61, 0.55, 0.48, 1.0),
        tint_color=None,
        tint_factor=0.0,
        roughness=0.78,
        metallic=0.0,
        specular=0.24,
    )


def _make_forged_iron_material() -> bpy.types.Material:
    tex = "forged_iron_diff.jpg" if (ARENA_PBR_DIR / "forged_iron_diff.jpg").is_file() else None
    return cr.create_pbr_material(
        name="ArenaForgedIron",
        texture_filename=tex,
        texture_dir=ARENA_PBR_DIR,
        fallback_color=(0.27, 0.26, 0.27, 1.0),
        tint_color=None,
        tint_factor=0.0,
        roughness=0.45,
        metallic=0.64,
        specular=0.48,
    )


def _make_cavity_material() -> bpy.types.Material:
    return cr.create_pbr_material(
        name="ArenaCavity",
        texture_filename=None,
        fallback_color=(0.035, 0.035, 0.045, 1.0),
        tint_color=None,
        tint_factor=0.0,
        roughness=0.95,
        metallic=0.0,
        specular=0.08,
    )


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


def _add_vertical_cylinder_godot(
    bm: bmesh.types.BMesh,
    cx: float,
    cz: float,
    y0: float,
    y1: float,
    radius: float,
    segs: int = 8,
    material_index: int = 0,
) -> None:
    bot_ring: list[bmesh.types.BMVert] = []
    top_ring: list[bmesh.types.BMVert] = []
    for s in range(segs):
        ang = (2.0 * math.pi * s) / float(segs)
        px = cx + math.cos(ang) * radius
        pz = cz + math.sin(ang) * radius
        bot_ring.append(bm.verts.new(cr.godot_to_blender(px, y0, pz)))
        top_ring.append(bm.verts.new(cr.godot_to_blender(px, y1, pz)))

    for s in range(segs):
        sn = (s + 1) % segs
        f = bm.faces.new((bot_ring[s], bot_ring[sn], top_ring[sn], top_ring[s]))
        f.material_index = material_index

    f_bot = bm.faces.new(tuple(reversed(bot_ring)))
    f_bot.material_index = material_index
    f_top = bm.faces.new(tuple(top_ring))
    f_top.material_index = material_index


def _apply_surface_architectural_uvs(
    obj: bpy.types.Object,
    rock_mat_indices: set[int],
    trim_mat_indices: set[int] | None = None,
    iron_mat_indices: set[int] | None = None,
) -> None:
    """서피스 슬롯별 규격 UV 기록.
    - ArenaWallRock: U ∈ [0, 1], Godot V = 0(상단 y=2.56m) -> 1(바닥 y<=0m),
      반 텍셀 클램프 [0.5/2048, 1 - 0.5/2048] 적용 (glTF export 시 v_godot = 1 - v_blender).
    - ArenaTrim: 1.5m 단위 박스 UV (TRIM_UV_SCALE).
    - ArenaForgedIron: 0.8m 단위 박스 UV (IRON_UV_SCALE).
    """
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_data = mesh.uv_layers.active.data
    verts = mesh.vertices
    trim_set = trim_mat_indices or set()
    iron_set = iron_mat_indices or set()

    for poly in mesh.polygons:
        m_idx = poly.material_index
        nx, ny, nz = cr.blender_to_godot(poly.normal)
        ax, ay, az = abs(nx), abs(ny), abs(nz)

        if m_idx in rock_mat_indices:
            is_side_cap = ax >= 0.72
            for loop_idx in poly.loop_indices:
                v_co = verts[mesh.loops[loop_idx].vertex_index].co
                gx, gy, gz = cr.blender_to_godot(v_co)
                # Blender V=1 -> Godot V=0 (top), Blender V=0 -> Godot V=1 (bottom/underground)
                v_b = _clamp(gy / WALL_MAX_Y, HALF_TEXEL_2K, 1.0 - HALF_TEXEL_2K)
                if is_side_cap:
                    u_b = _clamp((gz + 0.24) / 0.50, HALF_TEXEL_2K, 1.0 - HALF_TEXEL_2K)
                else:
                    u_b = _clamp((gx + 1.0) * 0.5, 0.0, 1.0)
                uv_data[loop_idx].uv = (u_b, v_b)
        elif m_idx in trim_set or m_idx in iron_set:
            scale = IRON_UV_SCALE if m_idx in iron_set else TRIM_UV_SCALE
            for loop_idx in poly.loop_indices:
                v_co = verts[mesh.loops[loop_idx].vertex_index].co
                gx, gy, gz = cr.blender_to_godot(v_co)
                if az >= ax and az >= ay:
                    u_b, v_b = (gx + 1.0) * scale, gy * scale
                elif ax >= ay and ax >= az:
                    u_b, v_b = (gz + 1.0) * scale, gy * scale
                else:
                    u_b, v_b = (gx + 1.0) * scale, (gz + 1.0) * scale
                uv_data[loop_idx].uv = (u_b, v_b)
        else:
            # ArenaCavity 등 기타 서피스: 단순 박스 UV
            for loop_idx in poly.loop_indices:
                v_co = verts[mesh.loops[loop_idx].vertex_index].co
                gx, gy, gz = cr.blender_to_godot(v_co)
                uv_data[loop_idx].uv = ((gx + 1.0) * 0.5, _clamp(gy / WALL_MAX_Y, 0.0, 1.0))

    mesh.update()


# ---------------------------------------------------------------------------
# 1. 석조 회랑 벽체 3변형 (bank_a / bank_b / bank_c)
#    - 폭 2.000m, y = -0.04 .. 2.56m
#    - 최대 복도 돌출(-v.z): bank_a = 0.12m, bank_b = 0.16m, bank_c = 0.20m
#    - 양 끝 단면(x = ±1.0m) 100% 일치, 모서리 마모·굴곡만 차별화, 고유 장식 금지
# ---------------------------------------------------------------------------

def _bank_interior_displacement(variant: str, u: float, gy: float) -> float:
    """u=0 및 u=1에서 반드시 0.0을 보장하는 중앙부 석재 마모·굴곡 변위 반환."""
    env = math.sin(math.pi * u) ** 1.35
    if env <= 1e-9:
        return 0.0
    # 상단 볼트 접합 영역(y >= 2.04m)에서는 변위를 0으로 수렴시켜 배럴 볼트와 깔끔히 접합
    if gy <= -0.039 or gy >= 2.04:
        return 0.0
    top_fade = 1.0 if gy <= 1.72 else max(0.0, (2.04 - gy) / 0.32)

    if variant == "bank_a":
        # 최대 돌출 0.12m: 미세한 하단 석재 턱 마모 + 완만한 층리 굴곡
        if gy <= 0.22:
            return 0.020 * (0.75 + 0.25 * math.cos(math.pi * 2.0 * u)) * env
        course = 0.55 + 0.45 * math.sin((gy - 0.26) * (math.pi * 4.0 / 1.64))
        return 0.024 * course * env * top_fade

    if variant == "bank_b":
        # 최대 돌출 0.16m: 마모된 석재 블록 요철 리듬 + 두터운 하부 받침
        if gy <= 0.24:
            return 0.060 * (0.80 + 0.20 * math.cos(math.pi * 3.0 * u)) * env
        row_idx = int(max(gy - 0.26, 0.0) / 0.34)
        phase = 0.5 if (row_idx % 2 == 1) else 0.0
        block = 0.60 + 0.40 * math.sin(math.pi * (2.5 * u + phase))
        vertical_wave = 0.65 + 0.35 * math.sin((gy - 0.26) * (math.pi * 5.0 / 1.64))
        return 0.062 * block * vertical_wave * env * top_fade

    # bank_c: 최대 돌출 0.20m — 가장 깊은 풍화 석재 턱 + 완만한 아치형 중앙 석조 굴곡
    if gy <= 0.28:
        return 0.100 * (0.82 + 0.18 * math.cos(math.pi * 2.0 * u)) * env
    if gy <= 0.68:
        ledge = math.sin(math.pi * ((gy - 0.24) / 0.44))
        return (0.045 + 0.065 * ledge) * env
    row_idx = int(max(gy - 0.68, 0.0) / 0.32)
    phase = 0.5 if (row_idx % 2 == 1) else 0.0
    block = 0.58 + 0.42 * math.sin(math.pi * (3.0 * u + phase))
    return 0.072 * block * env * top_fade


def _bank_max_protrusion(variant: str) -> float:
    if variant == "bank_a":
        return 0.120
    if variant == "bank_b":
        return 0.160
    return 0.200


def build_bank(variant: str) -> dict[str, float | int | bool]:
    cr.reset_scene()
    bm = bmesh.new()

    nx = 20
    ny = len(BANK_PROFILE_Y)
    max_d = _bank_max_protrusion(variant)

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
            d_var = _bank_interior_displacement(variant, u, gy)
            front_d = _clamp(base_d + d_var, 0.04, max_d)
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

    mat_wall = _make_wall_rock_material()
    obj = cr.finalize_bmesh_object(variant, bm, mat_wall, uv_mode="box", uv_scale=0.5, smooth=False)
    _apply_surface_architectural_uvs(obj, rock_mat_indices={0})
    return cr.export_glb([obj], ARENA_MODEL_DIR / f"{variant}.glb")


# ---------------------------------------------------------------------------
# 2. 감방 철창 벽체 (bank_grate.glb)
#    - 폭 2.000m, y = -0.04 .. 2.56m, 최대 돌출 <= 0.22m
#    - 1.48m x 1.78m(x ∈ [-0.74, +0.74], y ∈ [0.12, 1.90]) 감방 홈
#    - 지름 0.045m 세로 단철 봉 9개 + 가로 단철 띠 2개 + 어두운 감방 내부 깊이
#    - 슬롯: 0=ArenaWallRock, 1=ArenaTrim, 2=ArenaForgedIron, 3=ArenaCavity
# ---------------------------------------------------------------------------

def _add_profiled_pier(
    bm: bmesh.types.BMesh,
    x0: float,
    x1: float,
    material_index: int = 0,
) -> None:
    """bank_a/b/c 양 끝 단면과 정확히 일치하는 수직 석조 벽 기둥 생성."""
    ny = len(BANK_PROFILE_Y)
    fl: list[bmesh.types.BMVert] = []
    fr: list[bmesh.types.BMVert] = []
    bl: list[bmesh.types.BMVert] = []
    br: list[bmesh.types.BMVert] = []

    for iy in range(ny):
        gy = BANK_PROFILE_Y[iy]
        d = BANK_END_FRONT_D[iy]
        fl.append(bm.verts.new(cr.godot_to_blender(x0, gy, -d)))
        fr.append(bm.verts.new(cr.godot_to_blender(x1, gy, -d)))
        bl.append(bm.verts.new(cr.godot_to_blender(x0, gy, BANK_BACK_Z)))
        br.append(bm.verts.new(cr.godot_to_blender(x1, gy, BANK_BACK_Z)))

    for iy in range(ny - 1):
        for quad in (
            (fl[iy], fr[iy], fr[iy + 1], fl[iy + 1]),  # front (-Z)
            (br[iy], bl[iy], bl[iy + 1], br[iy + 1]),  # back (+Z)
            (bl[iy], fl[iy], fl[iy + 1], bl[iy + 1]),  # left (-X)
            (fr[iy], br[iy], br[iy + 1], fr[iy + 1]),  # right (+X)
        ):
            f = bm.faces.new(quad)
            f.material_index = material_index

    f_top = bm.faces.new((fl[-1], fr[-1], br[-1], bl[-1]))
    f_top.material_index = material_index
    f_bot = bm.faces.new((bl[0], br[0], fr[0], fl[0]))
    f_bot.material_index = material_index


def build_bank_grate() -> dict[str, float | int | bool]:
    cr.reset_scene()
    bm = bmesh.new()

    recess_half_w = 0.74  # 총 폭 1.48m
    recess_y0 = 0.12
    recess_y1 = 1.90  # 총 높이 1.78m (아치 스프링잉 1.90m에 정확히 정렬)
    cavity_front_z = 0.18

    # Slot 0: ArenaWallRock — 양 끝 단면이 bank_a/b/c와 100% 일치하는 외곽 석조 벽체
    _add_profiled_pier(bm, -1.00, -recess_half_w, material_index=0)
    _add_profiled_pier(bm, recess_half_w, 1.00, material_index=0)
    # 하단 벽체(-0.04..0.12m) & 상단 스팬드럴(1.90..2.56m)
    _add_box_godot(bm, (-recess_half_w, WALL_MIN_Y, -0.10), (recess_half_w, recess_y0, BANK_BACK_Z), material_index=0)
    _add_box_godot(bm, (-recess_half_w, recess_y1, -0.08), (recess_half_w, WALL_MAX_Y, BANK_BACK_Z), material_index=0)

    # Slot 1: ArenaTrim — 1.48 x 1.78m 감방 홈 절석 프레임 및 내벽 리빌 (최대 돌출 0.215m <= 0.22m)
    # 좌/우 문설주(Jamb)
    _add_box_godot(bm, (-0.82, recess_y0, -0.165), (-recess_half_w, recess_y1, cavity_front_z), material_index=1)
    _add_box_godot(bm, (recess_half_w, recess_y0, -0.165), (0.82, recess_y1, cavity_front_z), material_index=1)
    # 하단 문지방(Sill) — 돌출 0.215m
    _add_box_godot(bm, (-0.84, 0.04, -0.215), (0.84, recess_y0, cavity_front_z), material_index=1)
    # 상단 인방(Lintel) — 돌출 0.205m, y = 1.90..2.00m
    _add_box_godot(bm, (-0.84, recess_y1, -0.205), (0.84, 2.00, cavity_front_z), material_index=1)

    # Slot 3: ArenaCavity — 철창 뒤쪽이 막힌 어두운 감방 내부 깊이 벽 (cavity 키워드 원본 재질 보존)
    _add_box_godot(
        bm,
        (-recess_half_w - 0.005, recess_y0 - 0.005, cavity_front_z),
        (recess_half_w + 0.005, recess_y1 + 0.005, BANK_BACK_Z),
        material_index=3,
    )

    # Slot 2: ArenaForgedIron — 지름 0.045m(반지름 0.0225m) 세로 단철 봉 9개 + 가로 단철 띠 2개
    bar_radius = 0.0225  # diameter = 0.045m
    bar_z = -0.050
    bar_count = 9
    bar_spacing = 0.15  # -0.60 .. +0.60 (9 bars symmetric inside 1.48m opening)
    bar_xs = [(-0.60 + k * bar_spacing) for k in range(bar_count)]

    for bx in bar_xs:
        _add_vertical_cylinder_godot(
            bm,
            cx=bx,
            cz=bar_z,
            y0=recess_y0 - 0.005,
            y1=recess_y1 + 0.005,
            radius=bar_radius,
            segs=8,
            material_index=2,
        )

    # 가로 단철 띠 2개 (1.78m 높이를 3등분: y = 0.68m, y = 1.34m)
    strap_ys = (0.68, 1.34)
    strap_half_h = 0.026
    strap_half_d = 0.030
    for sy in strap_ys:
        _add_box_godot(
            bm,
            (-recess_half_w - 0.005, sy - strap_half_h, bar_z - strap_half_d),
            (recess_half_w + 0.005, sy + strap_half_h, bar_z + strap_half_d),
            material_index=2,
        )
        # 각 봉 교차부 단철 리벳/칼라 볼륨
        for bx in bar_xs:
            _add_box_godot(
                bm,
                (bx - 0.028, sy - 0.032, bar_z - 0.035),
                (bx + 0.028, sy + 0.032, bar_z + 0.035),
                material_index=2,
            )

    mats = [
        _make_wall_rock_material(),
        _make_trim_material(),
        _make_forged_iron_material(),
        _make_cavity_material(),
    ]
    obj = cr.finalize_bmesh_object("bank_grate", bm, mats, uv_mode="box", uv_scale=0.5, smooth=False)
    _apply_surface_architectural_uvs(
        obj,
        rock_mat_indices={0},
        trim_mat_indices={1},
        iron_mat_indices={2},
    )
    return cr.export_glb([obj], ARENA_MODEL_DIR / "bank_grate.glb")


# ---------------------------------------------------------------------------
# 3. 외곽 절석 코너 기둥 (corner_outer.glb)
#    - 양쪽 벽 경계에서 0.18m 이내의 절석 외곽 모서리 기둥, y = -0.04 .. 2.56m
#    - 슬롯 0: ArenaTrim (무줄눈 절석, 1.5m 단위 UV)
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

    # 주춧돌 -> 각진 절석 몸통 -> 상단 아치 코벨 주두 (모든 단면 -v.z <= 0.175m <= 0.18m)
    levels: tuple[tuple[float, float, float], ...] = (
        (-0.04, 0.170, 0.028),
        (0.20, 0.170, 0.028),
        (0.26, 0.140, 0.022),
        (0.95, 0.140, 0.022),
        (1.65, 0.140, 0.022),
        (1.88, 0.140, 0.022),
        (1.94, 0.165, 0.026),
        (2.10, 0.172, 0.028),
        (2.34, 0.175, 0.030),
        (2.56, 0.175, 0.030),
    )

    z_bias = 0.015  # max(-v.z) = 0.175 - 0.015 = 0.160m <= 0.18m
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

    mat_trim = _make_trim_material()
    obj = cr.finalize_bmesh_object("corner_outer", bm, mat_trim, uv_mode="box", uv_scale=TRIM_UV_SCALE, smooth=False)
    _apply_surface_architectural_uvs(obj, rock_mat_indices=set(), trim_mat_indices={0})
    return cr.export_glb([obj], ARENA_MODEL_DIR / "corner_outer.glb")


# ---------------------------------------------------------------------------
# 4. 배럴 볼트 석조 아치 리브 (vault_rib.glb)
#    - 폭 2.000m (±0.02m), 지지점 y = 1.90m, 정점 y = 2.56m
#    - 두께 size.z = 0.090m (z ∈ [-0.045, +0.045])
#    - 아치 내측 곡선 y = 1.90 + 0.66 * sqrt(1 - x^2)에 빈틈없이 밀착
#    - 슬롯 0: ArenaTrim (무줄눈 절석, 1.5m 단위 UV)
# ---------------------------------------------------------------------------

def build_vault_rib() -> dict[str, float | int | bool]:
    cr.reset_scene()
    bm = bmesh.new()

    segs = 16
    rx_out = 1.000
    ry_out = ARCH_RISE_Y  # 0.66m -> crown = 2.56m
    rx_in = 0.915
    ry_in = 0.580  # crown inner = 2.48m (>= 2.30m headroom clearance)
    rib_hz = 0.045  # total size.z = 0.090m exact

    f_out: list[bmesh.types.BMVert] = []
    f_in: list[bmesh.types.BMVert] = []
    b_out: list[bmesh.types.BMVert] = []
    b_in: list[bmesh.types.BMVert] = []

    for i in range(segs + 1):
        theta = (math.pi * i) / float(segs)
        ct = math.cos(theta)
        st = math.sin(theta)
        xo = -rx_out * ct
        yo = ARCH_SPRING_Y + ry_out * st
        xi = -rx_in * ct
        yi = ARCH_SPRING_Y + ry_in * st

        f_out.append(bm.verts.new(cr.godot_to_blender(xo, yo, -rib_hz)))
        f_in.append(bm.verts.new(cr.godot_to_blender(xi, yi, -rib_hz)))
        b_out.append(bm.verts.new(cr.godot_to_blender(xo, yo, rib_hz)))
        b_in.append(bm.verts.new(cr.godot_to_blender(xi, yi, rib_hz)))

    for i in range(segs):
        # 정면(-Z), 후면(+Z), 외측 아치 상면, 내측 아치 하면
        bm.faces.new((f_in[i], f_in[i + 1], f_out[i + 1], f_out[i]))
        bm.faces.new((b_out[i], b_out[i + 1], b_in[i + 1], b_in[i]))
        bm.faces.new((f_out[i], f_out[i + 1], b_out[i + 1], b_out[i]))
        bm.faces.new((b_in[i], b_in[i + 1], f_in[i + 1], f_in[i]))

    # 좌(-1.0) / 우(+1.0) 스프링잉 지지면 캡 (y = 1.90m)
    bm.faces.new((b_out[0], f_out[0], f_in[0], b_in[0]))
    bm.faces.new((f_out[-1], b_out[-1], b_in[-1], f_in[-1]))

    mat_trim = _make_trim_material()
    obj = cr.finalize_bmesh_object("vault_rib", bm, mat_trim, uv_mode="box", uv_scale=TRIM_UV_SCALE, smooth=False)
    _apply_surface_architectural_uvs(obj, rock_mat_indices=set(), trim_mat_indices={0})
    return cr.export_glb([obj], ARENA_MODEL_DIR / "vault_rib.glb")


def main() -> None:
    cr.ensure_background_mode()
    overwrite = _parse_overwrite_flag()

    builders: list[tuple[str, Callable[[], dict[str, float | int | bool]]]] = [
        ("bank_a.glb", lambda: build_bank("bank_a")),
        ("bank_b.glb", lambda: build_bank("bank_b")),
        ("bank_c.glb", lambda: build_bank("bank_c")),
        ("bank_grate.glb", build_bank_grate),
        ("corner_outer.glb", build_corner_outer),
        ("vault_rib.glb", build_vault_rib),
    ]

    print("=== BIOME_02 · Arena_GPT (dungeon_arena) 6-Module Blender 5.3 Builder ===")
    print(f"PBR Texture Dir : {ARENA_PBR_DIR}")
    print(f"Output Dir      : {ARENA_MODEL_DIR}")

    existing = [name for name, _ in builders if (ARENA_MODEL_DIR / name).is_file()]
    if existing and not overwrite:
        print(
            "[PROTECTED] Existing GLB(s) detected; refusing to overwrite without --overwrite: "
            + ", ".join(existing)
        )
        return

    for filename, fn in builders:
        m = fn()
        print(
            f"[BUILT] {filename:18s} | tris={m['tri_count']:4d} | "
            f"size=({m['size_x']:.4f}, {m['size_y']:.4f}, {m['size_z']:.4f}) | "
            f"min_y={m['min_y']:+.4f} | Y<2.10: max_d={m['max_d_low']:.4f} max_x={m['max_x_low']:.4f} | "
            f"bad_branch={m['bad_branch_count']} | uv={m['has_uv']} mat={m['has_material']}"
        )

    print("OK: Generated all 6 dungeon_arena 3D structure modules cleanly.")


if __name__ == "__main__":
    main()
