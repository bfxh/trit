// Suffix to mask2.wgsl. Keep its bind declarations, four(), Acc and both row
// stores verbatim. K32 is still compiled from its original, unmodified module.
const K16 = 16u;
var<workgroup> ma16: array<u32, 256>; // 16 rows x 16 words
var<workgroup> sa16: array<u32, 256>;
var<workgroup> mb16: array<u32, 512>; // 32 columns x 16 words
var<workgroup> sb16: array<u32, 512>;

// Only the low FOUR bits of the word offset may be permuted. In particular
// (17*line)^w is NOT the layout: line=16 must start at slot 256, not 272.
fn slot16(line: u32, w: u32) -> u32 {
    return (line << 4u) | (w ^ (line & 15u));
}
// When base line = local x or y (0..7), the following XORs select alternate
// lines for the same w. Their shifted and low-nibble terms are disjoint.
const BIAS8  = (8u  << 4u) | (8u  & 15u);
const BIAS16 = (16u << 4u) | (16u & 15u);
const BIAS24 = (24u << 4u) | (24u & 15u);

fn stage_b16(tile_col: u32, line: u32, w: u32, lo: u32, hi: u32) {
    var pos = 0u; var neg = 0u;
    if (tile_col + line < p.n && lo + w < hi) {
        let idx = (tile_col + line) * p.words + lo + w;
        pos = bp[idx]; neg = bn[idx];
    }
    let t = slot16(line, w);
    mb16[t] = pos ^ neg; sb16[t] = neg;
}

fn accumulate16(wg: vec3u, id: vec3u, begin: u32, end: u32) -> Acc {
    let tid = id.y * 8u + id.x;
    let lane_word = tid & 15u;
    let row0 = wg.y * 16u; let col0 = wg.x * 32u;
    var s: Acc;
    for (var lo = begin; lo < end; lo += K16) {
        // 64 invocations fill four 16-word lines per iteration, no duplicate
        // writes. A 32-lane warp now covers two half-rows instead of one row.
        for (var line = tid >> 4u; line < 16u; line += 4u) {
            var pos = 0u; var neg = 0u;
            if (row0 + line < p.m && lo + lane_word < end) {
                let idx = (row0 + line) * p.words + lo + lane_word;
                pos = ap[idx]; neg = an[idx];
            }
            let t = slot16(line, lane_word);
            ma16[t] = pos ^ neg; sa16[t] = neg;
            stage_b16(col0, line, lane_word, lo, end);
            stage_b16(col0, line + 16u, lane_word, lo, end);
        }
        workgroupBarrier();
        let live = min(end - lo, K16);
        for (var w = 0u; w < live; w++) {
            let a = slot16(id.y, w); let b = slot16(id.x, w);
            let bm = vec4u(mb16[b], mb16[b ^ BIAS8], mb16[b ^ BIAS16], mb16[b ^ BIAS24]);
            let bn4 = vec4u(sb16[b], sb16[b ^ BIAS8], sb16[b ^ BIAS16], sb16[b ^ BIAS24]);
            s.r0 += four(ma16[a], sa16[a], bm, bn4);
            s.r8 += four(ma16[a ^ BIAS8], sa16[a ^ BIAS8], bm, bn4);
        }
        if (end - lo > K16) { workgroupBarrier(); }
    }
    return s;
}

@compute @workgroup_size(8, 8)
fn main_mask2_k16(@builtin(workgroup_id) wg: vec3u, @builtin(local_invocation_id) id: vec3u) {
    let s = accumulate16(wg, id, 0u, p.words);
    let r = wg.y * 16u + id.y; let c = wg.x * 32u + id.x;
    store_row(r, c, s.r0); store_row(r + 8u, c, s.r8);
}

@compute @workgroup_size(8, 8)
fn main_mask2_k16_s2(@builtin(workgroup_id) wg: vec3u, @builtin(local_invocation_id) id: vec3u) {
    // Intentionally retain K32's word ranges, including on ragged shapes.
    // Re-balancing the slices here would introduce a second experimental knob.
    let span = ((p.words + 63u) / 64u) * 32u;
    let begin = wg.z * span;
    if (begin >= p.words) { return; }
    let s = accumulate16(wg, id, begin, min(begin + span, p.words));
    let r = wg.y * 16u + id.y; let c = wg.x * 32u + id.x;
    add_row(r, c, s.r0); add_row(r + 8u, c, s.r8);
}
