/-
由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/float.wgsl 全文生成/核对；不要手改。
证明见 TritFormal.WgslFloat（源级模型），Naga/驱动翻译不在证明范围内。
-/

import Init.Data.String.Legacy

namespace TritFormal.WGSL

def floatSource : String :=
  "@group(0) @binding(0) var<storage, read> a: array<f32>;\n" ++
  "@group(0) @binding(1) var<storage, read> b: array<f32>;\n" ++
  "@group(0) @binding(2) var<storage, read_write> partials: array<f32>;\n" ++
  "\n" ++
  "var<workgroup> scratch: array<f32, 256>;\n" ++
  "\n" ++
  "@compute @workgroup_size(256)\n" ++
  "fn main(\n" ++
  "    @builtin(global_invocation_id) gid: vec3<u32>,\n" ++
  "    @builtin(local_invocation_index) lid: u32,\n" ++
  "    @builtin(workgroup_id) wid: vec3<u32>,\n" ++
  ") {\n" ++
  "    var sum = 0.0;\n" ++
  "    var i = gid.x;\n" ++
  "    let stride = 256u * 16384u;\n" ++
  "    loop {\n" ++
  "        if (i >= arrayLength(&a)) { break; }\n" ++
  "        sum = sum + a[i] * b[i];\n" ++
  "        i = i + stride;\n" ++
  "    }\n" ++
  "    scratch[lid] = sum;\n" ++
  "    workgroupBarrier();\n" ++
  "    var offset = 128u;\n" ++
  "    loop {\n" ++
  "        if (offset == 0u) { break; }\n" ++
  "        if (lid < offset) { scratch[lid] = scratch[lid] + scratch[lid + offset]; }\n" ++
  "        workgroupBarrier();\n" ++
  "        offset = offset >> 1u;\n" ++
  "    }\n" ++
  "    if (lid == 0u) { partials[wid.x] = scratch[0]; }\n" ++
  "}\n" ++
  ""

end TritFormal.WGSL
