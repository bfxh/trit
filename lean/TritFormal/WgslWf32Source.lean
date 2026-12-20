/-
由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul_wf32.wgsl、matmul_wf32_transpose.wgsl、matmul_wf32_tiled.wgsl 与 matmul_wf32_reg4.wgsl 全文生成/核对；不要手改。
证明见 TritFormal.WgslWf32（源级模型），Naga/驱动翻译不在证明范围内。
-/

import Init.Data.String.Legacy

namespace TritFormal.WGSL

def matmulWf32Source : String :=
  "// 三值权重 × f32 激活的矩阵乘。\n" ++
  "//\n" ++
  "// C[m][n] = Σ_k A[m][k] · B[n][k]\n" ++
  "// A 是 {-1,0,+1} 权重（双导轨位平面），B 是 f32 激活（按列主序，每列补齐到 64 的倍数）。\n" ++
  "// 每个输出：+1 加激活、-1 减激活、0 跳过，没有浮点乘法。\n" ++
  "//\n" ++
  "// 线程映射：index = row * n + col，同一 warp 内 row 相同（n 是 64 的倍数），\n" ++
  "// 所以权重位在整个 warp 上一致，分支是 warp-uniform 的，不会被 ±1/0 随机打散。\n" ++
  "\n" ++
  "struct Params {\n" ++
  "    m: u32,\n" ++
  "    n: u32,\n" ++
  "    k: u32,\n" ++
  "    words: u32,\n" ++
  "};\n" ++
  "\n" ++
  "@group(0) @binding(0) var<storage, read> a_pos: array<u32>;\n" ++
  "@group(0) @binding(1) var<storage, read> a_neg: array<u32>;\n" ++
  "@group(0) @binding(2) var<storage, read> b: array<f32>;\n" ++
  "@group(0) @binding(3) var<storage, read_write> out: array<f32>;\n" ++
  "@group(0) @binding(4) var<uniform> params: Params;\n" ++
  "\n" ++
  "@compute @workgroup_size(64)\n" ++
  "fn main(@builtin(global_invocation_id) gid: vec3<u32>) {\n" ++
  "    let index = gid.x;\n" ++
  "    if (index >= params.m * params.n) {\n" ++
  "        return;\n" ++
  "    }\n" ++
  "    let row = index / params.n;\n" ++
  "    let col = index % params.n;\n" ++
  "    let a_base = row * params.words;\n" ++
  "    let b_base = col * params.words * 32u;\n" ++
  "    var sum = 0.0;\n" ++
  "    for (var w = 0u; w < params.words; w = w + 1u) {\n" ++
  "        let ap = a_pos[a_base + w];\n" ++
  "        let an = a_neg[a_base + w];\n" ++
  "        let base = w * 32u;\n" ++
  "        for (var i = 0u; i < 32u; i = i + 1u) {\n" ++
  "            let kk = base + i;\n" ++
  "            if (kk >= params.k) {\n" ++
  "                break;\n" ++
  "            }\n" ++
  "            let bit = 1u << i;\n" ++
  "            if ((ap & bit) != 0u) {\n" ++
  "                sum = sum + b[b_base + kk];\n" ++
  "            } else if ((an & bit) != 0u) {\n" ++
  "                sum = sum - b[b_base + kk];\n" ++
  "            }\n" ++
  "        }\n" ++
  "    }\n" ++
  "    out[index] = sum;\n" ++
  "}\n" ++
  ""

