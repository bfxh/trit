/-
由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul/mask2.wgsl 与
crates/trit-gpu/src/matmul/mask2_k16.wgsl 全文生成/核对；不要手改。
证明见 TritFormal.WgslMask2（源级模型），Naga/驱动翻译不在证明范围内。
-/

import Init.Data.String.Legacy

namespace TritFormal.WGSL

def mainMask2Source : String :=
  "// Same four storage planes and parameter block as matmul.wgsl. No repack pass.\n" ++
  "struct Params { m: u32, n: u32, words: u32 }\n" ++
  "@group(0) @binding(0) var<storage, read> ap: array<u32>;\n" ++
  "@group(0) @binding(1) var<storage, read> an: array<u32>;\n" ++
  "@group(0) @binding(2) var<storage, read> bp: array<u32>;\n" ++
  "@group(0) @binding(3) var<storage, read> bn: array<u32>;\n" ++
  "@group(0) @binding(4) var<storage, read_write> dst: array<i32>;\n" ++
  "@group(0) @binding(5) var<uniform> p: Params;\n" ++
  "@group(0) @binding(6) var<storage, read_write> dst_sum: array<atomic<i32>>;\n" ++
  "\n" ++
  "// SoA in shared memory: 2*(16+32)*32 u32 = 12,288 bytes per workgroup.\n" ++
  "var<workgroup> amask: array<u32, 512>;\n" ++
  "var<workgroup> asign: array<u32, 512>;\n" ++
  "var<workgroup> bmask: array<u32, 1024>;\n" ++
  "var<workgroup> bsign: array<u32, 1024>;\n" ++
  "\n" ++
  "// line < 32. Low five bits = column ^ line, high bits = line.\n" ++
  "fn slot(line: u32, word: u32) -> u32 { return (33u * line) ^ word; }\n" ++
  "const ROW8 = 8u * 33u;\n" ++
  "const ROW16 = 16u * 33u;\n" ++
  "const ROW24 = 24u * 33u;\n" ++
  "\n" ++
  "fn stage_b(tile_col: u32, line: u32, w: u32, lo: u32, hi: u32) {\n" ++
  "    var pos = 0u;\n" ++
  "    var neg = 0u;\n" ++
  "    if (tile_col + line < p.n && lo + w < hi) {\n" ++
  "        let idx = (tile_col + line) * p.words + lo + w;\n" ++
  "        pos = bp[idx]; neg = bn[idx];\n" ++
  "    }\n" ++
  "    let s = slot(line, w);\n" ++
  "    bmask[s] = pos ^ neg; bsign[s] = neg;\n" ++
  "}\n" ++
  "\n" ++
  "fn four(a: u32, sign_a: u32, b: vec4u, sign_b: vec4u) -> vec4i {\n" ++
  "    let nonzero = vec4u(a) & b;\n" ++
  "    let opposite = nonzero & (vec4u(sign_a) ^ sign_b);\n" ++
  "    return vec4i(countOneBits(nonzero)) - 2 * vec4i(countOneBits(opposite));\n" ++
  "}\n" ++
  "\n" ++
  "struct Acc { r0: vec4i, r8: vec4i }\n" ++
  "fn accumulate(wg: vec3u, id: vec3u, begin: u32, end: u32) -> Acc {\n" ++
  "    let tid = id.y * 8u + id.x;\n" ++
  "    let lane_word = tid & 31u;\n" ++
  "    let row0 = wg.y * 16u;\n" ++
  "    let col0 = wg.x * 32u;\n" ++
  "    var s: Acc;\n" ++
  "    for (var lo = begin; lo < end; lo += 32u) {\n" ++
  "        // A warp loads one contiguous K row at the target shape. Guard the\n" ++
  "        // storage read itself (select is eager). All lanes reach both barriers.\n" ++
  "        for (var line = tid >> 5u; line < 16u; line += 2u) {\n" ++
  "            var pos = 0u; var neg = 0u;\n" ++
  "            if (row0 + line < p.m && lo + lane_word < end) {\n" ++
  "                let idx = (row0 + line) * p.words + lo + lane_word;\n" ++
  "                pos = ap[idx]; neg = an[idx];\n" ++
  "            }\n" ++
  "            let sidx = slot(line, lane_word);\n" ++
  "            amask[sidx] = pos ^ neg; asign[sidx] = neg;\n" ++
  "            stage_b(col0, line, lane_word, lo, end);\n" ++
  "            stage_b(col0, line + 16u, lane_word, lo, end);\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        let live = min(end - lo, 32u);\n" ++
  "        for (var w = 0u; w < live; w++) {\n" ++
  "            let a = slot(id.y, w); let b = slot(id.x, w);\n" ++
  "            let bm = vec4u(bmask[b], bmask[b ^ ROW8], bmask[b ^ ROW16], bmask[b ^ ROW24]);\n" ++
  "            let bn4 = vec4u(bsign[b], bsign[b ^ ROW8], bsign[b ^ ROW16], bsign[b ^ ROW24]);\n" ++
  "            s.r0 += four(amask[a], asign[a], bm, bn4);\n" ++
  "            s.r8 += four(amask[a ^ ROW8], asign[a ^ ROW8], bm, bn4);\n" ++
  "        }\n" ++
  "        // Uniform; no reader of the last slab needs to rendezvous again.\n" ++
  "        if (end - lo > 32u) { workgroupBarrier(); }\n" ++
  "    }\n" ++
  "    return s;\n" ++
  "}\n" ++
  "\n" ++
  "fn store_row(r: u32, c: u32, v: vec4i) {\n" ++
  "    if (r >= p.m) { return; }\n" ++
  "    for (var j = 0u; j < 4u; j++) {\n" ++
  "        let col = c + 8u*j;\n" ++
  "        if (col < p.n) { dst[r * p.n + col] = v[j]; }\n" ++
  "    }\n" ++
  "}\n" ++
  "fn add_row(r: u32, c: u32, v: vec4i) {\n" ++
  "    if (r >= p.m) { return; }\n" ++
  "    for (var j = 0u; j < 4u; j++) {\n" ++
  "        let col = c + 8u*j;\n" ++
  "        if (col < p.n) { atomicAdd(&dst_sum[r * p.n + col], v[j]); }\n" ++
  "    }\n" ++
  "}\n" ++
  "\n" ++
  "@compute @workgroup_size(8, 8)\n" ++
  "fn main_mask2(@builtin(workgroup_id) wg: vec3u, @builtin(local_invocation_id) id: vec3u) {\n" ++
  "    let s = accumulate(wg, id, 0u, p.words);\n" ++
  "    let r = wg.y * 16u + id.y; let c = wg.x * 32u + id.x;\n" ++
  "    store_row(r, c, s.r0); store_row(r + 8u, c, s.r8);\n" ++
  "}\n" ++
  "\n" ++
  "@compute @workgroup_size(8, 8)\n" ++
  "fn main_mask2_s2(@builtin(workgroup_id) wg: vec3u, @builtin(local_invocation_id) id: vec3u) {\n" ++
  "    // Partition whole 32-word slabs; odd last slabs need no padded input buffer.\n" ++
  "    let span = ((p.words + 63u) / 64u) * 32u;\n" ++
  "    let begin = wg.z * span;\n" ++
  "    if (begin >= p.words) { return; } // uniform within the entire workgroup\n" ++
  "    let s = accumulate(wg, id, begin, min(begin + span, p.words));\n" ++
  "    let r = wg.y * 16u + id.y; let c = wg.x * 32u + id.x;\n" ++
  "    add_row(r, c, s.r0); add_row(r + 8u, c, s.r8);\n" ++
  "}\n" ++
  ""

