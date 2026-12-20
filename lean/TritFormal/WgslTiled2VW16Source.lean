/-
由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul.wgsl 的
`const V_TILE` 到 main_tiled2v 与 `const W16_WORDS` 到 main_tiled2w16
结束片段生成/核对；不要手改。
证明见 TritFormal.WgslTiled2VW16（源级模型），Naga/驱动翻译不在证明范围内。
-/

import Init.Data.String.Legacy

namespace TritFormal.WGSL

def mainTiled2VSource : String :=
  "const V_TILE: u32 = 16u;\n" ++
  "const V_WORDS: u32 = 8u;\n" ++
  "\n" ++
  "var<workgroup> v_a: array<vec2<u32>, 128>;\n" ++
  "var<workgroup> v_b: array<vec2<u32>, 128>;\n" ++
  "\n" ++
  "@compute @workgroup_size(8, 8)\n" ++
  "fn main_tiled2v(\n" ++
  "    @builtin(workgroup_id) wg: vec3<u32>,\n" ++
  "    @builtin(local_invocation_id) lid: vec3<u32>,\n" ++
  ") {\n" ++
  "    let row_base = wg.y * V_TILE;\n" ++
  "    let col_base = wg.x * V_TILE;\n" ++
  "    let r0 = lid.y * 2u;\n" ++
  "    let c0 = lid.x * 2u;\n" ++
  "    let idx = lid.y * 8u + lid.x;\n" ++
  "    var s00 = 0;\n" ++
  "    var s01 = 0;\n" ++
  "    var s10 = 0;\n" ++
  "    var s11 = 0;\n" ++
  "    let word_tiles = (params.words + V_WORDS - 1u) / V_WORDS;\n" ++
  "    for (var chunk = 0u; chunk < word_tiles; chunk = chunk + 1u) {\n" ++
  "        // 64 线程 × 2 槽 = 128 = 16 行/列 × 8 word。\n" ++
  "        for (var t = 0u; t < 2u; t = t + 1u) {\n" ++
  "            let slot = idx + t * 64u;\n" ++
  "            let line = slot / V_WORDS;\n" ++
  "            let word = chunk * V_WORDS + slot % V_WORDS;\n" ++
  "            let ok_a = row_base + line < params.m && word < params.words;\n" ++
  "            let ok_b = col_base + line < params.n && word < params.words;\n" ++
  "            // 显式 guard：select 会先求值两分支，尾行/尾块仍会越界读全局缓冲。\n" ++
  "            if (ok_a) {\n" ++
  "                v_a[slot] = vec2<u32>(\n" ++
  "                    a_pos[(row_base + line) * params.words + word],\n" ++
  "                    a_neg[(row_base + line) * params.words + word],\n" ++
  "                );\n" ++
  "            } else {\n" ++
  "                v_a[slot] = vec2<u32>(0u, 0u);\n" ++
  "            }\n" ++
  "            if (ok_b) {\n" ++
  "                v_b[slot] = vec2<u32>(\n" ++
  "                    b_pos[(col_base + line) * params.words + word],\n" ++
  "                    b_neg[(col_base + line) * params.words + word],\n" ++
  "                );\n" ++
  "            } else {\n" ++
  "                v_b[slot] = vec2<u32>(0u, 0u);\n" ++
  "            }\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        for (var w = 0u; w < V_WORDS; w = w + 1u) {\n" ++
  "            let a0 = v_a[r0 * V_WORDS + w];\n" ++
  "            let a1 = v_a[(r0 + 1u) * V_WORDS + w];\n" ++
  "            let b0 = v_b[c0 * V_WORDS + w];\n" ++
  "            let b1 = v_b[(c0 + 1u) * V_WORDS + w];\n" ++
  "            s00 = s00 + i32(countOneBits(a0.x & b0.x)) + i32(countOneBits(a0.y & b0.y))\n" ++
  "                - i32(countOneBits(a0.x & b0.y)) - i32(countOneBits(a0.y & b0.x));\n" ++
  "            s01 = s01 + i32(countOneBits(a0.x & b1.x)) + i32(countOneBits(a0.y & b1.y))\n" ++
  "                - i32(countOneBits(a0.x & b1.y)) - i32(countOneBits(a0.y & b1.x));\n" ++
  "            s10 = s10 + i32(countOneBits(a1.x & b0.x)) + i32(countOneBits(a1.y & b0.y))\n" ++
  "                - i32(countOneBits(a1.x & b0.y)) - i32(countOneBits(a1.y & b0.x));\n" ++
  "            s11 = s11 + i32(countOneBits(a1.x & b1.x)) + i32(countOneBits(a1.y & b1.y))\n" ++
  "                - i32(countOneBits(a1.x & b1.y)) - i32(countOneBits(a1.y & b1.x));\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "    }\n" ++
  "    let row0 = row_base + r0;\n" ++
  "    let col0 = col_base + c0;\n" ++
  "    if (row0 < params.m && col0 < params.n) {\n" ++
  "        out[row0 * params.n + col0] = s00;\n" ++
  "    }\n" ++
  "    if (row0 < params.m && col0 + 1u < params.n) {\n" ++
  "        out[row0 * params.n + col0 + 1u] = s01;\n" ++
  "    }\n" ++
  "    if (row0 + 1u < params.m && col0 < params.n) {\n" ++
  "        out[(row0 + 1u) * params.n + col0] = s10;\n" ++
  "    }\n" ++
  "    if (row0 + 1u < params.m && col0 + 1u < params.n) {\n" ++
  "        out[(row0 + 1u) * params.n + col0 + 1u] = s11;\n" ++
  "    }\n" ++
  "}"

