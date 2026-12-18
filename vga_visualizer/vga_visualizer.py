#!/usr/bin/env python3
"""Render the VGA testbench pixel dump (vga_output.txt) to PNG frames.

The testbench (tb/integration/vga_output_tb.vhd) logs only non-black pixels, so
each frame comes out sparse and the gaps have to be filled. That fill is done
with a 4-way nearest-colour scan:

  * left->right and right->left along every row: each gap takes the nearest
    coloured pixel on its left, or on its right for a leading gap. This matches
    the original per-pixel forward/backward loop exactly.
  * top->bottom and bottom->top (only with --ways 4): a row with no colour at
    all is copied from the nearest coloured row above, else below.

Backends:
  cuda  custom CUDA kernels (vga_kernels.cu), compiled at runtime by NVRTC via
        CuPy: the text is parsed, scattered and filled on the GPU.
        Needs the optional dependency: `uv sync --extra cuda`.
  cpu   NumPy: chunks parsed in parallel processes, fill with vectorised
        prefix-max / suffix-min accumulate scans.
  auto  cuda if it can be used, otherwise cpu (default).

Usage:
  uv run vga_visualizer.py [vga_output.txt] [-o rendered_frames]
                           [--backend auto|cuda|cpu] [--ways 4|2|0]
"""

import argparse
import os
import re
import sys
import time
from collections import deque
from concurrent.futures import ProcessPoolExecutor, ThreadPoolExecutor
from itertools import islice

import numpy as np
from PIL import Image

HEIGHT, WIDTH = 480, 640
COLOR_SCALE = 17  # 4-bit VGA channel (0..15) -> 8-bit (0..255)
KERNEL_FILE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "vga_kernels.cu")

# Same pattern as the original script's per-line re.search; the trailing
# [^\n]* eats the rest of the line so findall yields at most one match per line.
PIXEL_RE = re.compile(rb"Frame (\d+) Line (\d+) Pixel (\d+): R=(\d+) G=(\d+) B=(\d+)[^\n]*")
FRAME_LINE_RE = re.compile(rb"^Frame [^\n]*", re.M)
NON_DIGIT_TO_SPACE = bytes(c if 48 <= c <= 57 else 32 for c in range(256))
INT32_MAX = np.iinfo(np.int32).max


# --------------------------------------------------------------------------- #
# Text parsing (CPU reference; also the CUDA backend's fallback for odd chunks)
# --------------------------------------------------------------------------- #
def parse_chunk(chunk):
    """Return an (N, 6) int64 array of [frame, line, pixel, r, g, b] records."""
    lines = FRAME_LINE_RE.findall(chunk)
    # Fast path: every "Frame " occurrence starts a line, and every such line
    # carries exactly 6 integers. Then all digits can be parsed at once in C.
    if lines and chunk.count(b"Frame ") == len(lines):
        nums = np.fromstring(b" ".join(lines).translate(NON_DIGIT_TO_SPACE), dtype=np.int64, sep=" ")
        if nums.size == 6 * len(lines):
            return nums.reshape(-1, 6)
    # Slow path for anything unusual: exactly the original regex semantics.
    matches = PIXEL_RE.findall(chunk)
    if not matches:
        return np.empty((0, 6), dtype=np.int64)
    return np.array(matches, dtype=np.int64).reshape(-1, 6)


def iter_chunks(path, chunk_bytes):
    """Yield the file as byte chunks that end on a line boundary."""
    tail = b""
    with open(path, "rb") as f:
        while True:
            block = f.read(chunk_bytes)
            if not block:
                if tail:
                    yield tail
                return
            data = tail + block
            cut = data.rfind(b"\n")
            if cut < 0:
                tail = data
                continue
            tail = data[cut + 1:]
            yield data[: cut + 1]


def chunk_bounds(path, chunk_bytes):
    """Split the file into [start, end) byte ranges that end on a line boundary."""
    size = os.path.getsize(path)
    bounds, start = [], 0
    with open(path, "rb") as f:
        while start < size:
            end = min(start + chunk_bytes, size)
            if end < size:
                f.seek(end)
                while True:  # move end just past the next newline
                    probe = f.read(4096)
                    if not probe:
                        end = size
                        break
                    nl = probe.find(b"\n")
                    if nl >= 0:
                        end += nl + 1
                        break
                    end += len(probe)
            bounds.append((start, end))
            start = end
    return bounds


def _parse_range(args):
    """Worker: parse one byte range of the file (runs in a separate process)."""
    path, start, end = args
    with open(path, "rb") as f:
        f.seek(start)
        rec = parse_chunk(f.read(end - start))
    return np.clip(rec, 0, INT32_MAX).astype(np.int32)


