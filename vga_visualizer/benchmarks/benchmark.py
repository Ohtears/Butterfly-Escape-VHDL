#!/usr/bin/env python3
"""Before/after benchmark for the VGA renderer.

  before : benchmarks/legacy_vga_visualizer.py (the original script; CPU only)
  after  : vga_visualizer.py on the CPU backend and on the CUDA backend,
           with the 2-way fill (old behaviour) and the 4-way fill (new default)

For every variant it measures, in-process, the parse / fill / save phases
(median of --repeat runs), and end-to-end wall time in a fresh process
(includes Python start-up, imports and CUDA initialisation). It also checks
that the outputs agree: legacy == after 2-way (CPU and CUDA), CPU 4-way ==
CUDA 4-way. Results go to RESULTS.md and benchmark.svg next to this file.

Usage (from vga_visualizer/):
  uv run benchmarks/benchmark.py path/to/vga_output.txt [--repeat 5] [--legacy-repeat 1]
"""

import argparse
import contextlib
import importlib.util
import io
import json
import os
import platform
import shutil
import statistics
import subprocess
import sys
import tempfile
import time

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
sys.path.insert(0, ROOT)
import vga_visualizer as vv  # noqa: E402

LEGACY_PATH = os.path.join(HERE, "legacy_vga_visualizer.py")


def load_legacy():
    spec = importlib.util.spec_from_file_location("legacy_vga_visualizer", LEGACY_PATH)
    assert spec is not None and spec.loader is not None
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


# --------------------------------------------------------------------------- #
# In-process phase timings
# --------------------------------------------------------------------------- #
def run_legacy(legacy, path, out_dir):
    """The original pipeline, timed phase by phase (same code, same order)."""
    os.makedirs(out_dir, exist_ok=True)
    t0 = time.perf_counter()
    with contextlib.redirect_stdout(io.StringIO()):
        frames = legacy.parse_vga_file(path)
    t1 = time.perf_counter()
    filled = {k: legacy.fill_missing_pixels(frames[k]) for k in sorted(frames)}
    t2 = time.perf_counter()
    for k, img in filled.items():
        Image.fromarray(img, "RGB").save(os.path.join(out_dir, f"frame_{k:05d}.png"))
    t3 = time.perf_counter()
    return {"frames": len(frames), "parse": t1 - t0, "fill": t2 - t1, "save": t3 - t2, "total": t3 - t0}


def run_new(backend, ways, path, out_dir):
    args = vv.build_parser().parse_args([path, "-o", out_dir, "--backend", backend, "--ways", str(ways)])
    be = vv.CudaBackend(ways) if backend == "cuda" else vv.CpuBackend(ways, args.jobs)
    return vv.render(be, args, verbose=False)


def median_stats(runs):
    return {k: statistics.median(r[k] for r in runs) for k in runs[0]}


