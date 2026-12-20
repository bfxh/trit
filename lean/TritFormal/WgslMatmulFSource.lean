/-
由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/matmul_f32.wgsl 与 matmul_f16.wgsl 全文生成/核对；不要手改。
证明见 TritFormal.WgslMatmulF（源级模型），Naga/驱动翻译不在证明范围内。
-/

import Init.Data.String.Legacy

namespace TritFormal.WGSL

def matmulF32Source : String :=
  "// f32 基线矩阵乘：与 matmul.wgsl 对应的几档同结构内核（2D naive / tiled /\n" ++
  "// 2×2 + K8 / 4×4 + K8 / 4×4 + K32），唯一变量是数据表示（32 bit 浮点 vs 2 bit/trit）。\n" ++
  "// fb 同样按转置行主序存放。\n" ++
  "\n" ++
  "struct Params {\n" ++
  "    m: u32,\n" ++
  "    n: u32,\n" ++
  "    k: u32,\n" ++
  "};\n" ++
  "\n" ++
  "@group(0) @binding(0) var<storage, read> fa: array<f32>;\n" ++
  "@group(0) @binding(1) var<storage, read> fb: array<f32>;\n" ++
  "@group(0) @binding(2) var<storage, read_write> out: array<f32>;\n" ++
  "@group(0) @binding(3) var<uniform> params: Params;\n" ++
  "// 同一缓冲的 vec4 视图：一次 128 位装载替 4 次 32 位（仅装载用）。\n" ++
  "@group(0) @binding(4) var<storage, read> fa4: array<vec4<f32>>;\n" ++
  "@group(0) @binding(5) var<storage, read> fb4: array<vec4<f32>>;\n" ++
  "\n" ++
  "// 分块版（经典共享内存 tiling）：16×16 输出 tile。A、B 的 16×16 子块**都按 [行][k]**\n" ++
  "// 连续存放（B 的行就是输出列），于是内层一次 128 位共享读喂 4 个乘加——\n" ++
  "// 32 次标量共享读变成 8 次 vec4 读。\n" ++
  "//\n" ++
  "// 每行固定 8 个 vec4 槽（K 段只用前 4 个），槽位按 `part ^ (row & 7)` 打散：\n" ++
  "// 一行 128 B 正好覆盖全部 32 个 bank，不打散的话同一 warp 的 16 行会全落在同一组 bank 上。\n" ++
  "// A 侧同一 warp 只有 2 行（其余是广播），不需要打散。\n" ++
  "const TILE: u32 = 16u;\n" ++
  "\n" ++
  "var<workgroup> tiled_a4: array<vec4<f32>, 128>;\n" ++
  "var<workgroup> tiled_b4: array<vec4<f32>, 128>;\n" ++
  "var<workgroup> tail_a: array<f32, 256>;\n" ++
  "var<workgroup> tail_b: array<f32, 256>;\n" ++
  "\n" ++
  "@compute @workgroup_size(16, 16)\n" ++
  "fn main_tiled(\n" ++
  "    @builtin(global_invocation_id) gid: vec3<u32>,\n" ++
  "    @builtin(local_invocation_id) lid: vec3<u32>,\n" ++
  ") {\n" ++
  "    let row = gid.y;\n" ++
  "    let col = gid.x;\n" ++
  "    let tile_id = lid.y * TILE + lid.x;\n" ++
  "    let row_ok = row < params.m;\n" ++
  "    let col_ok = col < params.n;\n" ++
  "    let block_row = row - lid.y;\n" ++
  "    let block_col = col - lid.x;\n" ++
  "    var sum = 0.0;\n" ++
  "    let full = params.k / TILE;\n" ++
  "    let k4 = params.k / 4u;\n" ++
  "    // k 不是 4 的倍数时 vec4 的行步长对不上，退标量装载（仍拼成 vec4 落共享内存）。\n" ++
  "    let vector_ok = params.k % 4u == 0u;\n" ++
  "    for (var chunk = 0u; chunk < full; chunk = chunk + 1u) {\n" ++
  "        if (tile_id < 64u) {\n" ++
  "            let r = tile_id / 4u;\n" ++
  "            let part = tile_id % 4u;\n" ++
  "            if vector_ok {\n" ++
  "                let seg_ok = (chunk * 4u + part) * 4u < params.k;\n" ++
  "                tiled_a4[r * 8u + part] = select(vec4<f32>(0.0), fa4[(block_row + r) * k4 + chunk * 4u + part], block_row + r < params.m && seg_ok);\n" ++
  "                tiled_b4[r * 8u + (part ^ (r & 7u))] = select(vec4<f32>(0.0), fb4[(block_col + r) * k4 + chunk * 4u + part], block_col + r < params.n && seg_ok);\n" ++
  "            } else {\n" ++
  "                let k0 = chunk * TILE + part * 4u;\n" ++
  "                let a_ok = block_row + r < params.m;\n" ++
  "                let b_ok = block_col + r < params.n;\n" ++
  "                tiled_a4[r * 8u + part] = vec4<f32>(\n" ++
  "                    select(0.0, fa[(block_row + r) * params.k + k0 + 0u], a_ok && k0 + 0u < params.k),\n" ++
  "                    select(0.0, fa[(block_row + r) * params.k + k0 + 1u], a_ok && k0 + 1u < params.k),\n" ++
  "                    select(0.0, fa[(block_row + r) * params.k + k0 + 2u], a_ok && k0 + 2u < params.k),\n" ++
  "                    select(0.0, fa[(block_row + r) * params.k + k0 + 3u], a_ok && k0 + 3u < params.k),\n" ++
  "                );\n" ++
  "                tiled_b4[r * 8u + (part ^ (r & 7u))] = vec4<f32>(\n" ++
  "                    select(0.0, fb[(block_col + r) * params.k + k0 + 0u], b_ok && k0 + 0u < params.k),\n" ++
  "                    select(0.0, fb[(block_col + r) * params.k + k0 + 1u], b_ok && k0 + 1u < params.k),\n" ++
  "                    select(0.0, fb[(block_col + r) * params.k + k0 + 2u], b_ok && k0 + 2u < params.k),\n" ++
  "                    select(0.0, fb[(block_col + r) * params.k + k0 + 3u], b_ok && k0 + 3u < params.k),\n" ++
  "                );\n" ++
  "            }\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        for (var w4 = 0u; w4 < 4u; w4 = w4 + 1u) {\n" ++
  "            let a0 = tiled_a4[lid.y * 8u + w4];\n" ++
  "            let b0 = tiled_b4[lid.x * 8u + (w4 ^ (lid.x & 7u))];\n" ++
  "            sum = sum + a0.x * b0.x;\n" ++
  "            sum = sum + a0.y * b0.y;\n" ++
  "            sum = sum + a0.z * b0.z;\n" ++
  "            sum = sum + a0.w * b0.w;\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "    }\n" ++
  "    // 尾段（k 不是 16 的倍数）：走标量共享区，布局同样是 [行][k]。\n" ++
  "    if (params.k % TILE != 0u) {\n" ++
  "        let a_k = full * TILE + lid.x;\n" ++
  "        let b_k = full * TILE + lid.y;\n" ++
  "        if row_ok && a_k < params.k {\n" ++
  "            tail_a[tile_id] = fa[row * params.k + a_k];\n" ++
  "        } else {\n" ++
  "            tail_a[tile_id] = 0.0;\n" ++
  "        }\n" ++
  "        if col_ok && b_k < params.k {\n" ++
  "            tail_b[lid.x * TILE + lid.y] = fb[col * params.k + b_k];\n" ++
  "        } else {\n" ++
  "            tail_b[lid.x * TILE + lid.y] = 0.0;\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        for (var kk = 0u; kk < TILE; kk = kk + 1u) {\n" ++
  "            if (full * TILE + kk < params.k) {\n" ++
  "                sum = sum + tail_a[lid.y * TILE + kk] * tail_b[lid.x * TILE + kk];\n" ++
  "            }\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "    }\n" ++
  "    if (row_ok && col_ok) {\n" ++
  "        out[row * params.n + col] = sum;\n" ++
  "    }\n" ++
  "}\n" ++
  "\n" ++
  "// 4×4 寄存器阻塞（与 matmul.wgsl 的 main_tiled4 同结构）：32×32 tile、8×8 线程、\n" ++
  "// 每线程 4×4 输出，K 方向每次搬 8 个元素。共享内存按 vec4 组织：\n" ++
  "// 内层每次 128 位读喂 4 个乘加，共享读次数是标量版的 1/4。\n" ++
  "// 每行 8 个 vec4 槽（K8 只用 2 个），槽位 `part ^ ((row >> 2) & 7)`：同一 warp 内\n" ++
  "// 行号相距 4，用 row>>2 做 key 才能让 8 个 bank 组都被用到。\n" ++
  "const T4: u32 = 32u;\n" ++
  "const K_CHUNK: u32 = 8u;\n" ++
  "\n" ++
  "var<workgroup> t4_a4: array<vec4<f32>, 256>;\n" ++
  "var<workgroup> t4_b4: array<vec4<f32>, 256>;\n" ++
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
  "    var s00 = 0.0; \n" ++
  "    var s01 = 0.0; \n" ++
  "    var s02 = 0.0; \n" ++
  "    var s03 = 0.0;  \n" ++
  "    var s10 = 0.0; \n" ++
  "    var s11 = 0.0; \n" ++
  "    var s12 = 0.0; \n" ++
  "    var s13 = 0.0;  \n" ++
  "    var s20 = 0.0; \n" ++
  "    var s21 = 0.0; \n" ++
  "    var s22 = 0.0; \n" ++
  "    var s23 = 0.0;  \n" ++
  "    var s30 = 0.0; \n" ++
  "    var s31 = 0.0; \n" ++
  "    var s32 = 0.0; \n" ++
  "    var s33 = 0.0;  \n" ++
  "    let k_tiles = (params.k + K_CHUNK - 1u) / K_CHUNK;\n" ++
  "    let vector_ok = params.k % 4u == 0u;\n" ++
  "    for (var chunk = 0u; chunk < k_tiles; chunk = chunk + 1u) {\n" ++
  "        if vector_ok {\n" ++
  "            // 64 个 vec4 槽（32 行 × 2 段），每线程正好一个。\n" ++
  "            let r = idx / 2u;\n" ++
  "            let part = idx % 2u;\n" ++
  "            let k4 = params.k / 4u;\n" ++
  "            let seg_ok = (chunk * 2u + part) * 4u < params.k;\n" ++
  "            t4_a4[r * 8u + (part ^ ((r >> 2u) & 7u))] = select(vec4<f32>(0.0), fa4[(row_base + r) * k4 + chunk * 2u + part], row_base + r < params.m && seg_ok);\n" ++
  "            t4_b4[r * 8u + (part ^ ((r >> 2u) & 7u))] = select(vec4<f32>(0.0), fb4[(col_base + r) * k4 + chunk * 2u + part], col_base + r < params.n && seg_ok);\n" ++
  "        } else {\n" ++
  "            let r = idx / 2u;\n" ++
  "            let part = idx % 2u;\n" ++
  "            let k0 = chunk * K_CHUNK + part * 4u;\n" ++
  "            let a_ok = row_base + r < params.m;\n" ++
  "            let b_ok = col_base + r < params.n;\n" ++
  "            t4_a4[r * 8u + (part ^ ((r >> 2u) & 7u))] = vec4<f32>(\n" ++
  "                select(0.0, fa[(row_base + r) * params.k + k0 + 0u], a_ok && k0 + 0u < params.k),\n" ++
  "                select(0.0, fa[(row_base + r) * params.k + k0 + 1u], a_ok && k0 + 1u < params.k),\n" ++
  "                select(0.0, fa[(row_base + r) * params.k + k0 + 2u], a_ok && k0 + 2u < params.k),\n" ++
  "                select(0.0, fa[(row_base + r) * params.k + k0 + 3u], a_ok && k0 + 3u < params.k),\n" ++
  "            );\n" ++
  "            t4_b4[r * 8u + (part ^ ((r >> 2u) & 7u))] = vec4<f32>(\n" ++
  "                select(0.0, fb[(col_base + r) * params.k + k0 + 0u], b_ok && k0 + 0u < params.k),\n" ++
  "                select(0.0, fb[(col_base + r) * params.k + k0 + 1u], b_ok && k0 + 1u < params.k),\n" ++
  "                select(0.0, fb[(col_base + r) * params.k + k0 + 2u], b_ok && k0 + 2u < params.k),\n" ++
  "                select(0.0, fb[(col_base + r) * params.k + k0 + 3u], b_ok && k0 + 3u < params.k),\n" ++
  "            );\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        for (var w4 = 0u; w4 < 2u; w4 = w4 + 1u) {\n" ++
  "            let a0 = t4_a4[(r0 + 0u) * 8u + (w4 ^ (((r0 + 0u) >> 2u) & 7u))];\n" ++
  "            let a1 = t4_a4[(r0 + 1u) * 8u + (w4 ^ (((r0 + 1u) >> 2u) & 7u))];\n" ++
  "            let a2 = t4_a4[(r0 + 2u) * 8u + (w4 ^ (((r0 + 2u) >> 2u) & 7u))];\n" ++
  "            let a3 = t4_a4[(r0 + 3u) * 8u + (w4 ^ (((r0 + 3u) >> 2u) & 7u))];\n" ++
  "            let b0 = t4_b4[(c0 + 0u) * 8u + (w4 ^ (((c0 + 0u) >> 2u) & 7u))];\n" ++
  "            let b1 = t4_b4[(c0 + 1u) * 8u + (w4 ^ (((c0 + 1u) >> 2u) & 7u))];\n" ++
  "            let b2 = t4_b4[(c0 + 2u) * 8u + (w4 ^ (((c0 + 2u) >> 2u) & 7u))];\n" ++
  "            let b3 = t4_b4[(c0 + 3u) * 8u + (w4 ^ (((c0 + 3u) >> 2u) & 7u))];\n" ++
  "            s00 = s00 + a0.x * b0.x;\n" ++
  "            s00 = s00 + a0.y * b0.y;\n" ++
  "            s00 = s00 + a0.z * b0.z;\n" ++
  "            s00 = s00 + a0.w * b0.w;\n" ++
  "            s01 = s01 + a0.x * b1.x;\n" ++
  "            s01 = s01 + a0.y * b1.y;\n" ++
  "            s01 = s01 + a0.z * b1.z;\n" ++
  "            s01 = s01 + a0.w * b1.w;\n" ++
  "            s02 = s02 + a0.x * b2.x;\n" ++
  "            s02 = s02 + a0.y * b2.y;\n" ++
  "            s02 = s02 + a0.z * b2.z;\n" ++
  "            s02 = s02 + a0.w * b2.w;\n" ++
  "            s03 = s03 + a0.x * b3.x;\n" ++
  "            s03 = s03 + a0.y * b3.y;\n" ++
  "            s03 = s03 + a0.z * b3.z;\n" ++
  "            s03 = s03 + a0.w * b3.w;\n" ++
  "            s10 = s10 + a1.x * b0.x;\n" ++
  "            s10 = s10 + a1.y * b0.y;\n" ++
  "            s10 = s10 + a1.z * b0.z;\n" ++
  "            s10 = s10 + a1.w * b0.w;\n" ++
  "            s11 = s11 + a1.x * b1.x;\n" ++
  "            s11 = s11 + a1.y * b1.y;\n" ++
  "            s11 = s11 + a1.z * b1.z;\n" ++
  "            s11 = s11 + a1.w * b1.w;\n" ++
  "            s12 = s12 + a1.x * b2.x;\n" ++
  "            s12 = s12 + a1.y * b2.y;\n" ++
  "            s12 = s12 + a1.z * b2.z;\n" ++
  "            s12 = s12 + a1.w * b2.w;\n" ++
  "            s13 = s13 + a1.x * b3.x;\n" ++
  "            s13 = s13 + a1.y * b3.y;\n" ++
  "            s13 = s13 + a1.z * b3.z;\n" ++
  "            s13 = s13 + a1.w * b3.w;\n" ++
  "            s20 = s20 + a2.x * b0.x;\n" ++
  "            s20 = s20 + a2.y * b0.y;\n" ++
  "            s20 = s20 + a2.z * b0.z;\n" ++
  "            s20 = s20 + a2.w * b0.w;\n" ++
  "            s21 = s21 + a2.x * b1.x;\n" ++
  "            s21 = s21 + a2.y * b1.y;\n" ++
  "            s21 = s21 + a2.z * b1.z;\n" ++
  "            s21 = s21 + a2.w * b1.w;\n" ++
  "            s22 = s22 + a2.x * b2.x;\n" ++
  "            s22 = s22 + a2.y * b2.y;\n" ++
  "            s22 = s22 + a2.z * b2.z;\n" ++
  "            s22 = s22 + a2.w * b2.w;\n" ++
  "            s23 = s23 + a2.x * b3.x;\n" ++
  "            s23 = s23 + a2.y * b3.y;\n" ++
  "            s23 = s23 + a2.z * b3.z;\n" ++
  "            s23 = s23 + a2.w * b3.w;\n" ++
  "            s30 = s30 + a3.x * b0.x;\n" ++
  "            s30 = s30 + a3.y * b0.y;\n" ++
  "            s30 = s30 + a3.z * b0.z;\n" ++
  "            s30 = s30 + a3.w * b0.w;\n" ++
  "            s31 = s31 + a3.x * b1.x;\n" ++
  "            s31 = s31 + a3.y * b1.y;\n" ++
  "            s31 = s31 + a3.z * b1.z;\n" ++
  "            s31 = s31 + a3.w * b1.w;\n" ++
  "            s32 = s32 + a3.x * b2.x;\n" ++
  "            s32 = s32 + a3.y * b2.y;\n" ++
  "            s32 = s32 + a3.z * b2.z;\n" ++
  "            s32 = s32 + a3.w * b2.w;\n" ++
  "            s33 = s33 + a3.x * b3.x;\n" ++
  "            s33 = s33 + a3.y * b3.y;\n" ++
  "            s33 = s33 + a3.z * b3.z;\n" ++
  "            s33 = s33 + a3.w * b3.w;\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "    }\n" ++
  "    let row0 = row_base + r0;\n" ++
  "    let col0 = col_base + c0;\n" ++
  "    let acc = array<f32, 16>(s00, s01, s02, s03, s10, s11, s12, s13, s20, s21, s22, s23, s30, s31, s32, s33);\n" ++
  "    for (var i = 0u; i < 4u; i = i + 1u) {\n" ++
  "        for (var j = 0u; j < 4u; j = j + 1u) {\n" ++
  "            if (row0 + i < params.m && col0 + j < params.n) {\n" ++
  "                out[(row0 + i) * params.n + col0 + j] = acc[i * 4u + j];\n" ++
  "            }\n" ++
  "        }\n" ++
  "    }\n" ++
  "}\n" ++
  "\n" ++
  "// 2D 版 naive（对齐 NVIDIA cuda-oxide 例子的 16×16 线程块映射）：\n" ++
  "// 与 main 数学完全一致，只有线程→输出的映射不同（线性 1D vs 2D block）。\n" ++
  "@compute @workgroup_size(16, 16)\n" ++
  "fn main2d(@builtin(global_invocation_id) gid: vec3<u32>) {\n" ++
  "    let row = gid.y;\n" ++
  "    let col = gid.x;\n" ++
  "    if (row >= params.m || col >= params.n) {\n" ++
  "        return;\n" ++
  "    }\n" ++
  "    let a_base = row * params.k;\n" ++
  "    let b_base = col * params.k;\n" ++
  "    var sum = 0.0;\n" ++
  "    // 每线程沿 K 连读：一次 128 位装载替 4 次 32 位（累加次序不变）。\n" ++
  "    if (params.k % 4u == 0u) {\n" ++
  "        let a4 = a_base / 4u;\n" ++
  "        let b4 = b_base / 4u;\n" ++
  "        let n4 = params.k / 4u;\n" ++
  "        for (var w = 0u; w < n4; w = w + 1u) {\n" ++
  "            let av = fa4[a4 + w];\n" ++
  "            let bv = fb4[b4 + w];\n" ++
  "            sum = sum + av.x * bv.x;\n" ++
  "            sum = sum + av.y * bv.y;\n" ++
  "            sum = sum + av.z * bv.z;\n" ++
  "            sum = sum + av.w * bv.w;\n" ++
  "        }\n" ++
  "    } else {\n" ++
  "        for (var kk = 0u; kk < params.k; kk = kk + 1u) {\n" ++
  "            sum = sum + fa[a_base + kk] * fb[b_base + kk];\n" ++
  "        }\n" ++
  "    }\n" ++
  "    out[row * params.n + col] = sum;\n" ++
  "}\n" ++
  "\n" ++
  "// 2×2 寄存器阻塞 + K 段 8（对齐 cuda-oxide 的 reg2 结构）。共享内存按 vec4 组织：\n" ++
  "// 每线程一次 128 位读喂 4 个乘加，共享读次数是标量版的 1/4（这是反超的关键）。\n" ++
  "// 每行 8 个 vec4 槽（只用 2 个），槽位 `part ^ ((row >> 1) & 7)`：warp 内行号相距 2。\n" ++
  "const K8: u32 = 8u;\n" ++
  "var<workgroup> t2k8_a4: array<vec4<f32>, 128>;\n" ++
  "var<workgroup> t2k8_b4: array<vec4<f32>, 128>;\n" ++
  "\n" ++
  "@compute @workgroup_size(8, 8)\n" ++
  "fn main_tiled2k8(\n" ++
  "    @builtin(workgroup_id) wg: vec3<u32>,\n" ++
  "    @builtin(local_invocation_id) lid: vec3<u32>,\n" ++
  ") {\n" ++
  "    let row_base = wg.y * 16u;\n" ++
  "    let col_base = wg.x * 16u;\n" ++
  "    let r0 = lid.y * 2u;\n" ++
  "    let c0 = lid.x * 2u;\n" ++
  "    let idx = lid.y * 8u + lid.x;\n" ++
  "    var s00 = 0.0;\n" ++
  "    var s01 = 0.0;\n" ++
  "    var s10 = 0.0;\n" ++
  "    var s11 = 0.0;\n" ++
  "    let k_tiles = (params.k + K8 - 1u) / K8;\n" ++
  "    let vector_ok = params.k % 4u == 0u;\n" ++
  "    for (var chunk = 0u; chunk < k_tiles; chunk = chunk + 1u) {\n" ++
  "        if vector_ok {\n" ++
  "            // 32 个 vec4 槽（16 行 × 2 段），前 32 线程各装一个。\n" ++
  "            if (idx < 32u) {\n" ++
  "                let r = idx / 2u;\n" ++
  "                let part = idx % 2u;\n" ++
  "                let k4 = params.k / 4u;\n" ++
  "                let seg_ok = (chunk * 2u + part) * 4u < params.k;\n" ++
  "                t2k8_a4[r * 8u + (part ^ ((r >> 1u) & 7u))] = select(vec4<f32>(0.0), fa4[(row_base + r) * k4 + chunk * 2u + part], row_base + r < params.m && seg_ok);\n" ++
  "                t2k8_b4[r * 8u + (part ^ ((r >> 1u) & 7u))] = select(vec4<f32>(0.0), fb4[(col_base + r) * k4 + chunk * 2u + part], col_base + r < params.n && seg_ok);\n" ++
  "            }\n" ++
  "        } else {\n" ++
  "            // 标量回退：前 32 线程各拼一个 vec4（16 行 × 2 段）。\n" ++
  "            if (idx < 32u) {\n" ++
  "                let r = idx / 2u;\n" ++
  "                let part = idx % 2u;\n" ++
  "                let k0 = chunk * K8 + part * 4u;\n" ++
  "                let a_ok = row_base + r < params.m;\n" ++
  "                let b_ok = col_base + r < params.n;\n" ++
  "                t2k8_a4[r * 8u + (part ^ ((r >> 1u) & 7u))] = vec4<f32>(\n" ++
  "                    select(0.0, fa[(row_base + r) * params.k + k0 + 0u], a_ok && k0 + 0u < params.k),\n" ++
  "                    select(0.0, fa[(row_base + r) * params.k + k0 + 1u], a_ok && k0 + 1u < params.k),\n" ++
  "                    select(0.0, fa[(row_base + r) * params.k + k0 + 2u], a_ok && k0 + 2u < params.k),\n" ++
  "                    select(0.0, fa[(row_base + r) * params.k + k0 + 3u], a_ok && k0 + 3u < params.k),\n" ++
  "                );\n" ++
  "                t2k8_b4[r * 8u + (part ^ ((r >> 1u) & 7u))] = vec4<f32>(\n" ++
  "                    select(0.0, fb[(col_base + r) * params.k + k0 + 0u], b_ok && k0 + 0u < params.k),\n" ++
  "                    select(0.0, fb[(col_base + r) * params.k + k0 + 1u], b_ok && k0 + 1u < params.k),\n" ++
  "                    select(0.0, fb[(col_base + r) * params.k + k0 + 2u], b_ok && k0 + 2u < params.k),\n" ++
  "                    select(0.0, fb[(col_base + r) * params.k + k0 + 3u], b_ok && k0 + 3u < params.k),\n" ++
  "                );\n" ++
  "            }\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        // 每次 128 位共享读喂 4 个乘加；累加次序与逐 kk 标量版一致（x,y,z,w）。\n" ++
  "        for (var w4 = 0u; w4 < 2u; w4 = w4 + 1u) {\n" ++
  "            let a0 = t2k8_a4[r0 * 8u + (w4 ^ ((r0 >> 1u) & 7u))];\n" ++
  "            let a1 = t2k8_a4[(r0 + 1u) * 8u + (w4 ^ (((r0 + 1u) >> 1u) & 7u))];\n" ++
  "            let b0 = t2k8_b4[c0 * 8u + (w4 ^ ((c0 >> 1u) & 7u))];\n" ++
  "            let b1 = t2k8_b4[(c0 + 1u) * 8u + (w4 ^ (((c0 + 1u) >> 1u) & 7u))];\n" ++
  "            s00 = s00 + a0.x * b0.x;\n" ++
  "            s00 = s00 + a0.y * b0.y;\n" ++
  "            s00 = s00 + a0.z * b0.z;\n" ++
  "            s00 = s00 + a0.w * b0.w;\n" ++
  "            s01 = s01 + a0.x * b1.x;\n" ++
  "            s01 = s01 + a0.y * b1.y;\n" ++
  "            s01 = s01 + a0.z * b1.z;\n" ++
  "            s01 = s01 + a0.w * b1.w;\n" ++
  "            s10 = s10 + a1.x * b0.x;\n" ++
  "            s10 = s10 + a1.y * b0.y;\n" ++
  "            s10 = s10 + a1.z * b0.z;\n" ++
  "            s10 = s10 + a1.w * b0.w;\n" ++
  "            s11 = s11 + a1.x * b1.x;\n" ++
  "            s11 = s11 + a1.y * b1.y;\n" ++
  "            s11 = s11 + a1.z * b1.z;\n" ++
  "            s11 = s11 + a1.w * b1.w;\n" ++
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
  "// 4×4 寄存器阻塞 + K 段 32：32×32 tile、8×8 线程、共享 2×4KB（8 KB 总量，\n" ++
  "// 已是 16 KB workgroup 存储上限下的最宽段：再宽会超限）。K 段越宽屏障越少。\n" ++
  "// 8 个 vec4 槽全用，槽位 `part ^ ((row >> 2) & 7)`（行距 128 B 会全部同 bank 组）。\n" ++
  "const K32: u32 = 32u;\n" ++
  "var<workgroup> t4k32_a4: array<vec4<f32>, 256>;\n" ++
  "var<workgroup> t4k32_b4: array<vec4<f32>, 256>;\n" ++
  "\n" ++
  "@compute @workgroup_size(8, 8)\n" ++
  "fn main_tiled4k32(\n" ++
  "    @builtin(workgroup_id) wg: vec3<u32>,\n" ++
  "    @builtin(local_invocation_id) lid: vec3<u32>,\n" ++
  ") {\n" ++
  "    let row_base = wg.y * 32u;\n" ++
  "    let col_base = wg.x * 32u;\n" ++
  "    let r0 = lid.y * 4u;\n" ++
  "    let c0 = lid.x * 4u;\n" ++
  "    let idx = lid.y * 8u + lid.x;\n" ++
  "    var s00 = 0.0; var s01 = 0.0; var s02 = 0.0; var s03 = 0.0;\n" ++
  "    var s10 = 0.0; var s11 = 0.0; var s12 = 0.0; var s13 = 0.0;\n" ++
  "    var s20 = 0.0; var s21 = 0.0; var s22 = 0.0; var s23 = 0.0;\n" ++
  "    var s30 = 0.0; var s31 = 0.0; var s32 = 0.0; var s33 = 0.0;\n" ++
  "    let k_tiles = (params.k + K32 - 1u) / K32;\n" ++
  "    let vector_ok = params.k % 4u == 0u;\n" ++
  "    for (var chunk = 0u; chunk < k_tiles; chunk = chunk + 1u) {\n" ++
  "        if vector_ok {\n" ++
  "            for (var t = 0u; t < 4u; t = t + 1u) {\n" ++
  "                let g = idx + t * 64u;\n" ++
  "                let r = g / 8u;\n" ++
  "                let part = g % 8u;\n" ++
  "                let k4 = params.k / 4u;\n" ++
  "                let seg_ok = (chunk * 8u + part) * 4u < params.k;\n" ++
  "                t4k32_a4[r * 8u + (part ^ ((r >> 2u) & 7u))] = select(vec4<f32>(0.0), fa4[(row_base + r) * k4 + chunk * 8u + part], row_base + r < params.m && seg_ok);\n" ++
  "                t4k32_b4[r * 8u + (part ^ ((r >> 2u) & 7u))] = select(vec4<f32>(0.0), fb4[(col_base + r) * k4 + chunk * 8u + part], col_base + r < params.n && seg_ok);\n" ++
  "            }\n" ++
  "        } else {\n" ++
  "            for (var t = 0u; t < 4u; t = t + 1u) {\n" ++
  "                let g = idx + t * 64u;\n" ++
  "                let r = g / 8u;\n" ++
  "                let part = g % 8u;\n" ++
  "                let k0 = chunk * K32 + part * 4u;\n" ++
  "                let a_ok = row_base + r < params.m;\n" ++
  "                let b_ok = col_base + r < params.n;\n" ++
  "                t4k32_a4[r * 8u + (part ^ ((r >> 2u) & 7u))] = vec4<f32>(\n" ++
  "                    select(0.0, fa[(row_base + r) * params.k + k0 + 0u], a_ok && k0 + 0u < params.k),\n" ++
  "                    select(0.0, fa[(row_base + r) * params.k + k0 + 1u], a_ok && k0 + 1u < params.k),\n" ++
  "                    select(0.0, fa[(row_base + r) * params.k + k0 + 2u], a_ok && k0 + 2u < params.k),\n" ++
  "                    select(0.0, fa[(row_base + r) * params.k + k0 + 3u], a_ok && k0 + 3u < params.k),\n" ++
  "                );\n" ++
  "                t4k32_b4[r * 8u + (part ^ ((r >> 2u) & 7u))] = vec4<f32>(\n" ++
  "                    select(0.0, fb[(col_base + r) * params.k + k0 + 0u], b_ok && k0 + 0u < params.k),\n" ++
  "                    select(0.0, fb[(col_base + r) * params.k + k0 + 1u], b_ok && k0 + 1u < params.k),\n" ++
  "                    select(0.0, fb[(col_base + r) * params.k + k0 + 2u], b_ok && k0 + 2u < params.k),\n" ++
  "                    select(0.0, fb[(col_base + r) * params.k + k0 + 3u], b_ok && k0 + 3u < params.k),\n" ++
  "                );\n" ++
  "            }\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        for (var w4 = 0u; w4 < 8u; w4 = w4 + 1u) {\n" ++
  "            let a0 = t4k32_a4[(r0 + 0u) * 8u + (w4 ^ (((r0 + 0u) >> 2u) & 7u))];\n" ++
  "            let a1 = t4k32_a4[(r0 + 1u) * 8u + (w4 ^ (((r0 + 1u) >> 2u) & 7u))];\n" ++
  "            let a2 = t4k32_a4[(r0 + 2u) * 8u + (w4 ^ (((r0 + 2u) >> 2u) & 7u))];\n" ++
  "            let a3 = t4k32_a4[(r0 + 3u) * 8u + (w4 ^ (((r0 + 3u) >> 2u) & 7u))];\n" ++
  "            let b0 = t4k32_b4[(c0 + 0u) * 8u + (w4 ^ (((c0 + 0u) >> 2u) & 7u))];\n" ++
  "            let b1 = t4k32_b4[(c0 + 1u) * 8u + (w4 ^ (((c0 + 1u) >> 2u) & 7u))];\n" ++
  "            let b2 = t4k32_b4[(c0 + 2u) * 8u + (w4 ^ (((c0 + 2u) >> 2u) & 7u))];\n" ++
  "            let b3 = t4k32_b4[(c0 + 3u) * 8u + (w4 ^ (((c0 + 3u) >> 2u) & 7u))];\n" ++
  "            s00 = s00 + a0.x * b0.x;\n" ++
  "            s00 = s00 + a0.y * b0.y;\n" ++
  "            s00 = s00 + a0.z * b0.z;\n" ++
  "            s00 = s00 + a0.w * b0.w;\n" ++
  "            s01 = s01 + a0.x * b1.x;\n" ++
  "            s01 = s01 + a0.y * b1.y;\n" ++
  "            s01 = s01 + a0.z * b1.z;\n" ++
  "            s01 = s01 + a0.w * b1.w;\n" ++
  "            s02 = s02 + a0.x * b2.x;\n" ++
  "            s02 = s02 + a0.y * b2.y;\n" ++
  "            s02 = s02 + a0.z * b2.z;\n" ++
  "            s02 = s02 + a0.w * b2.w;\n" ++
  "            s03 = s03 + a0.x * b3.x;\n" ++
  "            s03 = s03 + a0.y * b3.y;\n" ++
  "            s03 = s03 + a0.z * b3.z;\n" ++
  "            s03 = s03 + a0.w * b3.w;\n" ++
  "            s10 = s10 + a1.x * b0.x;\n" ++
  "            s10 = s10 + a1.y * b0.y;\n" ++
  "            s10 = s10 + a1.z * b0.z;\n" ++
  "            s10 = s10 + a1.w * b0.w;\n" ++
  "            s11 = s11 + a1.x * b1.x;\n" ++
  "            s11 = s11 + a1.y * b1.y;\n" ++
  "            s11 = s11 + a1.z * b1.z;\n" ++
  "            s11 = s11 + a1.w * b1.w;\n" ++
  "            s12 = s12 + a1.x * b2.x;\n" ++
  "            s12 = s12 + a1.y * b2.y;\n" ++
  "            s12 = s12 + a1.z * b2.z;\n" ++
  "            s12 = s12 + a1.w * b2.w;\n" ++
  "            s13 = s13 + a1.x * b3.x;\n" ++
  "            s13 = s13 + a1.y * b3.y;\n" ++
  "            s13 = s13 + a1.z * b3.z;\n" ++
  "            s13 = s13 + a1.w * b3.w;\n" ++
  "            s20 = s20 + a2.x * b0.x;\n" ++
  "            s20 = s20 + a2.y * b0.y;\n" ++
  "            s20 = s20 + a2.z * b0.z;\n" ++
  "            s20 = s20 + a2.w * b0.w;\n" ++
  "            s21 = s21 + a2.x * b1.x;\n" ++
  "            s21 = s21 + a2.y * b1.y;\n" ++
  "            s21 = s21 + a2.z * b1.z;\n" ++
  "            s21 = s21 + a2.w * b1.w;\n" ++
  "            s22 = s22 + a2.x * b2.x;\n" ++
  "            s22 = s22 + a2.y * b2.y;\n" ++
  "            s22 = s22 + a2.z * b2.z;\n" ++
  "            s22 = s22 + a2.w * b2.w;\n" ++
  "            s23 = s23 + a2.x * b3.x;\n" ++
  "            s23 = s23 + a2.y * b3.y;\n" ++
  "            s23 = s23 + a2.z * b3.z;\n" ++
  "            s23 = s23 + a2.w * b3.w;\n" ++
  "            s30 = s30 + a3.x * b0.x;\n" ++
  "            s30 = s30 + a3.y * b0.y;\n" ++
  "            s30 = s30 + a3.z * b0.z;\n" ++
  "            s30 = s30 + a3.w * b0.w;\n" ++
  "            s31 = s31 + a3.x * b1.x;\n" ++
  "            s31 = s31 + a3.y * b1.y;\n" ++
  "            s31 = s31 + a3.z * b1.z;\n" ++
  "            s31 = s31 + a3.w * b1.w;\n" ++
  "            s32 = s32 + a3.x * b2.x;\n" ++
  "            s32 = s32 + a3.y * b2.y;\n" ++
  "            s32 = s32 + a3.z * b2.z;\n" ++
  "            s32 = s32 + a3.w * b2.w;\n" ++
  "            s33 = s33 + a3.x * b3.x;\n" ++
  "            s33 = s33 + a3.y * b3.y;\n" ++
  "            s33 = s33 + a3.z * b3.z;\n" ++
  "            s33 = s33 + a3.w * b3.w;\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "    }\n" ++
  "    let row0 = row_base + r0;\n" ++
  "    let col0 = col_base + c0;\n" ++
  "    let acc = array<f32, 16>(s00, s01, s02, s03, s10, s11, s12, s13, s20, s21, s22, s23, s30, s31, s32, s33);\n" ++
  "    for (var i = 0u; i < 4u; i = i + 1u) {\n" ++
  "        for (var j = 0u; j < 4u; j = j + 1u) {\n" ++
  "            if (row0 + i < params.m && col0 + j < params.n) {\n" ++
  "                out[(row0 + i) * params.n + col0 + j] = acc[i * 4u + j];\n" ++
  "            }\n" ++
  "        }\n" ++
  "    }\n" ++
  "}\n" ++
  ""

