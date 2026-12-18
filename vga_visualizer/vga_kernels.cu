// Custom CUDA kernels for vga_visualizer.py.
//
//   parse_lines / scatter_winner / scatter_write : text dump -> frame pixels
//   hfill_rows / vscan_rows / vcopy_rows         : 4-way nearest-colour gap fill
//
// ============================================================================
// Parsing
// ============================================================================
//
// One thread per text line. A line must look exactly like
//     Frame <f> Line <y> Pixel <x>: R=<r> G=<g> B=<b>[anything]
// status: 1 = parsed record, 0 = not a pixel line (e.g. "=== END OF FRAME"),
//         2 = something unusual (malformed pixel line, "Frame " in the middle
//             of a line, a number with more than 9 digits). Any 2 makes the
//             host re-parse that chunk with the reference regex.

__device__ __forceinline__ bool match_lit(const unsigned char* b, long long& p,
                                          long long end, const char* s)
{
    for (; *s; ++s, ++p)
        if (p >= end || b[p] != (unsigned char)*s) return false;
    return true;
}

__device__ __forceinline__ bool match_uint(const unsigned char* b, long long& p,
                                           long long end, int& v)
{
    int nd = 0, acc = 0;
    while (p < end && b[p] >= '0' && b[p] <= '9') {
        if (nd == 9) return false;                  // would overflow int32
        acc = acc * 10 + (b[p] - '0');
        ++p; ++nd;
    }
    v = acc;
    return nd > 0;
}

__device__ bool has_frame_token(const unsigned char* b, long long p, long long end)
{
    for (; p + 6 <= end; ++p)
        if (b[p] == 'F' && b[p + 1] == 'r' && b[p + 2] == 'a' && b[p + 3] == 'm' &&
            b[p + 4] == 'e' && b[p + 5] == ' ')
            return true;
    return false;
}

extern "C" __global__ void parse_lines(const unsigned char* __restrict__ buf,
                                       long long n,
                                       const long long* __restrict__ starts,
                                       int nlines,
                                       int* __restrict__ rec,          // [nlines][6]
                                       signed char* __restrict__ status)
{
    const int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i >= nlines) return;

    const long long p   = starts[i];
    const long long end = (i + 1 < nlines) ? starts[i + 1] - 1 : n;   // the '\n'
    long long q = p;

    if (!match_lit(buf, q, end, "Frame ")) {
        status[i] = has_frame_token(buf, p, end) ? 2 : 0;
        return;
    }
    int v[6];
    const bool ok =
        match_uint(buf, q, end, v[0]) && match_lit(buf, q, end, " Line ")  &&
        match_uint(buf, q, end, v[1]) && match_lit(buf, q, end, " Pixel ") &&
        match_uint(buf, q, end, v[2]) && match_lit(buf, q, end, ": R=")    &&
        match_uint(buf, q, end, v[3]) && match_lit(buf, q, end, " G=")     &&
        match_uint(buf, q, end, v[4]) && match_lit(buf, q, end, " B=")     &&
        match_uint(buf, q, end, v[5]);
    if (!ok || has_frame_token(buf, q, end)) { status[i] = 2; return; }

    #pragma unroll
    for (int k = 0; k < 6; ++k) rec[6 * i + k] = v[k];
    status[i] = 1;
}

// Scatter, pass 1: for every pixel keep the index of the LAST record that
// writes it (atomicMax), so duplicates resolve like the sequential original.
// lslot[i] = slot of record i's frame among the frames present in this chunk.
extern "C" __global__ void scatter_winner(const int* __restrict__ rec,
                                          const signed char* __restrict__ status,
                                          const int* __restrict__ lslot,
                                          int nrec, int* __restrict__ winner,
                                          int H, int W)
{
    const int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i >= nrec || status[i] != 1) return;
    const int y = min(rec[6 * i + 1], H - 1);
    const int x = min(rec[6 * i + 2], W - 1);
    atomicMax(&winner[(size_t)lslot[i] * H * W + (size_t)y * W + x], i);
}

// Scatter, pass 2: the winning record writes its colour (4-bit -> 8-bit).
extern "C" __global__ void scatter_write(const int* __restrict__ rec,
                                         const signed char* __restrict__ status,
                                         const int* __restrict__ lslot,
                                         int nrec, const int* __restrict__ winner,
                                         const unsigned long long* __restrict__ frame_ptrs,
                                         int H, int W)
{
    const int i = blockIdx.x * blockDim.x + threadIdx.x;
    if (i >= nrec || status[i] != 1) return;
    const int y = min(rec[6 * i + 1], H - 1);
    const int x = min(rec[6 * i + 2], W - 1);
    const int s = lslot[i];
    if (winner[(size_t)s * H * W + (size_t)y * W + x] != i) return;

    unsigned char* px = (unsigned char*)frame_ptrs[s] + ((size_t)y * W + x) * 3;
    #pragma unroll
    for (int c = 0; c < 3; ++c) {
        const int v = rec[6 * i + 3 + c];
        px[c] = (unsigned char)(v > 15 ? 255 : v * 17);
    }
}