def mainTiled2W16Source : String :=
  "const W16_WORDS: u32 = 16u;\n" ++
  "\n" ++
  "var<workgroup> w16_ap: array<u32, 256>;\n" ++
  "var<workgroup> w16_an: array<u32, 256>;\n" ++
  "var<workgroup> w16_bp: array<u32, 256>;\n" ++
  "var<workgroup> w16_bn: array<u32, 256>;\n" ++
  "\n" ++
  "@compute @workgroup_size(8, 8)\n" ++
  "fn main_tiled2w16(\n" ++
  "    @builtin(workgroup_id) wg: vec3<u32>,\n" ++
  "    @builtin(local_invocation_id) lid: vec3<u32>,\n" ++
  ") {\n" ++
  "    let row_base = wg.y * 16u;\n" ++
  "    let col_base = wg.x * 16u;\n" ++
  "    let r0 = lid.y * 2u;\n" ++
  "    let c0 = lid.x * 2u;\n" ++
  "    let idx = lid.y * 8u + lid.x;\n" ++
  "    var s00 = 0;\n" ++
  "    var s01 = 0;\n" ++
  "    var s10 = 0;\n" ++
  "    var s11 = 0;\n" ++
  "    let word_tiles = (params.words + W16_WORDS - 1u) / W16_WORDS;\n" ++
  "    for (var chunk = 0u; chunk < word_tiles; chunk = chunk + 1u) {\n" ++
  "        // 64 线程 × 4 槽 = 256 = 16 行/列 × 16 word。\n" ++
  "        for (var t = 0u; t < 4u; t = t + 1u) {\n" ++
  "            let slot = idx + t * 64u;\n" ++
  "            let line = slot / W16_WORDS;\n" ++
  "            let word = chunk * W16_WORDS + slot % W16_WORDS;\n" ++
  "            let ok_a = row_base + line < params.m && word < params.words;\n" ++
  "            let ok_b = col_base + line < params.n && word < params.words;\n" ++
  "            // 显式 guard：select 会先求值两分支，尾行/尾块仍会越界读全局缓冲。\n" ++
  "            if (ok_a) {\n" ++
  "                w16_ap[slot] = a_pos[(row_base + line) * params.words + word];\n" ++
  "                w16_an[slot] = a_neg[(row_base + line) * params.words + word];\n" ++
  "            } else {\n" ++
  "                w16_ap[slot] = 0u;\n" ++
  "                w16_an[slot] = 0u;\n" ++
  "            }\n" ++
  "            if (ok_b) {\n" ++
  "                w16_bp[slot] = b_pos[(col_base + line) * params.words + word];\n" ++
  "                w16_bn[slot] = b_neg[(col_base + line) * params.words + word];\n" ++
  "            } else {\n" ++
  "                w16_bp[slot] = 0u;\n" ++
  "                w16_bn[slot] = 0u;\n" ++
  "            }\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        for (var w = 0u; w < W16_WORDS; w = w + 1u) {\n" ++
  "            let a0p = w16_ap[r0 * W16_WORDS + w];\n" ++
  "            let a0n = w16_an[r0 * W16_WORDS + w];\n" ++
  "            let a1p = w16_ap[(r0 + 1u) * W16_WORDS + w];\n" ++
  "            let a1n = w16_an[(r0 + 1u) * W16_WORDS + w];\n" ++
  "            let b0p = w16_bp[c0 * W16_WORDS + w];\n" ++
  "            let b0n = w16_bn[c0 * W16_WORDS + w];\n" ++
  "            let b1p = w16_bp[(c0 + 1u) * W16_WORDS + w];\n" ++
  "            let b1n = w16_bn[(c0 + 1u) * W16_WORDS + w];\n" ++
  "            s00 = s00 + i32(countOneBits(a0p & b0p)) + i32(countOneBits(a0n & b0n)) - i32(countOneBits(a0p & b0n)) - i32(countOneBits(a0n & b0p));\n" ++
  "            s01 = s01 + i32(countOneBits(a0p & b1p)) + i32(countOneBits(a0n & b1n)) - i32(countOneBits(a0p & b1n)) - i32(countOneBits(a0n & b1p));\n" ++
  "            s10 = s10 + i32(countOneBits(a1p & b0p)) + i32(countOneBits(a1n & b0n)) - i32(countOneBits(a1p & b0n)) - i32(countOneBits(a1n & b0p));\n" ++
  "            s11 = s11 + i32(countOneBits(a1p & b1p)) + i32(countOneBits(a1n & b1n)) - i32(countOneBits(a1p & b1n)) - i32(countOneBits(a1n & b1p));\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "    }\n" ++
  "    let row0 = row_base + r0;\n" ++
  "    let col0 = col_base + c0;\n" ++
  "    if (row0 < params.m && col0 < params.n) {\n" ++
  "        out[row0 * params.n + col0] = s00;\n" ++
  "    }\n" ++
  "    if (row0 < params.m && col0 + 1u < params.n) {\n" ++
  "        out[row0 * params.n + col0 + 1u] = s01;\n" ++
  "    }\n" ++
  "    if (row0 + 1u < params.m && col0 < params.n) {\n" ++
  "        out[(row0 + 1u) * params.n + col0] = s10;\n" ++
  "    }\n" ++
  "    if (row0 + 1u < params.m && col0 + 1u < params.n) {\n" ++
  "        out[(row0 + 1u) * params.n + col0 + 1u] = s11;\n" ++
  "    }\n" ++
  "}"

end TritFormal.WGSL
