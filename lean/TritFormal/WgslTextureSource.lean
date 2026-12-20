/-
由 scripts/wgsl_lean_align.py 从 crates/trit-gpu/src/texture.wgsl、sampler_common.wgsl、sampler_entry.wgsl 与 raster_entry.wgsl 全文生成/核对；不要手改。
证明见 TritFormal.WgslTexture（源级模型），Naga/驱动翻译不在证明范围内。
-/

import Init.Data.String.Legacy

namespace TritFormal.WGSL

def textureSource : String :=
  "// TT3 块纹理解码（与 trit-texture 的 CPU 解码逐字节对拍）。\n" ++
  "//\n" ++
  "// 块布局（v2：8×8 = 64 纹素，每块 17 字节）：\n" ++
  "//   字节 0-1: e0（RGB565，大端）\n" ++
  "//   字节 2-3: e1（RGB565，大端）\n" ++
  "//   字节 4-16: 64 纹素 × 1 trit，5 trit/字节（基 3 打包，低位在前）\n" ++
  "//\n" ++
  "// ⚠ 17 字节**不是 4 的倍数**，块不再按 u32 对齐。旧实现按 `block_id * 3u` 取字，\n" ++
  "// 依赖 12 字节/块的整除关系；现在必须按**全局字节偏移**寻址。宿主上传前把字节流\n" ++
  "// 补齐到 4 字节倍数（只补尾，不改变格式与块偏移），这里再按偏移拆字取字节。\n" ++
  "//\n" ++
  "// 一线程一纹素；调色板 {e0, mid, e1} 的展开与 (a+b)/2 中点必须与 CPU 完全一致。\n" ++
  "\n" ++
  "struct Params {\n" ++
  "    texels: u32,\n" ++
  "    width: u32,\n" ++
  "    block_cols: u32,\n" ++
  "    block_bytes: u32,\n" ++
  "};\n" ++
  "\n" ++
  "// 尾字节可能被补齐到 4 的倍数，声明为运行期长度数组以免越界校验误判。\n" ++
  "@group(0) @binding(0) var<storage, read> blocks: array<u32>;\n" ++
  "@group(0) @binding(1) var<storage, read_write> out: array<u32>;\n" ++
  "@group(0) @binding(2) var<uniform> params: Params;\n" ++
  "\n" ++
  "fn expand5(v: u32) -> u32 {\n" ++
  "    return (v << 3u) | (v >> 2u);\n" ++
  "}\n" ++
  "\n" ++
  "fn expand6(v: u32) -> u32 {\n" ++
  "    return (v << 2u) | (v >> 4u);\n" ++
  "}\n" ++
  "\n" ++
  "// 按**全局字节偏移**取一个字节（块不再 u32 对齐，不能再用块内字下标）。\n" ++
  "fn byte_at(offset: u32) -> u32 {\n" ++
  "    let word = blocks[offset / 4u];\n" ++
  "    return (word >> ((offset % 4u) * 8u)) & 0xffu;\n" ++
  "}\n" ++
  "\n" ++
  "@compute @workgroup_size(64)\n" ++
  "fn main(@builtin(global_invocation_id) gid: vec3<u32>) {\n" ++
  "    let texel = gid.x;\n" ++
  "    if (texel >= params.texels) {\n" ++
  "        return;\n" ++
  "    }\n" ++
  "    // 输出像素 (x, y) → 块 (x/8, y/8) → 块内序 index = (y%8)*8 + x%8\n" ++
  "    //（与编码器 index%8 = x 偏移、index/8 = y 偏移一致）。\n" ++
  "    let x = texel % params.width;\n" ++
  "    let y = texel / params.width;\n" ++
  "    let block_col = x / 8u;\n" ++
  "    let block_row = y / 8u;\n" ++
  "    let block_id = block_row * params.block_cols + block_col;\n" ++
  "    let index = (y % 8u) * 8u + (x % 8u);\n" ++
  "\n" ++
  "    let base = block_id * params.block_bytes;\n" ++
  "    // 端点按 BE 组回 16 位：字节序错一点全图花。\n" ++
  "    let e0 = (byte_at(base) << 8u) | byte_at(base + 1u);\n" ++
  "    let e1 = (byte_at(base + 2u) << 8u) | byte_at(base + 3u);\n" ++
  "    let r0 = expand5((e0 >> 11u) & 0x1fu);\n" ++
  "    let g0 = expand6((e0 >> 5u) & 0x3fu);\n" ++
  "    let b0c = expand5(e0 & 0x1fu);\n" ++
  "    let r1 = expand5((e1 >> 11u) & 0x1fu);\n" ++
  "    let g1 = expand6((e1 >> 5u) & 0x3fu);\n" ++
  "    let b1c = expand5(e1 & 0x1fu);\n" ++
  "\n" ++
  "    // 5 trit/字节是**基 3** 打包（3^5 = 243 ≤ 256），不是 3-bit 位段：\n" ++
  "    // 第 i 个 trit = byte / 3^i % 3。\n" ++
  "    let k = index / 5u;\n" ++
  "    var pow3 = 1u;\n" ++
  "    for (var i = 0u; i < index % 5u; i = i + 1u) {\n" ++
  "        pow3 = pow3 * 3u;\n" ++
  "    }\n" ++
  "    let trit = (byte_at(base + 4u + k) / pow3) % 3u;\n" ++
  "\n" ++
  "    var r = 0u;\n" ++
  "    var g = 0u;\n" ++
  "    var b = 0u;\n" ++
  "    if (trit == 0u) {\n" ++
  "        r = r0;\n" ++
  "        g = g0;\n" ++
  "        b = b0c;\n" ++
  "    } else if (trit == 1u) {\n" ++
  "        r = (r0 + r1) / 2u;\n" ++
  "        g = (g0 + g1) / 2u;\n" ++
  "        b = (b0c + b1c) / 2u;\n" ++
  "    } else {\n" ++
  "        r = r1;\n" ++
  "        g = g1;\n" ++
  "        b = b1c;\n" ++
  "    }\n" ++
  "    out[texel] = r | (g << 8u) | (b << 16u) | 0xff000000u;\n" ++
  "}\n" ++
  ""