// ============================================================================
// 4-way nearest-colour gap fill
// ============================================================================
//
// Frames are uint8 [F][H][W][3]. A pixel is "coloured" when any channel is
// non-zero (the testbench only logs non-black pixels, everything else is a gap).
//
// The four scans:
//   left  -> right : inclusive prefix-MAX of (coloured ? x : -1)
//   right -> left  : inclusive suffix-MIN of (coloured ? x : BIG)
//   top   -> bottom: same prefix-MAX over "row has any colour"
//   bottom-> top   : same suffix-MIN over "row has any colour"
//
// Each gap takes its nearest coloured neighbour on the left; if there is none
// (leading gap) it takes the nearest on the right. This is exactly what the
// original forward + backward Python loop did. With 4-way enabled, rows that
// have no colour at all are then copied from the nearest coloured row above,
// or below if there is none above.
//
// In-place writes are safe: a gap only ever reads from a coloured pixel/row,
// and coloured pixels/rows are never written.
//
// Compiled at runtime with NVRTC (cupy.RawModule), so no #includes.

#define FULL_MASK 0xffffffffu
#define BIG_IDX   0x7fffffff

// Block-wide "nearest coloured index" scan along one axis.
// Requirements: blockDim.x is a multiple of 32 and <= 1024; every thread of
// the block calls this (threads with i >= n pass coloured = false).
// Returns the source index for element i, or -1 if the whole line is empty.
__device__ __forceinline__ int block_nearest_src(bool coloured, int i, int n,
                                                 int* s_max, int* s_min)
{
    const int lane   = threadIdx.x & 31;
    const int warp   = threadIdx.x >> 5;
    const int nwarps = blockDim.x >> 5;

    int L = coloured ? i : -1;       // prefix max  -> last coloured at/left of i
    int R = coloured ? i : BIG_IDX;  // suffix min  -> first coloured at/right of i

    // Intra-warp scans (Kogge-Stone with shuffles).
    #pragma unroll
    for (int o = 1; o < 32; o <<= 1) {
        int v = __shfl_up_sync(FULL_MASK, L, o);
        if (lane >= o) L = max(L, v);
    }
    #pragma unroll
    for (int o = 1; o < 32; o <<= 1) {
        int v = __shfl_down_sync(FULL_MASK, R, o);
        if (lane + o < 32) R = min(R, v);
    }

    // Warp aggregates: last lane holds the warp's max, first lane its min.
    if (lane == 31) s_max[warp] = L;
    if (lane == 0)  s_min[warp] = R;
    __syncthreads();

    // Warp 0 scans the per-warp aggregates.
    if (warp == 0) {
        int m = (lane < nwarps) ? s_max[lane] : -1;
        int r = (lane < nwarps) ? s_min[lane] : BIG_IDX;
        #pragma unroll
        for (int o = 1; o < 32; o <<= 1) {
            int v = __shfl_up_sync(FULL_MASK, m, o);
            if (lane >= o) m = max(m, v);
        }
        #pragma unroll
        for (int o = 1; o < 32; o <<= 1) {
            int v = __shfl_down_sync(FULL_MASK, r, o);
            if (lane + o < 32) r = min(r, v);
        }
        if (lane < nwarps) { s_max[lane] = m; s_min[lane] = r; }
    }
    __syncthreads();

    // Combine with the carry from the other warps.
    if (warp > 0)          L = max(L, s_max[warp - 1]);
    if (warp < nwarps - 1) R = min(R, s_min[warp + 1]);

    if (L >= 0) return L;
    if (R < n)  return R;
    return -1;
}

// Pass 1 (left->right + right->left): one block per (frame, row).
// Also records whether each row contains any colour, for the vertical passes.
extern "C" __global__ void hfill_rows(unsigned char* __restrict__ img,
                                      int* __restrict__ row_has,
                                      int W)
{
    __shared__ int s_max[32];
    __shared__ int s_min[32];

    const int row = blockIdx.x;          // flattened f * H + y
    const int x   = threadIdx.x;
    unsigned char* p = img + (size_t)row * W * 3;

    unsigned char r = 0, g = 0, b = 0;
    if (x < W) { r = p[3 * x]; g = p[3 * x + 1]; b = p[3 * x + 2]; }
    const bool coloured = (x < W) && ((r | g | b) != 0);

    const int src = block_nearest_src(coloured, x, W, s_max, s_min);

    // src of x = 0 is >= 0 exactly when the row has any colour.
    if (x == 0) row_has[row] = (src >= 0);

    if (x < W && !coloured && src >= 0) {
        p[3 * x]     = p[3 * src];
        p[3 * x + 1] = p[3 * src + 1];
        p[3 * x + 2] = p[3 * src + 2];
    }
}

// Pass 2a (top->bottom + bottom->top): one block per frame, one thread per row.
extern "C" __global__ void vscan_rows(const int* __restrict__ row_has,
                                      int* __restrict__ src_row,
                                      int H)
{
    __shared__ int s_max[32];
    __shared__ int s_min[32];

    const int f = blockIdx.x;
    const int y = threadIdx.x;
    const bool coloured = (y < H) && (row_has[f * H + y] != 0);

    const int src = block_nearest_src(coloured, y, H, s_max, s_min);
    if (y < H) src_row[f * H + y] = src;
}

// Pass 2b: copy each empty row from its source row. grid = (H, F).
extern "C" __global__ void vcopy_rows(unsigned char* __restrict__ img,
                                      const int* __restrict__ src_row,
                                      int H, int W)
{
    const int y = blockIdx.x;
    const int f = blockIdx.y;
    const int s = src_row[f * H + y];
    if (s < 0 || s == y) return;         // coloured row, or the whole frame is empty

    const int row_bytes = W * 3;
    unsigned char*       dst = img + ((size_t)f * H + y) * row_bytes;
    const unsigned char* src = img + ((size_t)f * H + s) * row_bytes;
    for (int i = threadIdx.x; i < row_bytes; i += blockDim.x) dst[i] = src[i];
}
