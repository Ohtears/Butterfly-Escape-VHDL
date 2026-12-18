# 🖥️ VGA Visualizer

This tool turns the text dump of the VGA testbench (`vga_output.txt`) into PNG frames, so you can see what the design drew without real hardware.

It parses, scatters and gap-fills each frame with **custom CUDA kernels**, and falls back to a vectorised **NumPy CPU** path when no GPU is available. On the real testbench dump it is about **146× faster** than the original script on the GPU and about **16× faster** on the CPU. With `--ways 2` the decoded pixels are identical to the original's ([proof below](#-is-the-output-identical)).

```bash
cd vga_visualizer
uv sync --extra cuda                                  # GPU backend; plain `uv sync` = CPU only
uv run vga_visualizer.py ../sim/vga_output.txt -o rendered_frames
```

| Option | Default | Meaning |
|---|---|---|
| `--backend auto\|cuda\|cpu` | `auto` | `auto` uses CUDA if CuPy and a GPU work, otherwise the CPU |
| `--ways 4\|2\|0` | `4` | `4` fills rows and empty rows, `2` gives the original script's output, `0` writes the raw samples |
| `--png-level 0-9` | `1` | PNG compression. `6` reproduces the original files byte for byte |
| `--batch N` | `64` | frames filled per GPU/CPU batch |
| `--jobs N` | CPU count | PNG writer threads; the CPU parser uses at most 8 processes |

---

## 🧭 The big picture

```mermaid
flowchart LR
    TB["🧪 vga_output_tb.vhd<br/>(GHDL simulation)"] -->|"one text line per<br/>non-black pixel"| TXT[("📄 vga_output.txt")]
    TXT --> P["① Parse<br/>text → records"]
    P --> S["② Scatter<br/>records → sparse frames"]
    S --> F["③ 4-way fill<br/>close the gaps"]
    F --> PNG["④ Save<br/>frame_00001.png …"]

    style TB fill:#ddf4ff,stroke:#0969da
    style TXT fill:#fff8c5,stroke:#9a6700
    style F fill:#dafbe1,stroke:#1a7f37
    style PNG fill:#fbefff,stroke:#8250df
```

The testbench only logs pixels whose colour is **not black**. Each log line looks like this:

```text
Frame 1 Line 0 Pixel 1: R=0 G=15 B=15
Frame 1 Line 0 Pixel 2: R=0 G=15 B=15
...
=== END OF FRAME 1 ===
```

