# VGA renderer benchmark

Input: `vga_output.txt`, 74.9 MB, 1,859,496 lines, 7 frames  
Machine: 13th Gen Intel(R) Core(TM) i9-13900H (20 threads) · GPU: NVIDIA GeForce RTX 4060 Laptop GPU  
Software: Python 3.12.11 · NumPy 2.5.5 · CuPy 14.3.0 · CUDA runtime 13.5
Generated 2026-12-18 04:06 by `benchmarks/benchmark.py` (new code: median of 5 runs; legacy: 3 run(s))

## Phase breakdown (in-process)

| Variant | Parse | Fill | Save PNGs | **Total** | Speed-up |
|---|---:|---:|---:|---:|---:|
| before · legacy (CPU only) | 2.00 s | 5.80 s | 20.7 ms | **7.82 s** | 1× |
| after · CPU · 2-way | 366.8 ms | 76.1 ms | 6.0 ms | **448.9 ms** | 17× |
| after · CPU · 4-way | 368.5 ms | 102.5 ms | 6.0 ms | **476.7 ms** | 16× |
| after · CUDA · 2-way | 45.4 ms | 1.7 ms | 5.2 ms | **52.3 ms** | 149× |
| after · CUDA · 4-way | 46.8 ms | 1.7 ms | 5.5 ms | **53.7 ms** | 146× |

The legacy script has no GPU path, so "before" is the CPU number for both backends.

## End-to-end (fresh `python` process)

Includes interpreter start-up, imports, the CPU worker pool and CUDA initialisation.

| Run | Wall time |
|---|---:|
| before · legacy | 8.20 s |
| after · CPU · 4-way | 526.5 ms |
| after · CUDA · 4-way (kernel cache warm) | 475.1 ms |
| after · CUDA · 4-way (first run, compiles kernels) | 4.48 s |

## Output checks

- ✅ legacy == after CPU 2-way
- ✅ legacy == after CUDA 2-way
- ✅ CPU 4-way == CUDA 4-way

![benchmark](benchmark.svg)