# --------------------------------------------------------------------------- #
# End-to-end (fresh process) timings
# --------------------------------------------------------------------------- #
def e2e(cmd, cwd, env=None):
    t = time.perf_counter()
    subprocess.run(cmd, cwd=cwd, env=env, check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    return time.perf_counter() - t


def same_images(dir_a, dir_b):
    files = sorted(f for f in os.listdir(dir_a) if f.endswith(".png"))
    if files != sorted(f for f in os.listdir(dir_b) if f.endswith(".png")):
        return False
    return all(np.array_equal(np.asarray(Image.open(os.path.join(dir_a, f))),
                              np.asarray(Image.open(os.path.join(dir_b, f)))) for f in files)


# --------------------------------------------------------------------------- #
# Report
# --------------------------------------------------------------------------- #
def machine_info():
    cpu = platform.processor() or "unknown CPU"
    try:
        with open("/proc/cpuinfo") as f:
            for line in f:
                if line.startswith("model name"):
                    cpu = line.split(":", 1)[1].strip()
                    break
    except OSError:
        pass
    info = {"cpu": f"{cpu} ({os.cpu_count()} threads)", "python": platform.python_version(),
            "numpy": np.__version__, "gpu": "none", "cupy": "not installed"}
    try:
        import cupy as cp
        name = cp.cuda.runtime.getDeviceProperties(0)["name"]
        info["gpu"] = name.decode() if isinstance(name, bytes) else name
        info["cupy"] = cp.__version__
        info["cuda_runtime"] = ".".join(map(str, divmod(cp.cuda.runtime.runtimeGetVersion() // 10, 100)))
    except Exception:
        pass
    return info


def svg_chart(rows, path):
    """Horizontal bar chart of end-to-end totals (linear scale, labelled)."""
    W, left, bar_h, gap, top = 760, 230, 26, 12, 46
    maxv = max(v for _, v, _ in rows)
    H = top + len(rows) * (bar_h + gap) + 30
    plot_w = W - left - 110
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" '
             'font-family="Segoe UI, Helvetica, Arial, sans-serif">',
             f'<rect width="{W}" height="{H}" fill="#ffffff"/>',
             '<text x="16" y="28" font-size="16" font-weight="600" fill="#1f2328">'
             'Real testbench dump, total render time (in-process, median)</text>']
    for i, (label, v, color) in enumerate(rows):
        y = top + i * (bar_h + gap)
        w = max(2.0, plot_w * v / maxv)
        parts += [f'<text x="{left - 10}" y="{y + bar_h * 0.68}" font-size="13" text-anchor="end" fill="#1f2328">{label}</text>',
                  f'<rect x="{left}" y="{y}" width="{w:.1f}" height="{bar_h}" rx="4" fill="{color}"/>',
                  f'<text x="{left + w + 8:.1f}" y="{y + bar_h * 0.68}" font-size="13" fill="#1f2328">{v:.2f} s</text>']
    parts.append(f'<line x1="{left}" y1="{top - 6}" x2="{left}" y2="{H - 24}" stroke="#8c959f"/>')
    parts.append("</svg>")
    with open(path, "w") as f:
        f.write("\n".join(parts))


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("input")
    ap.add_argument("--repeat", type=int, default=5, help="runs per new-code variant (median)")
    ap.add_argument("--legacy-repeat", type=int, default=1, help="runs of the slow legacy script")
    ap.add_argument("--skip-legacy", action="store_true")
    args = ap.parse_args()
    path = os.path.abspath(args.input)

    info = machine_info()
    have_cuda = info["gpu"] != "none"
    tmp = tempfile.mkdtemp(prefix="vga_bench_")
    results, e2e_rows, checks = {}, {}, {}
    try:
        # ------------------------------------------------ in-process phases
        variants = [("after · CPU · 2-way", "cpu", 2), ("after · CPU · 4-way", "cpu", 4)]
        if have_cuda:
            vv.CudaBackend(4)  # compile / load kernels once (warm)
            variants += [("after · CUDA · 2-way", "cuda", 2), ("after · CUDA · 4-way", "cuda", 4)]
        if not args.skip_legacy:
            legacy = load_legacy()
            print("before (legacy) ...", flush=True)
            results["before · legacy (CPU only)"] = median_stats(
                [run_legacy(legacy, path, os.path.join(tmp, "legacy")) for _ in range(args.legacy_repeat)])
        for label, backend, ways in variants:
            print(f"{label} ...", flush=True)
            out = os.path.join(tmp, f"{backend}{ways}")
            run_new(backend, ways, path, out)  # warm-up (page cache, imports)
            results[label] = median_stats([run_new(backend, ways, path, out) for _ in range(args.repeat)])

        # ------------------------------------------------ correctness
        if not args.skip_legacy:
            checks["legacy == after CPU 2-way"] = same_images(os.path.join(tmp, "legacy"), os.path.join(tmp, "cpu2"))
            if have_cuda:
                checks["legacy == after CUDA 2-way"] = same_images(os.path.join(tmp, "legacy"), os.path.join(tmp, "cuda2"))
        if have_cuda:
            checks["CPU 4-way == CUDA 4-way"] = same_images(os.path.join(tmp, "cpu4"), os.path.join(tmp, "cuda4"))

        # ------------------------------------------------ end-to-end, fresh process
        print("end-to-end runs ...", flush=True)
        work = os.path.join(tmp, "e2e")
        os.makedirs(work)
        os.symlink(path, os.path.join(work, "vga_output.txt"))  # legacy reads ./vga_output.txt
        py = sys.executable
        new = os.path.join(ROOT, "vga_visualizer.py")
        if not args.skip_legacy:
            e2e_rows["before · legacy"] = statistics.median(
                e2e([py, LEGACY_PATH], work) for _ in range(args.legacy_repeat))
        e2e_rows["after · CPU · 4-way"] = statistics.median(
            e2e([py, new, "--backend", "cpu", "-o", "o_cpu"], work) for _ in range(args.repeat))
        if have_cuda:
            e2e_rows["after · CUDA · 4-way (kernel cache warm)"] = statistics.median(
                e2e([py, new, "--backend", "cuda", "-o", "o_cuda"], work) for _ in range(args.repeat))
            cold_env = dict(os.environ, CUPY_CACHE_DIR=os.path.join(tmp, "empty_kernel_cache"))
            e2e_rows["after · CUDA · 4-way (first run, compiles kernels)"] = e2e(
                [py, new, "--backend", "cuda", "-o", "o_cuda"], work, cold_env)
    finally:
        shutil.rmtree(tmp, ignore_errors=True)

    # ------------------------------------------------ report
    size_mb = os.path.getsize(path) / 1e6
    with open(path, "rb") as f:
        nlines = sum(chunk.count(b"\n") for chunk in iter(lambda: f.read(1 << 24), b""))
    nframes = next(iter(results.values()))["frames"]
    base = results.get("before · legacy (CPU only)", {}).get("total")

    md = ["# VGA renderer benchmark", "",
          f"Input: `{os.path.basename(path)}`, {size_mb:.1f} MB, {nlines:,} lines, {int(nframes)} frames  ",
          f"Machine: {info['cpu']} · GPU: {info['gpu']}  ",
          f"Software: Python {info['python']} · NumPy {info['numpy']} · CuPy {info['cupy']}"
          + (f" · CUDA runtime {info['cuda_runtime']}" if "cuda_runtime" in info else ""),
          f"Generated {time.strftime('%Y-%m-%d %H:%M')} by `benchmarks/benchmark.py` "
          f"(new code: median of {args.repeat} runs; legacy: {args.legacy_repeat} run(s))", "",
          "## Phase breakdown (in-process)", "",
          "| Variant | Parse | Fill | Save PNGs | **Total** | Speed-up |",
          "|---|---:|---:|---:|---:|---:|"]

    def fmt(t):
        return f"{t * 1000:.1f} ms" if t < 1 else f"{t:.2f} s"

    for label, r in results.items():
        sp = f"{base / r['total']:.0f}×" if base else "–"
        if base and label.startswith("before"):
            sp = "1×"
        md.append(f"| {label} | {fmt(r['parse'])} | {fmt(r['fill'])} | {fmt(r['save'])} | **{fmt(r['total'])}** | {sp} |")
    if not have_cuda:
        md.append("| after · CUDA | – | – | – | – | no GPU / CuPy |")
    md += ["", "The legacy script has no GPU path, so \"before\" is the CPU number for both backends.", "",
           "## End-to-end (fresh `python` process)", "",
           "Includes interpreter start-up, imports, the CPU worker pool and CUDA initialisation.", "",
           "| Run | Wall time |", "|---|---:|"]
    md += [f"| {k} | {fmt(v)} |" for k, v in e2e_rows.items()]
    md += ["", "## Output checks", ""]
    md += [f"- {'✅' if ok else '❌'} {k}" for k, ok in checks.items()]
    md += ["", "![benchmark](benchmark.svg)", ""]

    with open(os.path.join(HERE, "RESULTS.md"), "w") as f:
        f.write("\n".join(md))
    with open(os.path.join(HERE, "results.json"), "w") as f:
        json.dump({"input": {"mb": size_mb, "lines": nlines, "frames": nframes}, "machine": info,
                   "phases": results, "end_to_end": e2e_rows, "checks": checks}, f, indent=2)

    colors = {"before": "#cf222e", "CPU": "#0969da", "CUDA": "#1a7f37"}
    bars = [(label, r["total"], colors["before"] if label.startswith("before")
             else colors["CUDA"] if "CUDA" in label else colors["CPU"]) for label, r in results.items()]
    svg_chart(bars, os.path.join(HERE, "benchmark.svg"))
    print("\n".join(md))
    return 0 if all(checks.values()) else 1


if __name__ == "__main__":
    sys.exit(main())