def samplerCommonSource : String :=
  "// TT3 块纹理解码的**公共部分**：计算内核与光栅化片元着色器共用一份，\n" ++
  "// 避免两边解码逻辑漂移（漂移会让 CPU↔GPU 对拍失效，却查不出原因）。\n" ++
  "//\n" ++
  "// 绑定约定（两个入口点都用这一套）：\n" ++
  "//   group(0) binding(0) = 块流（u32 数组，LE）\n" ++
  "//   group(0) binding(1) = 各级描述符\n" ++
  "//   group(0) binding(2) = Params\n" ++
  "// 计算内核另有 binding(3) 采样点、binding(4) 输出，见 `sampler_entry.wgsl`。\n" ++
  "//\n" ++
  "// 块几何必须与 `trit_texture::{BLOCK_WIDTH, BLOCK_HEIGHT}` 一致——\n" ++
  "// `trit-gpu` 里有一条测试直接读本文件做断言，改常量时两边一起改。\n" ++
  "const BLOCK_W: u32 = 8u;\n" ++
  "const BLOCK_H: u32 = 8u;\n" ++
  "//\n" ++
  "// 块布局（每块 17 字节，GPU 侧补齐到 20 字节 = 5 个 u32，见下方块基址注释）：\n" ++
  "//   字节 0-3: e0hi e0lo e1hi e1lo（e0/e1 为 RGB565 的 BE u16）\n" ++
  "//   字节 4-16: 64 纹素 × 1 trit，13 载荷字节，5 trit/字节（基 3 打包，低位在前）\n" ++
  "\n" ++
  "struct Level {\n" ++
  "    // 该级在块流里的起始块序号\n" ++
  "    block_offset: u32,\n" ++
  "    width: u32,\n" ++
  "    height: u32,\n" ++
  "    block_cols: u32,\n" ++
  "    // 图集子矩形（该级纹素坐标）；rect_w/rect_h = 0 表示整级\n" ++
  "    rect_x: u32,\n" ++
  "    rect_y: u32,\n" ++
  "    rect_w: u32,\n" ++
  "    rect_h: u32,\n" ++
  "};\n" ++
  "\n" ++
  "struct Params {\n" ++
  "    level_count: u32,\n" ++
  "    // 0 = clamp, 1 = repeat, 2 = mirror\n" ++
  "    wrap: u32,\n" ++
  "    count: u32,\n" ++
  "    pad0: u32,\n" ++
  "};\n" ++
  "\n" ++
  "@group(0) @binding(0) var<storage, read> blocks: array<u32>;\n" ++
  "@group(0) @binding(1) var<storage, read> levels: array<Level>;\n" ++
  "@group(0) @binding(2) var<uniform> params: Params;\n" ++
  "\n" ++
  "fn expand5(v: u32) -> u32 {\n" ++
  "    return (v << 3u) | (v >> 2u);\n" ++
  "}\n" ++
  "\n" ++
  "fn expand6(v: u32) -> u32 {\n" ++
  "    return (v << 2u) | (v >> 4u);\n" ++
  "}\n" ++
  "\n" ++
  "// 块在 GPU 侧按 5 个 u32 存放（17 字节补齐到 20 字节）：前 4 字节是端点对，\n" ++
  "// 后面 13 字节是 64 个索引 trit 的基 3 打包。\n" ++
  "const BLOCK_WORDS: u32 = 5u;\n" ++
  "\n" ++
  "fn payload_byte(base: u32, k: u32) -> u32 {\n" ++
  "    let offset = 4u + k; // 跳过 4 字节端点\n" ++
  "    let word = blocks[base + offset / 4u];\n" ++
  "    return (word >> ((offset % 4u) * 8u)) & 0xffu;\n" ++
  "}\n" ++
  "\n" ++
  "// 与 CPU 的 wrap_index 同一套规则（负数先抬到非负再取模）。\n" ++
  "fn wrap_index(i: i32, n: i32, mode: u32) -> i32 {\n" ++
  "    if (mode == 0u) {\n" ++
  "        return clamp(i, 0, n - 1);\n" ++
  "    }\n" ++
  "    if (mode == 1u) {\n" ++
  "        return ((i % n) + n) % n;\n" ++
  "    }\n" ++
  "    let period = 2 * n;\n" ++
  "    let m = ((i % period) + period) % period;\n" ++
  "    if (m < n) {\n" ++
  "        return m;\n" ++
  "    }\n" ++
  "    return period - 1 - m;\n" ++
  "}\n" ++
  "\n" ++
  "fn texel_rgb(level: u32, x_in: i32, y_in: i32) -> vec3<f32> {\n" ++
  "    let lvl = levels[level];\n" ++
  "    // 有子矩形时 wrap 只在矩形内循环，避免采到邻居图集条目\n" ++
  "    let rw = select(lvl.width, lvl.rect_w, lvl.rect_w > 0u);\n" ++
  "    let rh = select(lvl.height, lvl.rect_h, lvl.rect_h > 0u);\n" ++
  "    let rx = select(0u, lvl.rect_x, lvl.rect_w > 0u);\n" ++
  "    let ry = select(0u, lvl.rect_y, lvl.rect_h > 0u);\n" ++
  "    let x = i32(rx) + wrap_index(x_in, i32(rw), params.wrap);\n" ++
  "    let y = i32(ry) + wrap_index(y_in, i32(rh), params.wrap);\n" ++
  "    let block_col = u32(x) / BLOCK_W;\n" ++
  "    let block_row = u32(y) / BLOCK_H;\n" ++
  "    let block_id = block_row * lvl.block_cols + block_col;\n" ++
  "    let index = (u32(y) % BLOCK_H) * BLOCK_W + (u32(x) % BLOCK_W);\n" ++
  "    let base = (lvl.block_offset + block_id) * BLOCK_WORDS;\n" ++
  "    let b0 = blocks[base] & 0xffu;\n" ++
  "    let b1 = (blocks[base] >> 8u) & 0xffu;\n" ++
  "    let b2 = (blocks[base] >> 16u) & 0xffu;\n" ++
  "    let b3 = (blocks[base] >> 24u) & 0xffu;\n" ++
  "    let e0 = (b0 << 8u) | b1;\n" ++
  "    let e1 = (b2 << 8u) | b3;\n" ++
  "    let r0 = expand5((e0 >> 11u) & 0x1fu);\n" ++
  "    let g0 = expand6((e0 >> 5u) & 0x3fu);\n" ++
  "    let b0c = expand5(e0 & 0x1fu);\n" ++
  "    let r1 = expand5((e1 >> 11u) & 0x1fu);\n" ++
  "    let g1 = expand6((e1 >> 5u) & 0x3fu);\n" ++
  "    let b1c = expand5(e1 & 0x1fu);\n" ++
  "    // 5 trit/字节是基 3 打包：第 i 个 trit = byte / 3^i % 3\n" ++
  "    var pow3 = 1u;\n" ++
  "    for (var i = 0u; i < index % 5u; i = i + 1u) {\n" ++
  "        pow3 = pow3 * 3u;\n" ++
  "    }\n" ++
  "    let trit = (payload_byte(base, index / 5u) / pow3) % 3u;\n" ++
  "    if (trit == 0u) {\n" ++
  "        return vec3<f32>(f32(r0), f32(g0), f32(b0c));\n" ++
  "    }\n" ++
  "    if (trit == 1u) {\n" ++
  "        return vec3<f32>(\n" ++
  "            f32((r0 + r1) / 2u),\n" ++
  "            f32((g0 + g1) / 2u),\n" ++
  "            f32((b0c + b1c) / 2u),\n" ++
  "        );\n" ++
  "    }\n" ++
  "    return vec3<f32>(f32(r1), f32(g1), f32(b1c));\n" ++
  "}\n" ++
  "\n" ++
  "// 回 8 位（ties-to-even），与 CPU 的逐级量化对齐\n" ++
  "fn quantize(c: vec3<f32>) -> vec3<f32> {\n" ++
  "    return clamp(\n" ++
  "        vec3<f32>(round(c.x), round(c.y), round(c.z)),\n" ++
  "        vec3<f32>(0.0),\n" ++
  "        vec3<f32>(255.0),\n" ++
  "    );\n" ++
  "}\n" ++
  "\n" ++
  "fn bilinear(level: u32, u_in: f32, v_in: f32) -> vec3<f32> {\n" ++
  "    let lvl = levels[level];\n" ++
  "    var u = u_in;\n" ++
  "    var v = v_in;\n" ++
  "    if (params.wrap == 0u) {\n" ++
  "        u = clamp(u, 0.0, 1.0);\n" ++
  "        v = clamp(v, 0.0, 1.0);\n" ++
  "    }\n" ++
  "    let rw = select(lvl.width, lvl.rect_w, lvl.rect_w > 0u);\n" ++
  "    let rh = select(lvl.height, lvl.rect_h, lvl.rect_h > 0u);\n" ++
  "    let fx = u * f32(rw) - 0.5;\n" ++
  "    let fy = v * f32(rh) - 0.5;\n" ++
  "    let x0 = floor(fx);\n" ++
  "    let y0 = floor(fy);\n" ++
  "    let tx = fx - x0;\n" ++
  "    let ty = fy - y0;\n" ++
  "    let xi = i32(x0);\n" ++
  "    let yi = i32(y0);\n" ++
  "    let p00 = texel_rgb(level, xi, yi);\n" ++
  "    let p10 = texel_rgb(level, xi + 1, yi);\n" ++
  "    let p01 = texel_rgb(level, xi, yi + 1);\n" ++
  "    let p11 = texel_rgb(level, xi + 1, yi + 1);\n" ++
  "    // 与 CPU 完全同一套融合式：fma(a, 1-t, b*t)，每层单次舍入\n" ++
  "    let top = fma(p00, vec3<f32>(1.0 - tx), p10 * tx);\n" ++
  "    let bottom = fma(p01, vec3<f32>(1.0 - tx), p11 * tx);\n" ++
  "    return fma(top, vec3<f32>(1.0 - ty), bottom * ty);\n" ++
  "}\n" ++
  ""

