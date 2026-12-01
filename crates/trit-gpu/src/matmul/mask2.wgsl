// Same four storage planes and parameter block as matmul.wgsl. No repack pass.
struct Params { m: u32, n: u32, words: u32 }
@group(0) @binding(0) var<storage, read> ap: array<u32>;
@group(0) @binding(1) var<storage, read> an: array<u32>;
@group(0) @binding(2) var<storage, read> bp: array<u32>;
@group(0) @binding(3) var<storage, read> bn: array<u32>;
@group(0) @binding(4) var<storage, read_write> dst: array<i32>;
@group(0) @binding(5) var<uniform> p: Params;
@group(0) @binding(6) var<storage, read_write> dst_sum: array<atomic<i32>>;

// SoA in shared memory: 2*(16+32)*32 u32 = 12,288 bytes per workgroup.
var<workgroup> amask: array<u32, 512>;
var<workgroup> asign: array<u32, 512>;
var<workgroup> bmask: array<u32, 1024>;
var<workgroup> bsign: array<u32, 1024>;

// line < 32. Low five bits = column ^ line, high bits = line.
fn slot(line: u32, word: u32) -> u32 { return (33u * line) ^ word; }
const ROW8 = 8u * 33u;
const ROW16 = 16u * 33u;
const ROW24 = 24u * 33u;

fn stage_b(tile_col: u32, line: u32, w: u32, lo: u32, hi: u32) {
    var pos = 0u;
    var neg = 0u;
    if (tile_col + line < p.n && lo + w < hi) {
        let idx = (tile_col + line) * p.words + lo + w;
        pos = bp[idx]; neg = bn[idx];
    }
    let s = slot(line, w);
    bmask[s] = pos ^ neg; bsign[s] = neg;
}

fn four(a: u32, sign_a: u32, b: vec4u, sign_b: vec4u) -> vec4i {
    let nonzero = vec4u(a) & b;
    let opposite = nonzero & (vec4u(sign_a) ^ sign_b);
    return vec4i(countOneBits(nonzero)) - 2 * vec4i(countOneBits(opposite));
}

struct Acc { r0: vec4i, r8: vec4i }
fn accumulate(wg: vec3u, id: vec3u, begin: u32, end: u32) -> Acc {
    let tid = id.y * 8u + id.x;
    let lane_word = tid & 31u;
    let row0 = wg.y * 16u;
    let col0 = wg.x * 32u;
    var s: Acc;
    for (var lo = begin; lo < end; lo += 32u) {
        // A warp loads one contiguous K row at the target shape. Guard the
        // storage read itself (select is eager). All lanes reach both barriers.
        for (var line = tid >> 5u; line < 16u; line += 2u) {
            var pos = 0u; var neg = 0u;
            if (row0 + line < p.m && lo + lane_word < end) {
                let idx = (row0 + line) * p.words + lo + lane_word;
                pos = ap[idx]; neg = an[idx];
            }
            let sidx = slot(line, lane_word);
            amask[sidx] = pos ^ neg; asign[sidx] = neg;
            stage_b(col0, line, lane_word, lo, end);
            stage_b(col0, line + 16u, lane_word, lo, end);
        }
        workgroupBarrier();
        let live = min(end - lo, 32u);
        for (var w = 0u; w < live; w++) {
            let a = slot(id.y, w); let b = slot(id.x, w);
            let bm = vec4u(bmask[b], bmask[b ^ ROW8], bmask[b ^ ROW16], bmask[b ^ ROW24]);
            let bn4 = vec4u(bsign[b], bsign[b ^ ROW8], bsign[b ^ ROW16], bsign[b ^ ROW24]);
            s.r0 += four(amask[a], asign[a], bm, bn4);
            s.r8 += four(amask[a ^ ROW8], asign[a ^ ROW8], bm, bn4);
        }
        // Uniform; no reader of the last slab needs to rendezvous again.
        if (end - lo > 32u) { workgroupBarrier(); }
    }
    return s;
}

fn store_row(r: u32, c: u32, v: vec4i) {
    if (r >= p.m) { return; }
    for (var j = 0u; j < 4u; j++) {
        let col = c + 8u*j;
        if (col < p.n) { dst[r * p.n + col] = v[j]; }
    }
}
fn add_row(r: u32, c: u32, v: vec4i) {
    if (r >= p.m) { return; }
    for (var j = 0u; j < 4u; j++) {
        let col = c + 8u*j;
        if (col < p.n) { atomicAdd(&dst_sum[r * p.n + col], v[j]); }
    }
}

@compute @workgroup_size(8, 8)
fn main_mask2(@builtin(workgroup_id) wg: vec3u, @builtin(local_invocation_id) id: vec3u) {
    let s = accumulate(wg, id, 0u, p.words);
    let r = wg.y * 16u + id.y; let c = wg.x * 32u + id.x;
    store_row(r, c, s.r0); store_row(r + 8u, c, s.r8);
}

@compute @workgroup_size(8, 8)
fn main_mask2_s2(@builtin(workgroup_id) wg: vec3u, @builtin(local_invocation_id) id: vec3u) {
    // Partition whole 32-word slabs; odd last slabs need no padded input buffer.
    let span = ((p.words + 63u) / 64u) * 32u;
    let begin = wg.z * span;
    if (begin >= p.words) { return; } // uniform within the entire workgroup
    let s = accumulate(wg, id, begin, min(begin + span, p.words));
    let r = wg.y * 16u + id.y; let c = wg.x * 32u + id.x;
    add_row(r, c, s.r0); add_row(r + 8u, c, s.r8);
}
