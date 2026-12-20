/-
由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul.wgsl 的
main_tiled2（@compute 起）与 const T4 到 main_tiled4 结束片段生成/核对；
不要手改。
证明见 TritFormal.WgslTiled24（源级模型），Naga/驱动翻译不在证明范围内。
-/

import Init.Data.String.Legacy

namespace TritFormal.WGSL

def mainTiled2Source : String :=
  "@compute @workgroup_size(8, 8)\n" ++
  "fn main_tiled2(\n" ++
  "    @builtin(workgroup_id) wg: vec3<u32>,\n" ++
  "    @builtin(local_invocation_id) lid: vec3<u32>,\n" ++
  ") {\n" ++
  "    // 每 workgroup 覆盖一个 16×16 输出 tile：基址必须来自 workgroup 号，\n" ++
  "    // 不能用 global_invocation_id（那是线程号，乘 16 会让相邻组互相覆盖输出）。\n" ++
  "    let row_base = wg.y * 16u;\n" ++
  "    let col_base = wg.x * 16u;\n" ++
  "    let r0 = lid.y * 2u;\n" ++
  "    let c0 = lid.x * 2u;\n" ++
  "    let idx = lid.y * 8u + lid.x;\n" ++
  "    var s00 = 0;\n" ++
  "    var s01 = 0;\n" ++
  "    var s10 = 0;\n" ++
  "    var s11 = 0;\n" ++
  "    let word_tiles = (params.words + TILED_WORDS - 1u) / TILED_WORDS;\n" ++
  "    for (var chunk = 0u; chunk < word_tiles; chunk = chunk + 1u) {\n" ++
  "        // `select` 会先求值两个分支，尾行/尾块仍会越界读全局缓冲；这里与 main_tiled\n" ++
  "        // 对齐，改成显式 guard 分支（对应 Lean 模型 `TritFormal.WGSL.loadWord`）。\n" ++
  "        let s1 = idx;\n" ++
  "        let s2 = idx + 64u;\n" ++
  "        let ar1 = s1 / 8u;\n" ++
  "        let aw1 = chunk * TILED_WORDS + s1 % 8u;\n" ++
  "        let ar2 = s2 / 8u;\n" ++
  "        let aw2 = chunk * TILED_WORDS + s2 % 8u;\n" ++
  "        if (row_base + ar1 < params.m && aw1 < params.words) {\n" ++
  "            tile_ap[(s1 / 8u) * 9u + s1 % 8u] = a_pos[(row_base + ar1) * params.words + aw1];\n" ++
  "            tile_an[(s1 / 8u) * 9u + s1 % 8u] = a_neg[(row_base + ar1) * params.words + aw1];\n" ++
  "        } else {\n" ++
  "            tile_ap[(s1 / 8u) * 9u + s1 % 8u] = 0u;\n" ++
  "            tile_an[(s1 / 8u) * 9u + s1 % 8u] = 0u;\n" ++
  "        }\n" ++
  "        if (row_base + ar2 < params.m && aw2 < params.words) {\n" ++
  "            tile_ap[(s2 / 8u) * 9u + s2 % 8u] = a_pos[(row_base + ar2) * params.words + aw2];\n" ++
  "            tile_an[(s2 / 8u) * 9u + s2 % 8u] = a_neg[(row_base + ar2) * params.words + aw2];\n" ++
  "        } else {\n" ++
  "            tile_ap[(s2 / 8u) * 9u + s2 % 8u] = 0u;\n" ++
  "            tile_an[(s2 / 8u) * 9u + s2 % 8u] = 0u;\n" ++
  "        }\n" ++
  "        let bc1 = col_base + (s1 / 8u);\n" ++
  "        let bw1 = chunk * TILED_WORDS + s1 % 8u;\n" ++
  "        let bc2 = col_base + (s2 / 8u);\n" ++
  "        let bw2 = chunk * TILED_WORDS + s2 % 8u;\n" ++
  "        if (bc1 < params.n && bw1 < params.words) {\n" ++
  "            tile_bp[(s1 / 8u) * 9u + s1 % 8u] = b_pos[(bc1) * params.words + bw1];\n" ++
  "            tile_bn[(s1 / 8u) * 9u + s1 % 8u] = b_neg[(bc1) * params.words + bw1];\n" ++
  "        } else {\n" ++
  "            tile_bp[(s1 / 8u) * 9u + s1 % 8u] = 0u;\n" ++
  "            tile_bn[(s1 / 8u) * 9u + s1 % 8u] = 0u;\n" ++
  "        }\n" ++
  "        if (bc2 < params.n && bw2 < params.words) {\n" ++
  "            tile_bp[(s2 / 8u) * 9u + s2 % 8u] = b_pos[(bc2) * params.words + bw2];\n" ++
  "            tile_bn[(s2 / 8u) * 9u + s2 % 8u] = b_neg[(bc2) * params.words + bw2];\n" ++
  "        } else {\n" ++
  "            tile_bp[(s2 / 8u) * 9u + s2 % 8u] = 0u;\n" ++
  "            tile_bn[(s2 / 8u) * 9u + s2 % 8u] = 0u;\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        for (var w = 0u; w < TILED_WORDS; w = w + 1u) {\n" ++
  "            let a0p = tile_ap[r0 * 9u + w];\n" ++
  "            let a0n = tile_an[r0 * 9u + w];\n" ++
  "            let a1p = tile_ap[(r0 + 1u) * 9u + w];\n" ++
  "            let a1n = tile_an[(r0 + 1u) * 9u + w];\n" ++
  "            let b0p = tile_bp[c0 * 9u + w];\n" ++
  "            let b0n = tile_bn[c0 * 9u + w];\n" ++
  "            let b1p = tile_bp[(c0 + 1u) * 9u + w];\n" ++
  "            let b1n = tile_bn[(c0 + 1u) * 9u + w];\n" ++
  "            s00 = s00 + i32(countOneBits(a0p & b0p)) + i32(countOneBits(a0n & b0n))\n" ++
  "                - i32(countOneBits(a0p & b0n)) - i32(countOneBits(a0n & b0p));\n" ++
  "            s01 = s01 + i32(countOneBits(a0p & b1p)) + i32(countOneBits(a0n & b1n))\n" ++
  "                - i32(countOneBits(a0p & b1n)) - i32(countOneBits(a0n & b1p));\n" ++
  "            s10 = s10 + i32(countOneBits(a1p & b0p)) + i32(countOneBits(a1n & b0n))\n" ++
  "                - i32(countOneBits(a1p & b0n)) - i32(countOneBits(a1n & b0p));\n" ++
  "            s11 = s11 + i32(countOneBits(a1p & b1p)) + i32(countOneBits(a1n & b1n))\n" ++
  "                - i32(countOneBits(a1p & b1n)) - i32(countOneBits(a1n & b1p));\n" ++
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