def matmulWf32TransposeSource : String :=
  "// WF32 层间布局搬运：上一层的 out（行主序 m×n）直接写进下一层的 b（列主序、每列补齐到 32）。\n" ++
  "//\n" ++
  "// 约定与 matmul_wf32 一致：B 的第 c 列是「第 c 个像素的 k 个通道值」，\n" ++
  "// 长度补齐到 words*32，尾部补 0。上一层的 out[r][c] = 第 r 个输出通道、第 c 个像素。\n" ++
  "// 所以链式（1×1 conv / 逐通道线性）时：\n" ++
  "//\n" ++
  "//   b_next[c][r] = out_prev[r][c]，r < k_next(= m_prev)，其余补 0\n" ++
  "//\n" ++
  "// 走 device→device，中间结果不出显存：省掉「回读上一层 + host 上传下一层」两笔搬运。\n" ++
  "\n" ++
  "struct Params {\n" ++
  "    rows: u32, // = 上一层的 m = 本层 k\n" ++
  "    cols: u32, // = 上一层的 n = 本层 n\n" ++
  "    words: u32, // = ceil(rows / 32)\n" ++
  "    total: u32, // = cols * words * 32\n" ++
  "};\n" ++
  "\n" ++
  "@group(0) @binding(0) var<storage, read> src: array<f32>;\n" ++
  "@group(0) @binding(1) var<storage, read_write> dst: array<f32>;\n" ++
  "@group(0) @binding(2) var<uniform> params: Params;\n" ++
  "\n" ++
  "@compute @workgroup_size(64)\n" ++
  "fn main(@builtin(global_invocation_id) gid: vec3<u32>) {\n" ++
  "    let idx = gid.x;\n" ++
  "    if idx >= params.total {\n" ++
  "        return;\n" ++
  "    }\n" ++
  "    let stride = params.words * 32u;\n" ++
  "    let c = idx / stride;\n" ++
  "    let r = idx % stride;\n" ++
  "    var v = 0.0;\n" ++
  "    if r < params.rows {\n" ++
  "        v = src[r * params.cols + c];\n" ++
  "    }\n" ++
  "    dst[idx] = v;\n" ++
  "}\n" ++
  ""

def matmulWf32TiledSource : String :=
  "// 三值权重 × f32 激活：16×16 共享内存 tile。\n" ++
  "//\n" ++
  "// C[m][n] = Σ_k A[m][k] · B[n][k]\n" ++
  "// A 是双导轨三值位平面；B 是 f32（列主序，每列补齐到 32 的倍数）。\n" ++
  "//\n" ++
  "// 一个 workgroup 算 16 行 × 16 列：A 位只在行方向取 16 次，B 的 16 列 × 32 个 k\n" ++
  "// 先装进 workgroup 共享内存，再被 16 行复用 —— 把 B 的全局读从“每行一遍”降到\n" ++
  "// “每个 16 行 tile 一遍”。\n" ++
  "\n" ++
  "struct Params {\n" ++
  "    m: u32,\n" ++
  "    n: u32,\n" ++
  "    k: u32,\n" ++
  "    words: u32,\n" ++
  "};\n" ++
  "\n" ++
  "@group(0) @binding(0) var<storage, read> a_pos: array<u32>;\n" ++
  "@group(0) @binding(1) var<storage, read> a_neg: array<u32>;\n" ++
  "@group(0) @binding(2) var<storage, read> b: array<vec4<f32>>;\n" ++
  "@group(0) @binding(3) var<storage, read_write> out: array<f32>;\n" ++
  "@group(0) @binding(4) var<uniform> params: Params;\n" ++
  "\n" ++
  "var<workgroup> apos: array<u32, 16>;\n" ++
  "var<workgroup> aneg: array<u32, 16>;\n" ++
  "// 16 列 × 8 个 vec4（32 个 f32）\n" ++
  "var<workgroup> btile: array<vec4<f32>, 144>; // 16 列 × 9（填充 1 个 vec4，避开 bank 冲突）\n" ++
  "\n" ++
  "fn bit4(word: u32, base: u32) -> vec4<bool> {\n" ++
  "    return vec4<bool>(\n" ++
  "        (word & (1u << base)) != 0u,\n" ++
  "        (word & (1u << (base + 1u))) != 0u,\n" ++
  "        (word & (1u << (base + 2u))) != 0u,\n" ++
  "        (word & (1u << (base + 3u))) != 0u,\n" ++
  "    );\n" ++
  "}\n" ++
  "\n" ++
  "@compute @workgroup_size(256)\n" ++
  "fn main(\n" ++
  "    @builtin(workgroup_id) wid: vec3<u32>,\n" ++
  "    @builtin(local_invocation_index) lid: u32,\n" ++
  ") {\n" ++
  "    let tile_m = wid.y;\n" ++
  "    let tile_n = wid.x;\n" ++
  "    let row = lid / 16u;\n" ++
  "    let col = lid % 16u;\n" ++
  "    let stride = params.words * 8u; // 每列 words*32 f32 = words*8 个 vec4\n" ++
  "\n" ++
  "    var acc = vec4<f32>(0.0);\n" ++
  "\n" ++
  "    for (var w = 0u; w < params.words; w = w + 1u) {\n" ++
  "        // A：16 行 × 当前 word 的位\n" ++
  "        if (lid < 16u) {\n" ++
  "            let global_m = tile_m * 16u + lid;\n" ++
  "            if (global_m < params.m) {\n" ++
  "                apos[lid] = a_pos[global_m * params.words + w];\n" ++
  "                aneg[lid] = a_neg[global_m * params.words + w];\n" ++
  "            } else {\n" ++
  "                apos[lid] = 0u;\n" ++
  "                aneg[lid] = 0u;\n" ++
  "            }\n" ++
  "        }\n" ++
  "        // B：16 列 × 8 个 vec4（32 个 k）\n" ++
  "        if (lid < 128u) {\n" ++
  "            let c = lid / 8u;\n" ++
  "            let j = lid % 8u;\n" ++
  "            let global_n = tile_n * 16u + c;\n" ++
  "            if (global_n < params.n) {\n" ++
  "                btile[c * 9u + j] = b[global_n * stride + w * 8u + j];\n" ++
  "            } else {\n" ++
  "                btile[c * 9u + j] = vec4<f32>(0.0);\n" ++
  "            }\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "\n" ++
  "        let ap = apos[row];\n" ++
  "        let an = aneg[row];\n" ++
  "        for (var j = 0u; j < 8u; j = j + 1u) {\n" ++
  "            let pp = bit4(ap, j * 4u);\n" ++
  "            let nn = bit4(an, j * 4u);\n" ++
  "            let v = btile[col * 9u + j];\n" ++
  "            acc += select(vec4<f32>(0.0), v, pp) - select(vec4<f32>(0.0), v, nn);\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "    }\n" ++
  "\n" ++
  "    let global_m = tile_m * 16u + row;\n" ++
  "    let global_n = tile_n * 16u + col;\n" ++
  "    if (global_m < params.m && global_n < params.n) {\n" ++
  "        out[global_m * params.n + global_n] = acc.x + acc.y + acc.z + acc.w;\n" ++
  "    }\n" ++
  "}\n" ++
  ""