- **Channels are 4-bit:** the tool multiplies each value by 17 to get 8 bits (15 → 255).
- **Black pixels are never logged:** each frame arrives as a sparse image full of holes, which step ③ fills.
- **Column 0 is never logged either:** the testbench counts `pixel_idx` from 1 (see [the zoom below](#column-0)).
- **Out-of-range coordinates are clamped** to the 640 × 480 screen. If two lines write the same pixel, **the later line wins**, as in the original script.

---

## 🔀 Which backend runs?

```mermaid
flowchart TD
    A([start]) --> B{"--backend"}
    B -->|cpu| CPU
    B -->|"auto / cuda"| C{"import cupy +<br/>compile vga_kernels.cu<br/>+ test launch OK?"}
    C -->|yes| GPU["⚡ CudaBackend"]
    C -->|"no, auto"| CPU["🧮 CpuBackend"]
    C -->|"no, cuda"| X(["error"])
    GPU --> R{"render OK?"}
    R -->|yes| D([done])
    R -->|"error, e.g. GPU out of memory<br/>(auto only)"| CPU
    CPU --> D

    style GPU fill:#dafbe1,stroke:#1a7f37
    style CPU fill:#ddf4ff,stroke:#0969da
    style X fill:#ffebe9,stroke:#cf222e
```

| | ⚡ CUDA backend | 🧮 CPU backend |
|---|---|---|
| Parse | `parse_lines` kernel, **one GPU thread per text line** | file split into 16 MB chunks, parsed by up to 8 processes |
| Scatter | `scatter_winner` + `scatter_write` kernels (atomicMax = last write wins) | NumPy fancy indexing, de-duplicated in file order |
| Fill | `hfill_rows`, `vscan_rows`, `vcopy_rows` kernels (warp-shuffle block scans) | `np.maximum.accumulate` / `np.minimum.accumulate` |
| Data on device | the whole time, from text to filled frames | n/a |
| Needs | `uv sync --extra cuda` (CuPy + CUDA 13 NVRTC wheels, no system toolkit) | NumPy + Pillow |

---

## 🧩 The 4-way scan

Each gap takes the colour of its **nearest coloured neighbour**. There are four scan directions. Each one is a *prefix scan* that a GPU runs in about log₂(n) parallel steps:

```mermaid
flowchart LR
    subgraph H["Horizontal: every row"]
        direction LR
        LR["➡️ left → right<br/>prefix-MAX of<br/>(coloured ? x : -1)"]
        RL["⬅️ right → left<br/>suffix-MIN of<br/>(coloured ? x : ∞)"]
    end
    subgraph V["Vertical: rows with no colour at all (--ways 4)"]
        direction LR
        TB2["⬇️ top → bottom<br/>prefix-MAX over<br/>'row has colour'"]
        BT["⬆️ bottom → top<br/>suffix-MIN over<br/>'row has colour'"]
    end
    H --> V
```

### Horizontal: one row, step by step

Here is a 10-pixel row in which ⬛ marks a gap (a pixel that was never logged):

| x | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 | 9 |
|---|---|---|---|---|---|---|---|---|---|---|
| **raw samples** | ⬛ | ⬛ | 🟥 | ⬛ | ⬛ | 🟦 | ⬛ | 🟩 | ⬛ | ⬛ |
| ➡️ `L` = last coloured index at/left of x | -1 | -1 | 2 | 2 | 2 | 5 | 5 | 7 | 7 | 7 |
| ⬅️ `R` = first coloured index at/right of x | 2 | 2 | 2 | 5 | 5 | 5 | 7 | 7 | ∞ | ∞ |
| **source** = `L ≥ 0 ? L : R` | 2 | 2 | 2 | 2 | 2 | 5 | 5 | 7 | 7 | 7 |
| **result** | 🟥 | 🟥 | 🟥 | 🟥 | 🟥 | 🟦 | 🟦 | 🟩 | 🟩 | 🟩 |

So a gap copies from the **left**. Only *leading* gaps, which have nothing on their left, copy from the **right**. That is exactly what the original forward and backward Python loops did, without walking pixel by pixel.

### Vertical: rows that are completely empty

When a whole row has no samples, which happens in a frame cut off by the end of the simulation, `--ways 4` copies it from the nearest coloured row **above**, or **below** if there is none above:

```text
 row   has colour?   ⬇️ prefix-max   ⬆️ suffix-min   source row
  0        ✅              0               0            0   (own row)
  1        ❌              0               3            0   ← copied from row 0
  2        ❌              0               3            0   ← copied from row 0
  3        ✅              3               3            3   (own row)
  4        ❌              3               ∞            3   ← copied from row 3
```

With `--ways 2` these rows stay black, as they did in the original script.

---

## ⚡ The CUDA kernels (`vga_kernels.cu`)

The kernels are plain CUDA C, compiled at run time by **NVRTC** through `cupy.RawModule`. CuPy caches the compiled binary, so only the first run after an edit pays about 4 s to compile.

```mermaid
flowchart TD
    H2D["host bytes → GPU buffer"] --> NL["find newline positions<br/>(cupy.flatnonzero)"]
    NL --> K1["<b>parse_lines</b><br/>1 thread / line<br/>status 0 = ignore · 1 = record · 2 = unusual"]
    K1 -->|"any status 2?"| FB["re-parse this chunk with<br/>the reference regex on CPU"]
    K1 --> K2["<b>scatter_winner</b><br/>1 thread / record<br/>atomicMax(winner[pixel], record#)"]
    FB --> K2
    K2 --> K3["<b>scatter_write</b><br/>only the winning record<br/>writes its colour ×17"]
    K3 --> K4["<b>hfill_rows</b><br/>1 block / row · 640 threads<br/>⬅️➡️ scans, fill in place"]
    K4 --> K5["<b>vscan_rows</b><br/>1 block / frame · 480 threads<br/>⬆️⬇️ scans over row flags"]
    K5 --> K6["<b>vcopy_rows</b><br/>1 block / empty row<br/>copy from source row"]
    K6 --> D2H["GPU → host → PNG writer threads"]

    style K1 fill:#fff8c5,stroke:#9a6700
    style K2 fill:#fff8c5,stroke:#9a6700
    style K3 fill:#fff8c5,stroke:#9a6700
    style K4 fill:#dafbe1,stroke:#1a7f37
    style K5 fill:#dafbe1,stroke:#1a7f37
    style K6 fill:#dafbe1,stroke:#1a7f37
    style FB fill:#ffebe9,stroke:#cf222e
```

| Kernel | Grid × block | One thread does… |
|---|---|---|
| `parse_lines` | ⌈lines/256⌉ × 256 | match `Frame %d Line %d Pixel %d: R=%d G=%d B=%d` on one line |
| `scatter_winner` | ⌈records/256⌉ × 256 | `atomicMax` its record index into the pixel's slot |
| `scatter_write` | ⌈records/256⌉ × 256 | write the colour if it is the winning record |
| `hfill_rows` | (frames·480) × 640 | own pixel `x`: block scan, then copy from `src` |
| `vscan_rows` | frames × 480 | own row `y`: block scan over the "row has colour" flags |
| `vcopy_rows` | (480, frames) × 256 | strided copy of one empty row |

### Inside one block scan (`block_nearest_src`)

`hfill_rows` and `vscan_rows` share one device function. It runs a Kogge-Stone scan with warp shuffles: no shared-memory scan tree and no loops over the row.

```mermaid
flowchart LR
    A["each thread:<br/>L = coloured ? i : -1<br/>R = coloured ? i : ∞"] --> B["5 × __shfl_up_sync → prefix-max L<br/>5 × __shfl_down_sync → suffix-min R<br/>(inside each 32-lane warp)"]
    B --> C["warp totals → shared memory<br/>(≤ 32 values)"]
    C --> D["warp 0 scans the totals"]
    D --> E["each warp adds the carry<br/>from the warps before / after"]
    E --> F["src = L ≥ 0 ? L : (R < n ? R : -1)"]
```

**In-place writes are safe.** A gap only ever *reads* a coloured pixel (or row), and coloured pixels are never *written*. So one buffer is enough and no second frame copy is needed.

**Last write wins, as in the original.** The original loop let a later line overwrite an earlier one. On the GPU, every record competes with `atomicMax(winner, record_index)`, and only the highest index, which is the latest line in the file, writes the pixel.

---

## 🧮 The CPU fallback

```mermaid
flowchart LR
    F[("vga_output.txt")] --> C["chunk_bounds()<br/>16 MB ranges that<br/>end on a newline"]
    C --> W1["worker 1<br/>parse_chunk()"]
    C --> W2["worker 2<br/>parse_chunk()"]
    C --> W3["worker …8"]
    W1 & W2 & W3 --> S["scatter in file order<br/>(keeps last-write-wins)"]
    S --> N["NumPy 4-way fill<br/>maximum / minimum.accumulate<br/>+ take_along_axis"]
    N --> P["PNG writer threads"]
```

`parse_chunk()` has a fast path and a safe path:

- **Fast path:** it collects the lines that start with `Frame `, turns every non-digit into a space, and parses all the numbers at once with `np.fromstring`.
- **Safe path:** if a line doesn't hold exactly 6 numbers, or `Frame ` appears in the middle of a line, it uses the original regex, which takes at most one match per line.

---

## ✅ Is the output identical?

These numbers come from the **real** dump of `vga_output_tb` (75 MB, 1.86 M lines, 7 frames; the simulation stops part-way through frame 7). "Pixels" is the SHA-256 of the decoded RGB data, shortened to 12 characters.

| Frame | old script (pixels) | new 2-way | new 4-way | old PNG file | new 2-way PNG file (`--png-level 6`) |
|---|---|---|---|---|---|
| 1 | `3538b50f7616` | `3538b50f7616` ✅ | `3538b50f7616` ✅ | `a67b899dc4f6` | `a67b899dc4f6` ✅ |
| 2 | `c59d506a494c` | `c59d506a494c` ✅ | `c59d506a494c` ✅ | `797249f35046` | `797249f35046` ✅ |
| 3 | `c59d506a494c` | `c59d506a494c` ✅ | `c59d506a494c` ✅ | `797249f35046` | `797249f35046` ✅ |
| 4 | `c59d506a494c` | `c59d506a494c` ✅ | `c59d506a494c` ✅ | `797249f35046` | `797249f35046` ✅ |
| 5 | `c59d506a494c` | `c59d506a494c` ✅ | `c59d506a494c` ✅ | `797249f35046` | `797249f35046` ✅ |
| 6 | `c59d506a494c` | `c59d506a494c` ✅ | `c59d506a494c` ✅ | `797249f35046` | `797249f35046` ✅ |
| 7 | `4045acbef4f1` | `4045acbef4f1` ✅ | `082fa3c93d59` ≠ | `0a1ceab019a9` | `0a1ceab019a9` ✅ |

- **2-way, CPU or CUDA:** the decoded pixels are identical to the original on every frame. With `--png-level 6` the PNG files are **byte-identical** too. The default `--png-level 1` encodes faster, so the files are slightly larger and their bytes differ, but they decode to the same pixels.
- **4-way:** identical on every complete frame. It differs only on frame 7, where it fills the rows the simulation never reached and the original left them black.
- **CPU 4-way vs CUDA 4-way:** identical.

### Old vs new, side by side

![old vs new, frame 1](docs/img/compare_frame_1.png)
![old vs new, frame 4](docs/img/compare_frame_4.png)

### Raw samples → 2-way → 4-way (the cut-off frame 7)

![fill stages](docs/img/fill_stages.png)

<a id="column-0"></a>
### Column 0 is never logged

Each frame has 306,720 of 307,200 pixels sampled: exactly **one missing pixel per row**. The testbench increments `pixel_idx` before it writes, so column 0 never appears in the dump. The ⬅️ right→left scan fills it from column 1:

![column 0 zoom](docs/img/column0_zoom.png)

---

## 📊 Benchmark

Measured on the real dump (75 MB, 7 frames) with an i9-13900H and an RTX 4060 Laptop GPU. New code: median of 5 runs. Old script: median of 3. Full report in [`benchmarks/RESULTS.md`](benchmarks/RESULTS.md).

![benchmark chart](benchmarks/benchmark.svg)

| Variant | Parse | Fill | Save PNGs | **Total** | Speed-up |
|---|---:|---:|---:|---:|---:|
| 🔴 before · original script (CPU only) | 2.00 s | 5.80 s | 20.7 ms | **7.82 s** | 1× |
| 🔵 after · CPU · 2-way | 366.8 ms | 76.1 ms | 6.0 ms | **448.9 ms** | 17× |
| 🔵 after · CPU · 4-way | 368.5 ms | 102.5 ms | 6.0 ms | **476.7 ms** | 16× |
| 🟢 after · CUDA · 2-way | 45.4 ms | 1.7 ms | 5.2 ms | **52.3 ms** | 149× |
| 🟢 after · CUDA · 4-way | 46.8 ms | 1.7 ms | 5.5 ms | **53.7 ms** | 146× |

The original script has no GPU path, so its time is the "before" figure for both backends. Measured end to end in a fresh `python` process, which adds interpreter start-up, imports and CUDA initialisation:

| Run | Wall time |
|---|---:|
| before · original script | 8.20 s |
| after · CPU · 4-way | 0.53 s |
| after · CUDA · 4-way | 0.48 s |
| after · CUDA · 4-way, first run after a kernel edit (NVRTC compile) | 4.48 s |

On a dump this small, process start-up and CuPy import (about 0.4 s) dominate the end-to-end time. The GPU gains more as dumps grow, because its work stays at milliseconds while the CPU's grows with the file.

To re-run it on your own dump (this rewrites `RESULTS.md`, `results.json` and `benchmark.svg`):

```bash
uv run benchmarks/benchmark.py ../sim/vga_output.txt --repeat 5 --legacy-repeat 3
uv run docs/make_figures.py   ../sim/vga_output.txt     # regenerate the images + hash table
```

---

## 🧪 Getting a real dump

`make simu` also writes a `.ghw` waveform, which reaches gigabytes for a 100 ms run. To produce only the dump, run GHDL directly:

```bash
# from the repo root, after `make compile <all rtl entities>` (see the main README)
ghdl -a --std=08 --ieee=synopsys -fexplicit tb/integration/vga_output_tb.vhd
ghdl -e --std=08 --ieee=synopsys -fexplicit vga_output_tb
cd sim && ghdl -r --std=08 --ieee=synopsys -fexplicit --workdir=.. vga_output_tb --stop-time=200ms
```

The run takes about 90 s and writes `sim/vga_output.txt`.

> ⚠️ **GHDL stops at `rtl/memory/board_to_ram.vhd:118`** with a bound-check failure about 2 ms in. Empty board slots hold `PATH_INVALID = -1`, and `to_unsigned(-1, 3)` is out of range in simulation. Quartus quietly synthesises it as `"111"`. The dump measured above came from a simulation copy that uses `to_unsigned(x mod 8, 3)`, which gives the same bits as synthesis.

---

## 📁 Files

```text
vga_visualizer/
├── vga_visualizer.py          # CLI, parsing, CPU backend, CUDA host code
├── vga_kernels.cu             # the 6 custom CUDA kernels
├── pyproject.toml / uv.lock   # uv project; extra "cuda" = cupy-cuda13x[ctk]
├── benchmarks/
│   ├── benchmark.py           # before/after benchmark + output checks
│   ├── legacy_vga_visualizer.py   # frozen original script (baseline only)
│   ├── RESULTS.md · results.json · benchmark.svg
└── docs/
    ├── make_figures.py        # regenerates docs/img + the hash table
    └── img/                   # figures used above
```