def mainTiled4Source : String :=
  "const T4: u32 = 32u;\n" ++
  "const T4_WORDS: u32 = 8u;\n" ++
  "\n" ++
  "var<workgroup> t4_ap: array<u32, 288>;\n" ++
  "var<workgroup> t4_an: array<u32, 288>;\n" ++
  "var<workgroup> t4_bp: array<u32, 288>;\n" ++
  "var<workgroup> t4_bn: array<u32, 288>;\n" ++
  "\n" ++
  "@compute @workgroup_size(8, 8)\n" ++
  "fn main_tiled4(\n" ++
  "    @builtin(workgroup_id) wg: vec3<u32>,\n" ++
  "    @builtin(local_invocation_id) lid: vec3<u32>,\n" ++
  ") {\n" ++
  "    let row_base = wg.y * T4;\n" ++
  "    let col_base = wg.x * T4;\n" ++
  "    let r0 = lid.y * 4u;\n" ++
  "    let c0 = lid.x * 4u;\n" ++
  "    let idx = lid.y * 8u + lid.x;\n" ++
  "    var s00 = 0; var s01 = 0; var s02 = 0; var s03 = 0;\n" ++
  "    var s10 = 0; var s11 = 0; var s12 = 0; var s13 = 0;\n" ++
  "    var s20 = 0; var s21 = 0; var s22 = 0; var s23 = 0;\n" ++
  "    var s30 = 0; var s31 = 0; var s32 = 0; var s33 = 0;\n" ++
  "    let word_tiles = (params.words + T4_WORDS - 1u) / T4_WORDS;\n" ++
  "    for (var chunk = 0u; chunk < word_tiles; chunk = chunk + 1u) {\n" ++
  "        // 64 线程 × 4 槽 = 256 = 32 行/列 × 8 word。\n" ++
  "        // `select` 会先求值两个分支，尾行/尾块仍会越界读全局缓冲；改成显式 guard\n" ++
  "        // 分支（对应 Lean 模型 `TritFormal.WGSL.loadWord`）。\n" ++
  "        for (var t = 0u; t < 4u; t = t + 1u) {\n" ++
  "            let slot = idx + t * 64u;\n" ++
  "            let line = slot / T4_WORDS;\n" ++
  "            let word = chunk * T4_WORDS + slot % T4_WORDS;\n" ++
  "            let shared_slot = (slot / 8u) * 9u + slot % 8u;\n" ++
  "            if (row_base + line < params.m && word < params.words) {\n" ++
  "                t4_ap[shared_slot] = a_pos[(row_base + line) * params.words + word];\n" ++
  "                t4_an[shared_slot] = a_neg[(row_base + line) * params.words + word];\n" ++
  "            } else {\n" ++
  "                t4_ap[shared_slot] = 0u;\n" ++
  "                t4_an[shared_slot] = 0u;\n" ++
  "            }\n" ++
  "            if (col_base + line < params.n && word < params.words) {\n" ++
  "                t4_bp[shared_slot] = b_pos[(col_base + line) * params.words + word];\n" ++
  "                t4_bn[shared_slot] = b_neg[(col_base + line) * params.words + word];\n" ++
  "            } else {\n" ++
  "                t4_bp[shared_slot] = 0u;\n" ++
  "                t4_bn[shared_slot] = 0u;\n" ++
  "            }\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        for (var w = 0u; w < T4_WORDS; w = w + 1u) {\n" ++
  "            let a0p = t4_ap[(r0 + 0u) * 9u + w];\n" ++
  "            let a0n = t4_an[(r0 + 0u) * 9u + w];\n" ++
  "            let a1p = t4_ap[(r0 + 1u) * 9u + w];\n" ++
  "            let a1n = t4_an[(r0 + 1u) * 9u + w];\n" ++
  "            let a2p = t4_ap[(r0 + 2u) * 9u + w];\n" ++
  "            let a2n = t4_an[(r0 + 2u) * 9u + w];\n" ++
  "            let a3p = t4_ap[(r0 + 3u) * 9u + w];\n" ++
  "            let a3n = t4_an[(r0 + 3u) * 9u + w];\n" ++
  "            let b0p = t4_bp[(c0 + 0u) * 9u + w];\n" ++
  "            let b0n = t4_bn[(c0 + 0u) * 9u + w];\n" ++
  "            let b1p = t4_bp[(c0 + 1u) * 9u + w];\n" ++
  "            let b1n = t4_bn[(c0 + 1u) * 9u + w];\n" ++
  "            let b2p = t4_bp[(c0 + 2u) * 9u + w];\n" ++
  "            let b2n = t4_bn[(c0 + 2u) * 9u + w];\n" ++
  "            let b3p = t4_bp[(c0 + 3u) * 9u + w];\n" ++
  "            let b3n = t4_bn[(c0 + 3u) * 9u + w];\n" ++
  "            s00 = s00 + i32(countOneBits(a0p & b0p)) + i32(countOneBits(a0n & b0n)) - i32(countOneBits(a0p & b0n)) - i32(countOneBits(a0n & b0p));\n" ++
  "            s01 = s01 + i32(countOneBits(a0p & b1p)) + i32(countOneBits(a0n & b1n)) - i32(countOneBits(a0p & b1n)) - i32(countOneBits(a0n & b1p));\n" ++
  "            s02 = s02 + i32(countOneBits(a0p & b2p)) + i32(countOneBits(a0n & b2n)) - i32(countOneBits(a0p & b2n)) - i32(countOneBits(a0n & b2p));\n" ++
  "            s03 = s03 + i32(countOneBits(a0p & b3p)) + i32(countOneBits(a0n & b3n)) - i32(countOneBits(a0p & b3n)) - i32(countOneBits(a0n & b3p));\n" ++
  "            s10 = s10 + i32(countOneBits(a1p & b0p)) + i32(countOneBits(a1n & b0n)) - i32(countOneBits(a1p & b0n)) - i32(countOneBits(a1n & b0p));\n" ++
  "            s11 = s11 + i32(countOneBits(a1p & b1p)) + i32(countOneBits(a1n & b1n)) - i32(countOneBits(a1p & b1n)) - i32(countOneBits(a1n & b1p));\n" ++
  "            s12 = s12 + i32(countOneBits(a1p & b2p)) + i32(countOneBits(a1n & b2n)) - i32(countOneBits(a1p & b2n)) - i32(countOneBits(a1n & b2p));\n" ++
  "            s13 = s13 + i32(countOneBits(a1p & b3p)) + i32(countOneBits(a1n & b3n)) - i32(countOneBits(a1p & b3n)) - i32(countOneBits(a1n & b3p));\n" ++
  "            s20 = s20 + i32(countOneBits(a2p & b0p)) + i32(countOneBits(a2n & b0n)) - i32(countOneBits(a2p & b0n)) - i32(countOneBits(a2n & b0p));\n" ++
  "            s21 = s21 + i32(countOneBits(a2p & b1p)) + i32(countOneBits(a2n & b1n)) - i32(countOneBits(a2p & b1n)) - i32(countOneBits(a2n & b1p));\n" ++
  "            s22 = s22 + i32(countOneBits(a2p & b2p)) + i32(countOneBits(a2n & b2n)) - i32(countOneBits(a2p & b2n)) - i32(countOneBits(a2n & b2p));\n" ++
  "            s23 = s23 + i32(countOneBits(a2p & b3p)) + i32(countOneBits(a2n & b3n)) - i32(countOneBits(a2p & b3n)) - i32(countOneBits(a2n & b3p));\n" ++
  "            s30 = s30 + i32(countOneBits(a3p & b0p)) + i32(countOneBits(a3n & b0n)) - i32(countOneBits(a3p & b0n)) - i32(countOneBits(a3n & b0p));\n" ++
  "            s31 = s31 + i32(countOneBits(a3p & b1p)) + i32(countOneBits(a3n & b1n)) - i32(countOneBits(a3p & b1n)) - i32(countOneBits(a3n & b1p));\n" ++
  "            s32 = s32 + i32(countOneBits(a3p & b2p)) + i32(countOneBits(a3n & b2n)) - i32(countOneBits(a3p & b2n)) - i32(countOneBits(a3n & b2p));\n" ++
  "            s33 = s33 + i32(countOneBits(a3p & b3p)) + i32(countOneBits(a3n & b3n)) - i32(countOneBits(a3p & b3n)) - i32(countOneBits(a3n & b3p));\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "    }\n" ++
  "    let row0 = row_base + r0;\n" ++
  "    let col0 = col_base + c0;\n" ++
  "    let acc = array<i32, 16>(s00, s01, s02, s03, s10, s11, s12, s13, s20, s21, s22, s23, s30, s31, s32, s33);\n" ++
  "    for (var i = 0u; i < 4u; i = i + 1u) {\n" ++
  "        for (var j = 0u; j < 4u; j = j + 1u) {\n" ++
  "            if (row0 + i < params.m && col0 + j < params.n) {\n" ++
  "                out[(row0 + i) * params.n + col0 + j] = acc[i * 4u + j];\n" ++
  "            }\n" ++
  "        }\n" ++
  "    }\n" ++
  "}"

end TritFormal.WGSL
