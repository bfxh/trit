/-
由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul.wgsl 的
`const TILED` 到 `fn main_tiled` 结束片段生成/核对；不要手改。
证明见 TritFormal.WgslTiled（源级模型），Naga/驱动翻译不在证明范围内。
-/

import Init.Data.String.Legacy

namespace TritFormal.WGSL

def mainTiledSource : String :=
  "const TILED: u32 = 16u;\n" ++
  "const TILED_WORDS: u32 = 8u;\n" ++
  "\n" ++
  "var<workgroup> tile_ap: array<u32, 144>;\n" ++
  "var<workgroup> tile_an: array<u32, 144>;\n" ++
  "var<workgroup> tile_bp: array<u32, 144>;\n" ++
  "var<workgroup> tile_bn: array<u32, 144>;\n" ++
  "\n" ++
  "@compute @workgroup_size(16, 16)\n" ++
  "fn main_tiled(\n" ++
  "    @builtin(global_invocation_id) gid: vec3<u32>,\n" ++
  "    @builtin(local_invocation_id) lid: vec3<u32>,\n" ++
  ") {\n" ++
  "    let row = gid.y;\n" ++
  "    let col = gid.x;\n" ++
  "    let linear = lid.y * TILED + lid.x;\n" ++
  "    var sum = 0;\n" ++
  "    let word_tiles = (params.words + TILED_WORDS - 1u) / TILED_WORDS;\n" ++
  "    for (var chunk = 0u; chunk < word_tiles; chunk = chunk + 1u) {\n" ++
  "        // 每段 8 字、tile 有 16×16 线程：A 由 lid.x<8 的线程装入 lid.y 行的 8 个槽，\n" ++
  "        // B 由 lid.y<8 的线程装入 lid.x 列的 8 个槽——槽位布局必须与下方累加读取\n" ++
  "        // 一致（否则就是「加载 16 宽、累加 8 宽」的错位，读进相邻 chunk 的字）。\n" ++
  "        // `select` 会先求值两个分支，越界 chunk/尾行仍会读 a_pos/a_neg；这里改成显式\n" ++
  "        // 分支，只在 guard 成立时索引（对应 Lean 模型 `TritFormal.WgslTiled.loadWord`）。\n" ++
  "        if (lid.x < TILED_WORDS) {\n" ++
  "            let a_word = chunk * TILED_WORDS + lid.x;\n" ++
  "            let slot = lid.y * 9u + lid.x;\n" ++
  "            if (row < params.m && a_word < params.words) {\n" ++
  "                tile_ap[slot] = a_pos[row * params.words + a_word];\n" ++
  "                tile_an[slot] = a_neg[row * params.words + a_word];\n" ++
  "            } else {\n" ++
  "                tile_ap[slot] = 0u;\n" ++
  "                tile_an[slot] = 0u;\n" ++
  "            }\n" ++
  "        }\n" ++
  "        if (lid.y < TILED_WORDS) {\n" ++
  "            let b_word = chunk * TILED_WORDS + lid.y;\n" ++
  "            let slot = lid.x * 9u + lid.y;\n" ++
  "            if (col < params.n && b_word < params.words) {\n" ++
  "                tile_bp[slot] = b_pos[col * params.words + b_word];\n" ++
  "                tile_bn[slot] = b_neg[col * params.words + b_word];\n" ++
  "            } else {\n" ++
  "                tile_bp[slot] = 0u;\n" ++
  "                tile_bn[slot] = 0u;\n" ++
  "            }\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        for (var w = 0u; w < TILED_WORDS; w = w + 1u) {\n" ++
  "            let ap = tile_ap[lid.y * 9u + w];\n" ++
  "            let an = tile_an[lid.y * 9u + w];\n" ++
  "            let bp = tile_bp[lid.x * 9u + w];\n" ++
  "            let bn = tile_bn[lid.x * 9u + w];\n" ++
  "            sum = sum\n" ++
  "                + i32(countOneBits(ap & bp))\n" ++
  "                + i32(countOneBits(an & bn))\n" ++
  "                - i32(countOneBits(ap & bn))\n" ++
  "                - i32(countOneBits(an & bp));\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "    }\n" ++
  "    if (row < params.m && col < params.n) {\n" ++
  "        out[row * params.n + col] = sum;\n" ++
  "    }\n" ++
  "}"

end TritFormal.WGSL
