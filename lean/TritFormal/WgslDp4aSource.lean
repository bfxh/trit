/-
由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/dp4a.wgsl 全文生成/核对；
不要手改。证明见 TritFormal.WgslDp4a（源级模型），Naga/驱动翻译不在证明范围内。
-/

import Init.Data.String.Legacy

namespace TritFormal.WGSL

def dp4aSource : String :=
  "//! **int8×int8 DP4A 内核（tiled + 4×4 寄存器阻塞）**。\n" ++
  "//!\n" ++
  "//! naive 版每个线程都从全局内存拉 A 行 / B 行 ⇒ 512³ 只有 9.08 ps/MAC（比同卡 f32 分块基线慢 ~7×）。\n" ++
  "//! 本版：**64×64 输出 tile、每线程 4×4 输出、K 步 32**，A/B 片段进**共享内存**（各 2 KB），\n" ++
  "//! 一条 `dot4I8Packed` 吃 4 个 MAC。\n" ++
  "//!\n" ++
  "//! 布局：`a` 是 M×K（每行 `kw = ceil(K/4)` 字），`bt` 是**预转置**的 N×K（每个输出列一行），\n" ++
  "//! 两侧都是 K 方向连续、4 个 int8/u32、小端；`c` 出整型累加的 f32 形式。\n" ++
  "\n" ++
  "const TILE: u32 = 32u; // 输出 tile 边长（32 ⇒ 256 个 workgroup @512³，够占满 SM）\n" ++
  "const KSTEP: u32 = 32u; // 每个 K 步吃 32 个 k（= 8 个字）\n" ++
  "const KW_PER_STEP: u32 = 8u;\n" ++
  "\n" ++
  "@group(0) @binding(0) var<storage, read> a: array<u32>;\n" ++
  "@group(0) @binding(1) var<storage, read> bt: array<u32>;\n" ++
  "@group(0) @binding(2) var<storage, read_write> c: array<f32>;\n" ++
  "@group(0) @binding(3) var<uniform> dims: vec4<u32>; // (m, n, k_words, 0)\n" ++
  "\n" ++
  "// 共享片段：64 行 × 8 字（扁平成 1D）\n" ++
  "var<workgroup> ta: array<u32, 256>;\n" ++
  "var<workgroup> tb: array<u32, 256>;\n" ++
  "\n" ++
  "@compute @workgroup_size(16, 16, 1)\n" ++
  "fn main(\n" ++
  "    @builtin(workgroup_id) wid: vec3<u32>,\n" ++
  "    @builtin(local_invocation_id) lid: vec3<u32>,\n" ++
  ") {\n" ++
  "    let m = dims.x;\n" ++
  "    let n = dims.y;\n" ++
  "    let kw = dims.z;\n" ++
  "    // 本 workgroup 负责的输出块起点\n" ++
  "    let m0 = wid.x * TILE;\n" ++
  "    let n0 = wid.y * TILE;\n" ++
  "    let tid = lid.y * 16u + lid.x; // 0..255\n" ++
  "\n" ++
  "    // 4×4 累加器（行 dy、列 dx）\n" ++
  "    var acc: array<i32, 16>;\n" ++
  "    for (var i: u32 = 0u; i < 16u; i = i + 1u) {\n" ++
  "        acc[i] = 0;\n" ++
  "    }\n" ++
  "\n" ++
  "    let k_steps = (kw + KW_PER_STEP - 1u) / KW_PER_STEP;\n" ++
  "    for (var s: u32 = 0u; s < k_steps; s = s + 1u) {\n" ++
  "        let w0 = s * KW_PER_STEP;\n" ++
  "        // ① 把 A/B 的片段搬进共享内存：每个线程搬 2 个字\n" ++
  "        for (var ii: u32 = 0u; ii < 1u; ii = ii + 1u) {\n" ++
  "            // 32 行 × 8 字 = 256 个字 ⇒ 每个线程搬 1 个（ii 只为保持形状）\n" ++
  "            let idx = tid;\n" ++
  "            let row = idx / KW_PER_STEP;\n" ++
  "            let w = idx % KW_PER_STEP;\n" ++
  "            let gi_m = m0 + row;\n" ++
  "            let gi_n = n0 + row;\n" ++
  "            // ⚠️ 用 if 而不是 select：`select` **两路都求值** ⇒ 越界读\n" ++
  "            var va: u32 = 0u;\n" ++
  "            var vb: u32 = 0u;\n" ++
  "            if gi_m < m && (w0 + w) < kw {\n" ++
  "                va = a[gi_m * kw + w0 + w];\n" ++
  "            }\n" ++
  "            if gi_n < n && (w0 + w) < kw {\n" ++
  "                vb = bt[gi_n * kw + w0 + w];\n" ++
  "            }\n" ++
  "            ta[idx] = va;\n" ++
  "            tb[idx] = vb;\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        // ② 4×4 个输出，每个输出沿本段的 8 个字累加\n" ++
  "        for (var w: u32 = 0u; w < KW_PER_STEP; w = w + 1u) {\n" ++
  "            var aw: array<u32, 2>;\n" ++
  "            var bw: array<u32, 2>;\n" ++
  "            for (var dy: u32 = 0u; dy < 2u; dy = dy + 1u) {\n" ++
  "                aw[dy] = ta[(lid.y * 2u + dy) * KW_PER_STEP + w];\n" ++
  "            }\n" ++
  "            for (var dx: u32 = 0u; dx < 2u; dx = dx + 1u) {\n" ++
  "                bw[dx] = tb[(lid.x * 2u + dx) * KW_PER_STEP + w];\n" ++
  "            }\n" ++
  "            for (var dy: u32 = 0u; dy < 2u; dy = dy + 1u) {\n" ++
  "                for (var dx: u32 = 0u; dx < 2u; dx = dx + 1u) {\n" ++
  "                    acc[dy * 2u + dx] += dot4I8Packed(aw[dy], bw[dx]);\n" ++
  "                }\n" ++
  "            }\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "    }\n" ++
  "\n" ++
  "    // ③ 写回\n" ++
  "    for (var dy: u32 = 0u; dy < 2u; dy = dy + 1u) {\n" ++
  "        let gm = m0 + lid.y * 2u + dy;\n" ++
  "        if gm >= m {\n" ++
  "            continue;\n" ++
  "        }\n" ++
  "        for (var dx: u32 = 0u; dx < 2u; dx = dx + 1u) {\n" ++
  "            let gn = n0 + lid.x * 2u + dx;\n" ++
  "            if gn >= n {\n" ++
  "                continue;\n" ++
  "            }\n" ++
  "            c[gm * n + gn] = f32(acc[dy * 2u + dx]);\n" ++
  "        }\n" ++
  "    }\n" ++
  "}\n" ++
  ""

end TritFormal.WGSL
