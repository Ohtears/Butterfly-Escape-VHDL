#!/usr/bin/env python3
"""Regenerate the README figures from a real testbench dump.

  uv run docs/make_figures.py ../sim/vga_output.txt

Writes into docs/img/:
  compare_frame_<N>.png  old script | new (CUDA, 4-way) | difference x255 (black = identical)
  fill_stages.png        raw samples | 2-way fill | 4-way fill, on the last (partial) frame
  column0_zoom.png       top-left corner zoomed: raw samples vs filled (column 0 is never logged)
and prints a pixel/file hash table for the identity check.
"""

import contextlib
import hashlib
import importlib.util
import io
import os
import shutil
import sys
import tempfile

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OUT = os.path.join(HERE, "img")
sys.path.insert(0, ROOT)
import vga_visualizer as vv  # noqa: E402


def legacy_frames(path):
    spec = importlib.util.spec_from_file_location("legacy", os.path.join(ROOT, "benchmarks", "legacy_vga_visualizer.py"))
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    with contextlib.redirect_stdout(io.StringIO()):
        frames = mod.parse_vga_file(path)
    return {k: mod.fill_missing_pixels(v) for k, v in frames.items()}


TEMP_DIRS = []


def new_frames(path, backend, ways, png_level=1):
    out = tempfile.mkdtemp(prefix=f"vga_{backend}{ways}_")
    TEMP_DIRS.append(out)
    args = vv.build_parser().parse_args([path, "-o", out, "--backend", backend, "--ways", str(ways),
                                         "--png-level", str(png_level)])
    be = vv.CudaBackend(ways) if backend == "cuda" else vv.CpuBackend(ways, args.jobs)
    vv.render(be, args, verbose=False)
    files = {int(f[6:11]): os.path.join(out, f) for f in os.listdir(out)}
    return {k: np.asarray(Image.open(p)) for k, p in files.items()}, files


def font(size):
    try:
        return ImageFont.load_default(size=size)
    except TypeError:  # Pillow < 10.1
        return ImageFont.load_default()


def panel_row(images, labels, scale=1.0, pad=12, label_h=34):
    ims = [Image.fromarray(a) for a in images]
    if scale != 1.0:
        ims = [im.resize((int(im.width * scale), int(im.height * scale)), Image.Resampling.NEAREST) for im in ims]
    w, h = ims[0].size
    canvas = Image.new("RGB", (len(ims) * (w + pad) + pad, h + label_h + pad), (246, 248, 250))
    draw = ImageDraw.Draw(canvas)
    for i, (im, label) in enumerate(zip(ims, labels)):
        x = pad + i * (w + pad)
        draw.text((x, 8), label, fill=(31, 35, 40), font=font(18))
        canvas.paste(im, (x, label_h))
        draw.rectangle([x - 1, label_h - 1, x + w, label_h + h], outline=(140, 149, 159))
    return canvas


def main():
    path = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else "vga_output.txt")
    os.makedirs(OUT, exist_ok=True)
    backend = "cuda"
    try:
        vv.CudaBackend(4)
    except Exception:
        backend = "cpu"

    old = legacy_frames(path)
    raw, _ = new_frames(path, backend, 0)
    two, _ = new_frames(path, backend, 2)
    four, _ = new_frames(path, backend, 4)
    _, two_l6_files = new_frames(path, backend, 2, png_level=6)
    keys = sorted(old)

    # 1) old vs new vs difference, first and a mid frame
    for k in sorted({keys[0], keys[len(keys) // 2]}):
        diff = (np.abs(old[k].astype(int) - four[k].astype(int)) * 255).clip(0, 255).astype(np.uint8)
        same = "identical" if not diff.any() else f"{int(diff.any(2).sum())} px differ"
        panel_row([old[k], four[k], diff],
                  [f"old script · frame {k}", f"new ({backend}, 4-way)", f"|old - new| x255 · {same}"],
                  scale=0.5).save(os.path.join(OUT, f"compare_frame_{k}.png"), optimize=True)

    # 2) fill stages on the last (partial) frame
    k = keys[-1]
    panel_row([raw[k], two[k], four[k]],
              [f"raw samples · frame {k} (cut off)", "2-way (old behaviour)", "4-way (default)"],
              scale=0.5).save(os.path.join(OUT, "fill_stages.png"), optimize=True)

    # 3) column 0 is never logged by the testbench: zoom on the top-left corner
    k = keys[0]
    crop = (slice(0, 24), slice(0, 48))
    panel_row([raw[k][crop], four[k][crop]], ["raw: column 0 missing", "filled by right->left scan"],
              scale=8, label_h=30).save(os.path.join(OUT, "column0_zoom.png"), optimize=True)

    # identity table
    px = lambda a: hashlib.sha256(np.ascontiguousarray(a).tobytes()).hexdigest()[:12]  # noqa: E731
    print("| Frame | old script (pixels) | new 2-way | new 4-way | old PNG file | new 2-way PNG file (`--png-level 6`) |")
    print("|---|---|---|---|---|---|")
    with tempfile.TemporaryDirectory() as tmp:
        for k in keys:
            p = os.path.join(tmp, "old.png")
            Image.fromarray(old[k], "RGB").save(p)  # exactly how the old script saves
            old_file = hashlib.sha256(open(p, "rb").read()).hexdigest()[:12]
            new_file = hashlib.sha256(open(two_l6_files[k], "rb").read()).hexdigest()[:12]
            mark = lambda a, b: f"`{a}`" + (" ✅" if a == b else " ≠")  # noqa: E731
            print(f"| {k} | `{px(old[k])}` | {mark(px(two[k]), px(old[k]))} | {mark(px(four[k]), px(old[k]))} "
                  f"| `{old_file}` | {mark(new_file, old_file)} |")


if __name__ == "__main__":
    try:
        main()
    finally:
        for d in TEMP_DIRS:
            shutil.rmtree(d, ignore_errors=True)