def mainMask2K16Source : String :=
  "// Suffix to mask2.wgsl. Keep its bind declarations, four(), Acc and both row\n" ++
  "// stores verbatim. K32 is still compiled from its original, unmodified module.\n" ++
  "const K16 = 16u;\n" ++
  "var<workgroup> ma16: array<u32, 256>; // 16 rows x 16 words\n" ++
  "var<workgroup> sa16: array<u32, 256>;\n" ++
  "var<workgroup> mb16: array<u32, 512>; // 32 columns x 16 words\n" ++
  "var<workgroup> sb16: array<u32, 512>;\n" ++
  "\n" ++
  "// Only the low FOUR bits of the word offset may be permuted. In particular\n" ++
  "// (17*line)^w is NOT the layout: line=16 must start at slot 256, not 272.\n" ++
  "fn slot16(line: u32, w: u32) -> u32 {\n" ++
  "    return (line << 4u) | (w ^ (line & 15u));\n" ++
  "}\n" ++
  "// When base line = local x or y (0..7), the following XORs select alternate\n" ++
  "// lines for the same w. Their shifted and low-nibble terms are disjoint.\n" ++
  "const BIAS8  = (8u  << 4u) | (8u  & 15u);\n" ++
  "const BIAS16 = (16u << 4u) | (16u & 15u);\n" ++
  "const BIAS24 = (24u << 4u) | (24u & 15u);\n" ++
  "\n" ++
  "fn stage_b16(tile_col: u32, line: u32, w: u32, lo: u32, hi: u32) {\n" ++
  "    var pos = 0u; var neg = 0u;\n" ++
  "    if (tile_col + line < p.n && lo + w < hi) {\n" ++
  "        let idx = (tile_col + line) * p.words + lo + w;\n" ++
  "        pos = bp[idx]; neg = bn[idx];\n" ++
  "    }\n" ++
  "    let t = slot16(line, w);\n" ++
  "    mb16[t] = pos ^ neg; sb16[t] = neg;\n" ++
  "}\n" ++
  "\n" ++
  "fn accumulate16(wg: vec3u, id: vec3u, begin: u32, end: u32) -> Acc {\n" ++
  "    let tid = id.y * 8u + id.x;\n" ++
  "    let lane_word = tid & 15u;\n" ++
  "    let row0 = wg.y * 16u; let col0 = wg.x * 32u;\n" ++
  "    var s: Acc;\n" ++
  "    for (var lo = begin; lo < end; lo += K16) {\n" ++
  "        // 64 invocations fill four 16-word lines per iteration, no duplicate\n" ++
  "        // writes. A 32-lane warp now covers two half-rows instead of one row.\n" ++
  "        for (var line = tid >> 4u; line < 16u; line += 4u) {\n" ++
  "            var pos = 0u; var neg = 0u;\n" ++
  "            if (row0 + line < p.m && lo + lane_word < end) {\n" ++
  "                let idx = (row0 + line) * p.words + lo + lane_word;\n" ++
  "                pos = ap[idx]; neg = an[idx];\n" ++
  "            }\n" ++
  "            let t = slot16(line, lane_word);\n" ++
  "            ma16[t] = pos ^ neg; sa16[t] = neg;\n" ++
  "            stage_b16(col0, line, lane_word, lo, end);\n" ++
  "            stage_b16(col0, line + 16u, lane_word, lo, end);\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        let live = min(end - lo, K16);\n" ++
  "        for (var w = 0u; w < live; w++) {\n" ++
  "            let a = slot16(id.y, w); let b = slot16(id.x, w);\n" ++
  "            let bm = vec4u(mb16[b], mb16[b ^ BIAS8], mb16[b ^ BIAS16], mb16[b ^ BIAS24]);\n" ++
  "            let bn4 = vec4u(sb16[b], sb16[b ^ BIAS8], sb16[b ^ BIAS16], sb16[b ^ BIAS24]);\n" ++
  "            s.r0 += four(ma16[a], sa16[a], bm, bn4);\n" ++
  "            s.r8 += four(ma16[a ^ BIAS8], sa16[a ^ BIAS8], bm, bn4);\n" ++
  "        }\n" ++
  "        if (end - lo > K16) { workgroupBarrier(); }\n" ++
  "    }\n" ++
  "    return s;\n" ++
  "}\n" ++
  "\n" ++
  "@compute @workgroup_size(8, 8)\n" ++
  "fn main_mask2_k16(@builtin(workgroup_id) wg: vec3u, @builtin(local_invocation_id) id: vec3u) {\n" ++
  "    let s = accumulate16(wg, id, 0u, p.words);\n" ++
  "    let r = wg.y * 16u + id.y; let c = wg.x * 32u + id.x;\n" ++
  "    store_row(r, c, s.r0); store_row(r + 8u, c, s.r8);\n" ++
  "}\n" ++
  "\n" ++
  "@compute @workgroup_size(8, 8)\n" ++
  "fn main_mask2_k16_s2(@builtin(workgroup_id) wg: vec3u, @builtin(local_invocation_id) id: vec3u) {\n" ++
  "    // Intentionally retain K32's word ranges, including on ragged shapes.\n" ++
  "    // Re-balancing the slices here would introduce a second experimental knob.\n" ++
  "    let span = ((p.words + 63u) / 64u) * 32u;\n" ++
  "    let begin = wg.z * span;\n" ++
  "    if (begin >= p.words) { return; }\n" ++
  "    let s = accumulate16(wg, id, begin, min(begin + span, p.words));\n" ++
  "    let r = wg.y * 16u + id.y; let c = wg.x * 32u + id.x;\n" ++
  "    add_row(r, c, s.r0); add_row(r + 8u, c, s.r8);\n" ++
  "}\n" ++
  ""

end TritFormal.WGSL