# --------------------------------------------------------------------------- #
# CPU backend
# --------------------------------------------------------------------------- #
def _nearest_src(mask):
    """Nearest-coloured index along the last axis (left first, then right).

    Returns indices; the value n (= mask.shape[-1]) means "no colour on this line".
    """
    n = mask.shape[-1]
    dtype = np.int16 if n < 2**15 - 1 else np.int32
    idx = np.arange(n, dtype=dtype)
    left = np.where(mask, idx, dtype(-1))
    np.maximum.accumulate(left, axis=-1, out=left)                   # left -> right scan
    right = np.where(mask, idx, dtype(n))[..., ::-1]
    right = np.minimum.accumulate(right, axis=-1)[..., ::-1]         # right -> left scan
    return np.where(left >= 0, left, right)


class CpuBackend:
    name = "cpu (numpy)"
    CHUNK_BYTES = 16 * 1024 * 1024

    def __init__(self, ways, jobs):
        self.ways = ways
        self.jobs = max(1, min(jobs, 8))
        self.frames = {}

    def _scatter(self, rec):
        """Write records into the frame images; later records win, as before."""
        if rec.size == 0:
            return
        frame_ids = rec[:, 0]
        ys = np.minimum(rec[:, 1], HEIGHT - 1)
        xs = np.minimum(rec[:, 2], WIDTH - 1)
        rgb = np.minimum(rec[:, 3:6].astype(np.int64) * COLOR_SCALE, 255).astype(np.uint8)
        for fid in np.unique(frame_ids):
            sel = np.flatnonzero(frame_ids == fid)
            lin = ys[sel].astype(np.int64) * WIDTH + xs[sel]
            if np.bincount(lin, minlength=HEIGHT * WIDTH).max() > 1:
                # Duplicates (from index clamping): keep the last record per pixel.
                _, first_in_reversed = np.unique(lin[::-1], return_index=True)
                keep = sel.size - 1 - first_in_reversed
                lin, sel = lin[keep], sel[keep]
            img = self.frames.get(int(fid))
            if img is None:
                img = self.frames[int(fid)] = np.zeros((HEIGHT, WIDTH, 3), dtype=np.uint8)
            img.reshape(-1, 3)[lin] = rgb[sel]

    def load(self, path):
        bounds = chunk_bounds(path, self.CHUNK_BYTES)
        tasks = [(path, s, e) for s, e in bounds]
        if self.jobs == 1 or len(tasks) == 1:
            for t in tasks:
                self._scatter(_parse_range(t))
        else:
            # Parse in parallel; scatter in file order so "last record wins" holds.
            with ProcessPoolExecutor(max_workers=self.jobs) as pool:
                todo = iter(tasks)
                inflight = deque(pool.submit(_parse_range, t) for t in islice(todo, 2 * self.jobs))
                while inflight:
                    rec = inflight.popleft().result()
                    nxt = next(todo, None)
                    if nxt is not None:
                        inflight.append(pool.submit(_parse_range, nxt))
                    self._scatter(rec)
        return len(self.frames)

    def fill(self, batch):
        """batch: (F, H, W, 3) uint8 -> filled batch."""
        if self.ways == 0:
            return batch
        mask = batch.any(axis=3)                                     # (F, H, W)
        src = np.minimum(_nearest_src(mask), WIDTH - 1)  # empty row: any index, all black
        out = np.take_along_axis(batch, src[..., None].astype(np.intp), axis=2)
        if self.ways == 4:
            row_src = np.minimum(_nearest_src(mask.any(axis=2)), HEIGHT - 1)  # (F, H)
            out = np.take_along_axis(out, row_src[:, :, None, None].astype(np.intp), axis=1)
        return out

    def batches(self, batch_size):
        keys = sorted(self.frames)
        for i in range(0, len(keys), batch_size):
            ks = keys[i:i + batch_size]
            batch = np.stack([self.frames.pop(k) for k in ks])
            sampled = np.count_nonzero(batch.any(axis=3), axis=(1, 2))
            yield ks, self.fill(batch), sampled


