"""SPEC-26 / SPEC-28 공용 2K PBR 맵 자동 생성 유틸리티 (Diffuse -> 2048^2 Diff + OpenGL +Y Normal + Roughness).

사용 예시:
    python tools/generate_pbr_maps.py --input tools/pbr_source/dungeon --output assets/textures/dungeon/pbr_2k
    python tools/generate_pbr_maps.py --input tools/pbr_source/dungeon --output assets/textures/dungeon/pbr_2k --fallback-dir assets/textures

규칙:
- 입력 폴더의 `<slot>_diff.{png|jpg|jpeg|webp}` 기본색 원화 1장(rock/floor/ceiling/trim/bark 등)으로부터
  동일 UV 좌표의 2048x2048 `<slot>_diff.jpg`, OpenGL `+Y` `<slot>_nor_gl.jpg`,
  단일 채널(회색조) `<slot>_rough.jpg` 3장을 결정론적으로 생성한다.
- `--fallback-dir`가 지정되고 입력 폴더에 `rock_diff` / `floor_diff`가 없으면
  폴백 폴더의 `wall.{png|jpg}` -> `rock`, `floor.{png|jpg}` -> `floor`로 자동 보완한다.
"""

from __future__ import annotations

import argparse
from pathlib import Path
import sys
import numpy as np
from PIL import Image

SUPPORTED_EXTS: tuple[str, ...] = (".png", ".jpg", ".jpeg", ".webp")

# 슬롯별 노멀 깊이감 및 거칠기 범위 프리셋
SLOT_PRESETS: dict[str, dict[str, float]] = {
    "rock": {
        "normal_strength": 5.2,
        "rough_min": 0.78,
        "rough_max": 0.94,
    },
    "wall": {
        "normal_strength": 5.2,
        "rough_min": 0.78,
        "rough_max": 0.94,
    },
    "floor": {
        "normal_strength": 3.2,
        "rough_min": 0.20,
        "rough_max": 0.45,
    },
    "ceiling": {
        "normal_strength": 1.8,
        "rough_min": 0.78,
        "rough_max": 0.94,
    },
    "trim": {
        "normal_strength": 1.4,
        "rough_min": 0.62,
        "rough_max": 0.82,
    },
    "bark": {
        "normal_strength": 6.0,
        "rough_min": 0.80,
        "rough_max": 0.96,
    },
    "wood": {
        "normal_strength": 3.2,
        "rough_min": 0.68,
        "rough_max": 0.88,
    },
    "metal": {
        "normal_strength": 3.6,
        "rough_min": 0.34,
        "rough_max": 0.62,
    },
    "terracotta": {
        "normal_strength": 2.6,
        "rough_min": 0.72,
        "rough_max": 0.90,
    },
}

DEFAULT_PRESET: dict[str, float] = {
    "normal_strength": 4.0,
    "rough_min": 0.60,
    "rough_max": 0.88,
}

FALLBACK_SLOT_STEMS: dict[str, tuple[str, ...]] = {
    "rock": ("rock_diff", "wall"),
    "floor": ("floor_diff", "floor"),
}


def _box_blur_wrap(arr: np.ndarray, radius: int, passes: int = 2) -> np.ndarray:
    """타일 이음새를 보존하는 주기 경계(wrap) 분리형 근사 가우시안 블러."""
    if radius <= 0:
        return arr
    out = arr.astype(np.float32, copy=True)
    kernel = 2 * radius + 1
    inv_k = np.float32(1.0 / float(kernel))

    for _ in range(passes):
        # 수평 패스 (wrap)
        padded = np.pad(out, ((0, 0), (radius, radius)), mode="wrap")
        csum = np.cumsum(padded, axis=1, dtype=np.float64)
        csum = np.pad(csum, ((0, 0), (1, 0)), mode="constant", constant_values=0.0)
        out = ((csum[:, kernel:] - csum[:, :-kernel]) * inv_k).astype(np.float32)

        # 수직 패스 (wrap)
        padded = np.pad(out, ((radius, radius), (0, 0)), mode="wrap")
        csum = np.cumsum(padded, axis=0, dtype=np.float64)
        csum = np.pad(csum, ((1, 0), (0, 0)), mode="constant", constant_values=0.0)
        out = ((csum[kernel:, :] - csum[:-kernel, :]) * inv_k).astype(np.float32)

    return out


