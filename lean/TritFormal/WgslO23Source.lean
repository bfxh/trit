/-
由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul.wgsl 的
`var<workgroup> o3_ap` 到 main_tiled2o2 结束片段生成/核对；
不要手改。证明见 TritFormal.WgslO23（源级模型），Naga/驱动翻译不在证明范围内。
-/

import Init.Data.String.Legacy

namespace TritFormal.WGSL

def mainTiledO23Source : String :=
  "var<workgroup> o3_ap: array<u32, 144>;\n" ++
  "var<workgroup> o3_an: array<u32, 144>;\n" ++
  "var<workgroup> o3_bp: array<u32, 144>;\n" ++
  "var<workgroup> o3_bn: array<u32, 144>;\n" ++
  "// 3-popc：与 main_tiled2 完全同结构，把 4 次 popc 压到 3 次。\n" ++
  "//\n" ++
  "//   popc(aₚ&bₚ) + popc(aₙ&bₙ) − popc(aₚ&bₙ) − popc(aₙ&bₚ)\n" ++
  "// = popc(aₚ&bₚ) + popc(aₙ&bₙ) − popc((aₚ&bₙ) | (aₙ&bₚ))\n" ++
  "//\n" ++
  "// 等号靠双导轨的**不交叠不变量**：`aₚ&aₙ = 0`、`bₚ&bₙ = 0`（每个 trit 只落一根轨），\n" ++
  "// 所以 `(aₚ&bₙ)&(aₙ&bₚ) = 0`，两次 popc 可并成一次 OR + popc。\n" ++
  "// pack_rows / pack_columns 保证该不变量；测试用 4-popc 内核与 CPU 镜像逐元素对拍。\n" ++
  "// 2-popcount 点积：把「同号两项」也合并成一个 popcount。\n" ++
  "//\n" ++
  "// 恒等成立且**不需要** rails 不交叠：交叉项与同号项的重复计数集合相同\n" ++
  "// （都是 ap&an&bp&bn），两处多算的部分恰好互相抵消。\n" ++
  "// 穷举验证：4 lane 全 65,536 种组合下与 4-popc 恒等，0 处不等；\n" ++
  "// 相比之下 3-popc 才依赖不交叠前提（交叠时 14,911 处不等）。\n" ++
  "fn dot_word_2popc(ap: u32, an: u32, bp: u32, bn: u32) -> i32 {\n" ++
  "    let same = (ap & bp) | (an & bn);\n" ++
  "    let opposite = (ap & bn) | (an & bp);\n" ++
  "    return i32(countOneBits(same)) - i32(countOneBits(opposite));\n" ++
  "}\n" ++
  "\n" ++
  "@compute @workgroup_size(8, 8)\n" ++
  "fn main_tiled2o3(\n" ++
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
  "    let word_tiles = (params.words + 8u - 1u) / 8u;\n" ++
  "    for (var chunk = 0u; chunk < word_tiles; chunk = chunk + 1u) {\n" ++
  "        for (var t = 0u; t < 2u; t = t + 1u) {\n" ++
  "            let slot = idx + t * 64u;\n" ++
  "            let line = slot / 8u;\n" ++
  "            let word = chunk * 8u + slot % 8u;\n" ++
  "            let ok_a = row_base + line < params.m && word < params.words;\n" ++
  "            let ok_b = col_base + line < params.n && word < params.words;\n" ++
  "            // 显式 guard：select 会先求值两分支，尾行/尾块仍会越界读全局缓冲。\n" ++
  "            if (ok_a) {\n" ++
  "                o3_ap[(slot / 8u) * 9u + slot % 8u] = a_pos[(row_base + line) * params.words + word];\n" ++
  "                o3_an[(slot / 8u) * 9u + slot % 8u] = a_neg[(row_base + line) * params.words + word];\n" ++
  "            } else {\n" ++
  "                o3_ap[(slot / 8u) * 9u + slot % 8u] = 0u;\n" ++
  "                o3_an[(slot / 8u) * 9u + slot % 8u] = 0u;\n" ++
  "            }\n" ++
  "            if (ok_b) {\n" ++
  "                o3_bp[(slot / 8u) * 9u + slot % 8u] = b_pos[(col_base + line) * params.words + word];\n" ++
  "                o3_bn[(slot / 8u) * 9u + slot % 8u] = b_neg[(col_base + line) * params.words + word];\n" ++
  "            } else {\n" ++
  "                o3_bp[(slot / 8u) * 9u + slot % 8u] = 0u;\n" ++
  "                o3_bn[(slot / 8u) * 9u + slot % 8u] = 0u;\n" ++
  "            }\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        for (var w = 0u; w < 8u; w = w + 1u) {\n" ++
  "            let a0p = o3_ap[r0 * 9u + w];\n" ++
  "            let a0n = o3_an[r0 * 9u + w];\n" ++
  "            let a1p = o3_ap[(r0 + 1u) * 9u + w];\n" ++
  "            let a1n = o3_an[(r0 + 1u) * 9u + w];\n" ++
  "            let b0p = o3_bp[c0 * 9u + w];\n" ++
  "            let b0n = o3_bn[c0 * 9u + w];\n" ++
  "            let b1p = o3_bp[(c0 + 1u) * 9u + w];\n" ++
  "            let b1n = o3_bn[(c0 + 1u) * 9u + w];\n" ++
  "            s00 = s00 + i32(countOneBits(a0p & b0p)) + i32(countOneBits(a0n & b0n)) - i32(countOneBits((a0p & b0n) | (a0n & b0p)));\n" ++
  "            s01 = s01 + i32(countOneBits(a0p & b1p)) + i32(countOneBits(a0n & b1n)) - i32(countOneBits((a0p & b1n) | (a0n & b1p)));\n" ++
  "            s10 = s10 + i32(countOneBits(a1p & b0p)) + i32(countOneBits(a1n & b0n)) - i32(countOneBits((a1p & b0n) | (a1n & b0p)));\n" ++
  "            s11 = s11 + i32(countOneBits(a1p & b1p)) + i32(countOneBits(a1n & b1n)) - i32(countOneBits((a1p & b1n) | (a1n & b1p)));\n" ++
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
  "}\n" ++
  "\n" ++
  "// main_tiled2o3 的 2-popcount 变体：tile、共享内存布局、输出映射完全一致，\n" ++
  "// 只把每个累加点换成 dot_word_2popc。保留 main_tiled2o3 作为 A/B 基线。\n" ++
  "@compute @workgroup_size(8, 8)\n" ++
  "fn main_tiled2o2(\n" ++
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
  "    let word_tiles = (params.words + 8u - 1u) / 8u;\n" ++
  "    for (var chunk = 0u; chunk < word_tiles; chunk = chunk + 1u) {\n" ++
  "        for (var t = 0u; t < 2u; t = t + 1u) {\n" ++
  "            let slot = idx + t * 64u;\n" ++
  "            let line = slot / 8u;\n" ++
  "            let word = chunk * 8u + slot % 8u;\n" ++
  "            let ok_a = row_base + line < params.m && word < params.words;\n" ++
  "            let ok_b = col_base + line < params.n && word < params.words;\n" ++
  "            // 显式 guard：select 会先求值两分支，尾行/尾块仍会越界读全局缓冲。\n" ++
  "            if (ok_a) {\n" ++
  "                o3_ap[(slot / 8u) * 9u + slot % 8u] = a_pos[(row_base + line) * params.words + word];\n" ++
  "                o3_an[(slot / 8u) * 9u + slot % 8u] = a_neg[(row_base + line) * params.words + word];\n" ++
  "            } else {\n" ++
  "                o3_ap[(slot / 8u) * 9u + slot % 8u] = 0u;\n" ++
  "                o3_an[(slot / 8u) * 9u + slot % 8u] = 0u;\n" ++
  "            }\n" ++
  "            if (ok_b) {\n" ++
  "                o3_bp[(slot / 8u) * 9u + slot % 8u] = b_pos[(col_base + line) * params.words + word];\n" ++
  "                o3_bn[(slot / 8u) * 9u + slot % 8u] = b_neg[(col_base + line) * params.words + word];\n" ++
  "            } else {\n" ++
  "                o3_bp[(slot / 8u) * 9u + slot % 8u] = 0u;\n" ++
  "                o3_bn[(slot / 8u) * 9u + slot % 8u] = 0u;\n" ++
  "            }\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        for (var w = 0u; w < 8u; w = w + 1u) {\n" ++
  "            let a0p = o3_ap[r0 * 9u + w];\n" ++
  "            let a0n = o3_an[r0 * 9u + w];\n" ++
  "            let a1p = o3_ap[(r0 + 1u) * 9u + w];\n" ++
  "            let a1n = o3_an[(r0 + 1u) * 9u + w];\n" ++
  "            let b0p = o3_bp[c0 * 9u + w];\n" ++
  "            let b0n = o3_bn[c0 * 9u + w];\n" ++
  "            let b1p = o3_bp[(c0 + 1u) * 9u + w];\n" ++
  "            let b1n = o3_bn[(c0 + 1u) * 9u + w];\n" ++
  "            s00 = s00 + dot_word_2popc(a0p, a0n, b0p, b0n);\n" ++
  "            s01 = s01 + dot_word_2popc(a0p, a0n, b1p, b1n);\n" ++
  "            s10 = s10 + dot_word_2popc(a1p, a1n, b0p, b0n);\n" ++
  "            s11 = s11 + dot_word_2popc(a1p, a1n, b1p, b1n);\n" ++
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