def matmulF16Source : String :=
  "enable f16;\n" ++
  "\n" ++
  "// fp16 存储变体（单独成文件）：`enable f16;` 是**模块级**开关，放在共享的\n" ++
  "// matmul_f32.wgsl 里会让不支持 SHADER_F16 的 adapter（如 CI 的软件后端）\n" ++
  "// 连 f32 基线都建不出 shader。这里只保留本变体需要的声明。\n" ++
  "\n" ++
  "struct Params {\n" ++
  "    m: u32,\n" ++
  "    n: u32,\n" ++
  "    k: u32,\n" ++
  "};\n" ++
  "\n" ++
  "@group(0) @binding(2) var<storage, read_write> out: array<f32>;\n" ++
  "@group(0) @binding(3) var<uniform> params: Params;\n" ++
  "@group(0) @binding(6) var<storage, read> ha4: array<vec4<f16>>;\n" ++
  "@group(0) @binding(7) var<storage, read> hb4: array<vec4<f16>>;\n" ++
  "\n" ++
  "// 与 matmul_f32.wgsl 的 main_tiled2k8 同一个 K 段宽度。\n" ++
  "const K8: u32 = 8u;\n" ++
  "\n" ++
  "// fp16 存储变体：与 main_tiled2k8 完全同结构（16×16 tile、8×8 线程、2×2 输出、K 段 8），\n" ++
  "// 只把 A/B 的**存储与共享内存**换成 vec4<f16>：全局带宽与共享带宽各减半，累加仍用 f32。\n" ++
  "// 目的：量化「f32 基线里有多少是带宽账」。\n" ++
  "\n" ++
  "var<workgroup> t2k8h_a4: array<vec4<f16>, 128>;\n" ++
  "var<workgroup> t2k8h_b4: array<vec4<f16>, 128>;\n" ++
  "\n" ++
  "@compute @workgroup_size(8, 8)\n" ++
  "fn main_tiled2k8_f16(\n" ++
  "    @builtin(workgroup_id) wg: vec3<u32>,\n" ++
  "    @builtin(local_invocation_id) lid: vec3<u32>,\n" ++
  ") {\n" ++
  "    let row_base = wg.y * 16u;\n" ++
  "    let col_base = wg.x * 16u;\n" ++
  "    let r0 = lid.y * 2u;\n" ++
  "    let c0 = lid.x * 2u;\n" ++
  "    let idx = lid.y * 8u + lid.x;\n" ++
  "    var s00 = 0.0;\n" ++
  "    var s01 = 0.0;\n" ++
  "    var s10 = 0.0;\n" ++
  "    var s11 = 0.0;\n" ++
  "    let k_tiles = (params.k + K8 - 1u) / K8;\n" ++
  "    let k4 = params.k / 4u;\n" ++
  "    let vector_ok = params.k % 4u == 0u;\n" ++
  "    for (var chunk = 0u; chunk < k_tiles; chunk = chunk + 1u) {\n" ++
  "        if (idx < 32u) {\n" ++
  "            let r = idx / 2u;\n" ++
  "            let part = idx % 2u;\n" ++
  "            let slot = r * 8u + (part ^ ((r >> 1u) & 7u));\n" ++
  "            if (vector_ok) {\n" ++
  "                let seg_ok = (chunk * 2u + part) * 4u < params.k;\n" ++
  "                t2k8h_a4[slot] = select(vec4<f16>(0.0h), ha4[(row_base + r) * k4 + chunk * 2u + part], row_base + r < params.m && seg_ok);\n" ++
  "                t2k8h_b4[slot] = select(vec4<f16>(0.0h), hb4[(col_base + r) * k4 + chunk * 2u + part], col_base + r < params.n && seg_ok);\n" ++
  "            } else {\n" ++
  "                // 标量回退：k0 是 4 的倍数，正好落在一个 vec4<f16> 上。\n" ++
  "                let k0 = chunk * K8 + part * 4u;\n" ++
  "                let a_ok = row_base + r < params.m;\n" ++
  "                let b_ok = col_base + r < params.n;\n" ++
  "                let av = select(vec4<f16>(0.0h), ha4[(row_base + r) * k4 + k0 / 4u], a_ok);\n" ++
  "                let bv = select(vec4<f16>(0.0h), hb4[(col_base + r) * k4 + k0 / 4u], b_ok);\n" ++
  "                t2k8h_a4[slot] = vec4<f16>(\n" ++
  "                    select(0.0h, av.x, k0 + 0u < params.k),\n" ++
  "                    select(0.0h, av.y, k0 + 1u < params.k),\n" ++
  "                    select(0.0h, av.z, k0 + 2u < params.k),\n" ++
  "                    select(0.0h, av.w, k0 + 3u < params.k),\n" ++
  "                );\n" ++
  "                t2k8h_b4[slot] = vec4<f16>(\n" ++
  "                    select(0.0h, bv.x, k0 + 0u < params.k),\n" ++
  "                    select(0.0h, bv.y, k0 + 1u < params.k),\n" ++
  "                    select(0.0h, bv.z, k0 + 2u < params.k),\n" ++
  "                    select(0.0h, bv.w, k0 + 3u < params.k),\n" ++
  "                );\n" ++
  "            }\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        for (var w4 = 0u; w4 < 2u; w4 = w4 + 1u) {\n" ++
  "            let a0 = t2k8h_a4[r0 * 8u + (w4 ^ ((r0 >> 1u) & 7u))];\n" ++
  "            let a1 = t2k8h_a4[(r0 + 1u) * 8u + (w4 ^ (((r0 + 1u) >> 1u) & 7u))];\n" ++
  "            let b0 = t2k8h_b4[c0 * 8u + (w4 ^ ((c0 >> 1u) & 7u))];\n" ++
  "            let b1 = t2k8h_b4[(c0 + 1u) * 8u + (w4 ^ (((c0 + 1u) >> 1u) & 7u))];\n" ++
  "            s00 = s00 + f32(a0.x) * f32(b0.x);\n" ++
  "            s00 = s00 + f32(a0.y) * f32(b0.y);\n" ++
  "            s00 = s00 + f32(a0.z) * f32(b0.z);\n" ++
  "            s00 = s00 + f32(a0.w) * f32(b0.w);\n" ++
  "            s01 = s01 + f32(a0.x) * f32(b1.x);\n" ++
  "            s01 = s01 + f32(a0.y) * f32(b1.y);\n" ++
  "            s01 = s01 + f32(a0.z) * f32(b1.z);\n" ++
  "            s01 = s01 + f32(a0.w) * f32(b1.w);\n" ++
  "            s10 = s10 + f32(a1.x) * f32(b0.x);\n" ++
  "            s10 = s10 + f32(a1.y) * f32(b0.y);\n" ++
  "            s10 = s10 + f32(a1.z) * f32(b0.z);\n" ++
  "            s10 = s10 + f32(a1.w) * f32(b0.w);\n" ++
  "            s11 = s11 + f32(a1.x) * f32(b1.x);\n" ++
  "            s11 = s11 + f32(a1.y) * f32(b1.y);\n" ++
  "            s11 = s11 + f32(a1.z) * f32(b1.z);\n" ++
  "            s11 = s11 + f32(a1.w) * f32(b1.w);\n" ++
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
  ""

end TritFormal.WGSL