# --------------------------------------------------------------------------- #
# CUDA backend
# --------------------------------------------------------------------------- #
class CudaBackend:
    CHUNK_BYTES = 256 * 1024 * 1024
    THREADS = 256

    def __init__(self, ways):
        import cupy as cp  # optional dependency

        if WIDTH > 1024 or HEIGHT > 1024:
            raise RuntimeError("the fill kernels need WIDTH and HEIGHT <= 1024 (one block per line)")
        self.cp = cp
        self.ways = ways
        self.frames = {}  # frame id -> cupy (H, W, 3) uint8
        with open(KERNEL_FILE, "r") as f:
            module = cp.RawModule(code=f.read())
        self.k = {name: module.get_function(name) for name in (
            "parse_lines", "scatter_winner", "scatter_write", "hfill_rows", "vscan_rows", "vcopy_rows")}
        props = cp.cuda.runtime.getDeviceProperties(cp.cuda.Device().id)
        name = props["name"]
        self.name = f"cuda ({name.decode() if isinstance(name, bytes) else name})"
        # Compile and run every kernel once now, rather than fail mid-render.
        self._scatter(cp.asarray([[1, 0, 0, 1, 1, 1]], dtype=cp.int32), cp.ones(1, dtype=cp.int8))
        self._fill(self.cp.zeros((1, HEIGHT, WIDTH, 3), dtype=cp.uint8))
        self._parse(np.frombuffer(b"Frame 1 Line 0 Pixel 0: R=1 G=1 B=1\n", dtype=np.uint8))
        self.frames.clear()

    def _grid(self, n):
        return ((n + self.THREADS - 1) // self.THREADS,)

    def _parse(self, host_bytes):
        """Parse a chunk on the GPU. Returns (rec, status) or None if the chunk is unusual."""
        cp = self.cp
        buf = cp.asarray(host_bytes)
        starts = cp.concatenate((cp.zeros(1, dtype=cp.int64), cp.flatnonzero(buf == 10) + 1))
        nlines = int(starts.size)
        rec = cp.empty((nlines, 6), dtype=cp.int32)
        status = cp.empty(nlines, dtype=cp.int8)
        self.k["parse_lines"](self._grid(nlines), (self.THREADS,),
                              (buf, np.int64(buf.size), starts, np.int32(nlines), rec, status))
        if bool((status == 2).any()):
            return None
        return rec, status

    def _scatter(self, rec, status):
        cp = self.cp
        nrec = int(rec.shape[0])
        valid = status == 1
        if nrec == 0 or not bool(valid.any()):
            return
        fid = rec[:, 0]
        uids = cp.unique(fid[valid])
        for u in cp.asnumpy(uids).tolist():
            if u not in self.frames:
                self.frames[u] = cp.zeros((HEIGHT, WIDTH, 3), dtype=cp.uint8)
        ptrs = cp.asarray([self.frames[u].data.ptr for u in cp.asnumpy(uids).tolist()], dtype=cp.uint64)
        lslot = cp.searchsorted(uids, fid).astype(cp.int32)  # only used where status == 1
        winner = cp.full(int(uids.size) * HEIGHT * WIDTH, -1, dtype=cp.int32)
        rec = cp.ascontiguousarray(rec)
        args_common = (rec, status, lslot, np.int32(nrec))
        self.k["scatter_winner"](self._grid(nrec), (self.THREADS,),
                                 args_common + (winner, np.int32(HEIGHT), np.int32(WIDTH)))
        self.k["scatter_write"](self._grid(nrec), (self.THREADS,),
                                args_common + (winner, ptrs, np.int32(HEIGHT), np.int32(WIDTH)))

    def load(self, path):
        cp = self.cp
        self.cpu_fallback_chunks = 0
        for chunk in iter_chunks(path, self.CHUNK_BYTES):
            parsed = self._parse(np.frombuffer(chunk, dtype=np.uint8))
            if parsed is None:  # unusual lines: use the reference parser for this chunk
                self.cpu_fallback_chunks += 1
                rec = np.clip(parse_chunk(chunk), 0, INT32_MAX).astype(np.int32)
                parsed = cp.asarray(rec), cp.ones(rec.shape[0], dtype=cp.int8)
            self._scatter(*parsed)
        cp.cuda.Device().synchronize()  # so the parse phase timing includes the last scatter
        if self.cpu_fallback_chunks:
            print(f"  note: {self.cpu_fallback_chunks} chunk(s) had unusual lines and were parsed on the CPU")
        return len(self.frames)

    @staticmethod
    def _round32(n):
        return (n + 31) // 32 * 32

    def _fill(self, d_img):
        """In-place 4-way (or 2-way) fill of a contiguous (F, H, W, 3) device array."""
        cp = self.cp
        nframes = int(d_img.shape[0])
        if self.ways == 0:
            return d_img
        d_row_has = cp.empty(nframes * HEIGHT, dtype=cp.int32)
        self.k["hfill_rows"]((nframes * HEIGHT,), (self._round32(WIDTH),),
                             (d_img, d_row_has, np.int32(WIDTH)))
        if self.ways == 4:
            d_src_row = cp.empty(nframes * HEIGHT, dtype=cp.int32)
            self.k["vscan_rows"]((nframes,), (self._round32(HEIGHT),),
                                 (d_row_has, d_src_row, np.int32(HEIGHT)))
            self.k["vcopy_rows"]((HEIGHT, nframes), (256,),
                                 (d_img, d_src_row, np.int32(HEIGHT), np.int32(WIDTH)))
        return d_img

    def batches(self, batch_size):
        cp = self.cp
        keys = sorted(self.frames)
        for i in range(0, len(keys), batch_size):
            ks = keys[i:i + batch_size]
            batch = cp.stack([self.frames.pop(k) for k in ks])
            sampled = cp.asnumpy(batch.any(axis=3).sum(axis=(1, 2)))
            yield ks, cp.asnumpy(self._fill(batch)), sampled


def make_backend(backend, ways, jobs):
    if backend in ("auto", "cuda"):
        try:
            return CudaBackend(ways)
        except Exception as e:  # missing cupy, no GPU, NVRTC failure, ...
            if backend == "cuda":
                raise
            print(f"  CUDA backend unavailable ({type(e).__name__}: {e}); falling back to CPU.")
    return CpuBackend(ways, jobs)


# --------------------------------------------------------------------------- #
# Main
# --------------------------------------------------------------------------- #
def _save_png(img, path, compress_level):
    Image.fromarray(img, "RGB").save(path, compress_level=compress_level)


def render(backend, args, verbose=True):
    """Parse, fill and save. Returns a dict of phase timings (seconds), or None if no frames."""
    log = print if verbose else (lambda *a, **k: None)
    t0 = time.perf_counter()
    log(f"Parsing {args.input}... (backend: {backend.name}, {args.ways}-way scan)")
    nframes = backend.load(args.input)
    t_parse = time.perf_counter() - t0
    if not nframes:
        print("ERROR: No frame data found in file!")
        return None
    log(f"Found {nframes} frames to render.")

    if not os.path.exists(args.output_dir):
        os.makedirs(args.output_dir)
        log(f"Created directory: {args.output_dir}")

    t_fill = 0.0
    t1 = time.perf_counter()
    with ThreadPoolExecutor(max_workers=max(1, args.jobs)) as pool:
        pending = []
        gen = backend.batches(args.batch)
        while True:
            tf = time.perf_counter()
            item = next(gen, None)
            t_fill += time.perf_counter() - tf
            if item is None:
                break
            for k, img, n in zip(*item):
                filename = f"frame_{k:05d}.png"  # padded with zeros for sorting
                fut = pool.submit(_save_png, img, os.path.join(args.output_dir, filename), args.png_level)
                pending.append((fut, k, int(n), filename))
        for fut, k, n, filename in pending:
            fut.result()
            log(f"  Saved Frame {k} ({n} sampled pixels) -> {filename}")
    t_render = time.perf_counter() - t1
    stats = {"frames": nframes, "parse": t_parse, "fill": t_fill,
             "save": t_render - t_fill, "total": time.perf_counter() - t0}

    log(f"\nDone! parse {t_parse:.2f}s | fill {t_fill * 1000:.1f}ms | "
        f"fill+save {t_render:.2f}s | total {stats['total']:.2f}s")
    return stats


def build_parser():
    ap = argparse.ArgumentParser(description="Render VGA testbench pixel dumps to PNG frames.")
    ap.add_argument("input", nargs="?", default="vga_output.txt", help="testbench dump (default: vga_output.txt)")
    ap.add_argument("-o", "--output-dir", default="rendered_frames", help="output directory (default: rendered_frames)")
    ap.add_argument("--backend", choices=("auto", "cuda", "cpu"), default="auto", help="default: auto")
    ap.add_argument("--ways", type=int, choices=(0, 2, 4), default=4,
                    help="4 = horizontal + vertical fill (default); 2 = horizontal only, identical to the "
                         "old script; 0 = no fill, write the raw samples")
    ap.add_argument("--batch", type=int, default=64, help="frames per fill batch (default: 64)")
    ap.add_argument("--png-level", type=int, default=1, choices=range(10), metavar="0-9",
                    help="PNG zlib compression level (default: 1, fast)")
    ap.add_argument("--jobs", type=int, default=os.cpu_count() or 4,
                    help="parallel PNG writers / CPU parser processes (parsers capped at 8)")
    return ap


def main(argv=None):
    args = build_parser().parse_args(argv)

    if not os.path.exists(args.input):
        print(f"ERROR: {args.input} not found!")
        return 1

    backend = make_backend(args.backend, args.ways, args.jobs)
    try:
        stats = render(backend, args)
    except Exception as e:
        if args.backend != "auto" or isinstance(backend, CpuBackend):
            raise
        # e.g. GPU out of memory on a huge dump: redo everything on the CPU.
        print(f"  CUDA backend failed ({type(e).__name__}: {e}); retrying on CPU.")
        stats = render(CpuBackend(args.ways, args.jobs), args)
    return 0 if stats else 1


if __name__ == "__main__":
    sys.exit(main())