def samplerEntrySource : String :=
  "// 计算入口：逐采样点三线性/各向异性。解码逻辑在 `sampler_common.wgsl`。\n" ++
  "//\n" ++
  "// 采样点布局（每点 32 字节）：(u, v, lod, taps) + (step_u, step_v, _, _)。\n" ++
  "// taps = 1 时 step 无意义（退化为单次三线性）；taps > 1 即各向异性多点平均。\n" ++
  "\n" ++
  "struct Sample {\n" ++
  "    uv_lod_taps: vec4<f32>,\n" ++
  "    step: vec4<f32>,\n" ++
  "};\n" ++
  "\n" ++
  "@group(0) @binding(3) var<storage, read> points: array<Sample>;\n" ++
  "@group(0) @binding(4) var<storage, read_write> out: array<u32>;\n" ++
  "\n" ++
  "@compute @workgroup_size(64)\n" ++
  "fn main(@builtin(global_invocation_id) gid: vec3<u32>) {\n" ++
  "    let i = gid.x;\n" ++
  "    if (i >= params.count) {\n" ++
  "        return;\n" ++
  "    }\n" ++
  "    let sample = points[i];\n" ++
  "    let last = f32(params.level_count - 1u);\n" ++
  "    var lod = sample.uv_lod_taps.z;\n" ++
  "    // NaN 归零（与 CPU 同口径）\n" ++
  "    if (lod != lod) {\n" ++
  "        lod = 0.0;\n" ++
  "    }\n" ++
  "    lod = clamp(lod, 0.0, last);\n" ++
  "    let base_level = floor(lod);\n" ++
  "    let l0 = u32(base_level);\n" ++
  "    let l1 = min(l0 + 1u, params.level_count - 1u);\n" ++
  "    let t = lod - base_level;\n" ++
  "    // 每级先回 8 位再融合——与 CPU 参考的量化时机一致（先量化、后混、再量化）\n" ++
  "    // 各向异性：沿长轴在半个像素跨度内均匀取 taps 个三线性点，**每点先回 8 位再平均**\n" ++
  "    //（与 CPU `sample_aniso` 的量化时机一致）\n" ++
  "    let taps = max(1u, u32(sample.uv_lod_taps.w));\n" ++
  "    var acc = vec3<f32>(0.0);\n" ++
  "    for (var k = 0u; k < taps; k = k + 1u) {\n" ++
  "        let off = (f32(k) + 0.5) / f32(taps) - 0.5;\n" ++
  "        let su = sample.uv_lod_taps.x + sample.step.x * off;\n" ++
  "        let sv = sample.uv_lod_taps.y + sample.step.y * off;\n" ++
  "        let a = quantize(bilinear(l0, su, sv));\n" ++
  "        var tap_color = a;\n" ++
  "        if (l1 != l0) {\n" ++
  "            let b = quantize(bilinear(l1, su, sv));\n" ++
  "            tap_color = fma(a, vec3<f32>(1.0 - t), b * t);\n" ++
  "        }\n" ++
  "        acc = acc + clamp(\n" ++
  "            vec3<f32>(round(tap_color.x), round(tap_color.y), round(tap_color.z)),\n" ++
  "            vec3<f32>(0.0),\n" ++
  "            vec3<f32>(255.0),\n" ++
  "        );\n" ++
  "    }\n" ++
  "    let c = acc / f32(taps);\n" ++
  "    let r = u32(clamp(round(c.x), 0.0, 255.0));\n" ++
  "    let g = u32(clamp(round(c.y), 0.0, 255.0));\n" ++
  "    let b = u32(clamp(round(c.z), 0.0, 255.0));\n" ++
  "    out[i] = r | (g << 8u) | (b << 16u) | 0xff000000u;\n" ++
  "}\n" ++
  ""