def matmulWf32Reg4Source : String :=
  "// 三值权重 × f32 激活的矩阵乘：每线程 4 列，A 位只取一次，B 用 vec4 装载。\n" ++
  "//\n" ++
  "// C[m][n] = Σ_k A[m][k] · B[n][k]\n" ++
  "// A 是 {-1,0,+1} 权重（双导轨位平面），B 是 f32 激活（列主序，每列补齐到 32 的倍数）。\n" ++
  "//\n" ++
  "// 映射：index = row * ceil(n/4) + col_group；一个线程算 4 列。\n" ++
  "// 这样每个 k word 的 A 位只取一次、给 4 列复用；B 每 4 个 k 用一次 vec4 装载。\n" ++
  "\n" ++
  "struct Params {\n" ++
  "    m: u32,\n" ++
  "    n: u32,\n" ++
  "    k: u32,\n" ++
  "    words: u32,\n" ++
  "};\n" ++
  "\n" ++
  "@group(0) @binding(0) var<storage, read> a_pos: array<u32>;\n" ++
  "@group(0) @binding(1) var<storage, read> a_neg: array<u32>;\n" ++
  "@group(0) @binding(2) var<storage, read> b: array<vec4<f32>>;\n" ++
  "@group(0) @binding(3) var<storage, read_write> out: array<f32>;\n" ++
  "@group(0) @binding(4) var<uniform> params: Params;\n" ++
  "\n" ++
  "fn bit4(word: u32, base: u32) -> vec4<bool> {\n" ++
  "    return vec4<bool>(\n" ++
  "        (word & (1u << base)) != 0u,\n" ++
  "        (word & (1u << (base + 1u))) != 0u,\n" ++
  "        (word & (1u << (base + 2u))) != 0u,\n" ++
  "        (word & (1u << (base + 3u))) != 0u,\n" ++
  "    );\n" ++
  "}\n" ++
  "\n" ++
  "@compute @workgroup_size(64)\n" ++
  "fn main(@builtin(global_invocation_id) gid: vec3<u32>) {\n" ++
  "    let groups = (params.n + 3u) / 4u;\n" ++
  "    if (gid.x >= params.m * groups) {\n" ++
  "        return;\n" ++
  "    }\n" ++
  "    let row = gid.x / groups;\n" ++
  "    let col_group = gid.x % groups;\n" ++
  "    let c0 = col_group * 4u;\n" ++
  "    // 尾部列钳到最后一列：多算但不越界；写出时再按 n 裁掉。\n" ++
  "    let c1 = min(c0 + 1u, params.n - 1u);\n" ++
  "    let c2 = min(c0 + 2u, params.n - 1u);\n" ++
  "    let c3 = min(c0 + 3u, params.n - 1u);\n" ++
  "\n" ++
  "    let a_base = row * params.words;\n" ++
  "    let stride = params.words * 8u; // 每列 words*32 个 f32 = words*8 个 vec4\n" ++
  "    let b0 = c0 * stride;\n" ++
  "    let b1 = c1 * stride;\n" ++
  "    let b2 = c2 * stride;\n" ++
  "    let b3 = c3 * stride;\n" ++
  "\n" ++
  "    var acc0 = vec4<f32>(0.0);\n" ++
  "    var acc1 = vec4<f32>(0.0);\n" ++
  "    var acc2 = vec4<f32>(0.0);\n" ++
  "    var acc3 = vec4<f32>(0.0);\n" ++
  "\n" ++
  "    for (var w = 0u; w < params.words; w = w + 1u) {\n" ++
  "        let ap = a_pos[a_base + w];\n" ++
  "        let an = a_neg[a_base + w];\n" ++
  "        let chunk = w * 8u;\n" ++
  "        for (var i = 0u; i < 8u; i = i + 1u) {\n" ++
  "            let bit = i * 4u;\n" ++
  "            let pp = bit4(ap, bit);\n" ++
  "            let nn = bit4(an, bit);\n" ++
  "            let v0 = b[b0 + chunk + i];\n" ++
  "            let v1 = b[b1 + chunk + i];\n" ++
  "            let v2 = b[b2 + chunk + i];\n" ++
  "            let v3 = b[b3 + chunk + i];\n" ++
  "            acc0 += select(vec4<f32>(0.0), v0, pp) - select(vec4<f32>(0.0), v0, nn);\n" ++
  "            acc1 += select(vec4<f32>(0.0), v1, pp) - select(vec4<f32>(0.0), v1, nn);\n" ++
  "            acc2 += select(vec4<f32>(0.0), v2, pp) - select(vec4<f32>(0.0), v2, nn);\n" ++
  "            acc3 += select(vec4<f32>(0.0), v3, pp) - select(vec4<f32>(0.0), v3, nn);\n" ++
  "        }\n" ++
  "    }\n" ++
  "\n" ++
  "    let s0 = acc0.x + acc0.y + acc0.z + acc0.w;\n" ++
  "    let s1 = acc1.x + acc1.y + acc1.z + acc1.w;\n" ++
  "    let s2 = acc2.x + acc2.y + acc2.z + acc2.w;\n" ++
  "    let s3 = acc3.x + acc3.y + acc3.z + acc3.w;\n" ++
  "    let out_base = row * params.n + c0;\n" ++
  "    if (c0 < params.n) {\n" ++
  "        out[out_base] = s0;\n" ++
  "    }\n" ++
  "    if (c0 + 1u < params.n) {\n" ++
  "        out[out_base + 1u] = s1;\n" ++
  "    }\n" ++
  "    if (c0 + 2u < params.n) {\n" ++
  "        out[out_base + 2u] = s2;\n" ++
  "    }\n" ++
  "    if (c0 + 3u < params.n) {\n" ++
  "        out[out_base + 3u] = s3;\n" ++
  "    }\n" ++
  "}\n" ++
  ""

end TritFormal.WGSL
