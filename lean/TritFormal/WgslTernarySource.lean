/-
由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/ternary.wgsl 全文生成/核对；
不要手改。证明见 TritFormal.WgslTernary（源级模型），Naga/驱动翻译不在证明范围内。
-/

import Init.Data.String.Legacy

namespace TritFormal.WGSL

def ternarySource : String :=
  "struct Params {\n" ++
  "    n: u32,\n" ++
  "    grid: u32,\n" ++
  "};\n" ++
  "\n" ++
  "@group(0) @binding(0) var<storage, read> a_pos: array<u32>;\n" ++
  "@group(0) @binding(1) var<storage, read> a_neg: array<u32>;\n" ++
  "@group(0) @binding(2) var<storage, read> b_pos: array<u32>;\n" ++
  "@group(0) @binding(3) var<storage, read> b_neg: array<u32>;\n" ++
  "@group(0) @binding(4) var<storage, read_write> out: array<atomic<i32>>;\n" ++
  "@group(0) @binding(5) var<uniform> params: Params;\n" ++
  "\n" ++
  "var<workgroup> scratch: array<i32, 256>;\n" ++
  "\n" ++
  "// 优化版：两组 POPC（pp+nn / pn+np 各合一次）+ 线程内多字网格步进 +\n" ++
  "// workgroup 归约后每个 workgroup 只做一次 atomic。\n" ++
  "@compute @workgroup_size(256)\n" ++
  "fn main(\n" ++
  "    @builtin(global_invocation_id) gid: vec3<u32>,\n" ++
  "    @builtin(local_invocation_index) lid: u32,\n" ++
  ") {\n" ++
  "    var sum = 0;\n" ++
  "    let stride = 256u * params.grid;\n" ++
  "    var i = gid.x;\n" ++
  "    loop {\n" ++
  "        if (i >= params.n) { break; }\n" ++
  "        let ap = a_pos[i];\n" ++
  "        let an = a_neg[i];\n" ++
  "        let bp = b_pos[i];\n" ++
  "        let bn = b_neg[i];\n" ++
  "        let matches = countOneBits((ap & bp) | (an & bn));\n" ++
  "        let mismatches = countOneBits((ap & bn) | (an & bp));\n" ++
  "        sum = sum + i32(matches) - i32(mismatches);\n" ++
  "        i = i + stride;\n" ++
  "    }\n" ++
  "    scratch[lid] = sum;\n" ++
  "    workgroupBarrier();\n" ++
  "    var offset = 128u;\n" ++
  "    loop {\n" ++
  "        if (offset == 0u) { break; }\n" ++
  "        if (lid < offset) {\n" ++
  "            scratch[lid] = scratch[lid] + scratch[lid + offset];\n" ++
  "        }\n" ++
  "        workgroupBarrier();\n" ++
  "        offset = offset >> 1u;\n" ++
  "    }\n" ++
  "    if (lid == 0u) {\n" ++
  "        atomicAdd(&out[0], scratch[0]);\n" ++
  "    }\n" ++
  "}\n" ++
  "\n" ++
  "// 对照版：四组 POPC + 每个字一次 atomic（即本 PR 之前的写法）。\n" ++
  "@compute @workgroup_size(256)\n" ++
  "fn main_naive(@builtin(global_invocation_id) gid: vec3<u32>) {\n" ++
  "    let i = gid.x;\n" ++
  "    if (i >= arrayLength(&a_pos)) {\n" ++
  "        return;\n" ++
  "    }\n" ++
  "    let pp = i32(countOneBits(a_pos[i] & b_pos[i]));\n" ++
  "    let pn = i32(countOneBits(a_pos[i] & b_neg[i]));\n" ++
  "    let np = i32(countOneBits(a_neg[i] & b_pos[i]));\n" ++
  "    let nn = i32(countOneBits(a_neg[i] & b_neg[i]));\n" ++
  "    atomicAdd(&out[0], pp - pn - np + nn);\n" ++
  "}\n" ++
  "\n" ++
  "// 只合并 POPC，不改 atomic 粒度（用来隔离「合并 POPC」这一项）。\n" ++
  "@compute @workgroup_size(256)\n" ++
  "fn main_popc2(@builtin(global_invocation_id) gid: vec3<u32>) {\n" ++
  "    let i = gid.x;\n" ++
  "    if (i >= arrayLength(&a_pos)) {\n" ++
  "        return;\n" ++
  "    }\n" ++
  "    let matches = countOneBits((a_pos[i] & b_pos[i]) | (a_neg[i] & b_neg[i]));\n" ++
  "    let mismatches = countOneBits((a_pos[i] & b_neg[i]) | (a_neg[i] & b_pos[i]));\n" ++
  "    atomicAdd(&out[0], i32(matches) - i32(mismatches));\n" ++
  "}\n" ++
  ""

end TritFormal.WGSL