def rasterEntrySource : String :=
  "// 光栅化入口：顶点原样透传（裁剪空间），片元自己从 `dpdx`/`dpdy` 选 LOD 再三线性采样。\n" ++
  "//\n" ++
  "// 与 CPU 参考的差别只有一处：GPU 的导数是 2×2 quad 的有限差分，CPU 是解析式。\n" ++
  "// 所以 `force_lod` 模式下两边应当逐字节一致；`Auto` 模式只做有界对拍。\n" ++
  "//\n" ++
  "// 解码与三线性在 `sampler_common.wgsl`，两个入口点共用。\n" ++
  "\n" ++
  "struct VertexIn {\n" ++
  "    @location(0) clip: vec4<f32>,\n" ++
  "    @location(1) uv: vec2<f32>,\n" ++
  "};\n" ++
  "\n" ++
  "struct VertexOut {\n" ++
  "    @builtin(position) position: vec4<f32>,\n" ++
  "    @location(0) uv: vec2<f32>,\n" ++
  "};\n" ++
  "\n" ++
  "struct RenderParams {\n" ++
  "    // 0 = 由 dpdx/dpdy 自动选 LOD，1 = 用 force_lod\n" ++
  "    use_force_lod: u32,\n" ++
  "    pad0: u32,\n" ++
  "    pad1: u32,\n" ++
  "    pad2: u32,\n" ++
  "    force_lod: f32,\n" ++
  "    pad3: f32,\n" ++
  "    pad4: f32,\n" ++
  "    pad5: f32,\n" ++
  "};\n" ++
  "\n" ++
  "@group(0) @binding(3) var<uniform> render: RenderParams;\n" ++
  "\n" ++
  "@vertex\n" ++
  "fn vs_main(in: VertexIn) -> VertexOut {\n" ++
  "    var out: VertexOut;\n" ++
  "    // 顶点直接给裁剪空间：光栅化器自己做透视除法与视口映射\n" ++
  "    out.position = in.clip;\n" ++
  "    out.uv = in.uv;\n" ++
  "    return out;\n" ++
  "}\n" ++
  "\n" ++
  "@fragment\n" ++
  "fn fs_main(in: VertexOut) -> @location(0) vec4<f32> {\n" ++
  "    var lod = 0.0;\n" ++
  "    if (render.use_force_lod != 0u) {\n" ++
  "        lod = render.force_lod;\n" ++
  "    } else {\n" ++
  "        // ρ = max(|∂/∂x|, |∂/∂y|)，单位是**基准级纹素**（与 CPU `lod_from_derivatives` 同式）\n" ++
  "        let base = levels[0];\n" ++
  "        let size = vec2<f32>(f32(base.width), f32(base.height));\n" ++
  "        let dx = length(dpdx(in.uv) * size);\n" ++
  "        let dy = length(dpdy(in.uv) * size);\n" ++
  "        let rho = max(dx, dy);\n" ++
  "        // 放大不改 LOD（ρ ≤ 1 时取 0）\n" ++
  "        if (rho > 1.0) {\n" ++
  "            lod = log2(rho);\n" ++
  "        }\n" ++
  "    }\n" ++
  "    let last = f32(params.level_count - 1u);\n" ++
  "    if (lod != lod) {\n" ++
  "        lod = 0.0;\n" ++
  "    }\n" ++
  "    lod = clamp(lod, 0.0, last);\n" ++
  "    let base_level = floor(lod);\n" ++
  "    let l0 = u32(base_level);\n" ++
  "    let l1 = min(l0 + 1u, params.level_count - 1u);\n" ++
  "    let t = lod - base_level;\n" ++
  "    // 先逐级回 8 位再融合，与 CPU 的量化时机一致\n" ++
  "    let a = quantize(bilinear(l0, in.uv.x, in.uv.y));\n" ++
  "    var c = a;\n" ++
  "    if (l1 != l0 && t > 0.0) {\n" ++
  "        let b = quantize(bilinear(l1, in.uv.x, in.uv.y));\n" ++
  "        c = fma(a, vec3<f32>(1.0 - t), b * t);\n" ++
  "    }\n" ++
  "    let q = clamp(\n" ++
  "        vec3<f32>(round(c.x), round(c.y), round(c.z)),\n" ++
  "        vec3<f32>(0.0),\n" ++
  "        vec3<f32>(255.0),\n" ++
  "    );\n" ++
  "    return vec4<f32>(q / 255.0, 1.0);\n" ++
  "}\n" ++
  ""

end TritFormal.WGSL
