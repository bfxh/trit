/-
由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul.wgsl 的
`const SLICES` 到 main_splitk 结束片段生成/核对；
不要手改。证明见 TritFormal.WgslSplitK（源级模型），Naga/驱动翻译不在证明范围内。
-/

import Init.Data.String.Legacy

namespace TritFormal.WGSL

def mainSplitkSource : String :=
  "const SLICES: u32 = 4u;\n" ++
  "\n" ++
  "@group(0) @binding(6) var<storage, read_write> out_atomic: array<atomic<i32>>;\n" ++
  "\n" ++
  "var<workgroup> k_ap: array<u32, 144>;\n" ++
  "var<workgroup> k_an: array<u32, 144>;\n" ++
  "var<workgroup> k_bp: array<u32, 144>;\n" ++
  "var<workgroup> k_bn: array<u32, 144>;\n" ++
  "\n" ++
  "@compute @workgroup_size(8, 8)\n" ++
  "fn main_splitk(\n" ++
  "    @builtin(workgroup_id) wg: vec3<u32>,\n" ++
  "    @builtin(local_invocation_id) lid: vec3<u32>,\n" ++
  ") {\n" ++
  "    let row_base = wg.y * 16u;\n" ++
  "    let col_base = wg.x * 16u;\n" ++
  "    let r0 = lid.y * 2u;\n" ++
  "    let c0 = lid.x * 2u;\n" ++
  "    let idx = lid.y * 8u + lid.x;\n" ++
  "    let words_per_slice = (params.words + SLICES - 1u) / SLICES;\n" ++
  "    let word_start = wg.z * words_per_slice;\n" ++
  "    let word_end = min(word_start + words_per_slice, params.words);\n" ++
  "    var s00 = 0;\n" ++
  "    var s01 = 0;\n" ++
  "    var s10 = 0;\n" ++
  "    var s11 = 0;\n" ++
  "    var first = word_start;\n" ++
  "    while (first < word_end) {\n" ++
  "        let chunk_end = min(first + 8u, word_end);\n" ++
  "        for (var t = 0u; t < 2u; t = t + 1u) {\n" ++
  "            let slot = idx + t * 64u;\n" ++
  "            let line = slot / 8u;\n" ++
  "            let word = first + slot % 8u;\n" ++
  "            let ok_a = row_base + line < params.m && word < chunk_end;\n" ++
  "            let ok_b = col_base + line < params.n && word < chunk_end;\n" ++
  "            // 显式 guard：select 会先求值两分支，尾行/尾块仍会越界读全局缓冲。\n" ++
  "            if (ok_a) {\n" ++
  "                k_ap[(slot / 8u) * 9u + slot % 8u] = a_pos[(row_base + line) * params.words + word];\n" ++
  "                k_an[(slot / 8u) * 9u + slot % 8u] = a_neg[(row_base + line) * params.words + word];\n" ++
  "            } else {\n" ++
  "                k_ap[(slot / 8u) * 9u + slot % 8u] = 0u;\n" ++
  "                k_an[(slot / 8u) * 9u + slot % 8u] = 0u;\n" ++
  "            }\n" ++
  "            if (ok_b) {\n" ++
  "                k_bp[(slot / 8u) * 9u + slot % 8u] = b_pos[(col_base + line) * params.words + word];\n" ++
  "                k_bn[(slot / 8u) * 9u + slot % 8u] = b_neg[(col_base + line) * params.words + word];\n" ++
  "            } else {\n" ++
  "                k_bp[(slot / 8u) * 9u + slot % 8u] = 0u;\n" ++
  "                k_bn[(slot / 8u) * 9u + slot % 8u] = 0u;\n" ++
  "            }\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        for (var w = 0u; w < 8u; w = w + 1u) {\n" ++
  "            if (first + w >= chunk_end) {\n" ++
  "                break;\n" ++
  "            }\n" ++
  "            let a0p = k_ap[r0 * 9u + w];\n" ++
  "            let a0n = k_an[r0 * 9u + w];\n" ++
  "            let a1p = k_ap[(r0 + 1u) * 9u + w];\n" ++
  "            let a1n = k_an[(r0 + 1u) * 9u + w];\n" ++
  "            let b0p = k_bp[c0 * 9u + w];\n" ++
  "            let b0n = k_bn[c0 * 9u + w];\n" ++
  "            let b1p = k_bp[(c0 + 1u) * 9u + w];\n" ++
  "            let b1n = k_bn[(c0 + 1u) * 9u + w];\n" ++
  "            s00 = s00 + i32(countOneBits(a0p & b0p)) + i32(countOneBits(a0n & b0n)) - i32(countOneBits((a0p & b0n) | (a0n & b0p)));\n" ++
  "            s01 = s01 + i32(countOneBits(a0p & b1p)) + i32(countOneBits(a0n & b1n)) - i32(countOneBits((a0p & b1n) | (a0n & b1p)));\n" ++
  "            s10 = s10 + i32(countOneBits(a1p & b0p)) + i32(countOneBits(a1n & b0n)) - i32(countOneBits((a1p & b0n) | (a1n & b0p)));\n" ++
  "            s11 = s11 + i32(countOneBits(a1p & b1p)) + i32(countOneBits(a1n & b1n)) - i32(countOneBits((a1p & b1n) | (a1n & b1p)));\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        first = chunk_end;\n" ++
  "    }\n" ++
  "    let row0 = row_base + r0;\n" ++
  "    let col0 = col_base + c0;\n" ++
  "    if (row0 < params.m && col0 < params.n) {\n" ++
  "        atomicAdd(&out_atomic[row0 * params.n + col0], s00);\n" ++
  "    }\n" ++
  "    if (row0 < params.m && col0 + 1u < params.n) {\n" ++
  "        atomicAdd(&out_atomic[row0 * params.n + col0 + 1u], s01);\n" ++
  "    }\n" ++
  "    if (row0 + 1u < params.m && col0 < params.n) {\n" ++
  "        atomicAdd(&out_atomic[(row0 + 1u) * params.n + col0], s10);\n" ++
  "    }\n" ++
  "    if (row0 + 1u < params.m && col0 + 1u < params.n) {\n" ++
  "        atomicAdd(&out_atomic[(row0 + 1u) * params.n + col0 + 1u], s11);\n" ++
  "    }\n" ++
  "}"

end TritFormal.WGSL