def _sobel_wrap(height: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
    """주기 경계(wrap) Sobel 1차 미분 (dH/dx_right, dH/dy_down) 반환."""
    tl = np.roll(np.roll(height, 1, axis=0), 1, axis=1)
    tc = np.roll(height, 1, axis=0)
    tr = np.roll(np.roll(height, 1, axis=0), -1, axis=1)
    ml = np.roll(height, 1, axis=1)
    mr = np.roll(height, -1, axis=1)
    bl = np.roll(np.roll(height, -1, axis=0), 1, axis=1)
    bc = np.roll(height, -1, axis=0)
    br = np.roll(np.roll(height, -1, axis=0), -1, axis=1)

    dx = ((tr + 2.0 * mr + br) - (tl + 2.0 * ml + bl)) * np.float32(0.125)
    dy = ((bl + 2.0 * bc + br) - (tl + 2.0 * tc + tr)) * np.float32(0.125)
    return dx, dy


def _generate_normal_gl(luma: np.ndarray, strength: float) -> Image.Image:
    """멀티스케일 Sobel 기반 OpenGL (+Y up) 노멀맵 생성."""
    dx_fine, dy_fine = _sobel_wrap(luma)
    dx_med, dy_med = _sobel_wrap(_box_blur_wrap(luma, radius=2, passes=2))
    dx_broad, dy_broad = _sobel_wrap(_box_blur_wrap(luma, radius=6, passes=2))

    # 미세 붓결 + 중간 석재 테두리 + 큰 덩어리 기복 조합
    dx = dx_fine * np.float32(0.45) + dx_med * np.float32(0.35) + dx_broad * np.float32(0.20)
    dy = dy_fine * np.float32(0.45) + dy_med * np.float32(0.35) + dy_broad * np.float32(0.20)

    # OpenGL +Y: 이미지 y 증가는 -Y(아래)이므로 ny = +dH/dy_img * strength, nx = -dH/dx * strength
    s = np.float32(strength)
    nx = -dx * s
    ny = dy * s
    nz = np.ones_like(nx, dtype=np.float32)

    inv_len = np.float32(1.0) / np.sqrt(nx * nx + ny * ny + nz * nz + np.float32(1e-8))
    nx *= inv_len
    ny *= inv_len
    nz *= inv_len

    rgb = np.stack([nx, ny, nz], axis=-1)
    encoded = np.clip((rgb * np.float32(0.5) + np.float32(0.5)) * np.float32(255.0), 0.0, 255.0).astype(np.uint8)
    return Image.fromarray(encoded, mode="RGB")


def _generate_roughness(
    rgb_f: np.ndarray,
    luma: np.ndarray,
    rough_min: float,
    rough_max: float,
) -> Image.Image:
    """명도·채도·엣지 대비로 단일 채널 거칠기맵 생성 (어두운 틈·모서리일수록 거칠고 닳은 표면은 매끄럽게)."""
    dx, dy = _sobel_wrap(_box_blur_wrap(luma, radius=1, passes=1))
    edge = np.sqrt(dx * dx + dy * dy)
    edge_norm = np.clip(edge / (np.percentile(edge, 96.0) + np.float32(1e-5)), 0.0, 1.0)

    c_max = np.max(rgb_f, axis=-1)
    c_min = np.min(rgb_f, axis=-1)
    sat = (c_max - c_min) / (c_max + np.float32(1e-5))

    # 정규화 명도 (하위 5% ~ 상위 95% 스트레치)
    lo = float(np.percentile(luma, 5.0))
    hi = float(np.percentile(luma, 95.0))
    luma_norm = np.clip((luma - np.float32(lo)) / np.float32(max(hi - lo, 1e-4)), 0.0, 1.0)

    # 어두운 홈(1 - luma_norm) + 거친 엣지 + 이끼/오염 채도 성분 가중 합산
    rough_t = np.clip(
        (np.float32(1.0) - luma_norm) * np.float32(0.62)
        + edge_norm * np.float32(0.28)
        + sat * np.float32(0.10),
        0.0,
        1.0,
    )
    rough = np.float32(rough_min) + rough_t * np.float32(rough_max - rough_min)
    gray = np.clip(rough * np.float32(255.0), 0.0, 255.0).astype(np.uint8)
    return Image.fromarray(gray, mode="L")


def _find_sources(input_dir: Path, fallback_dir: Path | None) -> dict[str, Path]:
    sources: dict[str, Path] = {}

    if input_dir.is_dir():
        # 확장자 우선순위(.png > .jpg > .jpeg > .webp)
        for ext in SUPPORTED_EXTS:
            for path in sorted(input_dir.glob(f"*_diff{ext}")):
                stem = path.stem
                if not stem.lower().endswith("_diff"):
                    continue
                slot = stem[:-5].lower()
                if slot and slot not in sources:
                    sources[slot] = path

    if fallback_dir is not None and fallback_dir.is_dir():
        for slot, stems in FALLBACK_SLOT_STEMS.items():
            if slot in sources:
                continue
            for stem in stems:
                found: Path | None = None
                for ext in SUPPORTED_EXTS:
                    cand = fallback_dir / f"{stem}{ext}"
                    if cand.is_file():
                        found = cand
                        break
                if found is not None:
                    sources[slot] = found
                    break

    return sources


def generate_slot_maps(
    slot: str,
    source_path: Path,
    output_dir: Path,
    size: int = 2048,
    quality: int = 92,
) -> tuple[Path, Path, Path]:
    preset = SLOT_PRESETS.get(slot, DEFAULT_PRESET)
    output_dir.mkdir(parents=True, exist_ok=True)

    with Image.open(source_path) as raw_img:
        diff_img = raw_img.convert("RGB")
        if diff_img.size != (size, size):
            diff_img = diff_img.resize((size, size), Image.Resampling.LANCZOS)

    rgb_f = np.asarray(diff_img, dtype=np.float32) / np.float32(255.0)
    luma = (
        rgb_f[:, :, 0] * np.float32(0.2126)
        + rgb_f[:, :, 1] * np.float32(0.7152)
        + rgb_f[:, :, 2] * np.float32(0.0722)
    )

    nor_img = _generate_normal_gl(luma, preset["normal_strength"])
    rough_img = _generate_roughness(rgb_f, luma, preset["rough_min"], preset["rough_max"])

    diff_out = output_dir / f"{slot}_diff.jpg"
    nor_out = output_dir / f"{slot}_nor_gl.jpg"
    rough_out = output_dir / f"{slot}_rough.jpg"

    diff_img.save(diff_out, format="JPEG", quality=quality, subsampling=0)
    nor_img.save(nor_out, format="JPEG", quality=min(quality + 2, 95), subsampling=0)
    rough_img.save(rough_out, format="JPEG", quality=quality)

    return diff_out, nor_out, rough_out


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Generate 2048x2048 Diffuse, OpenGL +Y Normal, and Roughness PBR maps from *_diff source artwork."
    )
    parser.add_argument("--input", required=True, type=Path, help="Input directory containing <slot>_diff.{png|jpg}")
    parser.add_argument("--output", required=True, type=Path, help="Output directory for 2K PBR JPG maps")
    parser.add_argument(
        "--fallback-dir",
        type=Path,
        default=None,
        help="Optional fallback directory (e.g., assets/textures) used when rock_diff/floor_diff are absent in --input",
    )
    parser.add_argument("--size", type=int, default=2048, help="Output square texture size (default: 2048)")
    parser.add_argument("--quality", type=int, default=92, help="JPEG quality for diffuse/roughness (default: 92)")
    args = parser.parse_args()

    sources = _find_sources(args.input, args.fallback_dir)
    if not sources:
        print(
            f"[SKIP] No *_diff source images found in '{args.input}'"
            + (f" (fallback '{args.fallback_dir}')" if args.fallback_dir else ""),
            file=sys.stdout,
        )
        return 0

    print(f"=== SPEC-26 2K PBR Map Generator (size={args.size}x{args.size}) ===")
    print(f"Input  : {args.input}")
    if args.fallback_dir:
        print(f"Fallback: {args.fallback_dir}")
    print(f"Output : {args.output}")

    for slot in sorted(sources.keys()):
        src = sources[slot]
        d_out, n_out, r_out = generate_slot_maps(
            slot=slot,
            source_path=src,
            output_dir=args.output,
            size=args.size,
            quality=args.quality,
        )
        r_arr = np.asarray(Image.open(r_out), dtype=np.float32) / 255.0
        print(
            f"[OK] {slot:6s} <- {src.name} | "
            f"diff={d_out.stat().st_size:,}B nor_gl={n_out.stat().st_size:,}B "
            f"rough={r_out.stat().st_size:,}B (rough range {r_arr.min():.2f}..{r_arr.max():.2f})"
        )

    print(f"OK: Generated {len(sources) * 3} 2K PBR map(s) under {args.output}.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
